# Everyday apps and the Store — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs).

## The Store works on first run now

In 0.1.2 the Store's Browse tab was empty until package lists had
been fetched over the network. The apt package lists now ship
inside the image, so Browse shows the full Debian catalogue
immediately, offline. The lists are a snapshot from build day:
connect to a network and refresh (Store → Refresh Catalogue, or
`sudo apt update`) to get current versions before installing.
Security updates refresh themselves daily either way.

## What is included, by job

| Job | App |
| --- | --- |
| Web | Firefox ESR |
| Files | Markhor Files (Minder) |
| Terminal | Markhor Terminal (xfce4-terminal + tmux + zsh) |
| Settings / software | Markhor Settings, Markhor Store |
| Documents / PDF / images | Markhor Preview + poppler-utils |
| Video / music / podcasts | Markhor Player (ffmpeg), Music, Podcasts |
| Photos | Markhor Photos |
| Notes / plain text | Markhor Notes, Mousepad (plain-text files) |
| Calendar / contacts / reminders / clock / weather / maps | Markhor's own |
| Calculator / voice memos / screenshot / stickies | Markhor's own |
| Archives | Xarchiver, zip/unzip, 7zip |
| Printing / scanning | CUPS + drivers, system-config-printer, Simple Scan (sane-airscan/ipp-usb driverless) |
| Disks | GNOME Disks (SMART, format, image writer), GParted, Baobab disk-usage |
| Firewall / firmware | Firewall GUI (firewall-config), GNOME Firmware (fwupd) |
| Camera / audio | guvcview, pavucontrol (see audio-camera-codecs.md) |
| Accessibility | Orca, Magnus, Onboard (see display-language-accessibility.md) |
| Keyring / secrets | GNOME Keyring + Seahorse |
| Backup | Déjà Dup + Timeshift (see backup-and-snapshots.md) |

## Deliberately not preinstalled (one Store install away)

Measured from the Debian trixie index, these are the big items most
ISOs tax every download with:

- **LibreOffice** (Writer/Calc/Impress) — install `libreoffice`
  from the Store if you need an office suite. Markhor Preview reads
  PDFs and images, but there is no bundled word processor.
- **Thunderbird** (274 MB installed) — webmail in Firefox, or
  install it from the Store.
- **GIMP / Inkscape / OBS / Audacity / Kdenlive** — creative tools,
  all in the Store catalogue.

If you install them, they are ordinary Debian packages: security
updates come from Debian like everything else.

## Known limits

- No bundled office suite or mail client is a real gap for some
  users; it is a size decision, not an oversight, and it is
  reversible in one Store install — but that first install needs a
  network connection.
- Store screenshots/descriptions come from local package metadata;
  packages without AppStream data show plain entries.
