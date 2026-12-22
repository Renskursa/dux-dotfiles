#!/bin/bash
# Chromium, Chrome and Brave take the wallpaper's colour, also while they are open. They only allow that through a
# policy, so this makes one file for each in /etc that dux-colors may write. Needs your password.
#   install.sh undo   removes it
set -euo pipefail
for browser in chromium:/etc/chromium google-chrome-stable:/etc/opt/chrome brave:/etc/brave; do
    file=${browser#*:}/policies/managed/dux.json
    if [ "${1:-}" = undo ]; then
        [ ! -e "$file" ] || sudo rm "$file"
    elif command -v "${browser%%:*}" > /dev/null; then
        sudo mkdir -p "${file%/*}"
        echo '{}' | sudo install -m 644 -o "$USER" /dev/stdin "$file"
    fi
done
systemctl --user try-restart dux-colors
echo "Done. Restart the browser once if nothing changes within a few seconds."
