# Power, suspend and battery — Markhor OS

Shipped in the development tree after 0.1.2 (not in the published
0.1.2 ISOs). Real-laptop behaviour is untested until the hardware
test in `docs/HARDWARE-TESTING.md` of the MarkhorOS repository is run
on a real machine; everything below is the configured default, proven
in a virtual machine only where stated.

## The stack

- **power-profiles-daemon** — the power-profile engine. Markhor
  Settings and the session switch profiles (power-saver / balanced /
  performance) through `powerprofilesctl`. Default: balanced.
  On battery, the session can auto-switch to power-saver (Settings).
- **UPower** — battery state, low-battery warnings and the critical
  battery action (below).
- **brightnessctl + brightness-udev** — backlight control without root.
- **thermald** (amd64) — Intel thermal management.
- **powertop** — diagnostics only (`sudo powertop`). Its
  `--auto-tune` is deliberately not run as a service: blanket USB
  autosuspend breaks keyboards, dongles and docks.

**TLP is not shipped, on purpose.** TLP and power-profiles-daemon
drive the same kernel knobs (CPU governor/EPP, runtime power
management); TLP's own documentation says not to run them together.
Shipping both would make the Settings profile control unreliable.
Kernel autosuspend/runtime-PM defaults plus power-profiles-daemon are
the supported stack. If you install TLP yourself, disable
power-profiles-daemon first (`sudo systemctl mask
power-profiles-daemon`) so only one of them is in charge.

## Defaults

- **Lid close: suspend**, on battery and on AC. Docked (external
  display/keyboard): ignored, so a desk setup keeps running.
  (`/etc/systemd/logind.conf.d/10-markhor-power.conf`)
- **Power key, short press: suspend.** Long press still forces
  power off, so a hung machine can always be recovered.
- **Idle blank/lock/sleep timers belong to the Markhor session**
  (Settings), which knows about video playback and presentations;
  logind's idle action is off so the two never fight.
- **Low battery warning at 15%**, critical at 5%.
- **Critical battery (2%): clean power-off.** Hibernate would need a
  swap partition at least as large as RAM; the installer's default
  swap is small (plus zram, which cannot hold a hibernation image),
  so a hibernate attempt at 2% would fail and lose the session
  anyway. If you installed with a large swap partition, set
  `CriticalPowerAction=Hibernate` in `/etc/UPower/UPower.conf`.
- **Hibernate / suspend-then-hibernate are allowed** and work on
  systems with enough swap; suspend-then-hibernate wakes to
  hibernate after 2 hours asleep.
  (`/etc/systemd/sleep.conf.d/10-markhor-sleep.conf`)

## Changing these

Drop your own file in `/etc/systemd/logind.conf.d/` (e.g.
`20-local.conf`) — later files win, and your file survives updates
that replace ours. Battery thresholds live in
`/etc/UPower/UPower.conf`.

## Known limits

- Suspend/resume on real laptops (firmware, Wi-Fi/GPU wake) is
  **untested on real hardware**. Modern laptops often only offer
  s2idle ("modern standby"), which drains more than classic S3;
  that is firmware, not something the OS can override.
- Battery charge thresholds (stop charging at 80%) depend on the
  laptop exposing them; Markhor Settings shows the control only
  when the hardware does.
