/* For trials.sh: reaches 10.9.9.9 in ways that an ordinary app seldom uses, and says what came of each.
   It must be built static and not as PIE, so that its memory is below 4 GB, where a 32-bit call can
   point: cc -O1 -static -no-pie -o /tmp/probe probe.c */
#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <stdio.h>
#include <sys/socket.h>
#include <unistd.h>

static struct sockaddr_in outside;
static unsigned int list[3];

/* A system call as a 32-bit program makes it. Answers a negative error number when it fails. */
static int call32(int number, unsigned int a, unsigned int b, unsigned int c) {
    int answer;
    __asm__ volatile("int $0x80" : "=a"(answer) : "a"(number), "b"(a), "c"(b), "d"(c) : "memory", "r8", "r9", "r10", "r11");
    return answer;
}

static void say(const char *what, int error) { dprintf(1, "app: %s: %s%d\n", what, error ? "error " : "worked, ", error); }

int main(void) {
    outside.sin_family = AF_INET;
    outside.sin_port = htons(53);
    inet_pton(AF_INET, "10.9.9.9", &outside.sin_addr);
    int s = socket(AF_INET, SOCK_DGRAM, 0);
    unsigned int at = (unsigned int)(unsigned long)&outside;
    struct iovec one = { "x", 1 };
    struct msghdr message = { .msg_name = &outside, .msg_namelen = sizeof outside, .msg_iov = &one, .msg_iovlen = 1 };
    list[0] = s; list[1] = at; list[2] = sizeof outside;

    say("connect", connect(s, (void *)&outside, sizeof outside) ? errno : 0);
    say("connect, a 32-bit call", -call32(362, s, at, sizeof outside));
    say("connect through socketcall, a 32-bit call", -call32(102, 3, (unsigned int)(unsigned long)list, 0));
    say("sendto, without connect", sendto(s, "x", 1, 0, (void *)&outside, sizeof outside) < 0 ? errno : 0);
    say("sendmsg, without connect", sendmsg(s, &message, 0) < 0 ? errno : 0);
    return 0;
}
