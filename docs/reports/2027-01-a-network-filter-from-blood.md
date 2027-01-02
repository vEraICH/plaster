# The network filter, from Blood

Report, 2 January 2027. By a builder, for issue #76. Status: what was run. Nothing here is decided.

## Question

plaster watches the network with a filter that makes the kernel ask before a connection ([decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md)). Putting that filter on was the one piece that an example still did in C. Can Blood do it too?

## Short answer

**Yes.** `ask-before-connect` was written again with no C file, and it gives the same two answers, 5 times out of 5. Real programs run under it too. It is about 320 lines of Blood, without comments and tests.

**The hard part turned out small.** The questions arrive in the app's process, and the watcher has to get hold of them. One kernel call, `pidfd_getfd`, does that. No message with addresses inside has to be built.

**Two things matter more for plaster than the language:**

- **When the watcher ends, every new `connect` of the app fails**, even to this machine. The rest of its network goes on, and nobody watches it. For files the kernel then allows everything.
- **The filter sees only `connect`.** A whole TCP connection can be made without it. And in an `alpine` image, looking up a name sends a request to a name server without any question.

## What was run

The example is [`examples/network-filter`](../../examples/network-filter/). It ran in [the lab's virtual machine](../lab.md): x86-64, kernel 6.8, as root, in a network of its own. `trials.sh` there repeats everything marked **observed**, except where a line says "by hand".

**The reviewer** repeated the trials and added some. Those results are marked as the reviewer's. `trials.sh` does not repeat them.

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

**One thing was left out.** The C version gives up getting new privileges before it puts the filter on. This one does not, because programs like `sudo` would stop working in the app. The price is that it needs `CAP_SYS_ADMIN`.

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

**About `ptrace_scope` 3:** passing the descriptor in a message would still work there, but reading the address would not (read, and the reviewer saw it). So nothing is lost by using `pidfd_getfd`.

**Questions about socket files are common.** `setpriv` and name lookups on this Ubuntu ask for a service on this machine first, through a socket file. The filter cannot leave those out, because the address is in memory, where it cannot look. The watcher has to let them pass without a word. Not every address that is no IP address is harmless, though: `AF_VSOCK` goes from a virtual machine to its host (read).

## When something goes wrong

Observed, unless it says otherwise.

| What | What the app gets |
|---|---|
| The watcher is killed | Every later `connect` fails with error 38, "function not implemented". **The rest goes on:** a connection that was open still carried data, the app still accepted one from outside, and `sendto` with an address still worked (the reviewer) |
| The watcher is killed while a question waits | That `connect` fails with error 38 at once. It does not hang |
| The app ends and leaves a process behind, and the watcher stops | The same error 38 for that process |
| The watcher cannot take the descriptor | The app is not started |

This holds only if **nobody else has a copy** of the descriptor. As long as one is open, the kernel waits for an answer, and the app hangs. The reviewer saw that: the `connect` waited, and got error 38 when the copy was closed. The child's own copy closes when it becomes the app.

**An ordinary signal can undo a question.** By hand, with a watcher that thinks for 2 seconds and an app that gets a signal twice a second:

| The flag `SECCOMP_FILTER_FLAG_WAIT_KILLABLE_RECV` | Result |
|---|---|
| On, as in the example | One question, one answer. The app connected |
| Off, and the app's signal handler asks for interrupted calls to be restarted (`SA_RESTART`) | The same question came again and again. The app had not connected after 15 seconds |
| Off, and the handler does not ask for that | `connect` failed with error 4, "interrupted", after one signal (the reviewer) |

Some programs get such signals all the time, and a person answers slowly (reasoned). So plaster needs the flag as soon as it asks a person. Without it, a signal at the wrong moment can show the app an error even when the watcher answers at once (reasoned). It needs Linux 5.19: the 5.18 header does not have it.

## What the filter does not see

| Way out | Asked about? | |
|---|---|---|
| `connect` by a 64-bit or a 32-bit program | Yes | Observed |
| `connect` in an x32 program | The filter has its number | Only tested without a kernel |
| `connect` through `socketcall`, a 32-bit program's old way | **No** | Observed. The address is two steps away in memory. The filter could ask when the first argument says "connect", and the watcher would then read twice (reasoned) |
| `sendto` or `sendmsg` with an address, without `connect` | **No** | Observed |
| **A whole TCP connection, by `sendto` with the flag `MSG_FASTOPEN`** | **No** | The reviewer: the listener accepted it, and no question came |
| `sendmmsg` with an address | **No** | Read: the filter does not have its number |
| `connect` through `io_uring` | **No** | Read. The filter sees system calls, and this is none. Docker's system call filter does not allow `io_uring` |
| Connections that arrive | **No** | They are not `connect` |

**Looking up a name in `alpine` is not asked about.** By hand: `wget` from `alpine` 3.22, with a stand-in name server. The name server got its request, and no question had come. The first question was the connection to the address it had answered. Python on Ubuntu, with another C library, did ask about the name server.

**And it is not a wall.** The kernel reads the address again after the watcher has allowed the call. A program that means to cheat can change it in between. The kernel's header says in plain words that this must not be used as a security policy. Decision 5 and the architecture page say so already.

## What it means for the design

- **No C is needed for the network watch.** [Decision 4](../decisions/0004-kernel-calls-in-one-part-blood-first.md) stays whole.
- **The place in `create`:** after the mounts and before the capabilities are dropped, because it needs `CAP_SYS_ADMIN`. That is the same place as for Docker's system call filter. **Either order works with Docker's list**, which allows `seccomp`, the call that puts a filter on. I ran this one first. The reviewer ran Docker's first. There only `pidfd_getfd` was refused, because the watcher was under Docker's filter too. With that name added to the list, the example gave its two answers. In plaster the watcher is outside the container's filter (reasoned). This one first is still the safer order: a container can come with a stricter list, which refuses `seccomp` (reasoned).
- **Who takes the descriptor:** `plaster create` is the parent of the container's first process, so it can take the copy and then start the watcher, which gets it at birth. Every other process must close its copy (reasoned).
- **The architecture page says "when the watcher ends, the kernel allows everything". That is true for files and not for the network.** It is an open question there, so the line was not changed.
- **A container whose own setting asks for a supervisor** (`SCMP_ACT_NOTIFY`) cannot have both, because the kernel allows one. plaster must refuse it by name, or not watch its network.
- **Observe mode must let through what it cannot read.** The example refuses it.
- **It looks at ordinary programs, not hidden ways.** The record should say "connections made with `connect`", and not "everything that left", nor "every TCP connection".

## Options for plaster

1. **Put it on from Blood, and take the descriptor with `pidfd_getfd`. Recommended.** It is what ran.
2. **Put it on from Blood, and pass the descriptor in a message** (`SCM_RIGHTS`). It is the older way, and the C example uses it. In Blood it needs three records that hold each other's addresses. Blood's own library builds such a message for another purpose (read). It was not tried. It gains nothing that was found here.
3. **Keep the C file.** Nothing requires it any more.

**Size for plaster, with option 1:** about 250 lines without tests. About 100 are the filter and the address, and need no kernel. About 150 are kernel calls and the watcher's loop. There are eight new calls in `kernel`: `seccomp`, `pidfd_open`, `pidfd_getfd`, the three uses of `ioctl`, `poll`, and reading another process's memory. That is an estimate from the example's size. All of it is high risk by rule 6.

## Questions for the architect

1. **What happens to a container whose watcher ends?** It is neither stopped nor whole. It can make no new connection with `connect`. But its open connections, those that arrive, `sendto` and all its files go on, unwatched. A server may seem healthy for a long time. Recommended: while plaster only observes, let it run, and say in the record and in the log when the watching ended. Where rules are meant to block, stop the container, because those ways out are then open. The other choice is one answer for every mode.
2. **Should plaster also ask about `sendto`, `sendmsg` and `sendmmsg`?** Without `sendto`, name lookups in `alpine` and TCP connections with `MSG_FASTOPEN` go unseen. Recommended: yes for `sendto` with an address, as a task of its own. The filter can see whether an address was given, so ordinary sending stays free (reasoned). `sendmsg` and `sendmmsg` hide the address in memory, so the filter cannot tell, and would ask about each one. But it can see the flag `MSG_FASTOPEN` (reasoned). Recommended there: ask only when that flag is set, and say in the docs that other addresses in these two are not seen.
3. **What does plaster do on a kernel before 5.19, without the flag?** There a signal can make an app's `connect` fail with error 4, or ask twice, even when plaster only observes. It is rare when the answer comes at once, and likely when a person answers (reasoned). Recommended: refuse the mode that asks a person. Observe without the flag, and say in the log that an app may see this. The other choice is not to watch the network there at all, so that plaster never changes what an app sees.

## What was not tried

- **ARM.** The numbers are in the example and one test covers them, but no ARM kernel has run it.
- **Kernels other than 6.8.**
- **A container made by plaster or Docker**, and a user namespace.
- **Speed.** The lab is emulated. The 26 microseconds in [the older report](2026-12-watching-from-blood.md) were measured with a watcher in C.
- **A new watcher that takes over from one that ended.** It may be possible while some process keeps a copy of the descriptor.
- **The watcher making the connection itself**, which would close the gap in which an address can be changed.
- **Several watched apps in one program**, and many questions at the same time.
