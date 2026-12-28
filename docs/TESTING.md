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

## Secure Boot live chain — 0.1.2-dev test ISOs (2026-12-26, NOT a release)

Internal test images only; version not bumped, nothing published.
Built by applying the new builder stage-6 logic to the existing 0.1.1
rootfs/squashfs trees (honest reuse: same Debian 13.8, kernel
6.12.122+deb13, Markhor desktop 0.1.4.1, same packages; only the EFI
boot chain, stub config, GRUB menu config and ISO assembly changed).
A full clean rebuild still has to pass the release audit gate before
0.1.2 ships.

- `markhor-os-0.1.2-dev-amd64.iso`, 1,648,930,816 bytes, SHA-256
  `e59ccd7c69230de57419dcb38288d9ae23e3f243df73afef5508cbf485299c2f`
- `markhor-os-0.1.2-dev-arm64.iso`, 1,576,556,544 bytes, SHA-256
  `d430e8c7f6bea830f3fb36bde11f9e385f633db3b4697074c7e302fb8b48b696`

Chain (both architectures, binaries taken from the rootfs packages
shim-signed 1.51~1+deb13u1+16.1-2~deb13u1 and
grub-efi-{amd64,arm64}-signed 1+2.12+9+deb13u4, already in the image
for the installed system): `EFI/BOOT/BOOTX64.EFI`/`BOOTAA64.EFI` =
Debian shim (sbverify: Microsoft Windows UEFI Driver Publisher /
Microsoft UEFI CA 2011, plus a Microsoft UEFI CA 2023 signature),
shim loads `grubx64.efi`/`grubaa64.efi` from the same directory
(sbverify: Debian Secure Boot Signer 2022 - grub2, issuer Debian
Secure Boot CA), signed GRUB reads the stub `EFI/debian/grub.cfg`
(search MARKHOR_OS label -> /boot/grub/grub.cfg) and loads
`/live/vmlinuz` (sbverify: Debian Secure Boot Signer 2022 - linux).
`mmx64.efi`/`mmaa64.efi` (MokManager, Debian-signed) is included for
users who enrol their own keys; the stock path needs no enrollment
and no custom keys are created. The unsigned initrd and menu config
are the normal Debian live arrangement; kernel verification is by
shim, and the kernel then runs in lockdown (below).

### Proven in QEMU (TCG, screenshots in ../screenshots/0.1.2-dev/)

- amd64, OVMF_CODE_4M.secboot.fd + OVMF_VARS_4M.ms.fd (Microsoft keys
  enrolled), q35 + SMM + secure pflash: live desktop reached;
  in-guest `mokutil --sb-state` = "SecureBoot enabled",
  /sys/kernel/security/lockdown = "none [integrity]
  confidentiality", serial kernel log "UEFI Secure Boot is enabled"
  / "Kernel is locked down from EFI Secure Boot"
  (amd64-sb-live-desktop.png, amd64-sb-mokutil.png).
- arm64, AAVMF_CODE.secboot.fd + AAVMF_VARS.ms.fd, virt/cortex-a72:
  live desktop reached; `mokutil --sb-state` = "SecureBoot enabled",
  lockdown integrity (arm64-sb-live-desktop.png,
  arm64-sb-mokutil.png). Note: `-machine virt,secure=on` (EL3) hung
  before firmware output in this QEMU/TCG setup; the secboot firmware
  + Microsoft-vars combination above is what was proven, and the
  negative test below shows enforcement was really on.
- Negative tests, same firmware/vars both architectures: the
  published unsigned 0.1.1 ISO is refused — BdsDxe "failed to load
  Boot0001 ... Access Denied" (amd64-sb-negative-unsigned-0.1.1.png,
  arm64-sb-negative-unsigned-0.1.1.png).
- amd64 BIOS boot of the dev ISO (new grub-mkimage El Torito image,
  replacing grub-mkrescue): SeaBIOS -> GRUB -> Plymouth
  (amd64-bios-plymouth.png). BIOS desktop not re-proven this round;
  the live system is the unchanged 0.1.1 squashfs.

### Defects found and fixed during Secure Boot testing

- Shipping `fbx64.efi`/`fbaa64.efi` (shim fallback) on the ISO
  reset-looped the boot: fallback hijacks removable-media boot and
  creates an NVRAM entry for a path that does not exist on the ISO.
  The builders now deliberately exclude fallback and include
  BOOTX64.CSV/BOOTAA64.CSV. First signed amd64 attempt looped
  exactly this way; removing fbx64.efi booted straight through.
- The graphical GRUB menu (insmod/gfxterm/font/background) under
  signed GRUB lockdown errors ("prohibited by secure boot policy",
  "no video mode activated") and renders black on QEMU VGA and
  virtio-gpu. config/grub.cfg now does the graphical menu only on
  BIOS (grub_platform=pc) and plain console on UEFI. The UEFI menu
  still renders black in our QEMU tests (menu text is on the serial
  console, timeout boots the default, Plymouth/desktop render
  normally) — same stated limit as the arm64 menu before; rendering
  on real firmware is unproven.

### Not proven -- plainly

- Real hardware/firmware of either architecture: Secure Boot on a
  real laptop/ARM machine, dbx/SBAT revocation state on real
  firmware, vendor quirks. The owner's hardware test is the gate.
- Install-from-Secure-Boot-live and installed-system Secure Boot
  boot were not re-run this round (installed chain unchanged from
  0.1.1 and previously booted in QEMU without Secure Boot).
- The published 0.1.1 ISOs still require Secure Boot off. This
  section describes unreleased dev images only.

## LUKS + dual-boot installer — 0.1.2-dev (2026-12-26, NOT a release)

Internal amd64 test ISO rebuilt from the 0.1.1 rootfs (branding still
says 0.1.1) with the stage-2 signed chain plus this stage's installer
config; final ISO SHA-256
`13eb06a54faa287f94127b5619eafbd40b08096312927f9f6954ae1433eb5ee3`
(squashfs zstd level 3 for test speed, release uses 15). QEMU q35,
SMM, OVMF secboot + Microsoft vars (Secure Boot ON), TCG. Nothing
here is in the published 0.1.1 ISOs; do not claim otherwise.

### Design (config/calamares/apply.py, shared by both builders)

Debian-installer-standard encrypted layout, pinned in an explicit
Calamares `partition.conf` (Debian's settings ship none, so defaults
applied before — see defects): unencrypted ESP 300 MiB FAT32 at
/boot/efi, **unencrypted /boot 1024 MiB ext4**, **LUKS2 root** ext4,
swap choice default "small" (LUKS2 swap partition when encryption is
on; zram is also shipped). Signed GRUB reads kernel/initrd from
/boot; the passphrase prompt is Plymouth + cryptsetup-initramfs.
No keyfile is created for this layout (luksbootkeyfile skips
unencrypted /boot; crypttab root entry password is `none`), so
nothing unlock-capable sits on the unencrypted partitions. Trade-off,
same as Debian d-i guided encrypted: /boot is not encrypted, so
kernel/initrd integrity rests on the Secure Boot signed chain, not
on LUKS. `prompt-install: true` now puts an explicit "You will not
be able to undo these changes" confirmation after the summary.
os-prober stays enabled in the installed system
(`GRUB_DISABLE_OS_PROBER=false`, already shipped): note it probes
(and mounts read-only) other partitions at grub-mkconfig time.
Packages verified in both rootfs package lists: cryptsetup,
cryptsetup-initramfs, lvm2, os-prober (identical except arch lines).

### Proven in QEMU amd64 (screenshots in ../screenshots/0.1.2-dev/)

- Erase-disk + Encrypt on a blank 24 GiB disk: installer After-bar
  ESP 300 MiB FAT32, boot 1.00 GiB ext4, root 20.33 GiB LUKS2, swap
  2.37 GiB LUKS2 (amd64-luks-partitions.png, amd64-luks-summary.png);
  install completed "All done" (amd64-luks-install-done.png),
  12:34–13:21 UTC under TCG.
- Installed boot with Secure Boot on: wrong passphrase refused
  ("cryptsetup failed, bad password or options?",
  amd64-luks-wrong-passphrase.png), correct demo passphrase unlocks,
  LightDM greeter for Alex, login works, 0 failed units,
  `mokutil --sb-state` = SecureBoot enabled.
- In-guest verification: lsblk shows sda1 vfat /boot/efi, sda2 ext4
  /boot, sda3 crypto_LUKS v2 -> ext4 /, sda4 crypto_LUKS v2 -> swap
  [SWAP], zram0 [SWAP]; `cryptsetup status` LUKS2 aes-xts-plain64
  512-bit for root and swap; luksDump Version 2, PBKDF argon2id;
  /etc/crypttab root `none`, swap `none luks,discard,keyscript=/bin/cat`;
  no /crypto_keyfile.bin; ESP has EFI/debian + EFI/boot.
- Swap unlocks without a second typing (systemd-cryptsetup uses the
  passphrase cached in the kernel keyring; swap active). Cosmetic
  wart: initramfs prints "maximum number of tries exceeded" for the
  resume (swap) device on every boot; boot continues and swap still
  activates. Hibernation/resume from encrypted swap is NOT proven
  (and is restricted under Secure Boot kernel lockdown).
- Dual-boot fixture (36 GiB disk: 512 MiB ESP labelled OTHERESP with
  EFI/OtherOS/grubx64.efi + marker.txt, 12 GiB ext4 OTHEROS with
  marker files, 23.5 GiB free): Calamares offered Replace / Erase /
  Manual — **no "Install alongside"** for this fixture (no detected
  OS), so the manual path was proven: new /boot 1 GiB ext4 + root
  22.5 GiB ext4 in the free space, existing ESP reused as /boot/efi
  with Content=Keep (amd64-dualboot-options.png,
  amd64-dualboot-manual-layout.png, amd64-dualboot-summary.png).
  Install completed (14:37–15:21 UTC TCG), installed system boots
  with Secure Boot on to the Alex greeter
  (amd64-dualboot-greeter.png), 0 failed units.
- Preservation verified in the installed system: OTHEROS marker and
  precious.txt intact, EFI/OtherOS/grubx64.efi + marker.txt intact,
  EFI/debian/{shimx64,grubx64,mmx64,fbx64}.efi added alongside.
  GRUB menu has only the Markhor entry: os-prober is enabled but did
  not detect the fixture (marker ext4, no os-release), so no
  other-OS entry was generated. UEFI GRUB menu still renders black
  in QEMU (stage-2 stated limit); timeout boots the default.
- arm64: config parity only. apply.py run against the arm64 chroot
  produces a byte-identical partition.conf; package lists match.
  arm64 LUKS/dual-boot install was NOT run (TCG time/quota):
  amd64-proven, arm64 config-identical unproven.

### Defects found and fixed during LUKS/dual-boot testing

- Calamares defaults were unsafe for encryption: `luksGeneration`
  defaults to **LUKS1** (module logs exactly that) and the automated
  encrypted layout put /boot inside the LUKS root, forcing GRUB
  cryptodisk unlock — which cannot do LUKS2/Argon2id. Fixed by the
  explicit partition.conf above. First attempt with
  `features: [noEncrypt]` on the /boot entry was silently ignored
  (/boot showed LUKS2 in the installer); `noEncrypt: true` is a
  layout-entry key, not a feature.
- The Plymouth theme had no display-password callback, so the LUKS
  prompt was invisible and the passphrase was typed blind (only the
  wrong-passphrase error rendered, via the message callback). Theme
  now renders prompt + bullets
  (amd64-luks-unlock-prompt.png, amd64-luks-unlock-bullets.png;
  proven by applying the fixed theme to the installed system,
  update-initramfs, reboot — the rebuilt ISO's squashfs was verified
  to contain the identical fixed theme and partition.conf, but a
  fresh encrypted install from that exact ISO was not re-run).
- Two install attempts died from host workspace-quota exhaustion
  mid-unpack/initramfs (guest I/O errors), not from installer bugs;
  the successful runs used VM disks on scratch space. Recorded so
  the failure mode is not mistaken for a Calamares defect.

### Not proven -- plainly

- **Windows dual-boot is NOT proven.** The fixture is a marker
  ext4 + dummy ESP entry, not Windows: no NTFS resize, no BitLocker,
  no Windows Boot Manager entry, no Fast Startup interaction.
- Real hardware/firmware, BIOS-mode encrypted install, arm64
  encrypted/dual-boot install, hibernation/resume, alongside
  install against a detected real OS, os-prober entry generation
  for a real other OS.
- The published 0.1.1 ISOs do not have this layout or prompt fix;
  encrypted/dual-boot installs from 0.1.1 remain unproven and
  warned against. This section is unreleased dev only.

## Drivers/firmware — 0.1.2-dev (2026-12-26, NOT a release)

Stage 4 of the P0 roadmap. Audit method: both rootfs package lists
against the Debian trixie package indexes (all four components,
amd64 + arm64, downloaded from deb.debian.org), dependency closure
including Recommends (the builders install with recommends on),
minus what the existing rootfs already had. Headline audit result:
`firmware-linux` already pulled `firmware-misc-nonfree`,
`firmware-mediatek`, `firmware-intel-graphics`, `firmware-intel-misc`
and `firmware-nvidia-graphics` in implicitly — MediaTek/Intel/
NVIDIA/assorted-Bluetooth firmware was present but invisible in the
package list and autoremove-fragile. Every family is now listed
explicitly in `config/packages.txt` / `config/packages-arm64.txt`
(identical except arch lines: kernel, GRUB, microcode,
intel-media-va-driver, thermald).

### Added (measured by apt in the rebuild, not estimated)

- amd64: **58 new packages, 25.0 MB of archives, ~102 MB installed**
  (1,289 -> 1,347 packages in the live image). arm64: **48 new
  packages, 20.5 MB of archives, 83.8 MB installed** (no
  intel-media-va-driver/thermald/microcode on arm64).
- Firmware: bluez-firmware, atmel-firmware, firmware-zd1211,
  firmware-libertas, firmware-ti-connectivity, firmware-cirrus,
  firmware-intel-sound, firmware-bnx2, firmware-bnx2x, firmware-ast
  (plus the five families above made explicit, zero size change).
  `firmware-marvell-prestera-` is explicitly excluded: libertas
  Recommends 58 MiB of switch-ASIC firmware.
- Detection/updates: gnome-firmware (fwupd + LVFS remote enabled by
  default + GUI; measured only ~1 MiB of .deb over fwupd alone, so
  the GUI ships until Markhor Settings grows a firmware page),
  isenkram (GUI popup + isenkram-autoinstall-firmware/lookup, pulls
  packagekit), bolt, mesa-utils, vulkan-tools.
- power-profiles-daemon: desktop audit (read-only,
  ~/workspace/nxdesk-rebuild) found Markhor Settings/session call
  `powerprofilesctl` and the OS did not ship it — the power-profile
  control was dead. It was the only missing command of the 33
  Settings/session probe (geoclue also absent; that is stage 8).
  **Desktop dependency, exactly:** Markhor Settings has no
  driver/firmware/fwupd page and no fingerprint enrolment UI
  (grep of crates/markhor-settings: only driverless-IPP printer
  text). OS-side UX is therefore gnome-firmware + isenkram +
  `/usr/share/markhor-os/drivers-and-firmware.md` (new overlay doc)
  until the desktop grows those pages; fprintd is deliberately not
  shipped without enrolment UI.
- Printers: printer-driver-{gutenprint,escpr,brlaser,hpcups,
  cups-pdf} (driverless IPP/airscan/ipp-usb already shipped; not
  printer-driver-all, not full hplip).
- amd64 only: intel-media-va-driver (mesa-va-drivers does not cover
  Intel iGPUs), thermald.

### Deliberately not shipped (documented in README matrix)

Proprietary NVIDIA + Broadcom STA (nouveau/brcm80211 defaults;
DKMS modules are unsigned and Secure Boot lockdown refuses them —
MOK enrolment path documented), firmware-qcom-soc (88 MiB .deb /
298 MiB installed), marvell-prestera, netronome, server HBA/NIC
(qlogic/netxen/cavium/myricom), TV/codec (siano/ivtv/samsung), b43
installer (downloads/extracts at install time, cannot work
offline/live), firmware-ipw2x00 (preinst requires accepting an
Intel licence via debconf — the first stage-4 build failed on
exactly that, "agree question could not be asked"; we do not
pre-accept licences for the user, isenkram/apt offers it instead).

### Proven in QEMU amd64 (screenshots in ../screenshots/0.1.2-dev/)

Rebuilt dev ISO `markhor-os-0.1.2-dev-amd64.iso`, 1,680,945,152
bytes, SHA-256
`3608e85a71550d85ca1edc166f9f79d78f32ce6bfbca972dc022d54cc83c62d2`
(squashfs 1,484,713,984 bytes; ISO is smaller than the stage-3 dev
ISO despite +58 packages — squashfs recompression of the reused
rootfs, package delta above is the measured one). OVMF secboot +
Microsoft vars, q35/SMM, virtio-vga + virtio-net, TCG:

- Live desktop reached with Secure Boot on
  (amd64-drivers-live-desktop.png); `mokutil --sb-state` =
  SecureBoot enabled, lockdown `none [integrity] confidentiality`,
  `powerprofilesctl get` = balanced, 0 failed units
  (amd64-drivers-checks.png).
- `fwupdmgr get-devices` works in-guest: QEMU Virtual CPU, SBAT,
  UEFI KEK/CA devices listed; gnome-firmware GUI opens and lists
  the same devices (amd64-firmware-gui.png; "Firmware Metadata
  Outdated / No Releases Available" — no LVFS refresh was run, the
  guest has no proven egress).
- `isenkram-lookup` exits 0 with no suggestions (VM hardware fully
  covered); firmware files present in the live system
  (/usr/lib/firmware/mediatek/, iwlwifi-*.ucode, …) and
  drivers-and-firmware.md in /usr/share/markhor-os/.
- virtio_gpu + virtio_net modules loaded; `dmesg` has no firmware
  load failures; glxinfo reports llvmpipe / Mesa 25.0.7 (no virgl
  on this host — software rendering in the VM, not a GPU claim).
- CUPS active; `lpinfo -m` lists the new driver PPDs
  (hpcups/gutenprint/escpr model directories present).
- arm64 rebuilt too: `markhor-os-0.1.2-dev-arm64.iso`,
  1,605,988,352 bytes, SHA-256
  `26cc337f8e7c64b86d4502859542c3733072dbe0390c4ab82586ce9581bf60ce`
  (1,319 packages, squashfs 1,406,263,296 bytes). Package parity
  vs amd64 verified from both filesystem.packages manifests: only
  arch-expected differences (kernel/GRUB/shim helpers, microcode,
  intel-media-va-driver, thermald, x86 Xorg drivers). Squashfs
  contents verified with unsquashfs (fwupdmgr, isenkram-lookup,
  powerprofilesctl, boltctl, glxinfo, MT7922 firmware,
  org.gnome.Firmware.desktop, lvfs.conf, drivers-and-firmware.md).
  Booted in QEMU virt/cortex-a72 with AAVMF secboot + Microsoft
  vars: live desktop, SecureBoot enabled, powerprofilesctl
  balanced, 0 failed units, fwupdmgr lists QEMU Virtual Machine +
  SBAT, isenkram-lookup exit 0 (arm64-drivers-live-desktop.png,
  arm64-drivers-checks.png).
- collect-hw-logs.sh gained VA-API/Vulkan/isenkram/firmware-package/
  lsmod/power-profile/boltctl sections and was re-run in the build
  sandbox: sections degrade gracefully when tools are absent,
  hostname redaction verified.

### Not proven -- plainly

- **No real Wi-Fi, Bluetooth, GPU, audio, printer or Thunderbolt
  hardware has run this image.** Firmware families present ≠ chip
  tested; the hardware test kit remains the gate.
- LVFS update download/apply (no guest egress), isenkram actually
  installing a suggested package, firmware update on any real
  device, nouveau on real NVIDIA hardware, Intel/AMD VA-API encode,
  suspend/resume with the new daemons (stage 7).
- The published 0.1.1 ISOs do not have any of this; unreleased dev
  only.

## Networking/VPN/firewall GUI — 0.1.2-dev (2026-12-26, NOT a release)

Stage 5. Desktop audit first (read-only, ~/workspace/nxdesk-rebuild):
Markhor Settings has a Network page (Wi-Fi toggle/scan/connect with
password, saved connections + forget, VPN list with
connect/disconnect/forget, connection details, hotspot, proxy) and
the panel/Control Hub have Wi-Fi tiles, all via `nmcli`. **Desktop
gaps, exactly:** no firewall page or control anywhere (grep of
crates/: no firewall/nftables/ufw/firewalld UI), no VPN import UI
(the page itself says to use `nmcli connection import`), no
DNS-over-TLS/MAC-randomisation/captive-portal controls. OS-side UX
is therefore the Firewall app (`firewall-config`) and Advanced
Network Configuration (`nm-connection-editor`, already shipped)
until Settings grows those pages; the OS repo does not edit the
desktop.

### Stack chosen, and why

- **Firewall: firewalld 2.3.1 (nftables backend) + firewall-config
  GUI**, replacing the static 0.1.1 `/etc/nftables.conf` with the
  same posture (overlay `etc/firewalld/zones/public.xml`: default
  zone public, target DROP, only mdns + dhcpv6-client open, no
  forwarding/masquerade; Debian's stock public zone also opens SSH,
  ours does not — no SSH server ships). Chosen over ufw+gufw
  (iptables-nft chains that a stray `nft flush ruleset` silently
  wipes — two firewall systems in one image) and over a hand-rolled
  GUI + privileged helper (security-sensitive code reinventing what
  firewalld already audits; polkit, permanent/runtime, service
  catalogue and NM zone binding come free). `nftables.service` is
  masked by both builders so its flush-ruleset unit can never wipe
  firewalld's table. Python3/GTK/dbus were already in the image.
- **VPN: WireGuard (native NM + wireguard-tools), OpenVPN and
  OpenConnect NM plugins**, OpenVPN GNOME editor. Deliberately not
  shipped: PPTP (MS-CHAPv2/MPPE broken), vpnc (IKEv1 aggressive,
  weak), L2TP/IKEv2-strongSwan (apt-installable), and
  network-manager-openconnect-gnome — it hard-depends on
  libwebkit2gtk (~97 MB installed plus gstreamer recommends) for
  its SSO webview; measured first build attempt +112 packages /
  +287 MB for the whole stage set with it, so the plugin + nmcli
  ship and the SSO GUI is one apt install. Exclusion lines in the
  package lists keep recommends from re-adding it.
- **DNS: systemd-resolved + libnss-resolve**, NM
  `dns=systemd-resolved` (overlay conf.d — without it NM's
  per-connection dns-over-tls property silently does nothing),
  opportunistic DNS-over-TLS + DNSSEC allow-downgrade, LLMNR off,
  resolved mDNS off (Avahi owns .local), no third-party FallbackDNS.
  Strict DoT is per-connection opt-in, documented in the in-OS
  guide. `/etc/resolv.conf` is now the resolved stub symlink.
- **MAC randomisation:** scan randomisation is NM default (except
  Debian's wl/eagle_sdio exclusion); saved Wi-Fi networks get
  `wifi.cloned-mac-address=stable` (per-network private address,
  opt-out documented); Ethernet keeps the hardware MAC. NM
  connectivity checking stays off (privacy); Firefox captive-portal
  detection is the portal path, documented.
- In-OS guide: `/usr/share/markhor-os/networking-vpn-firewall.md`.
  collect-hw-logs.sh gained firewall state/zone, resolver status
  and NM connection-type counts (no names; IPs redacted as before),
  re-run in the build sandbox: sections degrade gracefully.

### Size (measured)

amd64: 1,347 -> 1,389 packages (+42 net), ISO 1,680,945,152 ->
1,688,680,448 bytes (+7.7 MB), squashfs 1,484,713,984 ->
1,492,447,232 bytes. arm64: 1,319 -> 1,389 packages (+70; the
arm64 rootfs lacked more of the dependency closure), ISO
1,605,988,352 -> 1,619,130,368 bytes (+13.1 MB), squashfs
1,419,403,264 bytes. Package parity between arches verified from
both manifests: only arch-expected differences.

### Defects found by the VM test, fixed

1. First dev ISO: firewalld started in **FAILED state** and fell
   back to the stock public zone (SSH open in the zone, forwarding
   on) — the overlay zone XML contained `--` inside XML comments,
   which is not well-formed. Fixed the comments; both builders now
   parse the zone XML host-side and fail the build if it is invalid.
2. First dev ISO: systemd-resolved ignored the overlay drop-in
   (LLMNR/mDNS on, no DoT) — overlay files arrived 0660 from the
   build workspace and resolved (unprivileged user) could not read
   its config. Builders now `chmod a+r` every overlay file.

### Proven in QEMU amd64 (screenshots in ../screenshots/0.1.2-dev/)

Rebuilt dev ISO `markhor-os-0.1.2-dev-amd64.iso`, 1,688,680,448
bytes, SHA-256
`12172ddc13ce98e47ae994d9016863cbdb5cc9044af9ab7893ea7c1c663eb87e`.
OVMF secboot + Microsoft vars, q35/SMM, virtio-vga + virtio-net,
TCG, user networking:

- Live desktop (amd64-network-live-desktop.png), SecureBoot
  enabled, lockdown integrity, 0 failed units.
- `nmcli device`: enp0s2 ethernet connected (DHCP 10.0.2.15);
  NM print-config shows `dns=systemd-resolved` and
  `wifi.cloned-mac-address=stable`.
- `resolvectl status`: stub mode, Protocols `-LLMNR -mDNS
  DNSOverTLS=opportunistic DNSSEC=allow-downgrade`, NM-pushed DNS
  servers on the link. **Actual DNS resolution could not be proven
  in this sandbox:** guest UDP/53 egress is blocked (dig to the
  slirp resolver, to 1.1.1.1 and to a fixture DNS server on the
  host all return network-unreachable/timeout, with firewalld
  running or stopped and DoT/DNSSEC on or off) — the same
  no-proven-egress limit as earlier stages, not a config result.
  Opportunistic fallback against a working plain-DNS server and
  strict DoT remain unproven.
- `firewall-cmd --state` running; `--list-all`: public (default,
  active), target DROP, services dhcpv6-client mdns, forward no,
  masquerade no. `ss -tlnp`: no external TCP listener (CUPS and
  DNS stub loopback only); UDP mDNS 5353 + ephemeral only, LLMNR
  5355 gone.
- Permanent rule via the GUI's own backend CLI
  (`firewall-cmd --permanent --add-service=http`, `--reload`):
  services become `dhcpv6-client http mdns`, `tcp dport 80 accept`
  in `nft list ruleset`, and the permanent zone file on disk
  carries the http service (live+config persistence proof; an
  installed-system reboot persistence test was not run).
- Firewall GUI opens on the desktop, Default Zone: public,
  connections listed incl. the WireGuard fixture
  (amd64-firewall-gui.png). Changing rules in the GUI asks polkit;
  the GUI click-path itself was not automated.
- VPN fixture imports (dummy TEST-NET-3 endpoints, no real
  server/credentials): `nmcli connection import type wireguard`
  and `type openvpn` both succeed; connections list as wireguard +
  vpn; nmconnection files are root-only 0600; both appear in
  Advanced Network Configuration (amd64-vpn-connections-gui.png).
  WireGuard private key is in the root-only nmconnection file
  (private-key-flags 0; agent-owned keyring storage documented,
  not set by default). OpenVPN password-flags set to agent-owned
  (1) and the dummy password is NOT in any nmconnection file, but
  **keyring storage itself is unproven**: `secret-tool store`
  timed out in the live session (autologin keyring starts locked;
  the unlock prompt appeared on the desktop and accepted the live
  password, store still hung with no prompt rendered). Installed
  system with a real login keyring needs its own test — flagged
  for the security-page stage.

- arm64 rebuilt and booted too: `markhor-os-0.1.2-dev-arm64.iso`,
  1,619,130,368 bytes, SHA-256
  `87cea373aa6594828b193677875cead97c7f75dc7965e87230e2c300d240c610`.
  QEMU virt/cortex-a72, AAVMF secboot + Microsoft vars: live
  desktop (arm64-network-live-desktop.png), SecureBoot enabled,
  0 failed units, ethernet connected, resolvectl shows the same
  DoT-opportunistic/DNSSEC/LLMNR-off config, firewalld running
  with target DROP and mdns+dhcpv6-client, permanent http service
  add + reload succeeds, no external TCP listener, both VPN
  fixture imports succeed with 0600 nmconnection files.

### Not proven -- plainly

- **No real Wi-Fi, VPN server, captive portal or DNS server has
  run this image.** Fixture imports prove NM connection objects,
  not tunnels. Hotspot internet sharing (needs forwarding +
  masquerade enabled in the Firewall app) is untested.
- DNS resolution/DoT fallback/strict DoT (sandbox egress, above),
  keyring secret storage (above), GUI click-path rule change,
  installed-reboot firewall persistence, OpenConnect against a
  real gateway (plugin present, no fixture import format exists).
- The published 0.1.1 ISOs have none of this; unreleased dev only.

## Signed repo + rollback — design + local proof (2026-12-26, NOT a release)

Design: docs/SIGNED-REPO-DESIGN.md. **Nothing is published and no
production key exists** — signing-key custody is the owner's decision and
blocks implementation. No ISO preconfigures a Markhor source.

Local proof only: throwaway TEST ed25519 key in /tmp (labelled DO NOT
TRUST, 1-day expiry, shredded after), dists-style repo built with
apt-ftparchive, served on 127.0.0.1, consumed by a disposable copy of
the build chroot (markhor 0.1.4.1 preinstalled, Debian sources disabled
inside the copy, exact deb822 Signed-By source + pinning from the
design). Pool: dummy markhor-test 1.0/2.0, shadow hello 9999, real
markhor 0.1.4 + 0.1.4.1 amd64 debs. 13/13 checks passed: signed
InRelease accepted; markhor* pin 990, shadow package pin -1/no
candidate/install refused; install 1.0, upgrade 2.0, rollback by
explicit version and by pin-1001; **real desktop downgrade
0.1.4.1 -> 0.1.4 -> 0.1.4.1** with hold/kept-back verified; tampered
.deb rejected on hash; unsigned repo rejected; wrong-key signature
rejected. Harness defects found en route (umask 0007 package build,
leftover test HTTP server serving a stale repo) are recorded in the
design doc section 10.

### Not proven -- plainly

- No real repo, key, hosting, or client configuration exists. Absolute
  Filename pool URLs, GitHub Pages/Releases serving, arm64 client,
  downgrade under a running session, unattended-upgrades behaviour and
  keyring rotation are all implementation-step verifications.
- The published 0.1.1 ISOs have none of this; desktop updates remain
  manual .deb installs from GitHub Releases.

## Markhor OS 0.1.2 release audit (2026-12-27 to 2026-12-28)

Clean rebuilds both arches, one-by-one audit in
[`AUDIT-0.1.2.md`](AUDIT-0.1.2.md): 45 PASS (2 FAILs fixed and
retested: HW collector hang, gnome-firmware GTK4 GL crash) /
7 PARTIAL / 6 UNTESTABLE / 0 FAIL open, out of 58 rows.
Real hardware remains untested by owner override. Arm64 LUKS
graphical unlock is unproven in QEMU (serial-console unlock
proven); amd64 LUKS is fully proven. Signed Markhor repo not
enabled; Debian repos default.

## P0 stage 7 — power/suspend/battery (2026-12-28, dev only, NOT a release)

After 0.1.2 published; no version bump. Dev ISO
`markhor-os-0.1.2-dev-amd64.iso` 1,694,095,360 B, SHA-256
`eca5e5d548548dde0b6576f6c4fbf5be86b25e5795e057833dd8f59384d9d436`,
1409 packages (+1: powertop; brightness-udev was already pulled in as
a recommend and is now explicit). Arm64 package list changed in
parity; arm64 ISO not rebuilt this stage (config parity only).

Stack: power-profiles-daemon (Settings' `powerprofilesctl` engine) +
UPower + brightnessctl; **TLP deliberately not shipped** (it and
power-profiles-daemon drive the same kernel knobs and must not run
together; reasoning in `config/packages.txt` and in-image
`/usr/share/markhor-os/power-and-battery.md`). Overlay defaults:
logind lid-close suspend (battery and AC, docked ignored), short
power-key suspend, logind idle action off (session owns idle);
sleep.conf.d allows suspend/hibernate/suspend-then-hibernate (2h
delay); UPower low warning 15%, critical action PowerOff (hibernate
needs swap >= RAM, which the default small swap + zram cannot hold).

QEMU (OVMF Secure Boot on, live session, screenshots inspected):
desktop reached, `powerprofilesctl get` = balanced,
power-profiles-daemon and upower both active, logind/UPower overlay
values present in the running system, `systemctl --failed` empty.
`powertop` is `/usr/sbin/powertop` (sudo; not on the user PATH).

### Not proven -- plainly

- **Suspend attempt in QEMU did not suspend**: `systemctl suspend`
  in the live session returned immediately with the desktop
  unchanged (no error shown in the terminal). Cause not yet isolated
  (polkit/live-session permission vs QEMU ACPI S3); retry with sudo
  and journal capture is queued with the stage 8/9 VM batch. This is
  recorded as a failed attempt, not a pass.
- Lid switch, battery thresholds, charge limits, backlight keys and
  suspend/resume on a real laptop: UNTESTABLE here, hardware gate.
- Hibernate: allowed by config, unproven (needs large swap install).
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stage 8 — HiDPI/multi-monitor/Urdu RTL/a11y (2026-12-28, dev only)

Dev ISO amd64 1,828,020,224 B (squashfs level 3 test build, not a
release artifact), SHA-256
`6ebbee6d43eccc1c4cd85bc3443d0f78ee5fc433a868526aead75bebd567db0e`,
1478 packages (+69 with recommends: orca/speech stack, ibus+m17n,
arandr/autorandr, magnus, onboard, at-spi2). Arm64 parity only.

QEMU SB-on live (screenshots inspected): desktop reached;
`fc-match :lang=ur` = Noto Nastaliq Urdu, `:lang=ar` = Noto Naskh
Arabic (fontconfig overlay works); orca/magnus/onboard/arandr/
autorandr/ibus all present, autorandr service enabled, xrandr shows
Virtual-1 1280x800 primary; Magnus magnifier window launched and
rendered. ar_EG.utf8 locale generated.

FAIL found and fixed: ur_PK locale was NOT generated -- the builder
sed pattern `ur_PK.UTF-8` matched the space in locale.gen's
`# ur_PK UTF-8` line and produced an invalid entry locale-gen
silently ignored. Pattern fixed in both builders; ur_PK generation
re-verification queued in the stage-9 VM (next dev build).

Stage-7 suspend follow-up in this VM: `/sys/power/state` = freeze
mem, mem_sleep s2idle [deep]. `sudo systemctl suspend` DID suspend
(QEMU status paused/suspended -- so the stage-7 failure was the
unprivileged live-session path, not ACPI), wake returned the VM to
running, but the virtio-vga display stayed "Display output is not
active" after resume (key presses and VT switch did not restore
it). Suspend entry proven in QEMU; display resume in QEMU failed;
real-laptop suspend/resume remains UNTESTABLE/hardware gate.

### Not proven -- plainly

- Real multi-monitor/HiDPI panels, autorandr hotplug re-apply,
  Orca actually reading Markhor apps, IBus Urdu input in a session:
  installed and launchable, not exercised end to end here.
- Markhor's own apps: no Urdu/Arabic translation, no RTL mirroring
  (desktop-side gap, stated in the in-image doc).
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stage 9 — audio/camera/codecs (2026-12-28, dev only)

Dev ISO amd64 1,866,799,104 B (squashfs level 3 test build),
SHA-256 `b32b6b18c5af9dc7d956bbf20c1c30a9b38ca91eed0307bc4e7e9ea152f8c760`,
1537 packages. Arm64 parity only. Added: guvcview (Markhor Settings
launches it for camera; it was missing = dead control), v4l-utils,
GStreamer good/bad/ugly/libav/pipewire sets, libavcodec-extra,
gstreamer1.0-tools (added after `gst-inspect-1.0` was found missing
in the first stage-9 VM; re-verify queued stage-10 VM). All codec
packages are Debian main; libdvdcss deliberately not bundled
(encrypted DVDs do not play; stated in-image).

QEMU with ich9-intel-hda + hda-duplex (screenshots inspected):
PipeWire sink and source both present
(`alsa_output...analog-stereo`, `alsa_input...analog-stereo`,
s16le 2ch 48000Hz), guvcview present at /usr/bin/guvcview,
ffmpeg 7.1.6. `v4l2-ctl --list-devices` listed nothing: this QEMU
build has no usb-video device, so no camera could be exercised --
camera capture is UNTESTABLE here, not proven. Stage-8 ur_PK fix
verified in the build rootfs that went into this ISO:
`locale -a` now shows ur_PK.utf8 and ar_EG.utf8 (the reused-rootfs
repair pattern was needed; fresh rootfs takes the first pattern).

### Not proven -- plainly

- Real speakers/headphones/HDMI audio, Bluetooth headset, webcam
  capture, hardware decode: UNTESTABLE in this sandbox.
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stage 10 — everyday apps + Store catalogue (2026-12-28, dev only)

Dev ISO amd64 1,898,899,456 B (squashfs level 3 test build),
SHA-256 `e076af5005ba1499e25b5865d19fa59bc059bdccbb87dffa6a8c239ab2606e65`,
1542 packages. Arm64 parity only. Added gnome-disk-utility, baobab,
simple-scan (audit gaps; table in in-image everyday-apps.md).
LibreOffice/Thunderbird/GIMP deliberately not preinstalled
(measured; one Store install away).

Store first-run fix: apt package lists (24 files, 101 MB
uncompressed) now ship in the image instead of being deleted at
build time. First attempt renamed relay list files with the wrong
separator (`127.0.0.1_3142_` vs apt's actual `127.0.0.1:3142_`);
fixed in both builders and rebuilt. QEMU live (screenshots
inspected): 24 list files present in the running system,
`apt-cache policy libreoffice` shows a candidate
(4:26.8.3.1-0+deb13u1) with no network fetch -- apt recognises the
renamed lists as belonging to the shipped Debian sources. Markhor
Store opened on Browse showing "Loading catalogue... Reading the
system package lists" -- catalogue load from shipped lists started;
it had not finished rendering results within the TCG screenshot
window (0 results at capture), so Browse completion is PARTIAL
evidence, not a full pass. That closes the mechanism behind the
0.1.2 PARTIAL (empty until fetch); a longer Store soak is queued
with the next VM batch.

### Not proven -- plainly

- Store Browse fully rendered + an actual install from the shipped
  lists (needs network + longer soak), scanner/disks GUI against
  real hardware.
- Lists are a build-day snapshot; stale-list behaviour beyond
  "refresh online" messaging is untested.
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stage 11 — files/backup/snapshots (2026-12-28, dev only)

Dev ISO amd64 1,912,281,088 B (squashfs level 3 test build),
SHA-256 `48a1eece8af03d4ff95842646d618c0ae65aaab30d1c90060a3da938593aa1dc`,
1596 packages. Arm64 parity only. Added deja-dup (Settings backup
control was dead without it) + timeshift. Strategy: installer
creates ext4 root, so Timeshift rsync mode is the snapshot tool;
btrfs tools (snapper/timeshift-btrfs) cannot work on a default
install and btrfs-by-default is a separate installer decision.

Defects found en route: (1) a sandbox service restart killed the
first build mid-dpkg and wiped host tools; host tools restored,
chroot dpkg --configure -a recovered. (2) timeshift -> cron
recommends a mail transport agent and apt installed exim4 with its
service enabled; pkg- exclusions alone did not stop it, builders
now purge exim/bsd-mailx explicitly in configure. (3) The package
manifest counted rc-state (removed, config-left) packages;
builders now list installed-status packages only.

QEMU live (screenshots inspected): deja-dup/timeshift/duplicity
present, exim4 inactive. Restore test in the VM: created
~/bk-src/file.txt, duplicity backup to a local file:// target
(Errors 0), restored to ~/bk-out, contents read back exactly
("hello-markhor-backup"). That proves Déjà Dup's duplicity backend
end to end in the image; the Déjà Dup GUI itself was not driven.

### Not proven -- plainly

- Timeshift snapshot + restore on an installed system (live
  session cannot meaningfully snapshot itself); needs an installed
  VM round. Déjà Dup GUI click-path, encrypted/cloud targets.
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stage 12 — security page (2026-12-28, dev only)

Documentation stage, no package/config change. In-image
`/usr/share/markhor-os/security.md` (defaults: firewalld DROP,
security-only unattended-upgrades, AppArmor, no SSH/telemetry,
Secure Boot signed chain, LUKS2, opportunistic DoT/DNSSEC, VPN
choices, Debian-only packages, signing keyring in dev overlay with
repo NOT live, live-session credentials; known limits: HW untested
override, no audit, X11 session trade-off, unsandboxed camera/mic).
Website: new Security guide (guide-security.html) generated from
build.py, linked from Guides cards and footer Help, sitemap 23
URLs, qa/check.py clean, desktop+mobile screenshots inspected.
The website page states stages 7-11 are development-tree work not
in the published 0.1.2 ISOs. No ISO rebuild for this stage (the
in-image doc rides the next dev build).

## P0 stage 13 — reliability/recovery (2026-12-28, dev only)

Dev ISO amd64 1,912,692,736 B (squashfs level 3 test build),
SHA-256 `dc27ab100a14678f663e731954c2617c4af2eb9311f7fb4de585202dceda15a3`,
1597 packages. Arm64 parity only (live GRUB recovery entry is in
shared config/grub.cfg; arm64 ISO not rebuilt). Added
systemd-coredump (local-only, capped, no upload service), journald
persistent storage capped 500M, RuntimeWatchdogSec=2min, installed
GRUB fsck.repair=yes + recovery mode explicitly kept.

Recovery entry test in QEMU (screenshots inspected): GRUB menu
shows "recovery - rescue shell, no desktop". First attempt FAILed:
rescue.target reached but sulogin refused -- "Cannot open access
to console, the root account is locked". Fix: live entry only
carries systemd.setenv=SYSTEMD_SULOGIN_FORCE=1 (installed recovery
mode does not; it needs a root password, documented). Retest:
"Press Enter for system maintenance", root shell reached
(uid=0), in-image stage docs listed. That is the supported
recovery route: live USB rescue shell, mount/unlock installed
disk, repair/copy off.

### Not proven -- plainly

- Installed-system recovery mode login, watchdog on real hardware,
  fsck repair on a real damaged disk, journal persistence across
  an installed reboot (config shipped, live session logs to RAM).
- No A/B rollback; recovery is manual.
- The published 0.1.2 ISOs have none of this; unreleased dev only.

## P0 stages 7-13 dev batch complete (2026-12-28)

All seven stages implemented in dev in order, each committed and
pushed, no version bump and no release published. Amd64 dev ISO
built and QEMU-tested per stage (squashfs level 3 test builds);
arm64 is config/package parity only this batch -- its clean
emulated rebuild + audit is owed before any release containing
these stages, as is the one-by-one release audit gate and the
real-hardware test (still UNTESTED, owner override was for 0.1.2
only). Signed Markhor repo remains not live; keyring/pinning in
dev overlay untouched by this batch.
