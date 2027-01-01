# plaster run beside runc

Report, 1 January 2027. By a builder, for issue #10. Status: what was run. Nothing here is decided.

## Question

Version 0.0.1 is meant to give the same result as `runc` on a test bundle. `runc` is the runtime Docker normally uses. So: where does `plaster run` already match it, where does it not, and is each difference expected for now or a defect?

## Short answer

**On the test bundle, the program sees the same things under both, and its exit status comes back the same.** It is process 1, with the same hostname, working folder and descriptors, and its own five namespaces. What plaster leaves out is mostly known, and belongs to 0.0.4 and 0.0.5.

**Three of the 25 differences are defects:**

1. When `plaster run` is ended by a signal, the program runs on with nobody watching it: [#104](https://github.com/vEraICH/plaster/issues/104).
2. A program that signals its own process group, as `kill 0` in a script does, kills processes on the host: [#105](https://github.com/vEraICH/plaster/issues/105).
3. The program keeps the groups of whoever started plaster, although the file says group 0: [#109](https://github.com/vEraICH/plaster/issues/109).

[#107](https://github.com/vEraICH/plaster/issues/107) has fixed all three since. The tables below show plaster before that.

On this machine plaster took about a seventh of `runc`'s time. It also does much less.

## What was run

| | |
|---|---|
| plaster | Built with Blood 0.0.28 from `develop` at `f9750a9` |
| `runc` | 1.5.3 |
| Machine | A virtual machine that is thrown away after each run. x86-64, two processors, 4 GB, Linux 6.8, cgroup version 2, no systemd. **The processor is emulated in software (QEMU)**, so everything is slow |
| Rights | root, with every capability |

Two bundles were used. Each run got a fresh copy.

- **The test bundle** from `tests/bundle/`. Its file asks for no mounts. plaster mounts `/proc` anyway and `runc` does not, so the program could not report much under `runc`. For a fair table, `mounts` was given two entries, `/proc` and `/dev`. plaster ignores both entries.
- **The `runc spec` sample**, the file in `plaster/spec_samples/runc-default.json`, with `terminal` set to false and the same test program.

The two scripts are [at the end](#the-scripts). Everything in the tables comes from them.

## What the program sees

The numbers in the last column are those in [the list of differences](#every-difference-and-what-it-is).

| Check | Bundle | plaster | `runc` | Same |
|---|---|---|---|---|
| Process ID inside | Both | 1 | 1 | Yes |
| Hostname | Test | `plaster-test` | `plaster-test` | Yes |
| | Sample | `runc` | `runc` | Yes |
| Entries of `/` | Test | `bin proc` | `bin dev proc` | No (1) |
| | Sample | `bin proc` | `bin dev proc sys` | No (1) |
| Process entries in `/proc` | Both | 1 | 1 | Yes |
| Exit status | Both | 0 | 0 | Yes |
| Left on the host: processes, mounts, cgroups, hostname | Both | Nothing | Nothing | Yes |
| Left on the host: folders | Both | Nothing | The empty folder `/run/runc`, after the first run | No (2) |
| Left in the bundle | Test | Nothing | An empty `rootfs/dev` | No (1) |
| | Sample | Nothing | An empty `rootfs/dev` and `rootfs/sys` | No (1) |
| New namespaces | Both | pid, network, ipc, uts, mount | The same five | Yes |
| Working folder | Test | `/bin` | `/bin` | Yes |
| | Sample | `/` | `/` | Yes |
| Environment | Both | The two entries of the file | The same, and `HOME=/` | No (3) |
| Open descriptors | Both | 0, 1, 2 | 0, 1, 2 | Yes |
| What those three are | Test | The caller's own files | Pipes to `runc` | No (4) |
| The same, started with 7 and 9 open too | Test | 0, 1, 2 | 0, 1, 2 | Yes |
| The same, started with 0 closed | Test | 0, 1, 2 | 0, 1, 2 | Yes |
| Mounts inside | Test | `/`, `/proc` | `/`, `/proc`, `/dev` | No (1) |
| | Sample | `/`, `/proc` | 20 | No (1) |
| `/proc` mounted with | Both | `nosuid,nodev,noexec` | What the file says, here nothing | No (5) |
| Capabilities | Test | All | All | Yes |
| | Sample | All | The three the file lists | No (6) |
| `NoNewPrivs` | Test | 0 | 0 | Yes |
| | Sample | 0 | 1 | No (6) |
| Most open files, started with 500 | Sample | 500 | 1024, as the file says | No (6) |
| Can write to `/` and `/proc/sys` | Test | Yes | Yes | Yes |
| | Sample | Yes | Neither | No (6) |
| The `lo` network device | Both | Down | Up, with 127.0.0.1 | No (7) |
| Cgroup | Both | The one plaster was started in | Its own, `/c1`, removed afterwards | No (8) |
| Session and process group | Both | The host's | Its own | **No, defect** (9) |
| System call filter | Both | None | None. Neither file asks for one | Yes |

With the test bundle's own file, unchanged, `runc` also gives status 0. It leaves twelve device files and links in `rootfs/dev`, and **refuses to run the same bundle a second time**: `too many levels of symbolic links`. plaster left nothing, and ran its bundle again.

## What the program gets from the caller

These are not in `config.json`. They come from whoever starts the runtime. Each was changed there first, and then looked at from inside. This is the test bundle.

| Changed in the caller | The program, plaster | The program, `runc` |
|---|---|---|
| Group 27, extra groups 4 and 27 | **Group 27, extra groups 4 and 27. Defect** (11) | Group 0, none extra |
| Group 0, extra groups 4 and 27 | **Group 0, extra groups 4 and 27. Defect** (11) | Group 0, none extra |
| `INT` and `USR1` ignored | Both still ignored (12) | Neither |
| `TERM` and `USR2` blocked | Both still blocked (12) | Only `USR2` still blocked |
| `umask` 077 | 077 (12) | 022 |
| Only one processor allowed | One (13) | Both |
| A session keyring with a key in it | The same keyring. The key is found (13) | A new keyring. The key is not found |
| Standard input is a folder of the host | The folder. The program can read the host's files in it (4) | A pipe. `Not a directory` |
| A terminal | The caller's terminal is also the program's (9) | The program has none |
| Nice value, scheduling policy, disk priority | Passed on | The same |
| Limit on open files, when the file sets none | Passed on | The same |
| Out-of-memory score | Passed on | The same |
| A capability that was given up, secure bits, `NoNewPrivs` | Passed on | The same |
| Fixed memory addresses, timer slack, huge pages off, core dump filter | Passed on | The same |
| Login user (`/proc/self/loginuid`) | Passed on | The same |

The caller's environment does not reach the program under either.

## How it ends

| The program | plaster | `runc` |
|---|---|---|
| Exits with 7 | 7 | 7 |
| The same, and plaster was started with `CHLD` ignored | 7 | 7 |
| Ends by signal 11 | 139 | 139 |
| Exits with 3 and leaves a process behind | 3. That process is gone too | The same |
| Is missing, looked for in `PATH` | 127, `program not found: nothere` | 1, `exec: "nothere": executable file not found in $PATH` |
| Is missing, given by path | 127, `program not found: /bin/nothere` | 1, `stat /bin/nothere: no such file or directory` |
| Is a file without the right to run | 126, `cannot run /bin/text: EACCES` | 1, `permission denied` |
| Is a folder | 126, `cannot run /bin: EACCES` | 1, `is a directory` |
| Is not a program | 126, `it is not a program this machine can run` | 255, `exec format error` |
| Is a script whose interpreter is missing | 126, `it is there, but the loader or interpreter it needs is not` | 255, `no such file or directory` |

| A signal reaches the runtime while the program runs | plaster | `runc` |
|---|---|---|
| `TERM`. The program catches it and exits with 5 | 143. **The program runs on** | The program gets it. 5 |
| `TERM`. The program is a plain `sleep` and does not catch it | 143. **The program runs on** | After three seconds both are still there |
| `INT`. The program is a shell | 130. **The program runs on** | The program ends too. 130 |
| `KILL` | 137. The program runs on | The same |
| The program sends `TERM` to its own process group | **plaster, the shell that started it and a process beside it are killed** | Only the container gets it |

So `runc` does not always stop the program either. The program is process 1 of its own namespace, and the kernel drops a `TERM` that process 1 does not catch. But `runc` stays and goes on waiting, so nothing is left alone.

## What each refuses

| The bundle | plaster | `runc` |
|---|---|---|
| `rootfs` is a link out of the bundle | Follows it and runs | 1, `invalid rootfs: not an absolute path, or a symlink` |
| `rootfs` is a link inside the bundle | Follows it and runs | 1, the same words |
| `rootfs` is a link to `/` | 125, `cannot swap the root folder: EBUSY` | 1, the same words |
| `rootfs` is missing | 125, with the path and `ENOENT` | 1, with the path and `no such file or directory` |
| No `proc` folder in the root folder | 125, and says it must be there | Makes it and runs |
| The working folder is missing | 125, `cannot enter process.cwd, /no/folder: ENOENT` | Makes it and runs |
| The working folder is `bin`, with no `/` in front | Runs in `/bin` | 1, `Cwd must be an absolute path` |
| Asks for a `cgroup` namespace | 125, cannot create it yet | Runs |
| Asks for user 1000 | 125, cannot yet | Runs |
| Asks to join a network namespace | 125, cannot yet | Runs |
| No `network` namespace | Runs in the host's | The same |
| No `mount` namespace | 125, it would change the host | Runs, and **leaves three mounts on the host** |
| No `pid` namespace | 125, it would show the host's processes | Runs |
| A hostname and no `uts` namespace | 125, it would rename the host | 1, `unable to set hostname without a private UTS namespace` |
| No `config.json`, or a broken one, or no `process.args` | 125, and says which | 1, and says which |
| No `ociVersion` | 125, and says so | Runs |
| A namespace type listed twice | Runs | 1, `duplicated ns` |
| An environment entry with no name, `=noname` | Runs | 1, `name cannot be empty` |
| `PATH` is `.`, and the program is in the working folder | Runs | 1, `cannot run executable found relative to current directory` |

| The file sets | plaster | `runc` |
|---|---|---|
| The same name twice in `process.env` | Passes both on | Passes only the last on |
| `PATH=/none`, then `PATH=/bin` | 127, `program not found: inside` | Runs it |
| `domainname` | Ignores it, and says nothing | Applies it |
| `process.user.umask` | Ignores it, and says nothing | Applies it |
| `hostname` as an empty text | Empties the hostname | Leaves the host's name |

## The two questions from pull request 66

**A `rootfs` that is a link out of the bundle.** `runc` refuses it, and any other link there, even to a folder in the same bundle. plaster follows it and says nothing. Since #107 plaster refuses it too.

**The host's path in `/proc/self/mountinfo`.** Both show it, in the same way. The line for `/` names the root folder's path inside its file system: `/plaster/rootfs` and `/runc/rootfs` here, where the bundles were in a file system of their own. plaster shows no more than `runc` does.

## Every difference, and what it is

There are 25. Three are defects, and 22 are expected for now. "Expected" means that plaster was asked to do so, or that a version or an issue covers it, unless the row says that nothing does. What the architect decided on 1 January 2027 is in [the Orchestrator log](https://github.com/vEraICH/plaster/issues/85) and in #107.

| | Difference | Expected for now, or a defect |
|---|---|---|
| 1 | No mounts except `/proc`, and no `/dev` | Expected: the mounts and devices are 0.0.4, and since #63 plaster warns about the mounts |
| 2 | `runc` leaves `/run/runc`, where it keeps its records | Expected: plaster keeps no records yet. That is #93 |
| 3 | No `HOME` when the file does not set it | Expected: #9 asks for exactly the environment in the file |
| 4 | Descriptors 0, 1 and 2 are the caller's own, not pipes. If one is a host folder, the program can read that folder | Expected: #9 asks that the program finds exactly these three open. Whoever starts plaster chooses them |
| 5 | `/proc` is always mounted, even when the file does not ask, and with its own options | Expected: #9 was built so until mounts are read. The options are stricter than `runc`'s |
| 6 | Capabilities, `noNewPrivileges`, limits, read-only root, masked and read-only paths are not applied | Expected: since #63 plaster warns. Capabilities and the paths are 0.0.5. The read-only root, limits and `noNewPrivileges` have no issue yet that applies them |
| 7 | `lo` is down, so a program cannot talk to itself on 127.0.0.1 | Expected: #9 says an empty network namespace is correct for now. The architect put it in 0.0.4 |
| 8 | No cgroup of its own | Expected: 0.0.4 |
| 9 | The program is in the host's session and process group, and keeps the caller's terminal | **Defect**: [#105](https://github.com/vEraICH/plaster/issues/105). An ordinary script can kill host processes by accident. #107 fixed it |
| 10 | A signal that ends plaster leaves the program running | **Defect**: [#104](https://github.com/vEraICH/plaster/issues/104). `runc` passes the signal on and keeps waiting. For `KILL` the two were the same. #107 fixed it, and now plaster's program ends with a `KILL` of plaster too, unless it changed its user |
| 11 | The caller's group and extra groups pass to the program | **Defect**: [#109](https://github.com/vEraICH/plaster/issues/109). The file says group 0, and plaster itself refuses a file that says any other. Yet the program runs with another. #107 fixed it |
| 12 | Ignored and blocked signals and the `umask` pass from the caller to the program | Expected: the architect put both in 0.0.3, where `create` decides in full what a program inherits |
| 13 | The allowed processors and the session keyring pass from the caller to the program | Expected: neither is in the file. They belong to the same decision in 0.0.3. No issue names them yet |
| 14 | A name that is twice in `process.env` is passed on twice, and the first `PATH` is used | Expected until #107: #9 asks for exactly the environment in the file. But it can decide whether the program runs, so with #107 the last one wins, for the program and for plaster's own search |
| 15 | `domainname` and `process.user.umask` were ignored silently at `f9750a9` | Expected: since #63 plaster warns about both |
| 16 | 125, 126 and 127, where `runc` uses 1 and 255 | Expected: plaster chose the numbers `docker run` uses |
| 17 | Other words in the messages | Expected for `plaster run`. Docker reads some of `runc`'s words, and #94 and #96 ask for those |
| 18 | A `rootfs` that is a link is followed | Expected until #107, which refuses it |
| 19 | A `process.cwd` without a `/` in front is accepted, and counted from `/` | Expected until #107, which refuses it. The specification asks for an absolute path |
| 20 | A missing `proc` or working folder is refused, where `runc` makes it | Expected: plaster does not write into the bundle, and says what is missing |
| 21 | `cgroup` namespace, other users, and joining a namespace are refused | Expected: plaster says so. The `cgroup` namespace is 0.0.4. The other two have no issue yet |
| 22 | No `mount` or no `pid` namespace is refused | Expected: on purpose, to protect the host. `runc` left mounts behind here |
| 23 | A file with no `ociVersion` is refused | Expected: the specification requires it. `runc` is looser |
| 24 | A namespace type listed twice, an environment entry with no name, and `PATH=.` are accepted | Expected: harmless here. No issue covers them |
| 25 | An empty `hostname` empties the name | Expected: plaster does what the file says. No issue covers it |

**The `runc spec` file.** `runc spec` looks at the machine it runs on. On cgroup version 2 it adds the `cgroup` namespace, and plaster refuses that file. The sample in the repository does not have it, and runs. The architect has decided to keep refusing it until 0.0.4, and the README says so.

## Times

From start to exit, in milliseconds. Each number is the median of 30 runs, taken in turns (plaster, `runc`, nothing, plaster, ...), after five warm-up runs of each. "Nothing" is `/bin/true`, started in the same way.

**The machine is emulated, so these numbers only compare the two there. They say nothing about a real machine.**

| Set | Bundle | plaster | `runc` | Nothing |
|---|---|---|---|---|
| A | Test bundle, two mounts | 124.5 | 907 | 54 |
| A | Sample | 132.5 | 980.5 | 59 |
| B | Test bundle, two mounts | 109 | 792.5 | 47 |
| B | Sample | 117.5 | 871 | 48.5 |
| C | Test bundle, two mounts | 96 | 709.5 | 42 |
| C | Sample | 101 | 752.5 | 41.5 |

Each set is from a fresh machine. During set A nothing else was running beside it. During set B that was not watched. During set C another emulated machine was. Sets A and B are from `42240aa`, before #68 was fixed, and set C from `f9750a9`.

The two do not do the same work. `runc` makes a cgroup, sets up `/dev` and every mount of the sample, and keeps a record of the container. plaster does none of that yet, so this is not a promise about later versions.

## What was not compared

- A real machine, ARM, and a kernel older than 5.9.
- A machine with systemd, AppArmor or SELinux, and cgroup version 1.
- A terminal that the file asks for, and Ctrl-C typed in one. Signals were sent with `kill`.
- `runc` as an ordinary user, and user namespaces.
- `runc create` and `runc start`. plaster has no such commands yet.
- Settings in neither file: system call filters, hooks, `sysctl`, resource limits, device rules.
- Other things a caller can change: a system call filter, a time namespace, a memory policy, real-time scheduling.
- A root folder made of layers, and a real image.
- Memory use, and many containers at once.

## The scripts

Both need root, a C compiler with a static libc, `jq`, `runc`, and a static `busybox`. `compare.sh` also needs the usual tools of `util-linux` and `/dev/pts`. **Use a virtual machine that is thrown away afterwards.** They refuse to start without `THROWAWAY=yes`, and that word is the only check. Build plaster first, as in the [README](../../README.md#building).

`compare.sh`:

```bash
#!/bin/bash
# Runs the same bundles with plaster and with runc, and prints what each does.
# usage: sudo env THROWAWAY=yes P=/path/to/plaster-bin REPO=/path/to/plaster bash compare.sh [part]
# The parts are inside, caller, start, file, root, refuse and signals. Without one, all of them run.
# It starts containers as root. Use a virtual machine that is thrown away afterwards.
[ "${THROWAWAY:-}" = yes ] || { echo "Only in a machine that is thrown away afterwards." >&2; exit 2; }
W=$(mktemp -d); mount -t tmpfs tmpfs "$W"; mount --make-rshared /   # shared, as systemd does
mountpoint -q /sys/fs/cgroup || mount -t cgroup2 none /sys/fs/cgroup
sh "$REPO/tests/bundle/make.sh" "$W/base" || exit 1
cp "$(command -v busybox)" "$W/base/rootfs/bin/busybox"             # a static busybox
for a in sh cat grep ls ip sleep touch; do ln -s busybox "$W/base/rootfs/bin/$a"; done

# The three starting points. TEST is the test bundle as it is. MOUNTS adds the two mounts runc does
# not make by itself. SAMPLE is the file `runc spec` writes, without a terminal.
TEST=$W/base/config.json; MOUNTS=$W/mounts.json; SAMPLE=$W/sample.json
jq '.mounts=[{destination:"/proc",type:"proc",source:"proc"},{destination:"/dev",type:"tmpfs",source:"tmpfs"}]' "$TEST" > "$MOUNTS"
jq '.process.terminal=false' "$REPO/plaster/spec_samples/runc-default.json" > "$SAMPLE"

# make <file> <jq filter>: a fresh bundle for each runtime, changed by the filter.
make() { for r in plaster runc; do
    grep -o "$W/$r/[^ ]*" /proc/self/mountinfo | sort -r | xargs -r umount -l      # what a run left mounted
    rm -rf "${W:?}/$r"; mkdir "$W/$r"; cp -a "$W/base/." "$W/$r"; jq "$2" "$1" > "$W/$r/config.json"; done; }
# start <runtime>: replaces the shell with that runtime on its bundle.
command_of() { if [ "$1" = plaster ]; then CMD=("$P" run "$W/plaster"); else CMD=(runc run -b "$W/runc" c1); fi; }
start() { command_of "$1"; exec $WITH "${CMD[@]}"; }
host() { hostname; cut -d' ' -f4- /proc/self/mountinfo; find /sys/fs/cgroup -type d; find /run/runc 2>/dev/null; (cd "$W/$1" && find . -xdev); ps -eo args | grep '^sleep\|^inside\|^sh -c'; }
# both <title>: runs both, and prints output, exit status and what changed on the host. FIRST is
# run in the shell before, and WITH goes before the command.
both() { echo; echo "=== $1"; for r in plaster runc; do
    host $r > "$W/before"; echo "--- $r"; (eval "$FIRST"; start $r) </dev/null 2>&1; echo "exit status $?"
    host $r | diff "$W/before" - | grep '^[<>]' | sed 's/^/host: /'; done; FIRST=; WITH=; }
sh_() { printf '.process.args=["sh","-c",%s]' "$(jq -n --arg s "$1" '$s')"; }

SAY=$(sh_ 'echo "ran in $PWD"')   # for the checks where only running or not running matters
part() { [ "${ONLY:-$1}" = "$1" ]; }; ONLY=${1:-}

if part inside; then
make "$TEST" .;   both "the test bundle"
make "$MOUNTS" .; both "the test bundle with /proc and /dev"
for r in plaster runc; do echo "--- $r, the same bundle again"; (start $r) </dev/null 2>&1 | head -2; done
make "$TEST" .; (start runc) </dev/null >/dev/null 2>&1; echo "--- runc, the test bundle a second time"; (start runc) </dev/null 2>&1; echo "exit status $?"
FACTS='grep -E "^(Cap|NoNew|Seccomp:|Groups)" /proc/self/status; grep -E "open files|core" /proc/self/limits; echo "umask $(umask)"; cat /proc/self/cgroup /proc/self/oom_score_adj; cat /proc/self/mountinfo; ls -l /proc/self/ns; ip addr; touch /new && echo "/ can be written"; cat /proc/sys/kernel/domainname > /proc/sys/kernel/domainname && echo "/proc/sys can be written"; echo "group, session: $(cut -d" " -f6,5 /proc/1/stat)"; echo "keys: $(grep -c . /proc/keys)"; ls /dev'
make "$MOUNTS" "$(sh_ "$FACTS")"; both "more facts, the test bundle with /proc and /dev"
make "$SAMPLE" "$(sh_ "$FACTS")"; FIRST='ulimit -n 500'; both "more facts, the runc spec sample, started with 500 open files allowed"
make "$SAMPLE" '.process.args=["inside"]'; both "the runc spec sample"
make "$SAMPLE" '.process.args=["inside"] | .linux.namespaces += [{type:"cgroup"}]'; both "the sample as runc writes it on cgroup version 2"

make "$MOUNTS" .; FIRST="exec 7</etc/hostname 9</"; both "started with descriptors 7 and 9 open"
make "$MOUNTS" .; FIRST="exec 0<&-"; both "started with standard input closed"
make "$MOUNTS" .; WITH="env --ignore-signal=INT,USR1 --block-signal=TERM,USR2"; both "started with INT and USR1 ignored, TERM and USR2 blocked"
make "$MOUNTS" "$(sh_ 'umask')"; FIRST="umask 077"; both "started with umask 077"
fi

if part caller; then
# What a program gets from whoever starts the runtime. "caller set" changes its own process and
# then becomes another program. "caller show" prints what it finds.
cat > "$W/caller.c" <<'C'
#define _GNU_SOURCE
#include <fcntl.h>
#include <sched.h>
#include <stdio.h>
#include <string.h>
#include <sys/personality.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/syscall.h>
#include <unistd.h>
static void put(const char *path, const char *text) {
    int f = open(path, O_WRONLY); if (f < 0 || write(f, text, strlen(text)) < 0) perror(path); close(f); }
static void get(const char *path) {
    char b[4096]; int f = open(path, O_RDONLY), n = f < 0 ? 0 : read(f, b, 4095); b[n > 0 ? n : 0] = 0;
    b[strcspn(b, "\n")] = 0; printf("%s: %s\n", path, b); }
int main(int n, char **a) {
    if (n > 2) {
        put("/proc/self/oom_score_adj", "300"); put("/proc/self/loginuid", "1234"); put("/proc/self/coredump_filter", "0x1");
        struct rlimit files = {500, 600}; setrlimit(RLIMIT_NOFILE, &files);
        setpriority(PRIO_PROCESS, 0, 5); syscall(SYS_ioprio_set, 1, 0, 2 << 13 | 7);
        struct sched_param none = {0}; sched_setscheduler(0, SCHED_BATCH, &none);
        cpu_set_t one; CPU_ZERO(&one); CPU_SET(0, &one); sched_setaffinity(0, sizeof one, &one);
        personality(ADDR_NO_RANDOMIZE); prctl(PR_SET_TIMERSLACK, 77777); prctl(PR_SET_THP_DISABLE, 1, 0, 0, 0);
        prctl(PR_CAPBSET_DROP, 25 /* CAP_SYS_TIME */); prctl(PR_SET_SECUREBITS, 4 /* no setuid fixup */);
        prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0);
        syscall(SYS_keyctl, 1 /* join a new session keyring */, "callers-keys"); syscall(SYS_add_key, "user", "secret", "x", 1, -3);
        execvp(a[2], a + 2); perror(a[2]); return 99;
    }
    cpu_set_t set; sched_getaffinity(0, sizeof set, &set); struct rlimit l; getrlimit(RLIMIT_NOFILE, &l); char d[256] = "none";
    printf("processors: %d\nnice: %d\npolicy: %d\n", CPU_COUNT(&set), getpriority(PRIO_PROCESS, 0), sched_getscheduler(0));
    printf("disk priority: %ld\npersonality: %x\ntimer slack: %d\n", syscall(SYS_ioprio_get, 1, 0), personality(0xffffffff), prctl(PR_GET_TIMERSLACK));
    printf("huge pages off: %d\nsecure bits: %d\nno new privileges: %d\n", prctl(PR_GET_THP_DISABLE, 0, 0, 0, 0), prctl(PR_GET_SECUREBITS), prctl(PR_GET_NO_NEW_PRIVS, 0, 0, 0, 0));
    printf("open files: %ld %ld\nmay set the time: %d\n", (long)l.rlim_cur, (long)l.rlim_max, prctl(PR_CAPBSET_READ, 25));
    syscall(SYS_keyctl, 6 /* describe */, -3, d, sizeof d); printf("session keyring: %s\n", d);
    printf("the caller's key: %s\n", syscall(SYS_keyctl, 10 /* search */, -3, "user", "secret", 0) > 0 ? "found" : "not found");
    get("/proc/self/oom_score_adj"); get("/proc/self/loginuid"); get("/proc/self/sessionid"); get("/proc/self/coredump_filter"); return 0;
}
C
cc -static -o "$W/base/rootfs/bin/caller" "$W/caller.c" || exit 1
make "$MOUNTS" '.process.args=["caller","show"]'; both "what is usual here"
make "$MOUNTS" '.process.args=["caller","show"]'; WITH="$W/base/rootfs/bin/caller set"; both "started by a caller that changed all of these"
IDS='grep -E "^(Uid|Gid|Groups)" /proc/self/status'
make "$MOUNTS" "$(sh_ "$IDS")"; WITH="setpriv --regid 27 --groups 4,27"; both "started with group 27 and extra groups 4 and 27"
make "$MOUNTS" "$(sh_ "$IDS")"; WITH="setpriv --groups 4,27"; both "started with group 0 and extra groups 4 and 27"
make "$MOUNTS" "$(sh_ 'ls -l /proc/self/fd/0 /proc/self/fd/1; cat /proc/self/fd/0/hostname')"; FIRST="exec 0</etc"; both "standard input is the folder /etc of the host"
make "$MOUNTS" "$(sh_ 'echo "terminal of process 1: $(cut -d" " -f7 /proc/1/stat)"; ls -l /proc/self/fd/0')"
for r in plaster runc; do echo "--- $r, started from a terminal"; command_of $r; script -qec "${CMD[*]}" /dev/null </dev/null; done
fi

if part start; then
make "$MOUNTS" '.process.args=["inside","--exit","7"]'; both "exits with 7"
make "$MOUNTS" "$(sh_ 'exit 7')"; WITH="env --ignore-signal=CHLD"; both "exits with 7, started with CHLD ignored"
make "$MOUNTS" '.process.args=["inside","--crash"]'; both "ends by signal 11"
make "$MOUNTS" "$(sh_ 'sleep 1000 & exit 3')"; both "leaves a process behind and exits with 3"
make "$MOUNTS" '.process.args=["nothere"]'; both "a missing program, looked for in PATH"
make "$MOUNTS" '.process.args=["/bin/nothere"]'; both "a missing program, by path"
make "$MOUNTS" '.process.args=["/bin/text"]'; for r in plaster runc; do echo hello > "$W/$r/rootfs/bin/text"; done; both "a file that may not be run"
for r in plaster runc; do chmod +x "$W/$r/rootfs/bin/text"; done; both "a file that is not a program"
make "$MOUNTS" '.process.args=["/bin"]'; both "a folder"
make "$MOUNTS" '.process.args=["/bin/script"]'; for r in plaster runc; do printf '#!/no/shell\n' > "$W/$r/rootfs/bin/script"; chmod +x "$W/$r/rootfs/bin/script"; done; both "a script whose interpreter is missing"
make "$MOUNTS" '.process.env=["GREETING=x"]'; both "no PATH"
make "$MOUNTS" "$SAY | .process.cwd=\"/no/folder\""; both "a working folder that is missing"
make "$MOUNTS" "$SAY | .process.cwd=\"bin\""; both "a working folder that is not absolute"
make "$MOUNTS" '.process.env+=["HOME=/home/me","GREETING=again"]'; both "HOME set, and one name twice"
make "$MOUNTS" "$SAY"; for r in plaster runc; do rmdir "$W/$r/rootfs/proc"; done; both "no proc folder in the root folder"
fi

if part file; then
make "$MOUNTS" '.process.env=["PATH=/none","PATH=/bin"]'; both "PATH twice, and only the last finds the program"
make "$MOUNTS" "$SAY"' | .process.env+=["=noname"]'; both "an environment entry with no name"
make "$MOUNTS" "$SAY"' | .process.env=["PATH=."]'; both "PATH is ."
make "$MOUNTS" "$(sh_ 'cat /proc/sys/kernel/domainname')"' | .domainname="plaster.test"'; both "domainname is set"
make "$MOUNTS" "$(sh_ 'umask')"' | .process.user.umask=63'; both "process.user.umask is set, to 077"
make "$MOUNTS" "$(sh_ 'echo "hostname: $(cat /proc/sys/kernel/hostname)"')"' | .hostname=""'; both "hostname is empty"
make "$MOUNTS" "$SAY | del(.ociVersion)"; both "no ociVersion"
make "$MOUNTS" "$SAY"' | .linux.namespaces+=[{type:"ipc"}]'; both "a namespace type listed twice"
fi

if part root; then
make "$MOUNTS" .; for r in plaster runc; do mv "$W/$r/rootfs" "$W/$r-outside"; ln -s "$W/$r-outside" "$W/$r/rootfs"; done; both "rootfs is a link out of the bundle"; rm -rf "$W"/*-outside
make "$MOUNTS" .; for r in plaster runc; do mv "$W/$r/rootfs" "$W/$r/real"; ln -s real "$W/$r/rootfs"; done; both "rootfs is a link inside the bundle"
make "$MOUNTS" .; for r in plaster runc; do rm -r "$W/$r/rootfs"; ln -s / "$W/$r/rootfs"; done; both "rootfs is a link to /"
make "$MOUNTS" '.root.path="missing"'; both "rootfs is missing"
fi

if part refuse; then
no() { printf '.linux.namespaces |= map(select(.type != "%s"))' "$1"; }
make "$MOUNTS" "$SAY | $(no network)"; both "no network namespace asked for"
make "$MOUNTS" "$SAY | $(no mount)"; both "no mount namespace asked for"
make "$MOUNTS" "$SAY | $(no pid)"; both "no pid namespace asked for"
make "$MOUNTS" "$SAY | $(no uts)"; both "hostname without a uts namespace"
make "$MOUNTS" "$SAY | .process.user={uid:1000,gid:1000}"; both "user 1000"
make "$MOUNTS" "$SAY"' | .linux.namespaces |= map(if .type=="network" then .path="/proc/1/ns/net" else . end)'; both "join a network namespace"
make "$MOUNTS" .; for r in plaster runc; do rm "$W/$r/config.json"; done; both "no config.json"
make "$MOUNTS" .; for r in plaster runc; do echo '{' > "$W/$r/config.json"; done; both "config.json is broken"
make "$MOUNTS" 'del(.process.args)'; both "no process.args"
fi

if part signals; then
# A signal sent to the runtime while the program runs. The program ends with 5 when TERM reaches it.
CATCHES="$(sh_ 'trap "echo the program got TERM; exit 5" TERM; while :; do sleep 1; done')"
signal() { echo; echo "=== $1 is sent to the runtime, and the program $2"; make "$MOUNTS" "$3"
    for r in plaster runc; do echo "--- $r"; WITH="env --default-signal=INT,TERM"; (start $r) </dev/null 2>&1 & pid=$!
        until app=$(pgrep -f "$4"); do sleep 1; done; sleep 2; kill -$1 $pid; sleep 3
        kill -0 $pid 2>/dev/null && echo "after 3 seconds: the runtime is still there"
        kill -0 $app 2>/dev/null && echo "after 3 seconds: the program is still there, its parent is process $(ps -o ppid= -p $app)"
        kill -KILL $app 2>/dev/null; wait $pid 2>/dev/null; echo "exit status $?"; runc delete -f c1 2>/dev/null; WITH=; done; }
signal TERM "catches it" "$CATCHES" '^sh -c trap'
signal TERM "does not catch it" '.process.args=["sleep","1000"]' '^sleep 1000'
signal INT "is a shell" "$CATCHES" '^sh -c trap'
signal KILL "is a shell" "$CATCHES" '^sh -c trap'
# A program that signals its own process group, as a script does with "kill 0". The neighbour is a
# process on the host, started by the same shell as the runtime.
echo; echo "=== the program sends TERM to its own process group"
make "$MOUNTS" "$(sh_ 'trap "" TERM; kill -TERM 0; echo "the program goes on"')"
for r in plaster runc; do echo "--- $r"; command_of $r
    setsid -w bash -c 'trap "echo the shell on the host got TERM" TERM; sleep 1000 & n=$!; "$@" </dev/null; echo "exit status $?"; sleep 1
        if kill -0 $n 2>/dev/null; then echo "the neighbour is still there"; kill $n; else echo "the neighbour was killed"; fi' x "${CMD[@]}" 2>&1; done
fi
umount -l "$W"; rmdir "$W"
```

`times.sh`:

```bash
#!/bin/bash
# Start-to-exit times of plaster and runc on the same bundles, taken in turns.
# usage: sudo env THROWAWAY=yes P=/path/to/plaster-bin REPO=/path/to/plaster bash times.sh [runs]
[ "${THROWAWAY:-}" = yes ] || { echo "Only in a machine that is thrown away afterwards." >&2; exit 2; }
W=$(mktemp -d); mount -t tmpfs tmpfs "$W"; N=${1:-30}
mountpoint -q /sys/fs/cgroup || mount -t cgroup2 none /sys/fs/cgroup
sh "$REPO/tests/bundle/make.sh" "$W/mounts" && cp -a "$W/mounts" "$W/sample"
jq '.mounts=[{destination:"/proc",type:"proc",source:"proc"},{destination:"/dev",type:"tmpfs",source:"tmpfs"}]' "$REPO/tests/bundle/config.json" > "$W/mounts/config.json"
jq '.process.terminal=false | .process.args=["inside"]' "$REPO/plaster/spec_samples/runc-default.json" > "$W/sample/config.json"
# one <name> <command>: runs it, and keeps the time in milliseconds. A failed run ends the script.
one() { local t=$EPOCHREALTIME name=$1; shift; "$@" </dev/null >/dev/null 2>&1 || { echo "$name failed: $*"; exit 1; }
    local e=$EPOCHREALTIME; echo $(( (${e/./} - ${t/./}) / 1000 )) >> "$W/$name"; }
for b in mounts sample; do
    for i in $(seq -4 "$N"); do                    # the first five of each are for warming up
        one $b-plaster "$P" run "$W/$b"; one $b-runc runc run -b "$W/$b" c1; one $b-nothing /bin/true
    done
    for r in plaster runc nothing; do tail -n +6 "$W/$b-$r" | sort -n | awk -v n="$b $r" '{a[NR]=$1} END {m=NR%2?a[(NR+1)/2]:(a[NR/2]+a[NR/2+1])/2; print n ": runs " NR ", median " m " ms, fastest " a[1] ", slowest " a[NR]}'; done
done
umount -l "$W"; rmdir "$W"
```
