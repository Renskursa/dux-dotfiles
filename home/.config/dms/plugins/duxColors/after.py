#!/usr/bin/env python3
"""After a theme run of Dux, what its templates cannot do alone.  after.py [--new]

  Discord   with Vesktop or Vencord: the theme Dux wrote, kept dark, and read again through one line in Quick CSS
  yours     with --new, every program in ~/.config/dux-colors/ runs with the file of colours
"""
import json, os, re, subprocess, sys, zlib

HOME = os.path.expanduser('~')
CONFIG = os.environ.get('XDG_CONFIG_HOME') or HOME + '/.config'
COLORS = (os.environ.get('XDG_CACHE_HOME') or HOME + '/.cache') + '/dms/dms-colors.json'
DISCORDS = (CONFIG + '/vesktop', CONFIG + '/Vencord')
THEME = '/themes/dank-discord.css'


def write(path, text):
    """Only touches the file when something changed."""
    try:
        with open(path) as f:
            if f.read() == text:
                return
    except OSError:
        pass
    with open(path + '.new', 'w') as f:
        f.write(text)
    os.replace(path + '.new', path)


def discord():
    """Discord stays dark in a light theme, or its own pale text would end up on a pale background. And it only reads the
    theme again when the address in Quick CSS changes."""
    apps = [app for app in DISCORDS if os.path.exists(app + THEME) and os.path.isdir(app + '/settings')]
    if not apps:
        return
    with open(COLORS) as f:
        data = json.load(f)
    dark, light = data['colors']['dark'], data['colors']['light']
    darker = {} if data.get('mode', 'dark') == 'dark' else {v.lower(): dark[k] for k, v in reversed(light.items())}
    for app in apps:
        with open(app + THEME) as f:
            css = re.sub(r'#[0-9a-fA-F]{6}\b', lambda m: darker.get(m[0].lower(), m[0]), f.read())
        write(app + '/themes/dux.css', css)
        path = app + '/settings/quickCss.css'
        line = f'@import url("vencord:///themes/dux.css?v={zlib.crc32(css.encode())}"); /* kept by dux-colors; your own CSS goes below */'
        old = ''
        if os.path.exists(path):
            with open(path) as f:
                old = f.read()
        new = line + '\n' + re.sub(r'^@import url\("vencord:///themes/(dank-discord|dux)\.css.*\n?', '', old, flags=re.M)
        if new != old:
            # In place: Discord watches this very file, a new one under the same name would go unnoticed.
            with open(path, 'w') as f:
                f.write(new)


def yours():
    folder = CONFIG + '/dux-colors'
    for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
        if os.access(f'{folder}/{name}', os.X_OK):
            try:
                subprocess.run([f'{folder}/{name}', COLORS], timeout=30)
            except (OSError, subprocess.SubprocessError) as e:
                print(name, repr(e), file=sys.stderr)


try:
    discord()
except (OSError, ValueError, KeyError) as e:
    print('discord: keeping what is there:', repr(e), file=sys.stderr)
if '--new' in sys.argv[1:] and os.path.exists(COLORS):
    yours()
