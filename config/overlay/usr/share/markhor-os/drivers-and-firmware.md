# Drivers and firmware in Markhor OS

This file ships in the OS at
`/usr/share/markhor-os/drivers-and-firmware.md`. The full, dated
version with test evidence is `docs/TESTING.md` in the Markhor OS
repository; the hardware support matrix is in its `README.md`.

**Honest limit first:** Markhor OS has not been tested on real
hardware yet. The firmware below is Debian's, shipped so the live
session and installer have the best chance of working Wi-Fi,
Bluetooth, graphics and sound on a real machine — "firmware present"
is not "tested on your laptop". If you try it on real hardware,
please report back (the hardware test kit in the repository collects
an anonymised log; nothing is sent anywhere automatically).

## What is included

- Wi-Fi/Bluetooth firmware families: Intel (iwlwifi + Bluetooth),
  Qualcomm Atheros (ath9k/ath10k/ath11k/ath12k), Broadcom/Cypress
  (brcm80211), MediaTek/Ralink (mt76 family incl. MT7921/MT7922),
  Realtek (rtlwifi/rtw88/rtw89 + Bluetooth), Marvell Libertas, TI
  Connectivity, Zydas zd1211, Atmel, plus
  `firmware-misc-nonfree` (assorted Bluetooth, audio and other
  chips) and Broadcom Bluetooth (`bluez-firmware`).
- Graphics: Mesa (OpenGL + Vulkan + VA-API) for Intel, AMD and
  NVIDIA (nouveau), with `firmware-amd-graphics`,
  `firmware-intel-graphics` and `firmware-nvidia-graphics`, the
  Xorg vendor drivers, and the Intel VA-API driver
  (`intel-media-va-driver`, amd64). Diagnostics: `glxinfo`,
  `vulkaninfo`, `vainfo`.
- Audio firmware: Intel SOF (`firmware-sof-signed`),
  `firmware-intel-sound`, Cirrus Logic (`firmware-cirrus`).
- CPU microcode on amd64: `intel-microcode`, `amd64-microcode`
  (loaded early by the initramfs; no equivalent packages exist for
  arm64).
- Wired: Realtek, Broadcom NetXtreme (`firmware-bnx2/bnx2x`), ASpeed
  (`firmware-ast`), plus everything the kernel drives without extra
  firmware (most Intel/Realtek Ethernet, virtio, USB networking).
- Printers: driverless IPP Everywhere, plus Gutenprint, Epson
  ESC/P-R, Brother laser (brlaser) and HP (hpcups) drivers, a PDF
  printer, and driverless scanning (`sane-airscan`, `ipp-usb`).
- Firmware updates: `fwupd` with the LVFS remote, and the
  `gnome-firmware` GUI ("Firmware" in the app list) until Markhor
  Settings grows its own firmware page. Command line:
  `fwupdmgr get-devices`, `fwupdmgr get-updates`,
  `fwupdmgr update`. Whether your machine's vendor publishes LVFS
  updates is up to the vendor.
- Missing-driver detection: `isenkram` suggests firmware/driver
  packages for hardware it recognises (GUI popup on insertion, and
  `isenkram-autoinstall-firmware` / `isenkram-lookup` on the command
  line). Installing a suggestion needs a network connection and
  your confirmation; nothing installs itself.
- Thunderbolt authorisation: `bolt` (`boltctl`).
- Power profiles: `power-profiles-daemon` (Markhor Settings and the
  low-power session switch use `powerprofilesctl`); Intel thermal
  daemon (`thermald`, amd64).

## What is deliberately not included

- **Proprietary NVIDIA driver** and **Broadcom STA (wl)**: not
  shipped. The defaults are nouveau and brcm80211. The proprietary
  drivers are built by DKMS on your machine, and DKMS-built kernel
  modules are **unsigned** — with Secure Boot on, the kernel runs in
  lockdown and refuses unsigned modules, so they will not load until
  you enrol your own MOK key (`mokutil --import`, reboot, enrol in
  MokManager) and sign the modules, or turn Secure Boot off. That
  is a deliberate, documented trade-off, not an oversight: Debian's
  signed kernel only trusts modules signed by Debian (everything
  in-tree) or by a key you enrol yourself.
- Very large or server-only firmware: `firmware-qcom-soc`
  (Snapdragon SoCs, 298 MiB installed), `firmware-marvell-prestera`
  (switch ASICs), `firmware-netronome`, HBA/server-NIC firmware
  (qlogic/netxen/cavium/myricom) and TV/codec firmware
  (siano/ivtv/samsung). `isenkram` can suggest some of these online;
  otherwise `sudo apt install <package>` from Debian's
  non-free-firmware component (already enabled).
- Legacy Intel ipw2x00 firmware: its package requires accepting an
  Intel licence during installation, so it is not pre-installed;
  `isenkram`/apt offers it and you accept the licence yourself.
- Broadcom b43 legacy firmware: Debian's `firmware-b43-installer`
  downloads and extracts it at install time, so it cannot work
  offline or in the live session. It is available via apt once you
  have a network connection by other means.
- Fingerprint readers: `fprintd` is not shipped because Markhor
  Settings has no enrolment UI yet — shipping the daemon alone
  would be a dead feature. This is a known desktop dependency.

## Secure Boot and kernel modules

The stock path needs no key enrolment: Microsoft-signed shim →
Debian-signed GRUB → Debian-signed kernel, and all in-tree drivers
are signed by Debian. Anything that builds modules on your machine
(DKMS: proprietary NVIDIA, Broadcom STA, VirtualBox, some Wi-Fi
drivers) produces unsigned modules that lockdown refuses while
Secure Boot is on. Your options, in order of preference: use the
in-tree driver, enrol a MOK and sign, or disable Secure Boot in
firmware setup (you lose the verified boot chain).
