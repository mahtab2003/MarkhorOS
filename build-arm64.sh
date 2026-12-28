#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Markhor OS arm64 ISO builder: same content as build.sh (amd64),
# cross-built on an x86_64 host. debootstrap --foreign + qemu-user
# binfmt inside a private mount namespace; every chroot command runs
# emulated, so stages are stamped in work-arm64/ and a re-run resumes.
# arm64 is UEFI-only. No BIOS equivalent exists or is needed.
# UEFI Secure Boot: Debian's signed chain from the rootfs itself --
# shim-signed (Microsoft-signed, BOOTAA64.EFI) -> grub-efi-arm64-signed
# (grubaa64.efi) -> Debian's signed kernel. No custom keys, no MOK
# enrollment for the stock path. (The old unsigned GRUB standalone
# BOOTAA64.EFI is gone.)
#
#   MARKHOR_DEB=/path/to/markhor_X.Y.Z_arm64.deb ./build-arm64.sh
# Host tools: debootstrap, xorriso, mksquashfs, mtools, qemu-aarch64-static.
# Sandbox: MARKHOR_CHOWN_SHIM_SO=/path/to/aarch64-shim.so (see
# tools/chown-shim.c) when the build fs refuses chown();
# MARKHOR_APT_RELAY=1 when the egress proxy refuses APT's client.
set -euo pipefail
umask 022
REPO="$(cd "$(dirname "$0")" && pwd)"
WORK="$REPO/work-arm64"
CHROOT="$WORK/chroot"
ISOTREE="$WORK/iso"
OUT="$REPO/out"
OS_VERSION="${OS_VERSION:-0.1.2}"
ARCH=arm64
MIRROR="${MIRROR:-https://deb.debian.org/debian}"
SECURITY_MIRROR="${SECURITY_MIRROR:-https://deb.debian.org/debian-security}"
COMPONENTS="main,contrib,non-free,non-free-firmware"
KEYRING="${KEYRING:-/usr/share/keyrings/debian-archive-keyring.gpg}"
QEMU_STATIC="${QEMU_STATIC:-$(command -v qemu-aarch64-static || true)}"
die() { echo "build-arm64.sh: $*" >&2; exit 1; }
log() { echo "== $(date -u +%H:%M:%SZ) $*"; }
guarded_remove() {
    local target="$1"
    [ -n "$target" ] || die "refusing empty path"
    case "$target" in "$REPO"/work-arm64|"$REPO"/work-arm64/*) ;;
        *) die "refusing '$target': outside $REPO/work-arm64" ;; esac
    [ "$target" != "/" ] && [ "$target" != "$HOME" ] || die "refusing home/root"
    if [ -e "$target" ]; then echo "removing $target"; rm -rf --one-file-system -- "$target"; fi
}
[ "$(id -u)" = 0 ] || die "must run as root"
for t in debootstrap curl unshare xorriso mksquashfs mcopy mkfs.vfat; do
    command -v "$t" >/dev/null || die "host tool missing: $t"
done
[ -n "$QEMU_STATIC" ] && [ -x "$QEMU_STATIC" ] || die "qemu-aarch64-static missing"
[ -f "$KEYRING" ] || die "Debian keyring missing: $KEYRING"
RELEASE="$(curl -fsSL "$MIRROR/dists/stable/Release")"
SUITE="$(echo "$RELEASE" | awk '/^Codename:/{print $2}')"
DEBIAN_VERSION="$(echo "$RELEASE" | awk '/^Version:/{print $2}')"
[ -n "$SUITE" ] || die "could not read stable codename"
log "Debian stable: $SUITE ($DEBIAN_VERSION) arch=$ARCH"
if [ -z "${MARKHOR_DEB:-}" ]; then
    MARKHOR_DEB="$(ls -1 "$REPO"/input/markhor_*_arm64.deb 2>/dev/null | sort -V | tail -1 || true)"
fi
[ -n "${MARKHOR_DEB:-}" ] && [ -f "$MARKHOR_DEB" ] || die "no arm64 Markhor .deb"
[ "$(dpkg-deb -f "$MARKHOR_DEB" Architecture)" = arm64 ] || die ".deb is not arm64"
MARKHOR_VERSION="$(dpkg-deb -f "$MARKHOR_DEB" Version)"
log "Markhor desktop: $MARKHOR_DEB (version $MARKHOR_VERSION)"
mkdir -p "$WORK" "$OUT" "$WORK/apt-cache/partial" "$WORK/debootstrap-cache"

# setuid /usr/bin/mount cannot exec after namespace mounts in some
# sandboxes (Exec format error); a plain copy works.
cp /usr/bin/mount "$WORK/mount" && chmod 755 "$WORK/mount"
# --- run a command inside the arm64 chroot (private mount ns) ---
# binfmt registration lives only inside the namespace; the F flag
# pins the interpreter so it survives the chroot.
cat > "$WORK/ns-run.sh" <<'EOS'
#!/bin/bash
set -e
unset LD_PRELOAD LD_LIBRARY_PATH
CHROOT="$1"; QEMU="$2"; shift 2
"$WORKDIR/mount" -t binfmt_misc binfmt_misc /proc/sys/fs/binfmt_misc 2>/dev/null || true
if [ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]; then
  printf ":qemu-aarch64:M::\\\\x7fELF\\\\x02\\\\x01\\\\x01\\\\x00\\\\x00\\\\x00\\\\x00\\\\x00\\\\x00\\\\x00\\\\x00\\\\x00\\\\x02\\\\x00\\\\xb7\\\\x00:\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\x00\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xff\\\\xfe\\\\xff\\\\xff\\\\xff:%s:OPF\n" "$QEMU" > /proc/sys/fs/binfmt_misc/register
fi
"$WORKDIR/mount" -t proc proc "$CHROOT/proc" 2>/dev/null || true
"$WORKDIR/mount" -t sysfs sys "$CHROOT/sys" 2>/dev/null || "$WORKDIR/mount" --rbind /sys "$CHROOT/sys" 2>/dev/null || true
if ! "$WORKDIR/mount" --bind /dev "$CHROOT/dev" 2>/dev/null; then
  "$WORKDIR/mount" -t tmpfs tmpfs "$CHROOT/dev"
  mkdir -p "$CHROOT/dev/pts" "$CHROOT/dev/shm"
  for d in null zero full random urandom tty console; do
    touch "$CHROOT/dev/$d"; "$WORKDIR/mount" --bind "/dev/$d" "$CHROOT/dev/$d" || true
  done
  ln -sf pts/ptmx "$CHROOT/dev/ptmx"; ln -sf /proc/self/fd "$CHROOT/dev/fd"
fi
"$WORKDIR/mount" -t devpts devpts "$CHROOT/dev/pts" -o ptmxmode=666 2>/dev/null || true
"$WORKDIR/mount" -t tmpfs tmpfs "$CHROOT/run" 2>/dev/null || true
mkdir -p "$CHROOT/var/cache/apt/archives"
[ -f "$WORKDIR/.stamp-bootstrap" ] && "$WORKDIR/mount" --bind "$WORKDIR/apt-cache" "$CHROOT/var/cache/apt/archives" 2>/dev/null || true
cp -L /etc/resolv.conf "$CHROOT/etc/resolv.conf" 2>/dev/null || true
exec env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  HOME=/root TERM=dumb DEBIAN_FRONTEND=noninteractive \
  DEBCONF_NONINTERACTIVE_SEEN=true LANG=C.UTF-8 \
  http_proxy="${http_proxy:-}" https_proxy="${https_proxy:-}" \
  HTTP_PROXY="${HTTP_PROXY:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" \
  no_proxy="${no_proxy:-}" \
  LD_PRELOAD="${MARKHOR_LD_PRELOAD:-}" MARKHOR_CHOWN_LOG="${MARKHOR_CHOWN_LOG:-}" \
  chroot "$CHROOT" /bin/bash -euo pipefail -c "$1"
EOS
chmod +x "$WORK/ns-run.sh"
in_chroot() {
    WORKDIR="$WORK" unshare -mpf --mount-proc "$WORK/ns-run.sh" "$CHROOT" "$QEMU_STATIC" "$1"
}
# chown shim (sandbox): arm64 .so inside the chroot, records ownership
SHIM_IN=/usr/local/lib/markhor-chown-shim.so
if [ -n "${MARKHOR_CHOWN_SHIM_SO:-}" ]; then
    log "chown shim ON: $MARKHOR_CHOWN_SHIM_SO"
    mkdir -p "$CHROOT/usr/local/lib" "$CHROOT/var/tmp"
    cp "$MARKHOR_CHOWN_SHIM_SO" "$CHROOT$SHIM_IN"; chmod 755 "$CHROOT$SHIM_IN"
    export MARKHOR_LD_PRELOAD="$SHIM_IN" MARKHOR_CHOWN_LOG=/var/tmp/markhor-chown.log
fi
BUILD_MIRROR="$MIRROR"; BUILD_SECURITY="$SECURITY_MIRROR"
if [ "${MARKHOR_APT_RELAY:-}" = 1 ]; then
    log "apt relay ON"
    python3 "$REPO/tools/apt-relay.py" 3142 &
    RELAY_PID=$!
    trap 'kill $RELAY_PID 2>/dev/null || true' EXIT
    sleep 1
    BUILD_MIRROR="http://127.0.0.1:3142/debian"
    BUILD_SECURITY="http://127.0.0.1:3142/debian-security"
fi
write_sources() {
    cat > "$CHROOT/etc/apt/sources.list.d/debian.sources" <<EOF2
Types: deb
URIs: $1
Suites: $SUITE $SUITE-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: $2
Suites: $SUITE-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF2
}
# ================= stage 1: debootstrap foreign + second stage =========
if [ ! -f "$WORK/.stamp-bootstrap" ]; then
    if [ ! -x "$CHROOT/debootstrap/debootstrap" ]; then
    log "debootstrap --foreign $SUITE arm64"
    debootstrap --foreign --arch="$ARCH" --components="$COMPONENTS" \
        --keyring="$KEYRING" --cache-dir="$WORK/debootstrap-cache" \
        --variant=minbase --include=ca-certificates \
        "$SUITE" "$CHROOT" "$MIRROR"
    else
    log "debootstrap foreign stage already present, resuming second stage"
    fi
    if [ -n "${MARKHOR_CHOWN_SHIM_SO:-}" ]; then
        mkdir -p "$CHROOT/usr/local/lib" "$CHROOT/var/tmp"
        cp "$MARKHOR_CHOWN_SHIM_SO" "$CHROOT$SHIM_IN"; chmod 755 "$CHROOT$SHIM_IN"
    fi
    log "second stage (emulated)"
    in_chroot '/debootstrap/debootstrap --second-stage || dpkg --configure -a'
    in_chroot 'dpkg --configure -a; echo second-stage-ok'
    touch "$WORK/.stamp-bootstrap"
fi
write_sources "$BUILD_MIRROR" "$BUILD_SECURITY"
rm -f "$CHROOT/etc/apt/sources.list"
if [ -n "${MARKHOR_CHOWN_SHIM_SO:-}" ]; then
    echo 'APT::Sandbox::User "root";' > "$CHROOT/etc/apt/apt.conf.d/99markhor-build"
fi
printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"
chmod +x "$CHROOT/usr/sbin/policy-rc.d"
mkdir -p "$CHROOT/etc/dpkg/dpkg.cfg.d"
cat > "$CHROOT/etc/dpkg/dpkg.cfg.d/markhor-os" <<'EOF'
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en/*
path-include=/usr/share/locale/en_US/*
path-include=/usr/share/locale/en_GB/*
path-include=/usr/share/locale/ur/*
path-include=/usr/share/locale/ar/*
path-include=/usr/share/locale/locale.alias
EOF
# eatmydata + unsafe-io: build-time only speed, removed before squash
cat > "$CHROOT/etc/dpkg/dpkg.cfg.d/markhor-build-speed" <<'EOF'
force-unsafe-io
EOF
# ================= stage 2: packages ==================================
PKG_HASH="$(sha256sum "$REPO/config/packages-arm64.txt" | cut -d' ' -f1)"
if [ "$(cat "$WORK/.stamp-packages" 2>/dev/null)" != "$PKG_HASH" ]; then
    log "installing packages (emulated, long)"
    grep -vE '^\s*(#|$)' "$REPO/config/packages-arm64.txt" > "$CHROOT/tmp/packages.txt"
    in_chroot '
        apt-get -o Acquire::Retries=5 update
        apt-get install -y eatmydata
    '
    # preload eatmydata alongside the shim for the big install
    EATMYDATA="$(ls "$CHROOT"/usr/lib/aarch64-linux-gnu/libeatmydata.so 2>/dev/null || true)"
    [ -n "$EATMYDATA" ] && export MARKHOR_LD_PRELOAD="${MARKHOR_LD_PRELOAD:+$MARKHOR_LD_PRELOAD:}/usr/lib/aarch64-linux-gnu/libeatmydata.so"
    in_chroot '
        apt-get install -y -o Acquire::Retries=5 \
            -o Dpkg::Options::=--force-confnew \
            -o Dpkg::Options::=--no-triggers \
            $(cat /tmp/packages.txt)
        apt-get upgrade -y -o Acquire::Retries=5 \
            -o Dpkg::Options::=--force-confnew \
            -o Dpkg::Options::=--no-triggers
        dpkg --triggers-only -a || true
        dpkg --configure -a
    '
    echo "$PKG_HASH" > "$WORK/.stamp-packages"
fi
# ================= stage 3: Markhor .deb ==============================
INSTALLED="$(in_chroot 'dpkg-query -W -f="\${Version}" markhor 2>/dev/null || true' | tail -1)"
if [ "$INSTALLED" != "$MARKHOR_VERSION" ]; then
    log "installing Markhor desktop $MARKHOR_VERSION (was: ${INSTALLED:-none})"
    cp "$MARKHOR_DEB" "$CHROOT/tmp/markhor.deb"
    in_chroot 'apt-get install -y --no-install-recommends /tmp/markhor.deb && rm -f /tmp/markhor.deb'
fi
# ================= stage 4: configure (mirrors build.sh) ==============
log "configuring system"
# Stage 5: the firewalld zone file must be well-formed XML (a
# double hyphen inside an XML comment once made firewalld start in
# FAILED state with the stock zone; docs/TESTING.md stage 5).
python3 -c "import xml.etree.ElementTree as ET; ET.parse('$REPO/config/overlay/etc/firewalld/zones/public.xml')" \
    || die "config/overlay/etc/firewalld/zones/public.xml is not well-formed XML"
cp -a "$REPO/config/overlay/." "$CHROOT/"
( cd "$REPO/config/overlay" && find . -type d -print ) | while read -r d; do chmod 755 "$CHROOT/$d"; done
chmod 755 "$CHROOT/usr/share/markhor-os" 2>/dev/null || true
# Overlay files must be world-readable: the build workspace can hand
# them over 0660, and daemons that drop privileges (systemd-resolved
# reading its drop-in) then silently ignore our config (stage 5).
( cd "$REPO/config/overlay" && find . -type f -print ) | while read -r f; do
    chmod a+r "$CHROOT/$f"
done
for d in etc usr usr/lib usr/share usr/bin usr/sbin var var/lib var/cache var/log home opt srv mnt media boot; do
    [ -d "$CHROOT/$d" ] && chmod 755 "$CHROOT/$d"
done
chmod 1777 "$CHROOT/tmp" 2>/dev/null || true
find "$CHROOT/root" -mindepth 1 ! -name '.bashrc' ! -name '.profile' -exec rm -rf {} + 2>/dev/null || true
sed -i "s/@OS_VERSION@/$OS_VERSION/g; s/@DEBIAN_VERSION@/$DEBIAN_VERSION/g; s/@SUITE@/$SUITE/g" "$CHROOT/etc/os-release"
if [ -f "$CHROOT/usr/share/markhor/greeter/lightdm-gtk-greeter-markhor.conf" ]; then
    cp "$CHROOT/usr/share/markhor/greeter/lightdm-gtk-greeter-markhor.conf" "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf"
fi
if [ -f "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf" ]; then
    sed -i 's|^background = .*|background = /usr/share/markhor/wallpapers/markhor-highlands.png|; s|~language;||' "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf"
fi
for d in "$CHROOT"/usr/share/applications/display-*.desktop "$CHROOT"/usr/share/applications/*imagemagick*.desktop; do
    [ -f "$d" ] || continue
    grep -q '^NoDisplay=' "$d" || sed -i '/^\[Desktop Entry\]/a NoDisplay=true' "$d"
done
mkdir -p "$CHROOT/usr/share/markhor-os"
cp "$REPO/assets/markhor-circle-white-512.png" "$REPO/assets/markhor-circle-512.png" "$CHROOT/usr/share/markhor-os/"
cp "$CHROOT/usr/share/markhor/wallpapers/markhor-highlands.png" "$CHROOT/usr/share/markhor-os/grub-background.png"
cp "$REPO/assets/markhor-circle-white-256.png" "$CHROOT/usr/share/plymouth/themes/markhor/logo.png"
# Hardware-test log collector ships in the image (0.1.2; repo-only in
# 0.1.1): anonymised, see docs/HARDWARE-TESTING.md.
cp "$REPO/tools/collect-hw-logs.sh" "$CHROOT/usr/share/markhor-os/collect-hw-logs.sh"
chmod 755 "$CHROOT/usr/share/markhor-os/collect-hw-logs.sh"
python3 "$REPO/config/calamares/apply.py" "$CHROOT" "$OS_VERSION" "$MARKHOR_VERSION"
in_chroot '
    apt-get purge -y lxpolkit lxsession-data systemsettings evince mpv ristretto eatmydata >/dev/null 2>&1 || true
    # Stage 11: timeshift -> cron recommends a mail transport agent;
    # the pkg- exclusions alone did not stop apt reinstalling exim
    # (proven in the stage-11 build), so purge the MTA explicitly.
    # A desktop image does not run a mail daemon.
    apt-get purge -y exim4-daemon-light exim4-base exim4-config bsd-mailx >/dev/null 2>&1 || true
    apt-get autoremove --purge -y >/dev/null 2>&1 || true
    sed -i "s/^# *en_US.UTF-8/en_US.UTF-8/; s/^# *en_GB.UTF-8/en_GB.UTF-8/; s/^# *ur_PK UTF-8/ur_PK.UTF-8 UTF-8/; s/^ur_PK.UTF-8$/ur_PK.UTF-8 UTF-8/; s/^# *ar_EG.UTF-8/ar_EG.UTF-8/" /etc/locale.gen
    locale-gen
    update-locale LANG=en_US.UTF-8
    ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
    echo Etc/UTC > /etc/timezone
    # Stage 5 (mirrors build.sh): firewalld default-drop zone +
    # systemd-resolved for DNS-over-TLS; nftables.service masked so
    # its flush-ruleset unit can never wipe the firewalld table.
    systemctl enable lightdm NetworkManager bluetooth systemd-timesyncd \
        firewalld systemd-resolved apparmor \
        power-profiles-daemon upower autorandr \
        markhor-live-setup.service >/dev/null 2>&1 || true
    systemctl mask nftables.service >/dev/null 2>&1 || true
    rm -f /etc/nftables.conf
    systemctl disable cups-browsed nvmefc-boot-connections nvmf-autoconnect >/dev/null 2>&1 || true
    if ! grep -qE "^hosts:.*resolve" /etc/nsswitch.conf; then
        sed -i "s/^hosts:.*/hosts:          files mdns4_minimal [NOTFOUND=return] resolve [!UNAVAIL=return] dns/" \
            /etc/nsswitch.conf
    fi
    firewalld --check-config >/dev/null 2>&1 || echo WARNING: firewalld --check-config could not run here
    if [ -f /etc/apt/apt.conf.d/50unattended-upgrades ]; then
        grep -vF codename=\$\{distro_codename\}, /etc/apt/apt.conf.d/50unattended-upgrades \
            > /etc/apt/apt.conf.d/50unattended-upgrades.new
        mv /etc/apt/apt.conf.d/50unattended-upgrades.new /etc/apt/apt.conf.d/50unattended-upgrades
    fi
    systemctl set-default graphical.target >/dev/null 2>&1 || \
        ln -sf /usr/lib/systemd/system/graphical.target /etc/systemd/system/default.target
    systemctl --global enable pipewire pipewire-pulse wireplumber >/dev/null 2>&1 || true
    plymouth-set-default-theme markhor || true
    : > /etc/machine-id
    rm -f /var/lib/dbus/machine-id /var/lib/systemd/random-seed
    ln -sf /etc/machine-id /var/lib/dbus/machine-id
    passwd -l root >/dev/null
    update-initramfs -u -k all
    apt-get clean
    # Stage 10: ship the apt package lists in the image so the Store
    # Browse catalogue works on first run, before any network fetch
    # (0.1.2 PARTIAL: Browse empty until lists were fetched). Lists
    # go stale gracefully: apt/Store refresh them when online and
    # unattended-upgrades refreshes daily. If the build used the
    # sandbox apt relay, list filenames carry the relay address;
    # rename them to the shipped mirror names or apt would ignore
    # them as belonging to a different source.
    rm -rf /var/lib/apt/lists/partial /var/lib/apt/lists/lock
    for f in /var/lib/apt/lists/127.0.0.1:3142_debian-security_*; do
        [ -e "$f" ] && mv "$f" "/var/lib/apt/lists/deb.debian.org_debian-security_${f##*127.0.0.1:3142_debian-security_}"
    done
    for f in /var/lib/apt/lists/127.0.0.1:3142_debian_*; do
        [ -e "$f" ] && mv "$f" "/var/lib/apt/lists/deb.debian.org_debian_${f##*127.0.0.1:3142_debian_}"
    done
    rm -f /tmp/packages.txt
    rm -f /usr/sbin/policy-rc.d /etc/resolv.conf
'
# Stage 5: resolv.conf is the systemd-resolved stub symlink (mirrors build.sh)
rm -f "$CHROOT/etc/resolv.conf"
ln -sf /run/systemd/resolve/stub-resolv.conf "$CHROOT/etc/resolv.conf"
rm -f "$CHROOT/etc/dpkg/dpkg.cfg.d/markhor-build-speed"
write_sources "$MIRROR" "$SECURITY_MIRROR"
in_chroot 'dpkg-query -W -f="\${db:Status-Status}\t\${Package}\t\${Version}\n"' | grep '^installed' | cut -f2- | sort > "$WORK/filesystem.packages"
log "packages installed: $(wc -l < "$WORK/filesystem.packages")"
# ================= stage 5: squashfs ==================================
log "squashfs"
guarded_remove "$ISOTREE"
mkdir -p "$ISOTREE/live" "$ISOTREE/boot/grub" "$ISOTREE/EFI/BOOT"
find "$CHROOT/tmp" -mindepth 1 -delete 2>/dev/null || true
rm -f "$CHROOT/etc/apt/apt.conf.d/99markhor-build"
chmod 755 "$CHROOT"
SQUASH_OPTS=()
if [ -n "${MARKHOR_CHOWN_SHIM_SO:-}" ]; then
    cat "$CHROOT/var/tmp/markhor-chown.log" >> "$WORK/chown-chroot.log" 2>/dev/null || true
    rm -f "$CHROOT/var/tmp/markhor-chown.log" "$CHROOT$SHIM_IN"
    python3 "$REPO/tools/make-pseudo.py" "$CHROOT" /var/tmp/markhor-chown.log "$WORK/chown-chroot.log" > "$WORK/pseudo.txt"
    log "recorded ownership entries: $(wc -l < "$WORK/pseudo.txt")"
    SQUASH_OPTS=(-all-root -pseudo-override -pf "$WORK/pseudo.txt")
fi
# proc/sys/dev/run in the chroot are empty mount points outside the ns
mksquashfs "$CHROOT" "$ISOTREE/live/filesystem.squashfs" \
    -comp zstd -Xcompression-level ${SQUASH_LEVEL:-15} -b 1M -noappend -no-progress \
    "${SQUASH_OPTS[@]}"
cp "$WORK/filesystem.packages" "$ISOTREE/live/filesystem.packages"
KERNEL="$(ls -1 "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1)"
INITRD="$(ls -1 "$CHROOT"/boot/initrd.img-* | sort -V | tail -1)"
cp "$KERNEL" "$ISOTREE/live/vmlinuz"
cp "$INITRD" "$ISOTREE/live/initrd.img"
log "kernel: $(basename "$KERNEL")"
# ================= stage 6: arm64 UEFI ISO ============================
cp "$CHROOT/usr/share/markhor-os/grub-background.png" "$ISOTREE/boot/grub/background.png"
mkdir -p "$ISOTREE/boot/grub/fonts"
cp "$CHROOT/usr/share/grub/unicode.pf2" "$ISOTREE/boot/grub/fonts/" 2>/dev/null || true
sed "s/@OS_VERSION@/$OS_VERSION/g; s/@MARKHOR_VERSION@/$MARKHOR_VERSION/g" \
    "$REPO/config/grub.cfg" > "$ISOTREE/boot/grub/grub.cfg"
# --- UEFI Secure Boot chain: Debian's signed binaries, from the rootfs ---
# BOOTAA64.EFI = shim (Microsoft-signed via Debian shim-signed); shim
# loads grubaa64.efi (Debian-signed, grub-efi-arm64-signed) from the
# same directory; signed GRUB loads Debian's signed kernel.
# mmaa64.efi is MokManager for users who enrol their own keys; the
# stock path needs no enrollment. fbaa64.efi (fallback) is
# deliberately NOT shipped: on removable media it hijacks the boot
# and reset-loops (proven on amd64 in QEMU OVMF secboot testing,
# docs/TESTING.md).
mkdir -p "$ISOTREE/EFI/debian"
for f in "$CHROOT/usr/lib/shim/shimaa64.efi.signed" \
         "$CHROOT/usr/lib/shim/mmaa64.efi.signed" \
         "$CHROOT/usr/lib/shim/BOOTAA64.CSV" \
         "$CHROOT/usr/lib/grub/arm64-efi-signed/grubaa64.efi.signed"; do
    [ -f "$f" ] || die "signed EFI binary missing in rootfs: $f (shim-signed / grub-efi-arm64-signed in config/packages-arm64.txt)"
done
cp "$CHROOT/usr/lib/shim/shimaa64.efi.signed" "$ISOTREE/EFI/BOOT/BOOTAA64.EFI"
cp "$CHROOT/usr/lib/grub/arm64-efi-signed/grubaa64.efi.signed" "$ISOTREE/EFI/BOOT/grubaa64.efi"
cp "$CHROOT/usr/lib/shim/mmaa64.efi.signed" "$ISOTREE/EFI/BOOT/mmaa64.efi"
cp "$CHROOT/usr/lib/shim/BOOTAA64.CSV" "$ISOTREE/EFI/BOOT/BOOTAA64.CSV"
# Signed GRUB's prefix is /EFI/debian on the ESP; the stub there (and
# copies in EFI/BOOT and boot/grub) finds the ISO by label and loads
# the real menu.
cat > "$ISOTREE/EFI/debian/grub.cfg" <<'STUB'
search --no-floppy --set=root --label MARKHOR_OS
set prefix=($root)/boot/grub
configfile $prefix/grub.cfg
STUB
cp "$ISOTREE/EFI/debian/grub.cfg" "$ISOTREE/EFI/BOOT/grub.cfg"
# FAT ESP image for El Torito UEFI boot + appended GPT ESP partition.
ESP="$ISOTREE/boot/grub/efi.img"
dd if=/dev/zero of="$ESP" bs=1M count=16 status=none
mkfs.vfat -n MARKHOR_EFI "$ESP" >/dev/null
mmd -i "$ESP" ::/EFI ::/EFI/BOOT ::/EFI/debian ::/boot ::/boot/grub
for f in "$ISOTREE"/EFI/BOOT/*; do
    mcopy -i "$ESP" "$f" "::/EFI/BOOT/$(basename "$f")"
done
mcopy -i "$ESP" "$ISOTREE/EFI/debian/grub.cfg" ::/EFI/debian/grub.cfg
mcopy -i "$ESP" "$ISOTREE/EFI/BOOT/grub.cfg" ::/boot/grub/grub.cfg
cat > "$ISOTREE/README.txt" <<EOF
Markhor OS $OS_VERSION (arm64) -- a hobby project based on Debian $DEBIAN_VERSION ($SUITE),
with the Markhor desktop $MARKHOR_VERSION. Built $(date -u +%Y-%m-%d).

64-bit ARM, UEFI systems and virtual machines. This is NOT a Raspberry Pi
image and has not been tested on real ARM hardware or single-board computers.
Live user: markhor   Password: markhor   (sudo is passwordless in the live session only)
Install from the "Install Markhor OS" icon in the live session.

NO WARRANTY, NO LIABILITY. AI-assisted hobby software; errors are expected.
Back up anything you care about before installing. UEFI Secure Boot is
supported through Debian's signed shim, GRUB and kernel; no key
enrollment is needed on a stock system. If your firmware still refuses
the ISO, disabling Secure Boot remains a fallback.
EOF
ISO="$OUT/markhor-os-${OS_VERSION}-arm64.iso"
log "xorriso -> $ISO"
xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames \
    -volid "MARKHOR_OS" -appid "Markhor OS $OS_VERSION arm64" \
    -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot \
    -isohybrid-gpt-basdat -append_partition 2 0xef "$ESP" \
    -o "$ISO" "$ISOTREE" 2>"$WORK/xorriso.log" \
    || { cat "$WORK/xorriso.log"; die "xorriso failed"; }
( cd "$OUT" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )
cat > "$WORK/build-info-arm64.txt" <<EOF
Markhor OS $OS_VERSION arm64
Debian stable: $SUITE $DEBIAN_VERSION
Markhor desktop: $MARKHOR_VERSION ($(basename "$MARKHOR_DEB"))
Kernel: $(basename "$KERNEL")
Packages: $(wc -l < "$WORK/filesystem.packages")
Squashfs bytes: $(stat -c%s "$ISOTREE/live/filesystem.squashfs")
ISO bytes: $(stat -c%s "$ISO")
Built: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Pipeline: debootstrap --foreign arm64 + qemu-user binfmt + live-boot + squashfs(zstd) + xorriso El Torito UEFI (Debian signed shim/GRUB Secure Boot chain)
EOF
log "done"; cat "$WORK/build-info-arm64.txt"; cat "$ISO.sha256"
