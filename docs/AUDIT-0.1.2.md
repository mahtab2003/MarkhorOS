# Markhor OS 0.1.2 — release audit

Date: 2026-12-27 to 2026-12-28. Auditor: Muse (Luis), QEMU TCG only.

**Real hardware is UNTESTED for 0.1.2.** The owner overrode the
hardware gate on 2026-12-27 ("audit and publish 0.1.2 without HW
test"). An override is not proof: every row below is QEMU evidence,
and the hardware rows stay UNTESTABLE until a person runs the kit in
[HARDWARE-TESTING.md](HARDWARE-TESTING.md) on a real machine.

**Signed Markhor APT repository: not enabled.** Signing-key custody
is undecided, no production key exists, Debian repositories are the
default. The design in the signed-repo doc is upcoming work only.

Desktop inside both images: Markhor **0.1.4.1** (the latest released
desktop; .deb SHA-256 verified against the release SHA256SUMS-0.1.4.1
before building — amd64 `dad0b23e…`, arm64 `76099b11…`).
Base: Debian 13.8 (trixie).

## Artifacts

| Image | Size (bytes) | SHA-256 | Packages |
| --- | --- | --- | --- |
| markhor-os-0.1.2-amd64.iso | 1,691,359,232 | `9410128df665dd202856bef2784161638f915f4b7a8fc1afb4a152a33ec24934` | 1408 |
| markhor-os-0.1.2-arm64.iso | 1,619,150,848 | `55b73ece3cc2e5c725e786c813abb78221c319841c67083316763f5beba20def` | 1389 |

Both are clean rebuilds (fresh debootstrap rootfs and squashfs, not
reused stage artifacts). Amd64: BIOS + UEFI, Secure Boot supported
via Debian's signed shim/GRUB/kernel. Arm64: UEFI only, not a
Raspberry Pi image. Armhf/i386: desktop .deb only, no OS image.

## Totals

**45 PASS (including 2 FAILs found, fixed, rebuilt and retested) /
7 PARTIAL / 6 UNTESTABLE / 0 FAIL open, out of 58 rows.**

Publish-readiness: ready to publish **only** with the honest limits
above stated in the release notes — real hardware untested (owner
override), arm64 LUKS graphical unlock unproven in QEMU, Windows
dual-boot unproven, alongside unproven, signed repo not enabled.

## Rows

Status is one of PASS / FAIL / PARTIAL / UNTESTABLE. A FAIL blocks
the release until fixed, rebuilt and retested.

### Build and artifact integrity

| # | Row | Status | Evidence |
| --- | --- | --- | --- |
| B1 | Desktop input is released 0.1.4.1, hash-verified, both arches | PASS | sha256sum -c SHA256SUMS-0.1.4.1 all OK; input .debs match |
| B2 | Clean rebuild amd64 (fresh rootfs/squashfs) | PASS | fresh debootstrap trixie 13.8; rebuilt twice more for audit FAIL fixes, same rootfs |
| B3 | Clean rebuild arm64 (fresh rootfs/squashfs) | PASS | fresh debootstrap foreign+second stage; quota-interrupted dpkg recovered with dpkg --configure -a |
| B4 | ISO El Torito BIOS+UEFI (amd64), UEFI (arm64) | PASS | xorriso report: amd64 BIOS+UEFI images, arm64 UEFI only |
| B5 | Signed EFI chain present (shim/grub/kernel signatures) | PASS | sbverify amd64: BOOTX64.EFI Microsoft UEFI CA, grubx64.efi + kernel Debian Secure Boot CA; SB-on boot both arches |
| B6 | No signed Markhor repo enabled; Debian sources only | PASS | installed apt sources Debian trixie/security only, no Markhor source/keyring |
| B7 | Secret/name/IP scan of repo and ISO | PASS | no secrets/private IPs; only public GitHub handle URLs and pre-existing credits; screenshots demo Alex only |
| B8 | Version strings 0.1.2, no stale 0.1.1/0.1.2-dev claims | PASS | current-claim grep clean; historical TESTING sections labelled as such |

### Live session

| # | Row | Status | Evidence |
| --- | --- | --- | --- |
| L1 | Live boot Secure Boot on, amd64 | PASS | mokutil SecureBoot enabled, lockdown integrity, desktop screenshot |
| L2 | Live boot Secure Boot off, amd64 | PASS | desktop screenshot |
| L3 | Live boot BIOS, amd64 | PASS | desktop screenshot (one host QEMU segfault, retry passed) |
| L4 | Live boot Secure Boot on, arm64 | PASS | SecureBoot enabled, desktop screenshot, guest audit 0 failed, RAM 462 MB live |
| L5 | Live boot Secure Boot off, arm64 | PASS | desktop screenshot |
| L6 | Plymouth splash renders | PARTIAL | amd64 renders with logo/progress/unlock prompt; arm64 QEMU display stays black until desktop/greeter (serial prompt works) |
| L7 | Desktop renders (panel, Dock, widgets, Highlands) | PASS | screenshots |
| L8 | Settings app opens | PASS | screenshot |
| L9 | Files (Minder) opens | PASS | screenshot |
| L10 | Terminal opens and runs commands | PASS | audit run from terminal |
| L11 | Firefox ESR opens | PASS | screenshot |
| L12 | Store opens; Installed list works | PARTIAL | 38 installed apps listed; Browse empty until apt lists are fetched (network) |
| L13 | Firewall GUI opens, public zone default | PASS | screenshot |
| L14 | Firmware GUI (gnome-firmware) opens and lists devices | FAIL→fixed | segfaulted/blank text with default GTK4 GL renderer on QEMU VGA; GSK_RENDERER=cairo default shipped, retested: devices listed, screenshot |
| L15 | 0 failed systemd units, live amd64 | PASS | guest audit |
| L16 | RAM at live desktop | PASS | 522 MB used (2.4 GB VM, terminal+audit running, TCG) |
| L17 | HW log collector in image and runs to completion | FAIL→fixed | hung >5 min first run; timeout 30/section fix; final ISO live+installed exit 0 |

### Install

| # | Row | Status | Evidence |
| --- | --- | --- | --- |
| I1 | Installer welcome shows 0.1.2 | PASS | screenshot |
| I2 | Erase-disk warning before destructive choice | PASS | red "delete all data" text, screenshot |
| I3 | Weak user password rejected | PASS | dictionary-check refusal shown |
| I4 | Summary states erase + layout explicitly | PASS | screenshot |
| I5 | Prompt-install confirmation ("will not be able to undo") | PASS | screenshot |
| I6 | Plain erase install amd64, Secure Boot on | PASS | Calamares All done screenshot (first attempt failed from host disk quota, not the image; redone) |
| I7 | Installed boot + greeter + login + desktop amd64 | PASS | SB-on installed boot, login Alex, desktop screenshot |
| I8 | Greeter preselects user, human language/date, Highlands | PASS | Alex preselected, 'Sunday, December 27', Highlands, screenshot |
| I9 | LUKS erase install amd64, Secure Boot on | PASS | LUKS2 root+swap, unencrypted ESP+/boot, All done screenshot |
| I10 | Wrong LUKS passphrase refused | PASS amd64 | cryptsetup bad password, prompt returns, screenshot; arm64 via serial console only (see I15) |
| I11 | Correct LUKS passphrase unlocks to login | PASS amd64 | Plymouth unlock to greeter Alex, login, audit 0 failed, no keyfile |
| I12 | Dual-boot fixture: manual install preserves other partitions | PASS | OTHERESP/OTHEROS markers preserved, EFI/debian added alongside EFI/OTHER, installed greeter boots |
| I13 | Plain erase install arm64 | PASS | All done screenshot (attempts interrupted by host restart/quota, redone) |
| I14 | Installed boot + login arm64 | PASS | SB-on greeter Alex, desktop, audit 0 failed, RAM 424 MB installed |
| I15 | LUKS install arm64 | PARTIAL | install completes, LUKS2 layout; root unlock proven via serial console (set up successfully, boot continues); graphical keyboard at unlock prompt did not accept input in QEMU arm64 virt (black Plymouth, console routed to serial) despite initramfs keyboard/display modules — real-hardware unlock unproven |
| I16 | "Install alongside" option | PARTIAL | offered when a shrinkable partition exists; NOT tested — manual path used; docs warn against using it on a needed disk |

### Installed-system behaviour

| # | Row | Status | Evidence |
| --- | --- | --- | --- |
| S1 | Firewalld public zone target DROP, mdns+dhcpv6-client only | PASS | live+installed, both arches |
| S2 | No external TCP listener (ss) | PASS | CUPS + resolved loopback only, live+installed both arches |
| S3 | VPN fixture import WireGuard + OpenVPN, files 0600 | PASS | both arches, installed; no real tunnel claim |
| S4 | DNS: resolved DoT opportunistic, DNSSEC allow-downgrade, LLMNR off | PARTIAL | resolvectl correct live+installed both arches under clean load (first-boot D-Bus timeout only under parallel build load); real egress/DoT negotiation unproven |
| S5 | Firmware tools: fwupdmgr, isenkram, powerprofilesctl | PASS live amd64 | devices listed, isenkram exit 0, balanced |
| S6 | Unattended-upgrades security-only, no auto-reboot | PASS | config + apt-config + timers enabled, both arches installed |
| S7 | AppArmor active on installed system | PASS | active, 111 profiles, 12 enforce, both arches; live inactive is expected |
| S8 | RAM at installed desktop | PASS | amd64 493 MB, arm64 424 MB used (TCG, terminal+audit) |
| S9 | 0 failed units installed | PASS | plain+LUKS amd64, plain arm64 |

### Honest limits (PARTIAL / UNTESTABLE by construction)

| # | Row | Status | Evidence |
| --- | --- | --- | --- |
| H1 | Real hardware boot/install (any arch) | UNTESTABLE | owner override 2026-12-27; kit shipped, no report yet |
| H2 | Real-firmware Secure Boot | UNTESTABLE | QEMU OVMF/AAVMF with Microsoft vars only |
| H3 | UEFI GRUB menu rendering | PARTIAL | menu text black on QEMU graphics; timeout boots; serial shows entries; real firmware unproven |
| H4 | Windows dual-boot | UNTESTABLE | marker-fixture manual path only; os-prober generated no other-OS entry |
| H5 | Real Wi-Fi / VPN tunnel egress / captive portal | UNTESTABLE | fixture import only; no real network path tested |
| H6 | apt over the internet from installed system | UNTESTABLE | sandbox guest egress limits; Debian sources configured correctly |
| H7 | Raspberry Pi image | UNTESTABLE | not shipped; arm64 image is UEFI-only, Pi is separate experimental work |
| H8 | Proprietary NVIDIA / Broadcom STA drivers | PARTIAL | deliberately not shipped; documented in drivers doc |

## FAILs found, fixed and retested

1. **HW log collector hang (L17).** First live run of
   `/usr/share/markhor-os/collect-hw-logs.sh` hung over 5 minutes: a
   diagnostic command could block the whole report. Fix: each
   section runs under `timeout 30` when available. Retest in the
   same live guest: completed, exit 0, report and tarball written.
   Both ISOs were rebuilt and the row retested on the final
   artifacts (live and installed, exit 0).

3. **Arm64 LUKS unlock keyboard (I15, PARTIAL, not fixed).** Install
   completes and the unlock prompt is reached, but graphical
   keyboard input did not reach the prompt in QEMU arm64 virt
   (black Plymouth, console routed to serial). Initramfs keyboard/
   display modules (usbhid, hid_generic, xhci, virtio_input,
   virtio_gpu, evdev) were added and both ISOs rebuilt; graphical
   input still did not unlock in QEMU. Root unlock was proven via
   the serial console (`cryptsetup: set up successfully`, boot
   continues; encrypted swap then fails its keyfile-less unlock
   attempts and boot continues without it). Amd64 LUKS unlock is
   fully proven graphically. Arm64 real-hardware LUKS unlock is
   unproven and must be stated as such in release notes.

## Screenshots

`screenshots/0.1.2/` — demo user Alex only, no personal name, no
typed passwords; each inspected visually before commit.

2. **gnome-firmware crash (L14).** On the clean-rebuild ISO the
   Firmware GUI segfaulted on launch (and rendered blank text in an
   earlier run): GTK4's default GL renderer (GSK) on QEMU's VGA.
   `GSK_RENDERER=cairo` worked perfectly. Fix shipped in both
   images: `/etc/X11/Xsession.d/95markhor-gsk` and
   `/etc/environment.d/95-markhor-gsk.conf` default GTK4 to the
   cairo renderer, user-overridable. Both ISOs rebuilt; retest on
   the final amd64 ISO: GUI opens, text renders, fwupd devices
   listed (fwupd D-Bus activation can exceed 25 s under TCG; after
   the service is up the list populates).
