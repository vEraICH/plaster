# Decision 5: watch files with fanotify and the network with seccomp notification

31 December 2026. Decided by the architect, from [the watching report](../reports/2026-12-watching-from-blood.md).

## Decision

- **Files** are watched with fanotify. In observe mode it only reports, so the app is never paused. In manual and auto modes it asks, but only about files no rule covers yet.
- **Network connections** are watched with seccomp notification, which pauses the call and asks.
- **eBPF is not used.**
- **The rule that decides is plain Blood** with no kernel access, so it is tested on its own.

## Why

- Both mechanisms were driven from a supervisor written in Blood, and both allowed one action and refused another as told.
- Reporting a file open costs the app about half a microsecond. Asking costs about 26 microseconds. Apps open files often and connect rarely, so files get the cheap form by default and the network gets the asking form.
- Both mechanisms need only system calls plaster can declare itself. eBPF would add a loader and a second toolchain, which is a lot to carry in a pre-alpha language.

## What this changes

- The [architecture](../design/architecture.md) no longer treats the mechanism as an open question for milestone 3.
- Observe mode for the network still pauses each connection briefly, because seccomp notification has no report-only form. At about 26 microseconds per connection this is accepted.

## Known limits

- A network answer is based on an address read from the app's memory, which a hostile program could change afterwards. plaster's network watching is honest telemetry and a reasonable guard against mistakes. It is not a wall against a program that is trying to cheat. The manifesto already says plaster is not a strong isolation boundary.
- The watcher must never open files on a mount it is watching, or it can block itself.

## What was not tried

- Either mechanism on a real container with several mounts.
- Watching programs being started.
- Telling the kernel to stop asking about an allowed file.
- ARM Linux.

If any of these fails, this decision is reopened with a new decision page.
