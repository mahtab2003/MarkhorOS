#!/bin/sh
# Regenerate + sign Markhor apt metadata. All-Pages layout (option B):
# absolute Filename URLs proved unsupported by apt 2026-12-28 (URI is
# prepended), so pool .debs are served from Pages under /apt/pool too.
# Signing subkey
# only, from a restricted GNUPGHOME; no key material in this repo.
# Usage: POOL_DIR=~/workspace/markhor-apt-pool OUT_DIR=~/workspace/markhor-os-website/apt tools/publish-apt-repo.sh
set -eu
POOL_DIR=${POOL_DIR:?set POOL_DIR with pool .debs}
OUT_DIR=${OUT_DIR:?set OUT_DIR (website apt/ dir)}
POOL_URL=${POOL_URL:-}
export GNUPGHOME=${GNUPGHOME:-$HOME/.gnupg-markhor-signing}
SUBKEY=45C87F99B51C28E99BB3359E52DE1F4A23A237B1
# refuse if primary secret present (must be sec#) or subkey missing
gpg --list-secret-keys --with-subkey-fingerprints | grep -q '^sec#' || { echo "primary secret present or missing - refuse"; exit 1; }
gpg --list-secret-keys --with-subkey-fingerprints | grep -q "$SUBKEY" || { echo "subkey missing"; exit 1; }
# scan pool: only markhor* packages
for deb in "$POOL_DIR"/*.deb; do
  pkg=$(dpkg-deb -f "$deb" Package)
  case "$pkg" in markhor*) ;; *) echo "non-markhor package in pool: $pkg"; exit 1;; esac
done
STAGE=$(mktemp -d); trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/pool"
cp "$POOL_DIR"/*.deb "$STAGE/pool/"
for deb in "$POOL_DIR"/*.deb; do
  pkg=$(dpkg-deb -f "$deb" Package)
  mkdir -p "$OUT_DIR/pool/main/$(printf %s "$pkg" | cut -c1)/$pkg"
  cp "$deb" "$OUT_DIR/pool/main/$(printf %s "$pkg" | cut -c1)/$pkg/"
done
mkdir -p "$OUT_DIR/dists/trixie/main/binary-amd64" "$OUT_DIR/dists/trixie/main/binary-arm64" "$OUT_DIR/dists/trixie/main/binary-all"
for arch in amd64 arm64 all; do
  (cd "$STAGE" && apt-ftparchive --arch "$arch" packages pool) > "$STAGE/Packages-$arch.raw"
  # keep only this arch + all (for amd64/arm64); absolute Filename URLs
  python3 - "$STAGE/Packages-$arch.raw" "$arch" "$POOL_URL" > "$OUT_DIR/dists/trixie/main/binary-$arch/Packages" <<'PY'
import sys
path, arch, pool_url = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path).read().strip()
for stanza in text.split("\n\n"):
    if not stanza.strip(): continue
    fields = {}
    for line in stanza.splitlines():
        if ": " in line and not line.startswith(" "):
            k, v = line.split(": ", 1); fields[k] = v
    a = fields.get("Architecture", "")
    if arch == "all" and a != "all": continue
    if arch != "all" and a not in (arch, "all"): continue
    out = []
    for line in stanza.splitlines():
        if line.startswith("Filename: "):
            fn = line.split("/")[-1]
            if pool_url:
                out.append("Filename: " + pool_url + "/" + fn)
            else:
                pkg = fields.get("Package", "")
                out.append(f"Filename: pool/main/{pkg[0]}/{pkg}/{fn}")
        else:
            out.append(line)
    print("\n".join(out)); print()
PY
  gzip -9 -c "$OUT_DIR/dists/trixie/main/binary-$arch/Packages" > "$OUT_DIR/dists/trixie/main/binary-$arch/Packages.gz"
done
DATE=$(date -u '+%a, %d %b %Y %H:%M:%S UTC')
VALID=$(date -u -d '+30 days' '+%a, %d %b %Y %H:%M:%S UTC')
rm -f "$OUT_DIR/dists/trixie/Release" "$OUT_DIR/dists/trixie/InRelease" "$OUT_DIR/dists/trixie/Release.gpg"
(cd "$OUT_DIR" && apt-ftparchive release dists/trixie) | grep -v '^Date:' > "$STAGE/hashes"
{
  echo "Origin: Markhor"; echo "Label: Markhor"; echo "Suite: trixie"; echo "Codename: trixie"
  echo "Date: $DATE"; echo "Valid-Until: $VALID"
  echo "Architectures: amd64 arm64 all"; echo "Components: main"
  echo "Description: Markhor desktop packages for Debian trixie (markhor* only)"
  cat "$STAGE/hashes"
} > "$OUT_DIR/dists/trixie/Release"
gpg --batch --yes --pinentry-mode loopback --passphrase '' --default-key "$SUBKEY" \
  --clearsign -o "$OUT_DIR/dists/trixie/InRelease" "$OUT_DIR/dists/trixie/Release"
gpg --batch --yes --pinentry-mode loopback --passphrase '' --default-key "$SUBKEY" \
  -abs -o "$OUT_DIR/dists/trixie/Release.gpg" "$OUT_DIR/dists/trixie/Release"
gpg --verify "$OUT_DIR/dists/trixie/InRelease" >/dev/null 2>&1 || { echo "InRelease verify failed"; exit 1; }
echo "signed metadata in $OUT_DIR/dists/trixie (Valid-Until $VALID)"
