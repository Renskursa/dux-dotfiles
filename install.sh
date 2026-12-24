#!/bin/bash
# install.sh           choose what you want; again later to add or remove something
# install.sh --yes     the same without asking: what is suggested, or what you have
# install.sh update    after a git pull; your choices and settings stay
# install.sh undo      takes everything out and puts back what was there before
set -euo pipefail
repo=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
saved=$HOME/.local/state/dux-dotfiles   # what was there before
pending=$saved/layout                   # what dux-look.service still has to do, in niri
dms_files=(.config/dms/settings.json .config/dms/plugin_settings.json .local/state/dms/session.json)
gtk="@import url(\"file://$XDG_RUNTIME_DIR/dux-glass.css\");"
ghostty="config-file = ?$XDG_RUNTIME_DIR/dux-ghostty.conf"
core=(dux-shell niri matugen cava ghostty inotify-tools wl-clipboard python-numpy grim libxres)

# === What there is to choose ===
# key | suggested | name | about it | packages, as command=package where those differ
# A key is a plugin of Dux in home/.config/dms/plugins, a folder in extras/, or has the functions has_KEY, add_KEY and del_KEY.
# needs_KEY says what is missing to have it at all, picked_KEY whether it was chosen, also if it does not work any more.
features=(
    'Cards'
    'mediaCard|on|Music|What is playing, with its lyrics'
    'gamesCard|on|Continue playing|The Steam and Lutris games you played last'
    'gamingCard|on|Now gaming|Temperatures, memory and play time while a game runs'
    'aiCard|on|AI sessions|Which Claude Code, Codex and other sessions wait for you'
    'serversCard|on|Game servers|Who is playing; shows up once you add a server in its settings'
    'discordCard|off|Discord channel|Builds Vencord to read the open channel, and restarts Vesktop. Discord does not allow that: at your own risk|git node=nodejs pnpm'
    'Wallpaper'
    'wallpaperScene|on|Living wallpaper|Light, depth and the weather outside in your wallpaper'
    'depth|off|Depth for your own pictures|The included ones have it. Downloads 7 GB; minutes for each picture without a good graphics card|uv'
    'Desktop'
    'look|on|Bar, dock and colours|Sets up those of Dux like in the pictures. Undo brings back your own'
    'appIcons|on|Matching app icons|In the bar, dock and launcher|git'
    'cursor|on|Cursor in the accent colour|Follows the wallpaper'
    'videoFocus|on|Videos stay bright|Games and videos do not fade when you focus another window'
    'windowEffects|on|Window effects|Windows open and close in fire, frost, rain and more, one for each theme. Choose with dux-effect'
    'workspaceSlide|off|Workspace transitions|Fire, frost, a great wave: each theme draws its own between two workspaces. Builds its own niri, without which nothing is drawn: takes minutes, and again after each niri update|git cargo=rust clang'
    'filesGlass|on|Files on glass|GNOME Files shows your blurred wallpaper behind it, in the colours of the theme. Leave it out if you use another file manager|nautilus'
    'Extras'
    'chromium|off|Browser colours|Chromium, Chrome, Brave and Edge follow the wallpaper. Switches on the setting of Dux for that'
    'spotify|off|Spotify colours|Spotify follows the wallpaper, from its next start. Restarts it; choose this again after a Spotify update'
    'lone-super|off|Launcher on a tap of Super|With keyd, which runs for the whole system|keyd'
    'smooth-focus|off|Gliding focus fade|Builds its own niri, which takes minutes, and again after each niri update|git cargo=rust clang'
)
# Add-ons are plugins of Dux that say so in their plugin.json, and need no line above; see dux-addon --help.
addons=$(python3 -c '
import glob, json, sys
for path in sorted(glob.glob(sys.argv[1] + "/*/plugin.json")):
    p = json.load(open(path))
    if "addon" in p.get("capabilities", []) and p["id"] not in sys.argv[2:]:  # those above have their line
        print(p["id"], "off", *(p[k].replace("|", "/") for k in ("name", "description")), " ".join(p.get("dependencies", [])), sep="|")
' "$repo/home/.config/dms/plugins" "${features[@]%%|*}" || true) # without python3 there are none to offer yet
[ -z "$addons" ] || { features+=('Add-ons'); mapfile -t -O "${#features[@]}" features <<< "$addons"; }

arch() { command -v pacman > /dev/null; }
enabled() { systemctl --user is-enabled -q "$1" 2> /dev/null; }
# In this order: disabling takes away the link to the unit as well, and what is gone cannot be stopped.
off() { systemctl --user stop "$@" || true; systemctl --user disable "$@" || true; }

needs_discordCard() { [ -d ~/.config/vesktop ] || [ -d ~/.var/app/dev.vencord.Vesktop ] || echo Vesktop; }
has_discordCard() { [ -d ~/.local/share/dux-vencord/dist ] && grep -qs dux-vencord ~/.config/vesktop/state.json; }
add_discordCard() { "$repo/extras/discord/install.sh"; }
del_discordCard() { "$repo/extras/discord/install.sh" undo; }

has_depth() { enabled dux-depth; }
add_depth() { systemctl --user enable --now dux-depth; }
del_depth() {
    off dux-depth
    find ~/.local/share/dux-depth -mindepth 1 ! -type l -delete
}

has_look() { grep -qs -e --look "$pending"; }

has_appIcons() { [ -d ~/.local/share/icons/Tela ] || [ -d /usr/share/icons/Tela ]; }
# The icons that ~/.local/share/icons/Dux-Apps builds on. Only Dux shows them.
add_appIcons() {
    ! has_appIcons || return 0
    local t; t=$(mktemp -d)
    trap "rm -rf -- '$t'" EXIT
    git -C "$t" init -q
    git -C "$t" fetch -q --depth 1 https://github.com/vinceliuice/Tela-icon-theme a1fffc5bfab716bd022dd228ee96fe3965cdb33d
    git -C "$t" checkout -q FETCH_HEAD
    "$t/install.sh" -d ~/.local/share/icons
    touch ~/.local/share/icons/Tela/.dux-dotfiles # so it is ours to remove
}
del_appIcons() { [ ! -e ~/.local/share/icons/Tela/.dux-dotfiles ] || rm -r ~/.local/share/icons/Tela{,-dark,-light}; }

has_cursor() { enabled dux-cursor; }
add_cursor() { systemctl --user enable --now dux-cursor; }
del_cursor() {
    off dux-cursor # which puts the old one back
    rm -rf ~/.local/share/dux-cursor ~/.local/share/icons/Dux-Accent-{A,B} ~/.config/niri/accent-cursor.kdl
    ! grep -qs Dux-Accent ~/.icons/default/index.theme || rm ~/.icons/default/index.theme
}

needs_chromium() { command -v chromium google-chrome-stable brave microsoft-edge-stable > /dev/null || echo "Chromium, Chrome, Brave or Edge"; }
# What earlier versions made for browser colours: a file in /etc that you, and so any program of yours, could write to.
old_policies() {
    local f
    for f in /etc/{chromium,opt/chrome,brave}/policies/managed/dux.json; do [ ! -e "$f" ] || echo "$f"; done
}
has_chromium() {
    [ -n "$(old_policies)" ] ||
        python3 -c 'import json, sys; sys.exit(not json.load(open(sys.argv[1])).get("matugenChromiumPolicy"))' ~/.config/dms/settings.json 2> /dev/null
}
spotify_apps() { ls -d {/opt,/usr/share,~/.local/share/spotify-launcher/install/usr/share}/spotify/Apps 2> /dev/null | head -n 1; }
needs_spotify() { [ -n "$(spotify_apps)" ] || echo Spotify; }
has_spotify() { picked_spotify && [ ! -e "$(spotify_apps)/xpui.spa" ]; } # which is back after an update
picked_spotify() { [ -d ~/.config/spicetify/Themes/Dux ]; }
needs_keyboardLight() { [ -e /sys/class/leds/asus::kbd_backlight/kbd_rgb_mode ] || echo "an ASUS TUF laptop"; }
needs_lone-super() { arch || echo Arch; }
has_lone-super() { enabled niri-keyd-lonesuper; }
# These two are patches for one niri, so it is built once with all that is wanted.
niri_with() { [ -e ~/.config/systemd/user/niri.service.d/smooth.conf ] && [ -e ~/.local/lib/niri-smooth/"$1".patch ]; }
own_niri() { "$repo/extras/niri/install.sh" ${want[smooth-focus]:+smooth-opacity} ${want[workspaceSlide]:+gap-layers}; }
needs_smooth-focus() { arch || echo Arch; }
has_smooth-focus() { niri_with smooth-opacity; }
add_smooth-focus() { own_niri; }
del_smooth-focus() { own_niri; }
needs_workspaceSlide() { needs_smooth-focus; }
has_workspaceSlide() { niri_with gap-layers; }
add_workspaceSlide() { own_niri; }
del_workspaceSlide() { own_niri; }

# === What there is now, and what is wanted ===
declare -A has=() want=() needs=() name=() about=() packages=()
keys=() plugins=' '
# Until Dux's templates did it, a service of ours carried the colours on. Who still has it keeps what it did for them.
watcher=$HOME/.config/systemd/user/graphical-session.target.wants/dux-colors.service
carried=

is() { declare -F "$1" > /dev/null; }
plugin() { [ -d "$repo/home/.config/dms/plugins/$1" ]; }
picked() { [[ $plugins = *" $1 "* ]] || { is "picked_$1" && "picked_$1"; }; }
installed() { [ "$(readlink ~/.local/bin/dux-layout)" = "$repo/home/.local/bin/dux-layout" ]; }
# Whether the cards were ever placed, or will be at the next login
settled() { installed && { [ -e "$pending" ] || grep -qs dw_clockcard_1 ~/.config/dms/settings.json; }; }

look_around() { # and --yes if nobody is asked
    local row key suggested title text needed
    if [ -e "$pending" ]; then
        plugins=" $(sed 's/.*--plugins //; s/,/ /g' "$pending") "
    elif settled; then
        plugins=" $(python3 -c 'import json, sys; print(*(k for k, v in json.load(open(sys.argv[1])).items() if v.get("enabled")))' ~/.config/dms/plugin_settings.json || true) "
    fi
    if [ -L "$watcher" ]; then
        carried=1
        ! command -v nautilus > /dev/null || plugins+='filesGlass '
        [ "$(cat ~/.local/state/dux-effect 2> /dev/null)" = off ] || plugins+='windowEffects '
    fi
    for row in "${features[@]}"; do
        [[ $row = *'|'* ]] || continue
        IFS='|' read -r key suggested title text needed <<< "$row"
        keys+=("$key") name[$key]=$title about[$key]=$text packages[$key]=$needed has[$key]= want[$key]= needs[$key]=
        ! is "needs_$key" || needs[$key]=$("needs_$key")
        if ! plugin "$key" || [[ $plugins = *" $key "* ]]; then
            if ! is "has_$key" || "has_$key"; then has[$key]=1; fi
        fi
        [ -z "${needs[$key]}" ] || continue
        want[$key]=${has[$key]}
        # What is suggested, the first time; and what was chosen but did not work out
        if settled; then ! picked "$key" || [ "$suggested$1" = off--yes ] || want[$key]=1
        elif [ "$suggested" = on ]; then want[$key]=1; fi
    done
}

# === The menu, after Dux's own installer ===
if [ -t 1 ]; then
    plain=$'\e[0m' bold=$'\e[1m' main=$'\e[1;36m' accent=$'\e[1;94m' subtle=$'\e[90m' good=$'\e[32m' warn=$'\e[33m' bad=$'\e[31m' eol=$'\e[K'
else
    plain='' bold='' main='' accent='' subtle='' good='' warn='' bad='' eol=''
fi
banner="$main
██████╗ ██████╗ ███████╗
██╔══██╗██╔══██╗██╔════╝
██║  ██║██║  ██║█████╗
██║  ██║██║  ██║██╔══╝
██████╔╝██████╔╝██║
╚═════╝ ╚═════╝ ╚═╝$plain"
title="${main}dux-dotfiles$plain$subtle // The desktop behind your wallpaper$plain"

status() {
    if [ -n "${needs[$1]}" ]; then echo "$subtle– Needs ${needs[$1]}"
    elif [ -n "${want[$1]}" ] && [ -n "${has[$1]}" ]; then echo "$good✓ Already installed"
    elif [ -n "${want[$1]}" ]; then echo "$warn○ Will install"
    elif [ -n "${has[$1]}" ]; then echo "$bad✗ Will remove"
    else echo "$subtle✗ Will skip"; fi
}

draw() { # the number of the row to point at
    local rows cols row key i=0 at=0 first=0 lines=() head=("$title") room
    read -r rows cols < <(stty size)
    for row in "${features[@]}"; do
        if [[ $row != *'|'* ]]; then lines+=("" "$main$row$plain"); continue; fi
        key=${row%%|*}
        if [ "$i" = "$1" ]; then
            at=${#lines[@]}
            lines+=("$accent▶ $(printf %-29s "${name[$key]}")$plain$(status "$key")$plain")
        else
            lines+=("  $(printf %-29s "${name[$key]}")$(status "$key")$plain")
        fi
        i=$((i + 1))
    done
    key=${keys[$1]} room=$((rows - 7))
    if [ "$room" -ge $((${#lines[@]} + 8)) ]; then mapfile -t head <<< "$banner"$'\n'"$title"; fi
    # Too little room: only the part around the row
    if [ ${#lines[@]} -gt "$room" ]; then
        first=$((at - room / 2))
        [ "$first" -le $((${#lines[@]} - room)) ] || first=$((${#lines[@]} - room))
        [ "$first" -ge 0 ] || first=0
    fi
    printf '\e[H'
    printf "%s$eol\n" "${head[@]}" "${lines[@]:first:room}" "$subtle$(printf '─%.0s' $(seq "$cols"))$plain"
    fold -sw "$((cols - 1))" <<< "${about[$key]}" | head -n 2 | sed "s/\$/$eol/"
    printf "$eol\n%s\e[J" "$subtle↑/↓: Navigate, Space: Toggle, ${plain}${main}Enter$plain$subtle: Install, Q: Quit$plain"
}

menu() {
    local at=0 key rest code
    screen='\e[?1049l'
    printf '\e[?1049h\e[?25l\e[?7l' # a screen of its own, without a cursor and without wrapping
    while draw "$at"; do
        # Draws again now and then, as the window may have another size.
        code=0; IFS= read -rsn1 -t 1 key || code=$?
        [ "$code" -le 128 ] || continue
        [ "$code" = 0 ] || exit 1
        if [ "$key" = $'\e' ]; then rest=; IFS= read -rsn2 -t 0.05 rest || true; key+=$rest; fi
        case $key in
            $'\e[A' | $'\eOA' | k) at=$(((at - 1 + ${#keys[@]}) % ${#keys[@]})) ;;
            $'\e[B' | $'\eOB' | j) at=$(((at + 1) % ${#keys[@]})) ;;
            ' ') key=${keys[at]}
                 if [ -n "${want[$key]}" ]; then want[$key]=; elif [ -z "${needs[$key]}" ]; then want[$key]=1; fi ;;
            '') break ;;
            q | Q | $'\e') exit 0 ;;
        esac
    done
    tidy
}

# === Doing it ===
failed=() screen=
# Leaves the terminal as it was, and nothing running
tidy() {
    [ ! -t 1 ] || printf "\e[?7h\e[?25h$screen"
    screen=
    jobs -p | xargs -r kill 2> /dev/null || true
}
# Asks for it once, before anything else is on the screen
password() {
    echo "  Your password is for: $*"
    sudo -v
    while sleep 50 && sudo -nv; do :; done &> /dev/null &
}
# Runs something with its output in the log, and says how it went.
step() {
    local text=$1 pid code=0 i=0 last spin='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'; shift
    printf '\n=== %s\n' "$text" >> "$log"
    (set -e; "$@") >> "$log" 2>&1 < /dev/null &
    pid=$!
    while [ -t 1 ] && kill -0 "$pid" 2> /dev/null; do
        last=$(tail -c 300 "$log" | tr '\r' '\n' | sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' | grep -v '^\s*$' | tail -n 1) || true
        printf '\e[?7l\r  %s %s  %s\e[K\e[?7h' "$main${spin:i++ % 10:1}$plain" "$text" "$subtle${last#=== "$text"}$plain"
        sleep 0.1
    done
    wait "$pid" || code=$?
    [ ! -t 1 ] || printf '\r\e[K'
    if [ "$code" = 0 ]; then echo "  $good✓$plain $text"; else echo "  $bad✗ $text$plain"; failed+=("$text"); fi
}
# The same for what nothing works without
must() {
    local before=${#failed[@]}
    step "$@"
    [ ${#failed[@]} != "$before" ] || return 0
    echo; tail -n 12 "$log"; echo; echo "${bad}That did not work.$plain All of it: $log"
    exit 1
}

add_packages() {
    local all=("${core[@]}") missing=() key p ask=
    for key in "${keys[@]}"; do
        [ -z "${want[$key]}" ] || for p in ${packages[$key]}; do command -v "${p%=*}" > /dev/null || all+=("${p#*=}"); done
    done
    if arch; then mapfile -t missing < <(pacman -T "${all[@]}" | sort -u); else echo "  Not Arch: make sure you have ${all[*]}."; fi
    for key in spotify lone-super; do [ "${want[$key]}" = "${has[$key]}" ] || ask="the extras"; done
    # Removing what earlier versions left in /etc needs it too.
    { [ -z "$carried" ] && [ "${want[chromium]}" = "${has[chromium]}" ]; } || [ -z "$(old_policies)" ] || ask="the extras"
    [ ${#missing[@]} = 0 ] || ask=${missing[*]}
    [ -z "$ask" ] || password "$ask"
    [ ${#missing[@]} = 0 ] || must "Packages" sudo pacman -S --needed --noconfirm "${missing[@]}"
    command -v dms > /dev/null && command -v niri > /dev/null || { echo "Dux and niri are needed: https://duxlabs.dev"; exit 1; }
}

remember() {
    local f
    for f in "${dms_files[@]}"; do [ ! -e ~/"$f" ] || install -D ~/"$f" "$saved/files/$f"; done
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
    retire # before the link to its unit goes
    links -xtype l -delete # of files that are no longer in the repo
    find ~/.config/dms/plugins -type d -empty -delete
    add_line ~/.config/gtk-4.0/gtk.css "$gtk" 1i
    add_line ~/.config/ghostty/config "$ghostty" '$a'
    systemctl --user daemon-reload
    systemctl --user add-wants niri.service dms.service
    systemctl --user enable dux-check dux-look
}
# The service that the templates replaced
retire() {
    [ -L "$watcher" ] || return 0
    off dux-colors
    rm -f "$watcher"
    # What it wrote for Files stays behind if that was not chosen.
    [ -n "${want[filesGlass]:-}" ] || rm -f ~/.config/gtk-4.0/dux-glass.css
}
links() { find ~/.config ~/.local/bin ~/.local/share/dux-* ~/.local/share/icons/Dux-Apps -lname "$repo/home/*" "$@" 2> /dev/null || true; }
add_line() {
    mkdir -p "$(dirname "$1")"
    [ -s "$1" ] || echo > "$1"
    grep -qF "$2" "$1" || sed -i --follow-symlinks "$3 $2" "$1"
}

change() { # add or del, and the key
    if is "$1_$2"; then "$1_$2"
    elif [ "$1" = add ]; then "$repo/extras/$2/install.sh"
    else "$repo/extras/$2/install.sh" undo; fi
}
changes() { is "$1_$2" || [ -d "$repo/extras/$2" ]; }

# Switches plugins on where Dux is running, for a desktop that was set up before they were there. Where Dux is not
# running, arrange() sees to it.
plugins_on() {
    local id
    dms ipc call plugin-scan scan > /dev/null 2>&1 || return 0
    for id in "$@"; do
        for _ in {1..20}; do # a new folder is found a moment after the scan
            case $(dms ipc call plugins enable "$id" 2> /dev/null) in *SUCCESS*) break ;; esac
            sleep 0.25
        done
    done
}

# Once, for a desktop where dux-colors still did all this: the rest of what it did, in Dux's own ways.
carry_over() {
    [ -n "$carried" ] || return 0
    [ -z "${want[chromium]}" ] || [ -z "$(old_policies)" ] || step "${name[chromium]}" change add chromium
    # Where the password could not be asked for, it is still there.
    [ -z "$(old_policies)" ] || echo "  Still in /etc, and writable by you. Remove with: sudo rm $(old_policies | tr '\n' ' ')"
    [ -z "${want[spotify]}" ] || plugins_on spotifyColors
}

# Which plugins are on, and where the cards go if there are new ones. Needs niri's screens, so it may have to wait for a login.
arrange() {
    local key on=(addons duxColors) how=keep
    settled && [ ! -e "$pending" ] && [ -z "${want[look]}" ] || how=scene
    for key in "${keys[@]}"; do
        plugin "$key" && [ -n "${want[$key]}" ] || continue
        on+=("$key")
        [[ $key != *Card ]] || [[ $plugins = *" $key "* ]] || how=scene
    done
    [ -z "${want[spotify]}" ] || on+=(spotifyColors)
    [ -z "${want[look]}" ] || how+=' --look'
    mkdir -p "$saved"
    (IFS=,; echo "LAYOUT=$how --plugins ${on[*]:-none}") > "$pending"
    systemctl --user start dux-look
}

setup() {
    local key arranged=
    look_around "${1:-}"
    if [ "${1:-}" != --yes ]; then
        [ -t 0 ] && [ -t 1 ] || { echo "This asks what you want, so it needs a terminal. Without one: install.sh --yes"; exit 1; }
        menu
    fi
    printf '%s\n' "$banner" "$title" ""
    add_packages
    { settled && [ -z "$carried" ]; } || arranged=1
    installed || must "Remembering your own settings" remember
    must "Files of Dux" dux_defaults
    must "Files and services" link
    plugins_on addons duxColors
    carry_over
    for key in "${keys[@]}"; do
        [ "${want[$key]}" != "${has[$key]}" ] || continue
        ! plugin "$key" && [ "$key" != look ] || arranged=1
        if [ -n "${want[$key]}" ]; then
            [ "$key" = look ] || ! changes add "$key" || step "${name[$key]}" change add "$key"
        elif changes del "$key"; then
            step "Without: ${name[$key]}" change del "$key"
        fi
    done
    [ -z "$arranged" ] || step "Arranging the desktop" arrange

    echo
    if [ ${#failed[@]} = 0 ]; then echo "$good${bold}Setup complete!$plain"; else echo "${warn}Done, except for what is marked above.$plain Choose it again to retry. Why: $log"; fi
    echo
    [ ! -e "$pending" ] || echo "  Log in to niri; the desktop is arranged there."
    [ -z "${want[discordCard]}" ] || has_discordCard || echo "  The Discord card still needs ~/.local/share/dux-vencord/dist: in Vesktop's settings, Vencord Location."
    [ "${want[smooth-focus]}${want[workspaceSlide]}" = "${has[smooth-focus]}${has[workspaceSlide]}" ] || echo "  Log out and in for the niri with your choices."
    printf "  $subtle%-10s$plain %s\n" Super+F10 "themes" Super+F1 "shortcuts" "Yours" "~/.config/niri/local.kdl, which updates never touch" "Change" "run this again"
}

update() {
    installed || { echo "Nothing is installed yet: run install.sh"; exit 1; }
    look_around ""
    # Without a terminal there is nowhere to ask; what needs the password then says what is left to do.
    [ -z "$carried" ] || [ -z "$(old_policies)" ] || [ ! -t 0 ] || password "removing the old browser policy"
    must "Files and services" link
    plugins_on addons duxColors
    carry_over
    [ -z "${want[appIcons]}" ] || step "${name[appIcons]}" add_appIcons
    step "Restarting" systemctl --user try-restart dms dux-cursor dux-depth
    [ -z "$carried" ] || step "Arranging the desktop" arrange
}

put_back() {
    local f app
    systemctl --user stop dms || true # which gives the browsers their own colour back
    retire
    off dux-check dux-look
    links -delete
    sed -i --follow-symlinks '/dux-glass\.css/d' ~/.config/gtk-4.0/gtk.css
    sed -i --follow-symlinks '/dux-ghostty\.conf/d' ~/.config/ghostty/config
    for app in ~/.config/{vesktop,Vencord}; do
        rm -f "$app/themes/dux.css"
        [ ! -e "$app/settings/quickCss.css" ] || sed -i '/kept by dux-colors/d' "$app/settings/quickCss.css"
    done
    # What the services wrote
    rm -rf ~/.config/niri/{window-effects,workspace-motion,video-now}.kdl ~/.config/niri/window-effect.tpl ~/.config/gtk-4.0/dux-glass.css ~/.config/ghostty/dux-light.conf \
        ~/.local/share/dux-depth ~/.local/state/dux-{check,theme,style,effect}.json ~/.local/state/dux-effect "$pending"
    rm -f ~/.config/{niri,hypr,mango}/dms/addons.{kdl,lua,conf} ~/.config/matugen/dms/configs/addon-*.toml
    # What you made stays, next to what is not put back.
    mkdir -p "$saved"
    for f in "${dms_files[@]}" .local/share/dux-themes; do
        [ ! -e ~/"$f" ] || { mkdir -p "$saved/yours/$(dirname "$f")" && mv ~/"$f" "$saved/yours/$f"; }
    done
    [ ! -d "$saved/files" ] || { cp -a "$saved/files/." ~/ && rm -r "$saved/files"; }
    find ~/.config/dms ~/.config/systemd/user ~/.local/share/{dux-colors,icons/Dux-Apps} "$saved" -type d -empty -delete 2> /dev/null || true
    [ ! -d "$saved" ] || mv "$saved" "$saved-$(date +%Y%m%d-%H%M%S)"
    systemctl --user daemon-reload
    [ -z "${NIRI_SOCKET:-}" ] || systemctl --user start dms
}

undo() {
    local key answer
    installed || { echo "Nothing is installed."; exit 1; }
    if [ "${1:-}" != --yes ]; then
        read -rp "Take everything out and put your old files back? [y/N] " answer
        [[ $answer = [yY]* ]] || exit 0
    fi
    look_around ""
    [ -z "$(old_policies)" ] && ! picked_spotify || password "what the extras changed outside your home folder"
    want[smooth-focus]='' want[workspaceSlide]=''
    for key in "${keys[@]}"; do
        # What was left half done goes as well.
        if ! changes del "$key" || { ! picked "$key" && ! "has_$key"; }; then continue; fi
        step "Without: ${name[$key]}" change del "$key"
    done
    must "Your old files" put_back
    echo; echo "Everything is as before. The packages are still there."
    ! compgen -G "$saved-*" > /dev/null || echo "Themes and settings that you made are in $(ls -d "$saved"-* | tail -n 1)."
}

[ $EUID != 0 ] || { echo "Run this as yourself, not as root."; exit 1; }
log=$(mktemp -t dux-dotfiles-XXXXXX.log)
trap tidy EXIT
trap 'tidy; trap - EXIT; kill 0' INT
case ${1:-} in
    '' | --yes) setup "$@" ;;
    update) update ;;
    undo) undo "${2:-}" ;;
    *) sed -n '2,5s/^# //p' "$0"; exit 1 ;;
esac
