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
settings.write_text(text)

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
shutil.copy(chroot / "usr/share/markhor-os/markhor-circle-512.png", brand / "logo.png")
shutil.copy(chroot / "usr/share/markhor/wallpapers/aurora-dark.png", brand / "welcome.png")
(brand / "branding.desc").write_text(f"""---
componentName:   markhor
welcomeStyleCalamares: true
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 900px,620px
windowPlacement: center
strings:
    productName:         Markhor OS
    shortProductName:    Markhor OS
    version:             {os_version}
    shortVersion:        {os_version}
    versionedName:       Markhor OS {os_version}
    shortVersionedName:  Markhor OS {os_version}
    bootloaderEntryName: Markhor OS
    productUrl:          https://github.com/mahtab2003/Markhor
    supportUrl:          https://github.com/mahtab2003/Markhor/issues
    knownIssuesUrl:      https://github.com/mahtab2003/Markhor/issues
    releaseNotesUrl:     https://github.com/mahtab2003/Markhor/releases
sidebar: widget
navigation: widget
images:
    productLogo:         "logo.png"
    productIcon:         "logo.png"
    productWelcome:      "welcome.png"
slideshow:               "show.qml"
style:
   SidebarBackground:    "#10151f"
   SidebarText:          "#FFFFFF"
   SidebarTextCurrent:   "#ffffff"
   SidebarBackgroundCurrent: "#1d2738"
slideshowAPI: 2
""")
qml = """/* Markhor OS installer slideshow. GPL-3.0-or-later. */
import QtQuick 2.0;
import calamares.slideshow 1.0;
Presentation
{
    id: presentation
    Slide {
        Image {
            id: logo
            source: "logo.png"
            width: 220; height: 220
            fillMode: Image.PreserveAspectFit
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40
        }
        Text {
            anchors.horizontalCenter: logo.horizontalCenter
            anchors.top: logo.bottom
            anchors.topMargin: 16
            text: qsTr("Installing Markhor OS @V@ (Markhor desktop @M@).<br/>" +
                  "A hobby project based on Debian stable. No warranty; errors are expected.")
            wrapMode: Text.WordWrap
            width: 600
            horizontalAlignment: Text.Center
        }
    }
}
"""
(brand / "show.qml").write_text(qml.replace("@V@", os_version).replace("@M@", markhor_version))
# Debian's settings autostart an "Install Debian" desktop icon and
# ship its launcher; Markhor OS has its own (markhor-live-setup).
for f in ("etc/xdg/autostart/calamares-desktop-icon.desktop",
          "usr/share/applications/calamares-install-debian.desktop"):
    (chroot / f).unlink(missing_ok=True)
print("calamares: markhor branding, offline sequence")
