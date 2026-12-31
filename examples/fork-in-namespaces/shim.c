#include <unistd.h>

/* Replace this process with a shell running script. Returns only on failure.
   In C because Blood will not pass a plain string to C, and building execve's
   argument table in Blood has not been tried yet. */
int probe_exec_sh(const char *script) {
    char *const argv[] = { "sh", "-c", (char *)script, 0 };
    char *const envp[] = { "PATH=/usr/bin:/bin", 0 };
    return execve("/bin/sh", argv, envp);
}
