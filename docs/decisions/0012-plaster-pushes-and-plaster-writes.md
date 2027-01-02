# Decision 12: plaster pushes, and plaster writes host rules

31 December 2026. Decided by the owner, on the architect's proposal. Both points came out of the [plastermon sketch](../reports/2026-12-plastermon-sketch.md).

## Decision

1. **plaster pushes.** When plaster has something new for a person, it sends a short notice down the socket to plastermon. plastermon then asks for the list. plastermon does not ask on a timer.
2. **plaster writes host rules.** When a person answers "always allow" or "refuse always" in plastermon, plastermon sends the answer and plaster writes the rule to the host's rule file. plastermon does not write that file.

## Why

- **Push.** Asking on a timer does work on an idle host for no reason and adds a delay before a person sees a question. In the sketch, push needed no timer anywhere: every task sleeps until there is something to do.
- **One writer.** plaster must read the host's rules anyway, so it already has to reach the file. If plastermon wrote it too, two programs, possibly running as different users, would need write access to a security file, and two writers could collide. With one writer, the file's permissions are simple and every rule passes through one piece of code.
- **plaster can record who answered.** The kernel tells plaster which user is on the other end of the socket, so the rule can say who allowed it.

## What this changes

- **The protocol is two-way.** plastermon sends requests and gets replies. plaster also sends notifications, which are messages that expect no reply. plastermon must treat every line from plaster as something that arrives when it arrives.
- **[Decision 11](0011-the-rule-file-is-toml.md), point 3**, said plastermon only adds a rule at the end or deletes a whole rule. For host rules that work now belongs to plaster, on plastermon's request. The limit itself stands: add at the end, or delete a whole rule, and never rewrite a file a person wrote.
- **Project rules are not covered.** They live in the project's git repository and change through pull requests. plastermon can still show a host rule in a form ready to paste into one ([decision 10](0010-rules-live-in-the-project-and-on-the-host.md)).

## Evidence

The example [`examples/plastermon-sketch`](../../examples/plastermon-sketch/) was changed to push after this decision and run again. A third item appeared on an open screen with no timer in the monitor.

The second point is not yet shown in code. The sketch's monitor still writes the rule file, because the stand-in service has none.

## Still open

- What plastermon does when it loses plaster and plaster comes back.
- More than one plastermon connected at once: who gets the notice, and what happens when two people answer the same question.

## Added 1 January 2027

- **The message names are decided:** `pending.list`, `pending.answer` and `pending.changed`. They are in the `protocol` package, and a test pins them.
- **A field may be added to a message. A field is never removed or renamed.** An older plastermon must go on working with a newer plaster, and the other way round.

## Changed on 2 January 2027

One exception, in [decision 18](0018-what-the-second-research-round-changed.md): plastermon may ask once after about 10 quiet seconds, only to learn whether plaster still replies, and it looks again for a plaster that has gone away. News still comes by notice.
