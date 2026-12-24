#!/bin/bash
# niri with a gliding focus fade; see extras/niri/install.sh.
#   install.sh undo   without it, from the next login on
exec "$(dirname "$(readlink -f "$0")")/../niri/install.sh" "${1:-add}" smooth-opacity
