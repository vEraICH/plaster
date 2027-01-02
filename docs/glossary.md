# Glossary

Status: reference, 31 December 2026. By a builder agent.

The terms plaster's docs use, in alphabetical order. plaster is at the design stage, so entries about plaster say how it is meant to work.

The last column links to the decision that defines the term or says how plaster uses it. Where no decision does, it links to the page that explains the term best.

| Term | Meaning | See |
| --- | --- | --- |
| bundle | The folder a container engine hands to an OCI runtime. It holds a `config.json` that says how to run the container and where its root folder is. Docker keeps the unpacked image somewhere else and gives its full path. | [Architecture](design/architecture.md) |
| cgroup | Short for control group: a Linux kernel feature that limits what a group of processes may use, such as memory and processor time. plaster puts each container in its own cgroup and writes the limits there. | [Architecture](design/architecture.md) |
| collector | A program that receives telemetry and passes it on to other tools, such as Grafana. plaster sends to an OpenTelemetry collector only when a person has configured its address. | [Decision 6](decisions/0006-report-through-opentelemetry.md) |
| container | An app running on Linux with its own view of the system, such as its own root folder and process list. It shares the host's kernel, so it is not a virtual machine. | [Container report](reports/2026-12-container-in-blood.md) |
| fanotify | A Linux kernel feature that reports when files are opened, and can ask permission first. plaster uses it to watch files. | [Decision 5](decisions/0005-watch-with-fanotify-and-seccomp-notification.md) |
| FFI | Short for foreign function interface: the way a Blood program calls C functions, including the ones that reach the kernel. In plaster only one part, `kernel`, may use it. | [Decision 4](decisions/0004-kernel-calls-in-one-part-blood-first.md) |
| JSON-RPC | A small standard for sending requests, replies and notices as JSON text. plaster and plastermon use it to talk to each other. | [Architecture](design/architecture.md#the-protocol), [decision 12](decisions/0012-plaster-pushes-and-plaster-writes.md) |
| namespace | A Linux kernel feature that gives a process its own private view of one thing, such as the hostname, the mounts, the processes or the network. A container is started inside several of them. | [Architecture](design/architecture.md) |
| observe mode | The mode in which plaster records and reports what is new, and does not ask or block. It is meant for first runs. | [Manifesto](manifesto.md#modes), [decision 5](decisions/0005-watch-with-fanotify-and-seccomp-notification.md) |
| OCI runtime | The component a container engine such as Docker calls to create one container. OCI is the Open Container Initiative, whose specification fixes how the runtime is called. | [Decision 1](decisions/0001-an-oci-runtime-under-docker.md) |
| OpenTelemetry | An open standard for sending logs, traces and metrics to monitoring tools. plaster reports through it, in one direction only: nothing comes back. | [Decision 6](decisions/0006-report-through-opentelemetry.md) |
| pattern | A rule's target written to cover more than one thing, such as `/app/cache/**` for a folder and everything under it. Only a small fixed set of forms is allowed. | [Decision 13](decisions/0013-rule-keys-and-patterns.md) |
| plaster | This project: an OCI runtime, written in Blood, that runs a container, watches what it does and applies rules. It is a service only, and never talks to a person. | [Decision 1](decisions/0001-an-oci-runtime-under-docker.md), [decision 8](decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) |
| plastermon | The separate program where a person sees what containers did and answers plaster's questions. It has two forms, a terminal program and a local web page. | [Decision 8](decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md), [decision 9](decisions/0009-plastermon-lives-here-and-has-two-forms.md) |
| rule | A written answer about what a container may do, made of four keys: `container`, `action`, `target` and `verdict`. Rules live in the project's repository and on the host. | [Decision 10](decisions/0010-rules-live-in-the-project-and-on-the-host.md), [decision 13](decisions/0013-rule-keys-and-patterns.md) |
| `runc` | The OCI runtime Docker normally uses. plaster takes its place, and has to accept the same command-line flags. | [Decision 1](decisions/0001-an-oci-runtime-under-docker.md), [architecture](design/architecture.md#where-plaster-sits) |
| seccomp notification | A Linux kernel feature that pauses a chosen system call and asks another process whether to allow it. plaster uses it to watch network connections. | [Decision 5](decisions/0005-watch-with-fanotify-and-seccomp-notification.md) |
| TOML | A plain text format for settings, in which text is always in quotes and indentation means nothing. plaster's rule files are written in it. | [Decision 11](decisions/0011-the-rule-file-is-toml.md) |
| Unix socket | A way for two programs on the same machine to talk, which appears as a file and never goes over the network. plastermon connects to plaster through one. | [Architecture](design/architecture.md#the-protocol) |
| verdict | The part of a rule that gives the answer: `allow` or `refuse`. In the working agreement, the word also means the architect's answer on a high-risk pull request. | [Decision 13](decisions/0013-rule-keys-and-patterns.md), [working agreement](working-agreement.md) |
