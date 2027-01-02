/* Asks the filter it runs under about every call, and prints each answer. No call is ever made.
 *
 *     probe calls        one line for each call: kind, number, two arguments, answer
 *     probe dump <pid>   the filter program of a process, as the kernel holds it
 *
 * How: it starts a child that puts a second filter on top, one that hands every call to a tracer. The
 * kernel asks all filters and takes the strictest answer, and "refuse" is stricter than "ask the
 * tracer". So a refused call comes back with its error, and an allowed one reaches the tracer, which
 * turns it into no call at all. This works for `reboot` as well as for `getpid`. x86-64 only. */
#define _GNU_SOURCE
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/ptrace.h>
#include <sys/syscall.h>
#include <sys/user.h>
#include <sys/wait.h>
#include <unistd.h>

enum { MOST = 20000, ALLOWED = -5000, TRAPPED = -5001, KILLED = -5002 };
struct question { int old; unsigned number; unsigned long a, b; };   /* old: made the 32-bit way */
static struct question ask[MOST];
static int count;
static struct { volatile int at, done; volatile long answer[MOST]; } *shared;

static void add(int old, unsigned number, unsigned long a, unsigned long b) {
    if (count < MOST) ask[count++] = (struct question){ old, number, a, b };
}

static void questions(void) {
    const unsigned x32 = 0x40000000;
    for (unsigned n = 0; n < 600; n++) { add(0, n, 0, 0); add(0, x32 + n, 0, 0); add(1, n, 0, 0); }
    const unsigned far[] = { 1000, 0x3fffffff, 0x7fffffff, 0x80000000, 0xffffffff };
    for (int i = 0; i < 5; i++) { add(0, far[i], 0, 0); add(1, far[i], 0, 0); }
    /* socket, personality, clone, alarm, readahead, unshare: trials.sh has settings that look at their arguments. */
    const unsigned on_64[] = { 41, 135, 56, 37, 187, 272 }, on_32[] = { 359, 136, 120, 27, 225, 310 };
    const unsigned long b[] = { 0, 6, 0x100000001 };
    for (int c = 0; c < 6; c++) for (int j = 0; j < 3; j++) for (int i = 0; i < 120; i++) {
        const unsigned long more[] = { 0x20008, 0xffffffff, 0x1ffffffff, 0x100000003, 0x1200011, 0x10000011 };
        unsigned long a = i < 50 ? i : i < 114 ? 1ul << (i - 50) : more[i - 114];
        add(0, on_64[c], a, b[j]); add(0, x32 + on_64[c], a, b[j]); add(1, on_32[c], a, b[j]);
    }
}

static long make(struct question q) {
    long answer;
    if (q.old) __asm__ volatile("int $0x80" : "=a"(answer) : "a"(q.number), "b"(q.a), "c"(q.b), "d"(0l) : "memory");
    else __asm__ volatile("syscall" : "=a"(answer) : "a"((unsigned long)q.number), "D"(q.a), "S"(q.b), "d"(0l) : "rcx", "r11", "memory");
    return answer;
}

static void child(void) {
    struct sock_filter all[] = { BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_TRACE) };
    struct sock_fprog program = { 1, all };
    ptrace(PTRACE_TRACEME, 0, 0, 0);
    raise(SIGSTOP);
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) || prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program)) _exit(3);
    for (; shared->at < count; shared->at++) shared->answer[shared->at] = make(ask[shared->at]);
    shared->done = 1;
    _exit(0);
}

static int calls(void) {
    int status;
    questions();
    shared = mmap(0, sizeof *shared, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0);
    while (!shared->done) {
        pid_t pid = fork();
        if (pid == 0) child();
        waitpid(pid, &status, 0);
        if (ptrace(PTRACE_SETOPTIONS, pid, 0, PTRACE_O_TRACESECCOMP | PTRACE_O_EXITKILL)) { perror("ptrace"); return 1; }
        ptrace(PTRACE_CONT, pid, 0, 0);
        while (waitpid(pid, &status, 0) == pid && WIFSTOPPED(status)) {
            struct user_regs_struct r;
            int asked = status >> 8 == (SIGTRAP | PTRACE_EVENT_SECCOMP << 8), trapped = WSTOPSIG(status) == SIGSYS;
            if (!shared->done && (asked || trapped)) {
                ptrace(PTRACE_GETREGS, pid, 0, &r);
                if (asked) r.orig_rax = -1;          /* no call */
                r.rax = asked ? ALLOWED : TRAPPED;
                ptrace(PTRACE_SETREGS, pid, 0, &r);
            }
            ptrace(PTRACE_CONT, pid, 0, 0);
        }
        /* A killed child had its answer. The next child goes on from there. */
        if (!shared->done && WIFSIGNALED(status) && WTERMSIG(status) == SIGSYS) shared->answer[shared->at++] = KILLED;
        else if (!shared->done) { fprintf(stderr, "the child ended early: %x\n", status); return 1; }
        if (shared->at >= count) shared->done = 1;
    }
    for (int i = 0; i < count; i++) {
        long n = shared->answer[i];
        struct question q = ask[i];
        printf("%s %u %#lx %#lx ", q.old ? "32-bit" : q.number >> 30 == 1 ? "x32" : "64-bit", q.old ? q.number : q.number & ~0x40000000u, q.a, q.b);
        if (n == ALLOWED) puts("allowed"); else if (n == TRAPPED) puts("trapped"); else if (n == KILLED) puts("killed");
        else printf("error-%ld\n", -n);
    }
    return 0;
}

static int dump(pid_t pid) {
    static struct sock_filter program[4096];
    ptrace(PTRACE_ATTACH, pid, 0, 0);
    waitpid(pid, 0, 0);
    long length = ptrace(0x420c /* PTRACE_SECCOMP_GET_FILTER */, pid, 0l, program);
    if (length < 0) { perror("the filter cannot be read"); return 1; }
    ptrace(PTRACE_DETACH, pid, 0, 0);
    return fwrite(program, sizeof *program, length, stdout) != (size_t)length;
}

int main(int argc, char **argv) {
    if (argc == 2 && !strcmp(argv[1], "calls")) return calls();
    if (argc == 3 && !strcmp(argv[1], "dump")) return dump(atoi(argv[2]));
    fputs("usage: probe calls | probe dump <pid>\n", stderr);
    return 2;
}
