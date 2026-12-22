#!/bin/bash
# install.sh           everything: packages, files, services, and the look of Dux
# install.sh update    files and services only, after a git pull; your own settings stay
# install.sh undo      takes it all out again and puts back what was there before
set -euo pipefail
repo=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
saved=$HOME/.local/state/dux-dotfiles   # what was there before
dms_files=(.config/dms/settings.json .config/dms/plugin_settings.json .local/state/dms/session.json)
gtk="@import url(\"file://$XDG_RUNTIME_DIR/dux-glass.css\");"
ghostty="config-file = ?$XDG_RUNTIME_DIR/dux-ghostty.conf"

ask() { local answer; read -rp "$1 [y/N] " answer; [[ $answer = [yY]* ]]; }

packages() {
    local need=(dux-shell niri matugen cava ghostty nautilus inotify-tools wl-clipboard python-numpy grim libxres) missing=()
    if command -v pacman > /dev/null; then
        mapfile -t missing < <(pacman -T "${need[@]}" || true)
        [ ${#missing[@]} = 0 ] || sudo pacman -S --needed "${missing[@]}"
    else
        echo "Not Arch: make sure you have ${need[*]}."
    fi
    command -v dms > /dev/null && command -v niri > /dev/null || { echo "Dux and niri are needed: https://duxlabs.dev"; exit 1; }
}

# The icons that ~/.local/share/icons/Dux-Apps builds on. Only Dux shows them.
icons() {
    [ ! -d ~/.local/share/icons/Tela ] && [ ! -d /usr/share/icons/Tela ] || return 0
    local t; t=$(mktemp -d)
    git -C "$t" init -q
    git -C "$t" fetch -q --depth 1 https://github.com/vinceliuice/Tela-icon-theme a1fffc5bfab716bd022dd228ee96fe3965cdb33d &&
        git -C "$t" checkout -q FETCH_HEAD && "$t/install.sh" -d ~/.local/share/icons > /dev/null 2>&1 ||
        echo "Could not get the Tela icons; every app shows its own logo until the next ./install.sh update."
    rm -rf -- "$t"
}

# Dux's own files for niri and Ghostty, where there are none yet
dux_defaults() {
    [ -e ~/.config/niri/dms/binds.kdl ] && [ -e ~/.config/ghostty/config ] && return
    local t; t=$(mktemp -d)
    HOME=$t XDG_CONFIG_HOME=$t/.config dms setup headless --compositor niri --terminal ghostty
    mkdir -p ~/.config
    cp -rn "$t/.config/." ~/.config/
    rm -r -- "$t"
}

# Every file in home/ becomes a link in your home folder. What was there moves to $saved.
link() {
    local f to into
    while read -r f; do
        to=$HOME/$f
        [ "$(readlink "$to")" = "$repo/home/$f" ] && continue
        mkdir -p "$(dirname "$to")"
        if [ -e "$to" ] || [ -L "$to" ]; then
            into=$saved/files
            [ ! -e "$into/$f" ] || into=$saved/later-$(date +%Y%m%d-%H%M%S)
            mkdir -p "$(dirname "$into/$f")"
            mv "$to" "$into/$f"
        fi
        ln -s "$repo/home/$f" "$to"
    done < <(cd "$repo/home" && find . -type f -printf '%P\n')
    links -xtype l -delete # of files that are no longer in the repo
    find ~/.config/dms/plugins -type d -empty -delete
    add ~/.config/gtk-4.0/gtk.css "$gtk" 1i
    add ~/.config/ghostty/config "$ghostty" '$a'
}
links() { find ~/.config ~/.local/bin ~/.local/share/dux-* ~/.local/share/icons/Dux-Apps -lname "$repo/home/*" "$@" 2> /dev/null || true; }
add() {
    mkdir -p "$(dirname "$1")"
    [ -s "$1" ] || echo > "$1"
    grep -qF "$2" "$1" || sed -i --follow-symlinks "$3 $2" "$1"
}

services() {
    systemctl --user daemon-reload
    systemctl --user add-wants niri.service dms.service
    systemctl --user enable dux-check
    systemctl --user enable --now dux-cursor dux-colors
}

look() {
    local f
    for f in "${dms_files[@]}"; do
        [ ! -e ~/"$f" ] || [ -e "$saved/files/$f" ] || install -D ~/"$f" "$saved/files/$f"
    done
    if [ -n "${NIRI_SOCKET:-}" ]; then
        ~/.local/bin/dux-layout scene --look "$repo/look.json"
    else
        echo "Log in to niri and run:  dux-layout scene --look $repo/look.json"
    fi
    if command -v uv > /dev/null || command -v pacman > /dev/null; then
        if ask "Depth for your own wallpapers as well? Downloads about 7 GB, and takes minutes for each wallpaper without a good graphics card."; then
            command -v uv > /dev/null || sudo pacman -S --needed uv
            systemctl --user enable --now dux-depth
        fi
    fi
}

undo() {
    systemctl --user disable --now dux-cursor dux-colors dux-check dux-depth 2> /dev/null || true
    systemctl --user stop dms 2> /dev/null || true
    links -delete
    sed -i --follow-symlinks '/dux-glass\.css/d' ~/.config/gtk-4.0/gtk.css
    sed -i --follow-symlinks '/dux-ghostty\.conf/d' ~/.config/ghostty/config
    [ ! -d "$saved/files" ] || cp -a "$saved/files/." ~/
    [ ! -d "$saved" ] || mv "$saved" "$saved-$(date +%Y%m%d-%H%M%S)"
    systemctl --user daemon-reload
    [ -z "${NIRI_SOCKET:-}" ] || systemctl --user start dms
    echo "Everything is as before. Wallpaper layers and models are still in ~/.local/share/dux-depth, the Tela icons in ~/.local/share/icons."
}

[ $EUID != 0 ] || { echo "Run this as yourself, not as root."; exit 1; }
mkdir -p "$saved"
case ${1:-} in
    '') packages; dux_defaults; icons; link; services; look; echo "Done. Shortcuts: Super+F1. Themes: Super+F10. Your own niri settings go in ~/.config/niri/local.kdl." ;;
    update) icons; link; services; systemctl --user try-restart dms dux-cursor dux-colors dux-depth ;;
    undo) undo ;;
    *) sed -n '2,4s/^# //p' "$0"; exit 1 ;;
esac
