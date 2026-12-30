"""servers.py '[{"name": ..., "game": ..., "address": "host:port", "login": "me@host"}, ...]' : those servers, as JSON
servers.py --games : the games it knows

A game is a file: games/NAME.json here, or your own in ~/.config/dms/servers/NAME.json, which goes before one from here.
  title, icon   what it is called, and a Material symbol
  port          if the address has none
  ask           how to see whether it is up: "minecraft" (its server list, which also tells who is playing), "tcp" (whether
                the port is open), or "login" (nothing answers from outside, as with games on UDP)
  joined, left  what its log says when somebody comes and goes, with (?P<name>...) around who

With a login (an SSH key, and the server in Docker there) the log tells who is on, and the card warns when a disk there
is almost full.
"""
import glob, json, os, re, shlex, socket, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ADDRESS = re.compile(r'([A-Za-z0-9][A-Za-z0-9.-]*)(?::(\d{1,5}))?')
LOGIN = re.compile(r'[A-Za-z0-9_][\w.-]*@[A-Za-z0-9][A-Za-z0-9.-]*')

def games():
    found = {}
    for folder in os.path.dirname(os.path.realpath(__file__)) + '/games', os.path.expanduser('~/.config/dms/servers'):
        for path in sorted(glob.glob(glob.escape(folder) + '/*.json')):
            try:
                with open(path) as f:
                    game = json.load(f)
                for key in 'joined', 'left':
                    if game.get(key) and 'name' not in re.compile(game[key]).groupindex:
                        raise ValueError(f'"{key}" has no (?P<name>...)')
                found[os.path.basename(path)[:-5]] = game
            except (OSError, ValueError, AttributeError, TypeError, re.error) as e:
                print(path, e, file=sys.stderr)
    return found

def number(n):
    out = b''
    while True:
        byte, n = n & 127, n >> 7
        out += bytes([byte | (128 if n else 0)])
        if not n:
            return out

def minecraft(host, port):
    with socket.create_connection((host, port), 4) as s:
        s.settimeout(4)
        hello = b'\0' + number(760) + number(len(host)) + host.encode() + struct.pack('>H', port) + b'\1'
        s.sendall(number(len(hello)) + hello + b'\1\0')
        f = s.makefile('rb')
        def take():
            n = shift = 0
            while True:
                byte = f.read(1)[0]
                n |= (byte & 127) << shift
                shift += 7
                if not byte & 128:
                    return n
        take(), take()
        size = take()
        if size > 1 << 20:
            raise ValueError('too long')
        d = json.loads(f.read(size))
    players = d.get('players', {})
    return {'up': True, 'online': players.get('online', 0),
            'names': [str(p.get('name'))[:24] for p in players.get('sample', []) or []][:8]}

# The container behind this port, whatever it is called, and everyone who came and went since it started.
REMOTE = r'''
id=$(docker ps --filter publish=PORT/tcp --filter publish=PORT/udp --format '{{.ID}}' | head -1)
[ -n "$id" ] && echo up && docker logs --since "$(docker inspect -f '{{.State.StartedAt}}' "$id")" "$id" 2>&1 | tr -d '\r' | sed 's/\x1b\[[0-9;]*[mK]//g' | grep -aP LINES | tail -500
df -P -x tmpfs -x overlay -x devtmpfs 2>/dev/null | awk 'NR>1 && $6 !~ /^\/(boot|efi)/ {sub("%","",$5); if ($5+0>m) m=$5+0} END {print "disk " m+0}'
'''

def by_log(login, port, game):
    says = {key: game[key] for key in ('joined', 'left') if game.get(key)}
    lines = '|'.join(f"(?:{p.replace('?P<name>', '')})" for p in says.values()) or '(?!)'
    run = subprocess.run(
        ['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=5', '-o', 'ControlMaster=auto', '-o', 'ControlPersist=300',
         '-o', f"ControlPath={os.environ.get('XDG_RUNTIME_DIR', '/tmp')}/dux-servers-%C", login,
         REMOTE.replace('PORT', str(port)).replace('LINES', shlex.quote(lines))],
        capture_output=True, text=True, timeout=20, stdin=subprocess.DEVNULL)
    if run.returncode:
        raise OSError(run.stderr[-200:])
    lines = run.stdout.splitlines()
    here = {}
    for line in lines:
        for key, pattern in says.items():
            if m := re.search(pattern, line):
                here[m['name']] = key == 'joined'
    names = [n for n, on in here.items() if on]
    disk = next((int(line[5:]) for line in lines if re.fullmatch(r'disk \d+', line)), 0)
    return {'up': 'up' in lines, 'online': len(names), 'names': names[:8], 'disk': disk}

def is_open(host, port):
    socket.create_connection((host, port), 4).close()
    return {'up': True, 'online': 0, 'names': []}

def ask(server, known):
    game = known.get(server.get('game')) or known['other']
    login, how = server.get('login') or '', game.get('ask')
    about = {**server, 'icon': server.get('icon') or game.get('icon') or 'stadia_controller', 'up': None, 'online': 0, 'names': []}
    m = ADDRESS.fullmatch(server.get('address') or '')
    port = m and int(m[2] or game.get('port') or 0)
    if not port or login and not LOGIN.fullmatch(login):
        return about
    about['address'] = f'{m[1]}:{port}'
    try:
        if how == 'minecraft':
            return about | minecraft(m[1], port)
        if login:
            return about | by_log(login, port, game)
        return about | (is_open(m[1], port) if how == 'tcp' else {})
    except (OSError, ValueError, IndexError, subprocess.SubprocessError) as e:
        print(server.get('name'), repr(e), file=sys.stderr)
        return about | {'up': None if login and how != 'minecraft' else False}

if __name__ == '__main__':
    known = games()
    if sys.argv[1:] == ['--games']:
        print(json.dumps(known))
    else:
        with ThreadPoolExecutor(6) as pool:
            print(json.dumps(list(pool.map(lambda server: ask(server, known), json.loads(sys.argv[1])))))
