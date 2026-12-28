# Markhor OS

A lightweight, complete desktop operating system **based on Debian stable**,
with [Markhor](https://github.com/mahtab2003/Markhor) — a macOS-inspired
X11 desktop environment written in Rust — as its only, native desktop.
Built from scratch with debootstrap; it is not a remaster of a Debian ISO,
and it is not Debian. Debian is a trademark of Software in the Public
Interest, Inc.; this project is not affiliated with or endorsed by Debian.

> ## No warranty, no liability
>
> **Markhor OS is a hobby project, written with heavy AI assistance.
> Errors are expected — including errors that lose data.** It comes with
> **absolutely no warranty**, and its authors accept **no liability** for
> any damage, data loss, or anything else that happens because you ran it.
> Back up anything you care about before installing, try the live session
> first, and do not use it for anything where failure would actually hurt.
> If it breaks, you get to keep both pieces — and a bug report is welcome.

## Download

Latest release: **Markhor OS 0.1.2 "trust"** (28 December 2026) —
amd64 and arm64 ISOs with SHA-256 checksums on
[GitHub Releases](https://github.com/mahtab2003/MarkhorOS/releases/tag/v0.1.2),
details and known issues on the
[website](https://markhor-os.nxtsdev.com/downloads.html).
**Real hardware is untested**: 0.1.2 was audited in QEMU only and
published for hardware testing after the owner overrode the
real-hardware gate on 27 December 2026. An override is not proof.

## What you get

- Debian stable (the build verifies the current stable codename from the
  mirror; the 0.1.2 ISOs are Debian 13.8 "trixie", Markhor desktop 0.1.4.1):
  amd64 hybrid ISO that boots on BIOS and UEFI, plus an arm64 UEFI-only
  ISO for virtual machines and UEFI ARM systems (not a Raspberry Pi
  image). **UEFI Secure Boot is supported in 0.1.2** through Debian's
  signed live chain — shim-signed (Microsoft-signed) ->
  grub-efi-*-signed -> Debian's signed kernel, no key enrollment —
  proven with Secure Boot on in QEMU for both amd64 and arm64
  (docs/AUDIT-0.1.2.md). The older published 0.1.1 ISOs still need
  Secure Boot off (their live GRUB is unsigned). Secure Boot on real
  firmware is unproven: no Markhor OS image has run on real hardware
  yet (see Known limits).
- Markhor as the only desktop: window manager with compositor, menu bar,
  Dock, launcher, Mission Deck, Notice Center, Control Hub, Settings,
  file manager, terminal, store, notes, calendar, clock, photos, music,
  weather, lock screen, its own polkit authentication agent and its own
  xdg-desktop-portal backend. LightDM with Markhor greeter styling.
- A live session (user `markhor`, password `markhor`, autologin, passwordless
  sudo *in the live session only*) and the **Calamares** installer
  ("Install Markhor OS" in the live session). An installed system has only
  the user you create — no demo user, no autologin, no passwordless sudo:
  everything live-only is written into the live overlay at boot and never
  exists in the image Calamares installs.
- Debian's own repositories by default (`main contrib non-free
  non-free-firmware`, plus updates and security). Your system and apps
  update from Debian, exactly like Debian.

### About Markhor desktop updates (planned, not shipped)

The plan is a small signed APT repository for the Markhor desktop itself,
hosted on GitHub (metadata on Pages, `.deb`s in Releases), with one source
line preconfigured. **That repository does not exist yet, so this ISO does
not preconfigure it** — shipping a source line pointing at nothing would
break `apt update` for everyone. Until it exists, update the desktop by
installing a newer Markhor `.deb` from the Markhor releases. When the repo
lands, it will be one file in `/etc/apt/sources.list.d/` and a keyring in
`/usr/share/keyrings/`; nothing else in the system needs to change. The
design — hosting, signing-key custody options, pinning that stops the
Markhor repo shadowing any Debian package, and rollback — is in
[`docs/SIGNED-REPO-DESIGN.md`](docs/SIGNED-REPO-DESIGN.md), with a local
proof (throwaway test key, nothing published) recorded there. It waits on
the maintainer's key-custody decision; no production key exists yet.

### Non-free firmware, on by default — and reversible

Wi-Fi, GPUs and sound on real laptops mostly do not work without non-free
firmware, so Markhor OS ships it (the full family list is under "Drivers
and firmware" below) and enables Debian's
`contrib non-free non-free-firmware` components. This is a deliberate
hardware-support-over-purity choice, and it is yours to reverse: remove the
`firmware-*` / microcode packages and trim the components in
`/etc/apt/sources.list.d/debian.sources` down to `main`. Nothing in Markhor
itself depends on non-free software.

## What is included and why

The full list is [`config/packages.txt`](config/packages.txt), grouped and
commented. Recommends are left **on** — disabling them globally is how
"lightweight" images end up with a desktop that half-works — and the list
is curated instead. No GNOME, no KDE Plasma. Calamares does pull Qt/KF
libraries; that is the price of a real graphical installer, it is not a
second desktop, and the installer removes itself from the installed system.

| Area | Choice | Why |
| --- | --- | --- |
| Browser | Firefox ESR | Debian's own, security-updated by Debian, no snap/flatpak |
| Files, terminal, settings, store, media apps | Markhor's own | Already in the Markhor `.deb`; duplicating them is bloat |
| Terminal backend | xfce4-terminal + tmux + zsh + xfconf | What `markhor-terminal` actually launches (split panes, tabs) |
| Text editor | Mousepad | Markhor Notes declares no text/plain type and takes no file argument; plain text/config still needs an editor |
| PDF / images | Markhor Preview + poppler-utils | Preview handles PDF and image files (0.1.1 dropped Evince/Ristretto duplicates) |
| Media | Markhor Player + ffmpeg | Player handles video files via ffmpeg/ffplay (0.1.1 dropped the mpv duplicate); no VLC second stack |
| Images | Markhor Photos/Preview + ImageMagick CLI | ImageMagick stays for convert/magick, which Markhor calls; its GUI entry is hidden |
| Archives | Xarchiver, zip/unzip, 7zip | Right-click extract without GNOME's file-roller chain |
| Network | NetworkManager + applet/editor, BlueZ + Blueman, firewalld + Firewall GUI, WireGuard/OpenVPN/OpenConnect VPN, systemd-resolved (opportunistic DNS-over-TLS) | Markhor probes `nmcli`/`bluetoothctl`; Settings covers Wi-Fi/VPN connect, the named GUIs cover firewall rules and VPN import until Settings grows those pages (see "Networking, VPN and firewall") |
| Audio | PipeWire + WirePlumber, pavucontrol | `pactl`/`amixer` included because Markhor probes them |
| Printing | CUPS + cups-filters + system-config-printer, Avahi, Gutenprint/Epson ESC-P-R/Brother laser/HP hpcups/PDF drivers, sane-airscan + ipp-usb | Driverless IPP printing and scanning out of the box, plus the common vendor driver packs for non-driverless printers; socket-activated, so it costs no boot time |
| Fonts | Inter (Markhor's), Noto core + colour emoji, DejaVu, Liberation | Good coverage without the full Noto set (hundreds of MB) |
| Disks | GParted, udisks2, exFAT/NTFS/btrfs/XFS tools | A daily driver must read the USB stick you hand it |
| Keyring | gnome-keyring + Seahorse | Browser/SSH secrets need somewhere to live |
| Memory | zram (zstd, up to 4 GB) | Real headroom on small laptops, no disk swap needed |
| Splash | Plymouth, small custom script theme | Logo fading in on near-black with a thin progress line fed by Plymouth's boot-progress callback; verbose and safe-graphics entries are in the boot menu |

Deliberately **not** included, to stay light: LibreOffice (the single
biggest item in most ISOs — `sudo apt install libreoffice` if you want it),
Thunderbird, GIMP, Flatpak/Snap, an SSH server, games, and every language's
translations (the image is English-only; see known limits). `preload` is
also deliberately absent: it spends RAM guessing which apps you will open;
zram plus the kernel page cache do the useful part without a daemon.

## Drivers and firmware

**Firmware present is not hardware tested.** No Markhor OS image has run
on real hardware yet (see Known limits); the table below is what Debian
firmware/drivers are in the image so a real machine has the best chance
in the live session, not a tested-support claim. The same text ships in
the OS at `/usr/share/markhor-os/drivers-and-firmware.md`, and
[`docs/HARDWARE-TESTING.md`](docs/HARDWARE-TESTING.md) is how a real
machine gets reported. This coverage is in 0.1.2 (stage 4 in `docs/TESTING.md`); the older
0.1.1 ISOs have the smaller original firmware set and none of the
fwupd/isenkram/printer-driver additions.

| Area | In the image (0.1.2) | Notes |
| --- | --- | --- |
| Wi-Fi | Intel iwlwifi, Qualcomm Atheros (ath9k/10k/11k/12k), Broadcom/Cypress brcm80211, MediaTek/Ralink mt76 (incl. MT7921/MT7922), Realtek rtlwifi/rtw88/rtw89, Marvell Libertas, TI Connectivity, Zydas zd1211, Atmel, `firmware-misc-nonfree` | Chip families covered by Debian firmware packages; none tested on real hardware |
| Bluetooth | Intel (in misc-nonfree), Realtek, Atheros, MediaTek, Broadcom (`bluez-firmware`), TI | BlueZ + Blueman already shipped |
| Graphics | Mesa OpenGL/Vulkan/VA-API (Intel/AMD/NVIDIA-nouveau), `firmware-{amd,intel,nvidia}-graphics`, Xorg vendor drivers, Intel VA-API driver (amd64), `glxinfo`/`vulkaninfo`/`vainfo` | **Proprietary NVIDIA driver is not shipped** — nouveau is the default (see Secure Boot below) |
| Audio | Intel SOF signed, `firmware-intel-sound`, Cirrus Logic, Realtek codecs | PipeWire/WirePlumber |
| CPU microcode | `intel-microcode` + `amd64-microcode` (amd64) | No arm64 equivalent exists in Debian |
| Wired | Realtek, Broadcom NetXtreme bnx2/bnx2x, ASpeed, plus in-kernel drivers needing no firmware | Server HBA/NIC firmware (qlogic/netxen/cavium/myricom) not shipped |
| Printers/scanners | Driverless IPP + sane-airscan/ipp-usb, Gutenprint, Epson ESC/P-R, Brother brlaser, HP hpcups, PDF printer | Not printer-driver-all (foomatic) or full hplip; both are one apt install away |
| Firmware updates | fwupd + LVFS remote (enabled), `gnome-firmware` GUI ("Firmware" app) | Markhor Settings has no firmware page yet — known desktop dependency; vendor LVFS participation varies |
| Missing-driver detection | isenkram (GUI popup on insertion + `isenkram-autoinstall-firmware`/`isenkram-lookup`) | Suggests packages; installs only with network + your confirmation |
| Thunderbolt / power | bolt (`boltctl`), power-profiles-daemon (Markhor Settings/session call `powerprofilesctl` — it was missing, so the power-profile control was dead), thermald (amd64) | |

Deliberately not shipped, with reasons: proprietary NVIDIA and Broadcom
STA (wl) drivers (nouveau/brcm80211 defaults; DKMS-built modules are
unsigned — below); `firmware-qcom-soc` (Snapdragon, 298 MiB installed),
`firmware-marvell-prestera` (switch ASICs, excluded even though
firmware-libertas recommends it), `firmware-netronome`, TV/codec
firmware (siano/ivtv/samsung); the b43 installer (downloads/extracts
firmware at install time — cannot work offline or live) and
firmware-ipw2x00 (requires accepting an Intel licence in its preinst;
we do not pre-accept licences, so isenkram/apt offers it and you accept
it yourself); fingerprint support (`fprintd` — Markhor Settings has no
enrolment UI yet, so the daemon alone would be a dead feature; known
desktop dependency).

### Secure Boot and kernel modules

The stock path needs no key enrolment: Microsoft-signed shim →
Debian-signed GRUB → Debian-signed kernel, and every in-tree driver is
signed by Debian. With Secure Boot on, the kernel runs in lockdown and
**refuses unsigned kernel modules** — anything DKMS builds on your
machine (proprietary NVIDIA, Broadcom STA, VirtualBox, out-of-tree
Wi-Fi drivers) will not load until you enrol your own MOK key
(`mokutil --import`, reboot, enrol in MokManager) and sign the modules,
or turn Secure Boot off and lose the verified boot chain. Prefer the
in-tree driver where one exists.

## Networking, VPN and firewall

This stack is in 0.1.2 (stage 5 in `docs/TESTING.md`); the older
0.1.1 ISOs have the static nftables ruleset and no VPN plugins. The same text ships in
the OS at `/usr/share/markhor-os/networking-vpn-firewall.md`.

- **Firewall: firewalld (nftables backend) + the Firewall GUI**
  (`firewall-config`), default zone `public` target DROP — the same
  default-drop incoming posture as 0.1.1's static ruleset, but a
  user can now open a port/service in a polkit-gated GUI (Permanent
  configuration survives reboot) instead of hand-editing nft rules.
  Chosen over ufw+gufw (iptables-nft chains a stray
  `nft flush ruleset` silently wipes) and over a hand-rolled
  GUI+privileged helper. `nftables.service` is masked so its
  flush-ruleset unit can never wipe firewalld's table. Only mDNS
  (UDP 5353, Avahi discovery) and dhcpv6-client are open; no SSH
  server, CUPS localhost-only. Markhor Settings has no firewall
  page yet — known desktop dependency, the Firewall app is the GUI.
- **VPN: WireGuard (native + `wg`/`wg-quick`), OpenVPN and
  OpenConnect** NetworkManager plugins. Import `.ovpn`/WireGuard
  `.conf` in Advanced Network Configuration
  (`nm-connection-editor`) or `nmcli connection import`, then
  connect from Markhor Settings → Network → VPN (Settings lists and
  toggles VPNs; it has no import UI yet — desktop gap). Passwords
  stored "for this user" go to the login keyring, not plaintext;
  connection files are root-only 0600. PPTP (broken MS-CHAPv2/MPPE)
  and vpnc (IKEv1) are deliberately not preinstalled, nor are
  L2TP/IKEv2 — all apt-installable. The OpenConnect GUI editor is
  also not shipped: it hard-depends on WebKitGTK (~97 MB) for its
  SSO webview; the plugin + `nmcli` work, the GUI is one apt
  install for organisations that need SSO.
- **DNS: systemd-resolved with opportunistic DNS-over-TLS**
  (NetworkManager `dns=systemd-resolved`, without which NM's
  per-connection `dns-over-tls` property silently does nothing).
  Encrypted when the server supports it, plain fallback so
  DHCP-only resolvers and captive portals keep working; strict
  fail-closed DoT is per-connection opt-in. No third-party fallback
  DNS. Avahi keeps mDNS; LLMNR off.
- **Wi-Fi privacy:** scan MAC randomisation (NM default) plus a
  stable per-network randomised MAC for saved networks (iOS/Android
  private-address behaviour, per-network opt-out documented);
  Ethernet keeps the hardware MAC. NetworkManager connectivity
  checking is off (no phoning a vendor server on every join);
  Firefox captive-portal detection still works.
- **Not proven:** no real Wi-Fi, VPN server or captive portal has
  run this image — QEMU virtual Ethernet + fixture VPN imports +
  firewall rules only. Hotspot internet sharing needs
  forwarding+masquerade enabled in the Firewall app (no forwarding
  by default) and is untested on hardware.

## Security defaults — sane desktop defaults, not a hardened server

- **Firewall on, default-deny incoming**: 0.1.1 shipped a static
  `nftables` ruleset (`/etc/nftables.conf`, no GUI); 0.1.2 ships
  firewalld with the same posture plus a GUI (see
  above). Outgoing is unrestricted and replies are accepted; the
  only incoming exceptions are loopback, ICMP/ICMPv6, mDNS
  (UDP 5353, link-local, Avahi driverless-printer discovery) and
  dhcpv6-client. No TCP port is opened by default — CUPS listens
  on localhost only.
- **Automatic security updates on** (`unattended-upgrades`): package lists
  refresh daily and only the Debian **security** suite installs itself;
  point/feature updates still wait for you, and it never reboots on its
  own. Turn it off in `/etc/apt/apt.conf.d/20auto-upgrades`.
- **AppArmor enforcing** with Debian's shipped profiles (Firefox and
  friends), **no SSH server** (client only), **no telemetry** — nothing in
  the image phones home; the only network defaults are Debian's signed
  repositories, NetworkManager, time sync and Avahi discovery.
- Debian packages are verified against Debian's archive keyring, exactly
  like Debian. **Secure Boot:** 0.1.2 boots with it on through Debian's
  signed shim/GRUB/kernel chain (QEMU-proven both architectures, real
  firmware unproven); the older 0.1.1 ISO needs it off. The installed
  system gets Debian's signed shim and GRUB either way.
- The live session's `markhor` / `markhor` login and passwordless sudo are
  live-only and documented on the ISO; an installed system has only the
  user you create, with a password and normal sudo.
- That is the whole claim. This is a young hobby desktop with sensible
  defaults, not an audited or hardened system — see the no-warranty box.

## Known limits, honestly

- **Tested in QEMU, not on real hardware.** Live boot and installation are
  exercised in virtual machines before release (see `docs/TESTING.md` for
  exactly what was and was not proven, with screenshots). Wi-Fi, GPUs,
  suspend, function keys and firmware quirks are unproven until someone
  runs it on a real machine. If that someone is you,
  [`docs/HARDWARE-TESTING.md`](docs/HARDWARE-TESTING.md) is the test kit:
  USB writing per operating system, a pass/fail checklist, an anonymised
  log collector (in the 0.1.2 image at
  `/usr/share/markhor-os/collect-hw-logs.sh`, and in this repo at
  `tools/collect-hw-logs.sh`) and where to send the report.
- Secure Boot in 0.1.2 is QEMU-proven on both architectures but
  unproven on real firmware, and the UEFI GRUB menu renders black in
  our QEMU tests (timeout boots the default entry; Plymouth and the
  desktop render normally). The older 0.1.1 ISO needs Secure Boot off.
- **Back up before installing; erase-disk deletes everything on the
  chosen disk.** Encrypted (LUKS2, unencrypted ESP + /boot, like
  Debian's guided encrypted layout) and manual dual-boot installs
  are QEMU-proven on amd64 in 0.1.2 (see `docs/AUDIT-0.1.2.md`) —
  not on real hardware, and **Windows dual-boot is not proven** (no
  NTFS/BitLocker test). The install-alongside option is untested, and
  arm64 encrypted graphical unlock is unproven in QEMU (serial-console
  unlock only). The older 0.1.1 ISOs do not have this layout. If you lose an encryption passphrase, the
  data is unrecoverable; there is no reset.
- amd64 and arm64 (UEFI) ISOs; no Raspberry Pi image yet, and armhf/i386
  are desktop-.deb only. X11 only — Markhor is an X11 desktop; there is no Wayland
  session.
- English-only image: package translations are excluded at build time to
  save a few hundred MB. The installer can set locale, keyboard and
  timezone, but application translations stay English until you delete
  `/etc/dpkg/dpkg.cfg.d/markhor-os` and reinstall the packages you care about.
- LightDM's login window is the GTK greeter with the Highlands wallpaper (the desktop default, live and installed alike), the installed user shown/preselected so only the password is typed, icons
  and font. Markhor has no greeter of its own yet, so the login box itself
  does not look like the rest of Markhor. Its lock screen does.
- No Markhor APT repository yet (see above); the desktop updates by `.deb`.
- The desktop is young (0.1.x) and the distro is younger. Expect rough
  edges; that is what the no-warranty box at the top means.

## Building it yourself

On Debian or Ubuntu, as root:

```sh
sudo apt install debootstrap debian-archive-keyring squashfs-tools \
    grub-pc-bin grub-efi-amd64-bin grub-common xorriso mtools dosfstools curl
mkdir -p input && cp /path/to/markhor_X.Y.Z_amd64.deb input/
sudo ./build.sh
```

`build.sh` verifies the current Debian stable from the mirror, debootstraps
it from scratch, installs `config/packages.txt`, installs the single
Markhor `.deb` input (override with `MARKHOR_DEB=/path/to.deb`), applies
`config/overlay/` and the Calamares configuration, and writes a hybrid
BIOS+UEFI ISO plus checksum and build info to `out/`. Stages are stamped
and apt downloads are cached in `work/`, so re-runs resume;
`sudo ./build.sh clean` removes `work/` (guarded: it refuses any path
outside this repository). The arm64 ISO cross-builds with
`./build-arm64.sh` (debootstrap --foreign + qemu-user binfmt;
`config/packages-arm64.txt`); see the script header for host tools.

Why not live-build? The first ISO was built on Ubuntu 24.04, whose
`live-build` package is Ubuntu's old fork (3.0~a57), not Debian's, and
aiming it at Debian stable is a known source of breakage. debootstrap +
Debian's own live-boot/live-config + squashfs + xorriso is the same
machinery live-build wraps, with every step visible in one script.

## Licence

Our code — build scripts, configuration, branding glue — is
**GPL-3.0-or-later** (see `LICENSE`). Debian packages keep their own
licences; non-free firmware and microcode are redistributable under their
vendors' terms and are not free software. Markhor itself is GPL-3.0.
See `THIRD_PARTY.md`.
