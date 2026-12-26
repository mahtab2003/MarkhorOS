# Hardware testing — Markhor OS

**Markhor OS has not been tested on real hardware by its developers yet.**
Every result in [`TESTING.md`](TESTING.md) is from QEMU virtual machines.
A virtual machine cannot prove that Wi-Fi, graphics, sound, suspend or
firmware behave on your computer. This page is the kit for the people who
can prove it: anyone willing to boot the live ISO on a real machine and
report exactly what happened — pass or fail. A careful failure report is
worth as much as a pass.

Markhor OS is a hobby project, written with AI-assisted coding, under
GPL-3.0, with **no warranty and no liability** for data loss or damage.
Read the warnings below before you write anything to a disk.

Current images (Markhor OS 0.1.1, Markhor desktop 0.1.4.1, Debian 13.8):

| Image | For | Size | SHA-256 |
| --- | --- | --- | --- |
| `markhor-os-0.1.1-amd64.iso` | 64-bit PCs, BIOS or UEFI | 1,614,348,288 bytes | `22bdab6f8944a67a5489a020171f0ff217097a440a86c527b0922a41da09c821` |
| `markhor-os-0.1.1-arm64.iso` | 64-bit ARM, UEFI only (not a Raspberry Pi image) | 1,577,863,168 bytes | `06150cefcacda806a3da3466f7a2098325bac106fb95425259756b22557d050c` |

Download from the
[v0.1.1 GitHub release](https://github.com/mahtab2003/MarkhorOS/releases/tag/v0.1.1).
You need a USB stick of 4 GB or more (8 GB is comfortable).
**Writing the ISO erases the stick completely.**

## 1. Verify the checksum first

Do this before writing the stick. If the checksum does not match the
table above character for character, delete the file and download again.
Do not boot an image that fails verification.

Linux:

```sh
sha256sum markhor-os-0.1.1-amd64.iso
```

macOS:

```sh
shasum -a 256 markhor-os-0.1.1-amd64.iso
```

Windows (PowerShell):

```powershell
Get-FileHash .\markhor-os-0.1.1-amd64.iso -Algorithm SHA256
```

Windows (Command Prompt):

```bat
certutil -hashfile markhor-os-0.1.1-amd64.iso SHA256
```

## 2. Write the USB stick

### Linux

Graphical: GNOME Disks ("Restore Disk Image"), KDE ISO Image Writer, or
[balenaEtcher](https://etcher.balena.io/) — pick the ISO, pick the stick,
confirm. The picker is the safety feature; still read the device name.

Terminal, with `dd`. First identify the stick and check it twice —
`dd` writes to whatever device you name, and naming your main disk
destroys its data:

```sh
lsblk                      # find the USB stick, e.g. /dev/sdX (check size/model)
sudo dd if=markhor-os-0.1.1-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
sync
```

Use the whole device (`/dev/sdX`), not a partition (`/dev/sdX1`).

### Windows

[Rufus](https://rufus.ie/) or balenaEtcher. In Rufus, select the ISO and
the stick; if Rufus asks whether to write in ISO mode or DD mode, choose
**DD mode** — this is a hybrid live image and DD mode writes it exactly.
balenaEtcher needs no such choice. Both erase the stick.

### macOS

balenaEtcher is the easy route. Or `dd`:

```sh
diskutil list              # find the stick, e.g. /dev/disk4 (check size/model)
diskutil unmountDisk /dev/disk4
sudo dd if=markhor-os-0.1.1-amd64.iso of=/dev/rdisk4 bs=4m
diskutil eject /dev/disk4
```

Note the `r` in `/dev/rdisk4` for the write (raw device, much faster),
and that the disk number must be the stick's — verify by size and model
in `diskutil list` before pressing Enter.

## 3. Boot it — Secure Boot must be off

**Secure Boot must be turned off to boot the ISO.** The live boot loader
is unsigned; with Secure Boot on, most firmware will refuse the stick or
show a security violation. This is a known, stated limitation of the
current image. (The installed system receives Debian's signed shim and
GRUB, but installed boot on real hardware is part of what is unproven —
please report what your machine does either way.)

Restart with the stick inserted and open the firmware boot menu, then
choose the USB stick (UEFI entry preferred on amd64; the arm64 image is
UEFI-only). Common boot-menu keys — yours may differ, the manual or the
first screen usually says:

| Make | Boot menu | Firmware setup |
| --- | --- | --- |
| Dell | F12 | F2 |
| HP | Esc, then F9 | Esc, then F10 |
| Lenovo | F12 (or Novo button) | F1 / F2 |
| ASUS | Esc or F8 | Del or F2 |
| Acer | F12 | F2 |
| MSI | F11 | Del |
| Gigabyte | F12 | Del |
| Microsoft Surface | Volume-down + Power | Volume-up + Power |
| Generic / self-built | F8, F11 or F12 | Del or F2 |

Secure Boot is switched off in firmware setup, usually under a
"Security" or "Boot" tab. Some machines also need "Fast Boot" off for
the boot menu to see the stick. Write down anything you had to change —
that is report material.

## 4. The live session

The live session runs from the stick and memory and does not touch your
disk. It logs in automatically as user `markhor`, password `markhor`,
with passwordless sudo **in the live session only**. An installed system
has only the user you create.

Work through the checklist in section 6 in the live session first. If
something is broken live, it will be broken installed.

## 5. Installing — spare disk only, backup first

> **Do not install on your main disk first.** Install only on a spare
> disk, a spare computer, or a virtual machine until hardware reports
> say otherwise. Back up anything you care about, on media that is not
> in the machine, before installing anywhere.
>
> Erase-disk in the installer does exactly what it says. Dual-boot
> ("install alongside") and encrypted (LUKS) installs are **not proven**
> in this release — do not test them on a disk holding an operating
> system or data you need. If you test them at all, use a disk you can
> afford to wipe completely, and say so in your report.
>
> Status since 0.1.1 (unreleased 0.1.2-dev builders, QEMU amd64 only,
> see `docs/TESTING.md`): LUKS2 erase-disk install with unencrypted
> ESP + /boot and a visible Plymouth unlock prompt, and manual
> dual-boot into free space reusing an existing ESP, are proven in a
> VM against a marker fixture. That is **not** proof on real
> hardware and **not** Windows dual-boot: NTFS resizing, BitLocker
> and Windows Boot Manager are untested. If you ever dual-boot with
> Windows on a spare disk: shrink the Windows partition from inside
> Windows first, save your BitLocker recovery key somewhere off the
> machine (and expect BitLocker to ask for it after boot changes),
> turn off Fast Startup, and back up first. Encrypted installs:
> losing the passphrase means losing the data — no reset exists.
> Secure Boot interaction: published 0.1.1 needs Secure Boot off;
> the dev signed chain boots and installs with Secure Boot on in
> QEMU, unproven on real firmware.

The installer is Calamares: "Install Markhor OS" in the live session.
After installing, remove the stick and boot the installed system; that
first installed boot is its own checklist row.

## 6. Checklist

Copy this table into your report. Mark each row **Pass**, **Fail** or
**N/A** (your machine does not have it), and use Notes for what actually
happened — "Wi-Fi networks visible, connected, browsed" or "no networks
shown, chip is Intel AX211" both help. Exact error text beats adjectives.

Machine (no serial numbers, please):

| Field | Yours |
| --- | --- |
| Make and model | |
| CPU | |
| RAM | |
| GPU | |
| Wi-Fi chip (if known) | |
| Firmware | UEFI / BIOS, Secure Boot off confirmed: yes/no |
| Image tested | amd64 / arm64, checksum verified: yes/no |
| Session | Live / installed (spare disk) |

| # | Test | How | Pass / Fail / N/A | Notes |
| --- | --- | --- | --- | --- |
| 1 | Boot | Stick boots to the desktop; note boot time roughly and any firmware fiddling | | |
| 2 | Wi-Fi | Networks listed, connect, browse a page; note chip and signal | | |
| 3 | Ethernet | Cable in, address obtained, browse | | |
| 4 | GPU / resolution / HiDPI | Native resolution offered and used, scaling sane, no tearing or black screen; external monitor if you have one | | |
| 5 | Sound out | Play something, speakers and headphones, volume keys | | |
| 6 | Microphone | Record or level meter moves; note internal mic vs headset | | |
| 7 | Suspend / resume | Close lid or suspend, wait a minute, wake; desktop, Wi-Fi and sound back? | | |
| 8 | Battery | Percentage shown and plausible, charging state, estimate if shown | | |
| 9 | Touchpad | Move, click, two-finger scroll, gestures you expect | | |
| 10 | Touchscreen | Tap, scroll, on-screen keyboard if offered (N/A if none) | | |
| 11 | Keyboard layout | Layout correct, special keys (brightness, volume, Fn row) | | |
| 12 | Bluetooth | Adapter seen, pair a device, it works after reconnect | | |
| 13 | Webcam | Camera app or browser test shows picture | | |
| 14 | USB | Another stick/drive mounts, files readable, eject cleanly | | |
| 15 | Printing | Printer discovered (USB or network), test page prints | | |
| 16 | Install (spare disk only) | Calamares completes; note partitioning choice | | |
| 17 | Installed boot | Stick removed, machine boots to login, your user logs in, desktop works | | |
| 18 | Firewall (0.1.2-dev+) | Firewall app opens, shows default zone `public`; `firewall-cmd --state` says running | | |
| 19 | VPN (0.1.2-dev+, if you have one) | Import your WireGuard/OpenVPN config (Advanced Network Configuration), connect from Settings → Network, browse; note type only, never credentials | | |
| 20 | Captive portal (if available) | Join a portal network (hotel/café), browser reaches the login page | | |

## 7. Collect logs (anonymised)

[`tools/collect-hw-logs.sh`](../tools/collect-hw-logs.sh) gathers
diagnostics — hardware lists, network/display/audio/battery state,
GPU/VA-API/Vulkan renderer, fwupd firmware devices, isenkram
missing-driver suggestions, installed firmware packages, loaded kernel
modules, power profile, Thunderbolt devices, failed units, kernel and
journal errors — into a text file and tarball
in your home directory. It redacts hostname, username, home path, MAC
and IP addresses, UUIDs and serial numbers, asks for no sudo, and sends
nothing over the network.

The script is not inside the 0.1.1 ISO (it was added after that
release). Copy it onto a second stick, or in the live session download
it from this repository, then:

```sh
bash collect-hw-logs.sh
```

It prints exactly what it collected and where the report is. **Open the
`.txt` and read it before attaching it anywhere** — redaction is
best-effort, and you are the final check. Delete any line you are not
happy to publish.

## 8. Send the report

Open a hardware report issue:
<https://github.com/mahtab2003/MarkhorOS/issues/new?template=hardware-report.yml>

Include the machine table, the checklist with Pass/Fail/N/A and notes,
anything you had to change in firmware, and the log report if you
collected one. A photo of the screen is genuinely useful if boot fails
before the desktop — but check it does not show serial-number stickers
or anything personal.

What firmware/drivers the image carries (and what it deliberately does
not — proprietary NVIDIA, fingerprint readers, very large SoC
firmware) is listed in the README "Drivers and firmware" matrix; the
same text ships in the OS at
`/usr/share/markhor-os/drivers-and-firmware.md` (0.1.2-dev builders
onward). Firmware present in the image is not a tested-support claim —
your report is what turns a chip family from "covered" into "tested".

Thank you. Real hardware is the gate this project has not passed yet,
and reports like yours are how it gets passed honestly.
