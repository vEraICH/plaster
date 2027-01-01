# A cgroup from systemd, asked for from Blood

Report, 1 January 2027. By a builder, for issue #114. Status: what was run. Nothing here is decided.

## Question

Ordinary servers run Docker with the systemd cgroup driver. Docker then passes `--systemd-cgroup` and a path such as `system.slice:docker:<id>`, and the runtime must ask systemd to make the cgroup. Can plaster do that from Blood, and how large is it?

## Short answer

**Yes.** About 170 lines of Blood make and read the messages, and about 240 more hold the conversation, the waiting child and the command line, without comments and tests. There is no C file and no library. Blood's standard library has what it takes: Unix sockets, bytes in the right order, and a clock.

**One call does the work.** `StartTransientUnit` makes a *scope*, which is systemd's word for a cgroup around processes that somebody else started. The same call puts the waiting process in it and sets its limits. The program starts only after systemd has said that the job is done.

**Two findings matter more than the size:**

- **systemd sets its limits again, over what was written behind its back.** A limit written straight into the cgroup's file was gone after `systemctl daemon-reload`. So every limit must go to systemd, and not only into the file.
- **systemd makes the device filter itself**, from a list of devices in text. In this way plaster may not need to write that eBPF program.

## What was run

The example is [`examples/ask-systemd`](../../examples/ask-systemd/). `trials.sh` and `record-runc.sh` there repeat what this report says, except where a line says otherwise. Machine: [the lab's](../lab.md), changed so that systemd is process 1. x86-64, kernel 6.8, systemd 255, `dbus-daemon` 1.14.10, `runc` 1.5.3.

**Observed** means seen there, at least twice. **Seen once** is said where it holds. **Read** means from the source or manual of systemd or `runc`, or from the D-Bus specification, known before and not looked up again for this report.

## What `runc` sends

Recorded with `busctl monitor` on the bus and `strace` on `runc`, for `cgroupsPath` = `system.slice:docker:<id>`. All observed.

| Step | What |
|---|---|
| 1 | Connects to the **system bus**, `/run/dbus/system_bus_socket`. If that fails, to **systemd's own socket**, `/run/systemd/private`. It opens two connections: one for calls, one for signals |
| 2 | On the signals' connection: `AddMatch` for the signal `JobRemoved`. On systemd's own socket this is refused (`UnknownObject`, seen once), and `runc` goes on |
| 3 | `StartTransientUnit("docker-<id>.scope", "replace", properties, none)`. The answer is the name of a job |
| 4 | Waits for `JobRemoved` with that job, and the word `done` |
| 5 | `Get` of systemd's `Version` |
| 6 | `SetUnitProperties("docker-<id>.scope", true, …)`: the device list and the limits. `true` means until the next start only |
| 7 | Writes `+cpuset +cpu +io +memory …` into `cgroup.subtree_control` of the two folders above, then **the same limits again into the cgroup's files**, and adds a device filter of its own (`BPF_PROG_ATTACH`) |

The properties of step 3, compared:

| Property | `runc` | The example |
|---|---|---|
| `Description` | `libcontainer container <id>` | Its own text |
| `Slice` | `system.slice` | The same |
| `Delegate` | true: systemd leaves the inside of the cgroup alone | The same |
| `PIDs` | One number: the waiting process | The same |
| `DefaultDependencies` | false | The same |
| `MemoryAccounting`, `CPUAccounting`, `IOAccounting`, `TasksAccounting` | true | Left out. The memory and process limits worked without them |
| `MemoryMax`, `TasksMax` | In step 6 | Here, in the same call |

Step 6, for 64 MiB of memory, 64 MiB of swap, half a processor and 100 processes:

| Property | Value |
|---|---|
| `DevicePolicy` | `strict` |
| `DeviceAllow` | First an empty list, which clears it. Then pairs such as `("/dev/char/1:3", "rwm")` and `("char-*", "m")`. Eleven of them, for a `config.json` that `runc spec` wrote |
| `MemoryMax`, `MemorySwapMax` | 67108864 each. **Swap is another number than in `config.json`**, where memory and swap are counted together (134217728) |
| `CPUQuotaPerSecUSec`, `CPUQuotaPeriodUSec` | 500000 and 100000 |
| `TasksMax` | 100 |

`runc delete` sends `StopUnit` and then `ResetFailedUnit`. In an ordinary end the scope is already gone, systemd answers `NoSuchUnit` to both, and `runc` exits 0.

With no limits in `config.json`, `pids.max` was 4685 and not "no limit": systemd's own default (seen once). With the direct driver nothing would set one (read).

## The questions, one by one

### How much of D-Bus is needed

- **The opening** is text: a zero byte, `AUTH EXTERNAL 30` (the user's number, in hexadecimal digits of its text), the answer `OK …`, then `BEGIN`. The kernel tells the other side who is calling, so no credentials are sent.
- **A message** is a header and a body. Numbers start at multiples of their size, and zeros fill the gaps. Six kinds of value are enough to send: text, yes or no, a 32-bit and a 64-bit number, a list, and "any value, with its type in front". The device list needs one more: pairs of texts.
- **Byte order:** the first byte says which. The example sends the low byte first and refuses an answer in the other order by name. Both processors plaster runs on use the low byte first.
- **A list's length does not count the gap before its first entry**, and the gap is there even when the list is empty. That is the easiest mistake to make here, and it has a test.
- **An error** is a message with a name, such as `org.freedesktop.systemd1.UnitExists`, and a sentence. Decide by the name and show the sentence.
- **Pieces:** every answer was sent on one byte at a time by a small program in between, and the example worked. Two messages in one piece are covered by a test only.
- **Signals in between:** `JobNew` came before the answer, each time. The end of the job can come before the answer too (read), so the example keeps it until it is asked for.
- **Numbers that do not fit:** lengths are 32 bits, and a type's length is 8. The example stops before it would cut one. Incoming lengths are added as 64-bit numbers, and a message above 1 MiB is refused.

### Which socket

| | The system bus | systemd's own socket |
|---|---|---|
| Path | `/run/dbus/system_bus_socket` | `/run/systemd/private` |
| Works when | The bus service runs | systemd runs. No bus is needed |
| Who may use it | Anyone may connect, and systemd decides on each call. Only root was tried | Root only (its mode is `srwx------`) |
| First steps | `Hello`, then `AddMatch` for the signal | None. Signals come unasked |
| Tried with | `runc` and the example | `runc` and the example |

**Recommended: both, the bus first, as `runc` does.** The bus is the way systemd documents for other programs. The private one is systemd's own, kept for its tools, and is not promised to stay (read). The difference between them is about 10 lines. Using only the private one would also work here, and saves little.

### The process must be inside before the program starts

It works the way plaster's `create` already does. The child waits at a socket, the scope is made with the child's number in it, and then the child gets one byte. Before that byte, `/proc/<pid>/cgroup` already names the scope.

| What goes wrong | What happened |
|---|---|
| systemd answers with an error | The child's socket is closed without a byte, and the child ends. The program never ran |
| The name is taken | `UnitExists: Unit docker-four.scope was already loaded or has a fragment file`. The scope that had the name was not touched |
| systemd does not answer | The child waits. After 10 seconds the example gives up, and the child ends. The silent side was a socket that answers nothing: systemd itself was not stopped |
| The process is gone before it is moved | `Failed to set unit properties: No such process`, and no scope is left. Tried with `busctl` |

For a taken name, `runc` fails too, with a check of its own: "container's cgroup is not empty: 1 process(es) found".

### Limits

- `MemoryMax` of 64 MiB and `TasksMax` of 100 were in `memory.max` and `pids.max`. A program that took more than its 16 MiB was killed, and one that was allowed 1 process could not start a second.
- **A limit in the file alone does not last.** `memory.max` was 64 MiB through systemd. 32 MiB was written into the file, and after `systemctl daemon-reload` it was 64 MiB again. Installing or updating a package that has a service does such a reload (read). This is why `runc` does both, and it confirms [decision 16](../decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md): accepting the flag and working directly would lose limits in silence.
- **Devices:** `systemd-run` with `DevicePolicy=strict` and only `/dev/null` allowed could not open `/dev/zero`. The rules are text, and systemd builds and installs the filter. `runc` installs its own as well. Whether plaster may rely on systemd's alone was not tried.

### Removing it

- **The scope goes by itself** when its last process has ended, and its folder with it. Nothing has to be called.
- **A process left behind keeps it.** `StopUnit` then ends that process, and the scope.
- **A scope that failed stays listed and keeps its name**, for example when its time ran out. The same name is then refused with `UnitExists`, until `ResetFailedUnit`. A program killed for its memory did *not* leave the scope as failed.
- So `delete` must send both calls, and take `NoSuchUnit` as success.

### Names

- `system.slice:docker:<id>` is the slice, then the two halves of `docker-<id>.scope`. An empty slice is taken as `system.slice`.
- **systemd refuses a name it does not like, and changes nothing:** a space, `/`, `+`, `é`, `@`, and a name of 250 letters got `InvalidArgs`. Letters, digits, `.`, `_`, `-` and a written-out `\x2d` were taken as they are. Docker's ids are plain. Escaping is not needed for them.
- **The folder is not always `<slice>/<scope>`.** `pla-ster.slice` is `/pla.slice/pla-ster.slice/`. Ask the kernel, in `/proc/<pid>/cgroup`, and keep the answer for `delete`, `ps` and `pause`.

## What it means for plaster

- **The step is of a middle size**, smaller than the system call filter: about 400 lines in the example with its command line, and no table to keep up to date. In plaster it would be a part for the messages, which needs no kernel and is easy to test, and one for the conversation.
- **It needs things plaster does not do today:** connecting to a Unix socket, and waiting on it with a time limit. Those are new kernel calls, and perhaps a wider `caps` line, so the change is high risk by rule 6.
- **What could be left out at first:** the accounting properties, `SetUnitProperties`, the `Version` call, and the second connection. `docker update` would need `SetUnitProperties` later.
- **What must not be left out:** waiting for `JobRemoved`, a time limit, `ResetFailedUnit`, and sending the limits to systemd.
- **The same limits, two ways.** The direct way and this one need the same numbers from `config.json`, but swap and processor time are counted differently. One place should do the counting.
- **The watcher** stays out of the scope, as [the watcher report](2027-01-a-watcher-under-docker.md) says. Here that is more important: a process left in the scope keeps it alive, and `StopUnit` kills it.
- **The device filter research (#102)** is still needed for the direct way. For the systemd way, try systemd's own first.
- **plaster has to ignore `SIGPIPE`** while it talks, or a bus that closes would end it. It must not pass that on to the app.

## What a machine for testing this needs

For [`docs/lab.md`](../lab.md). This report does not change that page.

- **Start systemd as process 1** instead of the job, and let one unit start the job. That changes only the last line of `ird/init`: [the example's README](../../examples/ask-systemd/README.md#running-it) has the lines. Everything else stays, with `readonly=on`. A machine still takes about 20 seconds to start and stop.
- The unit needs `DefaultDependencies=no`. Without it the job did not start within 110 seconds (the Orchestrator's trial).
- **Only systemd runs then.** The bus does not, and that is useful: it tests the private socket. To start the bus: `systemctl --job-mode=ignore-dependencies start dbus.socket dbus.service`.
- `systemd`, `dbus`, and for the trials `jq`, `strace`, `python3` and `runc`, installed outside.
- **Keep it beside the lab without systemd.** The direct way must be tested where there is none.
- **`strace -f runc create` never ends**, because the container lives on. Use `strace -I1` and end it once `init.pid` is written.

## What was not tried

- **Docker itself with the systemd driver.** `runc` was called by hand, with the path Docker was recorded to send.
- **An ordinary server**, with all its services and a policy for who may ask systemd what. And ARM.
- **Other versions of systemd**, and cgroup version 1.
- **systemd hanging or restarting** in the middle of a conversation, and the bus going away.
- **Processor time and swap** through the example. They were recorded from `runc` only.
- **Users other than root.** A rootless Docker asks the user's own systemd, over another socket.
- **plaster killed between asking and starting.** The child should then end, since its socket closes.
- **Times.** The machine is emulated.
