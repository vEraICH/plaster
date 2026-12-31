# Architecture

For one picture of the whole system, see the [system overview](../assets/system-overview.pdf).

Status: design, version 3, 31 December 2026. By the architect. It will change as the milestones teach us things; when it does, change this page in the same pull request.

Read the [manifesto](../manifesto.md) first. This page says how plaster is put together to do what the manifesto promises.

## Where plaster sits

```
docker CLI          what a person types
Docker engine       pulls images, sets up networks and volumes
plaster             creates one container, and watches it      <- this project
Linux kernel        does the isolating and the observing
```

The engine calls plaster the same way it calls `runc`: it hands over a folder (the bundle) holding the unpacked image and a `config.json`, and runs commands such as `create`, `start`, `kill` and `delete`. See [decision 1](../decisions/0001-an-oci-runtime-under-docker.md).

One fact shapes the command line. Docker's engine does not call a runtime through the OCI specification alone. It calls it with `runc`'s own command-line flags. Other runtimes that plug into Docker accept the same flags, and plaster has to as well. Which flags are needed is to be confirmed in milestone 2 by recording what the engine actually sends.

## The processes at run time

Three processes matter, and they live for different lengths of time.

| Process | Lives | Job |
|---|---|---|
| `plaster create`, `plaster start` and the other commands | Milliseconds each | Read the bundle, set things up, exit |
| The container's first process | As long as the app | Starts as plaster's own code, prepares its world, then turns into the app |
| The watcher | As long as the app | Receives what the kernel reports about the app, applies rules, writes the report |

`create` and `start` are separate commands, so the container's first process has to pause between them. It waits on a named pipe that `start` opens, the same approach `runc` uses.

The watcher has to outlive the command that launched it. The engine's helper process adopts orphaned processes, so a watcher left behind by `plaster create` stays alive under it. This is to be confirmed in milestone 3.

## The parts

plaster is one Blood package, in a workspace, that builds one binary. Inside it, the code is split so that only one part touches the kernel directly.

| Part | Does | Touches the kernel |
|---|---|---|
| `cli` | Reads the command line and calls the right part | No |
| `spec` | Reads `config.json` into typed values | No |
| `state` | Keeps each container's status on disk between commands | Files only |
| `kernel` | Declares every kernel and C function plaster calls | Yes. The only part that uses FFI |
| `launch` | The create and start sequence: namespaces, root folder, identity, then the app | Through `kernel` |
| `cgroup` | Writes resource limits | Files only |
| `watch` | The watcher process | Through `kernel` |
| `rules` | Reads the project's rules and the host's rules, and decides whether an action is covered ([decision 10](../decisions/0010-rules-live-in-the-project-and-on-the-host.md)). The files are TOML, and one that cannot be read stops the container from starting ([decision 11](../decisions/0011-the-rule-file-is-toml.md)) | Files only |
| `record` | Writes what the watcher saw to a file, and exports it through OpenTelemetry | Files and network |
| `serve` | Answers plastermon over a local socket: the record, what is new, and questions waiting for an answer | Socket only |

plaster has no part that talks to a person. That is plastermon's job, a separate program described below. See [decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md).

### The `kernel` part

Blood lets a package declare C functions as a service, and lets a test replace a service with a fake. plaster uses that as its main structural rule:

- Every kernel call is declared in `kernel`, as a service.
- Every other part asks for that service by name. Nothing else declares C functions.
- Tests provide a fake `kernel` that records what was asked of it. So the logic of `launch`, `watch` and `cgroup` can be tested on any machine, including a Mac, without root.
- The real `kernel` is tested separately, on Linux, by tests that create real namespaces.

This is the same idea plaster applies to containers: code says what it needs, and gets nothing else.

Blood first, C as a fallback. A kernel call is made from Blood unless there is a stated reason it cannot be. Where C is used, it is one small function per need, in a file beside `kernel`, with a comment saying why Blood could not do it. See [decision 4](../decisions/0004-kernel-calls-in-one-part-blood-first.md).

### The create sequence

What `launch` does for `plaster create`, in order:

1. Read `config.json`.
2. Start a child process inside new namespaces.
3. In the child: set the hostname, mount what the container needs, and swap the root folder to the bundle's.
4. Put the child in its cgroup and write the limits.
5. Install the kernel filter that reports to the watcher, and start the watcher.
6. The child waits on the named pipe.

`plaster start` opens the pipe. The child then replaces itself with the app.

Everything protective happens before the app's first instruction. Once the app runs, plaster cannot change the walls from outside.

## Watching

The watcher needs the kernel to tell it when the app opens a file, connects to the network or starts a program. Linux offers three ways, and each fits differently.

| Mechanism | What it gives | Fit |
|---|---|---|
| seccomp notification | The kernel pauses chosen system calls and asks a supervisor process to allow or refuse each | Matches "ask before anything new happens" exactly. Each paused call costs time, so it suits rare calls (connect, start a program) better than frequent ones (open a file) |
| fanotify | The kernel reports file opens on a mount, and can ask permission for each | Suits files. Says nothing about the network |
| eBPF | Small programs loaded into the kernel that report anything | Most flexible and lowest overhead. Needs a loader and its own toolchain, which is a lot to drive from Blood |

Both seccomp notification and fanotify have now been driven from a supervisor written in Blood, and their cost measured. See [the watching report](../reports/2026-12-watching-from-blood.md). The outcome is [decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md):

- Files are watched with fanotify. In observe mode it only reports, which costs the app about half a microsecond per open. In manual and auto modes it asks, only about files no rule covers.
- Network connections are watched with seccomp notification, which pauses the call and asks, at about 26 microseconds each.
- eBPF is not used.

One limit to state plainly: a network answer is based on an address read from the app's memory, and a hostile program could change it afterwards. For telemetry, and as a guard against mistakes, this is reliable enough. It is not a wall against a program that is trying to cheat. The manifesto's order, telemetry first and wall second, fits what the kernel can honestly promise.

What the report will look like, and so what the watcher must collect, is sketched in [the observe-mode report](observe-report.md).

## plastermon

plastermon is the one place a person interacts with plaster. It connects to plaster's `serve` part over a local socket.

| A person wants to | plastermon does |
|---|---|
| See what a container did | Shows the report, read from plaster's record |
| See what changed since last time | Lists what is new |
| Decide about something new | Takes the answer, allow once, always allow or refuse, and has the rule written |
| Answer a live question, in manual mode | Shows it while the app is paused, with the time left |

Telemetry for dashboards and alerts does not go through plastermon. It leaves plaster through OpenTelemetry, which is one-way ([decision 6](../decisions/0006-report-through-opentelemetry.md)). plastermon is the two-way channel.

When plastermon is not running, plaster carries on. With no rule and nobody to ask, the container's own setting decides ([decision 7](../decisions/0007-no-rule-and-nobody-to-ask.md)), and what was new waits to be reviewed.

plastermon lives in this repository and has two forms on one protocol: a terminal program, built first, and a local web page ([decision 9](../decisions/0009-plastermon-lives-here-and-has-two-forms.md)). The repository is a Blood workspace holding plaster, plastermon, and a small shared package for the protocol's types.

plastermon works on the same machine first. A person elsewhere can already reach it by logging into the host. A direct connection from another machine is left for later.

## What is fixed for now

- **Linux only**, x86-64 and ARM64. On macOS, plaster runs inside a Linux virtual machine.
- **Started as root.** Running without root is left for later.
- **cgroup version 2 first.** Version 1 only if a test environment needs it.
- **The compiler version is pinned** in `package.blood`. Upgrading is a task of its own.
- **One binary**, statically linked if the musl build works.

## Milestones

Each milestone ends with something a person can run.

| Milestone | Ends with | Proves |
|---|---|---|
| 1. A container runs | `plaster run` starts a program in a bundle, isolated, and its behaviour matches `runc` on a checklist | Blood can do the kernel work |
| 2. Docker can call it | `docker run --runtime=plaster hello-world` works | plaster fits where `runc` sits |
| 3. Observe mode | A readable report of what a container did | Watching works, and which mechanism to keep |
| 4. plastermon and rules | A person reviews what is new in plastermon, and plaster remembers and can refuse | The harness idea holds |
| 5. Dry run | A container whose writes and network calls are simulated | The loop from the seeds is complete |

Milestone 1 is written as issues. Later milestones are written when the one before them ends, because each depends on what the last one found.

## Open questions

- Can `execve`'s argument list be built in Blood, or does that one call stay in C?
- Does the watcher survive under the engine's helper process as expected?
- Do the two watching mechanisms behave the same on a real container with several mounts, and on ARM?
- The protocol between plaster and plastermon.
- Who may connect to plaster's socket.
- Which TLS does plaster use to reach a remote collector?
- How does plaster behave on ARM Linux, where Blood is less tested?
