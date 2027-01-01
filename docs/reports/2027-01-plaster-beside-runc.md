# plaster run beside runc

Report, 1 January 2027. By a builder, for issue #10. Status: what was run. Nothing here is decided.

## Question

Version 0.0.1 is meant to give the same result as `runc` on a test bundle. `runc` is the runtime Docker normally uses. So: where does `plaster run` already match it, where does it not, and is each difference expected for now or a defect?

## Short answer

**On the test bundle, the program sees the same things under both, and its exit status comes back the same.** It is process 1, with the same hostname, working folder and descriptors, and its own five namespaces. What plaster leaves out is mostly known, and belongs to 0.0.4 and 0.0.5.

**Two differences are defects**, and both are about signals:

1. When `plaster run` is ended by a signal, the program runs on with nobody watching it: [#104](https://github.com/vEraICH/plaster/issues/104).
2. A program that signals its own process group, as `kill 0` in a script does, kills processes on the host: [#105](https://github.com/vEraICH/plaster/issues/105).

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

The test bundle, with the two mounts added. Where the sample differs, the cell says so.

| Check | plaster | `runc` | Same |
|---|---|---|---|
| Process ID inside | 1 | 1 | Yes |
| Hostname | `plaster-test` | `plaster-test` | Yes |
| Entries of `/` | `bin proc` | `bin dev proc` | No (1) |
| Process entries in `/proc` | 1 | 1 | Yes |
| Exit status | 0 | 0 | Yes |
| Left on the host: processes, mounts, cgroups, hostname | Nothing | Nothing | Yes |
| Left in the bundle | Nothing | An empty `rootfs/dev` | No (1) |
| New namespaces | pid, network, ipc, uts, mount | The same five | Yes |
| Working folder | `/bin` | `/bin` | Yes |
| Environment | The two entries of the file | The same, and `HOME=/` | No (2) |
| Open descriptors | 0, 1, 2 | 0, 1, 2 | Yes |
| The same, started with 7 and 9 open too | 0, 1, 2 | 0, 1, 2 | Yes |
| The same, started with 0 closed | 0, 1, 2 | 0, 1, 2 | Yes |
| Mounts inside | `/`, `/proc` | `/`, `/proc`, `/dev`. The sample: 20 | No (1) |
| `/proc` mounted with | `nosuid,nodev,noexec` | What the file says, here nothing | No (3) |
| Capabilities | All | All. The sample: the three it lists | In the sample, no (4) |
| `NoNewPrivs` | 0 | 0. The sample: 1 | In the sample, no (4) |
| Most open files, sample, started with 500 | 500 | 1024, as the file says | No (4) |
| Can write to `/` and `/proc/sys` | Yes | Yes. The sample: neither | In the sample, no (4) |
| The `lo` network device | Down | Up, with 127.0.0.1 | No (5) |
| Cgroup | The one plaster was started in | Its own, `/c1`, removed afterwards | No (6) |
| Session and process group | The host's | Its own | **No, defect** (7) |
| Started with `INT` and `USR1` ignored | Both still ignored | Neither | No (8) |
| Started with `TERM` and `USR2` blocked | Both still blocked | Only `USR2` still blocked | No (8) |
| `umask`, started with 077 | 077 | 022 | No (8) |
| System call filter | None | None. Neither file asks for one | Yes |

With the test bundle's own file, unchanged, `runc` also gives status 0. It leaves twelve device files and links in `rootfs/dev`, and **refuses to run the same bundle a second time**: `too many levels of symbolic links`. plaster left nothing, and ran its bundle again.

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
| `INT` | 130. **The program runs on** | The program ends too. 130 |
| `KILL` | 137. The program runs on | The same |
| The program sends `TERM` to its own process group | **plaster, the shell that started it and a process beside it are killed** | Only the container gets it |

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

## The two questions from pull request 66

**A `rootfs` that is a link out of the bundle.** `runc` refuses it, and any other link there, even to a folder in the same bundle. plaster follows it and says nothing.

**The host's path in `/proc/self/mountinfo`.** Both show it, in the same way. The line for `/` names the root folder's path inside its file system: `/plaster/rootfs` and `/runc/rootfs` here, where the bundles were in a file system of their own. plaster shows no more than `runc` does.

## Every difference, and what it is

The numbers match the first table.

| | Difference | Expected for now, or a defect |
|---|---|---|
| 1 | No mounts except `/proc`, and no `/dev` | Expected: the mounts and devices are 0.0.4, and #63 will warn about the mounts |
| 2 | No `HOME` when the file does not set it | Expected: #9 asks for exactly the environment in the file |
| 3 | `/proc` is always mounted, even when the file does not ask, and with its own options | Expected: #9 was built so until mounts are read. The options are stricter than `runc`'s |
| 4 | Capabilities, `noNewPrivileges`, limits, read-only root, masked and read-only paths are not applied | Expected: #63 will warn. Capabilities and the paths are 0.0.5, the read-only root and the rest have no issue yet |
| 5 | `lo` is down, so a program cannot talk to itself on 127.0.0.1 | Expected: no issue covers it, and the file cannot ask for it. Worth deciding with 0.0.4 |
| 6 | No cgroup of its own | Expected: 0.0.4 |
| 7 | The program is in the host's session and process group | **Defect**: [#105](https://github.com/vEraICH/plaster/issues/105). An ordinary script can kill host processes by accident |
| 8 | Ignored and blocked signals and the `umask` pass from whoever starts plaster to the program | Expected: #68 left what a program inherits as a later design question. No issue covers it |
| 9 | A signal that ends plaster leaves the program running | **Defect**: [#104](https://github.com/vEraICH/plaster/issues/104). `runc` passes the signal on. For `KILL` the two are the same |
| 10 | 125, 126 and 127, where `runc` uses 1 and 255 | Expected: plaster chose the numbers `docker run` uses |
| 11 | Other words in the messages | Expected for `plaster run`. Docker reads some of `runc`'s words, and #94 and #96 ask for those |
| 12 | A `rootfs` that is a link is followed | Expected: the architect kept it in #66, because whoever writes the bundle chooses the root. `runc` is stricter, so it may be worth a second look |
| 13 | A missing `proc` or working folder is refused, where `runc` makes it | Expected: plaster does not write into the bundle, and says what is missing |
| 14 | A working folder with no `/` in front is accepted, counted from `/` | Expected: harmless, since it stays inside the root. The specification asks for an absolute path, so refusing it would be more correct. No issue covers it |
| 15 | `cgroup` namespace, other users, and joining a namespace are refused | Expected: plaster says so. The `cgroup` namespace is 0.0.4. The other two have no issue yet |
| 16 | No `mount` or no `pid` namespace is refused | Expected: on purpose, to protect the host. `runc` left mounts behind here |

**One thing for #63.** `runc spec` looks at the machine it runs on. On cgroup version 2 it adds the `cgroup` namespace, and plaster refuses that file. The sample in the repository does not have it, and runs. "The standard `runc spec` sample" in #63 is true only of the sample in the repository.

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
- A terminal, and Ctrl-C typed in one. Signals were sent with `kill`.
- `runc` as an ordinary user, and user namespaces.
- `runc create` and `runc start`. plaster has no such commands yet.
- Settings in neither file: system call filters, hooks, `sysctl`, resource limits, device rules.
- The kernel's key store: `runc` gives the program a new session keyring. What it sees of the caller's was not looked at.
- A root folder made of layers, and a real image.
- Memory use, and many containers at once.
- Standard input that is a folder of the host, passed on to the program.

## The scripts

Both need root, a C compiler, `jq`, `runc`, and a static `busybox`. **Use a virtual machine that is thrown away afterwards.** They refuse to start without `THROWAWAY=yes`, and that word is the only check. Build plaster first, as in the [README](../../README.md#building).

`compare.sh`:

```bash
#!/bin/bash
# Runs the same bundles with plaster and with runc, and prints what each does.
# usage: sudo env THROWAWAY=yes P=/path/to/plaster-bin REPO=/path/to/plaster bash compare.sh [part]
# The parts are inside, start, root, refuse and signals. Without one, all of them run.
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
for s in TERM INT KILL; do echo; echo "=== $s is sent to the runtime"
    make "$MOUNTS" "$(sh_ 'trap "echo the program got TERM; exit 5" TERM; while :; do sleep 1; done')"
    for r in plaster runc; do echo "--- $r"; WITH="env --default-signal=INT,TERM"; (start $r) </dev/null 2>&1 & pid=$!
        until app=$(pgrep -f '^sh -c trap'); do sleep 1; done; sleep 2; kill -$s $pid; sleep 2
        kill -0 $pid 2>/dev/null && echo "after 2 seconds: the runtime is still there"
        kill -0 $app 2>/dev/null && echo "after 2 seconds: the program is still there, its parent is $(ps -o ppid= -p $app)"
        kill -KILL $app 2>/dev/null; wait $pid 2>/dev/null; echo "exit status $?"; runc delete -f c1 2>/dev/null; WITH=; done; done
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
