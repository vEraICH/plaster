# Rules for agents working on plaster

Read this before doing anything in this repository. It applies to every agent in every environment, and to people too.

plaster is a container runtime, written in Blood, that learns what your app needs and asks before anything new happens. It is at the design stage. The design is written down, and the first code is in `plaster/`. It can start one isolated program from a folder, in one step (`run`) or in the two steps Docker uses (`create`, then `start`), and nothing more: it does not watch, ask or work under Docker yet.

The north star is the [manifesto](docs/manifesto.md). When a choice is unclear, it decides. Roles and machines are in the [working agreement](docs/working-agreement.md), and everything else is indexed in [docs/README.md](docs/README.md).

## How work is tracked

Work lives in GitHub Issues on this repository. Nothing else is the task list.

| Need | Where it lives |
|---|---|
| Version | GitHub milestone, named for the version in [the road map](docs/roadmap.md) |
| Task | Issue made from the Task template, ordered with "blocked by" links |
| Risk | Label `risk:low` or `risk:high`, set by the architect |
| Where it must run | Label `env:cloud`, `env:mac` or `env:any` |
| State | Label `ready`, `claimed`, `in-review`, `needs-decision`, `needs-architect` or `needs-designer`. Closed means done |
| Kind | Label `kind:task`, `kind:bug`, `kind:docs` or `kind:research` |

`env:mac` means the task needs a real Linux kernel, which is the Linux virtual machine on the owner's Mac.

## The rules

1. **Take only** an open issue labelled `ready`, matching your environment or `env:any`, and not blocked.
2. **Claim first.** Swap `ready` for `claimed` and comment your environment, a session name and your branch name. Then read the issue again: if another claim comment came before yours, back off. The earliest claim wins.
3. **One issue, one branch:** `task/<number>-<short-name>`, cut from `develop`.
4. **Stay inside "May touch".** If the task needs more, stop and comment. Do not widen it yourself.
5. **Open a pull request into `develop`** that names the issue and says what was done, how it was checked and what was not checked.
6. **Respect risk.** A pull request is high risk if its issue is `risk:high`, or if it touches FFI or unsafe code, kernel calls, the rule file format, the command-line interface, CI configuration, what a package is allowed to use (`caps`, `test_caps`, or a dependency that needs capabilities), or anything outside its issue's scope. High risk means: label it `in-review` and stop. When its reviewer is satisfied, the Orchestrator swaps that for `needs-architect`, which means "ready for the architect now". It is merged only after the architect's verdict. One kind of change is excepted: see "One kernel call in the settled shape" below.
7. **Stuck or unsure:** label the issue `needs-decision`, comment the question with your recommended option first, and stop.
8. **Never** push to `main` or `develop`, merge your own pull request, change repository settings, tag, publish, or handle secrets.

### Details under the rules

- **Session name (rule 2).** Every agent may be signed in as the same GitHub account, so the comment text is the only thing that tells two claims apart. Pick a short name for your session and use it in every comment you write on the issue.
- **Opening a new issue.** Any agent may open an issue for something it found. Give it one kind label, and `needs-decision` if the owner must choose something. Do not label it `ready`: the architect decides whether it becomes a task, and sets its risk and environment.
- **Docs a change makes untrue (rule 4).** The lines of `README.md` and of pages under `docs/` that your change makes untrue are always inside "May touch". Fix those lines, and only those, in the same pull request, and list them in its description. If the fix would change a decision, the manifesto or the meaning of a design page, do not make it: say so and leave it for the architect.
- **One kernel call in the settled shape (rule 6).** A pull request is routine, not high risk, when all of these hold: its issue is `risk:low` and says it is this kind of change; it adds one call to `plaster/kernel.blood` in the shape the file already has, which is one line in the private `Libc`, one in `Kernel`, one pass-through in `Kernel.ThroughLibc`, one in the fake, and its name under `ffi`; `caps` and `test_caps` do not change; nothing outside the `kernel` part and its tests uses the new call yet; and the reviewer says, point by point, that each of these holds. Any doubt makes it high risk again. Using a kernel call from another part is never covered by this.
- **Examples are not plaster's code (rule 6).** A pull request is routine, not high risk, when its issue is `risk:low` and it changes only files under `examples/` and `docs/`, even when the example makes kernel calls or has FFI of its own. The reviewer still runs the example, in the throwaway machine when it needs root. Anything under `plaster/`, `plastermon/`, `protocol/` or `.github/` makes it high risk again.
- **Capabilities (rule 6).** A package's `caps` line says which parts of the machine it may use. plaster asks for only what it needs, as it asks of a container. A pull request that widens that, or adds a dependency that needs any, says so and gives the reason for each new capability.
- **What a person sees in plastermon (rule 6).** A pull request that changes it is checked by its reviewer against the design page in [`docs/design/ux/`](docs/design/ux/). When there is no page for it, or it differs from the page, label it `needs-designer` and say what differs. The words plaster itself prints do not wait for this.
- **Writing Blood.** Blood is new and pre-alpha, and no model knows it well. Load `skills/blood/SKILL.md` from the [Blood repository](https://github.com/anomalyco/blood) before writing any. Do not write it from memory.

## Who does what

- **Owner:** sets direction with the architect, answers `needs-decision`, and is the only one who merges into `main`.
- **Architect:** writes the issues, but for the research issues the Designer writes, sets risk and environment, gives the verdict on `needs-architect`, and may merge pull requests into `develop`.
- **Designer:** designs what a person sees and reads: the screens and the flow of plastermon, and the words plaster prints to a person. Works directly under the owner, as a peer of the architect. Its pages are in [`docs/design/ux/`](docs/design/ux/), and the architect merges them into `develop`. Writes the research issues a design depends on, which the architect reviews before they are `ready`. Answers `needs-designer`. These rules apply to the Designer too.
- **Orchestrator:** marks issues `ready`, assigns them, approves and merges routine pull requests into `develop`, closes issues whose pull requests are merged, and releases claims that show no activity for 48 hours.
- **Builders and reviewers:** follow the rules above.

## Branches

- `main` holds reviewed content. It is protected and changes only through pull requests the owner merges.
- `develop` is where development happens. Task branches start here and return here through a pull request.
- Every pull request is checked automatically: `blood check`, `blood lint` and `blood test` for plaster, and `blood check` for each example. A pull request whose checks fail is not merged, whoever approved it. A passing check does not replace running the issue's "How to check" yourself.
- A pull request merged into `develop` does not close its issue automatically. The Orchestrator closes it.

## Writing

Plain words, short sentences. Say the result first, then what you could not check. A failing check is reported as failing.

Write the product name as `plaster`, always lowercase. When a change makes a doc untrue, fix the doc in the same pull request. A decision that changes the design gets a numbered page in [docs/decisions](docs/decisions/).

This repository is public. Never commit private names, internal item numbers, links to private documents, tokens or secrets.
