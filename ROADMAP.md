# Undertow roadmap

## Milestone 1: build system + Undertow Graphite look ✅ (this drop)
Live ISO on Debian 13 + KDE Plasma 6; global theme, window frames, panel, Kvantum style, icons, wallpaper, login, splash and boot screens.

## Milestone 2: privacy layer ✅ (0.4, untested on hardware)
- **Everyday (default):** nftables firewall (deny inbound), encrypted DNS (systemd-resolved DNS-over-TLS), tracker/ad blocklist, AppArmor profiles on, no telemetry, MAC address randomisation in NetworkManager.
- **Private:** Tor as a system service + Tor Browser; one-click "New identity".
- **Private Session (Tails-inspired):** separate boot entry; amnesic (RAM only), all traffic forced through Tor by firewall, Unsafe Browser for captive portals only.
- **Privacy shield** in the system tray (Plasma applet) to switch levels in plain language, matching the mockup.
- Next: bridge settings in the shield, Unsafe Browser for captive portals, boot-menu entry that starts Private Session before the desktop.
- **Encrypted Vault:** LUKS2 persistent storage on the USB stick, unlock on the welcome screen.

## Milestone 3: Undertow apps and first-run
- First-run setup (name, wallpaper, privacy level) as a small Qt/QML app.
- ✅ Lagoon Player skin + playlist (0.3). Next: MPRIS so Plasma media controls see it, album art, real equaliser.
- Calamares installer branding.

## Milestone 4: polish
- Hand-drawn Kvantum SVG for full glossy controls.
- Vector (SVG) versions of every icon, more app coverage.
- Signed APT repository for Undertow packages and updates; reproducible builds.
