# Undertow

A friendly everyday desktop with privacy underneath. Built on **Debian 13 "trixie"** with **KDE Plasma 6**, themed in **Undertow Graphite**: smoked graphite glass, glossy icon tiles and blue light streaks on slate.

This is **Undertow 1.0.15** (the first stable release was 1.0; formerly Veil OS). Every update gets its own number: 1.0.1, 1.0.2… It builds a bootable live ISO that starts straight into the Undertow Graphite desktop, with an easy installer, Lagoon Player, the Shoreline messenger, Undertow Guard, a Tails-inspired Private Session, the Undertow Start menu, seven wallpapers, a sound theme, Flash games via Ruffle, and **Undertow Personalize** for customizing it all yourself (see `CUSTOMIZE.md`).


## Undertow 1.0.15

- **Fix: Coral Keys still wouldn't open** ("Cannot override FINAL property" at main.qml:531). The piano roll had a setting named `top`, which every Qt item already has; renamed. Another name (`onColor`) that Qt would have read as an event handler is renamed too.
- **New safety check:** `tools/check-qml.py` looks through every Undertow app for these load-time mistakes (a property set twice, names that clash with Qt's own, names that look like event handlers), and `build.sh` now runs it before building, so a broken app stops the build instead of reaching you.

## Undertow 1.0.14

- **Fix: the installer couldn't look anything up online, even with internet.** Undertow's encrypted DNS (systemd-resolved) is reached through a file that doesn't exist inside the system being installed, so the installer's boot-loader step failed with "Temporary failure resolving deb.debian.org". The installer now gets working DNS during that step; together with 1.0.13 (the boot loader ships on the disc) installing works online and offline.

## Undertow 1.0.13

- **Fix: installing with no internet failed at the very end** ("calamares-bootloader-config finished with exit code 2 … Temporary failure resolving deb.debian.org"). Debian's installer downloads the boot loader (`grub-pc` or `grub-efi-amd64`) while installing; the ISO now carries those packages and hands them to the new system first, so installing works fully offline.

## Undertow 1.0.12

- **Fix: Coral Keys wouldn't open** ("Unexpected token `;`" at main.qml lines 445 and 448). The octave buttons' code had a stray semicolon that Qt refuses; Coral Keys loads again.

## Undertow 1.0.11

- **Coral Keys sounds smoother.** Chords no longer distort: each note is recorded with headroom and plays a little under the volume slider, so even a six-note held chord stays clean (it used to clip). The piano tone is rounder (fewer buzzy overtones, a softer hammer) and the Glass bells' clashing upper tones are quieter.
- **No more choppy notes:** notes that end (in the sequencer, on playback, or when you let go of a key) fade out like a piano damper over about a third of a second instead of being cut off.
- **Steadier rhythm:** the sequencer now plays each step at its exact time on a drift-free clock, instead of a timer that could wobble.

## Undertow 1.0.10

- **Coral Keys: MIDI files.** The sequencer's new **Song ▾** menu can **Open a MIDI file…** (from any music app or website) and **Save as a MIDI file…** (to your Music folder; it opens in LMMS, MuseScore, GarageBand, FL Studio and the like). On opening, notes outside the piano's range move by octaves to fit, drum parts are skipped, and anything past bar 16 is cut; Coral Keys tells you what it changed, and **↶ Undo** brings back the song you had. The converter is `/usr/lib/veil/keys/coral-midi` (Python, no extra packages).
- Songs can now be up to **16 bars** long (Length: 1, 2, 4, 8 or 16 bars).
- The file pickers' Qt pieces (`qml6-module-qtquick-dialogs`, `qml6-module-qtcore`) are now installed on purpose, so Shoreline's Attach button and Coral Keys' Open/Save always have them.

## Undertow 1.0.9

- **Coral Keys: held notes.** Sequencer notes now have a length. Click to place a note (as long as the **Note** button says: 1/16, 1/8, 1/4, 1/2 or a whole bar), drag right while placing it to hold it longer, or drag the end of any note to stretch or shorten it; each note rings for its length, then lets go. ✎ Write with keys uses the Note length too, and ⤓ Add my recording keeps how long you held each key.
- **Playing live:** a key you hold keeps ringing and is damped when you let go, like a real piano. Turn on **Pedal** (the sustain pedal) to let notes ring on after you let go.
- The piano and glass sounds now ring for up to 6 seconds (they were about 2), so long notes really sustain.

## Undertow 1.0.8

- **Coral Keys, a piano for Undertow.** Three octaves of glossy glass keys that glow in your theme colour. Play with the mouse (slide across the keys for a run), a touchscreen, or the computer keyboard (Z S X D C… for the low keys, Q 2 W 3 E… for the high ones; ← → change octave). Two sounds, **Piano** and a shimmering **Glass** bell; note names and keyboard-letter labels; volume; and **Record / Play** to capture a tune and hear it back. Open **▦ Sequencer** to write songs: a piano-roll grid (1, 2 or 4 bars of 16th-note steps) where you click to place notes, click again to remove them, or drag to paint; **▶ Play song** (or Space) hears it, with Loop and Tempo. **✎ Write with keys** lets you type a melody on the keyboard straight into the grid (chords too; Backspace steps back), and **⤓ Add my recording** drops a Record take onto the grid. Your song saves itself, and a short "Ode to Joy" is there to start from. Find it in the Start menu under Coral Keys. The notes are synthesized by `tools/make-keys-sounds.py`.

## Undertow 1.0.7

- **Updates are switched on:** Undertow now gets its updates from github.com/yosefglazer390-blip/UndertowOS. From this version on, new releases arrive through Personalize › More › Updates; no more rebuilding the ISO to get fixes.

## Undertow 1.0.6

- **The installer works again.** "Installation Failed: Bad unpackfs configuration" happened because the tool that unpacks Undertow onto the disk (squashfs-tools) was missing. It's included now, along with the partitioning tools (fdisk, gdisk) and cryptsetup-initramfs, which an encrypted install needs to unlock the disk at boot.

## Undertow 1.0.5

- **Undertow updates itself.** Personalize › More › **Updates** shows your version, checks for a new one and installs it with one click; Undertow also checks once a day and pops up a notice. From a terminal: `undertow-update`, `undertow-update install`, `undertow-update rollback`.
- **Only real updates:** every update is signed with Undertow's key and checked before anything changes; older versions are refused; every replaced file is backed up first, so an update can be undone.
- **Published from GitHub:** pushing a version tag makes GitHub package, sign and publish the update automatically, and GitHub can build the ISO too (see RELEASING.md).

## Undertow 1.0.4

- **Shoreline's Tor is sturdier.** Shoreline now reads only its own Tor's messages (another Tor writing to the same log could leave it stuck at "100%"), clears out leftover Tor processes before starting, and restarts Tor by itself if it stops.
- **Clear Tor problems:** instead of a number that never moves, the banner says what's wrong in plain words (for example a wrong clock, or no internet) and that it's retrying. `veil-doctor` shows Tor's own message too.

## Undertow 1.0.3

- **Shoreline: you can change your name.** The name and personal-message boxes no longer snap back while you type; your name saves with Enter, by clicking away, or with Done. Friends see your new name right away (the name you type when adding someone is just a placeholder until they connect).
- **Building is less fussy:** between 9 and 12 GB free the build warns instead of stopping, and the package check no longer fails on machines (like WSL) whose own package list leaves out Debian's firmware section.

## Undertow 1.0.2

- **Installs on smaller disks.** The installer now asks for 9 GB instead of 12 GB, and doesn't make a swap partition (Undertow already uses zram: compressed swap in RAM, which is faster). An installed Undertow takes about 6-8 GB.
- **Slimmer system:** offline manuals and package documentation are left out (license files stay), and future installs skip them too. Nothing you use is removed.

## Undertow 1.0.1

- **Installer says Undertow everywhere.** Undertow's branding is now set wherever the installer reads its settings, every installer launcher is renamed "Install Undertow", and Debian's extra "Install Debian" icon is removed, so there's one button.
- **Version numbers:** from now on each update gets its own revision number (1.0.1, 1.0.2…), shown in the installer, login screen and About.
- Includes everything since 1.0: Shoreline 2 (photos, files, links, new layout), the right taskbar icons, the Abyss theme and new wallpapers, the new boot logo, and the Shoreline Send fix.

## Undertow 1.0: the first stable release

Veil OS is now **Undertow**: calm on the surface, strong underneath. Everything you see says Undertow: the boot menu, splash, login screen, installer, About and docs. Behind the scenes nothing moved: commands like `veil-guard`, `veil-doctor` and `veil-settings` work exactly as before, and the theme folders keep their names, so existing setups and guides keep working.

1.0 includes everything up to 0.11.1: Shoreline (Coves and Tidepools), Undertow Guard, Lagoon Player with the capsule and equalizer, Private Session, Personalize, Flash games, and the full privacy and security set.

### New in 1.0: Shoreline 2 and proper app icons

- **Send photos and files** in Coves and Tidepools: the Attach button, or drag them in from My Files or the desktop. Photos (and documents) have hidden info like location and camera removed before they leave your computer. Files up to 25 MB download automatically, bigger ones (up to 100 MB) wait for a click. Interrupted downloads pick up where they stopped, and every file is checked on arrival. Received files go to **Downloads/Shoreline**, where Downloads guard keeps them from running by themselves.
- **Links are clickable** and always show where they really go first, with Open in Browser, Open in Tor Browser (.onion sites only open there) and Copy.
- **A friendlier layout** for people coming from Windows or macOS: chat bubbles (yours on the right), Sending… / Delivered under your messages, photo previews, a composer with Attach and emoticon buttons, Enter to send, a three-step welcome screen, and selectable text you can copy.
- **Right icons on the taskbar:** Shoreline, Lagoon, Undertow Guard and Personalize windows now show their own icons and group with their taskbar buttons (window rules in `/etc/xdg/kwinrulesrc`).

### New in 1.0: the Abyss theme and four new wallpapers

- **Two looks:** Personalize → Look → **Theme** switches the whole desktop between **Graphite** (smoked glass, steel-blue light) and **Abyss** (true black glass, glossy Aero sheen, cyan and violet light). It changes panels, menus, window frames, app style, colours and Konsole together. From a terminal: `veil-settings theme abyss` or `veil-settings theme graphite`.
- **New wallpapers:** Circuit Tide, Sunlit Deep, Neon Current (Abyss's default) and Aurora Bubbles.
- **Undertow's own apps follow it too:** Lagoon, Shoreline, Undertow Guard, Personalize and the Start menu turn true black with cyan light in Abyss, and switch back live in Graphite (no restart).

## What's new in 0.11.1

- **Shoreline can reach friends now.** Tor's connection reply was read one byte too far, so every connection through Tor failed silently. It's fixed and now tested through a stand-in that answers exactly like Tor. Failed attempts are logged and shown in `veil-doctor`.
- **Installer passwords:** strong passwords stay the default, but there's now a "Require strong passwords" box you can untick instead of getting stuck on "fails the dictionary check".

## What's new in 0.11: Shoreline messenger

**Shoreline** (taskbar, Start menu) is a peer-to-peer messenger with an MSN-style look. **Coves** are one-on-one chats; **Tidepools** are group chats for up to 12 people.
- **How it connects:** everyone is their own Tor onion service, so messages go straight between friends. There are no servers, no accounts and no phone numbers.
- **Adding friends:** you swap Shoreline IDs (copy or QR code), and the other person has to accept.
- **Status:** status lights (Online / Away / Busy / Appear offline), a personal message, and "what I'm listening to" from Lagoon.
- **Chatting:** 16 original emoticons (type `:)` `:D` `(L)` `(8)`…), nudges (once every 10 seconds per friend), and six chat themes.
- **Safety:** verify-a-friend with four matching words, and a panic key (**Ctrl+Shift+Space**) that hides Shoreline and locks the screen.
- **Offline friends:** messages wait and send automatically when they sign in.
- **Private Session:** you get a throwaway "Guest" identity on the system Tor, and nothing is saved.
- `shoreline id` prints your ID; `veil-doctor` shows Shoreline's status.

Coming later: photos and files, voice and video clips, group calls, no-internet mode.

## What's new in 0.10.2: Undertow Guard

Undertow's protection centre (Start menu → **Undertow Guard**): Downloads guard, USB guard with Allow prompts, app sandboxes for Firefox / Lagoon / Flash, a security checkup score with Fix buttons, a system-file tamper check and a Lynis deep audit. Details in `SECURITY.md`.

## What's new in 0.10.1

- **Lagoon's equalizer rebuilt.** It's now ten labelled ffmpeg `equalizer` filters plus an automatic preamp (no clipping when you boost). Sliders change the sound live, without restarting the song. If it ever seems dead, run `lagoon-engine eq-test` in Konsole and send the output.
- **The capsule player is back.** The graphite oval from the mockup returns: glass prev/play/next buttons, + / − volume, status LED, and a glowing screen with time, little spectrum, format line, scrolling title, and clickable volume pips (no dot-matrix grid). The EQ / Color themes drawer tucks under it, with Stop and Mini in its tab row.

## What's in the ISO

| Piece | Where it lives | What it does |
|---|---|---|
| Global theme `org.veil.graphite` | `usr/share/plasma/look-and-feel/` | One package tying everything together, plus the default taskbar layout and login splash |
| Taskbar layout | `…/contents/layouts/org.kde.plasma.desktop-layout.js` | Bottom glossy panel: Ω orb launcher, pinned apps, tray, clock |
| Colour scheme `VeilGraphite` | `usr/share/color-schemes/` | Graphite surfaces, steel-blue selection, green = protected, coral = exposed |
| Plasma style `veil-graphite` | `usr/share/plasma/desktoptheme/` | Glass panel background with blur; other widgets fall back to Breeze in Undertow colours |
| Window frames `VeilGraphite` | `usr/share/aurorae/themes/` | Rounded glass title bars, 6 px Aero borders, three round gray buttons on the right |
| App widget style (Kvantum) | built at image time by `usr/lib/veil/build-kvantum-theme` | Glossy buttons, translucent menus and windows |
| Icon theme `VeilGraphite` | `usr/share/icons/` | Your 18 tiles mapped to standard app/folder names, falls back to Breeze Dark |
| Ω orb | `assets/brand/veil-orb.svg` | Start button, distro logo, splash and login logo |
| Lagoon Player | `usr/share/plasma/plasmoids/org.veil.lagoon/`, `usr/bin/lagoon-player`, `usr/bin/lagoon-engine` | Undertow's music app: library with tags, album art and star ratings, Now Playing, SomaFM radio, USB devices, **working 10-band equaliser** with presets, 6 colour themes, Mini mode. Sound via mpv. Space = play/pause, ←/→ = track, ↑/↓ = volume |
| Desktop widgets | layout `.js` | Clock, weather and photo frame down the right side; icons down the left |
| Flash Player (Ruffle) | `/opt/ruffle` (downloaded at build), `usr/bin/veil-flash` | Double-click any `.swf` to play it; Firefox plays Flash on websites via the Ruffle add-on. Put games in `assets/user-flash/` before building to ship them in `~/Games/Flash` |
| Undertow Personalize | `usr/share/plasma/plasmoids/org.veil.personalize/`, `usr/bin/veil-settings` | App for accent colour, wallpaper, glass, animations, taskbar, widgets, icons, text size, sounds, startup music and reset. See `CUSTOMIZE.md` |
| Undertow Start menu | `usr/share/plasma/plasmoids/org.veil.launcher/`, `usr/bin/veil-apps` | Glass two-column start menu behind the Ω orb: search, pinned apps, all apps, user tile, places, glossy Shut down |
| Wallpapers | `usr/share/wallpapers/Veil*` (`tools/make-wallpapers.py`) | Slate, Aurora Night, Deep Lagoon, Glass Ribbons, Midnight Orbs, Twilight Waves, Graphite Horizon. Right-click the desktop → Desktop and Wallpaper |
| Sound theme `veil` | `usr/share/sounds/veil/` (`tools/make-sounds.py`) | Glassy login chime, water-drop notifications, bubble device sounds |
| Startup music | `assets/user-music/`, `usr/lib/veil/startup-sound` | Your own track plays at login (or the Undertow chime). Off: `touch ~/.config/veil/startup-sound-off` |
| Wallpaper `VeilSlate` | `usr/share/wallpapers/` | Generated slate gradient with diagonal blue streaks (4K + 1080p) |
| Login screen | `usr/share/sddm/themes/veil-graphite/` | Glass card, clock, sign-in, session and power controls |
| Boot splash | `usr/share/plymouth/themes/veil/` | Ω orb, glass progress bar, disk-unlock prompt |
| System defaults | `etc/xdg/`, `etc/sddm.conf.d/`, `etc/skel/Desktop/` | Makes all of the above the default for every new user, plus desktop shortcuts |

## Security

See **`SECURITY.md`** for everything Undertow does to protect you, and its honest limits.

## Privacy levels

Click the **shield** in the taskbar to see or change the level.

| Level | What it does | Speed |
|---|---|---|
| **Everyday** (default) | Firewall blocks all incoming connections · encrypted DNS (DNS-over-TLS to Quad9) · ~100k tracker/ad/malware domains blocked, refreshed weekly · a different hardware (MAC) address per network · hostname not sent to routers · AppArmor on · Firefox with telemetry off, strict tracking protection, HTTPS-only and uBlock Origin | Full |
| **Private** | Everyday, plus the **Browser** icon opens **Tor Browser** (downloaded from torproject.org on first use and checked against the Tor Browser Developers signing key before it runs) | Browser is slower |
| **Private Session** | Tails-inspired, **USB only**: a Tor-only firewall goes up first (anything that isn't Tor is redirected into Tor or dropped, including DNS, UDP and IPv6), a random MAC, then Tor starts. Everything stays in RAM and is wiped at shutdown. Ends only by shutting down. | Everything is slower |

From a terminal: `veil-privacy status`, `veil-privacy set everyday|private`, `veil-privacy session`.

**How this differs from Tails:** Tails sets up its Tor-only network before you ever reach the desktop and has had years of security review. Undertow's Private Session switches on from the running desktop. It closes the firewall first and drops existing connections, but anything that ran before you started it already ran with your real connection. For high-risk use, use Tails itself.

## Add your own music

Copy songs into `assets/user-music/` before running `sh build.sh`. They appear in Lagoon Player's playlist, and the file named `startup.mp3` (or the first song) plays when you log in. Only include music you have the right to share if you give the ISO to others.

## If the internet doesn't work

Run `veil-doctor` in Konsole and paste the output. Undertow also checks at every boot: if encrypted DNS can't resolve names on your network, it falls back to the network's own DNS for that boot.

## Build the ISO (one command)

On a **Debian 13** machine or VM with about 12 GB free and internet access:

```sh
sh build.sh
```

It installs the build tools, checks every package name, then builds `undertow-amd64.hybrid.iso`. The first run takes 15–40 minutes; later runs reuse the download cache.

## Install Undertow on a computer

1. Write the ISO to a USB stick (4 GB+) with **balenaEtcher** or **Rufus**.
2. Boot from the USB stick (F12, F2 or Esc at power-on). Undertow starts as a live desktop. Nothing is changed on the computer yet.
3. Double-click **Install Undertow** on the desktop. The installer is Undertow-branded and walks you through language, keyboard and disk ("Erase disk" is the simple option, with a tick-box for encryption), then your name and password.
4. Restart and remove the USB stick when it finishes.

The live user is `veil`; if a password is ever asked for on the live USB, it is `live`.

## How it stays lightweight

* **No recommended extras:** packages install only what they strictly need (`--apt-recommends false`). Everything Undertow uses is listed in `config/package-lists/`.
* **Light apps:** KWrite instead of Kate, mpv instead of a heavier video player, Firefox for PDFs. No KOrganizer, which pulls in the Akonadi database. No printing stack yet.
* **Fonts:** core Noto fonts only, not every script.
* **Background work off:** file indexing (Baloo) is off by default.
* **Low-memory help:** compressed swap in RAM (zram, half of memory).
* **Smaller ISO:** the live filesystem is xz-compressed.

To add an app back, put its package name in `config/package-lists/veil-desktop.list.chroot`.

## Try just the theme (fastest loop)

On an existing Debian 13 / Plasma 6 desktop:

```sh
sudo apt install qt-style-kvantum qt-style-kvantum-themes
make theme                      # installs into ~/.local/share and applies it
sh tools/install-theme.sh --remove   # back to Breeze Dark
```

## Changing the look

* **Colours:** edit `VeilGraphite.colors`, the palette at the top of `tools/gen-theme-svgs.py`, and the colour list in `build-kvantum-theme`.
* **Icons:** drop higher-resolution versions into `assets/icons/source/` (same file names, ideally 512 px or SVG) and run `make assets`. Add names to `ICON_NAMES` in `tools/make-assets.py` to cover more apps.
* **Panel layout:** edit the layout `.js` file. It runs the first time a user logs in.

## Known limits in 0.1

* The icons were cut from your 1408×768 mockup, so each tile is ~106 px upscaled. Swap in your original exports for crisp results.
* The Kvantum style is derived from the stock *KvArcDark* theme by recolouring, so it isn't hand-drawn glossy everywhere yet.
* Hind (from the mockups) isn't packaged in Debian, so Noto Sans is used.
* Private Session uses transparent Tor proxying for apps that don't speak Tor; Tor Browser talks to Tor directly. Bridges (obfs4/Snowflake) are installed but not yet configurable from the shield.
* Encrypted DNS goes to Quad9 by default; change it in `/etc/systemd/resolved.conf.d/veil.conf`. Some hotel/café Wi-Fi login pages need the Browser in Everyday mode.
* In VMs, Undertow automatically turns off blur and shortens animations at first login so it runs smoother (`/usr/lib/veil/vm-tune`).
* Plasma's media controls don't see Lagoon Player yet.
* KDE Wallet is off by default (it popped up confusing encryption prompts). Wi-Fi passwords are saved by NetworkManager instead. Turn the wallet on in System Settings → KDE Wallet if you want it. If it doesn't open, run `lagoon-player` in Konsole and send the output.
* The weather widget asks for your city the first time.
* With recommends off, a needed helper package can be missing (something that works on a full KDE install doesn't start). Tell me what doesn't work and I'll add the package.
* The installer hasn't been through a full install test yet.
* This hasn't been through a full `lb build` and boot yet. Expect a round of fixes the first time it builds; `build.log` shows what failed.
