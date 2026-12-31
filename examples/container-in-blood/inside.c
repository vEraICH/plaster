/* The app that runs inside the container. It is built as one static file, so the container's
   root folder needs nothing else. It reports what it can see from the inside. */
#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    char host[64] = "?";
    gethostname(host, sizeof host);
    printf("inside: I am process %d on host \"%s\"\n", getpid(), host);
    for (int i = 0; i < argc; i++) printf("inside: argument %d is \"%s\"\n", i, argv[i]);

    printf("inside: my root folder holds:");
    DIR *d = opendir("/");
    for (struct dirent *e; d && (e = readdir(d));)
        if (e->d_name[0] != '.') printf(" %s", e->d_name);
    printf("\n");

    char line[128] = "";
    FILE *f = fopen("/etc/motd", "r");
    if (f) { if (!fgets(line, sizeof line, f)) line[0] = 0; fclose(f); line[strcspn(line, "\n")] = 0; }
    printf("inside: /etc/motd says \"%s\"\n", line);

    f = fopen("/etc/shadow", "r");
    printf("inside: the host's /etc/shadow -> %s\n", f ? "opened (bad)" : strerror(errno));
    return 0;
}
