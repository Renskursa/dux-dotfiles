#!/bin/bash
# Builds Vencord with the plugin that tells the Discord card which channel is open. Needs git, nodejs and pnpm.
# Run it again to update Vencord. Discord does not allow changed clients; that is at your own risk.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
to=${1:-$HOME/.local/share/dux-vencord}
if [ -d "$to/.git" ]; then git -C "$to" pull --ff-only; else git clone --depth 1 https://github.com/Vendicated/Vencord "$to"; fi
mkdir -p "$to/src/userplugins"
cp -r "$here/duxChannel.desktop" "$to/src/userplugins/"
cd "$to"
pnpm install --frozen-lockfile
pnpm build
echo "Now choose $to/dist in Vesktop: Settings, Vesktop Settings, Vencord Location. Then restart Vesktop."
