# Architecture

For one picture of the whole system, see the [system overview](system-overview.md).

Status: design, version 4, 31 December 2026. By the architect. Version 4 adds decisions 11 and 12, the protocol, and what the research examples showed. It will change as the milestones teach us things; when it does, change this page in the same pull request.

Read the [manifesto](../manifesto.md) first. This page says how plaster is put together to do what the manifesto promises.

## Where plaster sits

```
docker CLI          what a person types
Docker engine       pulls images, sets up networks and volumes
plaster             creates one container, and watches it      <- this project
Linux kernel        does the isolating and the observing
```

The engine calls plaster the same way it calls `runc`: it hands over a folder (the bundle) holding a `config.json`, which says how to run the container and where its root folder is, and runs the commands `create`, `start`, `kill` and `delete`. Docker keeps the unpacked image outside the bundle. All of this was recorded from a real engine: see [what Docker sends](../reports/2027-01-what-docker-sends.md). See [decision 1](../decisions/0001-an-oci-runtime-under-docker.md).

One fact shapes the command line. Docker's engine does not call a runtime through the OCI specification alone. It calls it with `runc`'s own command-line flags. Other runtimes that plug into Docker accept the same flags, and plaster has to as well. Which flags are needed has been recorded from a real engine: see [the Docker report](../reports/2027-01-what-docker-sends.md).

## The processes at run time

Three processes matter, and they live for different lengths of time.

| Process | Lives | Job |
|---|---|---|
| `plaster create`, `plaster start` and the other commands | Milliseconds each | Read the bundle, set things up, exit |
| The container's first process | As long as the app | Starts as plaster's own code, prepares its world, then turns into the app |
| The watcher | As long as the app | Receives what the kernel reports about the app, applies rules, writes the report |

`create` and `start` are separate commands, so the container's first process has to pause between them. It waits on a named pipe that `start` opens, the same approach `runc` uses.

The watcher has to outlive the command that launched it. The engine's helper process adopts orphaned processes, so a watcher left behind by `plaster create` stays alive under it. This was seen with a stand-in, under conditions: see [the watcher report](../reports/2027-01-a-watcher-under-docker.md).

## The parts

plaster is one Blood package, in a workspace, that builds one binary. Inside it, the code is split so that only one part touches the kernel directly.

| Part | Does | Touches the kernel |
|---|---|---|
| `cli` | Reads the command line and calls the right part | No |
| `spec` | Reads `config.json` into typed values | No |
| `state` | Keeps each container's status on disk between commands | Files only |
| `report` | Says what went wrong, in both places Docker reads it from: standard error, and the file `--log` names. Warnings go to the log file only when there is one | Files only |
| `probe` | Asks the kernel what it allows on this machine, from a helper process, and changes nothing | Through `kernel` |
| `kernel` | Declares every kernel and C function plaster calls | Yes. The only part that uses FFI |
| `launch` | The create and start sequence: namespaces, root folder, identity, then the app | Through `kernel` |
| `cgroup` | Writes resource limits | Files only |
| `watch` | The watcher process. The kernel reports each path as the app's own. `watch` keeps the container's mounts open so that stays true, cuts ` (deleted)` off a path, and tells the app's opens from others'. It reads the list of mounts from the kernel (`/proc/<pid>/mountinfo`), never from `config.json`, and opens each without following links: an image could otherwise lead the watch to the host's own files | Through `kernel` |
| `rules` | Reads the project's rules and the host's rules, and decides whether an action is covered ([decision 10](../decisions/0010-rules-live-in-the-project-and-on-the-host.md)). The files are TOML, and one that cannot be read stops the container from starting ([decision 11](../decisions/0011-the-rule-file-is-toml.md)). It also writes a host rule when plastermon sends an answer ([decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md)). Matching is pure code with no access to anything | Files only |
| `record` | Writes what the watcher saw to a file, and exports it through OpenTelemetry | Files and network |
| `serve` | Talks to plastermon over a local socket: the record, what is new, and questions waiting for an answer. It pushes a notice when something is new ([decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md)) | Socket only |

plaster has no part that talks to a person. That is plastermon's job, a separate program described below. See [decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md).

### The `kernel` part

Blood lets a package declare C functions as a service, and lets a test replace a service with a fake. plaster uses that as its main structural rule:

- Every kernel call is declared in `kernel`, as a service.
- Every other part asks for that service by name. Nothing else declares C functions.
- Tests provide a fake `kernel` that records what was asked of it. So the logic of `launch`, `watch` and `cgroup` can be tested on any machine, including a Mac, without root.
- The real `kernel` is tested separately, on Linux, by tests that create real namespaces.

This is the same idea plaster applies to containers: code says what it needs, and gets nothing else.

The research so far has needed no C. One example starts a whole container, with its own namespaces and root folder and a program with arguments, and watches its files, from Blood alone. See [the container report](../reports/2026-12-container-in-blood.md). The network filter is installed from Blood alone too, in another example. See [the network filter report](../reports/2027-01-a-network-filter-from-blood.md).

A few kernel calls have no libc name and are reached by number, and the number differs between x86-64 and ARM. `kernel` chooses by processor, and nothing outside `kernel` sees a number.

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

The order inside the child has been run in an example: make the mounts private, mount the root folder onto itself, change into it, swap roots, let the old root go, set the hostname, then become the app.

The child does very little between `fork` and becoming the app: kernel calls, and copying a few words. Anything larger must take the same care, because the child starts as a copy of a program that may have other tasks running.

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

While plaster waits for a question, it also watches for the app's end. Not every kernel ends that wait by itself when the app is gone: 6.8 does not ([the watching report](../reports/2026-12-watching-from-blood.md#asked-before-a-connection-seccomp-notification)).

One limit to state plainly: a network answer is based on an address read from the app's memory, and a hostile program could change it afterwards. For telemetry, and as a guard against mistakes, this is reliable enough. It is not a wall against a program that is trying to cheat. The manifesto's order, telemetry first and wall second, fits what the kernel can honestly promise.

Two things the container example taught about files:

- **The watch is set up from outside.** The parent marks the root folder's file system before the child exists, and the child's own mount changes do not hide it.
- **Opening a folder is not reported** unless an extra flag is set. Whether plaster wants those reports is open.

What the report will look like, and so what the watcher must collect, is sketched in [the observe-mode report](observe-report.md).

## plastermon

plastermon is the one place a person interacts with plaster. It connects to plaster's `serve` part over a local socket.

| A person wants to | plastermon does |
|---|---|
| See what a container did | Shows the report, read from plaster's record |
| See what changed since last time | Lists what is new |
| Decide about something new | Takes the answer, allow once, always allow or refuse, and sends it to plaster, which writes the rule. plastermon offers a wider rule, such as the whole folder, and never widens by itself |
| Answer a live question, in manual mode | Shows it while the app is paused, with the time left |

Telemetry for dashboards and alerts does not go through plastermon. It leaves plaster through OpenTelemetry, which is one-way ([decision 6](../decisions/0006-report-through-opentelemetry.md)). plastermon is the two-way channel.

When plastermon is not running, plaster carries on. With no rule and nobody to ask, the container's own setting decides ([decision 7](../decisions/0007-no-rule-and-nobody-to-ask.md)), and what was new waits to be reviewed.

plastermon lives in this repository and has two forms on one protocol: a terminal program, built first, and a local web page ([decision 9](../decisions/0009-plastermon-lives-here-and-has-two-forms.md)). The repository is a Blood workspace holding plaster, plastermon, and a small shared package for the protocol's types.

### How plastermon is built

The sketch example settled a shape that works ([the sketch report](../reports/2026-12-plastermon-sketch.md)):

| Piece | Does | Waits on |
|---|---|---|
| The screen | Draws, and takes key presses | The keyboard |
| The reader | Reads every line plaster sends and passes it on | The socket |
| The carrier | Sends requests, and acts on answers from the screen and lines from the reader | One queue fed by both |

Nothing asks for news on a timer. One question is the exception: after about 10 quiet seconds plastermon asks once whether plaster still replies, so that it never says `LIVE` above a plaster that is stuck ([decision 18](../decisions/0018-what-the-second-research-round-changed.md)). The screen never touches the socket, so a slow or dead plaster cannot freeze it.

### The protocol

| Point | Choice | Status |
|---|---|---|
| Messages | JSON-RPC 2.0 | Tried in two examples |
| Framing | One message per line | Tried |
| Transport | A Unix socket on the same machine, created for its owner only | Tried |
| Who is connected | The kernel reports the user at the other end. plaster records who gave each answer | Reading it was tried. Refusing on it was not |
| Direction | Both. plastermon sends requests and gets replies. plaster also sends notices that expect no reply | Tried. [Decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md) |
| Message names | `pending.list`, `pending.answer`, `pending.changed` | Decided, and in the `protocol` package |
| Changing a message | A field may be added. A field is never removed or renamed | Decided |

The message shapes, the framing and the rule-file reader live in the shared package, so plaster and plastermon cannot drift apart.

An AI agent can later be given the same protocol through a thin MCP adapter. Blood ships an MCP server core built on the same JSON-RPC package. Not designed.

plastermon works on the same machine first. A person elsewhere can already reach it by logging into the host. A direct connection from another machine is left for later.

## Rules

| Point | Choice | Status |
|---|---|---|
| Where | The project's git repository, and the host | [Decision 10](../decisions/0010-rules-live-in-the-project-and-on-the-host.md) |
| Format | TOML, a list of `[[rule]]` items | [Decision 11](../decisions/0011-the-rule-file-is-toml.md) |
| Who writes host rules | plaster, when plastermon sends an answer | [Decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md) |
| How a file changes | A rule is added at the end, or a whole rule is deleted. Never rewritten | Decision 11 |
| A file that cannot be read | The container does not start | Decision 11 |
| A rule's keys | `container`, `action`, `target`, `verdict` | [Decision 13](../decisions/0013-rule-keys-and-patterns.md) |
| Patterns | For files: an exact path, `*` inside one name, `/**` for a folder and everything under it. For the network: an exact address and port, any port, an address range, any address | Decision 13 |
| When rules disagree | A refusal wins | Decision 13 |
| How wide a new rule is | The person picks in plastermon. Nothing widens by itself | Decision 13 |

plaster sees network addresses, not names, because that is what the kernel reports. A rule cannot name a website.

## What the research has shown

Each row is a small program in [`examples/`](../../examples/README.md) that ran, with a report. They are evidence and patterns to follow. None is plaster's code.

| Question | Answer | Example |
|---|---|---|
| Can Blood make kernel calls? | Yes, directly and through a small C file | `kernel-probe`, `fork-in-namespaces` |
| Can Blood start a whole container with no C? | Yes | `container-in-blood` |
| Can a Blood supervisor be asked before a connection or a file open? | Yes. About 26 microseconds per question | `ask-before-connect`, `ask-before-open`, `watch-cost` |
| Can Blood send OpenTelemetry? | Yes, to a stand-in receiver | `report-through-opentelemetry` |
| Can two Blood programs talk over a local socket? | Yes, both ways, with a pushed notice | `service-and-surface`, `plastermon-sketch` |
| Can Blood draw and test a terminal screen? | Yes | `review-screen`, `plastermon-sketch` |
| Can a program edit a rule file and keep a person's comments? | Yes | `rules-in-toml` |
| Do patterns cut the number of questions? | From 8 to 1 on a made-up morning of 12 events | `rule-patterns` |

## What is decided about watching and rules, ahead of building them

From [decision 17](../decisions/0017-what-the-first-research-round-changed.md):

- **The file watch is set in two places at once:** the root folder's file system, and every mount inside the container. The record says when a container could have stepped out.
- **A project names its rule file with an environment setting on the container.** plaster accepts it only as a full path inside a folder the machine's owner has allowed.
- **File rules stop mistakes, not a program that wants to get round them.** plastermon shows the real path that arrived.

From [decision 18](../decisions/0018-what-the-second-research-round-changed.md):

- **When the watcher ends, the kernel does two opposite things.** For files it allows everything. For the system calls plaster is asked about, such as `connect`, it refuses them. While plaster only observes, the container runs on, and the record and the log say when the watching ended. Where rules are meant to block, the container is stopped.
- **One socket for each container**, in one folder that plastermon looks through. The protocol gets `record.read` and `record.changed`.

From [decision 19](../decisions/0019-a-container-is-named-by-a-setting.md):

- **A container tells plaster its name with an environment setting.** Runs with the same name are the same container. Without it plaster cannot compare one run with another, and plastermon says so.

## Two rules that research gave us

Both were learned the hard way in January 2027, and both hold for every part.

- **Where the kernel can say what is true, the kernel decides.** The list of a container's mounts comes from `/proc/<pid>/mountinfo`, not from `config.json` ([the layers report](../reports/2027-01-watching-a-layered-root.md)). Which cgroup a process is in comes from `/proc/<pid>/cgroup`, not from a message that says so ([the systemd report](../reports/2027-01-a-cgroup-from-systemd.md)). Which mount namespace a new process is in comes from the kernel, before plaster changes any mount: that check exists because a test once destroyed the machine it ran on. A file or a message says what someone wants. Only the kernel says what is.
- **What arrives over anything shared is not believed without checking who sent it.** A bus, a socket others can reach, a folder others can write to. A process is named by a descriptor opened while plaster is its parent, never by a bare number, because a number can belong to another process a moment later ([the watcher report](../reports/2027-01-a-watcher-under-docker.md)).

## What is fixed for now

- **Linux only**, x86-64 and ARM64. On macOS, plaster runs inside a Linux virtual machine.
- **Started as root.** Running without root is left for later.
- **cgroup version 2 first.** Version 1 only if a test environment needs it.
- **The compiler version is pinned** in `workspace.blood`, for every package in the workspace. Each example pins its own in its `package.blood`. Upgrading is a task of its own.
- **One binary**, statically linked if the musl build works.

## Milestones

The plan by version is in [the road map](../roadmap.md). It replaced the five milestones this section used to hold ([decision 14](../decisions/0014-road-map-by-version.md)). In short: 0.0.1 to 0.0.4 lead to 0.1.0, where Docker can call plaster; 0.2.0 is plaster observing and plastermon showing it; asking and rules come after.

Each version ends with something a person can run.

## Open questions

Answered since version 3:

- `execve`'s argument list can be built in Blood. No C is needed.
- The protocol's shape is known and has run, and its message names are decided.
- A rule's keys and patterns are decided ([decision 13](../decisions/0013-rule-keys-and-patterns.md)).
- The watcher survives under the engine's helper process. See [the watcher report](../reports/2027-01-a-watcher-under-docker.md).
- The network filter can be installed from Blood. See [the network filter report](../reports/2027-01-a-network-filter-from-blood.md).

Still open:

- Does the network watch behave the same on a real container, and do both watches on ARM? File watching works on a root folder Docker builds from layers, with limits: see [the layers report](../reports/2027-01-watching-a-layered-root.md).
- Does plaster want reports of folders being opened?
- How a container is matched to its project's rules, and whether rules travel inside the image.
- What plastermon does when plaster goes away and comes back; more than one plastermon at once.
- Whether plaster refuses a connection to its socket from another user, or only records who it was.
- Which TLS does plaster use to reach a remote collector?
- How does plaster behave on ARM Linux, where Blood is less tested?
