# Customizing Undertow (no rebuild needed)

Everything here works inside a running Undertow, on the live USB or an installed system.

## 1. Undertow Personalize (easiest)

Open **Personalize** from the desktop, from the Start menu (right column), or by searching "Personalize".

| Page | What you can change |
|---|---|
| **Look** | Accent colour (Steel, Lagoon, Aurora, Amethyst, Ember, Rose) · Glass on/off · Animations normal/fast/off · Text size · Undertow or Breeze icons · Terminal glass/solid · Terminal welcome banner |
| **Wallpaper** | Any of the 7 Undertow wallpapers, or **Choose your own picture…** |
| **Taskbar & Desktop** | Taskbar at bottom or top · Taskbar size · Show/hide the clock, weather and photo widgets · Lagoon Player opens as Library or Mini |
| **Sounds & Music** | Sound effects on/off · Startup music on/off · **Choose song…** for your own startup music · Play it to test |
| **More** | Shortcuts into KDE System Settings · **Reset Undertow's look to default** |

Changes apply straight away and are remembered.

## 2. From a terminal

Personalize uses the `veil-settings` command, which you can run yourself:

```sh
veil-settings help                     # everything it can do
veil-settings get                      # your current choices
veil-settings accent aurora
veil-settings wallpaper ~/Pictures/beach.jpg
veil-settings glass off
veil-settings panel-position top
veil-settings startup-music ~/Music/my-song.mp3
veil-settings reset
```

Other Undertow commands:

| Command | What it does |
|---|---|
| `veil-privacy status` / `set everyday\|private` / `session` | Privacy level (same as the shield) |
| `veil-doctor` | Network health report, if the internet isn't working |
| `veil-hello` | Show the Ω welcome banner again |
| `lagoon-player` | Music player: library, radio, working 10-band equaliser, colour themes, Mini mode |
| `lagoon-engine` | Lagoon's sound engine (mpv). For example `lagoon-engine eq on 4 3 1 0 0 0 1 2 3 4` |

## 3. Right-click and drag (KDE built-ins)

* **Right-click the desktop → Desktop and Wallpaper**: wallpaper slideshow, icon size and arrangement.
* **Right-click the taskbar → Show Panel Configuration**: move, resize and add or remove widgets.
* **Right-click the desktop → Add Widgets…**: drag any widget (notes, system monitor, calendar…) onto the desktop.
* **System Settings** (Start → Settings): everything else, like fonts, keyboard shortcuts, displays and window behaviour.

## 4. Drop-in folders (for your own stuff)

| Put files here | And they show up as |
|---|---|
| `~/Music/` | Songs in Lagoon Player |
| `~/Games/Flash/` | Flash games (.swf). Double-click to play with Ruffle |
| `~/.local/share/wallpapers/` | Extra wallpapers (any images, or wallpaper packages) |
| `~/.local/share/icons/VeilGraphite/256x256/apps/NAME.png` | Replaces one Undertow icon for your user, e.g. `web-browser.png` |
| `~/.config/veil/startup-music.mp3` | Startup music (same as Choose song… in Personalize) |

## 5. Changing the defaults in the ISO (for the next build)

| To change | Edit |
|---|---|
| Default colours | `config/includes.chroot/usr/share/color-schemes/VeilGraphite.colors` and the palette in `tools/gen-theme-svgs.py` |
| Default wallpaper / taskbar layout / pinned apps | `.../look-and-feel/org.veil.graphite/contents/layouts/org.kde.plasma.desktop-layout.js` |
| Start menu pinned apps | `pinnedIds` in `.../plasmoids/org.veil.launcher/contents/ui/main.qml` |
| Icons | Replace the PNGs in `assets/icons/source/` then `make assets` |
| Wallpapers / sounds | `tools/make-wallpapers.py`, `tools/make-sounds.py` then `make assets` |
| Which apps are installed | `config/package-lists/veil-desktop.list.chroot` |
| Built-in music | `assets/user-music/` |
| Built-in Flash games | `assets/user-flash/` |

## Terminal (Konsole)

Undertow's terminal uses the **Undertow** profile: graphite glass with blur, a steel-blue cursor and a two-line prompt (`╭─ Ω user  ~/folder`, then `╰─›`). The arrow turns coral when a command fails, and a green `● tor` appears during a Private Session.

* Glass or solid, banner on or off: **Personalize → Look**.
* Colours: `/usr/share/konsole/VeilGraphite.colorscheme` (copy it to `~/.local/share/konsole/` and edit to make your own).
* Prompt: `/usr/share/veil/bashrc`. To use your own prompt, delete the Undertow line at the end of `~/.bashrc`.

## Theme: Graphite or Abyss

`veil-settings theme graphite|abyss` (or Personalize → Look → Theme). Abyss's pieces:
`color-schemes/VeilAbyss.colors`, `plasma/desktoptheme/veil-abyss`, `aurorae/themes/VeilAbyss`, the `VeilAbyss` Kvantum theme (built by `build-kvantum-theme DEST abyss`), `konsole/VeilAbyss*.colorscheme` and the `org.veil.abyss` global theme (made at build time by hook 0250). To restyle the panel or window frames, edit the `"abyss"` palette in `tools/gen-theme-svgs.py` and run `python3 tools/gen-theme-svgs.py abyss`.

