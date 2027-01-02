# How a version is released

Agreed by the owner and the architect on 1 January 2027, as [decision 15](decisions/0015-how-a-version-is-released.md). The versions themselves are in [the road map](roadmap.md).

## Before 0.1.0: no release, but each version is marked

A 0.0.x version is a building step. Nothing is published and there is nothing to download. But each one is marked, so that `main` moves forward one known version at a time. The owner asked for this on 1 January 2027.

A version has ended when all of these hold:

- its milestone has no open issue;
- the version number in the code is that version;
- the automatic checks pass on `develop` at that commit.

Then:

| Step | What happens | Who |
|---|---|---|
| 1. Named | The Orchestrator names the commit of `develop` where the version ended, and makes a branch `version/0.0.1` there, so that later work on `develop` does not slip in | Orchestrator |
| 2. Offered | A pull request from `version/0.0.1` into `main`, titled with the version. It says what the version can do, what was checked and on which machines, and what was not | Orchestrator |
| 3. **The owner is told** | The Orchestrator tells the owner directly that the pull request waits, with its number, and writes the same in its log | Orchestrator |
| 4. **Merged** | The owner merges it with "Create a merge commit", or says no. `main` is the owner's. With squash or rebase, the commit that gets the tag would not be part of `main` | **Owner** |
| 5. **Tagged** | The owner makes an annotated tag, such as `v0.0.1`, on the commit the Orchestrator named. No agent's machine may push a tag | **Owner** |
| 6. Next | The version number on `develop` moves on, as the first task of the next version. The `version/` branch is removed once merged | Architect writes the task |

- **No agent makes a tag.** The owner makes every one ([decision 17](decisions/0017-what-the-first-research-round-changed.md)). Tags named `v*` are protected on GitHub: they can be made, and never moved or deleted. A wrong tag is reported to the owner and left alone.
- **A tag here is a mark, not a release.** No GitHub release is published, and the changelog still says there is none.
- **Nobody but the owner merges into `main`.** If the owner says no, the pull request is closed and the reason is written in the log. No tag is made.

## From 0.1.0: seven steps

| Step | What happens | Who |
|---|---|---|
| 1. Ready | The version's milestone has no open issue. One issue titled "Release" and the version is opened, with this list as its checklist | Architect |
| 2. Proved | The automatic checks pass on `develop`. The version's own test passes on both machines: x86-64 in the lab, and ARM on the owner's Mac | Orchestrator, with the owner for the Mac |
| 3. Honest | The changelog entry is written in [`CHANGELOG.md`](../CHANGELOG.md): what is new, what is fixed, and what plaster still does not protect against. The README's limits are read against it | Architect |
| 4. **The owner approves** | The architect brings the owner one screen: what the version does, the results of step 2, what was not checked, and the known limits. The owner says yes or no | **Owner** |
| 5. Merged | Only after the owner's yes: a pull request from `develop` to `main`. The owner merges it with "Create a merge commit" | Architect opens, **owner merges** |
| 6. Tagged | The owner publishes the release on GitHub, which creates the tag, such as `v0.1.0` | **Owner** |
| 7. Next | The version number on `develop` moves on | Architect |

## The rules that go with it

- **Only the owner's own words are approval.** Said to the architect, or written by the owner on the release issue. No agent's comment, no label and no passing check stands in for it.
- **Nothing after step 4 happens without it.** If the owner is away, the release waits.
- **A no is recorded.** The release issue says why, the work goes back to `develop`, and the release starts again at step 1.
- **A failed check in step 2 stops the release.** There is no "just this once". That is what makes a version number mean something.
- **No agent tags, publishes or merges into `main`**, before 0.1.0 or after. That is rule 8 of [`AGENTS.md`](../AGENTS.md).
- **A patch version, such as 0.1.1, takes the same seven steps**, straight from `develop`. A separate branch for an old version is made only when an old version must be fixed while a new one is being built.

## What people download

Ready-built `plaster` and `plastermon` for Linux x86-64 and Linux ARM, attached to the GitHub release with their checksums. GitHub's machines build them when the owner publishes. This is built as a task of 0.1.0, not before.

Not yet: package managers, signing, automatic releases. They are worth having once someone besides the authors uses plaster.
