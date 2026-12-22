"""games.py [count] : the installed games of Steam and Lutris played last, newest first, as JSON"""
import glob, json, os, re, sqlite3, sys, urllib.parse

# Both from the system's packages or from Flathub.
STEAM = next((p for p in map(os.path.expanduser, ('~/.local/share/Steam', '~/.var/app/com.valvesoftware.Steam/.local/share/Steam')) if os.path.isdir(p + '/steamapps')), '')
LUTRIS = next((p for p in map(os.path.expanduser, ('~/.local/share/lutris', '~/.var/app/net.lutris.Lutris/data/lutris')) if os.path.exists(p + '/pga.db')), '')
TOOLS = re.compile(r'^(Vortex|Mod Organizer|Battle\.net|EA App|Ubisoft Connect|Epic Games|GOG Galaxy|Proton|Steam Linux Runtime|Steamworks|SteamVR|Wallpaper Engine|Blender)\b', re.I)

def read(path):
    try:
        with open(path, errors='replace') as f:
            return f.read()
    except OSError:
        return ''

def installed():
    games = {}
    libraries = [STEAM] + re.findall(r'"path"\s+"(.*?)"', read(STEAM + '/steamapps/libraryfolders.vdf'))
    for library in dict.fromkeys(libraries):
        for path in glob.glob(glob.escape(library) + '/steamapps/appmanifest_*.acf'):
            text = read(path)
            name = re.search(r'"name"\s+"(.*?)"', text)
            state = re.search(r'"StateFlags"\s+"(\d+)"', text)
            if name and state and int(state[1]) & 4 and not TOOLS.match(name[1]):
                games[re.search(r'_(\d+)\.acf$', path)[1]] = name[1]
    return games

def played():
    last = {}
    for path in glob.glob(STEAM + '/userdata/*/config/localconfig.vdf'):
        for app, body in re.findall(r'"(\d+)"\s*\{([^{}]*)', read(path)):
            when = re.search(r'"LastPlayed"\s+"(\d+)"', body)
            minutes = re.search(r'"Playtime"\s+"(\d+)"', body)
            if when and int(when[1]) > last.get(app, (0, 0))[0]:
                last[app] = (int(when[1]), int(minutes[1]) if minutes else 0)
    return last

def art(app, *names):
    folder = f'{STEAM}/appcache/librarycache/{app}'
    for name in names:
        for path in (f'{folder}/{name}', *glob.glob(f'{folder}/*/{name}')):
            if os.path.exists(path):
                return path
    return ''

def tones(path):
    """How light a picture is and how much that varies, both 0 to 1, by what can be seen of it."""
    try:
        from PIL import Image, ImageStat
        with Image.open(path) as im:
            im = im.convert('RGBA').resize((64, 32))
            seen = ImageStat.Stat(im.convert('L'), im.getchannel('A').point(lambda a: 255 if a > 127 else 0))
            return seen.mean[0] / 255, seen.stddev[0] / 255
    except Exception:  # no Pillow, or nothing it can read
        return None

def lift(logo):
    """How much to brighten a logo: a plain dark one turns white, a dark one with detail would become a blob."""
    if logo is None or logo[0] >= 0.3:
        return 0
    return 1 if logo[1] < 0.08 else 0.12

def steam():
    names, last = installed(), played()
    return [{'id': a, 'name': names[a], 'last': last[a][0], 'minutes': last[a][1], 'app': a} for a in names if a in last]

def lutris():
    """Without those it only passes on to Steam"""
    if not LUTRIS:
        return []
    try:
        db = sqlite3.connect(f'file:{urllib.parse.quote(LUTRIS)}/pga.db?mode=ro', uri=True)
        found = db.execute("SELECT id, name, slug, lastplayed, playtime FROM games WHERE installed = 1 AND lastplayed > 0 AND runner != 'steam'").fetchall()
        # Steam has better pictures of the games it knows as well.
        apps = dict(db.execute("SELECT slug, service_id FROM games WHERE service = 'steam'"))
        hidden = {i for i, in db.execute("SELECT game_id FROM games_categories JOIN categories ON category_id = categories.id WHERE name = '.hidden'")}
    except sqlite3.Error:
        return []
    return [{'id': f'lutris:{i}', 'name': name, 'last': last, 'minutes': round((hours or 0) * 60), 'app': apps.get(slug), 'slug': slug}
            for i, name, slug, last, hours in found if i not in hidden and not TOOLS.match(name)]

def entry(game):
    a, slug = game.pop('app'), game.pop('slug', None)
    e = {**game, 'hero': art(a, 'library_hero.jpg', 'header.jpg'), 'logo': art(a, 'logo.png'),
         'icon': next((p for p in glob.glob(f'{STEAM}/appcache/librarycache/{a}/*.jpg') if re.fullmatch(r'[0-9a-f]{40}\.jpg', os.path.basename(p))), ''),
         'poster': art(a, 'library_600x900.jpg', 'library_capsule.jpg')}
    if slug:
        own = lambda *paths: next((p for p in paths if os.path.exists(p)), '')
        e['poster'] = own(f'{LUTRIS}/coverart/{slug}.jpg', f'{LUTRIS}/coverart/{slug}.png') or e['poster']
        e['icon'] = own(f'{os.path.dirname(LUTRIS)}/icons/hicolor/128x128/apps/lutris_{slug}.png') or e['icon']
        # Too small to be seen sharp behind the whole card.
        if not e['hero']:
            e.update(hero=e['poster'], soft=True)
    hero, logo = tones(e['hero']), tones(e['logo'])
    return {**e, 'light': 0 if hero is None else round(max(0, hero[0] - 0.3) / 0.7, 2), 'logoLift': lift(logo)}

recent = {}  # one that is in both, or in one of them twice, counts once
for game in sorted(steam() + lutris(), key=lambda g: -g['last']):
    game['name'] = re.sub('[™®©]', '', game['name']).strip()
    recent.setdefault(game['name'].lower(), game)
print(json.dumps([entry(g) for g in list(recent.values())[:int(sys.argv[1]) if len(sys.argv) > 1 else 3]]))
