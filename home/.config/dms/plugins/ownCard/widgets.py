"""What the widgets on the desktop are, for dux-theme and dux-layout"""
import glob, json, os, re

with open(os.path.dirname(os.path.realpath(__file__)) + '/plugin.json') as f:
    NAMES = {kind: about['name'] for kind, about in json.load(f)['parts'].items()}
KINDS = {name: kind for kind, name in NAMES.items()}
FOLDER = os.path.expanduser('~/.config/dms/widgets')
for path in glob.glob(FOLDER + '/*.qml'):  # copies of them
    with open(path) as f:
        if found := re.search(r'^// widget: (\w+)$', f.read(), re.M):
            KINDS.setdefault(os.path.basename(path)[:-4], found[1])

def kind(widget):
    """mediaCard and so on, or what Dux calls it"""
    return KINDS.get(widget.get('config', {}).get('widget')) or widget['widgetType']

def there(widget):
    """Whether it can be drawn; one may have been deleted since, or be of somebody else"""
    return widget['widgetType'] != 'ownCard' or os.path.exists(f"{FOLDER}/{widget.get('config', {}).get('widget')}.qml")

def renewed(data):
    """Settings from when each card was a plugin of its own"""
    for part in (data, data.get('settings'), data.get('state')) if isinstance(data, dict) else ():
        if part is not data:
            renewed(part)
            continue
        for key in 'desktopWidgetInstances', 'lockScreenWidgetInstances':
            for i in data.get(key) or []:
                config = i.setdefault('config', {})
                if i['widgetType'] in NAMES:
                    config['widget'], i['widgetType'] = NAMES[i['widgetType']], 'ownCard'
                elif i['widgetType'] == 'ownCard' and 'widget' not in config and 'code' in config:
                    config['widget'] = config.pop('code')
    return data
