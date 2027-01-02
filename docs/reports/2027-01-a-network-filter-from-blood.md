# The network filter, from Blood

Report, 2 January 2027. By a builder, for issue #76. Status: what was run. Nothing here is decided.

## Question

plaster watches the network with a filter that makes the kernel ask before a connection ([decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md)). Putting that filter on was the one piece that an example still did in C. Can Blood do it too?

## Short answer

**Yes.** `ask-before-connect` was written again with no C file, and it gives the same two answers, 5 times out of 5. Real programs run under it too. It is about 320 lines of Blood, without comments and tests.

**The hard part turned out small.** The questions arrive in the app's process, and the watcher has to get hold of them. One kernel call, `pidfd_getfd`, does that. No message with addresses inside has to be built.

**Two things matter more for plaster than the language:**

- **When the watcher ends, the app can connect to nothing any more**, not even to this machine. For files it is the other way round: the kernel then allows everything.
- **The filter sees only `connect`.** In an `alpine` image, looking up a name sends a request to a name server without any question.

## What was run

The example is [`examples/network-filter`](../../examples/network-filter/). It ran in [the lab's virtual machine](../lab.md): x86-64, kernel 6.8, as root, in a network of its own. `trials.sh` there repeats everything marked **observed**, except where a line says "by hand".

**Read** means from the source or the documentation of Linux 6.8, and not run. **Reasoned** means neither.

## How it works

1. The child puts the filter on itself. The kernel gives it a descriptor on which the questions arrive.
2. The child tells the parent the number of that descriptor, over a pair of sockets, and waits.
3. The parent takes a copy with `pidfd_getfd`, and says so.
4. The child becomes the app.

**Why not the other way round:** a filter can only be put on by the process it is for (read). So the descriptor is always born on the wrong side.

**What C did, and what does it now:**

| In `ask-before-connect`, in C | Here |
|---|---|
| The filter's instructions | A list, built by a pure function with tests |
| Giving the list's address to the kernel | `memset` for 0 bytes, as in [the system call filter](2027-01-a-system-call-filter-from-blood.md) |
| Passing the descriptor inside a message | `pidfd_getfd`. It needs Linux 5.6 (read). plaster needs 5.9 already |
| Reading the address from the app's memory | `open` and `pread` on `/proc/<pid>/mem` |

**Three things were added that the C version lacks:**

- **The kind of processor.** The old filter looked only at the call's number. A 32-bit program has another number for `connect`, and would have passed without a question.
- **IPv6**, IPv4 addresses written as IPv6, and socket files.
- **A check that the one who asked is still there**, after its memory was read. The kernel's documentation asks for it.

## With real programs

All observed.

| Trial | Result |
|---|---|
| A Python app that connects to 127.0.0.1, `::1` and outside, with TCP and UDP | Each `connect` was asked about, with the right address. This machine was allowed. Outside got error 1 |
| From a thread, and from a child of the app | Asked about too |
| The app is process 1 in its own process namespace | Works. The question has the number that the *watcher* sees, not 1 |
| The app becomes user 1000 after the filter is on | Works |
| Put on by user 1000, or by root without `CAP_SYS_ADMIN` | Error 13 |
| This filter, then Docker's system call filter | Both work together |
| A second filter of this kind on the same process | Error 16. **The kernel allows one** |
| The machine has `ptrace_scope` 3, which forbids looking into other processes | `pidfd_getfd` gets error 1. The example says so and does not start the app |
| The watcher itself runs under Docker's system call filter | Error 1. Docker's list as recorded does not name `pidfd_getfd`. So the example does not work inside an ordinary container |

**About `ptrace_scope` 3:** passing the descriptor in a message would still work there, but reading the address would not (read). So nothing is lost by using `pidfd_getfd`.

**Questions about socket files are common.** `setpriv` and name lookups on this Ubuntu ask for a service on this machine first, through a socket file. The filter cannot leave those out, because the address is in memory, where it cannot look. The watcher has to let them pass without a word.

## When something goes wrong

Observed, unless it says otherwise.

| What | What the app gets |
|---|---|
| The watcher is killed | Every later `connect` fails with error 38, "function not implemented" |
| The watcher is killed while a question waits | That `connect` fails with error 38 at once. It does not hang |
| The app ends and leaves a process behind, and the watcher stops | The same error 38 for that process |
| The watcher cannot take the descriptor | The app is not started |

This holds only if **nobody else has a copy** of the descriptor. As long as one is open, the kernel waits for an answer, and the app would hang (reasoned). The child's own copy closes when it becomes the app.

**An ordinary signal can undo a question.** By hand, with a watcher that thinks for 2 seconds and an app that gets a signal twice a second:

| The flag `SECCOMP_FILTER_FLAG_WAIT_KILLABLE_RECV` | Result |
|---|---|
| On, as in the example | One question, one answer. The app connected |
| Off | The same question came again and again. The app had not connected after 15 seconds |

Some programs get such signals all the time, and a person answers slowly (reasoned). So plaster needs the flag as soon as it asks a person. It needs Linux 5.19: the 5.18 header does not have it.

## What the filter does not see

| Way out | Asked about? | |
|---|---|---|
| `connect` by a 64-bit or a 32-bit program | Yes | Observed |
| `connect` in an x32 program | The filter has its number | Only tested without a kernel |
| `connect` through `socketcall`, a 32-bit program's old way | **No** | Observed. The address is two steps away in memory. The filter could ask when the first argument says "connect", and the watcher would then read twice (reasoned) |
| `sendto` or `sendmsg` with an address, without `connect` | **No** | Observed |
| `connect` through `io_uring` | **No** | Read. The filter sees system calls, and this is none. Docker's system call filter does not allow `io_uring` |
| Connections that arrive | **No** | They are not `connect` |

**Looking up a name in `alpine` is not asked about.** By hand: `wget` from `alpine` 3.22, with a stand-in name server. The name server got its request, and no question had come. The first question was the connection to the address it had answered. Python on Ubuntu, with another C library, did ask about the name server.

**And it is not a wall.** The kernel reads the address again after the watcher has allowed the call. A program that means to cheat can change it in between. The kernel's header says in plain words that this must not be used as a security policy. Decision 5 and the architecture page say so already.

## What it means for the design

- **No C is needed for the network watch.** [Decision 4](../decisions/0004-kernel-calls-in-one-part-blood-first.md) stays whole.
- **The place in `create`:** after the mounts and before the capabilities are dropped, because it needs `CAP_SYS_ADMIN`. That is the same place as for Docker's system call filter. This one goes first, because Docker's could refuse the call that puts it on (reasoned). The other order was not tried.
- **Who takes the descriptor:** `plaster create` is the parent of the container's first process, so it can take the copy and then start the watcher, which gets it at birth. Every other process must close its copy (reasoned).
- **The architecture page says "when the watcher ends, the kernel allows everything". That is true for files and not for the network.** It is an open question there, so the line was not changed.
- **A container whose own setting asks for a supervisor** (`SCMP_ACT_NOTIFY`) cannot have both, because the kernel allows one. plaster must refuse it by name, or not watch its network.
- **Observe mode must let through what it cannot read.** The example refuses it.
- **It looks at ordinary programs, not hidden ways.** The record should say "connections made with `connect`", and not "everything that left".

## Options for plaster

1. **Put it on from Blood, and take the descriptor with `pidfd_getfd`. Recommended.** It is what ran.
2. **Put it on from Blood, and pass the descriptor in a message** (`SCM_RIGHTS`). It is the older way, and the C example uses it. In Blood it needs three records that hold each other's addresses. Blood's own library builds such a message for another purpose (read). It was not tried. It gains nothing that was found here.
3. **Keep the C file.** Nothing requires it any more.

**Size for plaster, with option 1:** about 250 lines without tests. About 100 are the filter and the address, and need no kernel. About 150 are kernel calls and the watcher's loop. There are eight new calls in `kernel`: `seccomp`, `pidfd_open`, `pidfd_getfd`, the three uses of `ioctl`, `poll`, and reading another process's memory. That is an estimate from the example's size. All of it is high risk by rule 6.

## Questions for the architect

1. **What happens to a container whose watcher ends?** Its app loses the network, and its files go unwatched. Recommended: let it run, and say in the record and in the log that the watching ended. Stopping it would be harder on the app, but easier to notice.
2. **Should plaster also ask about `sendto` with an address?** Recommended: yes, as a task of its own. The filter can see whether an address was given, so ordinary sending stays free (reasoned). `sendmsg` hides its address in memory, so it would mean asking about each one. Recommended there: not at first, and say so.
3. **What does plaster do on a kernel before 5.19, without the flag?** Recommended: watch without it, and refuse only the mode that asks a person.

## What was not tried

- **ARM.** The numbers are in the example and one test covers them, but no ARM kernel has run it.
- **Kernels other than 6.8.**
- **A container made by plaster or Docker**, and a user namespace.
- **Speed.** The lab is emulated. The 26 microseconds in [the older report](2026-12-watching-from-blood.md) were measured with a watcher in C.
- **A new watcher that takes over from one that ended.** It may be possible while some process keeps a copy of the descriptor.
- **The watcher making the connection itself**, which would close the gap in which an address can be changed.
- **Several watched apps in one program**, and many questions at the same time.
