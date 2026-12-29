#!/usr/bin/env python3
"""What the Add-ons plugin does.  apply.py COMPOSITOR [ID=FOLDER ...], with every plugin of Dux that is on.

A plugin's niri.kdl, hyprland.lua or mango.conf is included by a file of ours next to Dux's own, in the dms/ folder of
the compositor that is running. Its matugen.toml goes where Dux looks for more templates, once matugen has taken them.
With "removeWhenOff" in plugin.json, what they wrote goes when the plugin is switched off. Prints "colours" when Dux has
to make the colours again, and "say ..." for what you should know.
"""
import hashlib, json, os, re, shutil, subprocess, sys, tempfile, tomllib

CONFIG = os.environ.get('XDG_CONFIG_HOME') or os.path.expanduser('~/.config')
TEMPLATES = CONFIG + '/matugen/dms/configs'
# What Dux gives templates besides matugen's own colours, so that they can be tried. The names are those of Dux.
SHADE = {'hex': '#000000', 'hex_stripped': '000000', 'hex_alpha': '#000000ff', 'hex_alpha_stripped': '000000ff', 'alpha_hex': '#ff000000',
         'alpha_hex_stripped': 'ff000000', 'rgb': 'rgb(0, 0, 0)', 'rgba': 'rgba(0, 0, 0, 1.0)', 'hsl': 'hsl(0, 0%, 0%)', 'hsla': 'hsla(0, 0%, 0%, 1.0)',
         'red': '0', 'green': '0', 'blue': '0', 'alpha': '1.0', 'hue': '0', 'saturation': '0', 'lightness': '0'}
DANK = {f'color{i}': dict.fromkeys(('dark', 'light', 'default'), SHADE) for i in range(16)}
SAMPLE = json.dumps({'dank16': DANK, 'dank16term': DANK, 'image': '/sample.png'})
OFF_TOO = ', removed when off'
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


def about(folder):
    """What a plugin says of itself, or the plugin that it is a part of says"""
    return load(folder + '/plugin.json') or load(os.path.dirname(folder) + '/plugin.json').get('parts', {}).get(os.path.basename(folder), {})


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


def load(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def mistake(templates):
    """What matugen says against these, or nothing when it takes them. One it rejects would stop all of Dux's colours."""
    if not shutil.which('matugen'):
        return ''
    with tempfile.TemporaryDirectory() as tmp:
        # Your own [config] as well, which may name more colours
        own = re.search(r'(?ms)^\[config\].*?(?=^\[templates|\Z)', read(CONFIG + '/matugen/config.toml') or '')
        config, names = (own[0] if own else '[config]') + '\n', []
        for i, template in enumerate(templates.values()):
            files = [(os.path.basename(template['input_path']), os.path.expanduser(template['input_path']))]
            # Dux fills in the hooks as well. Tried as templates of their own, so that nothing runs here.
            for hook in ('pre_hook', 'post_hook'):
                if hook in template:
                    files.append((hook, f'{tmp}/{i}.{hook}'))
                    with open(files[-1][1], 'w') as f:
                        f.write(template[hook])
            for name, file in files:
                config += f'[templates.t{len(names)}]\ninput_path = {json.dumps(file)}\noutput_path = {json.dumps(f"{tmp}/{len(names)}.out")}\n'
                names.append(name)
        with open(f'{tmp}/config.toml', 'w') as f:
            f.write(config)
        done = subprocess.run(['matugen', '-c', f'{tmp}/config.toml', '--import-json-string', SAMPLE, 'color', 'hex', '#6750a4'],
                              capture_output=True, text=True, timeout=30)
    if not done.returncode:
        return ''
    said = re.sub(r'\x1b\[[0-9;]*m', '', done.stdout + done.stderr)
    why = re.search(r'╰─+ (.+)', said) or re.search(r'Error:? *(.+)', said)
    at = re.search(r'\[ t(\d+):(\d+):', said)
    where = f'{names[int(at[1])]}, line {at[2]}: ' if at else ''
    return where + (why[1].strip() if why else 'matugen cannot fill it in')


def colours(plugins):
    wanted = {}
    for plugin, path in plugins:
        text = read(f'{path}/matugen.toml')
        if text is None:
            continue
        text = text.replace('ADDON_DIR', path).replace('CONFIG_DIR', CONFIG)
        # Two plugins may well call theirs the same.
        text = re.sub(r'(?m)^[ \t]*\[templates\.', f'[templates.addon_{plugin}_', text)
        try:
            data = tomllib.loads(text)
            templates = data.pop('templates', {})
            if data:
                raise ValueError('only [templates.NAME] tables belong in it')
            if not templates:
                continue
            digest = hashlib.sha1()
            for template in templates.values():
                template['output_path']
                with open(os.path.expanduser(template['input_path']), 'rb') as f:
                    digest.update(f.read())
            why = mistake(templates)
            if why:
                raise ValueError(why)
        except (ValueError, KeyError, TypeError, AttributeError, OSError, subprocess.SubprocessError) as e:
            say(f'{plugin}: its matugen.toml is left out: {e}')
            continue
        # The digest makes a changed template count as a change.
        note = OFF_TOO if about(path).get('removeWhenOff') else ''
        wanted[f'addon-{plugin}.toml'] = f'# Written by the Add-ons plugin of Dux. Templates: {digest.hexdigest()[:12]}{note}\n{text}'
    changed = False
    for name in os.listdir(TEMPLATES) if os.path.isdir(TEMPLATES) else []:
        if name.startswith('addon-') and name.endswith('.toml') and name not in wanted:
            clear(name)
            changed = True
    for name, text in wanted.items():
        changed = write(f'{TEMPLATES}/{name}', text) or changed
    if changed:
        print('colours')


def clear(name):
    """Takes a plugin's templates out of Dux, and what they wrote if it asked for that and really is off."""
    old = read(f'{TEMPLATES}/{name}') or ''
    plugin = name.removeprefix('addon-').removesuffix('.toml')
    # One that is only broken keeps what it had. So does everything while Dux's list cannot be read.
    on = load(CONFIG + '/dms/plugin_settings.json')
    whole = next((id for id in on if plugin in load(f'{CONFIG}/dms/plugins/{id}/plugin.json').get('parts', {})), plugin)
    if old.split('\n', 1)[0].endswith(OFF_TOO) and on and not (on.get(plugin, {}).get('enabled') and on.get(whole, {'enabled': True}).get('enabled')):
        for template in tomllib.loads(old).get('templates', {}).values():
            try:
                os.remove(os.path.expanduser(template['output_path']))
            except FileNotFoundError:
                pass
    os.remove(f'{TEMPLATES}/{name}')


compositor, plugins = sys.argv[1], [tuple(arg.split('=', 1)) for arg in sys.argv[2:]]
if compositor in COMPOSITORS:
    settings(compositor, plugins)
colours(plugins)
