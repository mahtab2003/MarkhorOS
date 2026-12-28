# Display, language and accessibility — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs). Multi-monitor and HiDPI behaviour on real panels is
untested on real hardware; what is proven is listed in
`docs/TESTING.md` of the MarkhorOS repository.

## Displays, HiDPI and multi-monitor

- Markhor Settings → Displays sets resolution, refresh rate,
  rotation, arrangement and scaling per display (via xrandr), with a
  keep/revert confirmation so a bad mode cannot strand you.
- **Profile persistence:** `autorandr` is installed and its service
  enabled. Save a layout once (`autorandr --save desk`, or visually
  in ARandR) and it is re-applied automatically when that monitor
  combination is plugged in again. Profiles live in
  `~/.config/autorandr`.
- **ARandR** is included as the visual layout editor.
- No global `GDK_SCALE`/`Xft.dpi` is forced: a wrong global scale
  breaks every app on a normal display. Scale per display in
  Settings instead. External-monitor brightness over DDC/CI is not
  wired into Settings (desktop gap); `ddcutil` can be installed from
  the Store.

## Urdu, Arabic and right-to-left text

- Locales generated: `ur_PK.UTF-8` and `ar_EG.UTF-8` alongside
  English. Pick the language in the installer or Settings; the
  session locale follows.
- Fonts: **Noto Nastaliq Urdu** (the correct script style for Urdu)
  and Noto Naskh Arabic ship in the image, and fontconfig is
  configured to prefer Nastaliq for Urdu text
  (`/etc/fonts/conf.d/65-markhor-urdu-arabic.conf`).
- Package translations for Urdu and Arabic are kept in the image
  (other languages are trimmed for size; delete
  `/etc/dpkg/dpkg.cfg.d/markhor-os` and reinstall to get them back).
- Input: IBus with m17n input methods (Urdu phonetic etc.) plus the
  xkb `pk`/`ara` keyboard layouts. Start IBus from Settings or run
  `ibus-daemon -drx`.
- **Honest limit:** Markhor's own applications are not yet translated
  into Urdu/Arabic and their interfaces do not mirror for RTL yet —
  that is desktop-side work, queued as its own stage. Debian
  applications that ship Urdu/Arabic translations will use them, and
  Urdu/Arabic text renders correctly everywhere.

## Accessibility

- **Orca** screen reader (with speech-dispatcher + espeak-ng;
  at-spi2-core/libatk-adaptor are installed so GTK apps expose their
  interface). Launch from the app grid; Orca's own preferences set
  voice, rate and braille.
- **Magnus** screen magnifier.
- **Onboard** on-screen keyboard.
- **HighContrast** GTK theme is present; Markhor Settings also has
  increase-contrast and reduce-motion options.
- These are installed and launchable; how well each Markhor app
  works with Orca specifically is untested — reports welcome via the
  hardware/issue templates.
