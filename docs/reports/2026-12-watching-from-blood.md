# Watching a process from Blood

Report, 31 December 2026. By the architect. Status: what was run and measured. The decision it led to is [decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md).

## Question

plaster has to learn what an app does and, later, ask before something new happens. The Linux kernel offers ways to be told, and to be asked. Do they work when driven from Blood, and what do they cost the app?

## Short answer

- Both mechanisms tried work, with the supervising loop written in Blood: the kernel asked a Blood program before a child connected to the network, and before a child opened a file. The Blood program allowed one and refused the other each time.
- Being asked costs the app about 26 microseconds per question, for both mechanisms.
- For files there is a second mode in which the kernel only reports and does not wait. That costs about half a microsecond per open.
- So observing files can be nearly free, and asking is affordable for things an app does rarely.

## What was run

Blood 0.0.28 on Linux x86-64, kernel 6.18 in a Firecracker virtual machine, as root. The same machine as [the first report](2026-12-blood-first-contact.md).

All of it is in the repository as examples: [`examples/`](../../examples/README.md).

### Asked before a connection: seccomp notification

`examples/ask-before-connect`. A child process installs a kernel filter that pauses every `connect` call and hands the question to a supervisor. The child then tries two addresses.

```
supervisor: process 31709 wants 127.0.0.1:53 -> allow
app: connect 127.0.0.1:53 -> connected
supervisor: process 31709 wants 10.9.9.9:443 -> refuse
app: connect 10.9.9.9:443 -> Operation not permitted
supervisor: child finished with status 0
```

In Blood: the two kernel structs, the loop that receives a question and sends an answer, and the rule that decides. In C: installing the filter, passing the question channel from the child to the supervisor, and reading the address out of the child's memory.

**Added on 2 January 2027:** on kernel 6.8 this example gave its answers and then never ended. The call that receives a question goes on sleeping there after the child has ended. The example now waits with `poll`, for a question and for the child's end, and receives only when a question waits. On kernel 6.8 it ends, 5 times out of 5. See [issue #147](https://github.com/vEraICH/plaster/issues/147).

### Asked before a file is opened: fanotify

`examples/ask-before-open`. The supervisor asks the kernel to check with it before any file on one mount is opened. A child then opens two files.

```
supervisor: process 31729 wants to open /tmp/plaster-askopen/app.conf -> allow
app: open app.conf -> opened
supervisor: process 31729 wants to open /tmp/plaster-askopen/secret.key -> refuse
app: open secret.key -> Operation not permitted
supervisor: child finished
```

In Blood: the two kernel structs, reading a question, turning the kernel's file handle into a path, the rule, and the answer. In C: mounting the test file system, switching the watching on, and starting the child.

### What it costs

`examples/watch-cost`, two C programs. Each times 20,000 calls without watching and then with it. Three runs each; the table gives the range.

| What the app does | Not watched | Watched | Extra per call |
|---|---|---|---|
| Connect, kernel waits for an answer | 1.9 to 2.3 µs | 28.5 to 29.1 µs | about 26 µs |
| Open a file, kernel waits for an answer | 0.42 to 0.44 µs | 26.4 to 26.7 µs | about 26 µs |
| Open a file, kernel only reports | 0.41 to 0.44 µs | 0.85 to 0.89 µs | about 0.45 µs |

To put 26 microseconds in proportion: an app that opens 10,000 files while starting would start about a quarter of a second slower if every open were asked about. An app that makes 100 connections would lose under 3 milliseconds in total.

These timings are for a supervisor written in C that answers at once. A supervisor that looks up rules, or asks a person, takes longer. They are from one virtual machine and should be read as sizes, not as exact figures.

## What this means for the design

1. **Observe mode can be nearly free for files.** Use the report-only form. The app is never paused.
2. **Asking is for rare actions, or for new ones.** Network connections are rare enough to ask about every time. File opens are not, so a file should be asked about only until a rule covers it.
3. **The kernel can remember an answer for us.** fanotify lets a supervisor tell the kernel to stop asking about a file it has already allowed. That is the manifesto's "remembers" step, done where it is cheapest. It was not tried here.
4. **The rule is ordinary Blood.** In both examples the decision is a small function with no kernel access, tested on its own. This is the split the architecture asks for.
5. **eBPF is not needed** for anything tried so far.

## What was learned about Blood

- A kernel struct is declared with `@repr(C)` and passed with `mut`. Both structs matched the kernel's layout on the first try, including one with 8-bit and 16-bit fields.
- A C function with variable arguments, such as `ioctl`, is declared with `...` before the variable part. The same C function can be declared twice under two names with different argument types.
- A byte buffer is passed as `mut buf: [u8]`, which C receives as a pointer and a length. `std.text.from_utf8_slice` turns the filled part into text.
- The kernel struct for a seccomp question holds an array of six numbers. It was declared as six separate fields. Whether Blood has fixed-size arrays in C structs was not looked into.

## Limits and risks found

- **A supervisor can block itself.** While the kernel waits for an answer about a mount, anything else that opens a file on that mount waits too, including the supervisor. The watcher must never touch the files it watches. In the example the supervisor only handles the file handle the kernel gives it, which is safe.
- **The address in a network question can change after it is read.** The supervisor reads it from the app's memory, and a hostile program could change it before the kernel carries on. This is fine for reporting what a normal app does. It is not a strong wall against a program that is trying to cheat, and the kernel's own documentation says so. A stronger pattern exists, in which the supervisor makes the connection itself, and was not tried.
- **fanotify watches one mount.** A container has several: its root, each volume, `/tmp`, `/proc`. Each needs marking, or the whole file system does.
- **Asking pauses the app.** If the supervisor dies, the app's paused calls must fail safely rather than hang. Not tried.

## What was not tried

- Either mechanism on a real container, with a changed root folder and several mounts.
- Either mechanism together with namespaces, in one program.
- Watching programs being started. fanotify has an event for a file being opened to run it, which looks like the right tool.
- Telling the kernel to stop asking about an allowed file.
- Installing the kernel filter, or passing the question channel between processes, from Blood. Both were done in C.
- A supervisor that asks a person and waits a long time for the answer.
- ARM Linux.
- The cost with a Blood supervisor, or with many rules.
