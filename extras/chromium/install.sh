#!/bin/bash
# Chromium, Chrome, Brave and Edge take the wallpaper's colour, also while they are open. Dux does that itself, with
# Settings > Theme & Colors > "Chromium browsers"; this switches that on. Dux comes with what lets it do so without a
# password, for those who may use sudo.
#   install.sh undo   switches it off
set -euo pipefail
value=true
[ "${1:-}" != undo ] || value=false

# Earlier versions made a policy file that you could write to, and so could any program of yours. It would also win
# over the one of Dux.
old=()
for file in /etc/{chromium,opt/chrome,brave}/policies/managed/dux.json; do [ ! -e "$file" ] || old+=("$file"); done
[ ${#old[@]} = 0 ] || sudo rm "${old[@]}" || echo "Left in place. Remove with: sudo rm ${old[*]}"

case $(dms ipc call settings set matugenChromiumPolicy $value 2> /dev/null || true) in
    *SUCCESS*) echo "Done. Restart the browser once if nothing changes within a few seconds." ;;
    *) # Dux is not running; it reads this when it starts
        python3 - "$value" <<'PY'
import json, os, sys
path = os.path.expanduser('~/.config/dms/settings.json')
try:
    with open(path) as f:
        settings = json.load(f)
except FileNotFoundError:
    sys.exit(None if sys.argv[1] == 'false' else 'Start Dux once, then run this again.')
settings['matugenChromiumPolicy'] = sys.argv[1] == 'true'
with open(path + '.new', 'w') as f:
    json.dump(settings, f, indent=2)
os.replace(path + '.new', path)
PY
        ;;
esac
