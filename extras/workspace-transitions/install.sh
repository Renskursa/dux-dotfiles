#!/bin/bash
# niri that keeps what the add-on "Workspace transitions" draws between two workspaces; see extras/niri/install.sh.
# Without it that add-on draws nothing. Switch the add-on itself on in Dux, or choose both in the installer.
#   install.sh undo   without it, from the next login on
exec "$(dirname "$(readlink -f "$0")")/../niri/install.sh" "${1:-add}" gap-layers
