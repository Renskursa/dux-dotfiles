"""game.py window:pid:app_id... : which of these windows are games, as {"window:pid:app_id": {name, appid, source, started}}"""
import ctypes, json, os, re, sys, time

HOME = os.path.expanduser('~')
NOT_GAMES = {'0', '769', '228980', '250820'}  # Steam itself, its big picture mode, shared parts, SteamVR

def libraries():
    paths = [next((p for p in (HOME + '/.local/share/Steam', HOME + '/.var/app/com.valvesoftware.Steam/.local/share/Steam') if os.path.isdir(p + '/steamapps')), '')]
    try:
        with open(paths[0] + '/steamapps/libraryfolders.vdf', errors='replace') as f:
            paths += re.findall(r'"path"\s+"(.*?)"', f.read())
    except OSError:
        pass
    return list(dict.fromkeys(paths))

def steam_name(appid):
    for library in libraries():
        try:
            with open(f'{library}/steamapps/appmanifest_{appid}.acf', errors='replace') as f:
                return re.search(r'"name"\s+"(.*?)"', f.read())[1]
        except (OSError, TypeError):
            pass

def started(pid):
    with open(f'/proc/{pid}/stat') as f:
        ticks = int(f.read().rsplit(')', 1)[1].split()[19])
    with open('/proc/uptime') as f:
        up = float(f.read().split()[0])
    return time.time() - up + ticks / os.sysconf('SC_CLK_TCK')

def x11():
    """{class: [pid]} of the X11 windows. niri only knows the bridge they come through, the X server knows whose they are."""
    x, res = ctypes.CDLL('libX11.so.6'), ctypes.CDLL('libXRes.so.1')
    ptr, xid = ctypes.c_void_p, ctypes.c_ulong
    class Spec(ctypes.Structure):
        _fields_ = [('client', xid), ('mask', ctypes.c_uint)]
    class Value(ctypes.Structure):
        _fields_ = [('spec', Spec), ('length', ctypes.c_long), ('value', ptr)]
    x.XOpenDisplay.restype, x.XDefaultRootWindow.restype = ptr, xid
    ignore = ctypes.CFUNCTYPE(ctypes.c_int, ptr, ptr)(lambda *_: 0)  # a window may close meanwhile
    x.XSetErrorHandler(ignore)
    display = ptr(x.XOpenDisplay(None))
    if not display:
        return {}
    a, b, n, windows = xid(), xid(), ctypes.c_uint(), ctypes.POINTER(xid)()
    x.XQueryTree(display, xid(x.XDefaultRootWindow(display)), ctypes.byref(a), ctypes.byref(b), ctypes.byref(windows), ctypes.byref(n))
    found = {}
    for window in windows[:n.value]:
        names, count, ids = (ctypes.c_char_p * 2)(), ctypes.c_long(), ctypes.POINTER(Value)()
        if x.XGetClassHint(display, xid(window), names) and names[1]:
            res.XResQueryClientIds(display, ctypes.c_long(1), ctypes.byref(Spec(window, 2)), ctypes.byref(count), ctypes.byref(ids))
            pids = found.setdefault(names[1].decode(errors='replace'), [])
            pids += [p for p in (res.XResGetClientPid(ctypes.byref(ids[i])) for i in range(count.value)) if p > 0 and p not in pids]
    return found

def game(pid):
    with open(f'/proc/{pid}/environ', 'rb') as f:
        env = dict(v.split('=', 1) for v in f.read().decode(errors='replace').split('\0') if '=' in v)
    appid = env.get('SteamAppId') or env.get('SteamGameId') or ''
    if appid.isdigit() and appid not in NOT_GAMES:
        name = steam_name(appid)
        if name:
            return {'name': name, 'appid': appid, 'source': 'steam'}
    if env.get('LUTRIS_GAME_UUID') or env.get('GAME_NAME'):
        return {'name': env.get('GAME_NAME') or 'Game', 'appid': '', 'source': 'lutris'}
    if env.get('INST_NAME') and env.get('INST_MC_DIR'):
        return {'name': 'Minecraft: ' + env['INST_NAME'], 'appid': '', 'source': 'minecraft'}

if __name__ == '__main__':
    found, bridged = {}, None
    for key in sys.argv[1:]:
        _, pid, name = key.split(':', 2)
        try:
            with open(f'/proc/{pid}/comm') as f:
                pids = [pid]
                if f.read().startswith('xwayland-satel'):
                    bridged = x11() if bridged is None else bridged
                    pids = bridged.get(name, [])
        except OSError:
            continue
        for pid in pids:
            try:
                g = game(pid)
                if g:
                    found[key] = {**g, 'started': started(pid)}
                    break
            except (OSError, ValueError, IndexError):
                pass
    print(json.dumps(found))
