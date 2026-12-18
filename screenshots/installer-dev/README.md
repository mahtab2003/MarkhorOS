# Installer redesign proof (2026-12-18, dev, next release)

Real Calamares 3.3.14 from the 0.1 build chroot, run in Xvfb with the
new branding -- not mockups. Test-only sequence differences, stated
plainly: disk checks and the partition step were removed for the page
walk (the chroot has no disks, and host disks are never bound into a
test), the install step ran a sleep job so the slideshow could be
photographed, and partitions were shot separately with no disk
present. So partition bars/choices are NOT proven here; the shipped
sequence, modules and partitioning config are unchanged.
