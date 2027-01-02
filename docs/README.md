# plaster docs

For people and agents working on plaster itself. To learn what plaster is, start with the [project README](../README.md). The rules for working here are in [AGENTS.md](../AGENTS.md).

| Page | Covers |
| --- | --- |
| [`manifesto.md`](manifesto.md) | Why plaster exists, what it is and is not, what we believe, and the decisions still open |
| [`roadmap.md`](roadmap.md) | The plan by version: what each version can do, what it ends with, the backlog, and the rules that go with it |
| [`release.md`](release.md) | How a version is released: seven steps, and the owner approves each release before anything is merged into `main` |
| [`working-agreement.md`](working-agreement.md) | Who does what, how risk is decided, and which machine does what |
| [`orchestrator.md`](orchestrator.md) | How the Orchestrator carries out the rules: one pass, the briefs for builders and reviewers, and its first-run check |
| [`lab.md`](lab.md) | The throwaway virtual machine: how to make it, prove it, use it, start `runc` or Docker in it, and what it cannot do |
| [`glossary.md`](glossary.md) | The terms these docs use, each explained in one or two plain sentences |
| [`../assets/brand/`](../assets/brand/README.md) | The logo and every file made from it: the mark, a small version for browser tabs, an app tile, an avatar and the share card, with the script that builds them |
| [`design/system-overview.md`](design/system-overview.md) | One picture of the whole system, as a diagram in text with tables of the parts and connections. Agents read this one |
| [`assets/system-overview.svg`](assets/system-overview.svg), [`.pdf`](assets/system-overview.pdf) | The same picture as drawn files: the SVG is shown in the overview page, the PDF is sized for a phone and adds reading notes |
| [`decisions/`](decisions/) | Numbered records of decisions that have been made, one page each |
| [`design/architecture.md`](design/architecture.md) | Where plaster sits, its processes and parts, how it watches, and the milestones |
| [`design/observe-report.md`](design/observe-report.md) | A sketch of the report a person reads after a container has run |
| [`design/seeds.md`](design/seeds.md) | The four ideas the project grew from, and how three of them became the permission harness |
| [`design/ux/`](design/ux/README.md) | The Designer's pages: what a person sees and reads in plastermon, and the words plaster prints |
| [`reports/2026-12-blood-first-contact.md`](reports/2026-12-blood-first-contact.md) | What Blood offers a container runtime, and the first kernel calls made from it |
| [`reports/2026-12-watching-from-blood.md`](reports/2026-12-watching-from-blood.md) | The kernel's two ways of watching, driven from Blood, and what they cost |
| [`reports/2026-12-opentelemetry-from-blood.md`](reports/2026-12-opentelemetry-from-blood.md) | Sending plaster-style telemetry in the OpenTelemetry standard, and where its AI conventions stand |
| [`reports/2026-12-plastermon-from-blood.md`](reports/2026-12-plastermon-from-blood.md) | A service and a surface talking over a local socket, a terminal screen, and the other Blood packages plastermon and the rule file can use |
| [`reports/2026-12-rules-in-toml.md`](reports/2026-12-rules-in-toml.md) | A rule file in TOML: read, decided from, and added to by a program with a person's comments kept |
| [`reports/2026-12-plastermon-sketch.md`](reports/2026-12-plastermon-sketch.md) | The screen, the socket and the rule file in one program, with a question arriving while the screen is open |
| [`reports/2026-12-rule-patterns.md`](reports/2026-12-rule-patterns.md) | Patterns in rules: one rule for a folder or an address range, how many questions that saves, and a proposal |
| [`reports/2026-12-container-in-blood.md`](reports/2026-12-container-in-blood.md) | A whole container started and watched from Blood with no C, and what that means for milestone 1 |
| [`reports/2026-12-first-trial-of-the-team.md`](reports/2026-12-first-trial-of-the-team.md) | What happened when the Orchestrator, builders and reviewers first worked on plaster: what worked, what Blood taught them, and what it means for planning |
| [`reports/2027-01-what-docker-sends.md`](reports/2027-01-what-docker-sends.md) | What Docker really sends to a runtime: every command and setting, what its helper process expects, and a proposed list of tasks for 0.0.3 and 0.0.4 |
| [`reports/2027-01-plaster-beside-runc.md`](reports/2027-01-plaster-beside-runc.md) | `plaster run` and `runc run` on the same bundles: what matches, every difference and whether it is a defect, the times, and the scripts to rerun it |
| [`reports/2027-01-watching-a-layered-root.md`](reports/2027-01-watching-a-layered-root.md) | File watching on a root folder Docker builds from layers: where to set the watch, which path arrives, what the app sees when refused, what is missed, and how `PLASTER_RULES` reaches the runtime |
| [`reports/2027-01-a-watcher-under-docker.md`](reports/2027-01-a-watcher-under-docker.md) | A process left behind by `create` under Docker's helper: who its parent is, how it learns of the end, what it must close, and how `delete` knows it is gone |
| [`reports/2027-01-a-system-call-filter-from-blood.md`](reports/2027-01-a-system-call-filter-from-blood.md) | Docker's system call filter built and installed from Blood with no C library: how it compares with `runc`'s, when in `create` it goes on, and what has to be kept up to date |
| [`reports/2027-01-a-cgroup-from-systemd.md`](reports/2027-01-a-cgroup-from-systemd.md) | Asking systemd for a container's cgroup from Blood: what `runc` sends, over which socket, what happens when it fails, and a lab machine with systemd in it |
| [`reports/2027-01-a-device-filter-from-blood.md`](reports/2027-01-a-device-filter-from-blood.md) | Docker's device filter built and attached from Blood: what the kernel wants, how it compares with `runc`'s and systemd's, and what a container can reach without it |
| [`reports/2027-01-plaster-on-arm.md`](reports/2027-01-plaster-on-arm.md) | The first run on ARM, on the owner's Mac: every check and `plaster run` pass, and how Blood was installed on a slow connection |
| [`reports/2027-01-blood-0-0-30.md`](reports/2027-01-blood-0-0-30.md) | The move from Blood 0.0.28 to 0.0.30: what broke, what each fix was, how long it took, and an example that does not end on an older kernel |
| [`reports/2027-01-when-plastermon-loses-plaster.md`](reports/2027-01-when-plastermon-loses-plaster.md) | What plastermon does when plaster is killed, stuck or replaced, several plastermons at once, and the smallest thing the protocol must add for it |
| [`reports/2027-01-a-network-filter-from-blood.md`](reports/2027-01-a-network-filter-from-blood.md) | The filter that makes the kernel ask before a connection, put on from Blood with no C: how the questions reach another process, what the filter does not see, and what happens when the watcher ends |
| [`reports/2027-01-painting-in-line.md`](reports/2027-01-painting-in-line.md) | A terminal screen that prints into the normal flow, with a small live area below, as Claude Code does: that Blood can do it, what it costs, and where it leaves marks |
| [`research/2026-12-31-competitors.md`](research/2026-12-31-competitors.md) | Who else watches container behaviour, where plaster has room, and lessons from Mint |

## Folders

| Folder | Holds | File names |
| --- | --- | --- |
| `decisions/` | What was decided, why, and what was not tried | `0001-short-name.md`, numbered in order |
| `design/` | How something is meant to work, before and while it is built | `short-name.md` |
| `research/` | Input for a design: what others do, what was read. Not a decision | `YYYY-MM-DD-short-name.md` |
| `reports/` | What happened when something was run or tested | `YYYY-MM-short-name.md` |

## Research that runs code

When a question is answered by running something, keep what was run. It is the reference that people and agents come back to.

1. A runnable example under [`examples/`](../examples/README.md), one folder per topic, with comments in the code and names for the magic numbers.
2. An entry in `examples/README.md` that says what the example shows, in words someone new to Blood can follow.
3. A report under `reports/` that gives the question, the short answer, what was run, what it means for the design, and what was not tried. It links to the example.
4. A `README.md` in the example's folder with a **Checked** table: date, Blood version, machine, what was run, result. A later trial on a newer Blood adds a row and never replaces one. No page states a Blood version for all examples at once.

## Conventions

- File names are lowercase with hyphens.
- Each page says what it is in its first lines: a status, or a date and who decided.
- When a decision changes, add a new decision page. Do not rewrite an old one.
- The product name is always written `plaster`, in lowercase.
