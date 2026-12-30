# Cove

Glass islands and a dock for KDE Plasma 6, with optional Blackbox styles. Made for Plasma 6.8 on Wayland.

![The Cove desktop: three islands at the top and a dock at the bottom](screenshots/desktop.png)

| Middle island, opened | Media island, in glass and in a Blackbox style |
| --- | --- |
| ![Notifications, clock, weather, system use and calendar](screenshots/island.png) | ![Media controls](screenshots/media.png) |

![Cove in the "BlackBox X" style, with the style picker open](screenshots/blackbox-style.png)

## Install

You need KDE Plasma 6 and Python 3. The first install replaces your top and bottom panels, after saving them.

```
git clone https://github.com/Jesterace/cove.git
cd cove
./install.sh
```

- `./install.sh` installs it and saves your current panels first. Run it again after an update; your panels stay as they are.
- `./undo.sh` removes it and brings the previous panels back.

## How it works

The left, right and media islands are normal Plasma panels joined to the screen corners; the middle one floats, and joins the
top edge while a window is maximized. The dock joins the bottom edge.
Keep the top panels 40 pixels high, because the curves are drawn for that height.

Icons in the dock grow under the mouse and bounce when an app starts (Wayland only). An app menu next to them only grows. Right-click an icon and choose
"Configure Cove Dock…" for the icon size, the size on hover, the bounce height and the number of bounces. The lowest hover size turns the zoom
off, and a bounce height of 0 turns the bounce off. The accent color there
colors the dock and all three islands. Plasma's own task manager settings are under "More Dock Settings…",
in the menu you get by right-clicking the right end of the dock.

Every Cove widget has settings: right-click it and choose "Configure Cove …". Workspaces can be dots, numbers or names; Quick
Settings and the clock let you choose what they show; Styles lets you leave styles out of its menu.

The middle island shows notifications, volume, brightness, file copies, and microphone and camera use. For that, the
installer takes notifications out of the system tray and turns off Plasma's own volume pop-up. `./undo.sh` reverts both.
Browser downloads need KDE's Plasma Integration browser add-on.

The media island in the bottom right corner shows the cover, title and buttons of the current player. Click it for seeking, shuffle,
repeat and the player's volume; middle-click plays or pauses; scrolling changes the player's volume. It hides about four seconds
after the last player is closed. If you remove it, later updates leave it out; "Cove Media" in Plasma's widget list brings it back.

Google Calendar is view only: right-click the island, choose its settings, and paste a calendar's "Secret address in iCal
format". The address works like a password. It is kept in Plasma's own settings file on this computer, and a copy of the
events in `~/.cache/cove`. `./undo.sh` removes both.

The palette button in the right island dresses the islands and the dock in a Blackbox style. "Add a style…" takes a Blackbox or
Fluxbox style file and keeps a copy in `~/.local/share/cove/styles`. Styles in `~/.blackbox/styles` and `~/.fluxbox/styles` show up
by themselves. Only colors and textures are used; commands in a style are never run. While a style is on, its own accent
color is used. "Cove glass" brings the normal look back. `./undo.sh` keeps your added styles and wallpapers in `~/.local/share/cove`.

Window title bars follow the style too: the active window gets the style's colors, other windows a plain grey or silver one.
Under each window is the style's bottom strip with a grip at each end; drag it to resize. It is drawn a bit larger than the style says. KWin ties its room to the width of the side borders, so those are there too, but see-through: two windows side by side keep a small gap.
This uses Aurorae, which comes with KWin (package `aurorae`). The switch "Window title bars" in the same menu turns it off.
Turning it off, "Cove glass" and `./undo.sh` bring back the title bars from before. Apps that draw their own title bar keep it.

The switch "App colors" in the same menu gives KDE apps the style's colors too: buttons, menus, selections and text. It is off until you turn it on.
Below the switch you choose between "From the style" and "Pale blue", which has light blue-grey windows with blue text and is the same with every style.
Apps that follow the system's light or dark setting, such as browsers, follow the style as well. Turning it off, "Cove glass" and `./undo.sh` bring
back the color scheme and accent color from before. Colors that you pick in System Settings in the meantime stay.

## Privacy

Unless you enter a city in the middle island's settings, the weather finds your city from your IP address through geojs.io or ipwho.is.
The forecast comes from Open-Meteo. Calendar links are only used to contact the calendar itself.

## Building

`tools/build.py` rebuilds `dist/` from `src/`. It needs Python with fonttools and brotli, and the npm packages
`lucide-static` and `@fontsource-variable/outfit`.

## License and credits

Cove is licensed under the GNU GPL, version 3 or later: see [LICENSE](LICENSE). It includes work by others:

- `tools/weather.py` comes from [Slab](https://github.com/rohangadakh/slab-kde) by Rohan Gadakh (GPL-3.0-or-later), changed in December 2026: longer forecast and Cove's own cache file.
- `tools/vendor/rrule.py` comes from [python-dateutil](https://github.com/dateutil/dateutil) (Apache-2.0), changed to work as a single file. See [its license](licenses/LICENSE-dateutil.txt).
- Icons: [Lucide](https://lucide.dev) (ISC). See [its license](licenses/LICENSE-lucide.txt).
- Font: [Outfit](https://github.com/Outfitio/Outfit-Fonts) (SIL Open Font License 1.1). See [its license](licenses/LICENSE-outfit.txt).
- Blackbox styles: "BlackBox X" by Jesterace. The other seven come unchanged from Debian's `blackbox-themes` package. Each has its own author and license (GPL-2, BSD or MIT/Expat): see [the list](licenses/LICENSE-blackbox-styles.txt) and [GPL-2](licenses/GPL-2.txt).
- The wallpaper in the screenshots is by KDE and is not part of Cove.

Cove was made with the help of AI.
