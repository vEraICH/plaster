/* Measures what it costs to have the kernel tell a supervisor about file opens.
   Build: cc -O2 -o open_cost open_cost.c
   Run as root: ./open_cost 20000          the kernel waits for an answer to each open
                ./open_cost 20000 report   the kernel only reports, and does not wait */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/fanotify.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static int try_open(const char *p) { int f = open(p, O_RDONLY); if (f < 0) return errno; close(f); return 0; }
static double time_opens(const char *p, int loops) { double t = now(); for (int i = 0; i < loops; i++) try_open(p); return (now() - t) / loops * 1e6; }

int main(int argc, char **argv) {
    int loops = argc > 1 ? atoi(argv[1]) : 0;
    int report_only = argc > 2 && strcmp(argv[2], "report") == 0;
    const char *dir = "/tmp/plaster-fan";
    mkdir(dir, 0755);
    if (mount("none", dir, "tmpfs", 0, 0)) { perror("mount"); return 2; }
    char ok[64], secret[64];
    snprintf(ok, sizeof ok, "%s/app.conf", dir); snprintf(secret, sizeof secret, "%s/secret.key", dir);
    close(open(ok, O_CREAT | O_WRONLY, 0644)); close(open(secret, O_CREAT | O_WRONLY, 0644));
    if (loops) printf("not watched: %.2f microseconds per open\n", time_opens(ok, loops));
    fflush(stdout);

    int fan = fanotify_init((report_only ? FAN_CLASS_NOTIF : FAN_CLASS_CONTENT) | FAN_CLOEXEC, O_RDONLY | O_LARGEFILE);
    if (fan < 0) { perror("fanotify_init"); umount(dir); return 2; }
    if (fanotify_mark(fan, FAN_MARK_ADD | FAN_MARK_MOUNT, report_only ? FAN_OPEN : FAN_OPEN_PERM, AT_FDCWD, dir)) { perror("fanotify_mark"); umount(dir); return 2; }

    pid_t pid = fork();
    if (pid == 0) {
        close(fan);
        printf("child: open app.conf   -> %s\n", strerror(try_open(ok)));
        printf("child: open secret.key -> %s\n", strerror(try_open(secret)));
        if (loops) printf("watched:     %.2f microseconds per open\n", time_opens(ok, loops));
        fflush(stdout);
        _exit(0);
    }
    int asked = 0;
    for (;;) {
        struct pollfd p = { fan, POLLIN, 0 };
        if (poll(&p, 1, 100) <= 0) { if (waitpid(pid, 0, WNOHANG) == pid) break; continue; }
        char buf[4096];
        ssize_t len = read(fan, buf, sizeof buf);
        struct fanotify_event_metadata *m = (void *)buf;
        for (; FAN_EVENT_OK(m, len); m = FAN_EVENT_NEXT(m, len)) {
            if (m->fd < 0) continue;
            char link[64], path[PATH_MAX]; snprintf(link, sizeof link, "/proc/self/fd/%d", m->fd);
            ssize_t n = readlink(link, path, sizeof path - 1); path[n > 0 ? n : 0] = 0;
            int deny = !report_only && strstr(path, "secret") != 0;
            if (asked++ < 2) fprintf(stderr, "supervisor: pid %d %s %s%s\n", m->pid, report_only ? "opened" : "wants to open", path, report_only ? "" : deny ? " -> refuse" : " -> allow");
            if (!report_only) {
                struct fanotify_response r = { m->fd, deny ? FAN_DENY : FAN_ALLOW };
                if (write(fan, &r, sizeof r) != sizeof r) perror("answer");
            }
            close(m->fd);
        }
    }
    printf("struct sizes: question %zu bytes, answer %zu bytes\n", sizeof(struct fanotify_event_metadata), sizeof(struct fanotify_response));
    close(fan);
    umount(dir); rmdir(dir);
    return 0;
}
