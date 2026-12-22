#!/bin/bash
# Builds niri with a gliding focus fade next to the normal one, for Arch and its relatives. Needs git, rust and clang.
# After a niri update the normal one is used until you run ~/.local/lib/niri-smooth/rebuild.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p ~/.local/lib/niri-smooth ~/.config/systemd/user/niri.service.d
cp "$here"/{start,rebuild,*.patch} ~/.local/lib/niri-smooth/
~/.local/lib/niri-smooth/rebuild
cp "$here/smooth.conf" ~/.config/systemd/user/niri.service.d/
systemctl --user daemon-reload
