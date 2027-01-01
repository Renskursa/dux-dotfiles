# Dux dotfiles

A [niri](https://github.com/niri-wm/niri) desktop with [Dux](https://duxlabs.dev) where the clock and cards stand behind
whoever is in your wallpaper, and the weather outside falls in it.

![](gallery/moving.webp)

## Install

Needs Arch or a relative, niri, and Dux 2.2 or later.

```sh
git clone https://github.com/Renskursa/dux-dotfiles ~/.dux-dotfiles
~/.dux-dotfiles/install.sh
```

It first asks what you want: which cards, the living wallpaper, the bar, dock and colours, and the extras. Run it again to add
or remove something. You can install from any desktop; the cards are arranged when you log in to niri. Keep the folder, because
your files become links into it. Other desktops are not touched.

| | |
|---|---|
| `git pull && ./install.sh update` | update; your settings stay |
| `./install.sh undo` | remove it and put your old files back |
| `./install.sh --yes` | install what is suggested, without asking |

### Only some of it

Everything the installer offers can also be added and removed by itself. Nothing else changes, whether or not you have the rest.

| | |
|---|---|
| `./install.sh list` | what there is, and what of it you have |
| `./install.sh add music window-effects` | only these; `add` again after it was switched off or broke |
| `./install.sh remove music` | takes it out again; what you set in it is kept for a next time |
| `./install.sh parts` | choose them in the menu instead |
| `./install.sh undo` | takes out all of them |

Without the rest, each brings only the files it needs, and your own `config.kdl` gets one line, which includes `dux-parts.kdl`. Both
go when the last one that needs them does. Cards go where there is room; right click the desktop to move them.

## Use

Super+F10 opens the themes. Choose with the arrow keys or the mouse, Enter switches, S saves your own desktop as one. C opens
Customize, for how things look: light, depth, each kind of weather, how workspaces change and the parts of the clock. What you change
there is for this theme or for all themes, as you choose at the top.

"Logic and code" in Customize opens the workshop: all files of the theme on the left, the open one on the right. New ones start from an example
that works. They show on the desktop when you save, and a mistake is shown with its line.

Logic is what a widget does when something happens, such as covering its text when the song changes. Put it together from blocks (when, only if, do);
"Code" shows the QML they make, to go on by hand. Under "Theme settings" you set how things move and add settings of your own, for blocks and code to use.

"New widget" makes one of your own from an example: text, a picture, a countdown, the load of the computer, what a command says, or a button.
It is then in the same list, to change, switch off, move or delete.

A theme from somebody else can bring code as well. Before that runs you are asked; without it the wallpaper is a still picture.

![](gallery/themes.webp)

Right click the desktop to move cards or change their settings, such as their z-index: the higher one is in front.
Objects in the wallpaper have one too; change them all with <kbd>Super</kbd>+<kbd>F10</kbd>, <kbd>C</kbd>.

In Dux's settings under Plugins you choose what is on. Besides "Desktop widgets", which has all the cards, there are three:

| | |
|---|---|
| Themes and wallpaper | the themes, and the living wallpaper: on which screens, and how many frames per second; lower numbers use less power |
| Colours and icons | the theme's colours in Discord, the terminal, cava, btop, Files and Spotify, and matching app icons |
| Windows and workspaces | window effects, videos that stay bright, calm workspaces and workspace transitions |

| | |
|---|---|
| `dux-theme fox` | switch to a theme; without a name it lists them |
| `dux-effect frost` | how windows open and close, for the theme that is on (each comes with its own); `--all` for every theme, `auto` for their own again, `off`; without a name it lists them |
| `dms ipc call transition use wave` | how workspaces change, for the theme that is on; `everywhere wave` for every theme, `auto` for their own again, `list` shows them all; needs "Workspace transitions" from the installer |
| `dux-layout scene` | place everything to suit your screen and wallpaper; also `split` and `minimal` |
| `--clock` | `digits`, `stacked`, `day`, `dots`, `hands`, `words`, or a file in `~/.config/dms/clocks` such as `Orbit` |
| `--at 0.1,0.1,0.8,0.4` | where the clock goes: left, top, width, height in parts of the picture |
| `--login 0.2,0.8,ring` | the password on the lock screen: where its middle goes, and `pill`, `expressive`, `dots`, `ring` or `minimal` |
| `--media` | `tall`, `wide`, `strip` |
| `--drawn NAME` | cards drawn by your own code in `~/.config/dms/looks/NAME` |
| `--cards` | any of `clock,media,discord,games,ai,servers,gaming` |
| `dms ipc call scene set weather off` | for every wallpaper; also `light`, `depth`, `motion`, `rain`, `snow`, `fog`, `lightning`, `dust`, `clouds` |
| `dms ipc call scene fps 24` | frames per second of the moving wallpaper; also `window 12` when windows leave part of it in sight, and `mouse 30` when it follows the pointer |
| `dms ipc call scene preview snow` | try a kind of weather; `all` shows every one, `off` stops |
| `dms ipc call themes workshop` | opens the workshop |
| `dux-depth --flat` | keep the cards in front with this wallpaper |
| `dux-check --print` | see whether a Dux update broke a card |

<table>
<tr>
<td width="33%"><img src="home/.local/share/dux-themes/lighthouse/preview.jpg" alt="Lighthouse"><br>Lighthouse</td>
<td width="33%"><img src="home/.local/share/dux-themes/fox/preview.jpg" alt="Fox"><br>Fox</td>
<td width="33%"><img src="home/.local/share/dux-themes/space/preview.jpg" alt="Spacewalk"><br>Spacewalk</td>
</tr>
<tr>
<td width="33%"><img src="home/.local/share/dux-themes/snow/preview.jpg" alt="First Snow"><br>First Snow</td>
<td width="33%"><img src="home/.local/share/dux-themes/wanderer/preview.jpg" alt="Above the Fog"><br>Above the Fog</td>
<td width="33%"><img src="home/.local/share/dux-themes/arctic/preview.jpg" alt="Arctic Fox"><br>Arctic Fox</td>
</tr>
<tr>
<td width="33%"><img src="home/.local/share/dux-themes/wave/preview.jpg" alt="Great Wave"><br>Great Wave</td>
<td width="33%"><img src="home/.local/share/dux-themes/city/preview.jpg" alt="City Rain"><br>City Rain</td>
<td width="33%"><img src="home/.local/share/dux-themes/flower/preview.jpg" alt="Asphodel"><br>Asphodel</td>
</tr>
<tr>
<td colspan="3"><img src="home/.local/share/dux-themes/spear-old-school/preview.jpg" alt="Spear: Old School"><br>Spear: Old School</td>
</tr>
<tr>
<td colspan="3"><img src="home/.local/share/dux-themes/miranda/preview.jpg" alt="Miranda"><br>Miranda</td>
</tr>
<tr>
<td width="33%"><img src="gallery/laptop.webp" alt="A laptop, with the bar at the side"><br>A laptop, with the bar at the side</td>
<td width="33%"><img src="gallery/plain.webp" alt="Without a wallpaper"><br>Without a wallpaper</td>
<td width="33%"><img src="gallery/lock.webp" alt="The lock screen"><br>The lock screen</td>
</tr>
</table>

<img src="gallery/ultrawide.webp" width="76%"> <img src="gallery/upright.webp" width="18%">

![Fog, snow and rain](gallery/weather.webp)

## Your own wallpapers

The included wallpapers work right away. For others, choose "Depth for your own pictures"
in the installer. It downloads about 7 GB once. Each new wallpaper then takes about half a minute
on an NVIDIA card, or four minutes without one. AMD is untested.

## Your own themes

```sh
dux-theme --new "My theme" picture.jpg   # makes ~/.local/share/dux-themes/my-theme from an example that works
dux-theme my-theme
```

A theme is one folder, and everything in it is only there while that theme is on. Leave out what you don't want:

| file in it | what it does |
|---|---|
| `wallpaper.jpg`, `theme.json` | the picture, where the clock and cards go, and its own bar, dock and corners |
| `colors.json` | colours that are not taken from the picture |
| `look/clock.qml`, `look/mediaCard.qml` and so on | how the clock and each card look; `look/loginCard.qml` is the lock screen. Their pictures and fonts go next to them |
| `widgets/NAME.qml` | a widget of its own, placed with `--put NAME=left,top,width,height` in `layout` |
| `logic/NAME.qml` | what widgets do when something happens; those in `~/.config/dms/logic` are for every theme |
| `options.json` | its own settings in Customize; code reads one with `Themes.option("id", 1)` |
| `effect.glsl` | how windows open and close |
| `transition.frag` | how workspaces change; `dux-theme --build my-theme` compiles it |

Dux shows a change to the code when you save the file. After a change to `theme.json`, or with a new file, run `dux-theme my-theme` again.
To share a theme, send its folder without `state.json`, which is how you left it. `dux-theme --help` has the rest.

## Your own settings

Monitors, keyboard and shortcuts go in `~/.config/niri/local.kdl`, which updates never touch.

On a touchpad, hold Super+Alt and slide two fingers to resize the focused window.

## Extras

Choose these in the installer, or `./install.sh add` them:

- `discord`: needed for the Discord card; builds Vencord, which Discord does not allow
- `chromium`: Chromium, Chrome, Brave and Edge follow the wallpaper's colour, with the setting Dux has for that
- `spotify`: Spotify follows the wallpaper's colour, from its next start; run it again after a Spotify update
- `lone-super`: open the launcher by tapping Super
- `smooth-focus`: niri with a smooth fade when the focus changes
- `workspace-transitions`: niri that the add-on "Workspace transitions" can draw with; without it that add-on draws nothing

The last two are patches for niri (in `extras/niri`), built together next to the normal one. That takes minutes. After a niri update
the normal one runs, without them, until you run `~/.local/lib/niri-smooth/rebuild`.

## Add-ons

Anything of your own, or to share, is a plugin of Dux with extra files. Switch it on and off in Dux's settings, under Plugins.
The "Add-ons" plugin that does this works with niri, Hyprland and Mango; the rest of these dotfiles is for niri.

```sh
dux-addon new myThing   # makes ~/.config/dms/plugins/myThing and switches it on
```

| file in it | what it does while the add-on is on |
|---|---|
| `niri.kdl`, `hyprland.lua`, `mango.conf` | keys, window rules, animations and so on; only the running compositor's file is used |
| `matugen.toml` | colours for other programs from every theme, with Dux's matugen templates |
| `Addon.qml` | anything else: it is an ordinary plugin, so it can run commands, react to the battery or add to the launcher |

After adding a file to an add-on that is on: `dms ipc call addons apply`. An add-on that needs programs lists them as
`dependencies` in its `plugin.json`. To share one, move its folder to `home/.config/dms/plugins/`; the installer then offers it.

Every template is tried with matugen before Dux gets it, because one that matugen rejects would stop all of Dux's colours. One
that fails is left out and a notification says why. With `"removeWhenOff": true` in `plugin.json`, the files its templates wrote
go when you switch the add-on off.

The niri config here already has the one line this needs. With Hyprland or Mango, a notification tells you which line to add.

One plugin can have several parts that are switched on and off by themselves, as "Windows and workspaces" has: see its `plugin.json`. Each part
is a folder in it, with the files above.

With calm workspaces (for niri) they glide past without a bounce, and the living wallpaper stays where it is, with its clock. That works with any niri.

Workspace transitions work with or without that. Each theme then has its own way to go from one workspace to the next: a line of fire for the fox, ice for
the arctic fox, the Great Wave for the wave. Customize (Super+F10, C) chooses another one, its speed and strength, and switches off the drawing or the
movement. Drawing takes a patched niri, because only niri itself knows
where the workspaces are at the moment they are shown: choose Workspace transitions in the installer. Without it they only move.
It also goes along with your fingers on a touchpad if you are in the group `input` and have libinput's tools (Arch: `libinput-tools`);
it reads the touchpad only. They are in `plugins/windowsAndWorkspaces/workspaceSlide/transition`: a line in
`styles.js` and a file in `shaders` each, compiled with `shaders/build`. A theme names another with `"transition": "frost"` in its `theme.json`.

RGB lights is an add-on that puts keyboards, mice, memory, fans, light strips and lamps in the theme's colours: everything that
[OpenRGB](https://openrgb.org) knows. It starts OpenRGB in the background if needed. In its settings you choose the brightness, one colour or
several, and which lights to leave alone. What you set in OpenRGB or a game stays until the theme changes; `dms ipc call rgbLights take`
brings the theme back sooner, and `dms ipc call rgbLights status` lists the lights. If some are missing:

- restart the computer once after OpenRGB was installed, for the permission to use them
- strips and fans on a motherboard need their number of LEDs, and lamps on your network (Hue, LIFX, Nanoleaf, Govee, WLED with DDP) their
  address: set those once in OpenRGB, then close it

The keyboard of ASUS TUF laptops, which has one colour, needs no OpenRGB in the background: switch off "Start OpenRGB" in the settings if
it is your only light. It makes way for any other program that sets it, and takes the theme's colour again when that program closes.

## Change it

| | |
|---|---|
| `home/.config/dms/plugins/` | one folder per plugin; what the cards need besides their code is in `ownCard/` |
| `home/.config/dms/clocks/` | clocks as code; put your own next to them, or write them in Customize; a first line such as `// part sun: Sun and moon` with `clock.has("sun")` gives a part its own switch |
| `~/.config/dms/widgets/` | the cards, each a file, and widgets of your own, each an `Item`. Customize changes them; one that came with this is saved as a copy |
| `~/.config/dms/wallpapers/` | what you wrote in Customize to go over the wallpaper |
| `~/.config/dms/looks/NAME/` | cards drawn by your own code: `mediaCard.qml`, `discordCard.qml` and so on, each an `Item` with `required property var card`; `loginCard.qml` draws the lock screen, where a line such as `// covers: clock media power` says what it replaces |
| `home/.config/dms/widgets-shared/` | what the cards share; start a big one from `CardBase.qml` |
| `home/.local/share/dux-themes/` | one folder per theme; `theme.json` says how it is laid out and can give it its own bar, dock, corners and colours: `dux-theme --help` |
| `home/.local/bin/` | the commands above; each explains itself at the top |
| `home/.local/share/dux-colors/effects/` | one file per window effect; put your own in `~/.local/share/dux-colors/effects/` and `dux-effect` lists it, see `dux-effect --help` |
| `~/.local/share/icons/Dux-Apps/apps/` | icons that Dux shows in place of an app's own; the rest come from Tela |
| `~/.config/dux-colors/` | programs you put here run after every change of colours, with the file of colours as their argument |

Restart Dux to see a change: `systemctl --user restart dms`.

## Licence

GPL-3.0-or-later. The other pictures are public domain or CC0, from Wikimedia Commons. The cursor is made from
[Bibata](https://github.com/ful1e5/Bibata_Cursor), the app icons are [Tela](https://github.com/vinceliuice/Tela-icon-theme). The window effects `pixelate` and `burn` are adapted from
[liixini/shaders](https://github.com/liixini/shaders) and [nirimation](https://github.com/Xansidev/nirimation), both
[MIT](home/.local/share/dux-colors/effects/LICENSE.MIT). The fonts in `looks/Renaissance`,
[Cinzel](https://github.com/NDISCOVER/Cinzel) and [IM Fell English](https://iginomarini.com/fell/), are under the
[SIL Open Font License](home/.config/dms/looks/Renaissance/Cinzel-OFL.txt).

Not under that licence, in the theme Spear: Old School:

- the picture is [Drew Nieve, Rest in piece](https://www.reddit.com/r/runescape/comments/1b0fabq/drew_nieve_rest_in_piece/) by RHAS, all rights theirs
- the interface graphics in `looks/Old School/sprites` are from Old School RuneScape, © Jagex, who have nothing to do with this project
- the [fonts](https://github.com/RuneStar/fonts) are CC0
