#!/usr/bin/env python3
"""What the Add-ons plugin does.  apply.py COMPOSITOR [ID=FOLDER ...], with every plugin of Dux that is on.

A plugin's niri.kdl, hyprland.lua or mango.conf is included by a file of ours next to Dux's own, in the dms/ folder of
the compositor that is running. Its matugen.toml goes where Dux looks for more templates. Prints "colours" when Dux has
to make the colours again, and "say ..." for what you should know.
"""
import hashlib, json, os, re, shutil, subprocess, sys, tomllib

CONFIG = os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config')
TEMPLATES = CONFIG + '/matugen/dms/configs'
# compositor: its folder, its main file, a plugin's file, how ours includes that, a comment, the line the main file needs
COMPOSITORS = {
    'niri': ('niri', 'config.kdl', 'niri.kdl', 'include optional=true "{}"', '//', 'include optional=true "dms/addons.kdl"'),
    'hyprland': ('hypr', 'hyprland.lua', 'hyprland.lua', 'do local ok, why = pcall(dofile, "{}"); if not ok then print(why) end end', '--', 'require("dms.addons")'),
    'mango': ('mango', 'config.conf', 'mango.conf', 'source={}', '#', 'source=./dms/addons.conf'),
}


def say(text):
    print('say', ' '.join(str(text).split()))


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def write(path, text):
    """Only touches the file when something changed. Returns whether it did."""
    if read(path) == text:
        return False
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + '.new', 'w') as f:
        f.write(text)
    os.replace(path + '.new', path)
    return True


def valid(main):
    """Whether niri takes its config. Also true when that cannot be asked."""
    if not shutil.which('niri') or not os.path.exists(main):
        return True
    return subprocess.run(['niri', 'validate', '-c', main], capture_output=True).returncode == 0


def included(compositor, name):
    try:
        done = subprocess.run(['dms', 'config', 'resolve-include', compositor, name], capture_output=True, text=True, timeout=10)
        return json.loads(done.stdout)['included']
    except (OSError, ValueError, KeyError, subprocess.SubprocessError):
        return True  # no way to tell, so no nagging


def settings(compositor, plugins):
    folder, main, theirs, include, comment, needed = COMPOSITORS[compositor]
    main = f'{CONFIG}/{folder}/{main}'
    name = 'addons.' + main.rsplit('.', 1)[1]
    target = f'{CONFIG}/{folder}/dms/{name}'
    files = [(plugin, f'{path}/{theirs}') for plugin, path in plugins if os.path.isfile(f'{path}/{theirs}')]
    if not files and not os.path.exists(target):
        return

    def put(some):
        return write(target, f'{comment} Written by the Add-ons plugin of Dux.\n' + ''.join(include.format(file) + '\n' for _, file in some))

    was_valid = compositor != 'niri' or valid(main)
    # A config that niri rejects would be its default one at the next login.
    if put(files) and was_valid and compositor == 'niri' and not valid(main):
        good = []
        for plugin, file in files:
            put(good + [(plugin, file)])
            if valid(main):
                good.append((plugin, file))
            else:
                say(f'{plugin}: niri rejects its niri.kdl, so it is left out. Why: niri validate')
        put(good)
    if files and not included(compositor, name):
        say(f'Add this line to {main}: {needed}')


def colours(plugins):
    wanted = {}
    for plugin, path in plugins:
        text = read(f'{path}/matugen.toml')
        if text is None:
            continue
        text = text.replace('ADDON_DIR', path).replace('CONFIG_DIR', CONFIG)
        # One mistake here would stop all of Dux's colours, so what can be checked is.
        try:
            data = tomllib.loads(text)
            templates = data.pop('templates', {})
            if data:
                raise ValueError('only [templates.NAME] tables belong in it')
            if not templates:
                continue
            inputs = [os.path.expanduser(t['input_path']) for t in templates.values() if t['output_path']]
            digest = hashlib.sha1()
            for source in inputs:
                with open(source, 'rb') as f:
                    digest.update(f.read())
        except (ValueError, KeyError, TypeError, AttributeError, OSError) as e:
            say(f'{plugin}: its matugen.toml is left out: {e!r}')
            continue
        # Two plugins may well call theirs the same. The digest makes a changed template count as a change.
        text = re.sub(r'(?m)^[ \t]*\[templates\.', f'[templates.addon_{plugin}_', text)
        wanted[f'addon-{plugin}.toml'] = f'# Written by the Add-ons plugin of Dux. Templates: {digest.hexdigest()[:12]}\n{text}'
    changed = False
    for name in os.listdir(TEMPLATES) if os.path.isdir(TEMPLATES) else []:
        if name.startswith('addon-') and name.endswith('.toml') and name not in wanted:
            os.remove(f'{TEMPLATES}/{name}')
            changed = True
    for name, text in wanted.items():
        changed = write(f'{TEMPLATES}/{name}', text) or changed
    if changed:
        print('colours')


compositor, plugins = sys.argv[1], [tuple(arg.split('=', 1)) for arg in sys.argv[2:]]
if compositor in COMPOSITORS:
    settings(compositor, plugins)
colours(plugins)
