#!/bin/bash
# Builds Vencord with the plugin that tells the Discord card which channel is open, and has Vesktop use it.
# Needs git, nodejs and pnpm. Closes Vesktop for a moment. Run it again to update Vencord.
# Discord does not allow changed clients; that is at your own risk.
#   install.sh undo   gives Vesktop its own Vencord back
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
to=$HOME/.local/share/dux-vencord
vesktop=$HOME/.config/vesktop

# Vesktop keeps the folder in state.json, and writes that file itself while it runs.
use() { # the folder, or nothing for its own
    [ -d "$vesktop" ] || { echo "Choose $to/dist in Vesktop yourself: Settings, Vesktop Settings, Vencord Location."; return; }
    local pid; pid=$(readlink "$vesktop/SingletonLock" || true); pid=${pid##*-}
    if [ -n "$pid" ] && grep -qsi vesktop "/proc/$pid/cmdline"; then
        kill "$pid"
        for _ in $(seq 100); do [ -d "/proc/$pid" ] || break; sleep 0.1; done
        [ ! -d "/proc/$pid" ] || { echo "Vesktop does not close. Quit it and run this again."; return 1; }
    else
        pid=
    fi
    python3 - "$vesktop/state.json" "$1" <<'PY'
import json, os, sys
path, folder = sys.argv[1:]
state = json.load(open(path)) if os.path.exists(path) else {}
state.pop('vencordDir', None)
if folder:
    state['vencordDir'] = folder
with open(path + '.new', 'w') as f:
    json.dump(state, f, indent=4)
os.replace(path + '.new', path)
PY
    [ -z "$pid" ] || systemd-run --user --quiet --collect vesktop
}

if [ "${1:-}" = undo ]; then
    use ""
    rm -rf "$to"
    exit
fi
if [ -d "$to/.git" ]; then git -C "$to" pull --ff-only; else git clone --depth 1 https://github.com/Vendicated/Vencord "$to"; fi
mkdir -p "$to/src/userplugins"
cp -r "$here/duxChannel.desktop" "$to/src/userplugins/"
cd "$to"
CI=true pnpm install --frozen-lockfile
pnpm build
use "$to/dist"
