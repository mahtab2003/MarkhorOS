# Reliability and recovery — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs).

## If it will not boot to the desktop

1. **Live USB recovery entry.** Boot the Markhor OS USB and pick
   "recovery — rescue shell, no desktop" in the boot menu. That
   gives a root rescue shell in the live system, from which you
   can mount the installed disk (`lsblk`, `mount /dev/... /mnt`),
   read its logs (`journalctl --root=/mnt -b -1`), repair the
   filesystem (`fsck`), or copy files off. For an encrypted
   install, unlock first: `cryptsetup open /dev/... root`.
2. **Installed recovery mode.** GRUB → Advanced options → recovery
   mode boots single-user. It asks for the **root password**;
   root is locked by default, so this path only works if you set
   one beforehand (`sudo passwd root`). If you did not, use the
   live USB path above — that is the supported recovery route.
3. **Safe graphics** live entry (`nomodeset`) if the display is
   the problem; **verbose** entry if Plymouth hides the failure.

## Defaults that help afterwards

- **Persistent journal** (installed systems): logs survive reboots,
  capped at 500 MB. `journalctl -b -1` shows the previous boot.
- **Filesystem check:** `fsck.repair=yes` on the installed boot
  line repairs minor errors without a prompt; serious damage still
  stops in emergency mode rather than guessing.
- **Hardware watchdog:** systemd pets it where present
  (2-minute runtime watchdog), so a hung machine reboots instead
  of freezing forever. No watchdog hardware = logged, harmless.
- **Crash dumps, local only:** systemd-coredump stores compressed
  dumps (1 GB cap) for `coredumpctl`. Nothing is uploaded; there
  is no crash-reporting service in this image.
- **Snapshots/backups:** Timeshift + Déjà Dup, see
  backup-and-snapshots.md. A snapshot taken before an update is
  the fastest rollback; restore it from the live session if the
  installed system will not start.

## Known limits

- Recovery paths are QEMU-tested; real firmware boot-menu keys,
  watchdog chips and fsck on real disks are untested on hardware.
- There is no automatic rollback on failed boot (no A/B system
  images); recovery is manual, by design at this stage.
- The live rescue shell is a root shell for whoever holds the
  USB — physical access is the security boundary, as with every
  live system. Disk encryption is what protects a lost machine.
