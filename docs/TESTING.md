# Testing — Markhor OS 0.1 (2026-12-17)

Image: `markhor-os-0.1-amd64.iso`, 1,633,857,536 bytes (1.52 GiB),
SHA-256 `e3d707dad4516640d93c89b2744cfb2eeb88bc199eb4db45ce4fd7a4274242c1`.
Debian stable 13.8 "trixie" (verified from the mirror Release file at build
time), kernel 6.12.122+deb13-amd64, Markhor desktop 0.1.2, 1,342 packages.
Pipeline: debootstrap + live-boot/live-config + squashfs (zstd) +
grub-mkrescue. El Torito catalog verified with xorriso: BIOS and UEFI boot
images, hybrid MBR/GPT.

All testing was QEMU with TCG emulation (no KVM in the build sandbox),
1280x800, demo user only. That is slow and it is not real hardware.

## Proven, with screenshots in ../screenshots/

- BIOS live boot to the Markhor desktop, terminal, system info
  (02–08; build immediately before the final one — the only later change
  was removing a duplicate Debian installer icon from the live Desktop,
  verified gone in the final UEFI test). No failed systemd units.
  DHCP network up (enp0s3 10.0.2.15/24); external DNS/HTTPS could not be
  proven because the sandbox has no direct egress for the guest, so
  apt-over-the-internet is NOT proven.
- UEFI (OVMF) live boot of the final ISO: Plymouth splash, desktop,
  terminal (09, 10). /sys/firmware/efi present in the preceding UEFI run
  (11). RAM used at desktop: 422 MB (BIOS run) / 519 MB (UEFI run).
- Calamares on the final ISO, blank 24 GiB SATA disk: branded welcome
  (12), location, keyboard, partitions with the blank disk detected (13),
  erase-disk plan (300 MiB EFI FAT32 + ext4 root + swap), demo user,
  summary, and installation actually running — GPT created and the
  filesystem unpacked to at least 38% / 4.2 GB written to the virtual
  disk (14) before a build-sandbox runtime restart killed the VM.

## Not proven — plainly

- **Install completion and first boot of the installed system are NOT
  proven.** The TCG install was interrupted by a sandbox restart at
  ~38%. Bootloader installation, user creation jobs and the installed
  LightDM login have not been seen working end to end. Treat installing
  as untested beyond partitioning and unpacking until someone completes
  it in a VM or on spare hardware.
- Real hardware: Wi-Fi, GPU, sound, suspend, trackpad, firmware quirks.
- Secure Boot for the ISO: must be off (unsigned live GRUB), by design.
- apt update/upgrade over the internet from the live session.
- Virtio-blk install target (SATA was the tested disk type).

## Defect found and fixed during testing

A rebuild without the sandbox chown shim (`MARKHOR_CHOWN_SHIM=1`) shipped
root:root service ownership, which broke the D-Bus launch helper
(4754 root:messagebus) and made Calamares report "no partitions". The
final ISO was rebuilt with the shim and the squashfs ownership was
verified with unsquashfs (dbus helper, shadow, lightdm, journal) before
the successful installer run above. Normal build hosts do not need the
shim; sandbox rebuilds must set it.

## Update 2026-12-18 — full install COMPLETED and installed system booted

The same ISO (SHA-256 re-verified before the run) was installed end to end
in QEMU TCG (UEFI/OVMF, q35, 4 vCPU, 2.5 GB RAM, blank 20 GiB SATA disk,
erase-disk, demo user "Alex"). One attempt was killed at 29% by another
sandbox runtime restart; the successful run used qcow2 disks with periodic
`savevm` checkpoints and finished without needing them. Install clicked
13:59Z, Calamares "All done." seen by 15:21Z (TCG emulation time, not a
real-hardware figure) — partitioning, unpack, live/calamares package
removal, user creation, initramfs and bootloader jobs all completed
(screenshot 15).

The ISO was then detached and the installed disk booted on its own:

- GRUB boots "Markhor OS GNU/Linux", kernel 6.12.122+deb13-amd64 (16).
- LightDM login screen (17); logging in as the created user reaches the
  Markhor desktop (18). Note: the greeter asks for the username to be
  typed (no pre-selected user) and shows "en_US.utf8" in its top bar.
- User alex uid 1000 with sudo and desktop groups; hostname as chosen in
  the installer; os-release "Markhor OS 0.1 (based on Debian 13.8)".
- Disk: 300 MiB EFI at /boot/efi (EFI/Markhor_OS present), 14.4 GiB ext4
  root with 3.4 GiB used, 5.3 GiB swap plus zram (19, 20).
- RAM used at desktop with terminal open: 412 MB (19).
- `systemctl --failed`: 0 units. APT sources are Debian trixie,
  trixie-updates and trixie-security from deb.debian.org, signed by the
  Debian archive keyring, main/contrib/non-free/non-free-firmware (20).
- DHCP network up (enp0s4 10.0.2.15/24), markhor 0.1.2 installed,
  calamares removed from the installed system (23).
- System Settings and Minder (files, real home folders) open and render
  correctly (21, 22). Clean ACPI poweroff.

So the earlier "install completion NOT proven" gap is closed for UEFI in
a VM. Still NOT proven: BIOS-mode install (BIOS live boot only), real
hardware (Wi-Fi/GPU/sound/suspend), Secure Boot (must be off, by design),
apt update/upgrade over the internet (guest had DHCP but no proven
egress), virtio-blk install target. One host-side QEMU segfault occurred
on a first boot attempt; the same disk booted cleanly on retry and again
after a sandbox restart, so it is recorded as a host emulator incident,
not an image defect.

## Markhor OS 0.1.1 (2026-12-24)

Image: `markhor-os-0.1.1-amd64.iso`, 1,614,348,288 bytes (1.503 GiB),
SHA-256 `22bdab6f8944a67a5489a020171f0ff217097a440a86c527b0922a41da09c821`.
Debian stable 13.8 "trixie" (verified from the mirror Release file at
build time), kernel 6.12.122+deb13-amd64, Markhor desktop 0.1.4.1
(the released .deb, SHA-256 verified against SHA256SUMS-0.1.4.1
before copying it into `input/`), 1,289 packages in the live image,
1,201 installed (Calamares/live packages removed by the installer).
El Torito catalog verified: BIOS and UEFI boot images, hybrid ISO.
Screenshots in `../screenshots/0.1.1/` (demo user Alex only, no typed
password shown). All testing QEMU TCG (no KVM), 4 vCPU, 2.5 GB RAM,
1280x800 -- slow emulation, not real hardware, and every timing
below carries that caveat.

### Measured against 0.1

| | 0.1 | 0.1.1 |
| --- | --- | --- |
| ISO size | 1,633,857,536 B (1.52 GiB) | 1,614,348,288 B (1.503 GiB), 19.5 MB smaller |
| Live packages | 1,342 | 1,289 |
| Installed root used | 3.4 GiB | 3.4 GiB (of 14.4 GiB ext4; 300 MiB EFI, 5.3 GiB swap) |
| RAM at installed desktop, terminal open | 412 MB | 453 MB |
| RAM at live desktop, terminal open | 422 MB (BIOS) / 519 MB (UEFI) | 472-483 MB (UEFI) |

The ISO and package count went down (Evince/mpv/Ristretto/KDE System
Settings duplicates dropped) even after adding nftables,
unattended-upgrades and the Qt6 QML modules; installed RAM went up
41 MB, which is the newer desktop (0.1.4.1 vs 0.1.2) plus the new
services, stated plainly rather than hidden. Recommends stay on
(turning them off globally breaks desktops); the package list is
curated instead, with explicit `pkg-` exclusions so recommends
cannot re-add the duplicates. ffmpeg/ffplay, poppler-utils,
librsvg2-bin, xfce4-terminal, Mousepad, Blueman, GParted+pkexec and
the ImageMagick CLI (GUI entry hidden) were verified present in the
manifest and in the running systems; Evince, mpv, Ristretto,
systemsettings, openssh-server and preload verified absent.

### Proven

- UEFI live boot: GRUB with Highlands background listing
  "Markhor OS 0.1.1 (live, Markhor desktop 0.1.4.1)", Plymouth logo
  fade/breathing with a real progress line fed by Plymouth's
  boot-progress callback, desktop on Highlands (01-03). QEMU start
  to live wallpaper about 4m50s-6m15s TCG across runs (includes the
  8 s GRUB timeout); `systemd-analyze` live 5m11s TCG. 0 failed
  units. zram active (zstd, 1.2 GB at 2.5 GB RAM).
- Calamares in the real live session, blank 20 GiB SATA disk:
  branded welcome, location, keyboard, partitions with Current/After
  partition bars (300 MiB EFI FAT32 + 14.41 GiB ext4 + 5.30 GiB
  swap), demo user Alex, summary, installing with slideshow and
  progress bar, "All done." (04-08). Install clicked 12:05Z, done
  by 12:55Z TCG. One earlier attempt was killed by a sandbox
  runtime restart during unpack; the completed run is the one
  reported.
- Installed system booted with the ISO detached: GRUB (Highlands)
  -> Plymouth -> LightDM greeter on Highlands with Alex preselected
  in the user list, password field focused, no raw locale code in
  the top bar (human-readable date instead) -> Markhor desktop on
  Highlands (09-11). QEMU start to greeter about 3m14s TCG;
  `systemd-analyze` 2m07s (kernel 35 s + userspace 1m32s) TCG --
  emulation numbers, not a real-hardware boot claim. Settings opens
  and shows "Markhor Highlands" as the wallpaper (13). Clean ACPI
  poweroff. No demo user in the installed system, no passwordless
  sudo, live-setup service inactive (kernel-command-line condition),
  Calamares and live-boot removed, EFI/Markhor_OS present (12).
- BIOS live boot to the desktop (14), about 4m59s TCG.

### Security defaults, verified in the installed VM

- nftables active with the shipped ruleset loaded: input policy
  drop, loopback + established/related + ICMP/ICMPv6 + mDNS
  UDP 5353 accepted, forward drop, output accept.
- `ss -tlnp`: only CUPS on 127.0.0.1:631 and [::1]:631 -- no TCP
  port listening on an external interface. `ss -ulnp`: Avahi mDNS
  5353 plus its ephemeral sockets, the documented discovery hole.
- No SSH server installed or enabled (client only). No telemetry:
  nothing in the image phones home beyond Debian repositories,
  NetworkManager, time sync and Avahi discovery.
- unattended-upgrades: apt-daily/apt-daily-upgrade timers enabled,
  package lists daily, and `apt-config dump` in the installed
  system shows the only Origins-Pattern is the Debian security
  suite; automatic reboot off.
- AppArmor: 111 profiles loaded, 12 in enforce mode, service
  active in the installed system. In the live session Debian's
  apparmor.service is skipped by its own
  `ConditionPathExists=!/run/live/overlay/work`, so live profiles
  are not loaded -- stated, not hidden.
- APT sources are Debian trixie/trixie-updates/trixie-security from
  deb.debian.org, Signed-By the Debian archive keyring,
  main/contrib/non-free/non-free-firmware. Live user
  markhor/markhor with passwordless sudo is live-only and
  documented on the ISO. Secure Boot must be off to boot the ISO
  (unsigned live GRUB); the installed system gets Debian's signed
  shim/GRUB. These are sane desktop defaults, not a hardened or
  audited system, and are not claimed as one.

### Services

Enabled units were listed in live and installed systems (43/41
unit files, 19/18 running, 0 failed). The running set is the
desktop plumbing: LightDM, NetworkManager + wpa_supplicant +
ModemManager (mobile broadband), BlueZ via D-Bus, PipeWire (user),
udisks2, accounts-daemon, polkit, rtkit, Avahi, CUPS (socket/path
activated, localhost only), systemd-timesyncd, smartmontools,
switcheroo-control (hybrid GPUs, live only in the running list),
nftables, AppArmor, unattended-upgrades shutdown service and the
apt/man-db/fstrim/e2scrub/xfs-scrub/dpkg-backup timers. Disabled in
0.1.1 as unnecessary on a desktop: cups-browsed (legacy UDP-631
printer browsing; driverless discovery is Avahi/mDNS) and the
NVMe-oF autoconnect oneshots. preload is deliberately not shipped:
it spends RAM guessing at launches; zram plus the page cache do
the useful part without a daemon.

### Defects found and fixed during 0.1.1 testing

- Automatic updates were not security-only: apt.conf.d lists
  accumulate across files, so Debian's default Origins-Pattern
  (which also takes the stable suite) survived the overlay file.
  build.sh now strips the non-security pattern lines from the
  shipped 50unattended-upgrades; verified by apt-config dump in
  the VM. The ISO was rebuilt and retested after the fix.
- The Calamares install slideshow was blank white: Calamares is
  Qt6 and its slideshow QML imports QtQuick.Window, which only
  Qt5 modules were satisfying (session.log said so plainly).
  qml6-module-qtquick and qml6-module-qtquick-window added; the
  slideshow renders in the completed install run (07).

### Not proven -- plainly

- BIOS-mode installation (BIOS live boot only, same as 0.1).
- Real hardware: Wi-Fi, GPU, sound, suspend, trackpad, firmware
  quirks. Secure Boot for the ISO: must be off, by design.
- apt update/upgrade over the internet (guest had DHCP on QEMU
  user networking; no proven egress), virtio-blk install target
  (SATA tested), encrypted install, manual partitioning.
- Boot/RAM figures are TCG emulation on a shared sandbox CPU;
  real-hardware performance is unproven until the owner tests it.

## Markhor OS 0.1.1 arm64 (2026-12-25)

Same 0.1.1 content, added architecture asset (no version bump).
Image: `markhor-os-0.1.1-arm64.iso`, 1,577,863,168 bytes (1.470 GiB),
SHA-256 `06150cefcacda806a3da3466f7a2098325bac106fb95425259756b22557d050c`.
Debian 13.8 trixie arm64, kernel 6.12.122+deb13-arm64, Markhor desktop
0.1.4.1 (arm64 .deb verified against SHA256SUMS-0.1.4.1), 1,271 live /
1,184 installed packages. UEFI-only live ISO (El Torito UEFI boot
image, GRUB arm64-efi standalone BOOTAA64.EFI, isohybrid GPT); there
is no BIOS equivalent on arm64. Secure Boot must be off to boot the
ISO (unsigned live GRUB); the installed system gets Debian's signed
shim and GRUB. This is a generic arm64 UEFI image for virtual
machines and UEFI ARM systems. It is NOT a Raspberry Pi image and
claims no Pi, SBC, laptop or Apple silicon support.

Pipeline: debootstrap --foreign arm64 + qemu-user binfmt in a private
mount namespace (build-arm64.sh), live-boot/live-config, squashfs
zstd, xorriso. Cross-built on x86_64; every chroot step emulated.

### Proven (QEMU virt + AAVMF, TCG, 4 vCPU cortex-a72, 3 GiB RAM,
virtio-gpu, virtio-blk disk, demo user Alex only;
screenshots in ../screenshots/0.1.1-arm64/)

- UEFI live boot to the Markhor desktop, Highlands, 0 failed units,
  RAM 399 MB at the live desktop (terminal open), only CUPS listening
  on localhost, markhor 0.1.4.1, aarch64 kernel (01).
- Full Calamares install to a blank 20 GiB virtio-blk disk,
  erase-disk: welcome (02), partitions (03), summary with partition
  bars (300 MiB EFI FAT32 + 13.33 GiB ext4 + 6.37 GiB swap) (04),
  installing with screenshot slideshow and progress (05), All done
  (06). One earlier attempt died on host workspace-quota I/O errors
  and one on a sandbox restart; both were host failures, not image
  failures, and the install was rerun clean.
- Installed system booted with the ISO detached through the firmware
  fallback path (no NVRAM entry): greeter Highlands, Alex preselected,
  password only, no raw locale code (07), login to the desktop (08),
  RAM 374 MB (terminal open), 0 failed units, root 3.3 GiB used,
  AppArmor 111 profiles / 12 enforce, nftables default-deny, only
  CUPS on localhost, no SSH server, security-only
  unattended-upgrades, Debian apt sources, clean poweroff.

### Defects found and fixed during arm64 testing

- Installed system dropped to a bare `grub>` prompt on fallback boot:
  Debian's signed GRUB binaries carry an embedded prefix of
  /EFI/debian, but Calamares' default bootloader ID (Markhor_OS) put
  the stub grub.cfg in EFI/Markhor_OS, which the signed binary never
  reads. config/calamares/apply.py now pins efiBootloaderId to
  "debian" (menu entry still says Markhor OS); the rebuilt ISO was
  reinstalled and the installed system booted unaided. This also
  fixes the same latent fallback issue on amd64 for the next build.
- The GRUB boot menu renders black on the QEMU virtio-gpu GOP
  (live and installed; timeout boots the default entry, and the
  menu is still navigable blind). gfxmode is now pinned
  1024x768,auto, which did not cure it in this VM. Stated plainly:
  boot-menu rendering on real ARM firmware is unproven.

### Not proven -- plainly

- Real ARM hardware of any kind: laptops, SBCs, Raspberry Pi
  (separate experimental image, hardware test required), Apple
  silicon. Wi-Fi, GPU, sound, suspend, firmware quirks.
- Secure Boot for the ISO (must be off, by design); apt over the
  internet; encrypted or manual partitioning; GRUB menu rendering
  (black in this VM, above).
- All timings are TCG emulation; the owner's hardware test is the
  acceptance gate.
