/* Set-up for the example: a small temporary file system the kernel watches, and a child
   process that opens two files on it. The supervising loop is in main.blood.
   This part is in C to keep the example short; none of it is beyond Blood's FFI. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/fanotify.h>
#include <sys/mount.h>
#include <sys/select.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#define DIR "/tmp/plaster-askopen"

static void try_open(const char *name) {
    char p[128];
    snprintf(p, sizeof p, DIR "/%s", name);
    int f = open(p, O_RDONLY);
    dprintf(1, "app: open %s -> %s\n", name, f < 0 ? strerror(errno) : "opened");
    if (f >= 0) close(f);
}

/* Mount a temporary file system, put two files on it, ask the kernel to check with us
   before any file there is opened, and start a child that opens both.
   Returns the descriptor the kernel's questions arrive on, or -1. */
int ask_start_child(int *child_pid) {
    mkdir(DIR, 0755);
    if (mount("none", DIR, "tmpfs", 0, 0)) return -1;
    close(open(DIR "/app.conf", O_CREAT | O_WRONLY, 0644));
    close(open(DIR "/secret.key", O_CREAT | O_WRONLY, 0644));
    int fan = fanotify_init(FAN_CLASS_CONTENT | FAN_CLOEXEC, O_RDONLY | O_LARGEFILE);
    if (fan < 0) return -1;
    if (fanotify_mark(fan, FAN_MARK_ADD | FAN_MARK_MOUNT, FAN_OPEN_PERM, AT_FDCWD, DIR)) return -1;
    pid_t pid = fork();
    if (pid < 0) return -1;
    if (pid == 0) {
        close(fan);
        try_open("app.conf");
        try_open("secret.key");
        _exit(0);
    }
    *child_pid = pid;
    return fan;
}

/* 1 while the child is still running, 0 once it has exited. */
int ask_child_running(int pid) {
    return waitpid(pid, 0, WNOHANG) == 0;
}

/* 1 when a question is waiting on fd, 0 after waiting a tenth of a second for none. */
int ask_question_waiting(int fd) {
    fd_set s; FD_ZERO(&s); FD_SET(fd, &s);
    struct timeval t = { 0, 100000 };
    return select(fd + 1, &s, 0, 0, &t) > 0;
}

/* Write the path that descriptor fd refers to into buf. Returns its length, or -1. */
long ask_path_of(int fd, unsigned char *buf, size_t cap) {
    char link[64];
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    return readlink(link, (char *)buf, cap);
}

/* Remove the temporary file system. */
void ask_clean_up(void) {
    umount(DIR);
    rmdir(DIR);
}
