# Security — Markhor OS defaults and known limits

Sane desktop defaults, not a hardened server and not an audited
system. This page describes the development tree after 0.1.2;
where 0.1.2 differs, it says so.

## Defaults

- **Firewall on, default-deny incoming.** firewalld on its nftables
  backend, public zone: outgoing unrestricted, replies accepted,
  incoming exceptions only loopback, ICMP/ICMPv6, mDNS (UDP 5353,
  link-local printer discovery) and dhcpv6-client. No TCP port is
  opened by default; CUPS listens on localhost only. The Firewall
  app (firewall-config) edits permanent rules, polkit-gated.
  Markhor Settings has no firewall page yet (desktop gap).
- **Automatic security updates.** unattended-upgrades installs the
  Debian **security** suite only, daily list refresh, never an
  automatic reboot. Feature updates wait for you.
- **AppArmor enforcing** with Debian's shipped profiles.
- **No SSH server** (client only), **no telemetry**, no accounts,
  no phoning home. Network defaults are Debian repositories,
  NetworkManager, time sync and Avahi discovery.
- **Secure Boot:** the ISO and installed system boot through
  Debian's signed shim/GRUB/kernel chain, no key enrolment on a
  stock system (QEMU-proven both architectures; real firmware
  unproven). Unsigned kernel modules are refused under lockdown —
  that is why proprietary NVIDIA/Broadcom DKMS drivers are not
  shipped; the MOK-enrolment path is documented in the drivers doc.
- **Disk encryption:** the installer offers LUKS2 root + swap with
  unencrypted ESP and /boot (like Debian's guided layout), Argon2id
  passphrase, no keyfile. Lose the passphrase and the data is gone;
  there is no reset. Windows dual-boot and install-alongside are
  unproven; manual dual-boot is QEMU-proven on amd64.
- **DNS:** systemd-resolved with opportunistic DNS-over-TLS and
  DNSSEC allow-downgrade, LLMNR off. Opportunistic means it falls
  back to plain DNS when a network requires it (captive portals);
  strict DoT is per-connection opt-in. Wi-Fi MAC randomisation is
  stable-per-network; NetworkManager connectivity checking is off.
- **VPN:** WireGuard native, OpenVPN and OpenConnect plugins.
  PPTP/vpnc are deliberately not shipped (broken/weak crypto).
- **Packages:** Debian repositories only, verified against Debian's
  archive keyring. The signed Markhor desktop repository is
  designed and its production public keyring + pinning are wired
  into the development builders, but **the repository is not live**
  and no Markhor source is configured — the desktop still updates
  by manual .deb. The 0.1.2 ISOs predate the keyring.
- **Live session:** user `markhor` / password `markhor` with
  passwordless sudo, live only and documented on the ISO. An
  installed system has only the user you create, with a password
  and normal sudo. Root is locked; sudo is the way in.
- **Firmware:** non-free firmware/microcode ships by default so
  Wi-Fi/GPU work, and is removable (see drivers doc). It is
  redistributable vendor code, not free software.

## Known limits, plainly

- **Real hardware is untested.** 0.1.2 was published after the
  owner overrode the hardware gate; an override is not proof.
  Firmware quirks, Wi-Fi, GPU, suspend and Secure Boot on real
  machines are unproven until hardware reports come in.
- Young hobby system, AI-assisted code, no warranty, no liability,
  no security audit. Do not run it as a server or for high-risk
  work on the strength of this page.
- X11 session: any local app can read other windows' input/display
  in ways Wayland would prevent. That is the desktop's chosen
  architecture, stated here so it is a known trade-off.
- Camera/microphone access is not sandboxed per-app.
- The login greeter is LightDM's GTK greeter, not Markhor's own.
- Backups are your job: Déjà Dup and Timeshift ship in the
  development tree (see backup-and-snapshots.md), but nothing is
  backed up until you configure and test a restore.
