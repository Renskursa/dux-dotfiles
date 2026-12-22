"""open.py tool:id name folder : brings the terminal showing this AI session forward, or opens it in one"""
import json, os, re, shutil, subprocess, sys

(tool, _, id), name, folder = sys.argv[1].partition(':'), *sys.argv[2:4]
if not re.fullmatch(r'\w[\w.:/-]*', id):
    sys.exit('not a session')
command = {'claude': ['claude', 'attach', id], 'codex': ['codex', 'resume', id], 'agy': ['agy', '--conversation', id],
           'opencode': ['opencode', '--session', id], 'ollama': ['ollama', 'run', id]}[tool]

def windows():
    try:
        out = subprocess.run(['niri', 'msg', '--json', 'windows'], capture_output=True, text=True, timeout=5).stdout
        return json.loads(out)
    except (OSError, ValueError, subprocess.SubprocessError):
        return []

# These tools title their terminal with the session's name.
for w in windows():
    if len(name) > 5 and name in (w.get('title') or '') and re.search('ghostty|kitty|konsole|foot|alacritty', w.get('app_id') or '', re.I):
        subprocess.run(['niri', 'msg', 'action', 'focus-window', '--id', str(w['id'])], timeout=5)
        sys.exit()
# Dux may have been started without the folders that a shell adds.
home = os.path.expanduser('~')
command[0] = shutil.which(command[0], path=os.pathsep.join([os.environ.get('PATH', ''), home + '/.local/bin', f'{home}/.{tool}/bin'])) or sys.exit(f'{tool} is not installed')
terminal = next((t for t in (os.environ.get('TERMINAL'), 'ghostty', 'kitty', 'foot', 'alacritty', 'konsole') if t and shutil.which(t)), 'xterm')
subprocess.Popen([terminal, '-e', *command], cwd=folder if os.path.isdir(folder) else home, start_new_session=True,
                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
