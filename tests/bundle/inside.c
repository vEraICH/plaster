/* The app in the test bundle. It is one static file, so the root folder needs nothing else. It
   prints what it can see from the inside, one fact on each line, and then ends as it is told to.

   usage: inside [--report FILE] [--exit CODE | --crash] [--catch | --kill-group]

   With --catch it writes "ready" and then each signal it gets, until TERM ends it. With --kill-group
   it sends TERM to its own group of processes, and goes on if it can. */
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <grp.h>
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/personality.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

extern char **environ;

static int by_name(const struct dirent **a, const struct dirent **b) {
    return strcmp((*a)->d_name, (*b)->d_name);
}

static int is_number(const struct dirent *e) { return isdigit((unsigned char)e->d_name[0]); }
static int is_entry(const struct dirent *e) { return strcmp(e->d_name, ".") && strcmp(e->d_name, ".."); }

static void print_root(void) {
    struct dirent **found;
    int n = scandir("/", &found, is_entry, by_name);
    printf("root:");
    for (int i = 0; i < n; i++) printf(" %s", found[i]->d_name);
    printf("\n");
}

static void print_processes(void) {
    struct dirent **found;
    printf("processes: %d\n", scandir("/proc", &found, is_number, by_name));
}

/* Leaves out the descriptor that reading the folder itself needs. */
static void print_descriptors(void) {
    DIR *d = opendir("/proc/self/fd");
    printf("descriptors:");
    for (struct dirent *e; d && (e = readdir(d));)
        if (is_number(e) && atoi(e->d_name) != dirfd(d)) printf(" %s", e->d_name);
    printf("\n");
    if (d) closedir(d);
}

/* Each is a hexadecimal number with one bit for each signal. */
static void print_signals(void) {
    char line[256];
    FILE *f = fopen("/proc/self/status", "r");
    while (f && fgets(line, sizeof line, f)) {
        if (!strncmp(line, "SigIgn:\t", 8)) printf("ignored: %s", line + 8);
        if (!strncmp(line, "SigBlk:\t", 8)) printf("blocked: %s", line + 8);
    }
    if (f) fclose(f);
}

static void print_identity(void) {
    uid_t u[3];
    gid_t g[3], extra[64];
    getresuid(&u[0], &u[1], &u[2]);
    getresgid(&g[0], &g[1], &g[2]);
    printf("session and group: %d %d\n", getsid(0), getpgrp());
    printf("users: %d %d %d\ngroups: %d %d %d\nextra groups:", u[0], u[1], u[2], g[0], g[1], g[2]);
    int n = getgroups(64, extra);
    for (int i = 0; i < n; i++) printf(" %d", extra[i]);
    printf("\n");
}

static void print_mounts(void) {
    char line[4096], place[4096];
    FILE *f = fopen("/proc/self/mountinfo", "r");
    printf("mounts:");
    while (f && fgets(line, sizeof line, f))
        if (sscanf(line, "%*s %*s %*s %*s %4095s", place) == 1) printf(" %s", place);
    printf("\n");
    if (f) fclose(f);
}

static void print_namespaces(void) {
    const char *kinds[] = {"pid", "net", "ipc", "uts", "mnt"};
    for (int i = 0; i < 5; i++) {
        char path[64], link[64] = "";
        snprintf(path, sizeof path, "/proc/self/ns/%s", kinds[i]);
        if (readlink(path, link, sizeof link - 1) < 0) strcpy(link, "?");
        printf("namespace: %s\n", link);
    }
}

static void print_file(const char *name, const char *path) {
    char text[256] = "?";
    FILE *f = fopen(path, "r");
    if (f && !fgets(text, sizeof text, f)) strcpy(text, "?");
    text[strcspn(text, "\n")] = 0;
    printf("%s: %s\n", name, text);
    if (f) fclose(f);
}

/* What a program has from whoever started it, and can only ask for. */
static void print_inherited(void) {
    cpu_set_t set;
    struct rlimit files;
    mode_t mask = umask(0);
    umask(mask);
    CPU_ZERO(&set);
    sched_getaffinity(0, sizeof set, &set);
    getrlimit(RLIMIT_NOFILE, &files);
    printf("umask: %03o\nprocessors: %d\n", mask, CPU_COUNT(&set));
    printf("session keyring: %ld\n", syscall(SYS_keyctl, 0 /* its number */, -3, 0));
    int terminal = open("/dev/tty", O_RDWR);
    printf("terminal: %s\n", terminal < 0 ? "none" : "yes");
    if (terminal >= 0) close(terminal);
    printf("nice: %d\npolicy: %d\n", getpriority(PRIO_PROCESS, 0), sched_getscheduler(0));
    printf("disk priority: %ld\n", syscall(SYS_ioprio_get, 1, 0));
    printf("open files: %ld %ld\n", (long)files.rlim_cur, (long)files.rlim_max);
    printf("may set the time: %d\n", prctl(PR_CAPBSET_READ, 25));
    printf("secure bits: %d\n", prctl(PR_GET_SECUREBITS));
    printf("no new privileges: %d\n", prctl(PR_GET_NO_NEW_PRIVS, 0, 0, 0, 0));
    printf("personality: %x\n", personality(0xffffffff));
    printf("timer slack: %d\n", prctl(PR_GET_TIMERSLACK));
    printf("huge pages off: %d\n", prctl(PR_GET_THP_DISABLE, 0, 0, 0, 0));
    print_file("memory score", "/proc/self/oom_score_adj");
    print_file("core filter", "/proc/self/coredump_filter");
    print_file("login user", "/proc/self/loginuid");
}

/* Blocks the signals and takes them one by one, so that none is lost. It gives up after a minute, so
   that a test that goes wrong leaves nothing running. */
static int catch_signals(int code) {
    const int wanted[] = {SIGHUP, SIGINT, SIGQUIT, SIGUSR1, SIGUSR2, SIGTERM};
    struct timespec minute = {60, 0};
    sigset_t set;
    sigemptyset(&set);
    for (int i = 0; i < 6; i++) sigaddset(&set, wanted[i]);
    sigprocmask(SIG_BLOCK, &set, NULL);
    printf("ready\n");
    for (;;) {
        fflush(stdout);
        int got = sigtimedwait(&set, NULL, &minute);
        if (got < 0 && errno == EINTR) continue; /* It was stopped for a moment. */
        if (got < 0) return 98;
        printf("got: %d\n", got);
        if (got == SIGTERM) return code;
    }
}

int main(int argc, char **argv) {
    int code = 0, crash = 0, catch = 0, kill_group = 0;
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--crash")) crash = 1;
        if (!strcmp(argv[i], "--catch")) catch = 1;
        if (!strcmp(argv[i], "--kill-group")) kill_group = 1;
        if (i + 1 == argc) break;
        if (!strcmp(argv[i], "--report") && !freopen(argv[i + 1], "w", stdout)) return 99;
        if (!strcmp(argv[i], "--exit")) code = atoi(argv[i + 1]);
    }
    char text[4096] = "?";
    printf("pid: %d\n", getpid());
    gethostname(text, sizeof text);
    printf("hostname: %s\n", text);
    printf("folder: %s\n", getcwd(text, sizeof text) ? text : "?");
    for (char **e = environ; *e; e++) printf("env: %s\n", *e);
    print_root();
    print_processes();
    print_descriptors();
    print_signals();
    print_identity();
    print_mounts();
    print_namespaces();
    print_inherited();
    fflush(stdout);
    if (crash) {
        /* Both are volatile, or the compiler may leave the write out. */
        volatile int *volatile nowhere = NULL;
        *nowhere = 1;
    }
    if (kill_group) kill(0, SIGTERM);
    return catch ? catch_signals(code) : code;
}
