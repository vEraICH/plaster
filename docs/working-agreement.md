# Working agreement

Status: normative. Agreed 2026-12-31.

How plaster is run: who does what, how work flows, and how risk is decided. Agents working in this repository follow this page.

## Roles

- **Owner:** the repository owner. Sets direction together with the architect, and approves the manifesto and major decisions.
- **Architect:** Claude, working with the owner in architect sessions. Owns design and direction with the owner, writes the issues, and gives the verdict on high-risk pull requests.
- **Orchestrator agent:** assigns issues to sub-agents, coordinates them, and approves and merges routine pull requests. Runs in the cloud.
- **Builder and reviewer sub-agents:** do the implementation and first-line review. Run in the cloud.

## Repository

- Public, MIT licensed.
- `main` and `develop` are protected. Every change goes through a pull request. (`develop` is still to be created.)
- GitHub issues are the task system.
- The product name is always written `plaster`, in lowercase, matching the command-line tool.

## Flow of work

1. The architect writes each issue, with acceptance criteria and a risk label.
2. The Orchestrator assigns issues to builders.
3. A builder opens a pull request that does what the issue asks and nothing more. A reviewer agent reviews it.
4. The Orchestrator approves and merges routine pull requests. For anything high risk, the Orchestrator must ask the architect first and wait for a verdict.

## How risk is decided

- The architect labels every issue `risk:low` or `risk:high` when writing it, so the risk call is made up front and not by the team doing the work.
- A pull request is treated as high risk regardless of its issue label if it touches any of:
  - FFI or unsafe code
  - kernel calls
  - the rule file format
  - the command-line interface
  - CI configuration
  - anything outside the scope of its issue
- When unsure, the Orchestrator escalates.

## Still to settle

- How the Orchestrator reaches the architect. Proposed: add a `needs-architect` label to the pull request and stop; the architect works through those in the next architect session.
- Which GitHub identity the Orchestrator approves with. GitHub does not let the account that opened a pull request approve it, so the Orchestrator needs an identity separate from the builders.

## Machines

- Cloud agents do everything that does not need a real Linux kernel.
- Tasks that need a real machine go to the owner's Mac (Apple Silicon), which provides an ARM Linux virtual machine through Colima.
- GitHub Actions Linux runners remain an option for automated kernel tests if the Mac route proves awkward.

## Known constraints

- The architect has no memory between sessions. Decisions must be written down in this repository, and these docs are the source of truth.
- Blood is pre-alpha and new, and no model knows it well. Builder agents must load the instructions for coding agents that ship in the [Blood repository](https://github.com/anomalyco/blood) (`skills/blood/SKILL.md`) before writing Blood.

## First deliverables from the architect

- An architecture document.
- Milestone 1, deliberately small: prove that Blood can make the kernel calls plaster depends on.
