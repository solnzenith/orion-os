// One copy of a program in memory instead of ten. Loaded into Wine by orion-wine.
//
// Claude, Discord and Chrome are one program of 200 MB running as ten processes. Windows shares such a file between them.
// Wine would too, but Linux can only map a file from a position that is a multiple of 4096, and most Windows programs
// are packed tighter than that. Wine then reads the whole file into every process: gigabytes, and all of it slow to load.
//
// So when Wine asks for a big piece of a file at such a position, this hands it a copy of just that piece, kept in
// $ORION_SHARED and starting at a position Linux likes. The programs' own files are never changed.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/file.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/syscall.h>
#include <unistd.h>

#define SMALLEST (256 * 1024)
static atomic_flag busy = ATOMIC_FLAG_INIT;
static char buf[1 << 18];   // not on the stack: Wine calls from threads with small ones

static int copy(int fd, off_t from, size_t len, const char *dir, const char *name)
{
    struct statvfs room;
    if (statvfs(dir, &room) || ((unsigned long long)room.f_bavail * room.f_frsize < len + (1ull << 30))) return -1;
    char tmp[600];
    snprintf(tmp, sizeof tmp, "%s.new", name);
    int out = open(tmp, O_RDWR | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (out < 0) return -1;
    for (size_t done = 0; done < len;)
    {
        ssize_t n = pread(fd, buf, len - done < sizeof buf ? len - done : sizeof buf, from + done);
        if (n == 0) break;   // the end of the file: the rest of the last page stays empty
        if (n < 0 || write(out, buf, n) != n) { close(out); unlink(tmp); return -1; }
        done += n;
    }
    if (ftruncate(out, len) || rename(tmp, name)) { close(out); unlink(tmp); return -1; }
    return out;
}

static int piece(int fd, off_t from, size_t len)
{
    const char *dir = getenv("ORION_SHARED");
    struct stat st;
    if (!dir || fstat(fd, &st) || !S_ISREG(st.st_mode)) return -1;
    char name[560], lock[560];
    snprintf(name, sizeof name, "%s/%lx-%lx-%lx-%lx.%lx-%lx-%zx", dir, (long)st.st_dev, (long)st.st_ino, (long)st.st_size, (long)st.st_mtim.tv_sec, (long)st.st_mtim.tv_nsec, (long)from, len);
    int got = open(name, O_RDONLY | O_CLOEXEC);
    if (got >= 0) return got;
    snprintf(lock, sizeof lock, "%s/lock", dir);
    int l = open(lock, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (l < 0) return -1;
    flock(l, LOCK_EX);   // ten processes start at once: the first one copies, the others wait for it
    got = open(name, O_RDONLY | O_CLOEXEC);
    if (got < 0) got = copy(fd, from, len, dir, name);
    close(l);
    return got;
}

void *mmap64(void *at, size_t len, int prot, int flags, int fd, off_t from)
{
    if ((from & 4095) && (fd >= 0) && (len >= SMALLEST) && (flags & MAP_FIXED) && (flags & MAP_PRIVATE) && !atomic_flag_test_and_set(&busy))
    {
        int mine = piece(fd, from, len);
        void *r = mine < 0 ? MAP_FAILED : (void *)syscall(SYS_mmap, at, len, prot, flags, mine, 0);
        if (mine >= 0) close(mine);
        atomic_flag_clear(&busy);
        if (r != MAP_FAILED) return r;
    }
    return (void *)syscall(SYS_mmap, at, len, prot, flags, fd, from);
}
void *mmap(void *at, size_t len, int prot, int flags, int fd, off_t from) { return mmap64(at, len, prot, flags, fd, from); }
