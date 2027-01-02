# Road map

Agreed by the owner and the architect on 1 January 2027, as [decision 14](decisions/0014-road-map-by-version.md). It will be adjusted as we learn. plaster is at the design stage, and every version below 0.1.0 is a building step, not something to use.

Each version is a milestone on GitHub with the same name. The issues in a milestone are the work for that version.

## The versions

| Version | What it can do | Ends with |
|---|---|---|
| **0.0.1** | plaster runs a container from a folder | `plaster run` starts a program from a bundle, isolated. It refuses what it cannot do safely, warns about every setting it ignores, does not change the machine it runs on while setting up, and gives the same result as `runc` on a test bundle |
| **0.0.2** | It works on ARM | The same, checked on the Linux virtual machine of an ARM Mac, with any fixes that brings |
| **0.0.3** | The commands Docker uses | `create`, `start`, `kill` and `delete`, called the way a real Docker engine calls them, and plaster remembers each container between calls. `state` too, which the specification asks for and Docker never called |
| **0.0.4** | A real image starts | What the two recorded images need before they start at all: the `cgroup` and `time` namespaces, the ten mounts, the devices in `/dev`, the cgroup, and the terminal |
| **0.0.5** | A real image is held | What keeps a container from harming its host: the reduced capabilities, the masked and read-only paths, and the two filters Docker asks for, for system calls and for devices. plaster says at every run which guard it did not apply |
| **0.1.0** | **Docker can call plaster** | `docker run --runtime=plaster` starts a small real image and a shell in it, on x86-64 and on ARM, with Docker's direct cgroup driver. The README says at the top what it does not hold yet: the systemd cgroup driver. There is no watching |
| 0.1.x | No new functions | Fixes, hardening, tests and docs |
| **0.2.0** | plaster observes, and plastermon shows it | plaster records what a container did, report only, and offers it on a local socket. plastermon connects and shows it live. No asking and no rules |
| 0.2.x | No new functions | Fixes, hardening, tests and docs |
| next | The backlog | See below |

## The backlog, in the order we expect to take it

1. Asking and rules: plaster asks, plastermon answers, rules are written.
2. OpenTelemetry export, for Grafana and other tools.
3. A remote plastermon, the local web page, and an AI agent as a surface.
4. A dry run: a container whose writes and network calls are simulated.

Ideas the owner named on 2 January 2027, kept here so they are not lost. They have no version and no order:

- A question card in plastermon, like Claude Code's, for when plaster asks. It belongs with asking and rules.
- Setting a container's mode, manual or auto, from plastermon. It belongs with asking and rules too.
- A command beside the screen that prints and ends, for scripts and agents.

## The rules that go with it

- **0.1.0 is the first version that "works".** The owner's test: Docker can call it. If Docker cannot, nobody can use it.
- **One version for the whole repository.** plaster, plastermon and the `protocol` package share it, because they must match each other.
- **The number in the code is the version being built.** A tag marks the day it is released.
- **A release is a merge into `main`, with a tag, after the owner has approved it.** There is none before 0.1.0, but each 0.0.x version is offered to `main` in a pull request the owner merges, and the owner marks it with a tag. Only the owner can release. The steps are in [how a version is released](release.md).
- **From 0.1.0 on, a patch version adds no functions.** Before 0.1.0, each 0.0.x is a building step and does add functions.
- **Each version has questions to answer first.** They are issues labelled `kind:research`, in the milestone of the version they protect. A research issue is done when it has a runnable example, its own trial record, and a report. See [Research that runs code](README.md).
- **Issues for a later version are written when the one before it is nearly done.** Written earlier, they go out of date.

## What changes for what already exists

- The milestone "Milestone 1: a container runs" is now **0.0.1**.
- **plastermon pauses after its skeleton.** The `protocol` package and `plastermon --version` are in. Its next work is 0.2.0.
- The five milestones in [the architecture](design/architecture.md) are replaced by this page. Its "Dry run" is in the backlog.

## What a version below 0.1.0 does not protect against

Until 0.0.5, a program started by plaster cannot see the host's files, but it is still full root: it has every capability and can write kernel settings under `/proc/sys`. So plaster is for programs we trust, in a lab machine. Taking those powers away is 0.0.5.

## What we are least sure of

0.0.5. What Docker really sends to a runtime has been recorded, in [this report](reports/2027-01-what-docker-sends.md), and it showed that the old 0.0.4 was two steps: starting a real image, and holding it. So 0.0.4 was split on 1 January 2027, as this page said it might be.

**The system call filter is in 0.1.0**, as part of 0.0.5 ([decision 17](decisions/0017-what-the-first-research-round-changed.md)). Research showed that plaster can build and install it from Blood, with the same answers as `runc` ([report](reports/2027-01-a-system-call-filter-from-blood.md)). Not yet shown: the same on ARM. If ARM turns out hard, the filter ships for x86-64, and plaster says at every run on ARM that it is not applied.

**The device filter is in 0.1.0 too**, as part of 0.0.5 ([decision 18](decisions/0018-what-the-second-research-round-changed.md)). Without it, root in an ordinary Docker container can read the host's disks ([report](reports/2027-01-a-device-filter-from-blood.md)). The same condition about ARM holds.

**The systemd cgroup driver** is what ordinary servers use. plaster builds the direct way first and refuses the systemd way by name. The systemd way is a step of its own, after its research (issue #114).
