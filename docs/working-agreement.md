# Working agreement

Status: normative. Agreed 31 December 2026.

Who does what on plaster, how risk is decided, and which machine does what. The day-to-day rules for agents are in [AGENTS.md](../AGENTS.md); this page explains the arrangement behind them.

## Roles

- **Owner:** the repository owner. Sets direction together with the architect, approves the manifesto and major decisions, and is the only one who merges into `main`.
- **Architect:** Claude, working with the owner in architect sessions. Owns design and direction with the owner, writes the issues, gives the verdict on high-risk pull requests, and may merge pull requests into `develop`.
- **Designer:** Claude, working with the owner in designer sessions. Designs how a person meets plaster: the screens and the flow of plastermon, in a terminal first and a web page later, and the words plaster prints to a person. The Designer is a designer, not a coder: it works in drawings and pages, and does not install Blood or run the examples. What a design needs to know from running code, it asks for as research. The Designer works directly under the owner. The architect and the Designer are peers: neither gives the other a verdict. Its pages live in [`docs/design/ux/`](design/ux/). How work passes between the two is in [the Designer and the architect](#the-designer-and-the-architect).
- **Orchestrator agent:** assigns issues to sub-agents, coordinates them, and approves and merges routine pull requests into `develop`. Runs in the cloud.
- **Builder and reviewer sub-agents:** do the implementation and first-line review. Run in the cloud.

## Repository

- Public, MIT licensed.
- `main` and `develop` are protected. Every change goes through a pull request.
- GitHub issues are the task system.
- The product name is always written `plaster`, in lowercase, matching the command-line tool.

## Flow of work

1. The architect writes each issue from the Task template, with a checklist, the files it may touch, a risk label and an environment label.
2. The Orchestrator marks issues `ready` and assigns them to builders.
3. A builder claims the issue, works on a `task/<number>-<short-name>` branch cut from `develop`, and opens a pull request that does what the issue asks and nothing more. A reviewer agent reviews it.
4. The Orchestrator approves and merges routine pull requests into `develop`. For anything high risk, the Orchestrator labels it `needs-architect` once its reviewer is satisfied, and waits for the architect's verdict.
5. The owner merges `develop` into `main`.

### While the project is being set up

Until the Orchestrator exists, the architect writes documentation and research itself and merges its own pull requests into `develop`, on the owner's authority. This is the one exception to the rule that nobody merges their own pull request. It ends when the Orchestrator starts work.

## How risk is decided

- The architect labels every issue `risk:low` or `risk:high` when writing it, so the risk call is made up front and not by the team doing the work.
- A pull request is treated as high risk regardless of its issue label if it touches any of:
  - FFI or unsafe code
  - kernel calls
  - the rule file format
  - the command-line interface
  - CI configuration
  - what a package is allowed to use: `caps`, `test_caps`, or a dependency that needs capabilities
  - anything outside the scope of its issue
- One kind of change is excepted and is routine: adding one kernel call in the shape `plaster/kernel.blood` already has, under the conditions in `AGENTS.md`. Using that call from another part is not covered.
- When unsure, the Orchestrator escalates.

## What the first trial changed

Decided by the owner on 31 December 2026, after [the first trial of the team](reports/2026-12-first-trial-of-the-team.md).

- Every pull request is checked automatically, and a failing check blocks a merge.
- A code task fixes the lines of `README.md` and `docs/` it makes untrue. Those lines are always inside "May touch".
- Tasks whose "May touch" lists share no file may run side by side. plastermon and the shared protocol package are built alongside plaster for that reason.
- The architect reads each issue again when it becomes unblocked, and the Orchestrator runs its check on `develop` before marking it `ready`.
- A reviewer tries to break the change, and says how.

## Still to settle

- Which GitHub identity the Orchestrator approves with. GitHub does not let the account that opened a pull request approve it, so if a required approval is switched on, the Orchestrator needs an identity separate from the builders.
- The architect is not always present. A pull request labelled `needs-architect` waits until the next architect session.

## The Designer and the architect

Decided by the owner on 2 January 2027.

- **Where the Designer's pages live:** [`docs/design/ux/`](design/ux/). Its README tells a new Designer session where to start.
- **Who merges them:** the architect, into `develop`. The architect checks one thing: that the page does not contradict a decision or the protocol. The architect does not judge the design. If it does contradict, the architect says where, and the two settle it, or the owner does.
- **The Designer asks the architect** for a protocol field or a task with an issue labelled `needs-architect`.
- **The architect asks the Designer** for a design with an issue labelled `needs-designer`. It says what must be designed, and what limits it. The Designer lists that label at the start of every session.
- **A pull request that changes what a person sees in plastermon** does not wait for the Designer when it builds what a design page says: its reviewer checks it against the page. It waits, with `needs-designer`, when there is no page for it or it differs from the page.
- **The words plaster itself prints never wait.** The Designer reviews them afterwards, and asks for changes with an issue.
- **Research a design depends on.** Decided by the owner on 2 January 2027: the Designer writes its specification and acceptance criteria, as an issue labelled `kind:research` and `needs-architect`. The architect reviews it, and sets its risk, environment and milestone. The Orchestrator marks it `ready` and assigns it, once neither `needs-architect` nor `needs-designer` is on it. The Designer keeps the list of such questions in [`docs/design/ux/README.md`](design/ux/README.md).
- Neither gives the other a verdict. What the two cannot settle goes to the owner.

## Machines

- Cloud agents do everything their workspace allows (`env:cloud`). The architect's cloud workspace can create namespaces as root, so more is possible there than first assumed; see [the first report](reports/2026-12-blood-first-contact.md). Cloud workspaces differ, so a builder runs the probe from that report before relying on it.
- Tasks that need a real machine go to the owner's Mac (`env:mac`), an Apple Silicon machine that provides an ARM Linux virtual machine through Colima. That includes anything that must be checked on ARM, with cgroup version 2, or under a real Docker engine.
- GitHub Actions Linux runners remain an option for automated kernel tests if the Mac route proves awkward.

## Known constraints

- The architect has no memory between sessions. Decisions must be written down in this repository, and these docs are the source of truth.
- The Designer has no memory between sessions either. Its role, and what it has designed, must be written in the repository.
- Blood is pre-alpha and new, and no model knows it well. Builder agents must load the instructions for coding agents that ship in the [Blood repository](https://github.com/anomalyco/blood) before writing Blood.

## First deliverables from the architect

- An architecture document.
- Milestone 1, deliberately small: prove that Blood can make the kernel calls plaster depends on.
