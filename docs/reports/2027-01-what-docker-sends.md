# What Docker sends to a runtime

Report, 1 January 2027. By a builder, for issue #70. Status: what was run. Nothing here is decided. The list of tasks at the end is a proposal.

## Question

plaster's commands for 0.0.3 and 0.0.4 must be built from what Docker really does. Nobody had seen it. So: which commands does a real Docker engine call on its runtime, with which arguments, which settings does it ask for, and what does it expect back?

## Short answer

**For a normal run, Docker calls four commands: `create`, `start`, `delete`, and `delete --force`.** It is the same four for `hello-world` and for a shell in `alpine`. `docker stop` and `docker rm -f` add `kill`. **Docker never called `state`**, in 75 recorded calls. Later runs, here and by the reviewer, did not show it either.

The commands are small. The `config.json` is not. It asks for seven kinds of namespace, ten mounts, a system call filter, a device filter, a reduced set of capabilities, and more. When this was recorded, plaster's `develop` branch read seven fields of it and acted on none. `plaster run` has been merged since. It acts on most of those, and would refuse both files, because it cannot create two of the namespaces.

## What was run

The example is [`examples/docker-recorder`](../../examples/docker-recorder/). A shell script is registered with Docker as a runtime. It writes down each call, passes it on to the real `runc`, and gives back `runc`'s exit status.

| | |
|---|---|
| Engine | Docker 29.10.2, containerd 2.4.3, `runc` 1.5.3 |
| Machine | A virtual machine that was thrown away afterwards, in the cloud. x86-64, kernel 6.8, cgroup version 2. No systemd, no AppArmor, no network outside |
| Images | `hello-world`, and `alpine` 3.22. Fetched outside, their digests checked, and loaded with `docker load` |
| Network | Docker's default bridge network worked. The shell in `alpine` saw `eth0` with the address 172.17.0.2 |

**Did the recorder change what it recorded?** The two runs were repeated with plain `runc` and no recorder, watched from outside with `strace`. The arguments of all 8 calls were the same.

In this report, **observed** means it was recorded or seen in the trace. **Read** means it comes from the source code of these versions of Docker and containerd, and was not run. For one library of containerd's, `go-runc`, its newest source was read, not the exact version used.

## Every command, in order

`<id>` is the container's full name, 64 characters. `<bundle>` is `/var/run/docker/containerd/daemon/io.containerd.runtime.v2.task/moby/<id>`.

Every call about a container starts with the same four words and their values, written `GLOBAL` below:

```
--root /var/run/docker/runtime-runc/moby --log <bundle>/log.json --log-format json
```

| `docker run hello-world` | Exit status |
|---|---|
| `GLOBAL create --bundle <bundle> --pid-file <bundle>/init.pid <id>` | 0 |
| `GLOBAL start <id>` | 0 |
| `GLOBAL delete <id>` | 0 |
| `GLOBAL delete --force <id>` | 0 |

| `docker run -it alpine sh` | Exit status |
|---|---|
| `GLOBAL create --bundle <bundle> --pid-file <bundle>/init.pid --console-socket /tmp/pty<number>/pty.sock <id>` | 0 |
| `GLOBAL start <id>` | 0 |
| `GLOBAL delete <id>` | 0 |
| `GLOBAL delete --force <id>` | 0 |

The last `delete --force` comes after the container is already deleted. `runc` prints nothing and exits 0. It comes from a second helper process, and its `--log` path starts with `/run` instead of `/var/run`, which is the same folder.

What else was tried:

| Typed | What Docker called |
|---|---|
| The engine starting | `features`, with no other argument |
| The same, with the recorder as the **default** runtime, and `docker info` | `features`, then `--version` several times |
| `docker stop -t 3` | `kill <id> 15`, three seconds later `kill <id> 9`, then the two deletes |
| `docker start` on a stopped container | `create` and `start` again, with the same `<id>` |
| `docker rm -f` on a running one | `kill <id> 9`, then the two deletes |
| `docker exec` | `exec --process /tmp/runc-process<number> --detach --pid-file <bundle>/<exec id>.pid <id>` |
| `docker exec -it` | The same, with `--console-socket` |
| `docker top` | `ps --format json <id>`. The answer is a list of process numbers, such as `[813]` |
| The engine is killed and started again with `--live-restore` | `ps` on each running container. Seen by the reviewer, not in the runs here |
| `docker pause`, `docker unpause` | `pause <id>`, `resume <id>` |
| A program that does not exist | `create`, which fails with 1, then `delete --force`. No `start` |
| `start` fails | `kill --all <id> 9`, then the two deletes |
| The helper process is killed | `delete --force` on a container that is still running. `runc` kills it |
| With the systemd cgroup driver | `--systemd-cgroup` is added after `GLOBAL`, before the command |

Signals are always numbers, never names.

## What a call is given besides its arguments

Observed on `create`:

| | |
|---|---|
| Working folder | The bundle |
| Called by | `containerd-shim-runc-v2`, the helper process |
| Standard input | `/dev/null`. `docker run -i` alone was not tried |
| Standard output and error, no terminal | Two separate pipes. They are **the app's own output**, and the app inherits them |
| The same, with a terminal | One pipe for both. It is read as the runtime's own messages |
| Descriptor 3 | Sometimes a socket that belongs to the helper. It was there in most `create` calls and not in all: 17 of 17 in the first run, 20 of 21 in the last, 13 of 17 and 16 of 21 in the reviewer's, and one of the two traced with `strace`. From the source, it looks like the helper's own listening socket, left open by accident. The app must not get it. Seen on `create` only |
| Environment | The engine's own, plus the helper's. Nothing in it is for the runtime, and none of it may reach the app |
| `umask` | 0. Files plaster writes get exactly the mode it asks for |
| Signals | None blocked, none ignored |
| If the helper dies | The kernel has been asked to kill a runtime command that is still running (`PR_SET_PDEATHSIG`) |

## What the helper process expects

The helper, `containerd-shim-runc-v2`, sits between Docker and the runtime. One runs for each container, for as long as the container lives.

### Files

| File | Who writes it | What for |
|---|---|---|
| `<bundle>/config.json` | containerd, before `create` | What to run |
| `<bundle>/init.pid` | **The runtime**, before `create` returns | The process number of the container's first process: digits, no line end. `runc` writes `.init.pid` and renames it, so nobody reads half a number. The helper reads it as soon as `create` has returned |
| `<bundle>/log.json` | **The runtime**, only ever adding to it | Why something failed. One JSON object on a line: `{"level":"error","msg":"…","time":"…"}`. After most failures the helper takes the last line whose level is `error`. `kill` and `delete` differ: see below. `runc` creates the file even when it has nothing to say |
| `<--root>/<id>/` | **The runtime** | Its own memory of the container between calls. `runc` keeps `state.json` there, and a named pipe `exec.fifo` while the container waits for `start`. Nobody else read it in the trace |

The bundle also holds files that belong to containerd (`bootstrap.json`, `options.json`, `log`, `work` and others). The runtime leaves them alone.

The `--root` folder is named `runtime-runc` and is **the same folder whichever runtime is used**. plaster and `runc` would keep their containers side by side in it.

**The unpacked image is not in the bundle.** `<bundle>/rootfs` is an empty folder. `root.path` is a full path to somewhere else: `/var/lib/docker/rootfs/overlayfs/<id>`.

### Exit statuses

| Status | Meaning to the helper |
|---|---|
| 0 | It worked |
| Anything else | It failed. Which number does not matter: `runc` used 1 for `create` and 255 for `exec` |

What the person sees is made from **text**, not from the number:

| What the runtime did | What `docker run` said | Its exit status |
|---|---|---|
| `create` failed, reason in `log.json` | `OCI runtime create failed: ` and the reason | 125 |
| `create` failed, reason on standard error only | "unable to retrieve OCI runtime error … log.json: no such file or directory". The reason itself is lost, because standard error belongs to the app | **127** |
| `create` failed with `no such file or directory` in the reason | The reason | 127 |
| `start` failed, reason in `log.json` | `OCI runtime start failed: ` and the reason | 125 |
| `start` failed, reason on standard error only | The reason is shown | 125 |
| `delete` failed | Nothing. `docker run` ended with 0. The engine's log has an error. The helper process lived on, even after `docker rm -f`, until it was killed | 0 |
| `features` failed | Nothing. The engine starts, with a warning in its log | |

Docker reads the message to choose between 125, 126 and 127. So the words matter: "no such file or directory" gives 127 even when it is about another file, as the second row shows. "permission denied" gives 126, seen here and by the reviewer, who saw the same for "is a directory".

#### Where the reason is read from

**Not every command's reason is read from the log file.** For `kill` and `delete`, what matters is what the runtime printed.

| Command | Where the helper looks | Checked by |
|---|---|---|
| `create` | The log file. What was printed belongs to the app and is not looked at. With a terminal it is, as for `start` | Running both without a terminal. With one: the log file, run by the reviewer |
| `start` | The log file. If it has no error, what was printed | Running both |
| `kill`, and the `kill --all` after a failed `start` | **What was printed. Never the log file** | Running both. `kill --all`: run by the reviewer |
| `delete` | First for `does not exist` in **what was printed**. For any other reason, as `start` | Running both, for `does not exist`. Another reason: the log file, run by the reviewer |
| `delete --force` | What was printed, and only to note it in the engine's log | Running one |
| `exec`, `pause`, `resume` | As `start`. `exec` as `create` | `exec`, `exec -it` and `pause`: the log file, run by the reviewer. `resume`: reading only |
| `ps` | What was printed, which must be nothing but the answer when it works | A stray line broke it |

"Printed" is standard output and standard error together.

`kill` and `delete` fail for a harmless reason when the container is already gone, and the helper knows that only from the words. So the same words were tried in each place:

| The runtime fails with | Only on standard error | Only in `log.json` |
|---|---|---|
| `kill`: `container not running` | `docker kill` exits 0. Docker takes the container as gone | `docker kill` exits 1: "tried to kill container, but did not receive an exit event" |
| `delete`: `container does not exist` | Counts as success, and the helper ends | An error in the engine's log, and the helper lives on |

For `kill`, the words `no such process` and `does not exist` mean the same to the helper (read, not tried).

`runc` writes every reason to both places.

### The app's exit status

**The runtime never reports it.** The container's first process is left behind when `create` exits. The helper has asked the kernel to be given such processes (`PR_SET_CHILD_SUBREAPER`). It waits for the process itself, and the trace shows it receiving the 7 of `exit 7`. By the time `delete` is called, the process is gone.

### When the network is set up

The runtime creates an empty network namespace during `create`. After `create` has returned and before it calls `start`, the engine goes into that namespace and sets up `eth0`. There are **no hooks** in `config.json`. So the first process must be alive, in its namespaces, and waiting when `create` returns.

`--network none` gives the same `config.json`. `--network host` leaves out the `network` namespace and the two `sysctl` settings.

### How a terminal is passed

Observed, in this order:

1. The helper makes a socket, `/tmp/pty<number>/pty.sock`, and names it with `--console-socket`.
2. `runc` connects to it.
3. Inside the container, after `/dev/pts` is mounted, the first process opens a new terminal. That gives two ends.
4. It sends the **controlling end** through the socket as a passed descriptor (`SCM_RIGHTS`), with the text `/dev/pts/ptmx` beside it.
5. It makes the other end its standard input, output and error, and its controlling terminal (`setsid`, then `TIOCSCTTY`). The same end is mounted on `/dev/console`.
6. `create` writes `init.pid` and returns. Then the helper receives the descriptor and removes the socket.

From then on, the helper carries the bytes. The runtime has nothing more to do with the terminal. Its size is not in `config.json`. The app saw 0 by 0, because no real window was attached here.

### A process left behind must let go of the output

plaster's watcher will be left behind by `create`. The recorder played that: it left a `sleep 20` behind, which still held the output it was given.

| | Time until `docker run` returned |
|---|---|
| `docker run -d` | 7 seconds, the usual on this slow machine |
| `docker run -dt`, with a terminal | 28 seconds. `create` counts as unfinished until the output is closed |
| `docker run` | 30 seconds. The app had ended, but its output had not |

So the watcher must close everything it inherited. The same goes for the waiting first process, when there is a terminal.

## Every setting plaster does not handle today

"Today" is `develop` with `plaster run` in it (pull request #66). It reads `ociVersion`, `process.args`, `process.env`, `process.cwd`, `root`, `hostname`, `linux.namespaces`, and the user and group. It acts on all of them but `ociVersion` and `root.readonly`. The last column comes from reading its code, not from running it on these files.

The two files hold the same settings, except for `process.terminal`. The values differ only where the table says so. One file is kept in [the example](../../examples/docker-recorder/config-alpine-sh.json).

| Setting | What Docker asks for | What `plaster run` does today |
|---|---|---|
| `ociVersion` | `1.3.0` | Read, and must be there. Not acted on: any version is taken |
| `process.args`, `env`, `cwd` | `/hello` or `sh`. `PATH` and `HOSTNAME`, and `TERM=xterm` for the shell. `/` | Done |
| `hostname` | The first 12 characters of `<id>` | Done |
| `root.path` | A full path, outside the bundle | Done |
| `root.readonly` | Absent, so the root can be written to | Nothing to do |
| `linux.namespaces` | `mount`, `network`, `time`, `uts`, `pid`, `ipc`, `cgroup`. None has a path | **Refused**: it cannot create `time` or `cgroup`. Both containers would not start |
| `process.terminal` | `true`, only for `-it` | Ignored |
| `process.user.uid`, `gid` | 0 and 0 | Done. Any other is refused |
| `process.user.additionalGids` | `[0]` for `hello-world`. Twelve entries for `alpine`, with 0 twice | Ignored |
| `process.capabilities` | The same 14 in `bounding`, `effective` and `permitted`. No `inheritable`, no `ambient` | Ignored: the app keeps every capability |
| `process.oomScoreAdj` | 0 | Ignored, and not in the warnings of issue #63 |
| `mounts` | Ten, in this order. `/proc`; `/dev` as a `tmpfs`; `/dev/pts`; `/sys`, read only; `/sys/fs/cgroup`, read only; `/dev/mqueue`; `/dev/shm`; then three single files, `/etc/hostname`, `/etc/hosts` and `/etc/resolv.conf`, from the host | Only `/proc` |
| `linux.seccomp` | Refuse every system call with error 1, except 371 named ones, in 42 entries. 36 entries depend on the call's arguments. `clone3` gets error 38. Three architectures | Ignored |
| `linux.resources.devices` | Refuse all devices, then allow 6, then refuse one (10:229). The whole list is there twice | Ignored |
| `linux.resources.blockIO` | Empty | Nothing to do |
| `linux.cgroupsPath` | `/docker/<id>`. With the systemd driver, `system.slice:docker:<id>` | Ignored, and not in the warnings of #63 |
| `linux.sysctl` | `net.ipv4.ip_unprivileged_port_start` = `0` and `net.ipv4.ping_group_range` = `0 2147483647` | Ignored, and not in the warnings of #63 |
| `linux.maskedPaths` | 12 paths, such as `/proc/kcore` and `/sys/firmware`. Some do not exist on a given machine, and that is not an error | Ignored |
| `linux.readonlyPaths` | 5 paths under `/proc`, such as `/proc/sys` | Ignored |

**Not in either file:** `hooks`, `process.rlimits`, `process.noNewPrivileges`, `process.apparmorProfile`, `annotations`, `linux.devices`, `rootfsPropagation`, memory or processor limits.

Two things the container had that `config.json` does not ask for. `runc` adds them by itself, and plaster must too:

- Six devices in the empty `/dev`: `null`, `zero`, `full`, `random`, `urandom`, `tty`.
- The links `/dev/fd`, `/dev/stdin`, `/dev/stdout`, `/dev/stderr`, `/dev/core` and `/dev/ptmx`, and `/dev/console` when there is a terminal.

Docker itself puts the empty folders and files to mount on into the image (`/proc`, `/sys`, `/dev/shm`, `/etc/hosts` and so on). The `hello-world` image holds nothing but the program.

## What it means for the design

- **Architecture, "Where plaster sits", first statement: confirmed.** Docker uses `runc`'s own command line. The flags are `--root`, `--log`, `--log-format`, `--systemd-cgroup`, `--bundle`, `--pid-file`, `--console-socket` and `--force`. `kill --all` comes after a failure.
- **Second statement, that a process left behind is adopted by the helper: half confirmed.** The helper asks the kernel for exactly that, and it adopts the container's first process. Whether a watcher lives on under it is issue #72. It must let go of its output, as above.
- **One sentence on that page does not hold, and is left to the architect.** It says the bundle is a folder "holding the unpacked image and a `config.json`". In this engine the image is elsewhere. plaster's code already takes a full path, so only the sentence is wrong.
- **`state` is not needed for Docker.** The OCI specification asks for it, and it is useful for tests. It need not come first.
- **A failure must be written to both places: the log file and standard error.** Docker reads the log file for `create`, and only what was printed for `kill`. Writing to both is what `runc` does, and it is right for every command.
- **Warnings are different from failures.** What plaster prints during a `create` that works goes into the app's output. The warnings of issue #63 would appear as if the app had printed them. Under Docker they belong in the log file only.
- **A missing program is best found during `create`.** `runc` does so, and Docker then never calls `start`.
- **0.0.4 is more than one step.** To start these two images takes mounts, devices, namespaces and a terminal. To hold them as `runc` does also takes capabilities, the system call filter, the device filter and the masked paths. The device filter on cgroup version 2 is a small eBPF program, and the system call filter must be compiled from 371 names. Each of those two is large on its own.

## Proposed tasks

Proposals only. The architect writes the issues.

### 0.0.3: the commands Docker uses

1. **The command line.** Read the global flags before the command, and each command's own flags, as listed above. An unknown flag is refused by name.
2. **Errors in both places.** Every failure is printed on standard error, and, with `--log` and `--log-format json`, also adds one line with `level`, `msg` and `time` to the log file. Messages keep the kernel's own words, because Docker chooses 126 or 127 from them. With `--log`, warnings go to the log file only. A command that works prints nothing but its answer.
3. **Remember a container.** One folder for each under `--root`: the bundle, the process number, when that process started, so that a reused number is noticed, and the status. The same folder may hold `runc`'s containers.
4. **`create`.** Start the first process in its namespaces and leave it waiting. Write `init.pid` whole. Return only when the process is ready. Close every descriptor above 2. Find a missing program now. On failure, leave nothing behind.
5. **`start`.** Let the waiting process go, and report if it could not become the app.
6. **`kill`**, with a signal number, and `--all`. When the container is gone, say `container not running` or `does not exist` **on standard error**, where Docker reads it for this command, as well as in the log file.
7. **`delete` and `delete --force`.** With `--force`, kill what still runs, and exit 0 when there is no such container. Without it, refuse a running container. When there is no such container, fail with `does not exist` **on standard error**, where Docker reads it for this command, as well as in the log file.
8. **`state`.** Required by the specification, never called here. Last.
9. **`--version` and `features`.** Small. `--version` already answers. Docker starts without `features`, with a warning.
10. **A test that replays these calls** against plaster and `runc` and compares files, exit statuses and log lines, with no Docker needed.

Tasks 1 to 3 can be built and tested without root. 4 needs 2 and 3, and 5 to 7 need 4.

### 0.0.4: what a real image needs to start

1. **The `cgroup` and `time` namespaces.** Without them both images are refused today.
2. **The mounts**, in the file's order, with their options, including single files from the host.
3. **What `/dev` needs**: the six devices and the links.
4. **The cgroup**: create `/docker/<id>`, put the first process in it, remove it on `delete`. The systemd driver is what ordinary servers use, so a decision is needed: support `--systemd-cgroup`, or say that plaster needs the other driver.
5. **The terminal**: `--console-socket`, as in the six steps above.
6. **The two `sysctl` settings, `oomScoreAdj` and `additionalGids`.**
7. **Masked and read-only paths.**
8. **Capabilities**: drop to the list given.
9. **`docker run hello-world` and `docker run -it alpine sh` through plaster**, in a throwaway machine, with the recorder's commands as the test.

### Proposed as a step of their own, between 0.0.4 and 0.1.0

- **The system call filter.** First a research task: can it be built and installed from Blood? Issue #76 asks the same for the network filter.
- **The device filter.** It needs an eBPF program, which [decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md) avoided for watching. A question for the architect.
- Until both exist, plaster must say plainly that they are not applied. Both images would start without them.

### For later, seen here and not needed for the 0.1.0 test

`exec`, which health checks also use (seen by the reviewer), `pause` and `resume`.

`ps` may belong earlier. Docker called it on running containers when the engine came back with `--live-restore`. What happens without it was not tried.

## What was not tried

- **An ordinary server.** There, systemd is running and Docker uses the systemd cgroup driver. Here the arguments and the `config.json` for it were recorded, but `runc` refused to go on, so nothing after `create` was seen. With AppArmor on, `process.apparmorProfile` should appear too (read).
- **ARM.** The system call list and the architectures will differ.
- **Other versions of Docker.** One version was recorded. Engines that keep images in the older store may place the root folder differently.
- **Most options of `docker run`**: `--memory`, `--cpus`, `--user`, `--read-only`, `-v`, `-i` alone, `--init`, `--privileged`, `--pid=host`, `--security-opt`, `--restart`. Each changes `config.json`.
- **`docker stats`, `docker update`, `docker kill -s`, checkpoints, Docker Compose, Kubernetes, and rootless Docker.**
- **Resizing a real terminal.** The terminal here came from `script`.
- **plaster itself under Docker.** What is said about `plaster run` is from reading its code.
- **Time.** The machine is emulated and slow, so no duration here says anything about speed.
