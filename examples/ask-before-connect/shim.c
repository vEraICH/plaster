/* Set-up for the example: a child process whose connect() calls the kernel pauses.
   The supervising loop is in main.blood. This part is in C because it builds a small
   kernel filter program and passes a file descriptor between processes, neither of
   which has been tried in Blood yet. */
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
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

/* Ask the kernel to pause every connect() made by this process and its children. */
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

static void try_connect(const char *ip, int port) {
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    struct sockaddr_in a = { 0 };
    a.sin_family = AF_INET; a.sin_port = htons(port); inet_pton(AF_INET, ip, &a.sin_addr);
    int r = connect(s, (struct sockaddr *)&a, sizeof a);
    dprintf(1, "app: connect %s:%d -> %s\n", ip, port, r ? strerror(errno) : "connected");
    close(s);
}

/* Start the watched child. It tries two connections and exits.
   Returns the descriptor the kernel's questions arrive on, or -1. */
int ask_start_child(int *child_pid) {
    int sp[2];
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, sp)) return -1;
    pid_t pid = fork();
    if (pid < 0) return -1;
    if (pid == 0) {
        close(sp[0]);
        int l = install_filter();
        if (l < 0) _exit(2);
        send_fd(sp[1], l);
        close(l); close(sp[1]);
        try_connect("127.0.0.1", 53);
        try_connect("10.9.9.9", 443);
        _exit(0);
    }
    close(sp[1]);
    int l = recv_fd(sp[0]);
    close(sp[0]);
    *child_pid = pid;
    return l;
}

/* Read the address a paused connect() was given, from the child's memory.
   Returns 0 and fills ip and port (in ordinary byte order) for an IPv4 address. */
int ask_peer_ipv4(int pid, unsigned long addr, unsigned int *ip, unsigned int *port) {
    char path[64];
    struct sockaddr_in a;
    snprintf(path, sizeof path, "/proc/%d/mem", pid);
    int m = open(path, O_RDONLY);
    if (m < 0) return -1;
    ssize_t n = pread(m, &a, sizeof a, (off_t)addr);
    close(m);
    if (n != sizeof a || a.sin_family != AF_INET) return -1;
    *ip = ntohl(a.sin_addr.s_addr);
    *port = ntohs(a.sin_port);
    return 0;
}
