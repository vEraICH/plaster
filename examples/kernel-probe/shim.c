#define _GNU_SOURCE
#include <sched.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>

/* Returns 0 when the kernel lets this process create the namespaces in flags, else errno. */
int probe_unshare(int flags) {
    if (unshare(flags) == 0) return 0;
    return errno;
}

/* Number of threads in this process, or -1 when /proc cannot be read. */
int probe_thread_count(void) {
    DIR *d = opendir("/proc/self/task");
    if (!d) return -1;
    int n = 0;
    struct dirent *e;
    while ((e = readdir(d)) != NULL) if (e->d_name[0] != '.') n++;
    closedir(d);
    return n;
}
