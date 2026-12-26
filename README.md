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

## What you get

- Debian stable (the build verifies the current stable codename from the
  mirror; the 0.1.1 ISO is Debian 13.8 "trixie", Markhor desktop 0.1.4.1):
  amd64 hybrid ISO that boots on BIOS and UEFI, plus an arm64 UEFI-only
  ISO for virtual machines and UEFI ARM systems (not a Raspberry Pi
  image). **Secure Boot must be off to boot the published 0.1.1 ISOs**
  (their live GRUB is unsigned). The builders in this repository now
  produce a signed live chain — Debian's shim-signed (Microsoft-signed)
  -> grub-efi-*-signed -> Debian's signed kernel, no key enrollment —
  proven with Secure Boot on in QEMU for both amd64 and arm64
  (docs/TESTING.md, 0.1.2-dev section); it ships with the next release,
  not 0.1.1. The installed system already gets Debian's signed shim
  and GRUB.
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
`/usr/share/keyrings/`; nothing else in the system needs to change.

### Non-free firmware, on by default — and reversible

Wi-Fi, GPUs and sound on real laptops mostly do not work without non-free
firmware, so Markhor OS ships it (Intel/AMD graphics, iwlwifi, Realtek,
Atheros, Broadcom, SOF audio, CPU microcode) and enables Debian's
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
| Network | NetworkManager + applet, BlueZ + Blueman | Markhor probes `nmcli`/`bluetoothctl`; GUIs as fallback |
| Audio | PipeWire + WirePlumber, pavucontrol | `pactl`/`amixer` included because Markhor probes them |
| Printing | CUPS + cups-filters + system-config-printer, Avahi | Driverless IPP printing works out of the box; socket-activated, so it costs no boot time. Vendor driver packs (gutenprint etc.) are one `apt install` away |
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

## Security defaults (0.1.1) — sane desktop defaults, not a hardened server

- **Firewall on, default-deny incoming** (`nftables`, `/etc/nftables.conf`):
  outgoing is unrestricted and replies are accepted; the only incoming
  exceptions are loopback, ICMP/ICMPv6, and mDNS (UDP 5353, link-local,
  which Avahi needs for driverless-printer discovery). No TCP port is
  opened by default — CUPS listens on localhost only. Open a port by
  adding a rule to that file; there is no firewall GUI.
- **Automatic security updates on** (`unattended-upgrades`): package lists
  refresh daily and only the Debian **security** suite installs itself;
  point/feature updates still wait for you, and it never reboots on its
  own. Turn it off in `/etc/apt/apt.conf.d/20auto-upgrades`.
- **AppArmor enforcing** with Debian's shipped profiles (Firefox and
  friends), **no SSH server** (client only), **no telemetry** — nothing in
  the image phones home; the only network defaults are Debian's signed
  repositories, NetworkManager, time sync and Avahi discovery.
- Debian packages are verified against Debian's archive keyring, exactly
  like Debian. **Secure Boot:** the published 0.1.1 ISO needs it off
  (unsigned live GRUB); the current builders sign the live chain with
  Debian's shim/GRUB/kernel (QEMU-proven, next release). The installed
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
  log collector (`tools/collect-hw-logs.sh`) and where to send the report.
- Secure Boot must be off to boot the published 0.1.1 ISO. The signed
  live chain in the current builders is QEMU-proven on both
  architectures but unproven on real firmware, and the UEFI GRUB menu
  renders black in our QEMU tests (timeout boots the default entry;
  Plymouth and the desktop render normally).
- **Back up before installing; erase-disk deletes everything on the
  chosen disk.** Encrypted (LUKS2, unencrypted ESP + /boot, like
  Debian's guided encrypted layout) and manual dual-boot installs
  are QEMU-proven on amd64 in the unreleased 0.1.2-dev builders only
  (see `docs/TESTING.md`) — **not** in the published 0.1.1 ISOs, not
  on real hardware, and **Windows dual-boot is not proven** (no
  NTFS/BitLocker test). If you lose an encryption passphrase, the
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
