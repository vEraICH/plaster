# Decision 14: a road map by version, and 0.1.0 means Docker can call plaster

1 January 2027. Decided by the owner, with the architect. The road map itself is [`docs/roadmap.md`](../roadmap.md). This page records why.

## Decision

1. **Work is planned by semantic version.** Each version is a GitHub milestone.
2. **0.1.0 is the first version that "works", and it means Docker can call plaster.** The steps before it are 0.0.1 to 0.0.4.
3. **From 0.1.0 on, a minor version adds functions and a patch version adds none.**
4. **0.2.0 is plaster observing and plastermon showing it**, on the same machine.
5. **Everything not yet planned is in a backlog**, ordered, with asking and rules first.
6. **One version for the whole repository.** A release is a merge into `main` with a tag, and only the owner releases.

## Why

- **"Docker can call it" is the owner's minimum for "it works".** A runtime that only runs from a folder can be tried by its authors and by nobody else. Docker is how people run containers.
- **Small steps before 0.1.0** because Docker support is the part we know least about. Each 0.0.x ends with something that can be run and checked.
- **Patch versions that add nothing** give a time to fix and harden what exists before more is built on it. The first day of building showed how quickly a new function brings new faults.
- **plastermon after Docker** because a plastermon that shows what real Docker containers do is worth far more than one that shows a test folder.
- **One version** because plaster, plastermon and the protocol between them must match.

## What was not chosen

- **0.1.0 as "plaster runs a container from a folder".** The architect's first proposal. The owner judged that it is not yet something that works.
- **Asking and rules before Docker.** Asking is what makes plaster different from `runc`, and the architect would have taken it first. The owner put Docker first: being usable comes before being different.
- **plastermon built alongside plaster now.** Its skeleton is in. Going further now would take builders from the path to 0.1.0.

## What this changes

- The code said version 0.1.0. It becomes 0.0.1, and rises with each step.
- The five milestones in the architecture are replaced by the road map.
- The research questions nobody had planned become issues, each in the version it protects.
