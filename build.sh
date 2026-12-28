#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Markhor OS ISO builder.
#
# Pipeline: debootstrap (Debian stable, from scratch) + Debian's own
# live-boot/live-config + squashfs + xorriso (hybrid BIOS+UEFI).
# UEFI Secure Boot: Debian's signed chain from the rootfs itself --
# shim-signed (Microsoft-signed) -> grub-efi-amd64-signed -> Debian's
# signed kernel. No custom keys, no MOK enrollment for the stock path.
# (grub-mkrescue was dropped: it builds an unsigned EFI GRUB.)
# We do NOT remaster a Debian ISO, and we do not use live-build: the
# build host for the first ISO was Ubuntu 24.04, whose "live-build"
# is Ubuntu's old fork (3.0~a57-1ubuntu49), not Debian's live-build,
# and driving it at Debian stable is a known source of breakage.
# debootstrap + live-boot is the same machinery live-build wraps,
# with every step visible in this one script.
#
# The Markhor desktop is a single swappable input:
#   MARKHOR_DEB=/path/to/markhor_X.Y.Z_amd64.deb ./build.sh
# If MARKHOR_DEB is unset, input/markhor_*_amd64.deb (newest) is used.
#
# Must run as root (debootstrap/chroot/mount). Stages are stamped in
# work/, so a re-run resumes; `build.sh clean` removes work/ only,
# with guards that refuse anything outside this repository.
set -euo pipefail
umask 022  # the image must not inherit a sandbox umask

REPO="$(cd "$(dirname "$0")" && pwd)"
WORK="$REPO/work"
CHROOT="$WORK/chroot"
ISOTREE="$WORK/iso"
OUT="$REPO/out"
OS_VERSION="${OS_VERSION:-0.1.2}"
ARCH=amd64
MIRROR="${MIRROR:-https://deb.debian.org/debian}"
SECURITY_MIRROR="${SECURITY_MIRROR:-https://deb.debian.org/debian-security}"
COMPONENTS="main,contrib,non-free,non-free-firmware"
KEYRING="${KEYRING:-/usr/share/keyrings/debian-archive-keyring.gpg}"

die() { echo "build.sh: $*" >&2; exit 1; }
log() { echo "== $*"; }

# --- guarded cleanup: only ever explicit paths inside this repo ---
guarded_remove() {
    local target="$1"
    [ -n "$target" ] || die "refusing to remove empty path"
    case "$target" in
        "$REPO"/work|"$REPO"/work/*) ;;
        *) die "refusing to remove '$target': outside $REPO/work" ;;
    esac
    [ "$target" != "/" ] && [ "$target" != "$HOME" ] || die "refusing home/root"
    if [ -e "$target" ]; then
        echo "removing $target"
        rm -rf --one-file-system -- "$target"
    fi
}

[ "$(id -u)" = 0 ] || die "must run as root"
for t in debootstrap chroot curl; do
    command -v "$t" >/dev/null || die "host tool missing: $t (see README)"
done
[ -f "$KEYRING" ] || die "Debian keyring missing: $KEYRING (apt install debian-archive-keyring)"

if [ "${1:-}" = clean ]; then
    # unmount anything left under the chroot first
    for m in dev/pts dev proc sys run var/cache/apt/archives; do
        mountpoint -q "$CHROOT/$m" 2>/dev/null && umount -l "$CHROOT/$m" || true
    done
    guarded_remove "$WORK"
    exit 0
fi

# --- verify current Debian stable from the mirror, never assume ---
RELEASE="$(curl -fsSL "$MIRROR/dists/stable/Release")"
SUITE="$(echo "$RELEASE" | awk '/^Codename:/{print $2}')"
DEBIAN_VERSION="$(echo "$RELEASE" | awk '/^Version:/{print $2}')"
[ -n "$SUITE" ] || die "could not read stable codename"
log "Debian stable: $SUITE ($DEBIAN_VERSION)"

# --- the single swappable Markhor .deb input ---
if [ -z "${MARKHOR_DEB:-}" ]; then
    MARKHOR_DEB="$(ls -1 "$REPO"/input/markhor_*_amd64.deb 2>/dev/null | sort -V | tail -1 || true)"
fi
[ -n "${MARKHOR_DEB:-}" ] && [ -f "$MARKHOR_DEB" ] || die "no Markhor .deb: set MARKHOR_DEB= or put one in input/"
MARKHOR_VERSION="$(dpkg-deb -f "$MARKHOR_DEB" Version)"
log "Markhor desktop: $MARKHOR_DEB (version $MARKHOR_VERSION)"

mkdir -p "$WORK" "$OUT" "$WORK/apt-cache/partial" "$WORK/debootstrap-cache"

# Optional sandbox workaround (see tools/chown-shim.c): only when the
# build filesystem refuses chown(). Never needed on a normal host.
SHIM_SO=/usr/local/lib/markhor-chown-shim.so
if [ "${MARKHOR_CHOWN_SHIM:-}" = 1 ]; then
    log "chown shim ON (sandbox filesystem refuses chown)"
    cc -shared -fPIC -O2 -o "$SHIM_SO" "$REPO/tools/chown-shim.c" -ldl
    mkdir -p "$CHROOT/usr/local/lib" "$CHROOT/var/tmp"
    cp "$SHIM_SO" "$CHROOT$SHIM_SO"
    [ -f "$WORK/.stamp-bootstrap" ] || rm -f /var/tmp/markhor-chown.log
    export LD_PRELOAD="$SHIM_SO" MARKHOR_CHOWN_LOG=/var/tmp/markhor-chown.log
fi

mount_chroot() {
    mountpoint -q "$CHROOT/proc" || mount -t proc proc "$CHROOT/proc"
    if ! mountpoint -q "$CHROOT/sys"; then
        mount -t sysfs sys "$CHROOT/sys" 2>/dev/null || mount --rbind /sys "$CHROOT/sys"
    fi
    if ! mountpoint -q "$CHROOT/dev"; then
        if ! mount --bind /dev "$CHROOT/dev" 2>/dev/null; then
            # user-namespace sandbox: tmpfs /dev with the devices a
            # package install actually needs, bound one by one
            mount -t tmpfs tmpfs "$CHROOT/dev"
            mkdir -p "$CHROOT/dev/pts" "$CHROOT/dev/shm"
            for d in null zero full random urandom tty console; do
                touch "$CHROOT/dev/$d"
                mount --bind "/dev/$d" "$CHROOT/dev/$d" || true
            done
            ln -sf pts/ptmx "$CHROOT/dev/ptmx"
            ln -sf /proc/self/fd "$CHROOT/dev/fd"
        fi
    fi
    mountpoint -q "$CHROOT/dev/pts" || mount -t devpts devpts "$CHROOT/dev/pts" -o ptmxmode=666 || true
    mountpoint -q "$CHROOT/run" || mount -t tmpfs tmpfs "$CHROOT/run"
    mkdir -p "$CHROOT/var/cache/apt/archives"
    mountpoint -q "$CHROOT/var/cache/apt/archives" || \
        mount --bind "$WORK/apt-cache" "$CHROOT/var/cache/apt/archives"
    cp -L /etc/resolv.conf "$CHROOT/etc/resolv.conf" 2>/dev/null || true
}
unmount_chroot() {
    for m in dev/pts dev proc sys run var/cache/apt/archives; do
        mountpoint -q "$CHROOT/$m" 2>/dev/null && umount -l "$CHROOT/$m" || true
    done
}
# proxy env is passed through for downloads only, never written to disk
in_chroot() {
    env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        HOME=/root TERM="${TERM:-dumb}" DEBIAN_FRONTEND=noninteractive \
        DEBCONF_NONINTERACTIVE_SEEN=true LANG=C.UTF-8 \
        http_proxy="${http_proxy:-}" https_proxy="${https_proxy:-}" \
        HTTP_PROXY="${HTTP_PROXY:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" \
        no_proxy="${no_proxy:-}" \
        LD_PRELOAD="${LD_PRELOAD:-}" MARKHOR_CHOWN_LOG="${MARKHOR_CHOWN_LOG:-}" \
        chroot "$CHROOT" /bin/bash -euo pipefail -c "$1"
}

# Optional sandbox download relay (see tools/apt-relay.py). The
# shipped sources are always rewritten to the real mirrors later.
BUILD_MIRROR="$MIRROR"; BUILD_SECURITY="$SECURITY_MIRROR"
if [ "${MARKHOR_APT_RELAY:-}" = 1 ]; then
    log "apt relay ON (sandbox proxy refuses APT's HTTP client)"
    python3 "$REPO/tools/apt-relay.py" 3142 &
    RELAY_PID=$!
    trap 'kill $RELAY_PID 2>/dev/null || true' EXIT
    sleep 1
    BUILD_MIRROR="http://127.0.0.1:3142/debian"
    BUILD_SECURITY="http://127.0.0.1:3142/debian-security"
fi
write_sources() {  # $1 = debian mirror, $2 = security mirror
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

# ================= stage 1: debootstrap =================
if [ ! -f "$WORK/.stamp-bootstrap" ]; then
    log "debootstrap $SUITE"
    debootstrap --arch="$ARCH" --components="$COMPONENTS" \
        --keyring="$KEYRING" --cache-dir="$WORK/debootstrap-cache" \
        --variant=minbase --include=ca-certificates \
        "$SUITE" "$CHROOT" "$MIRROR"
    touch "$WORK/.stamp-bootstrap"
fi

# apt sources: Debian by default, all components (see README).
# The planned signed Markhor APT repo does not exist yet, so no
# source line for it is shipped -- a dead repo would break apt.
write_sources "$BUILD_MIRROR" "$BUILD_SECURITY"
rm -f "$CHROOT/etc/apt/sources.list"
if [ "${MARKHOR_CHOWN_SHIM:-}" = 1 ]; then
    # _apt cannot own its cache dirs here; build-time only, removed later
    echo 'APT::Sandbox::User "root";' > "$CHROOT/etc/apt/apt.conf.d/99markhor-build"
fi
# never start services in the chroot
printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"
chmod +x "$CHROOT/usr/sbin/policy-rc.d"
# documentation/man pages are kept (daily driver), translations trimmed
mkdir -p "$CHROOT/etc/dpkg/dpkg.cfg.d"
cat > "$CHROOT/etc/dpkg/dpkg.cfg.d/markhor-os" <<'EOF'
# Keep English + Urdu + Arabic translations in the shipped image
# (stage 8 RTL); other languages are trimmed to save ~200 MB.
# Delete this file and reinstall packages to get translations back.
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en/*
path-include=/usr/share/locale/en_US/*
path-include=/usr/share/locale/en_GB/*
path-include=/usr/share/locale/ur/*
path-include=/usr/share/locale/ar/*
path-include=/usr/share/locale/locale.alias
EOF

# ================= stage 2: packages =================
PKG_HASH="$(sha256sum "$REPO/config/packages.txt" | cut -d' ' -f1)"
if [ "$(cat "$WORK/.stamp-packages" 2>/dev/null)" != "$PKG_HASH" ]; then
    log "installing packages"
    mount_chroot
    grep -vE '^\s*(#|$)' "$REPO/config/packages.txt" > "$CHROOT/tmp/packages.txt"
    in_chroot '
        apt-get -o Acquire::Retries=5 update || echo "apt update had failures, continuing with lists present"
        # recommends ON (turning them off globally breaks desktops);
        # the list in config/packages.txt is curated instead.
        apt-get install -y -o Acquire::Retries=5 \
            -o Dpkg::Options::=--force-confnew \
            $(cat /tmp/packages.txt)
        apt-get upgrade -y -o Acquire::Retries=5 \
            -o Dpkg::Options::=--force-confnew
    '
    echo "$PKG_HASH" > "$WORK/.stamp-packages"
fi

# ================= stage 3: Markhor desktop .deb =================
# Always (re)install if the version changed: this is the swappable input.
mount_chroot
INSTALLED="$(chroot "$CHROOT" dpkg-query -W -f='${Version}' markhor 2>/dev/null || true)"
if [ "$INSTALLED" != "$MARKHOR_VERSION" ]; then
    log "installing Markhor desktop $MARKHOR_VERSION (was: ${INSTALLED:-none})"
    cp "$MARKHOR_DEB" "$CHROOT/tmp/markhor.deb"
    in_chroot '# recommends are curated in packages.txt (Markhor has its own polkit agent; do not pull lxpolkit)
        apt-get install -y --no-install-recommends /tmp/markhor.deb && rm -f /tmp/markhor.deb'
fi

# ================= stage 4: configure =================
log "configuring system"
# static overlay (os-release, LightDM, live setup, Plymouth, skel...)
# Stage 5: the firewalld zone file must be well-formed XML (a
# double hyphen inside an XML comment once made firewalld start in
# FAILED state with the stock zone; docs/TESTING.md stage 5).
python3 -c "import xml.etree.ElementTree as ET; ET.parse('$REPO/config/overlay/etc/firewalld/zones/public.xml')" \
    || die "config/overlay/etc/firewalld/zones/public.xml is not well-formed XML"
cp -a "$REPO/config/overlay/." "$CHROOT/"
# The overlay must not inherit build-host directory modes (a sandbox
# workspace can be 2770, which would lock LightDM out of its own config)
( cd "$REPO/config/overlay" && find . -type d -print ) | while read -r d; do
    chmod 755 "$CHROOT/$d"
done
chmod 755 "$CHROOT/usr/share/markhor-os" 2>/dev/null || true
# Overlay files must be world-readable: the build workspace can hand
# them over 0660, and daemons that drop privileges (systemd-resolved
# reading its drop-in) then silently ignore our config (stage 5).
( cd "$REPO/config/overlay" && find . -type f -print ) | while read -r f; do
    chmod a+r "$CHROOT/$f"
done
# Core directories are always 755, whatever umask the build host had
for d in etc usr usr/lib usr/share usr/bin usr/sbin var var/lib var/cache \
         var/log home opt srv mnt media boot; do
    [ -d "$CHROOT/$d" ] && chmod 755 "$CHROOT/$d"
done
chmod 1777 "$CHROOT/tmp" 2>/dev/null || true
# no build-host leftovers in root's home
find "$CHROOT/root" -mindepth 1 ! -name '.bashrc' ! -name '.profile' -exec rm -rf {} + 2>/dev/null || true
# version-stamped identity
sed -i "s/@OS_VERSION@/$OS_VERSION/g; s/@DEBIAN_VERSION@/$DEBIAN_VERSION/g; s/@SUITE@/$SUITE/g" \
    "$CHROOT/etc/os-release"
# LightDM greeter styling shipped by the Markhor .deb itself
if [ -f "$CHROOT/usr/share/markhor/greeter/lightdm-gtk-greeter-markhor.conf" ]; then
    cp "$CHROOT/usr/share/markhor/greeter/lightdm-gtk-greeter-markhor.conf" \
       "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf"
fi
# Greeter fixes (0.1.1): Highlands background (same as desktop default
# and live session), and no raw locale code ("en_US.utf8") in the top
# bar -- the GTK greeter's ~language indicator shows the locale code,
# not a human-readable name, so it is dropped; language is chosen in
# the installer and in Settings. The user list itself is enabled in
# overlay 50-markhor.conf (greeter-hide-users=false), so the installed
# user is shown/preselected and only the password is typed.
if [ -f "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf" ]; then
    sed -i 's|^background = .*|background = /usr/share/markhor/wallpapers/markhor-highlands.png|; s|~language;||' \
        "$CHROOT/etc/lightdm/lightdm-gtk-greeter.conf"
fi
# ImageMagick stays for its CLI (Markhor calls convert/magick) but its
# GUI entry is not a Markhor app: hide it from menus/launchers.
for d in "$CHROOT"/usr/share/applications/display-*.desktop \
         "$CHROOT"/usr/share/applications/*imagemagick*.desktop; do
    [ -f "$d" ] || continue
    grep -q '^NoDisplay=' "$d" || sed -i '/^\[Desktop Entry\]/a NoDisplay=true' "$d"
done
# branding assets
mkdir -p "$CHROOT/usr/share/markhor-os"
cp "$REPO/assets/markhor-circle-white-512.png" "$REPO/assets/markhor-circle-512.png" \
   "$CHROOT/usr/share/markhor-os/"
cp "$CHROOT/usr/share/markhor/wallpapers/markhor-highlands.png" \
   "$CHROOT/usr/share/markhor-os/grub-background.png"
cp "$REPO/assets/markhor-circle-white-256.png" \
   "$CHROOT/usr/share/plymouth/themes/markhor/logo.png"
# Hardware-test log collector ships in the image (0.1.2; repo-only in
# 0.1.1): anonymised, see docs/HARDWARE-TESTING.md.
cp "$REPO/tools/collect-hw-logs.sh" "$CHROOT/usr/share/markhor-os/collect-hw-logs.sh"
chmod 755 "$CHROOT/usr/share/markhor-os/collect-hw-logs.sh"
# Calamares: Debian settings, rebranded and pointed at our live image
python3 "$REPO/config/calamares/apply.py" "$CHROOT" "$OS_VERSION" "$MARKHOR_VERSION"

in_chroot '
    apt-get purge -y lxpolkit lxsession-data >/dev/null 2>&1 || true
    # 0.1.1 audit: KDE System Settings (pulled by Calamares recommends;
    # Markhor Settings is the settings app) and duplicates Markhor
    # 0.1.4.1 covers itself -- Preview (PDF/images), Player (video,
    # ffmpeg/ffplay backend). Mousepad stays: Markhor Notes declares
    # no text/plain MimeType and takes no file argument.
    apt-get purge -y systemsettings evince mpv ristretto >/dev/null 2>&1 || true
    # Stage 11: timeshift -> cron recommends a mail transport agent;
    # the pkg- exclusions alone did not stop apt reinstalling exim
    # (proven in the stage-11 build), so purge the MTA explicitly.
    # A desktop image does not run a mail daemon.
    apt-get purge -y exim4-daemon-light exim4-base exim4-config bsd-mailx >/dev/null 2>&1 || true
    apt-get autoremove --purge -y >/dev/null 2>&1 || true
    # locale / timezone / keyboard defaults (installer can change all)
    sed -i "s/^# *en_US.UTF-8/en_US.UTF-8/; s/^# *en_GB.UTF-8/en_GB.UTF-8/; s/^# *ur_PK UTF-8/ur_PK.UTF-8 UTF-8/; s/^ur_PK.UTF-8$/ur_PK.UTF-8 UTF-8/; s/^# *ar_EG.UTF-8/ar_EG.UTF-8/" /etc/locale.gen
    locale-gen
    update-locale LANG=en_US.UTF-8
    ln -sf /usr/share/zoneinfo/Etc/UTC /etc/localtime
    echo Etc/UTC > /etc/timezone
    # services: display manager, network, bluetooth, time; cups and
    # avahi stay socket/dbus activated where Debian puts them.
    # Stage 5: firewalld (nftables backend, overlay
    # etc/firewalld/zones/public.xml = default-drop incoming, same
    # posture as the 0.1.1 static nftables.conf it replaces) and
    # systemd-resolved (NetworkManager dns=systemd-resolved, so
    # DNS-over-TLS is real) on; AppArmor on. nftables.service is
    # MASKED: its unit runs `nft flush ruleset`, which would wipe
    # the firewalld table -- two firewall managers is how a firewall
    # silently ends up off. The old static ruleset file is removed
    # so a reused rootfs cannot resurrect it.
    # unattended-upgrades runs from the apt-daily timers (security
    # suite only, overlay apt.conf.d). cups-browsed (legacy UDP-631
    # printer browsing; driverless discovery is Avahi/mDNS, which the
    # firewall allows) and the NVMe-oF autoconnect oneshots (server
    # fabric, not a desktop) are disabled -- every other enabled
    # service is listed and justified in docs/TESTING.md. preload is
    # deliberately NOT shipped: it spends RAM to guess at launches,
    # zram + the page cache do the useful part for free.
    systemctl enable lightdm NetworkManager bluetooth systemd-timesyncd \
        firewalld systemd-resolved apparmor \
        power-profiles-daemon upower autorandr \
        markhor-live-setup.service >/dev/null 2>&1 || true
    systemctl mask nftables.service >/dev/null 2>&1 || true
    rm -f /etc/nftables.conf
    systemctl disable cups-browsed nvmefc-boot-connections \
        nvmf-autoconnect >/dev/null 2>&1 || true
    # NSS through resolved (libnss-resolve), keeping Avahi mDNS
    # first for .local; idempotent for reused rootfs.
    if ! grep -qE "^hosts:.*resolve" /etc/nsswitch.conf; then
        sed -i "s/^hosts:.*/hosts:          files mdns4_minimal [NOTFOUND=return] resolve [!UNAVAIL=return] dns/" \
            /etc/nsswitch.conf
    fi
    # the shipped firewalld config must at least parse offline (in a
    # sandbox this may not run; the VM test then proves it via
    # firewalld.service + firewall-cmd --list-all + nft list ruleset)
    firewalld --check-config >/dev/null 2>&1 || \
        echo WARNING: firewalld --check-config could not run here, config unparsed at build time
    # unattended-upgrades: apt.conf.d lists ACCUMULATE across files,
    # so the overlay 52markhor file alone cannot narrow the Debian
    # default Origins-Pattern (which also takes the stable suite).
    # Strip the non-security pattern lines from the shipped 50 file
    # so security-only is actually true (verified in the VM audit:
    # apt-config dump showed the defaults surviving the overlay).
    if [ -f /etc/apt/apt.conf.d/50unattended-upgrades ]; then
        grep -vF codename=\$\{distro_codename\}, \
            /etc/apt/apt.conf.d/50unattended-upgrades \
            > /etc/apt/apt.conf.d/50unattended-upgrades.new
        mv /etc/apt/apt.conf.d/50unattended-upgrades.new \
           /etc/apt/apt.conf.d/50unattended-upgrades
    fi
    systemctl set-default graphical.target >/dev/null 2>&1 || \
        ln -sf /usr/lib/systemd/system/graphical.target \
            /etc/systemd/system/default.target
    # PipeWire for every user
    systemctl --global enable pipewire pipewire-pulse wireplumber >/dev/null 2>&1 || true
    # Plymouth theme
    plymouth-set-default-theme markhor || true
    # no machine identity in a shipped image
    : > /etc/machine-id
    rm -f /var/lib/dbus/machine-id /var/lib/systemd/random-seed
    ln -sf /etc/machine-id /var/lib/dbus/machine-id
    # root account locked; sudo is the way in (installer makes the user)
    passwd -l root >/dev/null
    # initramfs must contain live-boot + plymouth + firmware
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
    ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf 2>/dev/null || true
'
# Stage 5: /etc/resolv.conf is the systemd-resolved stub symlink
# (NetworkManager dns=systemd-resolved, overlay conf.d). The stub
# file itself is created by resolved at boot; the symlink ships.
rm -f "$CHROOT/etc/resolv.conf"
ln -sf /run/systemd/resolve/stub-resolv.conf "$CHROOT/etc/resolv.conf"

# shipped system always talks to the real Debian mirrors
write_sources "$MIRROR" "$SECURITY_MIRROR"
# manifest (also shipped on the ISO)
chroot "$CHROOT" dpkg-query -W -f='${db:Status-Status}\t${Package}\t${Version}\n' | grep '^installed' | cut -f2- | sort > "$WORK/filesystem.packages"
log "packages installed: $(wc -l < "$WORK/filesystem.packages")"

# ================= stage 5: squashfs =================
for t in mksquashfs grub-mkimage xorriso mkfs.vfat mmd mcopy; do
    command -v "$t" >/dev/null || die "host tool missing: $t (see README)"
done
log "squashfs"
unmount_chroot
guarded_remove "$ISOTREE"
mkdir -p "$ISOTREE/live" "$ISOTREE/boot/grub"
# chroot is unmounted here, so proc/sys/dev/run are empty mount points
# and the apt cache bind is gone; just make sure tmp is empty too.
find "$CHROOT/tmp" -mindepth 1 -delete 2>/dev/null || true
rm -f "$CHROOT/etc/apt/apt.conf.d/99markhor-build"
chmod 755 "$CHROOT"
SQUASH_OPTS=()
if [ "${MARKHOR_CHOWN_SHIM:-}" = 1 ]; then
    cat "$CHROOT/var/tmp/markhor-chown.log" >> "$WORK/chown-chroot.log" 2>/dev/null || true  # append: resumed builds keep earlier records
    rm -f "$CHROOT/var/tmp/markhor-chown.log" "$CHROOT$SHIM_SO"
    python3 "$REPO/tools/make-pseudo.py" "$CHROOT" \
        /var/tmp/markhor-chown.log "$WORK/chown-chroot.log" > "$WORK/pseudo.txt"
    log "recorded ownership entries: $(wc -l < "$WORK/pseudo.txt")"
    SQUASH_OPTS=(-all-root -pseudo-override -pf "$WORK/pseudo.txt")
fi
mksquashfs "$CHROOT" "$ISOTREE/live/filesystem.squashfs" \
    -comp zstd -Xcompression-level ${SQUASH_LEVEL:-15} -b 1M -noappend -no-progress \
    "${SQUASH_OPTS[@]}"
cp "$WORK/filesystem.packages" "$ISOTREE/live/filesystem.packages"
KERNEL="$(ls -1 "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1)"
INITRD="$(ls -1 "$CHROOT"/boot/initrd.img-* | sort -V | tail -1)"
cp "$KERNEL" "$ISOTREE/live/vmlinuz"
cp "$INITRD" "$ISOTREE/live/initrd.img"
log "kernel: $(basename "$KERNEL")"

# ================= stage 6: boot menu + hybrid ISO =================
cp "$CHROOT/usr/share/markhor-os/grub-background.png" "$ISOTREE/boot/grub/background.png"
mkdir -p "$ISOTREE/boot/grub/fonts" "$ISOTREE/boot/grub/i386-pc" \
    "$ISOTREE/EFI/BOOT" "$ISOTREE/EFI/debian"
cp "$CHROOT/usr/share/grub/unicode.pf2" "$ISOTREE/boot/grub/fonts/" 2>/dev/null || true
sed "s/@OS_VERSION@/$OS_VERSION/g; s/@MARKHOR_VERSION@/$MARKHOR_VERSION/g" \
    "$REPO/config/grub.cfg" > "$ISOTREE/boot/grub/grub.cfg"
# --- BIOS boot (unchanged path): GRUB i386-pc El Torito image ---
# Modules come from the rootfs so the ISO matches the shipped GRUB.
cp "$CHROOT"/usr/lib/grub/i386-pc/*.mod "$CHROOT"/usr/lib/grub/i386-pc/*.lst \
   "$ISOTREE/boot/grub/i386-pc/" 2>/dev/null || true
grub-mkimage -O i386-pc -d "$CHROOT/usr/lib/grub/i386-pc" \
    -o "$WORK/core.img" -p /boot/grub \
    biosdisk iso9660 part_gpt part_msdos fat search search_label \
    normal configfile linux all_video gfxterm gfxterm_background \
    font png echo test true ls cat reboot halt terminal \
    || die "grub-mkimage (BIOS) failed"
cat "$CHROOT/usr/lib/grub/i386-pc/cdboot.img" "$WORK/core.img" \
    > "$ISOTREE/boot/grub/i386-pc/eltorito.img"
# --- UEFI Secure Boot chain: Debian's signed binaries, from the rootfs ---
# BOOTX64.EFI = shim (Microsoft-signed via Debian shim-signed);
# shim loads grubx64.efi (Debian-signed, grub-efi-amd64-signed) from the
# same directory; signed GRUB loads Debian's signed kernel (the
# linux-image-amd64 package ships a Debian-Secure-Boot-CA-signed
# vmlinuz). mmx64.efi is MokManager, for users who enrol their own
# keys -- the stock path needs no enrollment. fbx64.efi (fallback) is
# deliberately NOT shipped: on removable media it hijacks the boot,
# creates an NVRAM entry for a path that does not exist on the ISO and
# reset-loops (proven in QEMU OVMF secboot testing, docs/TESTING.md).
for f in "$CHROOT/usr/lib/shim/shimx64.efi.signed" \
         "$CHROOT/usr/lib/shim/mmx64.efi.signed" \
         "$CHROOT/usr/lib/shim/BOOTX64.CSV" \
         "$CHROOT/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed"; do
    [ -f "$f" ] || die "signed EFI binary missing in rootfs: $f (shim-signed / grub-efi-amd64-signed in config/packages.txt)"
done
cp "$CHROOT/usr/lib/shim/shimx64.efi.signed" "$ISOTREE/EFI/BOOT/BOOTX64.EFI"
cp "$CHROOT/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed" "$ISOTREE/EFI/BOOT/grubx64.efi"
cp "$CHROOT/usr/lib/shim/mmx64.efi.signed" "$ISOTREE/EFI/BOOT/mmx64.efi"
cp "$CHROOT/usr/lib/shim/BOOTX64.CSV" "$ISOTREE/EFI/BOOT/BOOTX64.CSV"
# Signed GRUB's prefix is /EFI/debian on the ESP; the stub there (and
# copies in EFI/BOOT and boot/grub) finds the ISO by label and loads
# the real menu. The menu config itself is unsigned -- that is the
# normal Debian live arrangement; kernel verification is by shim.
cat > "$ISOTREE/EFI/debian/grub.cfg" <<'STUB'
search --no-floppy --set=root --label MARKHOR_OS
set prefix=($root)/boot/grub
configfile $prefix/grub.cfg
STUB
cp "$ISOTREE/EFI/debian/grub.cfg" "$ISOTREE/EFI/BOOT/grub.cfg"
# FAT ESP image for El Torito UEFI boot + appended GPT ESP partition
# (USB hybrid boot). Same contents as the ISO9660 EFI tree.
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
Markhor OS $OS_VERSION (amd64) -- a hobby project based on Debian $DEBIAN_VERSION ($SUITE),
with the Markhor desktop $MARKHOR_VERSION. Built $(date -u +%Y-%m-%d).

Live user: markhor   Password: markhor   (sudo is passwordless in the live session only)
Install from the "Install Markhor OS" icon in the live session.

NO WARRANTY, NO LIABILITY. AI-assisted hobby software; errors are expected.
Back up anything you care about before installing. UEFI Secure Boot is
supported through Debian's signed shim, GRUB and kernel; no key
enrollment is needed on a stock system. If your firmware still refuses
the ISO, disabling Secure Boot remains a fallback.
EOF
ISO="$OUT/markhor-os-${OS_VERSION}-amd64.iso"
log "xorriso -> $ISO"
xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames \
    -volid "MARKHOR_OS" -appid "Markhor OS $OS_VERSION amd64" \
    -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 \
    -boot-info-table --grub2-boot-info \
    --grub2-mbr "$CHROOT/usr/lib/grub/i386-pc/boot_hybrid.img" \
    -eltorito-alt-boot -e boot/grub/efi.img -no-emul-boot \
    -isohybrid-gpt-basdat -append_partition 2 0xef "$ESP" \
    -o "$ISO" "$ISOTREE" 2>"$WORK/xorriso.log" \
    || { cat "$WORK/xorriso.log"; die "xorriso failed"; }
( cd "$OUT" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )
cat > "$OUT/build-info.txt" <<EOF
Markhor OS $OS_VERSION amd64
Debian stable: $SUITE $DEBIAN_VERSION (verified from $MIRROR/dists/stable/Release)
Markhor desktop: $MARKHOR_VERSION ($(basename "$MARKHOR_DEB"))
Kernel: $(basename "$KERNEL")
Packages: $(wc -l < "$WORK/filesystem.packages")
Squashfs bytes: $(stat -c%s "$ISOTREE/live/filesystem.squashfs")
ISO bytes: $(stat -c%s "$ISO")
Built: $(date -u +%Y-%m-%dT%H:%M:%SZ)
Pipeline: debootstrap + live-boot/live-config + squashfs(zstd) + xorriso (BIOS GRUB + Debian signed shim/GRUB Secure Boot chain)
EOF
log "done"; cat "$OUT/build-info.txt"; cat "$ISO.sha256"
