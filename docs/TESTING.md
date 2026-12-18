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
