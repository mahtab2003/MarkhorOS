# Signed Markhor APT repository + rollback — design

Status: **LIVE since 2026-12-28** at `https://markhor-os.nxtsdev.com/apt`,
approved by the maintainer. Production primary generated on his laptop
2026-12-28 (fingerprint `4147541AF76ECC5BB5BB821C810AB19B7FB68107`,
expires 2028-12-27) with a sign-only subkey
(`45C87F99B51C28E99BB3359E52DE1F4A23A237B1`, expires 2027-12-28) held
alone by the assistant in a restricted keyring; primary stays offline,
revocation certificate generated, backup restore-tested. Hosting is the
section-2 option B fallback (metadata + pool both on GitHub Pages):
option A's absolute `Filename:` URLs were re-proven against real apt on
2026-12-28 and **failed** — apt prepends the repository URI — so the pool
is served from Pages under `/apt/pool/` with strict retention (last 3
versions, amd64+arm64). Publish tooling: `tools/publish-apt-repo.sh`.
Seed pool: `markhor` 0.1.4.1 + 0.1.4 (amd64/arm64, hashes verified
against the desktop releases' SHA256SUMS) and
`markhor-archive-keyring` 2026.12.28. Manual desktop updates first;
unattended-upgrades unchanged. Not preconfigured in published 0.1.2
ISOs; existing installs opt in manually, future ISOs preconfigure it.

Before go-live (OS up to 0.1.2): Debian repositories only
(`debian.sources`, trixie + updates + security), and the Markhor desktop
updated by manually installing a newer `markhor` `.deb` from GitHub
Releases. That worked but had
no signature chain beyond the GitHub download, no automatic security fixes
for the desktop, and no one-command rollback. This design closes those
three gaps without weakening the Debian side.

## 1. Recommendation in one paragraph

A small **dists-style** APT repository carrying **only `markhor*` packages**
(desktop, keyring, later OS config), metadata (`dists/`, `InRelease`)
hosted on **GitHub Pages**, `.deb` pool files hosted as **GitHub Releases
assets** of a dedicated repo, signed by an **offline archive key** whose
signing subkey is the only part that ever touches a networked machine.
Clients get a deb822 source with `Signed-By` pointing at
`/usr/share/keyrings/markhor-archive-keyring.gpg` (shipped by a
`markhor-archive-keyring` package so key rotation is itself an apt update),
plus a pinning file that makes the Markhor repo authoritative for
`markhor*` (priority 990) and **incapable of shadowing any Debian package**
(priority -1 for everything else). The pool keeps the last 3 released
versions of each package, which is what makes rollback a one-liner.
Unattended-upgrades does **not** auto-install from this repo at first
(section 7) — desktop updates stay a deliberate user action until the repo
has a track record.

## 2. Hosting options

| Option | How it works | Pros | Cons |
|---|---|---|---|
| **A. GitHub Pages metadata + Releases pool (recommended)** | `dists/` tree (KBs) in a Pages site; `pool/` `.deb`s as Release assets, referenced by absolute `Filename:` URLs (note below) | Free, already where releases/website live, HTTPS, no server to patch | Pages soft limits (1 GB site, 100 GB/month bandwidth); pool URL shape is fixed by GitHub |
| B. Everything on GitHub Pages | Pool `.deb`s committed/served from Pages too | One host, plain static tree, trivially mirrorable | 1 GB site cap: desktop `.deb` is ~23 MB amd64; 4 arches × 3 kept versions ≈ 300 MB and growing; git history bloat if pool is in git |
| C. Everything in one Release | Metadata + pool as assets of a single rolling release | No Pages needed | Asset URLs are flat (no `dists/trixie/...` path), so apt cannot use it directly; every metadata change re-uploads assets; no atomic switch |
| D. Own VPS / object storage | reprepro/aptly on a server we run | Full control, no soft caps | A server to patch, pay for, and defend; a compromised server that also holds the signing key is the worst case; contradicts "use what exists" |
| E. Third-party repo host (e.g. packagecloud-style) | Hosted apt repo service | Managed signing/hosting | Account + trust in a third party, free tiers cap storage/bandwidth, another custody question |

Note on option A mechanics: apt resolves `Filename:` relative to the
repository base URI, so pool files must be reachable *under* the Pages
origin unless the metadata is generated with absolute URLs — apt does
support absolute `Filename:` URLs in `Packages` (it fetches them as-is).
That is the trick that lets metadata live on Pages while the bytes live in
Releases. It is proven behaviour in the wild but it is a deviation from the
plain relative layout, so the implementation step must re-prove it against
the real URLs before anything ships; the local proof in section 10 used
the plain relative layout. If absolute `Filename:` proves flaky with any
supported apt version, fall back to option B with a strict pool-retention
policy (last 2 versions, amd64+arm64 only in-repo; armhf/i386 stay
manual-download) — measured size today: `markhor_0.1.4.1_amd64.deb` is
23 MB, so 2 arches × 3 versions ≈ 140 MB, well inside the Pages cap.
Either way the *client* configuration (section 5) is identical; only the
base URI differs. That URI is deliberately not fixed in this document —
it gets chosen with the custody decision, and no ISO ships it before the
repo behind it is live and verified.

## 3. Repository layout: dists, not flat

Flat repo (`deb uri ./`) is simpler but has no suite/component structure,
no per-suite `Release` fields to pin against (`o=Markhor` still works), and
no room to grow (a future `trixie` vs next-stable split, a `testing`
suite). The dists layout costs one directory level and buys all of that:

```
dists/trixie/Release
dists/trixie/InRelease          (clearsigned Release)
dists/trixie/Release.gpg        (detached signature)
dists/trixie/main/binary-amd64/Packages[.gz]
dists/trixie/main/binary-arm64/Packages[.gz]
dists/trixie/main/binary-all/Packages[.gz]
pool/main/m/markhor/markhor_<version>_<arch>.deb
pool/main/m/markhor-archive-keyring/markhor-archive-keyring_<version>_all.deb
```

`Release` fields: `Origin: Markhor`, `Label: Markhor`, `Suite: trixie`,
`Codename: trixie`, `Architectures: amd64 arm64 all` (armhf/i386 added
only if those builds are ever repo-published), `Components: main`,
`Valid-Until` set ~30 days out and refreshed on every publish (a stale
`InRelease` then fails closed instead of silently serving old metadata —
but see the runbook: an expired repo breaks `apt update` for everyone, so
refreshing it is a calendar obligation, section 8).

Tooling: **apt-ftparchive** (used in the local proof; no database, the
pool directory *is* the state, multi-version pool entries are listed
as-is) vs **reprepro** (database, checks, but by default keeps only the
newest version per package — rollback retention needs its `Limit`
configuration and more moving parts) vs **aptly** (powerful, snapshot
model, another daemon/DB to run). Recommendation: apt-ftparchive driven
by a checked-in publish script. The repo is tiny (a handful of packages);
the publish script regenerates `Packages`/`Release` from the pool,
signs, and uploads. No database to corrupt, and the whole repo can be
rebuilt from the pool directory alone.

## 4. Signing key design

One archive key, structured like Debian's:

- **Primary key: certify-only, offline.** Never on a networked machine,
  never in CI. Used only to certify/rotate/revoke subkeys.
- **Signing subkey: sign-only, ~2 year expiry**, the only private material
  that touches the publishing machine. If it leaks, revoke the subkey,
  certify a new one with the offline primary, ship the updated keyring
  package — clients keep trusting the same primary.
- **Revocation certificate** for the primary, generated at creation,
  stored separately from the primary (it is the "burn it all down" lever;
  whoever holds it can kill the key, so it gets the same custody care).
- Algorithm: ed25519 (apt's sqv verifier handles it; proven in section 10
  with a throwaway ed25519 test key). Keyring shipped as a binary `.gpg`
  (dearmored) file, matching `debian-archive-keyring.gpg` convention.
- Expiry is a feature: a forgotten key that expires fails closed. The
  cost is a renewal obligation before expiry (calendar + the keyring
  package update path). Primary expiry ~5 years, subkey ~2 years, renew
  by re-certifying and shipping `markhor-archive-keyring` update *before*
  the old subkey expires so clients never see a gap.

Custody options (the maintainer's decision, section 9):

| Custody | How publishing works | Risk |
|---|---|---|
| **1. His machine only (recommended start)** | Primary + subkey on the maintainer's laptop, passphrase-protected; he runs the publish script (or approves each publish) | Laptop loss/theft = key loss unless backed up; publishing waits on him |
| 2. Hardware token (e.g. YubiKey/OpenPGP card) | Subkey on token, primary offline backup; publish requires touching the token | Best theft resistance; token cost, loss = revoke subkey + new token; primary still needs a home |
| 3. Encrypted backup (in addition to 1 or 2) | Primary exported encrypted (strong passphrase) to ≥2 places he controls (e.g. USB + cloud drive) | Backup passphrase becomes the crown jewel; an untested backup is no backup — restore must be rehearsed |
| 4. CI secret (GitHub Actions) | Subkey as an Actions secret; release workflow signs automatically | **Not recommended.** Anyone/anything that compromises the repo or workflow can sign arbitrary packages for every Markhor OS user; secret exfiltration via a poisoned workflow change is a known attack class. Convenience is not worth it at this scale |

Recommended combination: **1 + 3 now** (laptop + encrypted, restore-tested
backup of the primary and revocation cert), **2 when convenient** (move
the signing subkey onto a token; nothing client-visible changes). CI
never holds key material; CI may build `.deb`s, a human signs metadata.

## 5. Client configuration (what a future ISO would ship)

Only after the repo is live and verified — never before (a source pointing
at nothing breaks `apt update` for everyone; the 0.1.1 README already
states this rule).

`/etc/apt/sources.list.d/markhor.sources` (deb822, same style as the
shipped `debian.sources`):

```
Types: deb
URIs: <chosen at publish time>
Suites: trixie
Components: main
Signed-By: /usr/share/keyrings/markhor-archive-keyring.gpg
```

`Signed-By` scopes trust: this key can *only* sign this repo, and this
repo can *only* be signed by this key. No global `trusted.gpg.d` entry.

`/usr/share/keyrings/markhor-archive-keyring.gpg` is owned by the
**`markhor-archive-keyring`** package (arch `all`, tiny), itself installed
from the repo — so key rotation/revocation propagates as a normal apt
update, exactly like `debian-archive-keyring`. Bootstrap: the ISO ships
the initial keyring file + source + pinning together; the keyring package
then keeps it current. The keyring package must never depend on anything
outside `markhor*`, and its maintainer scripts must do nothing but place
the file.

`/etc/apt/preferences.d/markhor.pref` (proven verbatim in section 10):

```
Package: markhor*
Pin: release o=Markhor
Pin-Priority: 990

Package: *
Pin: release o=Markhor
Pin-Priority: -1
```

Effect: `markhor*` from this repo wins over Debian's default 500 (the repo
is the authority for the desktop; a hypothetical future Debian `markhor`
package would not silently replace it), and **everything else from this
repo is uninstallable** (priority -1 = never candidate), so even a
compromised or mistaken publish cannot shadow `libc6`, `hello`, or
anything Debian ships. Debian remains priority 500 and authoritative for
the whole rest of the system. Note the `apt-cache policy` display quirk
seen in the proof: the per-version line shows 990 while the source line
under it shows -1; the version priority is what apt acts on.

## 6. Rollback design

Rollback is a pool-retention policy plus three documented commands:

- **Retention:** keep the last **3 released versions** of every package in
  the pool (current + 2 previous). Older versions leave the repo but stay
  downloadable as GitHub Release assets for manual install. apt-ftparchive
  lists all pool versions in `Packages`, so old versions stay installable
  by explicit version with no extra machinery (proven, section 10).
- **Roll back one package:**
  `sudo apt install --allow-downgrades markhor=<previous-version>`
- **Hold it there** so the next upgrade does not undo the rollback:
  `sudo apt-mark hold markhor` (unhold to resume updates). Proven: held
  package is reported "kept back" by `apt-get upgrade`.
- **Force via pin** (when a downgrade must ride a normal `apt upgrade`,
  e.g. a bad release pulled for everyone): temporary pin
  `Package: markhor / Pin: version <good> / Pin-Priority: 1001`, then
  `apt-get upgrade --allow-downgrades`. Priority >1000 is the only pin
  level that downgrades. Proven in section 10.
- **Bad-release response:** publish nothing new; remove the bad version
  from the pool, regenerate + re-sign metadata. Clients who already
  upgraded roll back with the command above (the good version is still in
  the pool); clients who had not upgraded never see the bad version.
  Removing a version from the pool does not uninstall it anywhere — that
  is what the rollback command and, if needed, a `1001` pin shipped in a
  `markhor-os-config` update are for.
- **Snapshot note:** this is package-level rollback, not system snapshots.
  It does not undo config/data migrations a bad desktop version may have
  written under `~/.config`. Filesystem snapshots are P0 stage 11
  (Files/backup/snapshots); until then, "roll back the desktop" means the
  package, and release notes must say if a version migrates user config
  irreversibly.

Desktop package reality check: `markhor` has no maintainer scripts
(control file only, verified for 0.1.4 and 0.1.4.1), so downgrading it is
a pure file replacement — the safest possible rollback subject. That
property should be guarded: adding maintainer scripts to `markhor` in
future means re-proving downgrade with them.

## 7. Update flow + unattended-upgrades decision

- `apt update` refreshes Debian + Markhor metadata together; signature
  failure on either is a hard error (proven for unsigned and wrong-key).
- Desktop updates arrive as ordinary apt upgrades (`apt upgrade`,
  PackageKit/Store if it surfaces them), at pin priority 990.
- **Unattended-upgrades: NOT extended to the Markhor repo initially.**
  Current shipped policy (`52markhor-unattended-upgrades`) auto-installs
  Debian *security* only, no auto-reboot. Adding
  `origin=Markhor,codename=trixie,label=Markhor` to `Origins-Pattern`
  would auto-install every desktop release unattended — including a bad
  one, on every machine, overnight. Decision needed (section 9), with
  recommendation: manual desktop updates first; revisit after several
  clean repo releases, and even then consider a separate `trixie-security`
  suite in the Markhor repo so only security fixes auto-install, mirroring
  Debian's split. The mechanism is one line either way; the policy is the
  decision.
- A desktop update while the desktop is running replaces binaries under
  the session; the running session keeps old code until re-login. Release
  notes / update UI should say "log out and back in to finish". No
  automatic reboot, ever (standing policy).

## 8. Compromise / revocation runbook

Written now, while calm, because it will be needed while not calm.

1. **Signing subkey suspected leaked:** revoke the subkey with the offline
   primary, certify a fresh subkey, publish updated
   `markhor-archive-keyring` + re-sign repo metadata with the new subkey.
   Clients update the keyring package (signed by... the old subkey —
   the chicken-and-egg: if the old subkey is attacker-held, that update
   path is untrusted. Therefore the new keyring must *also* be announced
   out-of-band: website + GitHub release with the new fingerprint, and
   users verify `apt` keyring change against it. If that is too much to
   ask of users, the honest fallback is a new ISO / manual keyring
   reinstall instructions. Say so plainly at the time.)
2. **Primary suspected leaked:** publish the pre-generated revocation
   certificate, generate a wholly new archive key, ship new keyring via
   website/ISO/manual instructions. Every existing install needs the new
   keyring file placed by hand or by ISO reinstall; apt cannot bootstrap
   trust from a revoked key. This is the catastrophic case and the reason
   the primary stays offline.
3. **Repo host compromised (Pages/Releases account):** attacker can serve
   wrong metadata, but without the signing subkey apt rejects it
   (proven: wrong-key and unsigned are hard errors). They can withhold
   updates (denial of service) or replay old signed metadata until
   `Valid-Until` expires it. Response: regain account, re-publish,
   rotate subkey if in doubt.
4. **Bad package published (not compromise, just a bug):** section 6
   bad-release response. No key action.
5. **Key expiry approaching:** renew subkey, ship keyring update *before*
   expiry; refresh `Valid-Until` on every publish regardless. Put both
   dates in a calendar with a 60-day warning. An expired subkey or stale
   `InRelease` breaks `apt update` for every user — annoying, not
   dangerous, and entirely preventable.
6. **Maintainer unavailable / project handover:** the encrypted primary backup
   + revocation cert + this document are the succession kit. Who else, if
   anyone, holds a copy is part of the custody decision.

## 9. Decisions needed from the maintainer

| # | Decision | Options | Recommendation |
|---|---|---|---|
| 1 | **Key custody** (blocks all) | Laptop only / + encrypted backup / hardware token / CI secret | Laptop + encrypted restore-tested backup now; token later; **never CI** |
| 2 | Who may publish | Maintainer only / maintainer approves, assistant prepares | Maintainer signs; pool+metadata prepared unsigned for review |
| 3 | Hosting shape | A: Pages metadata + Releases pool / B: all on Pages | A, with B as proven fallback if absolute `Filename:` misbehaves |
| 4 | Repo base URI / name | e.g. under markhor-os.nxtsdev.com or github.io | Subpath of the existing site domain, chosen at publish; not before |
| 5 | Unattended-upgrades | Manual desktop updates / auto-install Markhor / security-suite only | Manual first; security-suite split later |
| 6 | Pool retention | Last 2 / 3 / all versions | Last 3 in repo; older as Release assets |
| 7 | Key lifetimes | Subkey 1y/2y, primary 5y/never | Subkey 2y, primary 5y, calendar warnings |
| 8 | Architectures in repo | amd64+arm64 / all four | amd64+arm64 (the OS arches); armhf/i386 manual until demand |
| 9 | When it ships | With 0.1.2 / after 0.1.2 | After custody + publish + verification; ISO preconfigures it only once live. 0.1.2 must not wait on it if custody takes time |

## 10. Local proof (2026-12-26)

Throwaway TEST key (ed25519, sign-only, 1-day expiry, uid clearly labelled
`Markhor Archive TEST KEY DO NOT TRUST`, fingerprint
`E75A646CA0FC60ECE1AC6DAE9ADCE9E976081999`) generated in `/tmp`, used,
then shredded with the whole test tree. It was never committed, published,
or trusted by anything outside the test chroot. The repo (dists layout,
apt-ftparchive, `Origin: Markhor`) was served on `127.0.0.1` only and
consumed by a disposable copy of the markhor-os build chroot (markhor
0.1.4.1 preinstalled; Debian sources disabled *inside the copy* so the
test repo was the only source; the exact section-5 source + pinning files
were used). Pool: dummy `markhor-test` 1.0 + 2.0, a shadow `hello 9999`,
and the **real** `markhor` 0.1.4 + 0.1.4.1 amd64 `.deb`s.

13/13 passed:

| Test | Result |
|---|---|
| `apt update` verifies signed `InRelease` | PASS |
| Pinning: `markhor*` priority 990; shadow `hello 9999` priority -1, no candidate | PASS |
| Install `markhor-test=1.0`, upgrade to 2.0 | PASS |
| Rollback 2.0 → 1.0 via `apt install --allow-downgrades pkg=1.0` | PASS |
| Rollback via pin priority 1001 + `apt-get upgrade` | PASS |
| **Real desktop: `markhor` 0.1.4.1 → 0.1.4 → 0.1.4.1** (dpkg-query verified each step) | PASS |
| `apt-mark hold` at 0.1.4 → upgrade reports kept back; unhold | PASS |
| Shadow `hello` install refused (`has no installation candidate`) | PASS |
| Tampered `.deb` (1 byte flipped) rejected on hash check | PASS |
| Unsigned repo rejected (`The repository ... is not signed`) | PASS |
| Wrong-key-signed repo rejected (`OpenPGP signature verification failed ... Missing key ...`) | PASS |

Harness defects found and fixed during the proof (kept honest): dummy
package build failed under umask 0007 (DEBIAN dir 770); a leftover test
HTTP server from an earlier run kept the port and silently served the
previous repo, making tamper/unsigned/wrong-key tests pass vacuously —
fixed with a port preflight and a served-directory assertion. apt in the
chroot copy warned about `_apt` sandbox ownership (build-chroot artefact;
downloads ran unsandboxed as root inside the disposable copy only).

Not proven by this: absolute-`Filename:` pool URLs (option A mechanics),
real GitHub Pages/Releases serving, arm64 client, a running desktop
session across downgrade (chroot has no session; package has no
maintainer scripts), unattended-upgrades behaviour, keyring-package
rotation flow. Each is an implementation-step verification, listed so
nobody mistakes this design proof for a shipped repo.

## 11. Migration path

1. The maintainer decides custody (section 9 #1) → key ceremony on their machine:
   primary + subkey + revocation cert + encrypted backup + restore test.
   Fingerprint published on the website and in this repo.
2. Publish script + repo skeleton land in the MarkhorOS repo (no key
   material, ever — scan gate in section 12). First publish: current
   released desktop + `markhor-archive-keyring`, previous version in pool
   for rollback from day one.
3. Verify from a clean VM: add source by hand per website instructions,
   `apt update`, install, upgrade, rollback. Only then:
4. ISO builders preconfigure source + keyring + pinning (one overlay
   change); release notes state the fingerprint; website gets the
   "desktop updates" page with rollback commands.
5. Existing 0.1.1 installs: website instructions to add the source +
   keyring manually (verify fingerprint), or wait for the next ISO.
   Nothing is pushed onto existing systems silently.

## 12. Standing rules for whoever implements this

- No private key material in any git repo, CI secret, ISO, or chat. Ever.
  A pre-push scan for PGP/OpenSSH private-key block headers is mandatory.
- No ISO preconfigures the source before the repo behind it is live,
  signed, and verified from a clean machine.
- No package outside `markhor*` is ever published to this repo; the -1 pin
  is the seatbelt, not permission to try.
- Every publish: regenerate metadata, re-sign, refresh `Valid-Until`,
  verify `apt update` + install + rollback from a clean VM before
  announcing.
- Versioning stays slow: the repo carries released versions only, same
  audit gate as any release.
