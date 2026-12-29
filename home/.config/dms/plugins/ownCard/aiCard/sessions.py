"""sessions.py claude,codex,agy,opencode,ollama : what these AI tools are doing, as a line of JSON whenever it changes

It only reads the files that they keep in your home folder (for Ollama, it asks the server which models are loaded).
A tool is one function here. It gives its sessions as: id, name, kind (needs, limit, working, failed, done, loaded),
text, at (when that was, in seconds) and folder.
"""
import glob, json, os, re, sys, time
from datetime import datetime

HOME = os.path.expanduser('~')
AGY = HOME + '/.gemini/antigravity-cli/'
OPENCODE = HOME + '/.local/share/opencode/opencode.db'
STUCK = 30 * 60  # no sign of life for so long: it was closed while it worked

def when(text):
    return datetime.fromisoformat(text).timestamp()

def ask(path, query, *values):
    """The rows of a database that somebody else may be writing to. Of state_5.sqlite, state_6.sqlite, the newest."""
    import sqlite3
    found = sorted(glob.glob(path), key=os.path.getmtime)
    if not found:
        return []
    db = sqlite3.connect(f'file:{found[-1]}?mode=ro', uri=True, timeout=1)
    try:
        return db.execute(query, values).fetchall()
    finally:
        db.close()

def busy(at):
    return 'working' if time.time() - at < STUCK else 'done'

def claude():
    for path in glob.glob(HOME + '/.claude/jobs/*/state.json'):
        try:
            with open(path) as f:
                d = json.load(f)
            at = when(d['updatedAt'])
        except (OSError, ValueError, KeyError):
            continue
        needs, detail = d.get('needs') or '', d.get('detail') or ''
        kind = {'working': 'working', 'blocked': 'needs', 'failed': 'failed'}.get(d.get('state'), 'done')
        if kind == 'needs' and re.search('rate limited|usage limit|hour limit|weekly limit', needs + ' ' + detail, re.I):
            kind = 'limit'
        output = d.get('output') if isinstance(d.get('output'), str) else ''
        text = needs or detail if kind == 'needs' else detail or needs if kind == 'limit' else detail or output
        yield os.path.basename(os.path.dirname(path)), d.get('name'), kind, text, at, d.get('cwd')

def codex():
    for id, name, at, folder in ask(HOME + '/.codex/state_*.sqlite', "select id, coalesce(nullif(name, ''), nullif(title, ''), preview), updated_at_ms / 1000.0, cwd"
                                    " from threads where archived = 0 and thread_source = 'user' order by updated_at_ms desc limit 8"):
        history = HOME + '/.codex/thread_history_*.sqlite'
        turn = ask(history, 'select status from thread_turns where thread_id = ? order by rollout_ordinal desc limit 1', id)
        said = ask(history, "select item_json from thread_items where thread_id = ? and item_type = 'agentMessage' order by rollout_ordinal desc limit 1", id)
        said = json.loads(said[0][0]) if said else {}
        kind = {'inProgress': busy(at), 'failed': 'failed'}.get(turn[0][0] if turn else '', 'needs' if said.get('questions') else 'done')
        yield id, name, kind, said.get('text'), at, folder

def agy():
    for id, name, preview, at, folders in ask(AGY + 'conversation_summaries.db', "select conversation_id, title, preview, last_modified_time, workspace_uris from conversation_summaries"
                                              " where coalesce(parent_conversation_id, '') = '' and not coalesce(killed, 0) order by last_modified_time desc limit 8"):
        # The summary is written when a turn starts, the conversation's own file all the way through.
        at = max([when(at), *map(os.path.getmtime, glob.glob(f'{AGY}conversations/{id}.db*'))])
        step = ask(f'{AGY}conversations/{id}.db', 'select status from steps order by idx desc limit 1')
        step = step[0][0] if step else 0
        kind = 'needs' if step == 9 else 'failed' if step == 7 else busy(at) if step in (1, 2, 8, 11) else 'done'
        yield id, name or preview, kind, preview if name else '', at, next(iter(json.loads(folders or '[]')), '').removeprefix('file://')

def opencode():
    for id, name, at, folder in ask(OPENCODE, 'select id, title, time_updated / 1000.0, directory from session where parent_id is null and time_archived is null order by time_updated desc limit 8'):
        last = ask(OPENCODE, 'select data from message where session_id = ? order by time_created desc limit 1', id)
        said = ask(OPENCODE, "select data from part where session_id = ? and data like '{\"type\":\"text\"%' order by time_created desc limit 1", id)
        last = json.loads(last[0][0]) if last else {}
        error = (last.get('error') or {}).get('name', 'MessageAbortedError')
        kind = 'failed' if error != 'MessageAbortedError' else 'done' if last.get('error') or last.get('time', {}).get('completed') else busy(at)
        yield id, name, kind, json.loads(said[0][0]).get('text') if said else '', at, folder

used = {}
def ollama():
    import urllib.request
    host = os.environ.get('OLLAMA_HOST') or '127.0.0.1:11434'
    host = re.sub(r'^(https?://)?0\.0\.0\.0', r'\g<1>127.0.0.1', host)
    with urllib.request.urlopen((host if '://' in host else 'http://' + host).rstrip('/') + '/api/ps', timeout=2) as r:
        models = json.load(r)['models']
    for m in models:
        # Each use moves the time at which it will be unloaded.
        if used.get(m['name'], ('',))[0] != m['expires_at']:
            used[m['name']] = m['expires_at'], time.time()
        graphics = round(100 * m.get('size_vram', 0) / max(1, m['size']))
        yield m['name'], m['name'], 'loaded', f"{m['size'] / 1e9:.1f} GB in memory, {graphics}% on the graphics card", used[m['name']][1], ''

TOOLS = {f.__name__: f for f in (claude, codex, agy, opencode, ollama)}

def look(tools, last={}):
    for tool in tools:
        try:
            last[tool] = list(TOOLS[tool]())
        except OSError:  # not running
            last[tool] = []
        except Exception:  # in the middle of writing, or a new version of it keeps things elsewhere
            pass
        for id, name, kind, text, at, folder in last.get(tool, []):
            yield {'id': tool + ':' + id, 'tool': tool, 'name': ' '.join(str(name or 'Session').split())[:80], 'kind': kind,
                   'text': ' '.join(str(text or '').split())[:300], 'at': at * 1000, 'folder': folder or ''}

if __name__ == '__main__':
    tools, before = [t for t in sys.argv[1].split(',') if t in TOOLS], None
    while True:
        now = json.dumps(list(look(tools)))
        if now != before:
            print(now, flush=True)
            before = now
        time.sleep(2)
