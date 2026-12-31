/* Measures what it costs to have the kernel pause connect() and ask a supervisor.
   Build: cc -O2 -o connect_cost connect_cost.c      Run as root: ./connect_cost 20000 */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <poll.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int send_fd(int sock, int fd) {
    char c = 0, buf[CMSG_SPACE(sizeof(int))];
    struct iovec io = { &c, 1 };
    struct msghdr m = { 0 };
    m.msg_iov = &io; m.msg_iovlen = 1; m.msg_control = buf; m.msg_controllen = sizeof buf;
    struct cmsghdr *cm = CMSG_FIRSTHDR(&m);
    cm->cmsg_level = SOL_SOCKET; cm->cmsg_type = SCM_RIGHTS; cm->cmsg_len = CMSG_LEN(sizeof(int));
    memcpy(CMSG_DATA(cm), &fd, sizeof(int));
    return sendmsg(sock, &m, 0) == 1 ? 0 : -1;
}
static int recv_fd(int sock) {
    char c, buf[CMSG_SPACE(sizeof(int))];
    struct iovec io = { &c, 1 };
    struct msghdr m = { 0 };
    m.msg_iov = &io; m.msg_iovlen = 1; m.msg_control = buf; m.msg_controllen = sizeof buf;
    if (recvmsg(sock, &m, 0) != 1) return -1;
    int fd; memcpy(&fd, CMSG_DATA(CMSG_FIRSTHDR(&m)), sizeof(int));
    return fd;
}
static int install_filter(void) {
    struct sock_filter f[] = {
        BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, nr)),
        BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, __NR_connect, 0, 1),
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_USER_NOTIF),
        BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW),
    };
    struct sock_fprog p = { sizeof f / sizeof f[0], f };
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) return -1;
    return syscall(SYS_seccomp, SECCOMP_SET_MODE_FILTER, SECCOMP_FILTER_FLAG_NEW_LISTENER, &p);
}
static int try_connect(const char *ip, int port) {
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    struct sockaddr_in a = { 0 };
    a.sin_family = AF_INET; a.sin_port = htons(port); inet_pton(AF_INET, ip, &a.sin_addr);
    int r = connect(s, (struct sockaddr *)&a, sizeof a);
    int e = r ? errno : 0;
    close(s);
    return e;
}
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }

int main(int argc, char **argv) {
    int loops = argc > 1 ? atoi(argv[1]) : 0;
    if (loops) { /* baseline: no filter */
        double t = now();
        for (int i = 0; i < loops; i++) try_connect("127.0.0.1", 53);
        printf("not watched: %.2f microseconds per connect\n", (now() - t) / loops * 1e6);
        fflush(stdout);
    }
    int sp[2];
    socketpair(AF_UNIX, SOCK_STREAM, 0, sp);
    pid_t pid = fork();
    if (pid == 0) {
        int l = install_filter();
        if (l < 0) { perror("child: install filter"); _exit(2); }
        send_fd(sp[1], l); close(l);
        printf("child: connect 127.0.0.1:53 -> %s\n", strerror(try_connect("127.0.0.1", 53)));
        printf("child: connect 10.9.9.9:443 -> %s\n", strerror(try_connect("10.9.9.9", 443)));
        if (loops) {
            double t = now();
            for (int i = 0; i < loops; i++) try_connect("127.0.0.1", 53);
            printf("watched:     %.2f microseconds per connect\n", (now() - t) / loops * 1e6);
        }
        fflush(stdout);
        _exit(0);
    }
    int l = recv_fd(sp[0]);
    if (l < 0) { fprintf(stderr, "supervisor: no listener\n"); return 2; }
    int asked = 0;
    for (;;) {
        struct pollfd p = { l, POLLIN, 0 };
        if (poll(&p, 1, 200) <= 0) { if (waitpid(pid, 0, WNOHANG) == pid) break; continue; }
        if (p.revents & POLLHUP) break;
        struct seccomp_notif n; memset(&n, 0, sizeof n);
        if (ioctl(l, SECCOMP_IOCTL_NOTIF_RECV, &n)) continue;
        struct sockaddr_in a; char path[64]; int deny = 0;
        snprintf(path, sizeof path, "/proc/%d/mem", n.pid);
        int m = open(path, O_RDONLY);
        if (m >= 0 && pread(m, &a, sizeof a, n.data.args[1]) == sizeof a && a.sin_family == AF_INET) {
            char ip[32]; inet_ntop(AF_INET, &a.sin_addr, ip, sizeof ip);
            deny = strcmp(ip, "127.0.0.1") != 0;
            if (asked++ < 2) fprintf(stderr, "supervisor: pid %d wants %s:%d -> %s\n", n.pid, ip, ntohs(a.sin_port), deny ? "refuse" : "allow");
        }
        if (m >= 0) close(m);
        struct seccomp_notif_resp r; memset(&r, 0, sizeof r);
        r.id = n.id;
        if (deny) r.error = -EPERM; else r.flags = SECCOMP_USER_NOTIF_FLAG_CONTINUE;
        ioctl(l, SECCOMP_IOCTL_NOTIF_SEND, &r);
    }
    waitpid(pid, 0, 0);
    /* The numbers a Blood program needs to declare the same structs and requests. */
    printf("struct sizes: question %zu bytes, answer %zu bytes; requests: receive %lu, send %lu\n", sizeof(struct seccomp_notif), sizeof(struct seccomp_notif_resp), (unsigned long)SECCOMP_IOCTL_NOTIF_RECV, (unsigned long)SECCOMP_IOCTL_NOTIF_SEND);
    return 0;
}
