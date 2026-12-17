/* SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Sandbox-only build workaround, opt-in via MARKHOR_CHOWN_SHIM=1.
 *
 * Some sandboxes (the one the first Markhor OS ISO was built in)
 * give you root in a user namespace, but the workspace filesystem
 * refuses chown() to any other uid/gid. debootstrap then dies on
 * base-files ("chown: changing ownership of '/var/mail'"), and
 * even if it did not, the image would have wrong ownership
 * everywhere (dbus, lightdm, shadow, cups...).
 *
 * This LD_PRELOAD shim makes chown-family calls succeed without
 * touching the filesystem, and RECORDS each one (uid, gid, mode,
 * path) to $MARKHOR_CHOWN_LOG. build.sh then feeds those records
 * to mksquashfs as pseudo-file "modify" definitions with
 * -all-root -pseudo-override, so the shipped squashfs carries the
 * ownership the packages actually asked for. Directories are
 * widened to 0777 during the build so postinst scripts that drop
 * privileges can still write; the recorded mode is what ships.
 *
 * On a normal Debian/Ubuntu host you never need this: chown works,
 * and build.sh does not compile or load the shim unless asked.
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static void record(const char *path, uid_t uid, gid_t gid)
{
    const char *log = getenv("MARKHOR_CHOWN_LOG");
    struct stat st;
    if (!log || !path || !*path)
        return;
    if (lstat(path, &st) != 0)
        return;
    if (uid == (uid_t)-1) uid = 0;
    if (gid == (gid_t)-1) gid = 0;
    int fd = open(log, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        char buf[PATH_MAX + 64];
        int n = snprintf(buf, sizeof buf, "%u %u %o %s\n",
                         (unsigned)uid, (unsigned)gid,
                         (unsigned)(st.st_mode & 07777), path);
        if (n > 0) {
            ssize_t ignored = write(fd, buf, n);
            (void)ignored;
        }
        close(fd);
    }
    /* only service-owned dirs, so ordinary modes stay truthful */
    if (S_ISDIR(st.st_mode) && (uid != 0 || gid != 0))
        chmod(path, 0777);
}

static const char *fd_path(int fd, char *buf, size_t len)
{
    char link[64];
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    ssize_t n = readlink(link, buf, len - 1);
    if (n < 0)
        return NULL;
    buf[n] = 0;
    return buf;
}

int chown(const char *path, uid_t uid, gid_t gid)
{
    record(path, uid, gid);
    return 0;
}

int lchown(const char *path, uid_t uid, gid_t gid)
{
    record(path, uid, gid);
    return 0;
}

int fchown(int fd, uid_t uid, gid_t gid)
{
    char buf[PATH_MAX];
    const char *p = fd_path(fd, buf, sizeof buf);
    if (p)
        record(p, uid, gid);
    return 0;
}

int fchownat(int dirfd, const char *path, uid_t uid, gid_t gid, int flags)
{
    (void)flags;
    if (!path)
        return 0;
    if (path[0] == '/' || dirfd == AT_FDCWD) {
        if (path[0] == '/') {
            record(path, uid, gid);
        } else {
            char cwd[PATH_MAX], full[PATH_MAX];
            if (getcwd(cwd, sizeof cwd)) {
                snprintf(full, sizeof full, "%s/%s", cwd, path);
                record(full, uid, gid);
            }
        }
    } else {
        char buf[PATH_MAX], full[PATH_MAX];
        const char *base = fd_path(dirfd, buf, sizeof buf);
        if (base) {
            snprintf(full, sizeof full, "%s/%s", base, path);
            record(full, uid, gid);
        }
    }
    return 0;
}
