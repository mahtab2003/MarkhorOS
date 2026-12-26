#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Turn Debian's calamares-settings-debian into Markhor OS's installer.

Debian's settings are the right base (unpack the live squashfs from
/run/live/medium, LightDM-aware displaymanager module, sane users and
fstab), with two deliberate changes:

1. Branding: Markhor OS, our logo and wallpaper, honest URLs.
2. Offline installation. Debian's live ISO carries a package pool on
   the medium; its sources-media / bootloader-config / sources-final
   helpers install grub-pc or grub-efi from that pool and then rewrite
   sources.list. Our ISO has no pool and does not need one: both BIOS
   and UEFI GRUB binaries, signed shim, cryptsetup and lvm2 are
   already in the image, so Calamares' own bootloader module can
   install either firmware's GRUB with no network and no pool, and
   our /etc/apt/sources.list.d/debian.sources stays as shipped
   (all components, not main+non-free-firmware only).

Usage: apply.py CHROOT OS_VERSION MARKHOR_VERSION
"""
import pathlib, re, shutil, sys

chroot = pathlib.Path(sys.argv[1])
os_version, markhor_version = sys.argv[2], sys.argv[3]
cal = chroot / "etc/calamares"
settings = cal / "settings.conf"
text = settings.read_text()
for module in ("sources-media", "bootloader-config",
               "sources-media-unmount", "sources-final"):
    text = re.sub(rf"^  - {module}\n", "", text, flags=re.M)
text = text.replace("branding: debian", "branding: markhor")
# Point of no return gets an explicit confirmation on top of the
# summary page: erase/alongside/manual all rewrite partition tables.
text = text.replace("prompt-install: false", "prompt-install: true")
settings.write_text(text)

# Partitioning design (P0 stage 3, 2026-12-26). Debian's settings ship
# no partition.conf, so Calamares defaults applied -- including
# luksGeneration defaulting to LUKS1 (the module logs exactly that)
# and an automated encrypted layout with /boot inside the LUKS root,
# which forces GRUB cryptodisk unlocking (LUKS2/Argon2id is not
# unlockable by GRUB). Pin the Debian-installer-standard layout
# instead: unencrypted ESP + unencrypted /boot + LUKS2 root, so the
# signed GRUB reads the kernel from /boot and the passphrase prompt
# is Plymouth/cryptsetup-initramfs in the initramfs. No keyfile is
# created for this layout (luksbootkeyfile skips unencrypted /boot;
# fstab writes crypttab password "none" for root), so nothing that
# can unlock the disk sits on the unencrypted partitions. Swap keeps
# the previous default choice (small swap partition; zram is also
# shipped) and is encrypted with the system when encryption is on.
# Manual partitioning stays available for dual-boot layouts the
# automated choices cannot express.
(cal / "modules/partition.conf").write_text("""---
efiSystemPartition: "/boot/efi"
efiSystemPartitionSize: 300MiB
efiSystemPartitionName: "EFI system partition"
defaultFileSystemType: "ext4"
allowManualPartitioning: true
initialPartitioningChoice: none
initialSwapChoice: small
userSwapChoices:
    - none
    - small
    - suspend
    - file
enableLuksAutomatedPartitioning: true
luksGeneration: luks2
partitionLayout:
    - name: "boot"
      filesystem: "ext4"
      mountPoint: "/boot"
      size: 1024MiB
      minSize: 512MiB
      maxSize: 1024MiB
      # Without this the automated-encryption checkbox encrypts
      # /boot too (proven in QEMU 2026-12-26: boot showed LUKS2),
      # which puts us back on GRUB cryptodisk. noEncrypt is a
      # layout-entry key, not a feature (features: [noEncrypt]
      # was tried first and silently ignored).
      noEncrypt: true
    - name: "root"
      filesystem: "ext4"
      mountPoint: "/"
      size: 100%
""")

(cal / "modules/packages.conf").write_text("""---
backend: apt
operations:
  - remove:
      - 'live-boot'
      - 'live-boot-doc'
      - 'live-config'
      - 'live-config-doc'
      - 'live-config-systemd'
      - 'live-tools'
      - 'calamares'
      - 'calamares-settings-debian'
""")
# Debian's signed GRUB binaries carry an embedded prefix of
# /EFI/debian. With Calamares' default bootloader ID (from
# bootloaderEntryName, "Markhor_OS") grub-install writes its stub
# grub.cfg to EFI/Markhor_OS, which the signed binary never reads:
# firmware fallback boot (and any boot that does not go through the
# NVRAM entry) drops to a bare grub> prompt. Proven on arm64
# 2026-12-25 (AAVMF, no persistent vars). Pinning the ID to "debian"
# puts the stub where the signed GRUB looks; the menu entry itself
# still says Markhor OS. Honest for a Debian-based system.
bootloader = cal / "modules/bootloader.conf"
b = bootloader.read_text()
if not re.search(r"^efiBootloaderId:", b, flags=re.M):
    b += '\nefiBootloaderId: "debian"\n'
    bootloader.write_text(b)
welcome = cal / "modules/welcome.conf"
w = re.sub(r"requiredStorage:\s*\d+", "requiredStorage:    12", welcome.read_text())
welcome.write_text(w)
(cal / "modules/displaymanager.conf").write_text("""---
displaymanagers:
  - lightdm
basicSetup: false
sysconfigSetup: false
defaultDesktopEnvironment:
    executable: "markhor"
    desktopFile: "markhor"
""")
brand = cal / "branding/markhor"
brand.mkdir(parents=True, exist_ok=True)
# Branding assets live next to this script (stylesheet, welcome art,
# slideshow screenshots), so the installer looks like Markhor without
# depending on which wallpapers the desktop .deb happens to ship.
# 0.1 shipped the black logo on a near-black sidebar (1.03:1,
# invisible) and an empty gradient as the welcome image; the sidebar
# is now Markhor's light sidebar colour and the welcome is Highlands.
src = pathlib.Path(__file__).resolve().parent / "branding"
for name in ("logo.png", "welcome.png", "slide-desktop.png", "slide-settings.png",
             "slide-mission.png", "stylesheet.qss"):
    shutil.copy(src / name, brand / name)
(brand / "branding.desc").write_text(f"""---
componentName:   markhor
# false = "Welcome to the Markhor OS installer.", not
# "Welcome to the Calamares installer for ...".
welcomeStyleCalamares: false
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 1000px,660px
windowPlacement: center
strings:
    productName:         Markhor OS
    shortProductName:    Markhor OS
    version:             {os_version}
    shortVersion:        {os_version}
    versionedName:       Markhor OS {os_version}
    shortVersionedName:  Markhor OS {os_version}
    bootloaderEntryName: Markhor OS
    productUrl:          https://markhor-os.nxtsdev.com
    supportUrl:          https://github.com/mahtab2003/MarkhorOS/issues
    knownIssuesUrl:      https://github.com/mahtab2003/MarkhorOS/issues
    releaseNotesUrl:     https://markhor-os.nxtsdev.com/releases.html
sidebar: widget
navigation: widget
images:
    productLogo:         "logo.png"
    productIcon:         "logo.png"
    productWelcome:      "welcome.png"
slideshow:               "show.qml"
# Markhor light tokens. Measured: dark logo on #ececf0 = 16.0:1,
# step text 14.3:1, white on accent #0071e3 = 4.7:1.
style:
   SidebarBackground:    "#ececf0"
   SidebarText:          "#1d1d1f"
   SidebarTextCurrent:   "#ffffff"
   SidebarBackgroundCurrent: "#0071e3"
slideshowAPI: 2
""")
(brand / "show.qml").write_text(
    (src / "show.qml").read_text().replace("@V@", os_version))
# Debian's settings autostart an "Install Debian" desktop icon and
# ship its launcher; Markhor OS has its own (markhor-live-setup).
for f in ("etc/xdg/autostart/calamares-desktop-icon.desktop",
          "usr/share/applications/calamares-install-debian.desktop"):
    (chroot / f).unlink(missing_ok=True)
print("calamares: markhor branding, offline sequence")
