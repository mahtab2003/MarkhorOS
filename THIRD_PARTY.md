# Third party / credits

Markhor OS is mostly other people's work, assembled. Credit where it is due:

- **Debian** — the base system, kernel, packages, live-boot/live-config,
  installer settings and repositories. Debian is a trademark of Software in
  the Public Interest, Inc. Markhor OS is based on Debian; it is not Debian
  and is not endorsed by the Debian project. Packages keep their own
  licences; see `/usr/share/doc/<package>/copyright` in the image, and
  `live/filesystem.packages` on the ISO for the exact list and versions.
- **Markhor desktop** — GPL-3.0, https://github.com/mahtab2003/Markhor
  (its own THIRD_PARTY.md covers WhiteSur/MacTahoe icons, Inter, Lucide,
  Bootstrap Icons and Rust dependencies; shipped in the image at
  `/usr/share/doc/markhor/`).
- **Calamares** — the installer, GPL-3.0+, https://calamares.io, with
  Debian's `calamares-settings-debian` rebranded for Markhor OS
  (see `config/calamares/`).
- **LightDM / lightdm-gtk-greeter, Plymouth, GRUB, Linux, systemd,
  NetworkManager, PipeWire, Firefox, Xfce components (terminal, Mousepad,
  Ristretto), mpv, CUPS, Mesa** and the rest of `config/packages.txt` —
  each under its own free licence.
- **Non-free firmware and CPU microcode** (Intel, AMD, Realtek, Qualcomm
  Atheros, Broadcom, …) — redistributable under the vendors' terms, NOT
  free software. Included so real Wi-Fi/GPUs work; removable, see README.
- **Fonts** — Inter, Noto, DejaVu, Liberation under OFL/permissive licences.

Our own code in this repository is GPL-3.0-or-later.
