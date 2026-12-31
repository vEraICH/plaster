# Decision 2: a permission harness, telemetry first

31 December 2026. Decided by the owner with the architect.

## Decision

What plaster puts behind the runtime interface is a permission harness. It watches what the app does, asks a human the first time something new happens or when it sees a red flag, and writes a rule so it does not ask again.

Telemetry comes first. A readable report of what a container did is the first useful output. Blocking is a later step that a person opts into.

When one audience has to come first, it is the devops person watching production, with the developer second.

## Why

- A report cannot break anything. A tool that blocks on the strength of a short observation breaks apps later, which is the best-known failure of the closest existing tool (see [the competitor research](../research/2026-12-31-competitors.md)).
- Asking about unknown behaviour, instead of removing it, keeps a person in the decision.
- The same harness can supervise an AI agent later. Choosing the devops view keeps that route open.

## What this changes

- The four ideas in [the seeds](../design/seeds.md) stop being separate features. Watching, declared permissions and dry run become modes of one harness. The forkable container is parked.
- plaster is not presented as a security product, and not as a strong isolation boundary.

## Still open

- In production, when the app does something no rule covers and nobody is there to ask: let it through and flag it, or block it and flag it.
- Which actions count as red flags by default.
- The format of the rule file, and whether it travels with the image.
- Which kernel mechanism does the watching, and whether Blood can drive it.
