"""servers.py "name host[:port] [login@host], ..." : those game servers, as JSON

Minecraft (port 25565, or any name with Minecraft in it) tells who is playing. For others it only shows whether they
are up. If the server runs in Docker and you can log in there with an SSH key, its log tells who came and went
(Terraria's does), and the card warns when a disk there is almost full.
"""
import json, os, re, socket, struct, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ENTRY = re.compile(r'(.+?)\s+([A-Za-z0-9][A-Za-z0-9.-]*)(?::(\d{1,5}))?(?:\s+([A-Za-z0-9_][\w.-]*@[A-Za-z0-9][A-Za-z0-9.-]*))?')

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
id=$(docker ps --filter publish=PORT --format '{{.ID}}' | head -1)
[ -n "$id" ] && echo up && docker logs --since "$(docker inspect -f '{{.State.StartedAt}}' "$id")" "$id" 2>&1 | tr -d '\r' | sed 's/\x1b\[[0-9;]*m//g' | grep -aE '^[^:<>]{1,24} has (joined|left)\.$' | tail -200
df -P -x tmpfs -x overlay -x devtmpfs 2>/dev/null | awk 'NR>1 && $6 !~ /^\/(boot|efi)/ {sub("%","",$5); if ($5+0>m) m=$5+0} END {print "disk " m+0}'
'''

def by_log(login, port):
    run = subprocess.run(
        ['ssh', '-o', 'BatchMode=yes', '-o', 'ConnectTimeout=5', '-o', 'ControlMaster=auto', '-o', 'ControlPersist=300',
         '-o', f"ControlPath={os.environ.get('XDG_RUNTIME_DIR', '/tmp')}/dux-servers-%C", login, REMOTE.replace('PORT', str(port))],
        capture_output=True, text=True, timeout=20, stdin=subprocess.DEVNULL)
    if run.returncode:
        raise OSError(run.stderr[-200:])
    lines = run.stdout.splitlines()
    here = {}
    for m in filter(None, (re.fullmatch(r'(.+) has (joined|left)\.', line) for line in lines)):
        here[m[1]] = m[2] == 'joined'
    names = [n for n, on in here.items() if on]
    disk = next((int(line[5:]) for line in lines if re.fullmatch(r'disk \d+', line)), 0)
    return {'up': 'up' in lines, 'online': len(names), 'names': names[:8], 'disk': disk}

def is_open(host, port):
    socket.create_connection((host, port), 4).close()
    return {'up': True, 'online': 0, 'names': []}

def ask(entry):
    m = ENTRY.fullmatch(entry.strip())
    if not m:
        return {'name': entry.strip()[:30], 'icon': 'help', 'address': 'name host:port', 'up': None, 'online': 0, 'names': []}
    name, host, port, login = m[1], m[2], int(m[3] or 25565), m[4]
    mine = port == 25565 or 'minecraft' in name.lower()
    about = {'name': name, 'icon': 'deployed_code' if mine else 'forest' if 'terraria' in name.lower() else 'stadia_controller',
             'address': f'{host}:{port}', 'online': 0, 'names': []}
    try:
        return about | (by_log(login, port) if login else minecraft(host, port) if mine else is_open(host, port))
    except (OSError, ValueError, IndexError, subprocess.SubprocessError) as e:
        print(name, repr(e), file=sys.stderr)
        return about | {'up': None if login else False}

entries = [e for e in ' '.join(sys.argv[1:]).split(',') if e.strip()][:6]
with ThreadPoolExecutor(6) as pool:
    print(json.dumps(list(pool.map(ask, entries))))
