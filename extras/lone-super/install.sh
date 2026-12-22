#!/bin/bash
# Tapping Super alone opens the launcher. Installs keyd, which needs your password.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
command -v keyd > /dev/null || sudo pacman -S --needed keyd
[ -e /etc/keyd/default.conf ] || printf '[ids]\n*\n' | sudo tee /etc/keyd/default.conf > /dev/null
sudo systemctl enable --now keyd
sudo usermod -aG keyd "$USER"
cp "$here/niri-keyd-lonesuper.service" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable niri-keyd-lonesuper
echo "Done. Log out and in to use it."
