#!/usr/bin/env bash
# collect-hw-logs.sh -- anonymised hardware diagnostics for a Markhor OS
# hardware report (see docs/HARDWARE-TESTING.md).
#
# What it does: runs read-only diagnostic commands, redacts hostname,
# username, home path, MAC addresses, IP addresses, UUIDs and serial
# numbers, and writes a plain-text report plus a .tar.gz of it into your
# home directory (or a directory you pass as $1).
#
# What it never does: send anything over the network, ask for sudo, or
# change any system state. Review the report yourself before attaching
# it to a public issue -- redaction is best-effort, not a guarantee.
#
# Licence: GPL-3.0-or-later, like the rest of Markhor OS. No warranty.
set -u

usage() {
    printf 'Usage: %s [output-directory]\n' "$0"
    printf 'Writes markhor-hw-report-<date>.txt and .tar.gz (default: home).\n'
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
esac

OUT_DIR="${1:-$HOME}"
if [ ! -d "$OUT_DIR" ] || [ ! -w "$OUT_DIR" ]; then
    printf 'error: output directory %s is not a writable directory\n' "$OUT_DIR" >&2
    exit 1
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
NAME="markhor-hw-report-$STAMP"
STAGE="$(mktemp -d)" || exit 1
# Guarded cleanup: only ever the mktemp directory this script created.
trap 'case "$STAGE" in /tmp/*|"${TMPDIR:-/tmp}"/*) rm -rf -- "$STAGE" ;; esac' EXIT
REPORT="$STAGE/$NAME.txt"
: > "$REPORT"

HOST_NAME="$(hostname 2>/dev/null || printf 'unknown-host')"
USER_NAME="${USER:-$(id -un 2>/dev/null || printf 'unknown-user')}"

# Escape a literal string for use inside a sed expression.
sed_escape() {
    printf '%s' "$1" | sed 's/[][\.*^$/]/\\&/g'
}
HOST_RE="$(sed_escape "$HOST_NAME")"
USER_RE="$(sed_escape "$USER_NAME")"
HOME_RE="$(sed_escape "$HOME")"

# Redact identifiers from stdin. Order matters: structured patterns
# (MAC/IP/UUID/serial lines) first, then literal hostname/user/home.
redact() {
    sed -E \
        -e 's/([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}/[mac-redacted]/g' \
        -e 's/\b([0-9]{1,3}\.){3}[0-9]{1,3}\b/[ip-redacted]/g' \
        -e 's/([0-9A-Fa-f]{1,4}:){3,}[0-9A-Fa-f]{1,4}/[ipv6-redacted]/g' \
        -e 's/[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}/[uuid-redacted]/g' \
        -e 's/^([^:]*([Ss]erial|[Uu]uid|UUID|WWN|wwn)[^:]*:).*/\1 [redacted]/' \
        -e 's/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/[email-redacted]/g' \
        -e "s|$HOME_RE|[home]|g" \
        -e 's|/home/[^/[:space:]]+|/home/[user]|g' \
        -e 's|/media/[^/[:space:]]+|/media/[user]|g' \
        -e "s/\\b$HOST_RE\\b/[hostname]/g" \
        -e "s/\\b$USER_RE\\b/[user]/g"
}

SECTIONS=""
section() {
    # section <title> <command...> -- appends redacted output, or a note.
    title="$1"; shift
    SECTIONS="$SECTIONS
  - $title"
    {
        printf '\n===== %s =====\n' "$title"
        printf '$ %s\n' "$*"
        if command -v "$1" >/dev/null 2>&1; then
            # A hung diagnostic (fwupd/Vulkan under a sick driver) must
            # not hang the whole report: cap each section at 30s.
            if command -v timeout >/dev/null 2>&1; then
                timeout 30 "$@" 2>&1 | redact
            else
                "$@" 2>&1 | redact
            fi
        else
            printf '(not available: %s)\n' "$1"
        fi
    } >> "$REPORT"
}

note() {
    SECTIONS="$SECTIONS
  - $1"
    printf '\n===== %s =====\n' "$1" >> "$REPORT"
}

{
    printf 'Markhor OS hardware report diagnostics\n'
    printf 'Collected: %s\n' "$(date -Is 2>/dev/null || date)"
    printf 'Redacted: hostname, username, home path, MAC/IP addresses,\n'
    printf 'UUIDs and serial numbers (best effort -- review before sharing).\n'
    printf 'Nothing was sent over the network by the collection script.\n'
} >> "$REPORT"

section "OS release" cat /etc/os-release
section "Kernel" uname -a
section "Kernel command line" cat /proc/cmdline
section "Uptime and load" uptime
section "Memory" free -h

note "Machine (make/model only, no serials)"
{
    for f in sys_vendor product_name product_version board_vendor board_name bios_vendor bios_version; do
        p="/sys/devices/virtual/dmi/id/$f"
        if [ -r "$p" ]; then
            printf '%s: %s\n' "$f" "$(cat "$p" 2>/dev/null)"
        fi
    done
    if [ -d /sys/firmware/efi ]; then
        printf 'firmware: UEFI\n'
    else
        printf 'firmware: BIOS/legacy (no EFI runtime directory)\n'
    fi
    grep -m1 'model name' /proc/cpuinfo 2>/dev/null || true
    printf 'logical CPUs: %s\n' "$(nproc 2>/dev/null || printf '?')"
} 2>&1 | redact >> "$REPORT"

section "Secure Boot state" mokutil --sb-state

# Prefer inxi's own anonymised mode; fall back to fastfetch, then to the
# individual tools below (which always run -- they are the reliable part).
if command -v inxi >/dev/null 2>&1; then
    section "inxi (anonymised)" inxi -Fxxxz
elif command -v fastfetch >/dev/null 2>&1; then
    section "fastfetch" fastfetch --pipe true
fi

section "PCI devices" lspci -nn
section "USB devices" lsusb
section "Block devices (no serials/UUIDs)" \
    lsblk -o NAME,SIZE,TYPE,ROTA,TRAN,MODEL
section "Filesystems" df -h -x tmpfs -x devtmpfs

note "Network interfaces (state only, no MAC/IP addresses)"
{
    for d in /sys/class/net/*; do
        [ -e "$d" ] || continue
        name="$(basename "$d")"
        [ "$name" = "lo" ] && continue
        state="$(cat "$d/operstate" 2>/dev/null || printf '?')"
        carrier="$(cat "$d/carrier" 2>/dev/null || printf '?')"
        speed="$(cat "$d/speed" 2>/dev/null || printf '?')"
        driver="?"
        if [ -e "$d/device/driver" ]; then
            driver="$(basename "$(readlink "$d/device/driver")")"
        fi
        kind="wired/other"
        [ -d "$d/wireless" ] && kind="wireless"
        printf '%s: %s, operstate=%s carrier=%s speed=%s driver=%s\n' \
            "$name" "$kind" "$state" "$carrier" "$speed" "$driver"
    done
} 2>&1 | redact >> "$REPORT"

section "NetworkManager device states" \
    nmcli -t -f DEVICE,TYPE,STATE device status
# Connection types/counts only -- names could identify a VPN
# provider or employer, so they are never collected.
section "NetworkManager connection types (counts, no names)" \
    sh -c "nmcli -t -f TYPE connection show 2>/dev/null | sort | uniq -c"
section "Firewall state (firewalld)" firewall-cmd --state
section "Firewall default zone (firewalld)" firewall-cmd --list-all
section "DNS resolver status (systemd-resolved, IPs redacted)" \
    resolvectl status
section "Radio kill switches" rfkill list
section "Bluetooth controller" bluetoothctl show

note "Display connectors"
{
    for d in /sys/class/drm/card*-*; do
        [ -e "$d/status" ] || continue
        printf '%s: %s, first mode: %s\n' "$(basename "$d")" \
            "$(cat "$d/status" 2>/dev/null)" \
            "$(head -n1 "$d/modes" 2>/dev/null)"
    done
} 2>&1 | redact >> "$REPORT"
section "X11 display" xrandr --query
section "GPU renderer" glxinfo -B
section "VA-API drivers" vainfo
section "Vulkan summary" vulkaninfo --summary

section "Audio sinks" pactl list short sinks
section "Audio sources" pactl list short sources
section "WirePlumber status" wpctl status

note "Battery and power supplies (no serials)"
{
    found=0
    for d in /sys/class/power_supply/*; do
        [ -e "$d" ] || continue
        found=1
        printf '%s:' "$(basename "$d")"
        for f in type status capacity model_name manufacturer technology; do
            if [ -r "$d/$f" ]; then
                printf ' %s=%s' "$f" "$(cat "$d/$f" 2>/dev/null)"
            fi
        done
        printf '\n'
    done
    [ "$found" -eq 0 ] && printf '(no power supplies reported)\n'
} 2>&1 | redact >> "$REPORT"

section "Firmware devices (fwupd)" fwupdmgr get-devices
section "Missing firmware/driver suggestions (isenkram, local only)" \
    isenkram-lookup
section "Installed firmware packages" \
    sh -c "dpkg-query -W -f='\${Package} \${Version}\n' 'firmware-*' '*-microcode' bluez-firmware atmel-firmware 2>/dev/null"
section "Loaded kernel modules" lsmod
section "Power profile" powerprofilesctl get
section "Thunderbolt devices" boltctl list
section "Printers" lpstat -t
section "Failed systemd units" systemctl --failed --no-pager

note "Kernel errors and warnings (dmesg, last 200 lines)"
{
    if dmesg --level=err,warn >/dev/null 2>&1; then
        dmesg --level=err,warn 2>/dev/null | tail -n 200
    else
        printf '(dmesg not readable without privileges; not using sudo)\n'
    fi
} 2>&1 | redact >> "$REPORT"

section "Journal warnings and worse, this boot (last 200)" \
    journalctl -b -p warning --no-pager -n 200

cp -- "$REPORT" "$OUT_DIR/$NAME.txt"
if command -v tar >/dev/null 2>&1; then
    tar -czf "$OUT_DIR/$NAME.tar.gz" -C "$STAGE" "$NAME.txt"
fi

printf 'Collected:%s\n' "$SECTIONS"
printf '\nReport written to:\n  %s/%s.txt\n' "$OUT_DIR" "$NAME"
if [ -f "$OUT_DIR/$NAME.tar.gz" ]; then
    printf '  %s/%s.tar.gz\n' "$OUT_DIR" "$NAME"
fi
printf '\nNothing was sent over the network. Open the .txt, check it\n'
printf 'yourself for anything you do not want public, then attach it\n'
printf 'to your hardware report if you are happy with it.\n'
