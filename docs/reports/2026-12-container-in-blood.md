# A container, started and watched from Blood

Report, 31 December 2026. By the architect. Status: what was run. Nothing here is decided.

## Question

Milestone 1 is "a container runs". [The first Blood report](2026-12-blood-first-contact.md) left three of its steps untried:

1. Starting a program with arguments built in Blood. Blood had refused to pass its own text to C, and the earlier example used four lines of C instead.
2. Giving the container its own root folder, so the host's files are out of view.
3. Watching a real container, not a test child that opens two files.

[Decision 4](../decisions/0004-kernel-calls-in-one-part-blood-first.md) says kernel calls are written in Blood first, with C as the fallback. How much C does milestone 1 really need?

## Short answer

**None, for everything tried.** One Blood program started a container in its own namespaces with its own root folder, started an app in it with three arguments, and afterwards printed the files the app had touched. The program has no C file. It declares fifteen libc functions and calls them directly.

## What was run

Blood 0.0.28 on Linux x86-64, as root. The example is [`examples/container-in-blood`](../../examples/container-in-blood/).

A script builds the root folder: a small file system holding `/bin/inside`, `/etc/motd` and an empty `/tmp`. `inside` is a small C program built as one static file. It stands for somebody else's app.

Then `blood run`:

```
inside: I am process 1 on host "plaster-box"
inside: argument 0 is "inside"
inside: argument 1 is "--greeting"
inside: argument 2 is "hello world"
inside: my root folder holds: tmp etc bin
inside: /etc/motd says "hello from inside the box"
inside: the host's /etc/shadow -> No such file or directory

plaster: the app ended with wait status 0
plaster saw: ran    /bin/inside
plaster saw: opened /etc/motd
```

Reading it:

- **Process 1, its own hostname.** New process and hostname namespaces.
- **Three arguments, one with a space.** The argument table was built in Blood.
- **Its root holds only `tmp etc bin`**, and the host's `/etc/shadow` does not exist for it. The root was swapped.
- **plaster saw two things**: the program being run and the one file it read. The kernel reported them without the app being made to wait.

Afterwards the host's hostname was unchanged and nothing was left mounted. `blood check` passed and 2 tests passed. The built program is 143 KB and links libc only.

### How each step was done

| Step | How, in Blood |
|---|---|
| New namespaces | `unshare`, then `fork` |
| Private mounts | `unshare` again in the child, then `mount` with "private, everywhere" |
| Its own root | `mount` the folder onto itself, `chdir` into it, `pivot_root` through libc's `syscall`, then `umount2` the old root |
| Hostname | `sethostname`, with Blood's text passed as bytes and a length |
| Arguments | Each word copied to a C string in an arena, and the pointers passed with `@ptr` |
| Start the app | `execve` |
| Watch | `fanotify_init`, then `fanotify_mark` on the folder's whole file system, report only |
| Read the report | `read` into a struct laid out as the kernel's, then `readlink` to get each path |

## What it means for the design

- **Decision 4's "Blood first" holds further than expected.** The fallback to C was not needed once. The `kernel` part can be Blood with no C file for everything milestone 1 asks.
- **Issue #8 is de-risked.** "Start a program with arguments" was the one step thought to need C. `@ptr` and an arena do it in six lines.
- **Issue #9, `plaster run`, has a working skeleton.** The order of calls in the example is the order `launch` needs.
- **The watch can be set up from outside the container.** The parent marks the root folder's file system before the child exists. The child's own mount changes do not hide it from the watch.
- **Paths arrive as the host sees them.** The kernel reported `/tmp/plaster-box/etc/motd`. plaster must turn that back into `/etc/motd` before matching a rule, and the example does. This is a real requirement for the `watch` part.
  - **Correction, 1 January 2027.** This was wrong, and it was the architect's mistake: the example printed its paths only after its own translation, and the kernel's text was never looked at by itself. Run again with the kernel's own text printed, it gave `/bin/inside` and `/etc/motd`. Paths arrive as the app's own. The real requirement is smaller and different: keep the container's mounts open, cut off ` (deleted)`, and tell the app from others. See [the layers report](2027-01-watching-a-layered-root.md).

## Things that need care

- **Folder listings were not reported.** The app listed `/`, and no report came. The kernel needs an extra flag to report opens of folders. Whether plaster wants those is a design question.
- **One number differs on ARM.** `pivot_root` is call 155 on x86-64 and 41 on ARM. The owner's Mac is ARM. The `kernel` part must choose by processor.
- **After `fork`, the child must do very little.** The child here only makes kernel calls and copies a few words. A larger runtime with background tasks must take the same care, or use `clone` directly.
- **The watch covers a whole file system.** That was exact here because the root folder had one of its own. A root folder made of layers, as Docker makes them, was not tried.

## What was not tried

- A root folder made by Docker from a real image, with layers.
- `/proc`, `/dev` and the other mounts a normal container has.
- A user namespace, so the app is not root on the host.
- A network namespace with a working network.
- Limits on memory and processor.
- Asking before a connection, in the same program. That was done separately in `ask-before-connect`, with its filter installed from C.
- Reading Docker's `config.json`, signals, and a terminal for the app.
- ARM Linux, and a comparison with `runc` on the same folder.
