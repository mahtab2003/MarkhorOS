# Backup and snapshots — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs). Two different jobs, two tools — do not confuse them:

## Your files: Déjà Dup

- **Déjà Dup** ("Backups") is what Markhor Settings launches. It
  backs up your home folder (or folders you pick) to a local disk,
  network share or cloud storage, with optional encryption, on a
  schedule, keeping history so you can restore a file as it was
  last week.
- First run: Settings → Backup, or open Backups, choose where, turn
  on automatic backups. **Test a restore** of one file after the
  first backup — an untested backup is a hope, not a backup.
- Déjà Dup was missing before this stage; the Settings backup
  control was dead. It is installed now.

## The system: Timeshift snapshots

- **Timeshift** snapshots the operating system so a bad update or
  a broken configuration can be rolled back. It does not back up
  your personal files by default (that is Déjà Dup's job).
- **Why rsync mode:** the Markhor OS installer creates an ext4 root
  filesystem (plain and encrypted installs alike). Btrfs snapshot
  tools (Snapper, Timeshift's btrfs mode) need a btrfs subvolume
  layout the installer does not create, so they cannot work on a
  default install. Timeshift's rsync mode works on ext4: snapshots
  are hard-linked copies, so they are space-efficient but not
  instant, and the snapshot device should ideally be a different
  disk than the system.
- Suggested: snapshot before major updates; keep a few daily/
  weekly snapshots. Restore from the Timeshift GUI, or from the
  live session if the installed system will not boot.
- Switching the installer to btrfs-by-default would enable instant
  snapshots, but it changes the encrypted and dual-boot install
  paths and needs its own proof round. It is not smuggled in here.

## What neither tool does

- Neither protects against disk death if the backup/snapshot is on
  the same disk. Keep at least one copy elsewhere.
- Snapshots are not a substitute for the hardware-test backup
  warning: back up before installing, erase-disk deletes everything
  on the chosen disk.
- Command-line users: `borgbackup` and `restic` are in the Store
  catalogue.

## Known limits

- Timeshift snapshot/restore on an installed Markhor OS system is
  not yet proven end to end in our VM testing (the live session
  cannot snapshot itself meaningfully); Déjà Dup's duplicity
  backend backup/restore is tested. See `docs/TESTING.md` in the
  MarkhorOS repository.
