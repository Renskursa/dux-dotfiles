#!/bin/bash
# install.sh           choose what you want; again later to add or remove something
# install.sh --yes     the same without asking: what is suggested, or what you have
# install.sh list      what there is, and what of it you have
# install.sh add NAME...      only this, and nothing else changes; works without installing the rest
# install.sh remove NAME...   takes only this out again
# install.sh parts     the menu, for choosing such single things instead of the whole desktop
# install.sh update    after a git pull; your choices and settings stay
# install.sh undo      takes everything out and puts back what was there before
set -euo pipefail
repo=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
saved=$HOME/.local/state/dux-dotfiles   # what was there before
pending=$saved/layout                   # what dux-look.service still has to do, in niri
parts=$saved/parts                      # what is here without the rest, a key on each line
single=                                 # whether that is how we work now
dms_files=(.config/dms/settings.json .config/dms/plugin_settings.json .local/state/dms/session.json)
gtk="@import url(\"file://$XDG_RUNTIME_DIR/dux-glass.css\");"
ghostty="config-file = ?$XDG_RUNTIME_DIR/dux-ghostty.conf"
layout=$repo/home/.local/bin/dux-layout
core=(dux-shell niri matugen cava ghostty inotify-tools wl-clipboard python-numpy grim libxres)

# === What there is to choose ===
# key | suggested | name | about it | packages, as command=package where those differ
# A key is a plugin of Dux in home/.config/dms/plugins or a part of one, a folder in extras/, or has the functions has_KEY, add_KEY and del_KEY.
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
    'calmWorkspaces|on|Calm workspaces|They glide past without a bounce, and the living wallpaper stays where it is'
    'workspaceSlide|off|Workspace transitions|Fire, frost, a great wave: each theme draws its own between two workspaces. Builds its own niri, without which nothing is drawn: takes minutes, and again after each niri update|git cargo=rust clang'
    'filesGlass|on|Files on glass|GNOME Files shows your blurred wallpaper behind it, in the colours of the theme. Leave it out if you use another file manager|nautilus'
    'terminalColors|off|cava and btop colours|They take the colours of the theme. Choose the theme dux in each, once'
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

has_look() { [ -e "$saved/look.json" ] || grep -qs -e --look "$pending"; }
add_look() { "$layout" keep --look; }
del_look() { "$layout" keep --look back; }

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
needs_lone-super() { arch || echo Arch; }
has_lone-super() { enabled niri-keyd-lonesuper; }
# These two are patches for one niri, so it is built once with all that is wanted.
niri_with() { [ -e ~/.config/systemd/user/niri.service.d/smooth.conf ] && [ -e ~/.local/lib/niri-smooth/"$1".patch ]; }
own_niri() {
    local with=()
    ! patched smooth-focus smooth-opacity || with+=(smooth-opacity)
    ! patched workspaceSlide gap-layers || with+=(gap-layers)
    "$repo/extras/niri/install.sh" "${with[@]}"
}
# Wanted, or put there with the script in extras/ and so not ours to take away
patched() { [ -n "${want[$1]}" ] || { [ -n "$single" ] && [ -z "${has[$1]}" ] && niri_with "$2"; }; }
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
folder_of() { (cd "$repo/home/.config/dms/plugins" && find . -mindepth 1 -maxdepth 2 -type d -name "$1" -printf '%P\n'); }
plugin() { [ -n "$(folder_of "$1")" ]; }
wholes=(themesAndWallpaper coloursAndIcons windowsAndWorkspaces ownCard) # the plugins with parts
picked() { [[ $plugins = *" $1 "* ]] || { is "picked_$1" && "picked_$1"; }; }
listed() { grep -qxs "$1" "$parts"; }
installed() { [ "$(readlink ~/.local/bin/dux-layout)" = "$repo/home/.local/bin/dux-layout" ]; }
# Whether the cards were ever placed, or will be at the next login
settled() { installed && { [ -e "$pending" ] || grep -qs dw_clockcard_1 ~/.config/dms/settings.json; }; }

look_around() { # and --yes if nobody is asked
    local row key suggested title text needed
    if [ -e "$pending" ]; then
        plugins=" $(sed 's/.*--plugins //; s/,/ /g' "$pending") "
    elif settled || [ -s "$parts" ]; then
        plugins=" $(python3 -c '
import glob, json, sys
on = json.load(open(sys.argv[1]))
of = {part: p["id"] for p in map(json.load, map(open, glob.glob(sys.argv[2] + "/*/plugin.json"))) for part in p.get("parts", {})}
print(*(k for k, v in on.items() if v.get("enabled") and on.get(of.get(k), v).get("enabled", True)))' ~/.config/dms/plugin_settings.json "$repo/home/.config/dms/plugins" || true) "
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
        if [ -n "$single" ]; then # only what we put there is ours to take away
            if listed "$key"; then has[$key]=1; else has[$key]=; fi
            want[$key]=${has[$key]}
            continue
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

# Files of home/, by name on stdin, become links in your home folder. What was there moves to $saved.
link_these() {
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
    done
}
link() {
    link_these < <(cd "$repo/home" && find . -type f -printf '%P\n')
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
    [ -z "${want[spotify]}" ] || plugin_on spotifyColors
}

# Which plugins are on, and where the cards go if there are new ones. Needs niri's screens, so it may have to wait for a login.
arrange() {
    local key on=(addons duxColors "${wholes[@]}") how=keep look=
    # Only when it is new: once it is there you may have changed it.
    [ -z "${want[look]}" ] || { [ -n "${has[look]}" ] && ! grep -qs -e --look "$pending"; } || look=' --look'
    settled && [ ! -e "$pending" ] && [ -z "$look" ] || how=scene
    for key in "${keys[@]}"; do
        plugin "$key" && [ -n "${want[$key]}" ] || continue
        on+=("$key")
        [[ $key != *Card ]] || [[ $plugins = *" $key "* ]] || how=scene
    done
    [ -z "${want[spotify]}" ] || on+=(spotifyColors)
    how+=$look
    mkdir -p "$saved"
    (IFS=,; echo "LAYOUT=$how --plugins ${on[*]:-none}") > "$pending"
    systemctl --user start dux-look
}

setup() {
    local key arranged=
    relight
    look_around "${1:-}"
    if [ "${1:-}" != --yes ]; then
        [ -t 0 ] && [ -t 1 ] || { echo "This asks what you want, so it needs a terminal. Without one: install.sh --yes"; exit 1; }
        menu
    fi
    printf '%s\n' "$banner" "$title" ""
    add_packages
    { settled && [ -z "$carried" ]; } || arranged=1
    [ ! -e "$parts" ] || must "What was here by itself" join
    installed || must "Remembering your own settings" remember
    must "Files of Dux" dux_defaults
    must "Files and services" link
    ! settled || unite
    plugins_on addons "${wholes[@]}"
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
    for key in "${keys[@]}"; do [ -n "${want[$key]}" ] || unwritten "$key"; done

    echo
    if [ ${#failed[@]} = 0 ]; then echo "$good${bold}Setup complete!$plain"; else echo "${warn}Done, except for what is marked above.$plain Choose it again to retry. Why: $log"; fi
    echo
    [ ! -e "$pending" ] || echo "  Log in to niri; the desktop is arranged there."
    [ -z "${want[discordCard]}" ] || has_discordCard || echo "  The Discord card still needs ~/.local/share/dux-vencord/dist: in Vesktop's settings, Vencord Location."
    [ "${want[smooth-focus]}${want[workspaceSlide]}" = "${has[smooth-focus]}${has[workspaceSlide]}" ] || echo "  Log out and in for the niri with your choices."
    printf "  $subtle%-10s$plain %s\n" Super+F10 "themes" Super+F1 "shortcuts" "Yours" "~/.config/niri/local.kdl, which updates never touch" "Change" "run this again"
}

# Of these plugins, those with parts and the parts themselves are on again. Dux stands still for it, as one that runs does
# not find files that are new in a folder it knows.
combine() {
    local id on=
    for id in "$@"; do [[ $(folder_of "$id") != */* && " ${wholes[*]} " != *" $id "* ]] || on+=,$id; done
    [ -z "$on" ] || "$layout" keep --on "${on#,}"
}
# Their parts were plugins by themselves once. Whether those are on stays as it is.
unite() {
    local id new=()
    for id in "${wholes[@]}"; do grep -qs "\"$id\"" ~/.config/dms/plugin_settings.json || new+=("$id"); done
    # Each card was one too, and in Dux's settings the widgets still say so. dux-layout changes that when it writes them.
    ! grep -hos '"widgetType": "[a-z]*Card"' ~/.config/dms/settings.json | grep -qv ownCard || new=(ownCard "${new[@]/ownCard/addons}")
    [ ${#new[@]} = 0 ] || step "Plugins that are one now" combine "${new[@]}"
    # And your own clocks and looks may use something of theirs.
    find ~/.config/dms/{clocks,looks} -type f -name '*.qml' -exec sed -i -E 's#plugins/((ai|clock|discord|games|gaming|media|servers)Card/)#plugins/ownCard/\1#g' {} + 2> /dev/null || true
}

# The keyboard light was an add-on of its own. It lit nothing else, so OpenRGB is not started for it.
relight() {
    python3 - ~/.config/dms/plugin_settings.json << 'END' || return 0
import json, os, sys
path = os.path.realpath(sys.argv[1])
data = json.load(open(path)) if os.path.exists(path) else {}
old = data.pop('keyboardLight', None)
if old is None:
    sys.exit()
if old.get('enabled') and 'rgbLights' not in data:
    data['rgbLights'] = {'enabled': True, 'smooth': old.get('smooth', True), 'start': False}
with open(path + '.new', 'w') as f:
    json.dump(data, f, indent=2)
os.replace(path + '.new', path)
END
    [ ! -e "$parts" ] || sed -i 's/^keyboardLight$/rgbLights/' "$parts"
}

update() {
    relight
    if ! installed && [ -s "$parts" ]; then
        single=1; look_around ""
        must "Files" set_out
        step "Plugins that are one now" combine $plugins
        step "Restarting" systemctl --user try-restart dms dux-cursor dux-depth
        return
    fi
    installed || { echo "Nothing is installed yet: run install.sh"; exit 1; }
    look_around ""
    local calm=
    # It was part of the transitions once.
    ! picked workspaceSlide || grep -qs calmWorkspaces ~/.config/dms/plugin_settings.json || calm=1
    # Without a terminal there is nowhere to ask; what needs the password then says what is left to do.
    [ -z "$carried" ] || [ -z "$(old_policies)" ] || [ ! -t 0 ] || password "removing the old browser policy"
    must "Files and services" link
    unite
    plugins_on addons
    [ -z "$calm" ] || plugin_on calmWorkspaces
    carry_over
    [ -z "${want[appIcons]}" ] || step "${name[appIcons]}" add_appIcons
    step "Restarting" systemctl --user try-restart dms dux-cursor dux-depth
    [ -z "$carried" ] || step "Arranging the desktop" arrange
}

# === One thing at a time ===
# With everything installed, a choice is a plugin to switch on, a service to start and the like. Without that, it also
# takes its own files, a few lines for niri, and nothing else.

# The folders and files in home/ that a choice needs
files_of() {
    local shared=.config/dms/widgets-shared own=.config/dms/plugins at
    at=$(folder_of "${1/%spotify/spotifyColors}")
    if [ -n "$at" ]; then
        echo "$own/$at"
        ! grep -rqs widgets-shared "$repo/home/$own/$at" || echo $shared
        # A part comes with the plugin around it, without the other parts.
        [[ $at != */* ]] || (cd "$repo/home" && find "$own/${at%/*}" -maxdepth 1 -type f)
        # A widget has its code next to yours.
        [[ $1 != *Card ]] || (cd "$repo/home" && grep -lx "// widget: $1" .config/dms/widgets/*.qml)
        [[ $at != */* ]] && ! grep -qs '"addon"' "$repo/home/$own/$at/plugin.json" || echo $own/addons
    fi
    case $1 in
        wallpaperScene) printf '%s\n' .local/share/dux-themes .local/bin/dux-theme ;;
        depth) printf '%s\n' .local/bin/dux-{depth,in-niri} .local/share/dux-depth .config/systemd/user/dux-depth.service $shared ;;
        appIcons) echo .local/share/icons/Dux-Apps ;;
        cursor) printf '%s\n' .local/bin/dux-{cursor,in-niri} .config/systemd/user/dux-cursor.service ;;
        windowEffects) printf '%s\n' .local/bin/dux-effect .local/share/dux-colors ;;
        videoFocus | smooth-focus) echo .config/niri/focus-dim.kdl ;;
    esac
}
# What it needs in niri's config, in the order of our own config.kdl
niri_of() {
    local line key lines=(
        'windowEffects|include optional=true "window-effects.kdl"'
        'cursor|include optional=true "accent-cursor.kdl"'
        'videoFocus smooth-focus|include optional=true "focus-dim.kdl"'
        'videoFocus|include optional=true "video-now.kdl"'
        'addons|include optional=true "dms/addons.kdl"'
        'workspaceSlide|include optional=true "workspace-motion.kdl"' # after "Calm workspaces", which is an add-on
        'lone-super|binds { Mod+Z hotkey-overlay-title="Application Launcher" { spawn "dms" "ipc" "call" "spotlight" "toggle"; }; }')
    for line in "${lines[@]}"; do
        for key in ${line%%|*}; do
            [[ " $* " != *" $key "* ]] || { echo "${line#*|}"; break; }
        done
    done
}
# What it wrote itself, and nobody needs any more
leftovers_of() {
    case $1 in
        windowEffects) printf '%s\n' .config/niri/window-effect{s.kdl,.tpl} .local/state/dux-effect{,.json} ;;
        filesGlass) echo .config/gtk-4.0/dux-glass.css ;;
        terminalColors) printf '%s\n' .config/btop/themes/dux.theme .config/cava/themes/dux ;;
    esac
}

# Makes the files what is wanted, which may be nothing. Only without the rest.
set_out() {
    local key link f folder all=() list new gone= fine=1
    for key in "${keys[@]}"; do [ -z "${want[$key]}" ] || all+=("$key"); done
    list=$(for key in "${all[@]}"; do files_of "$key"; done | sort -u | while read -r f; do (cd "$repo/home" && find "$f" -type f -not -path '*/__pycache__/*'); done | sort -u)
    # A plugin has to be off before it goes.
    while read -r folder; do
        ! grep -q "^.config/dms/plugins/$folder/" <<< "$list" || continue
        [[ $(folder_of "$folder") != */* ]] || continue # it moved into another one
        plugin_off "$folder"
        gone=1
    done < <(links -printf '%P\n' | sed -n 's|^dms/plugins/\([^/]*\)/.*|\1|p' | sort -u)
    [ -z "$gone" ] || sleep 1 # they tidy up with files of their own
    while read -r link; do
        f=${link#"$HOME"/}
        ! grep -qxF "$f" <<< "$list" || continue
        rm "$link"
        [ ! -e "$saved/files/$f" ] || mv "$saved/files/$f" "$link" # yours
    done < <(links -print)
    [ -z "$list" ] || link_these <<< "$list"
    find ~/.config/dms/{plugins,widgets,widgets-shared} ~/.local/share/dux-{themes,depth,colors} ~/.local/share/icons/Dux-Apps "$saved/files" -type d -empty -delete 2> /dev/null || true

    mkdir -p "$saved"
    if [ ${#all[@]} = 0 ]; then rm -f "$parts"; else printf '%s\n' "${all[@]}" > "$parts"; fi
    systemctl --user daemon-reload

    new=$(niri_of "${all[@]}" "$(! grep -q plugins/addons/ <<< "$list" || echo addons)")
    if [ -n "$new" ]; then
        [ -e ~/.config/niri/config.kdl ] || { echo "niri has no config yet. Start it once, then try again."; return 1; }
        niri validate > /dev/null 2>&1 || fine= # which is then not our doing
        printf '// Written by the install.sh of dux-dotfiles, for what you chose there.\n%s\n' "$new" > ~/.config/niri/dux-parts.kdl
        add_line ~/.config/niri/config.kdl "$niri_line" '$a'
        niri validate || [ -z "$fine" ] || { echo "niri does not take this next to your own config, so its part is left out."; leave_niri; return 1; }
    else
        leave_niri
    fi
    grep -q plugins/addons/ <<< "$list" || rm -f ~/.config/{niri,hypr,mango}/dms/addons.{kdl,lua,conf}
    if [ -n "${want[filesGlass]}" ]; then add_line ~/.config/gtk-4.0/gtk.css '@import url("dux-glass.css");' 1i; else leave_gtk; fi
}
niri_line='include optional=true "dux-parts.kdl"'
leave_niri() {
    [ ! -e ~/.config/niri/config.kdl ] || sed -i --follow-symlinks "\|^$niri_line\$|d" ~/.config/niri/config.kdl
    rm -f ~/.config/niri/dux-parts.kdl
}
leave_gtk() {
    local css=$HOME/.config/gtk-4.0/gtk.css
    [ -e "$css" ] || return 0
    sed -i --follow-symlinks '/^@import url("dux-glass\.css");$/d' "$css"
    [ -L "$css" ] || grep -q '[^[:space:]]' "$css" || rm "$css" # there only for that line
}
# Everything is going to be installed, which brings these lines itself.
join() { leave_niri; leave_gtk; rm -f "$parts"; }
# For after the last one is gone. What the cards were set to goes too.
forget() {
    local p all=
    for p in "$repo"/home/.config/dms/plugins/{,*/}*/; do all+=,$(basename "$p"); done
    "$layout" keep --forget "${all#,}"
    rmdir "$saved" 2> /dev/null || true
}

plugin_on() {
    local id=$1 at
    at=$(folder_of "$id")
    if [[ $at = */* ]]; then
        plugins_on "${at%/*}"
        # A card that was never there needs a place, which only works while Dux stands still for a moment.
        [[ $id != *Card ]] || grep -qs "dw_${id,,}_1" ~/.config/dms/settings.json || { "$layout" keep --on "$id"; return; }
        case $(dms ipc call "${at%/*}" enable "$id" 2> /dev/null || true) in *SUCCESS*) ;; *) "$layout" keep --on "$id" ;; esac
        [[ $id != *Card ]] || dms ipc call desktopWidget enable "dw_${id,,}_1" > /dev/null 2>&1 || true
        return
    fi
    if dms ipc call plugin-scan scan > /dev/null 2>&1; then
        for _ in {1..20}; do # a new folder is found a moment after the scan
            case $(dms ipc call plugins enable "$id" 2> /dev/null) in
                *SUCCESS*) return 0 ;;
            esac
            sleep 0.25
        done
        echo "Dux does not take $id; see the journal of dms."
        return 1
    fi
    "$layout" keep --on "$id"
}
plugin_off() {
    local at whole=plugins
    at=$(folder_of "$1")
    [[ $at != */* ]] || whole=${at%/*}
    case $(dms ipc call "$whole" disable "$1" 2> /dev/null || true) in *SUCCESS*) ;; *) "$layout" keep --off "$1" ;; esac
}

put_in() {
    if [ -n "$single" ] && files_of "$1" | grep -q plugins/addons$ || [ "$1" = spotify ]; then plugin_on addons; fi
    ! plugin "$1" || plugin_on "$1"
    ! changes add "$1" || change add "$1"
}
take_out() {
    local f
    ! plugin "$1" || plugin_off "$1"
    ! changes del "$1" || change del "$1"
    unwritten "$1"
    [ -n "$single" ] || return 0
    for f in $(leftovers_of "$1"); do rm -f ~/"$f"; done
}
# What these wrote for niri would still count without them.
unwritten() {
    case $1 in
        workspaceSlide) rm -f ~/.config/niri/workspace-motion.kdl ;;
        videoFocus) rm -f ~/.config/niri/video-now.kdl ;;
    esac
}
# Of the packages that everything needs, those for what is chosen
needed_alone() {
    local key files
    core=(dux-shell niri)
    for key in "${keys[@]}"; do
        [ -n "${want[$key]}" ] || continue
        files=$(files_of "$key")
        [[ $files != *widgets-shared* ]] || core+=(cava libxres)
        [[ $files != *plugins/addons* ]] || core+=(matugen)
        [ "$key" != cursor ] || core+=(python-numpy inotify-tools)
        [ "$key" != serversCard ] || core+=(wl-clipboard)
    done
}
# Does what differs between has and want
carry_out() {
    local key again=
    [ -z "$single" ] || needed_alone
    add_packages
    for key in "${keys[@]}"; do
        [ -n "${has[$key]}" ] && [ -z "${want[$key]}" ] || continue
        step "Without: ${name[$key]}" take_out "$key"
        [[ $key != @(smooth-focus|workspaceSlide) ]] || again=1
    done
    if [ -n "$single" ]; then must "Files" set_out; else must "Files" link; fi # also what a git pull brought
    for key in "${keys[@]}"; do
        [ -z "${has[$key]}" ] && [ -n "${want[$key]}" ] || continue
        step "${name[$key]}" put_in "$key"
        [[ $key != @(smooth-focus|workspaceSlide) ]] || again=1
    done
    echo
    if [ ${#failed[@]} = 0 ]; then echo "${good}Done.$plain"; else echo "${warn}Not everything worked.$plain Why: $log"; fi
    [ -z "$again" ] || echo "  Log out and in for the niri with your choices."
}

# A key as you may write it: also its name, or without Card, and without regard for capitals and dashes
named() {
    local key asked
    plainly() { tr -dc '[:alnum:]' <<< "${1,,}"; }
    asked=$(plainly "$1")
    for key in "${keys[@]}"; do
        case $asked in "$(plainly "$key")" | "$(plainly "${key%Card}")" | "$(plainly "${name[$key]}")") echo "$key"; return ;; esac
    done
    echo "There is no \"$1\". What there is: install.sh list" >&2
    return 1
}
one_by_one() {
    local what=$1 key arg asked=(); shift
    [ $# != 0 ] || { echo "Which one? What there is: install.sh list"; exit 1; }
    installed || single=1
    look_around ""
    for arg in "$@"; do key=$(named "$arg") || exit 1; asked+=("$key"); done
    # All else stays as it is, also what does not work right now.
    for key in "${keys[@]}"; do want[$key]=${has[$key]}; done
    for key in "${asked[@]}"; do
        if [ "$what" = add ]; then
            [ -z "${needs[$key]}" ] || { echo "${name[$key]} needs ${needs[$key]}."; exit 1; }
            # Again, if it does not work any more or was switched off in Dux
            if is "has_$key" && ! "has_$key" || { plugin "$key" && [[ $plugins != *" $key "* ]]; }; then has[$key]=; fi
            [ -z "${has[$key]}" ] || echo "  ${name[$key]} is there already."
            want[$key]=1
            if [ "$key" = depth ] && [ -z "${want[wallpaperScene]}" ]; then
                echo "  With ${name[wallpaperScene]}, which shows the depth."
                want[wallpaperScene]=1
            fi
        else
            [ -n "$single" ] || ! picked "$key" || has[$key]=1
            [ "$key" != look ] || [ ! -e "$saved/files/.config/dms/settings.json" ] || has[$key]=1
            [ -n "${has[$key]}" ] || echo "  ${name[$key]} is not there."
            want[$key]=
        fi
    done
    for key in "${keys[@]}"; do [ "${has[$key]}" = "${want[$key]}" ] || { carry_out; return; }; done
}
choose_parts() {
    ! installed || { echo "Everything is installed already, so choose with install.sh, or install.sh add and remove."; exit 1; }
    [ -t 0 ] && [ -t 1 ] || { echo "This asks what you want, so it needs a terminal. Without one: install.sh add NAME"; exit 1; }
    single=1
    look_around ""
    menu
    [ -z "${want[depth]}" ] || want[wallpaperScene]=1
    carry_out
}
list() {
    local row key state
    installed || single=1
    look_around ""
    for row in "${features[@]}"; do
        if [[ $row != *'|'* ]]; then printf '\n%s\n' "$main$row$plain"; continue; fi
        key=${row%%|*}
        if [ -n "${has[$key]}" ] && { ! plugin "$key" || [[ $plugins = *" $key "* ]]; }; then state="${good}on $plain"; elif [ -n "${needs[$key]}" ]; then state="$subtle– $plain"; else state="${subtle}off$plain"; fi
        printf '  %s  %-15s %s%s\n' "$state" "$key" "${name[$key]}" "${needs[$key]:+$subtle, needs ${needs[$key]}$plain}"
    done
    echo
    if [ -n "$single" ]; then echo "The rest of dux-dotfiles is not installed; each of these works without it."; fi
    echo "install.sh add NAME, install.sh remove NAME"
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
        "$saved/look.json" ~/.local/share/dux-depth ~/.local/state/dux-{check,theme,style,effect}.json ~/.local/state/dux-effect "$pending"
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
    if ! installed && [ -s "$parts" ]; then
        single=1; look_around ""
        for key in "${keys[@]}"; do want[$key]=; done
        carry_out
        [ ${#failed[@]} = 0 ] && step "What Dux remembers of them" forget
        return
    fi
    installed || { echo "Nothing is installed."; exit 1; }
    if [ "${1:-}" != --yes ]; then
        read -rp "Take everything out and put your old files back? [y/N] " answer
        [[ $answer = [yY]* ]] || exit 0
    fi
    look_around ""
    [ -z "$(old_policies)" ] && ! picked_spotify || password "what the extras changed outside your home folder"
    want[smooth-focus]='' want[workspaceSlide]=''
    for key in "${keys[@]}"; do
        [ "$key" != look ] || continue # your own settings come back as a whole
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
    list) list ;;
    add | remove) one_by_one "$@" ;;
    parts) choose_parts ;;
    update) update ;;
    undo) undo "${2:-}" ;;
    *) sed -n '2,9s/^# //p' "$0"; exit 1 ;;
esac
