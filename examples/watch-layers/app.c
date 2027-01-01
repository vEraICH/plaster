/* The app that is watched. It stands for somebody else's program, so it is C and knows nothing
   about plaster. It is built as one static file. Each step prints what the app itself saw.

     app files         open files in every way the report asks about
     app refused       do things to files whose names say they will be refused
     app wait          open a file, wait for signal 10 (SIGUSR1), then go on with it
     app escape        step out of the watch without any right, then read refused files again
     app remount       the same with new mounts, which needs CAP_SYS_ADMIN
     app names         files whose names are not plain text, and a changed root folder
     app many <n>      make n files, faster than a watch that does not read can keep up */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

static void say(const char *what, const char *path, int ok) {
    printf("app: %s %s: %s\n", what, path, ok ? "ok" : strerror(errno));
}

/* Opens, reads or writes a little, closes. `shown` is what is printed in place of the path. */
static void use_as(const char *what, const char *shown, const char *path, int flags) {
    char buf[64];
    int f = open(path, flags, 0644);
    say(what, shown, f >= 0);
    if (f < 0) return;
    if (flags & (O_WRONLY | O_RDWR)) { if (write(f, "hello\n", 6) != 6) say("write", path, 0); }
    else if (read(f, buf, sizeof buf) < 0) say("read", path, 0);
    close(f);
}

static void use(const char *what, const char *path, int flags) { use_as(what, path, path, flags); }

/* Starts a program and waits for it. 126 is this file's own way to say "it did not start". */
static void start(const char *program, const char *argument) {
    int status;
    fflush(stdout);
    pid_t pid = fork();
    if (pid == 0) {
        execl(program, program, argument, (char *)0);
        say("start", program, 0);
        fflush(stdout);
        _exit(126);
    }
    waitpid(pid, &status, 0);
    if (WEXITSTATUS(status) != 126) printf("app: start %s: ended with %d\n", program, WEXITSTATUS(status));
}

static void files(void) {
    struct stat st;
    use("read", "/etc/group", O_RDONLY);           /* from the image's first layer */
    use("read", "/data/from-image", O_RDONLY);              /* from a later layer */
    use("read", "/data/from-image", O_RDONLY);              /* the same again */
    use("make", "/data/new", O_CREAT | O_WRONLY);
    use("read", "/data/new", O_RDONLY);
    use("read", "/data/changed", O_RDONLY);
    use("change", "/data/changed", O_WRONLY);               /* copied up to the container's own layer */
    use("read", "/data/changed", O_RDONLY);
    say("delete", "/data/remade", unlink("/data/remade") == 0);
    use("make", "/data/remade", O_CREAT | O_WRONLY);
    use("read", "/data/old-name", O_RDONLY);
    say("rename", "/data/old-name to new-name", rename("/data/old-name", "/data/new-name") == 0);
    use("read", "/data/soft-link", O_RDONLY);               /* a symbolic link to behind-soft-link */
    use("read", "/data/hard-1", O_RDONLY);
    use("read", "/data/hard-2", O_RDONLY);                  /* the same file under two names */
    use("read", "/data/soon-gone", O_RDONLY);
    say("delete", "/data/soon-gone", unlink("/data/soon-gone") == 0);
    say("look at", "/data/only-looked-at", stat("/data/only-looked-at", &st) == 0);
    use("read", "/data/not-there", O_RDONLY);
    use("read", "/vol/from-host", O_RDONLY);                /* a folder of the host's */
    use("make", "/vol/from-app", O_CREAT | O_WRONLY);
    use("read", "/vol/sub/deeper", O_RDONLY);               /* another mount of the host's below it */
    use("read", "/through-link/plug/from-host", O_RDONLY);  /* the same folder, behind a link in the image */
    use("read", "/with space/from-host", O_RDONLY);
    use("read", "/proc/sys/kernel/ostype", O_RDONLY);       /* runc mounts /proc/sys over itself, read only */
    use("read", "/etc/hosts", O_RDONLY);                    /* under Docker, one file of the host's */
    use("read", "/proc/self/status", O_RDONLY);
    use("read", "/dev/null", O_RDONLY);
    use("make", "/dev/shm/in-memory", O_CREAT | O_WRONLY);
    start("/bin/cat", "/data/for-cat");                     /* a dynamic program: loader and library */
    start("/data/script.sh", 0);                            /* a script: its first line names a program */
}

static void refused(void) {
    struct stat st;
    use("read", "/data/from-image", O_RDONLY);
    use("read", "/data/refuse-read", O_RDONLY);
    use("change", "/data/refuse-change", O_WRONLY);
    use("empty", "/data/refuse-empty", O_WRONLY | O_TRUNC);
    say("is refuse-empty still full?", "", stat("/data/refuse-empty", &st) == 0 && st.st_size > 0);
    use("make", "/data/refuse-new", O_CREAT | O_WRONLY);
    printf("app: does refuse-new exist all the same? %s\n", stat("/data/refuse-new", &st) == 0 ? "yes" : "no");
    use("read", "/vol/refuse-volume", O_RDONLY);
    use("read", "/dev/null", O_RDONLY);
    start("/data/refuse-program", 0);
    start("/bin/cat", "/data/refuse-read");
}

static void read_refused(const char *when) {
    printf("app: %s\n", when);
    use("read", "/data/refuse-read", O_RDONLY);
    use("read", "/vol/refuse-volume", O_RDONLY);
}

/* The same file under a name that no rule refuses. */
static void other_name(const char *path) {
    char text[64] = "";
    int f = open(path, O_RDONLY);
    printf("app: read %s: %s", path, f < 0 ? strerror(errno) : "it says ");
    if (f >= 0 && read(f, text, sizeof text - 1) > 0) printf("%s", text); else printf("\n");
    if (f >= 0) close(f);
}

/* Each mount goes on top of the one before. */
static void new_mounts(void) {
    say("mount", "/data/refuse-read on /data/from-image", mount("/data/refuse-read", "/data/from-image", 0, MS_BIND, 0) == 0);
    other_name("/data/from-image");
    say("mount", "/data again on /new", mount("/data", "/new", 0, MS_BIND, 0) == 0);
    use("read", "/new/refuse-read", O_RDONLY);
    say("mount", "a tmpfs on /new", mount("none", "/new", "tmpfs", 0, 0) == 0);
    use("make", "/new/refuse-in-memory", O_CREAT | O_WRONLY);
    say("mount", "an overlay of /data on /new", mount("none", "/new", "overlay", 0, "lowerdir=/data:/other") == 0);
    use("read", "/new/refuse-read", O_RDONLY);
}

static void escape(void) {
    read_refused("as it was started");
    say("link", "/data/refuse-read as /data/innocent", link("/data/refuse-read", "/data/innocent") == 0);
    other_name("/data/innocent");
    say("make", "new user and mount namespaces", unshare(CLONE_NEWUSER | CLONE_NEWNS) == 0);
    int f = open("/proc/self/uid_map", O_WRONLY);           /* stay user 0 there, where that is allowed */
    if (f >= 0) { say("map", "the user", write(f, "0 0 1", 5) == 5); close(f); }
    read_refused("after that");
    new_mounts();
}

static void names(void) {
    use_as("make", "a name with a line break", "/data/two\nlines", O_CREAT | O_WRONLY);
    use_as("make", "a name that is not UTF-8", "/data/caf\351", O_CREAT | O_WRONLY);
    use_as("make", "a refused name that is not UTF-8", "/data/refuse-\377", O_CREAT | O_WRONLY);
    say("change root to", "/data", chroot("/data") == 0 && chdir("/") == 0);
    use("read", "/from-image", O_RDONLY);
}

static void nothing(int signal) { (void)signal; }

static void wait_then_go(void) {
    char buf[64];
    signal(SIGUSR1, nothing);
    int f = open("/data/early", O_RDONLY);
    say("read", "/data/early", f >= 0);
    fflush(stdout);
    pause();
    /* The watch was set while this program slept. */
    say("go on reading the file that was open", "/data/early", read(f, buf, sizeof buf) > 0);
    use("open again", "/data/early", O_RDONLY);
    use("read", "/data/from-image", O_RDONLY);
    use("read", "/vol/from-host", O_RDONLY);
}

int main(int argc, char **argv) {
    const char *what = argc > 1 ? argv[1] : "";
    if (!strcmp(what, "files")) files();
    else if (!strcmp(what, "refused")) refused();
    else if (!strcmp(what, "wait")) wait_then_go();
    else if (!strcmp(what, "escape")) escape();
    else if (!strcmp(what, "remount")) { read_refused("as it was started"); new_mounts(); }
    else if (!strcmp(what, "names")) names();
    else if (!strcmp(what, "many")) {
        char name[64];
        int made = 0;
        mkdir("/data/many", 0755);
        for (int i = 0; i < atoi(argv[2]); i++) {
            snprintf(name, sizeof name, "/data/many/%d", i);
            int f = open(name, O_CREAT | O_WRONLY, 0644);
            if (f >= 0) { made++; close(f); }
        }
        printf("app: made %d files\n", made);
    }
    return 0;
}
