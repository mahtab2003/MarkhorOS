# Networking, VPN and firewall on Markhor OS

How the network stack is put together, what the defaults are, and
how to change them. Markhor Settings (Network page) covers Wi-Fi
joining, saved connections, VPN connect/disconnect, hotspot and
proxy. The pieces below are the operating-system side underneath
it; where Settings has no page yet, the named app is the GUI.

## Firewall: on, default-drop, with a GUI

The firewall is **firewalld** (on the kernel nftables backend),
enabled at boot. The default zone is `public` with target DROP:
unsolicited incoming traffic is dropped, outgoing is unrestricted,
replies to connections you started are accepted, loopback works,
and ping replies work. The only open incoming services are mDNS
(UDP 5353, Avahi discovery of driverless printers and local
services — link-local multicast) and dhcpv6-client (UDP 546, only
relevant while an IPv6 DHCPv6 client runs). There is no SSH server
in the image and no SSH port open; CUPS listens on localhost only.

To deliberately share a service you installed (a game server, a
file share, SSH you installed yourself):

- GUI: open the **Firewall** app (`firewall-config`), switch the
  configuration dropdown from Runtime to **Permanent**, tick the
  service (or add a port under Ports), then Options → Reload
  Firewalld. Changing firewall rules asks for your password
  (polkit) — that is expected.
- CLI equivalent (same D-Bus backend the GUI uses):
  `sudo firewall-cmd --permanent --add-service=ssh` then
  `sudo firewall-cmd --reload`. Check state any time with
  `firewall-cmd --state` and `firewall-cmd --list-all`.

Permanent rules live in `/etc/firewalld/` and survive reboot.
Runtime-only changes vanish at reboot — that is the safe way to
try something.

Do not install/run ufw or `nftables.service` alongside firewalld.
Two firewall managers flushing each other's rules is how a firewall
silently ends up off; `nftables.service` is masked in the image for
exactly that reason. If you prefer hand-written nftables, unmask
it, disable firewalld, and own the whole ruleset yourself.

Personal Hotspot note: this machine does not forward other
devices' traffic by default, so hotspot clients can join but get
no internet until you enable forwarding + masquerade for the
hotspot connection's zone in the Firewall app. (Untested on real
Wi-Fi hardware so far — see the hardware testing guide.)

## VPN: WireGuard, OpenVPN, OpenConnect

Preinstalled: WireGuard (native to NetworkManager, plus
`wg`/`wg-quick`), OpenVPN and OpenConnect (Cisco AnyConnect /
GlobalProtect-style) NetworkManager plugins with their editors.

Import a provider config:

- GUI: open **Advanced Network Configuration**
  (`nm-connection-editor`), + → Import a saved VPN configuration,
  pick the `.ovpn` / `.conf` (WireGuard) file.
- CLI: `nmcli connection import type openvpn file provider.ovpn`
  or `nmcli connection import type wireguard file provider.conf`.

Then connect/disconnect from Markhor Settings → Network → VPN, or
the network menu. Markhor Settings lists and toggles VPNs but has
no import button yet — that is a desktop gap, the editor above is
the import path until Settings grows one.

Secrets: when the editor/nm-applet asks for a VPN password and you
choose "store for this user", the password goes into your login
keyring (gnome-keyring, inspectable with `secret-tool`), not a
plaintext file. Connection definitions live in
`/etc/NetworkManager/system-connections/` as root-only (0600)
files; a WireGuard private key imported system-wide is in that
root-only file unless you set the key to agent-owned
(`wireguard.private-key-flags 1`) and store it in the keyring.

Not preinstalled, on purpose: PPTP (MS-CHAPv2/MPPE cryptography is
broken) and Cisco IPsec/vpnc (IKEv1 aggressive mode, weak). L2TP/
IPsec and IKEv2 (strongSwan) are also not preinstalled. All are
one `sudo apt install network-manager-pptp` (etc.) away if a
legacy network forces your hand — with eyes open about PPTP/vpnc.

## DNS: encrypted when possible

NetworkManager hands DNS to systemd-resolved. Default is
**opportunistic DNS-over-TLS**: queries are encrypted when the
network's DNS server supports it and fall back to plain DNS when
it does not, so DHCP-only resolvers and captive portals keep
working. That protects against passive observers; it is not a
guarantee, and a hostile network can force the fallback.

For strict, fail-closed DNS-over-TLS on one connection, give it a
DoT-capable DNS server and set:

    nmcli connection modify <name> ipv4.dns <server> connection.dns-over-tls yes

Check what is actually happening with `resolvectl status`.
There is deliberately no third-party fallback DNS: a network that
provides no DNS fails visibly instead of silently asking someone
else. mDNS (`.local` names, printers) is Avahi's job; LLMNR is
off.

## Wi-Fi privacy defaults

- Scanning uses a randomised MAC address (NetworkManager default).
- Each saved Wi-Fi network sees a **stable randomised MAC** — the
  same fake address every time you rejoin that network, different
  on other networks (like iOS/Android private addresses). Captive
  portals and MAC allow-lists keep working; networks cannot
  correlate you by hardware MAC. Opt out per network with
  `nmcli connection modify <name> wifi.cloned-mac-address preserve`.
- Ethernet keeps the hardware MAC (wired networks are usually
  managed/allow-listed).
- NetworkManager connectivity checking (phoning a vendor server on
  every join to detect captive portals) is off for privacy.
  Firefox's own captive-portal detection still works; on a portal
  network, opening any plain-http page in the browser reaches the
  login page.

## What is not proven yet

No real Wi-Fi, VPN server, or captive portal has run this image
yet — the stack above is QEMU-proven (virtual Ethernet, fixture
VPN imports, firewall rules) and the hardware test kit is the
gate. See `/usr/share/markhor-os/` companions and the Markhor OS
hardware-testing guide.
