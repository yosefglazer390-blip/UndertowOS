# Undertow roadmap

## Milestone 1: build system + Undertow Graphite look ✅ (this drop)
Live ISO on Debian 13 + KDE Plasma 6; global theme, window frames, panel, Kvantum style, icons, wallpaper, login, splash and boot screens.

## Milestone 2: privacy layer ✅ (finished in 1.0.25, untested on hardware)
- ✅ **Everyday (default):** nftables firewall (deny inbound), encrypted DNS (systemd-resolved DNS-over-TLS), tracker/ad blocklist, AppArmor profiles on, no telemetry, MAC address randomisation in NetworkManager.
- ✅ **Private:** Tor as a system service + Tor Browser; one-click "New identity".
- ✅ **Private Session (Tails-inspired):** amnesic (RAM only), all traffic forced through Tor by the firewall, with its own boot-menu entry that starts it before the desktop.
- ✅ **Privacy shield** in the system tray (Plasma applet) to switch levels in plain language, matching the mockup. Shows Tor's connection progress.
- ✅ **Tor bridges** in the shield (1.0.25): Snowflake, Tor's built-in obfs4 bridges (refreshed from Tor Browser's list every build), or paste your own.
- ✅ **Unsafe Browser** for captive portals (1.0.25): a red, throwaway Firefox that alone may skip Tor in a Private Session, only while it's open.
- ✅ **Encrypted Vault** (1.0.25): LUKS2 storage in the USB stick's free space, keeps files and bridges between sessions; offers to unlock at login and from the shield.
- Next: unlock the Vault on the login screen itself; keep chosen settings (Wi-Fi passwords, wallpaper) in the Vault too.

## Milestone 3: Undertow apps and first-run
- ✅ First-run setup (1.0.26): Welcome to Undertow, with name and picture, theme and wallpaper, privacy level and extras.
- ✅ Lagoon Player skin + playlist (0.3), 10-band equaliser, and live radio (SW / AM / FM / WB) with an RTL-SDR stick or internet streams (1.0.22). ✅ Media controls (MPRIS) with album art, and a mini player for the desktop and Shoreline (1.0.26).
- ✅ Calamares installer branding (1.0.24): the new Ω-and-waves logo, welcome page, Aero buttons and progress bar, app-tour slideshow, GitHub links.
- ✅ Reef Chess (with a coach, game review and hints) and the Coral Keys piano with a sequencer and MIDI import / export.

## Milestone 4: polish
- Hand-drawn Kvantum SVG for full glossy controls.
- Vector (SVG) versions of every icon, more app coverage.
- ✅ Signed updates: GitHub releases publish gpg-signed update bundles, installed with `undertow-update install` or `install-file`.
- Signed APT repository for Undertow packages; reproducible builds.
