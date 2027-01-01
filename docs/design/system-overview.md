# System overview

Approved by the owner on 31 December 2026. It shows the design as decided up to [decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md). This is the design. Very little of it is built: plaster can start one isolated program from a folder, and it does not yet watch, ask, write rules or work under Docker. What each version adds is in [the road map](../roadmap.md).

This page is the source. When the design changes, change the diagram source and the tables here first, then redraw the two pictures: [`assets/system-overview.svg`](../assets/system-overview.svg), shown below, and [`assets/system-overview.pdf`](../assets/system-overview.pdf), which adds the reading notes.

## The picture

<img src="../assets/system-overview.svg" alt="plaster system overview: a person answers in plastermon and watches Grafana; plastermon and plaster talk over a local socket; plaster sends telemetry through a collector to Grafana; Docker calls plaster, which starts the container, reads and adds rules, writes a local record, and hears from the Linux kernel what the container does" width="420">

The two tinted boxes, plaster and plastermon, are this project. Everything else already exists and plaster fits into it.

## The picture as text

The same diagram in Mermaid, for agents and for editing. GitHub's website draws it. GitHub's phone app shows it as text, which is why the picture above is a drawn file.

```mermaid
flowchart TD
    person(["person: devops or developer"])
    plastermon["plastermon<br/>terminal, later a web page"]
    grafana["Grafana<br/>or any tool you already use"]
    collector["collector<br/>OpenTelemetry"]
    plaster["plaster<br/>the container runtime"]
    docker["Docker<br/>docker run, engine"]
    rules[("rules<br/>TOML files")]
    record[("local record")]
    container["container<br/>your app, or an AI agent's tools"]
    kernel["Linux kernel<br/>fanotify, seccomp notification"]

    person -- answers --> plastermon
    person -- watches --> grafana
    plaster -- "pushes a notice, replies" --> plastermon
    plastermon -- "asks, sends answers" --> plaster
    plaster -- telemetry --> collector
    collector --> grafana
    docker -- "run this" --> plaster
    plaster -- starts --> container
    plaster -- "reads, adds" --> rules
    plaster -- writes --> record
    container -- "opens files, connects" --> kernel
    kernel -- "reports what the app does, asks first" --> plaster

    classDef ours fill:#fdeef0,stroke:#c81a33,stroke-width:2px
    class plaster,plastermon ours
```

## The parts

| Part | What it is | Ours? |
|---|---|---|
| plaster | The container runtime. A service that starts the app, watches it, asks when something is new, and remembers the answer. It never talks to a person | Yes |
| plastermon | The only place a person answers plaster or reviews what is new. A terminal program first, a local web page later | Yes |
| Docker | The command line and engine a person already uses. The engine calls plaster as its runtime | No |
| container | The app being run. Later, an AI agent's tools | No |
| Linux kernel | Tells plaster what the container does: fanotify for files, seccomp notification for the network | No |
| rules | TOML files, in the project's git repository and on the host | Format is ours |
| local record | What happened, written by plaster. The source for reports | Yes |
| collector | An OpenTelemetry collector that receives plaster's telemetry | No |
| Grafana | Dashboards, or any other tool that reads OpenTelemetry | No |

## The connections

| From | To | What passes | How | Decided in |
|---|---|---|---|---|
| person | plastermon | Answers and reviews | Keyboard | [8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) |
| person | Grafana | Looking at dashboards | Browser | [6](../decisions/0006-report-through-opentelemetry.md) |
| plaster | plastermon | A notice that something is new, and replies | JSON-RPC over a local Unix socket | [12](../decisions/0012-plaster-pushes-and-plaster-writes.md) |
| plastermon | plaster | Requests for the list, and answers | The same socket | [12](../decisions/0012-plaster-pushes-and-plaster-writes.md) |
| plaster | collector | Logs and traces | OpenTelemetry (OTLP) | [6](../decisions/0006-report-through-opentelemetry.md) |
| collector | Grafana | Telemetry | The collector's own exporters | Not ours |
| Docker | plaster | "Create and start this container" | The OCI runtime command line | [1](../decisions/0001-an-oci-runtime-under-docker.md) |
| plaster | container | Starts it in its namespaces | Kernel calls | [4](../decisions/0004-kernel-calls-in-one-part-blood-first.md) |
| container | Linux kernel | Opens files, connects to the network | System calls | Not ours |
| Linux kernel | plaster | Reports what the app does, and asks first for the network | fanotify, seccomp notification | [5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md) |
| plaster | rules | Reads both places, adds a host rule | TOML files | [10](../decisions/0010-rules-live-in-the-project-and-on-the-host.md), [11](../decisions/0011-the-rule-file-is-toml.md), [12](../decisions/0012-plaster-pushes-and-plaster-writes.md) |
| plaster | local record | What happened | A file | [6](../decisions/0006-report-through-opentelemetry.md) |

## Follow one event

1. Docker tells plaster to run a container. plaster starts it.
2. The app opens a file or connects somewhere. The kernel tells plaster, and for the network it asks plaster first.
3. plaster looks in the rules. A rule answers it, or nothing covers it.
4. If nothing covers it, plaster pushes a notice to plastermon. A person answers. "Always allow" becomes a new host rule, written by plaster. With nobody to ask, a per-container setting decides ([decision 7](../decisions/0007-no-rule-and-nobody-to-ask.md)).
5. Either way plaster writes it to the local record and sends it as telemetry, so it shows up in Grafana.

## Two ways to look

- **Grafana is one-way.** It shows what happened across many hosts. It cannot answer plaster.
- **plastermon is two-way**, on the machine itself. It is where a decision is made.

## Left out of the picture

- **Rules live in two places**: the project's git repository, reviewed in pull requests, and the host. Both are "rules" here.
- **An AI agent as a third surface**, asking plaster what its container may do. A later route, not designed.
- **A remote plastermon.** Same machine first.
- **On a Mac**, everything from Docker down runs inside a Linux virtual machine.
- **plaster's inner parts.** Those are in the [architecture](architecture.md).

## What has run so far

- As small [examples](../../examples/README.md) in Blood: the kernel asking, telemetry sending, the socket conversation with a pushed notice, the terminal screen, and adding a rule to a TOML file.
- Not yet: Docker calling plaster, a real container under watch, a real collector and Grafana, plaster writing a host rule.
