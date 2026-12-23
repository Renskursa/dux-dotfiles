#!/bin/bash
# Tapping Super alone opens the launcher. Installs keyd, which needs your password.
#   install.sh undo   gives Super back; keyd stays
set -euo pipefail
if [ "${1:-}" = undo ]; then
    systemctl --user disable --now niri-keyd-lonesuper
    rm -f ~/.config/systemd/user/niri-keyd-lonesuper.service
    exec systemctl --user daemon-reload
fi
here=$(cd "$(dirname "$0")" && pwd)
command -v keyd > /dev/null || sudo pacman -S --needed keyd
[ -e /etc/keyd/default.conf ] || printf '[ids]\n*\n' | sudo tee /etc/keyd/default.conf > /dev/null
sudo systemctl enable --now keyd
sudo usermod -aG keyd "$USER"
# The group only counts from the next start of the computer. Until then:
for _ in $(seq 30); do [ ! -S /run/keyd.socket ] || break; sleep 0.1; done
sudo setfacl -m "u:$USER:rw" /run/keyd.socket
cp "$here/niri-keyd-lonesuper.service" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable niri-keyd-lonesuper
! systemctl --user is-active -q niri || systemctl --user restart niri-keyd-lonesuper
