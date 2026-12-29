# Undertow

A friendly everyday desktop with privacy underneath. Built on **Debian 13 "trixie"** with **KDE Plasma 6**, themed in **Undertow Graphite**: smoked graphite glass, glossy icon tiles and blue light streaks on slate.

This is **Undertow 1.0.42** (the first stable release was 1.0; formerly Veil OS). Every update gets its own number: 1.0.1, 1.0.2… It builds a bootable live ISO that starts straight into the Undertow Graphite desktop, with an easy installer, Lagoon Player, the Shoreline messenger, Undertow Guard, a Tails-inspired Private Session, the Undertow Start menu, 18 wallpapers, a sound theme, Flash games via Ruffle, and **Undertow Personalize** for customizing it all yourself (see `CUSTOMIZE.md`).


## Undertow 1.0.42

- **The clock sets itself.** Undertow now checks the time with trusted HTTPS sites at startup and every hour (through Tor in a Private Session), and keeps it steady with Debian's time sync. Virtual machines and PCs shared with Windows often keep their clock in local time, which left Undertow hours behind, and apt then refused Debian's updates. Updates now fix the clock first too.


## Undertow 1.0.41

- **A matching set of app icons:** every app now has the same dark glass tile with a neon edge, including the browsers, Shoreline, Tide Pool, Treasure Chest and the everyday apps. Welcome and Install Undertow get their own tile, and the default profile picture matches too.
- **A new Start orb:** the Ω and wave in round glass with a neon rim, on the Start button, the boot screen, the login screen, the installer and the screensaver.


## Undertow 1.0.40

- **Riptide Player**, Undertow's video player. Videos you open from your files play in it.
  - **The window:** glass controls fade away while you watch. Drop a video onto the window, double-click for full screen, or float it small in a corner above your other windows (mini mode).
  - **Subtitles:** the ones inside a video, and .srt or .vtt files sitting next to it (or in a Subs folder), with bigger and smaller sizes.
  - **Picking up where you left off:** recent videos with thumbnails, and on to the next video in the folder when one ends.
  - **Good manners:** it keeps the screen from sleeping or locking while a video plays, and pauses Lagoon's music when one starts. In a Private Session it doesn't remember what you watched.


## Undertow 1.0.39

- **NVIDIA graphics:** the live USB and new installs now include the firmware that NVIDIA graphics cards need with the built-in driver, so they're more likely to show a picture on real PCs.


## Undertow 1.0.38

- **Shoreline profile pictures:** click your picture to choose one from your files, from Undertow's built-in pictures, or your account picture, then drag and zoom to frame it. It's made small and square first, which also strips hidden photo info like location, and goes to your contacts and Tidepool members over Tor like your messages. Their pictures show in your contact list, chats and Tidepools. Pictures that arrive are checked before they're shown, and a Private Session forgets them when it ends.


## Undertow 1.0.37

- **Shoreline:** the Lagoon player at the bottom of the sidebar fits inside its box again. The buttons under it were a little too wide for the sidebar and stretched that whole corner past the edge; they now share the space.


## Undertow 1.0.36

- **Proton Mail is Undertow's email.** It opens in a private window of its own, with a glossy Undertow bar. It works with every Proton account, free ones included. It keeps its own profile, separate from your browser, and shows only Proton's pages (other links open in your browser). New mail shows up as notifications, and the unread count sits on its taskbar button. Attachments save to Downloads. Email links anywhere in Undertow open a new message in it. Closing the window keeps it in the tray, and it can start there when you log in. In a Private Session it goes through Tor.
- **Proton's own app, if you have a paid plan:** the "Proton's app" button installs Proton's official Proton Mail app (still a beta on Linux) straight from proton.me, after checking it against Proton's published checksum. Run it again to update.

## Undertow 1.0.35

- **Sonar:** see how hard your computer is working. A glass gadget on the desktop, like the old Vista sidebar meters, with dials for the processor and memory and a trace of your network. Click it for the full window: two minutes of graphs for the processor (with every core), memory, network and disk; the programs using the most, where you can end one that's stuck; and what's inside your computer.
- **Updates without internet:** every release now also comes as one offline file, `undertow-offline-X.tar`, that carries any new programs with it. Copy it onto a USB stick, plug the stick into Undertow, and it offers to install it. Everything in it is signed and checked, just like online updates.
- **Tide Notes** (new in 1.0.34): encrypted notes and a journal, with sticky notes you can pin to the desktop. They lock when your screen does, and live inside your Vault when it's open.

## Undertow 1.0.34

- **Tide Notes:** encrypted notes and a journal, with sticky notes you can pin to the desktop and type into. Everything is encrypted with your own Tide Notes password, kept inside your Vault while it's open, and locked when your screen locks.

## Undertow 1.0.28

- **Seashell Paint:** Undertow's own paint program, in the spirit of the classic Paint with a glossy Aero toolbar. Pencil, brush, spray can, eraser, fill bucket, colour picker and text; lines, rectangles, rounded rectangles and ellipses (outline, filled or both; hold Shift for straight lines, squares and circles); a size slider; two colours (left and right mouse button, X swaps them) from a 28-colour palette or any colour; undo and redo; zoom (Ctrl + scroll); new pictures in common sizes; open and save PNG, JPEG, BMP and WebP. Keyboard shortcuts for every tool. Opens pictures from My Files too (Open with → Seashell Paint).
- **Tux Paint:** the much-loved drawing program for kids, with its stamps, is installed alongside it.

## Undertow 1.0.27

- **Your Music, Pictures, Documents, Videos and Downloads folders** now exist from the start (they were missing, so Lagoon Player's library looked empty with no hint why).
- **Lagoon Player** says so when your library is empty, with buttons to open the Music folder, choose another folder, or look again.
- **Drag and drop your music in:** drop songs or whole album folders onto Lagoon Player's window and they're copied into your Music folder (album folders stay together, nothing is added twice, your originals stay put). Drop them on the desktop player and they're added and start playing. There's also a **Music** folder on the desktop to drop files straight into. (The desktop's Lagoon launcher is now called "Lagoon Player".) `lagoon-engine import` does the same from a terminal.

## Undertow 1.0.26

- **Welcome to Undertow:** a glossy first-run setup that opens the first time you log in after installing. Six steps: Welcome, About you (name and picture), Your look (Graphite or Abyss, accent colour, wallpaper), Privacy (Everyday or Private), Extras (mini player, widgets, startup music, sounds, glass) and All set. Every choice applies as you click. It stays in the Start menu as "Welcome to Undertow".
- **Install Undertow icon fixed:** the desktop icon and Start-menu entry now use Undertow's own launcher (`undertow-install`), which opens the installer on the live desktop's Wayland (or X11) screen. Before, it went through Debian's launcher and could silently fail to appear. If it ever can't start, you now get a message with the details.
- **Lagoon Player media controls:** Lagoon now shows up in the panel's media controls and on the lock screen with the song, artist and album art, and the keyboard's play / pause / next / previous keys work (`lagoon-mpris`).
- **Lagoon plays on by itself:** the play queue lives in the audio engine now, so Next, Previous and moving on to the next song work even with Lagoon's window closed.
- **Lagoon Mini Player (desktop):** a new glassy "Aero" desktop player: a rounded-triangle glass shell with a glowing aqua-to-blue rim, a lens-shaped screen showing the **song title** (it scrolls when it's long), artist and album, track number (01/12), a seven-segment clock, time remaining, bitrate and format, and a curved spectrum. Underneath: a seek slider with a glass thumb, play, stop, previous and next gel buttons, a brushed-metal volume knob with a green level ring (drag it, scroll anywhere, or use the rocker on the left edge), mute, repeat (off / all / one song) and shuffle. The top keys make it small (a little glass pebble), open Lagoon, or close it. Add it with "Mini player on desktop" in Lagoon or from Add Widgets; music keeps playing there when you close Lagoon's big window. Double-click its screen to open Lagoon.
- **Shuffle and repeat** for Lagoon's engine (`lagoon-engine shuffle on|off|toggle`, `repeat off|all|one|cycle`, `mute`); the panel's media controls can switch them too.
- **Player bar in Lagoon and Shoreline:** inside Lagoon's window the capsule is replaced by a slim glossy player bar (album art, scrolling LCD title, seek bar, volume, play controls), and the same bar sits at the bottom of Shoreline's contact list.
- **Mesocyclone (weather):** named after the rotating heart of a supercell storm. A glassy weather app over an animated sky (drifting clouds, rain, snow, stars, lightning): now, feels-like, high and low, wind, humidity, UV, pressure, visibility, sunrise and sunset, the next 24 hours, 7 days with temperature ranges, and severe-weather alerts from the National Weather Service in the US. Every request goes **through Tor** (the Private Session's, Shoreline's, or a small one of its own that stops when idle), and it never looks up where you are: you choose your places. Forecasts from Open-Meteo, no account or key. °F or °C. A desktop card (Mesocyclone Weather) replaces KDE's weather widget, and `mesocyclone` works in a terminal.
- **Metadata scrubber:** right-click photos, documents, PDFs, music, videos or a whole folder in My Files → Hidden info → "Remove hidden info…" or "Show hidden info". It lists what each file gives away in plain words (where it was taken, camera or phone, dates, names, software, comments, edit history), then cleans the originals or makes clean copies, your choice. PDFs keep their text. Also in the Start menu as Metadata Scrubber, and `undertow-scrub` in a terminal.
- **Seven new wallpapers:** Glass Orbit, Emerald Coil, Prism Drift, Chrome Tendrils, Aqua City, Bubble Wave and Aurora Glass, in Personalize and the Welcome app.
- New packages: `python3-dbus`, `python3-gi`, `accountsservice`, `fonts-noto-cjk` (so Chinese, Japanese and Korean song titles show properly).

## Undertow 1.0.25: Milestone 2 finished

- **Tor bridges:** for networks that block Tor. Pick one in the privacy shield: Snowflake, obfs4 (Tor's built-in bridges, fetched fresh from Tor Browser's list whenever the ISO is built), or paste your own from bridges.torproject.org. A running Private Session reconnects at once, and the shield now shows Tor's progress ("Connecting to Tor… 45%"). Also `veil-privacy bridges snowflake|obfs4|off|paste`.
- **Unsafe Browser:** in a Private Session, "Sign in to Wi-Fi (Unsafe Browser)" opens a bright red, throwaway Firefox for hotel, café and airport login pages. It's the only thing allowed past the Tor-only firewall, only while it's open, using the network's own DNS; it can't see your home folder and forgets everything when closed.
- **Encrypted Vault:** a LUKS2-encrypted space in the free part of your USB stick that keeps files between sessions, Private Sessions included. Set it up, unlock and lock it from the shield or the Encrypted Vault app; it's the Vault folder in your home folder, and Undertow offers to unlock it when you log in. Your Tor bridges are saved in it too. Undertow itself isn't touched.
- New packages: `obfs4proxy`, `snowflake-client`.

## Undertow 1.0.24

- **New logo everywhere:** the Ω-and-waves logo from the boot screen now replaces the old orb on the Start button, the Install Undertow icon, the distributor logo and the installer.
- **Installer makeover:** a new welcome page (Sunlit Deep art, the logo and the Undertow wordmark), glossy Aero Back / Next / Cancel buttons and progress bar, a deeper sidebar with the current step in Undertow blue, and a bigger window. The links on the welcome page now go to the GitHub project, its issues and its releases.
- **Installer slideshow:** seven slides on Undertow's wallpapers, each with the real app icons: Welcome, Private by default, Shoreline, Lagoon Player and live radio, Reef Chess / Coral Keys / Flash, Make it yours, and Almost there. They fade in, advance every 8 seconds and show progress dots.
- Artwork is made by `tools/make-installer-art.py` (also run by `tools/make-assets.py`).

## Undertow 1.0.23

- **Fix: Lagoon Player wouldn't open** ("Duplicate property name" at main.qml:254). The radio's presets used the same name as the equaliser's presets; the radio's are now `radioPresets`.
- **Install an update from a file:** `undertow-update install-file ~/Downloads/undertow-update-X.Y.Z.tar.xz` installs an update you downloaded yourself (put its `.sig` beside it), so fixes can go straight into a machine or VM without GitHub. It still has to carry Undertow's signature.
- `tools/check-qml.py` now catches a property declared twice in one object, and no longer loses track of the file after a JavaScript pattern like `/'/g` (which is how it missed this one).

## Undertow 1.0.22

- **Lagoon Player: live radio on SW, AM, FM and WB.** The Radio tab is now a tuner with an LCD frequency display, a dial you can drag (or scroll), ◀ ▶ to step, ◀◀ ▶▶ to jump between stations, and ★ presets (right-click to remove). Bands: **SW** (shortwave, with the broadcast bands marked in metres), **AM**, **FM**, **WB** (the seven NOAA weather channels) and **Online** (SomaFM, as before).
  - **With a USB radio stick (RTL-SDR)** it's real over-the-air radio, private and offline: FM and weather band work with any stick; AM and shortwave need an RTL-SDR Blog V4 (or a V3). **Scan** sweeps the band and puts the stations you can receive on the dial. While it's live, the play button mutes (live radio can't pause).
  - **Without one**, each band is filled with real stations' internet streams from the free Radio Browser directory (radio-browser.info), placed at their dial frequency when their name gives it; switch between Antenna and Internet any time.
  - Under the hood: `lagoon-radio` (status, stations, tune, scan, stop) drives `rtl_fm`/`rtl_power` into Lagoon's mpv engine; the `rtl-sdr` package is now installed.

## Undertow 1.0.21

- **Reef Chess: a nobler knight.** Redrawn in the classic style: the head tilts down to a low, rounded muzzle, with a deep notch under the jaw, a long nose and high forehead, the ear up and forward, a slimmer arched neck with its mane, and a clear eye. The app icon's knight matches.

## Undertow 1.0.20

- **Reef Chess coach (on Easy).** Playing the computer on Easy, each of your moves is checked: small tags mark a **?? Blunder** (you threw away a lot), **? Mistake** (you gave away some) and **✕ Miss** (your opponent handed you a chance, or a forced mate, and you let it go). The tag pops onto the square your piece landed on and sits beside the move in the list; hover it to see the move that was better. A line under the status counts them. It judges the change in your chances of winning (so dropping a pawn when far ahead isn't a "blunder"), and works on the advantage bar's background thread, even with the bar turned off.
- The queen and the rook are easier to tell apart at small sizes: the queen's crown flares out with bigger pearls; the rook is a stockier tower.

## Undertow 1.0.19

- **Reef Chess: redesigned pieces.** New smooth, symmetric shapes with classic proportions: every piece stands on the same two-step base, the height order runs clearly from pawn to king, the queen wears a five-pearl crown, the king a cross over a flared crown, and the knight is a proper horse's head with ear, eye and flowing mane. Same Frutiger Aero glass finish; the app icon's knight matches.

## Undertow 1.0.18

- **Reef Chess goes Frutiger Aero.** New gel-glass pieces (white in clear sky glass, black in deep ocean glass that glows cyan inside), a glossy aqua bezel, glass squares that shine, a gleam across the board, lime highlights for the last move and selection, and bubble-shaped move dots. The board themes are now **Aero** (aqua, the default), **Grass**, **Midnight** and **Coral**; the app icon matches.

## Undertow 1.0.17

- **Reef Chess, polished.**
  - **Sounds:** soft glassy clicks for moves and captures, a chime for check, and little tunes when you win, lose or draw (🔊 Sound turns them off). Made by `tools/make-chess-sounds.py`.
  - **Look back through the game:** click any move in the list, use the ⏮ ◀ ▶ ⏭ buttons, or press ← → Home End. An orange banner shows where you are; click it (or the board) to return to the game.
  - **Advantage bar** beside the board shows who's ahead (and "M3" for a forced mate), worked out on its own background thread so the computer never slows down. Turn it off with "Advantage bar".
  - **Hint** now draws an orange arrow from the piece to its square.
  - **Look and feel:** captured pieces shrink and fade, a king in check shakes, your pieces lift when you hover over them, four board themes (Ice, Lagoon, Midnight, Coral), and a new end-of-game card with the winner's king, the game's stats and "Replay the game".

## Undertow 1.0.16

- **Reef Chess, a chess game for Undertow.** Play the computer (Easy, Medium or Hard) or a friend on the same screen. Click a piece then a square, or drag it; legal moves show as dots, the last move and checks light up, and pawns that reach the end ask what to become. **Undo**, **Hint** (the computer suggests a move), **Flip**, captured pieces with the material score, and the full move list. Your game is saved and comes back next time. Find it in the Start menu under Games.
- All the rules are there (castling, en passant, promotion, checkmate, stalemate, and draws by repetition, the fifty-move rule or too little material), checked against the standard perft test positions. The computer thinks on a background thread so the board never freezes. The rules and computer player (`org.veil.chess/contents/code/chess.mjs`) are shared with the browser version, and the piece set is original artwork (`tools/make-chess-pieces.py`).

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
