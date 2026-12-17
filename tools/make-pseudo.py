#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Turn chown-shim logs into mksquashfs pseudo-file definitions.

Usage: make-pseudo.py CHROOT LOG [LOG...] > pseudo.txt
Last record per path wins. Mode comes from the filesystem as it
stands (so setuid bits applied after chown survive), except for
directories the shim widened to 0777, where the recorded mode ships.
Paths that no longer exist, and plain root:root entries (covered by
-all-root), are dropped.
"""
import os, stat, sys

chroot = os.path.realpath(sys.argv[1])
records = {}
named = set()
for log in sys.argv[2:]:
    if not os.path.exists(log):
        continue
    for line in open(log, errors="replace"):
        parts = line.rstrip("\n").split(" ", 3)
        if len(parts) != 4:
            continue
        uid, gid, mode, path = parts
        if path.startswith(chroot + "/"):
            path = path[len(chroot):]
        if not path.startswith("/") or " " in path:
            continue
        path = "/" + path.strip("/").removeprefix("./")
        uid, gid = int(uid), int(gid)
        # nogroup/nobody here is a build-host artifact, not a package ask
        if uid == 65534: uid = 0
        if gid == 65534: gid = 0
        records[path] = (uid, gid, int(mode, 8))

# Floor: named service ownership (tools/sandbox-ownership.txt),
# resolved against the image passwd/group; recorded log wins over it.
own = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sandbox-ownership.txt")
if os.path.exists(own):
    users = {l.split(":")[0]: int(l.split(":")[2]) for l in open(chroot + "/etc/passwd") if l.count(":") >= 3}
    groups = {l.split(":")[0]: int(l.split(":")[2]) for l in open(chroot + "/etc/group") if l.count(":") >= 3}
    for line in open(own):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        path, mode, user, group = line.split()
        records.setdefault("/" + path, (users.get(user, 0), groups.get(group, 0), int(mode, 8)))
        # mode from this file is authoritative for these paths
        u, g, _ = records["/" + path]
        records["/" + path] = (u, g, int(mode, 8))
        named.add("/" + path)

for path in sorted(records):
    uid, gid, recorded = records[path]
    full = chroot + path
    try:
        st = os.lstat(full)
    except OSError:
        continue
    if uid == 0 and gid == 0 and not stat.S_ISDIR(st.st_mode):
        continue
    mode = recorded if path in named else stat.S_IMODE(st.st_mode)
    if stat.S_ISDIR(st.st_mode) and mode == 0o777 and recorded != 0o777:
        mode = recorded
    if uid == 0 and gid == 0 and mode == stat.S_IMODE(st.st_mode):
        continue
    print(f"{path.lstrip(chr(47))} m {mode:o} {uid} {gid}")
