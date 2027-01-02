# Docker's device filter, from Blood

Report, 2 January 2027. By a builder, for issue #102. Status: what was run. Nothing here is decided.

## Question

Docker asks the runtime to refuse all devices and then allow a few. On cgroup version 2 the kernel takes that only as a small eBPF program attached to the cgroup. What does the program need, can plaster make and attach it from Blood, and what does a container lose without it?

## Short answer

**Yes, and it is small.** Docker's setting becomes 97 instructions. It takes about 240 lines of Blood without comments and tests, two kernel commands, no C file, no library and no eBPF compiler. 58,368 questions were asked under this filter, under `runc`'s and under systemd's. No answer differed.

**Without it, root in an ordinary Docker container can read the host's disks.** Docker leaves a container `CAP_MKNOD`, so it can make a file for any device, and then only the device filter stops it from opening that file. This was seen with `docker run alpine` and nothing added but a filter that lets disks through. The other guards, the system call filter too, did not stop it.

**So the recommendation is to move the filter into 0.1.0,** as part of 0.0.5. That would change [decision 16](../decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md) and point 1 of [decision 17](../decisions/0017-what-the-first-research-round-changed.md), which is for the owner and the architect.

**The same filter serves both ways of making a cgroup.** systemd can make one itself from a list. But it leaves plaster's alone, so plaster needs only one way.

## What was run

The example is [`examples/device-filter`](../../examples/device-filter/). It ran in [the lab's virtual machine](../lab.md): x86-64, kernel 6.8, `runc` 1.5.3, Docker 29.10.2. Each result says which case it is for:

- **Direct:** the runtime makes the cgroup, as with Docker's `cgroupfs` driver. `trials.sh` and `try-docker.sh`.
- **systemd:** systemd 255 makes it. `trials-systemd.sh`, in the lab's second machine.

**Observed** means seen there. **Read** means from the source or documentation of Linux 6.8, systemd 255, or `runc` 1.5.3 with its `cgroups` library 0.1.0, and not run. They were read in their repositories on GitHub. The site `kernel.org` could not be reached from here.

**How the questions were asked without opening a device.** `ask.py` moves into the cgroup and calls `access`, which asks the filter just as `open` does. It asks about 7,296 devices of each of the two types, for reading, writing and both, and tries to make a file for each. The files are in memory and are removed.

## What the kernel wants

Read, except where it says observed. It is the same for both cases.

- **A program of the type `BPF_PROG_TYPE_CGROUP_DEVICE`.** It gets a record of three numbers: what is wanted together with the device's type, and the major and minor number. It answers 1 to allow and 0 to refuse. A refused program sees error 1, "operation not permitted".
- **It is asked** when a device is opened, when `access` asks about it, when a file for it is made, and when a disk is mounted. **It is not asked** for reading or writing through a descriptor that is already open. Observed: one opened before the filter was attached still read.
- **Two commands of one system call.** `bpf` with `BPF_PROG_LOAD` takes the program and gives back a descriptor. With `BPF_PROG_ATTACH` it puts the program on the cgroup, named by a descriptor for its folder. The descriptor for the program can then be closed.
- **The kernel reads the whole program first,** and refuses one with an instruction that can never be reached. So nothing may follow a line about all devices.
- **Who may do it.** Observed: root, root without `CAP_SYS_ADMIN`, and root with only that one. Refused with error 1: user 1000, and root without `CAP_SYS_ADMIN` and without one of `CAP_BPF` and `CAP_NET_ADMIN`.
- **No filter at a cgroup means that everything is allowed.**
- **It goes when the cgroup goes.** Nothing has to be cleaned up.

**Several programs.** Observed for the direct case, with the flag `BPF_F_ALLOW_MULTI`, which `runc` and systemd use too:

| Programs | Result |
|---|---|
| The cgroup above refuses, this one allows | Refused |
| The cgroup above allows, this one refuses | Refused |
| Two at one cgroup, the second allows | Refused |

All are asked, and one that refuses is enough. So a container can never win anything back by adding one. Without that flag, a program at a cgroup above can forbid any below it (read).

## What the setting does not say

**`runc` adds eleven lines of its own after Docker's.** Without them the setting, taken by the letter, gives a container that cannot have a terminal. Observed, direct: `runc` stopped with "reopen ptmx to get new pty pair: operation not permitted". The lines are in its source, in a list named `AllowedDevices`:

| Added | Why it matters |
|---|---|
| Terminals: 5:2, and all of 136 | `docker run -t`, and any program that makes a terminal |
| `/dev/full`, 1:7 | It is one of the six devices in `/dev`, and Docker's list leaves it out |
| The file of any device may be made | `mknod` works as before. Opening the file is still refused |
| `/dev/net/tun`, 10:200 | Programs that make a private network, when the container is given the device and the capability |
| Null, zero, random, urandom, tty | Docker lists them too |

The example adds the same lines. Its option `--as-written` leaves them out. The OCI specification asks for most of these devices, but not for the last two kinds: making any file, and `/dev/net/tun`.

## How the program is built

- **The last line about a device decides.** So the program looks at the last line first, and stops at the first that settles the question. That needs no clean-up of the list beforehand.
- **Each line is at most seven instructions:** up to three tests, and the answer. The longest program took all 4,096 instructions the example allows, and the kernel accepted it. That is 584 lines.
- **97 instructions, and `runc` needs 69.** Docker sends its list twice, and `runc` repeats five devices of it. The example does not remove repeats. systemd's has 59. Times were not measured, because the lab is emulated.
- **A number is checked before it is narrowed.** A minor number of 4,294,967,301 would become 5 in silence. That was the lesson of [the system call filter](2027-01-a-system-call-filter-from-blood.md#a-lesson-for-plasters-own-version).
- **An unknown field, type, letter or number is refused by name.** Left out in silence, `mayor` for `major` would allow every device of a type. The OCI specification says to ignore unknown fields, so here too plaster's own version needs a decision.

## Compared with `runc`

Direct case, observed. 58,368 questions for each setting. 7 of them are about device 0:0, where the kernel does not ask the filter.

| Setting | Different | What differs |
|---|---|---|
| Docker's | **0** | |
| `--privileged`: all allowed | 0 | |
| All of one major number, all of one minor number, and single letters | 1 | Two lines allow reading and writing separately. Opening for both at once: the example allows, `runc` refuses |
| The same with two lines on one major number | 1 | The same |
| All allowed, then some refused | 24 | The file of a refused disk may be made: `runc`'s own later line allows that, and the example follows it. `runc` keeps the refusal. Opening is refused in both |
| | 1 | Writing is refused for a device. Opening it for reading and writing at once: the example refuses, **`runc` 1.5.3 allows** |
| A hole in "all of a major number" | | The example builds it. `runc` does not start the container, and says why |

- **The first kind is no loss.** The container may open the device twice, once for each.
- **The one where `runc` is the less strict** needs a list that starts with "allow all" and then refuses part of the access. Docker sends none. `runc`'s own library says it is fixed on its main branch: a refusal must hold for any of the accesses asked for. The example does that.

## What a container loses without it

All direct, observed. Docker's capabilities and devices, and `runc`. The host's disk was a small loop device made in the lab, 7:0, with one line of text in it. "Filter" was tried twice, with `runc`'s and with the example's, and the two gave the same each time.

| The container | No filter | Filter |
|---|---|---|
| **Docker's own capabilities.** It makes a file for the disk and reads | **Reads the host's disk** | Error 1 at opening |
| The same, in `/dev` | **Reads it** | Error 1 |
| Without `CAP_MKNOD`, it makes the file | Cannot make it | Cannot make it |
| Without `CAP_MKNOD`, the file is already in the image | **Reads it** | Error 1 |
| Without `CAP_MKNOD`, the file is in a volume | **Reads it** | Error 1 |
| In a user namespace, it makes the file | Cannot make it | Cannot make it |
| In a user namespace, the file is in the image, and open to all or owned by the container's root | **Reads it** | Error 1 |
| With `CAP_SYS_ADMIN` added and no `CAP_MKNOD`, it mounts the host's own `/dev` | **Reads it** | Error 1 |
| With `CAP_SYS_ADMIN` added, it mounts a disk | **Mounts it** | Refused |

**Docker itself, with its system call filter on,** gave the same (`try-docker.sh`). As it is, `docker run alpine` cannot open the file. With `--device-cgroup-rule 'b *:* rwm'`, which makes the filter let all disks through, it read the host's disk. And an image can carry such a file: one saved to a file and loaded again still had it, and a container without `CAP_MKNOD` read the disk through it.

So "a bare `/dev` and dropped capabilities" is not enough, for two reasons. Docker does not drop `CAP_MKNOD`. And a file for a device may come from elsewhere.

**What would help without a filter:** dropping `CAP_MKNOD`, and mounting the root folder and every volume with `nodev`, which makes files for devices dead there. Observed: with both, the files in the image and in the volume could not be opened ("permission denied"). `nodev` alone is not enough, because `/dev` itself cannot have it: a container with `CAP_MKNOD` made its file there and read the disk. This way has three costs. It takes away something Docker gives. It must be right at every mount. And it does nothing for a container with `CAP_SYS_ADMIN`, which can mount anew.

## When systemd makes the cgroup

All observed, with systemd 255, unless it says read.

| What | Result |
|---|---|
| A scope for which nobody says anything about devices | **No filter at all** |
| The list given as `DevicePolicy=strict` and `DeviceAllow` | systemd attaches its own, 59 instructions. **0 of 58,368 answers differ** from the example's |
| `runc --systemd-cgroup` | `runc`'s filter only, 69 instructions. It takes out the one systemd had put there (read) |
| The same, after `systemctl daemon-reload` | Two: systemd has put its own back beside it |
| plaster's filter in the scope, nothing said to systemd, after a reload | **Plaster's is still there,** alone |
| The same, then `DevicePolicy=strict` set from outside | Two, and the stricter one counts |

- **plaster's filter is enough by itself here too.** systemd did not remove a program it had not made, in the three ways tried. So plaster does not have to translate the setting into systemd's words.
- **systemd's alone would be enough for Docker's setting,** but not for every setting: it has no "all but these", and no "this minor number of every major one" (read, in `runc`'s source).
- **plaster must do one of the two.** If it asks for a scope and says nothing about devices, the container has every device.
- The scopes had `Delegate=yes`, as [the systemd report](2027-01-a-cgroup-from-systemd.md) asks for. Without it nothing was tried.

## What it means for the design

- **When:** after the cgroup is made and before the program starts. It does not matter whether plaster's own child is already in the cgroup. Because making files is allowed, plaster can attach it before or after it fills `/dev`.
- **Where:** in the process that makes the cgroup. It needs only the cgroup's folder. Nothing of it goes into the child.
- **New kernel calls:** `bpf` and a way to get a list's address. So it is high risk by rule 6. The building part needs no kernel and can be a part of its own.
- **Descriptors:** the container must be given none that is open on a device of the host. The filter would not stop it from being used.
- **[Decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md) stays whole.** It avoided eBPF because of a loader and a second toolchain. This needs neither. It is a list of numbers, like the system call filter.
- **For watching:** the filter only answers yes or no. It does not tell anybody that it refused.
- **If it fails, the container must not start.** A missing filter cannot be seen from the inside. After attaching, plaster can ask the kernel what is there, as `devicefilter list` does.

## Options for plaster

1. **Build it from the setting. Recommended,** in both cases, with `runc`'s eleven lines added and named. About 240 lines: 170 for reading, checking and building, which ordinary tests cover, and 70 for the kernel. It also serves `--device`, `--privileged` and `--device-cgroup-rule`, which all change the list.
2. **Fixed bytes, written by hand.** One list of about 70 to 100 instructions for Docker's own setting. It saves most of the 170 lines. But plaster must then compare the setting with the one it knows, and refuse every other by name, so `--device` does not work. Nobody can read the bytes and see what they do.
3. **Leave it out and say so,** as decided today. Then a container's root can read the host's disks, and the README should say it in those words. If this is chosen, drop `CAP_MKNOD` and mount with `nodev` in the meantime, and say that it is different from Docker.
4. **For systemd only: give systemd the list.** One more translation to write and test, and it cannot say everything. Not recommended as the only way. It can be added later so that `systemctl show` tells the truth.

## Questions for the architect

1. **Does the filter move into 0.0.5, and so into 0.1.0?** Recommended: yes. It is smaller than the system call filter, needs no table to keep up to date, and closes a hole that the other guards leave open.
2. **Does plaster add `runc`'s eleven lines?** Recommended: yes, all of them, and write them in the log. Without the terminal lines `docker run -t` fails. The two that the specification does not ask for could be left out, but then some images behave differently from what Docker users know.
3. **What about a field or word plaster does not know in this list?** Recommended: refuse the container, as for the system call filter.
4. **With the systemd driver, should plaster tell systemd too?** Recommended: not at first.

## What was not tried

- **ARM.** The program is the same there and the number of the call is in the example, but nothing was run.
- **Kernels other than 6.8.** `runc`'s source says that the program type needs Linux 4.15. It also raises the limit on locked memory before loading, for older kernels. The example does not.
- **Writing to the host's disk** from a container without the filter. Only reading was tried.
- **Docker with the systemd driver**, and other versions of systemd. `runc` was called by hand there.
- **A rootless Docker**, and plaster itself in a user namespace.
- **Replacing a filter** while the container runs, for `docker update`. `BPF_F_REPLACE` is for that (read).
- **Speed.** And a cgroup with more than two programs.
- **SELinux and AppArmor**, which can also refuse a device. The lab has neither.
