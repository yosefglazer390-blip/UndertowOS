# Undertow security and anti-surveillance

Undertow aims to be **friendly first, private underneath**. Everything in "Always on" is invisible in daily use. The strongest protections are in **Private Session**.

## Always on (Everyday)

**Network**
* Firewall: nothing on the network can connect in.
* Encrypted DNS (DNS-over-TLS to Quad9), with fallback so you're never stranded offline.
* ~100k tracker, ad and malware domains blocked, refreshed weekly.
* Different hardware (MAC) address per network, random while scanning Wi-Fi.
* Computer name not sent to routers; IPv6 privacy addresses.
* No "am I online?" checks to outside servers (NetworkManager and Firefox).
* No network-discovery broadcasts (Avahi masked); no location service (GeoClue masked).
* TCP timestamps off, so your uptime can't be fingerprinted.

**System**
* Kernel hardening: hidden kernel addresses and logs, BPF/kexec/perf/userfaultfd locked down, ptrace limited.
* Memory hardening at boot: memory wiped on allocate and free, randomised layout, legacy/debug interfaces off.
* Rare network protocols, old filesystems and FireWire (memory-access attacks) disabled.
* No core dumps (they can contain passwords).
* AppArmor on. Automatic **security** updates daily (other updates wait for you).
* KDE Wallet off (no confusing prompts); Wi-Fi passwords kept in root-only files.

**Desktop**
* No KDE telemetry. No "recent files" or activity history. Clipboard not kept after logout; file indexing off.
* Screen locks after 5 minutes and when the laptop wakes.

**Firefox**
* Telemetry, studies, Pocket and sponsored content off. Strict tracking protection, fingerprinting protection, Global Privacy Control, HTTPS-only.
* uBlock Origin. DuckDuckGo search. No link prefetching or "speculative" connections.
* WebRTC can't leak your local IP. Notification requests blocked; form history off.

## Tools you control

| Tool | Where | What it does |
|---|---|---|
| Privacy shield | Taskbar | Everyday / Private (Tor Browser) / Private Session |
| Camera switch | Shield | Removes the webcam driver so no app can use it until you switch it back |
| Microphone switch | Shield | Mutes every microphone |
| Remove hidden info | Right-click a photo/PDF/document in Dolphin | Makes a `.cleaned` copy without GPS, camera, author or edit history (mat2) |
| KeePassXC | Start menu | Offline password manager, no account |
| `veil-doctor` | Konsole | Network and Undertow Guard health report |
| Undertow Guard | Start menu / shield | USB guard, Downloads guard, app sandboxes, checkup, file check, audit |

## Undertow Guard (Start menu → Undertow Guard, or the shield)

Undertow has no traditional antivirus. Instead, Undertow Guard blocks the ways malware actually gets onto a Linux desktop, and checks that nothing has been tampered with.

| Protection | What it does | Default |
|---|---|---|
| **Downloads guard** | `~/Downloads` and USB sticks are mounted `noexec`: files open normally, but programs there can't start. Right-click → **Run anyway (I trust this program)** moves one to `~/Applications` and runs it. | On |
| **USB guard** (USBGuard) | Devices plugged in at boot are allowed; anything new is blocked until you click **Allow** / **Always allow**. Warns when a "USB stick" claims to be a keyboard (BadUSB). | On |
| **App sandboxes** (firejail) | Firefox (firejail's own Firefox profile), Lagoon's mpv engine and Ruffle run walled off: no access to keys, passwords, other apps' data; home is read-only except their own folders. If a sandbox ever fails to start, the app runs normally and it's logged (`veil-doctor` shows it). | On |
| **Checkup score** | 11 plain-language checks (updates, firewall, AppArmor, encryption, screen lock, SSH, …) with **Fix** buttons. | — |
| **Check system files** | `debsums` against Debian's checksums, plus a fingerprint of every Undertow program and security setting taken when the ISO was built. | On demand |
| **Deep audit** | Lynis hardening audit, scored /100, with tips. | On demand |

Turning a protection **on** never needs a password. Turning one **off** asks for it (live USB: `live`), so a bad program can't quietly switch it off.

If a keyboard is ever locked out by USB guard, boot with `veil.usbguard=0` (press `e` in the boot menu and add it to the `linux` line).

**Limits:** Downloads guard stops double-clicked programs and AppImages, but not `bash script.sh` typed on purpose. The integrity check catches accidental or sloppy changes; an attacker who already has root could also edit the fingerprints. Sandboxes reduce damage from a hacked app; they aren't a guarantee.

## Shoreline messenger

* **Transport:** each user is a Tor v3 onion service and messages go directly onion to onion. Tor encrypts each connection end to end and authenticates the onion you connect to. Nothing passes through a server.
* **Who's who:** each user also has an Ed25519 key. When you connect to a friend, Tor guarantees it's really their onion, and Shoreline learns their key from it. When they connect to you, they must sign a fresh challenge with that key. Impostors, unknown keys and changed keys are refused.
* **Strangers** can only send a contact request (name plus a short note), which you accept, decline or block. Nobody can message you until you accept.
* **Verify a friend:** both sides see four words derived from both keys. If they match, no one is in the middle.
* **Tidepools:** every message is sent to each member directly. Members who aren't your contacts are trusted only with the key the Tidepool's creator listed.
* **Nudges** are limited to one per friend every 10 seconds, enforced on both ends.
* **Private Session:** Shoreline uses the system Tor and a throwaway onion, and writes nothing to disk.

**Limits (v1):**
* There's no message-level encryption on top of Tor's yet, so forward secrecy is whatever Tor's circuit gives.
* Chat history is **off** by default. If you turn it on, it's stored unencrypted in your home folder, protected only by disk encryption.
* On the **live USB** (outside Private Session), your Shoreline ID and contacts don't survive a reboot until the encrypted Vault arrives. Install Undertow to keep them.
* Both people must be online for a message to arrive. Messages queue until then.
* Shoreline hasn't been independently reviewed. Use it for everyday chatting. For high-risk work, use established tools such as Briar or Cwtch.

## Private Session (Tails-inspired, USB only)

Choose **"Undertow: Private Session"** in the boot menu (best), or switch it on from the shield.

1. **Tor-only firewall goes up first.** Everything that isn't Tor is redirected into Tor or dropped, including DNS, UDP and IPv6.
2. **Random MAC address**, **Bluetooth off**, **no time-server traffic**.
3. All DNS through Tor; Tor Browser uses the system Tor (no Tor-over-Tor).
4. **USB kill switch:** pull out the USB stick and Undertow powers off instantly.
5. Everything stays in memory and is gone at shutdown.

Started from the boot menu, steps 1–3 happen **before networking starts**, so nothing ever leaves outside Tor. Started from the desktop, anything that already ran used your normal connection.

## Honest limits

* Undertow hasn't had an independent security audit. **For high-risk situations (journalism in hostile places, activism under surveillance), use [Tails](https://tails.net)**, which has years of expert review.
* Private Session uses transparent Tor proxying for apps that don't speak Tor. Use Tor Browser for browsing; other apps may still reveal things about you inside their own traffic.
* Tor bridges (for censored networks) are built into Tor Browser, but not yet configurable for Private Session.
* The live USB has no encrypted persistent storage yet (the Vault from the mockups is next).
* Encryption in the installer is available but not ticked by default yet. **Tick "Encrypt system" when installing.**
