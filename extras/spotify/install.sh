#!/bin/bash
# Spotify takes the wallpaper's colours, each time it starts. Uses spicetify, downloaded if you do not have it, and lets
# you write to Spotify's folder, which needs your password. Closes Spotify for a moment. The colours come from Dux,
# through its plugin "Colours and icons".
# A Spotify update undoes this; run it again.
#   install.sh undo   puts Spotify back
set -euo pipefail
own=$HOME/.local/share/dux-colors/spicetify-cli
settings=$HOME/.config/spicetify
rest=$HOME/.local/share/dux-colors/spotify-rest # what spicetify forgets to put back
for spotify in /opt/spotify /usr/share/spotify ~/.local/share/spotify-launcher/install/usr/share/spotify ''; do [ ! -d "$spotify/Apps" ] || break; done
[ -n "$spotify" ] || { echo "Spotify is not here, or has not been started yet."; exit 1; }

reopen=
if pid=$(pgrep -o -u "$USER" -x spotify); then
    kill "$pid"
    for _ in $(seq 100); do [ -d "/proc/$pid" ] || break; sleep 0.1; done
    [ ! -d "/proc/$pid" ] || { echo "Spotify does not close. Quit it and run this again."; exit 1; }
    reopen=$(command -v spotify || command -v spotify-launcher)
fi
trap '[ -z "$reopen" ] || systemd-run --user --quiet --collect "$reopen"' EXIT

if [ "${1:-}" = undo ]; then
    cli=$(command -v spicetify || echo "$own/spicetify")
    case $(dms ipc call coloursAndIcons disable spotifyColors 2> /dev/null || true) in
        *SUCCESS*) ;;
        *) # Dux is not running; left on, it would make the theme again
            python3 - <<'PY_OFF'
import json, os
path = os.path.expanduser('~/.config/dms/plugin_settings.json')
if os.path.exists(path):
    with open(path) as f:
        plugins = json.load(f)
    if 'spotifyColors' in plugins:
        plugins['spotifyColors']['enabled'] = False
        with open(path + '.new', 'w') as f:
            json.dump(plugins, f, indent=2)
        os.replace(path + '.new', path)
PY_OFF
            ;;
    esac
    # After an update there is nothing left to put back.
    [ -e "$spotify/Apps/xpui.spa" ] || { "$cli" -n restore && cp -rn "$rest/." "$spotify/Apps/"; }
    rm -rf "$settings/Themes/Dux" "$rest"
    [ ! -d "$own" ] || rm -rf "$own" "$settings" ~/.local/state/spicetify
    [ -O "$spotify" ] || sudo setfacl -R -x "u:$USER" "$spotify"
    exit
fi

# Always the newest, as each Spotify needs its own. Someone else's spicetify is left alone.
if ! command -v spicetify > /dev/null; then
    t=$(mktemp -d)
    read -r url sum < <(curl -fsSL https://api.github.com/repos/spicetify/cli/releases/latest | python3 -c '
import json, platform, sys
arch = {"x86_64": "amd64", "aarch64": "arm64"}[platform.machine()]
print(*next((a["browser_download_url"], a["digest"].removeprefix("sha256:")) for a in json.load(sys.stdin)["assets"] if a["name"].endswith(f"linux-{arch}.tar.gz")))')
    curl -fsSL "$url" -o "$t/spicetify.tar.gz"
    sha256sum -c <<< "$sum  $t/spicetify.tar.gz"
    rm -rf "$own"
    mkdir -p "$own"
    tar -xzf "$t/spicetify.tar.gz" -C "$own"
    rm -r "$t"
fi
[ -w "$spotify/Apps" ] || sudo setfacl -R -m "u:$USER:rwX" "$spotify"
if [ -e "$spotify/Apps/xpui.spa" ]; then
    rm -rf "$rest"
    mkdir -p "$rest"
    find "$spotify/Apps" -maxdepth 1 -type f ! -name '*.spa' -exec cp -t "$rest" {} +
fi

theme=$settings/Themes/Dux
mkdir -p "$theme"
[ -e "$theme/user.css" ] || : > "$theme/user.css"
dms ipc call plugin-scan scan > /dev/null 2>&1 || true
for _ in $(seq 20); do # a new folder is found a moment after the scan
    dms ipc call plugins enable coloursAndIcons > /dev/null 2>&1 || true
    case $(dms ipc call coloursAndIcons enable spotifyColors 2> /dev/null || true) in *SUCCESS*) break ;; esac
    sleep 0.25
done
for _ in $(seq 150); do [ -s "$theme/color.ini" ] && break; sleep 0.2; done
[ -s "$theme/color.ini" ] || { echo "Dux has not made the colours yet. Log in to niri, with the Add-ons plugin on, and run this again."; exit 1; }

spicetify=$(command -v spicetify || echo "$own/spicetify")
# -n: never restart Spotify.
"$spicetify" -n config spotify_path "$spotify" current_theme Dux color_scheme dux
if [ -e "$spotify/Apps/xpui.spa" ]; then "$spicetify" -n backup apply; else "$spicetify" -n apply; fi
cp "$theme/color.ini" "$theme/applied.ini"
echo "Spotify is patched."
