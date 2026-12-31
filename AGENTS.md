# plaster

A container runtime, written in Blood, that learns what your app needs and asks before anything new happens. Design stage: there is no code yet.

## Route

Read these before doing any work or opening a pull request:

- **Why the project exists and what it must stay true to:** [docs/manifesto.md](docs/manifesto.md)
- **Roles, flow of work and risk rules (normative):** [docs/working-agreement.md](docs/working-agreement.md)
- **All other docs:** [docs/README.md](docs/README.md)
- **Writing Blood:** load `skills/blood/SKILL.md` from the [Blood repository](https://github.com/anomalyco/blood) first. Blood is new and pre-alpha; do not write it from memory.

## Rules

- Work only from a GitHub issue. Do what the issue asks and nothing more.
- Every change goes through a pull request. Never push to `main` or `develop`.
- Follow the issue's `risk:low` or `risk:high` label. A pull request is high risk whatever its label if it touches FFI or unsafe code, kernel calls, the rule file format, the command-line interface, CI configuration, or anything outside its issue's scope.
- High risk means stop and ask the architect before merging. When unsure, escalate.
- Write the product name as `plaster`, always lowercase.
- When a change makes a doc untrue, fix the doc in the same pull request.
