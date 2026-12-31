# Decision 8: plaster is the service, plastermon is the surface

31 December 2026. Proposed and decided by the owner. The architect agrees.

## Decision

- **plaster** is a service only. It runs containers, watches them, writes the record of each run, exports to OpenTelemetry, and holds questions that are waiting for an answer. It never interacts with a person.
- **plastermon** is a separate program and the one place a person interacts with plaster. It shows what containers did, lists what is new, and takes every answer: allow once, always allow, refuse.
- Everything that needs a person goes through plastermon, whether that person is on the same machine or, later, another one.
- plastermon works on the same machine first. Connecting from another machine is a later milestone, for when Blood's TLS has matured.

## Why

- plaster has no screen of its own to use. Docker's engine starts it in the background, and the container's terminal belongs to the app.
- OpenTelemetry is one-way. It carries telemetry out to dashboards and alerts, and nothing comes back, so answers need a second, two-way channel.
- One surface for reports, reviews and questions means a person has one place to look.
- A service with no interactive parts is smaller, easier to reason about, and easier to trust beside every container.
- The same split is used by OpenSnitch, a Linux firewall that asks before a program may connect: a background service, and a separate screen that talks to it. Because that service's interface is open, other people have written their own screens for it.

## What this changes

- The `plaster report` console command planned in [the report sketch](../design/observe-report.md) moves to plastermon.
- The `ask` and `report` parts in [the architecture](../design/architecture.md) leave plaster. In their place plaster gains one part that serves plastermon over a local socket.
- plaster must behave sensibly when plastermon is not running. [Decision 7](0007-no-rule-and-nobody-to-ask.md) already says how: the container's setting decides, and new behaviour waits to be reviewed.
- Milestone 4 becomes "plastermon and rules".

## Why the name

`plastermon`, for monitor. It names what a person does there, watch and decide, and not the form it takes, which may change from a terminal program to something else. It was preferred over `plasterui`.

## Still open

The first two points below were settled the same day by [decision 9](0009-plastermon-lives-here-and-has-two-forms.md), and where a rule is written by [decision 10](0010-rules-live-in-the-project-and-on-the-host.md).

- Whether plastermon is a terminal program, a local web page, or both.
- Whether it lives in this repository or its own.
- The protocol between the two. JSON-RPC over a local socket is the working idea, because MCP is built on JSON-RPC, which would make an adapter for AI assistants thin.
- Who may connect to plaster's socket. Whoever can connect can approve.
- Where an "always allow" rule is written: the project's repository, the host, or both.
- Whether plaster ever pauses an app in production to wait for an answer from plastermon.

## What was not tried

- Blood's terminal UI package and JSON-RPC package. Both are listed in Blood's repository and neither has been used here.
