#!/bin/bash
# Builds a niri with patches of ours next to the normal one, for Arch and its relatives. Needs git, rust and clang, and minutes.
# After a niri update the normal one is used until you run ~/.local/lib/niri-smooth/rebuild.
#   install.sh PATCH...      exactly these, of smooth-opacity and gap-layers; none: back to the normal niri
#   install.sh add PATCH     this one as well
#   install.sh undo PATCH    without this one
# All from the next login on.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
lib=$HOME/.local/lib/niri-smooth conf=$HOME/.config/systemd/user/niri.service.d/smooth.conf
patches=(smooth-opacity gap-layers)
declare -A now=() want=()
for p in "${patches[@]}"; do [ ! -e "$lib/$p.patch" ] || [ ! -e "$conf" ] || now[$p]=1; done
case ${1:-} in
    add | undo) for p in "${!now[@]}"; do want[$p]=1; done
                for p in "${@:2}"; do if [ "$1" = add ]; then want[$p]=1; else unset "want[$p]"; fi; done ;;
    *) for p in "$@"; do want[$p]=1; done
       # Asked for once for each of them, and they are built together.
       [ "$(printf '%s\n' "${!now[@]}" | sort)" != "$(printf '%s\n' "${!want[@]}" | sort)" ] || exit 0 ;;
esac
if [ ${#want[@]} = 0 ]; then
    rm -rf "${lib:?}" "$conf"
    exec systemctl --user daemon-reload
fi
# Made next to the one there is, which stays if this fails.
mkdir -p "$(dirname "$lib")" "$(dirname "$conf")"
new=$(mktemp -d "$lib.XXXXXX")
trap 'rm -rf -- "${new:?}"' EXIT
cp "$here"/{start,rebuild,libdisplay-info-0.4.patch} "$new/"
for p in "${!want[@]}"; do cp "$here/$p.patch" "$new/"; done
"$new/rebuild" --all
rm -rf "${lib:?}"
mv "$new" "$lib"
cp "$here/smooth.conf" "$conf"
systemctl --user daemon-reload
