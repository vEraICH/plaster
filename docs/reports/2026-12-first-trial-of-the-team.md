# The first trial of the team

Report, 31 December 2026. By the architect. Status: what happened when the Orchestrator, builders and reviewers first worked on plaster, and what it means for planning. The suggestions at the end are not decided.

## Question

Does the way of working in [`AGENTS.md`](../../AGENTS.md) and [the Orchestrator's brief](../orchestrator.md) hold up with real agents on real tasks? And what did they learn about Blood and about plaster that a plan should take into account?

## Short answer

- **The loop works.** Seven tasks went from issue to merged pull request in about an hour. Nobody pushed to `main` or `develop`, and nobody stepped outside "May touch".
- **Reviewers found what no checklist asked for**: two real defects in plaster and one error in the architect's own guide.
- **The slowest step is the architect's verdict.** Five of the seven tasks were high risk and waited for it.
- **Tasks that change the same file cannot run side by side.** Three were held for that reason.
- **Every code change made a doc untrue**, and each time the fix fell to the architect afterwards.

## What was run

One Orchestrator, session name `orc`, and a fresh builder and reviewer for each task. All communication went through GitHub.

| Issue | Task | Risk | Pull request | How it ended |
|---|---|---|---|---|
| #33 | A glossary | Low | 35 | Merged as routine |
| #36 | Two gaps in the glossary | Low | 40 | Merged as routine |
| #5 | Workspace and `plaster --version` | High | 37 | Accepted as it was |
| #7 | Read `config.json` | Low | 41 | Merged as routine |
| #6 | The `kernel` part and `plaster probe` | High | 43 | Accepted with one change |
| #45 | Tests that need root are skipped without it | High | 47 | Accepted with one addition |
| #8 | Start a program with arguments | High | 49 | Accepted with one test added |

At the end, `develop` passed `blood check`, `blood lint` and `blood test` with 30 tests, and `plaster --version` and `plaster probe` ran.

## What we learned about the way of working

**What worked**

- **Stopping.** The Orchestrator labelled every high-risk pull request `needs-architect` and waited. A builder that found its task could not work as written stopped and asked.
- **Session names.** Every agent shares one GitHub account. Starting each comment with a name, such as `[builder-e]`, was enough to tell them apart.
- **A verdict with one condition.** "Accepted with this one change; when the reviewer confirms it and nothing else, merge without coming back" saved a round trip three times.
- **Running the check before starting.** The Orchestrator ran issue #6's own check on `develop` before marking it ready, and found it could not pass.
- **Honest "not checked" lists.** Every pull request said what it had not run. None claimed ARM or macOS.

**How the reviewers found things**

| Method | What it found |
|---|---|
| Starting plaster in an unusual state (a signal ignored) | `probe` gave a false reason for a failure |
| Deleting a line and running the tests | The zero that ends an argument table was not tested |
| Removing a C function from the allowed list | The architect's guide was wrong about which command catches that |
| Injecting faults with `strace` | Lines the fake kernel could not reach were correct |

These are worth asking for by name in the reviewer's brief.

**What did not work well**

- **Issues go out of date.** Issues #6 and #9 told the builder to write the program to a file named `plaster`, which had since become a folder. They were written before the repository had its shape.
- **"Blocked by" was only text.** GitHub's own dependency list was empty until it was filled in by hand.
- **Docs drift after every code change.** The builder may not touch the README, so it reports the line and leaves it. Four follow-up pull requests by the architect were needed.
- **One file is a queue.** `kernel.blood` was changed by #6, #45 and #8, and #46 waits behind them. They had to run one at a time.
- **No automatic checks.** Every result depends on an agent having run the commands. Nothing runs them on a pull request.
- **The branches are not protected.** Only the written rules stop a direct push.
- **The owner carries the messages.** The architect sees GitHub only when the owner says "check", and the Orchestrator moves only when told.

## What we learned about Blood

Each of these cost a builder or reviewer time once. They are written here so they cost nobody again.

| Fact about Blood 0.0.28 | What plaster does about it |
|---|---|
| A program cannot read its own manifest | The version is written twice, and a test fails if the two differ |
| Capabilities are coarse: reading arguments needs `.Env`, and reading a file needs `.Fs`, which also permits writing | plaster names each capability and why. A wider `caps` line is high risk |
| A fake cannot stand in for an `extern service` | A private `Libc` holds the C functions, and an ordinary `Kernel` service sits in front of it |
| `blood check` does not notice a C function missing from `ffi`. `blood build` does | Build before saying a change works |
| `blood test` hides what a passing test prints, unless given `--show-output` | Tests that need root are tagged `root`, so `--skip-tag root` shows them left out |
| `blood lint` refuses a public function that only tests call | A function stays private until real code calls it |
| The build output cannot have the name of a folder | The program is built as `plaster-bin` |
| A text with a zero byte cannot become a C string | plaster refuses it with `EINVAL` |
| A Blood program starts with one thread, opens its own files so they close when a program is started, and installs handlers only for crashes | Good news for `fork`. plaster still closes inherited files itself |
| `blood test` reuses results from an earlier run | A reviewer who needs fresh results says so |

## What we learned about plaster

- **The `kernel` part can be Blood alone.** Eight kernel calls so far and no C file.
- **Other parts should not see C's numbers.** `waitpid` answers "exited with this code" or "killed by this signal".
- **A child's code is one function that returns its exit code**, with `exit` called in one place, so nothing can run after it under a fake.
- **When plaster does not know, it says "not known"**, and it never reports a cause it has not seen.
- **Still open, and now written into issue #9:** closing inherited files, checking inherited signal settings, and refusing a container that asks to join an existing namespace.
- **Not checked anywhere yet:** ARM, macOS, and root without the right to make namespaces.

## What it means for planning

Each is the architect's suggestion.

1. **Finish milestone 1 as planned.** Left: #46, then #9 (`plaster run`, the largest), #10 (compare with `runc`) and #11 (the Mac).
2. **Run the Mac check early.** ARM has been tested by nobody, and one kernel call number differs there. Finding a problem before #9 is cheaper than after.
3. **Add automatic checks on pull requests.** `blood check`, `blood lint` and `blood test` on every pull request would catch what today depends on an agent's word. This is repository configuration, so it needs the owner's go-ahead.
4. **Let a code task fix the docs it breaks.** Add "the lines in `README.md` this change makes untrue" to "May touch" by default. It removes the architect's follow-up after every task.
5. **Write tasks that touch different files, so they can run side by side.** plastermon and the shared protocol package are separate packages. They could be built at the same time as plaster's milestones 2 and 3, by a second line of builders.
6. **Narrow what counts as high risk as patterns settle.** Adding one kernel call in the shape `kernel.blood` already has could become routine, with a reviewer's checklist. Today every such change waits for the architect.
7. **Re-read an issue when it is unblocked.** The architect checks each issue against the repository as it is then, or the Orchestrator runs its check first, as it did for #6.
8. **Put the reviewers' methods in the reviewer's brief**: break the code on purpose, start it in an unusual state, and inject faults.

## What was not tried

- More than one task at the same moment. Each ran alone.
- A builder and reviewer who could not agree. Every review ended satisfied within two rounds.
- A claim abandoned and released after 48 hours.
- Any task marked `env:mac`.
- An outsider opening an issue.
- A session of the Orchestrator starting cold on a later day, with only the repository as its memory.
