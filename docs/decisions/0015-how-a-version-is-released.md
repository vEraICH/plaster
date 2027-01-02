# Decision 15: how a version is released, and the owner approves each one

1 January 2027. Decided by the owner, on the architect's proposal. The steps are in [`docs/release.md`](../release.md). This page records why.

## Decision

1. **There is no release before 0.1.0.** A 0.0.x version ends, and is not released.
2. **From 0.1.0, a release takes seven steps:** ready, proved, honest, approved, merged, tagged, next.
3. **The owner approves every release, as a step of its own, before anything is merged into `main`.** Only the owner's own words count.
4. **A failed check stops a release**, with no exception.
5. **Releases carry ready-built programs** for Linux x86-64 and ARM, with checksums.
6. **Patch versions take the same path.**

## Why

- **Approval as its own step** was the owner's requirement. In the architect's first proposal the owner's consent was implied by the owner doing the merge. Asked for first, with the results and the limits on one screen, the merge and the tag only carry out a decision already made.
- **No release before 0.1.0** because until Docker can call plaster, there is nothing for anyone to use.
- **Ready-built programs** because otherwise nobody can try plaster without installing a pre-alpha compiler first.
- **One path for every release** so that it is practised, and so that a patch is not the place where steps get skipped.

## What was not chosen

- **Consent implied by the merge.** The architect's first proposal.
- **Source only.** Simpler, and too high a wall for a first try.
- **Release branches from the start.** Nothing needs them yet.
- **Automatic releases, signing, package managers.** Later, when there are users.

## What this changes

- [Decision 14](0014-road-map-by-version.md) said "a release is a merge into `main` with a tag". That stays true, with the owner's approval in front of it, and only from 0.1.0.
- A `CHANGELOG.md` exists from now on.

## Added the same day: versions before 0.1.0 are marked

The owner asked that each 0.0.x version gets a tag, made by the Orchestrator, and a pull request into `main` that the owner merges. The Orchestrator tells the owner when it waits. There is still no release before 0.1.0: the tag is a mark, and nothing is published.

Why: `main` is the owner's, and it should move forward one known version at a time, not whenever `develop` happens to be merged. A tag gives each of those moves a name.

This is the one exception to "no agent tags" in rule 8 of `AGENTS.md`. From 0.1.0 on, the owner tags.

## Changed on 2 January 2027

The owner makes every tag, before 0.1.0 too ([decision 17](0017-what-the-first-research-round-changed.md)). When 0.0.1 ended, the Orchestrator's machine was refused the push, and rightly did not look for another way. The exception to "no agent tags" is gone.

