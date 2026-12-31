# Decision 7: with no rule and nobody to ask, the container's own setting decides

31 December 2026. Decided by the owner. This closes the first open decision in the [manifesto](../manifesto.md).

## The question

In production, a container does something no rule covers, and nobody is there to answer. Does plaster let it through, or block it?

## Decision

It is a setting per container, with two values:

- **Let through and flag.** The action happens, and plaster reports it as new. This is the default.
- **Block and flag.** The action is refused, and plaster reports it.

Either way the event is recorded and exported.

## Why

- Letting through by default keeps the manifesto's promise that mistakes are cheap: a missing rule produces an alert, not an outage.
- Some containers warrant the opposite. Something that handles secrets, or runs code nobody has read, may be better stopped than surprised.
- One answer for every container would be wrong for some of them.

## What this changes

- The rule file, or the container's configuration, needs a place for this setting. Its name and where it lives are not designed yet.
- "Block and flag" is only as strong as the mechanism under it. For network connections plaster's check can be fooled by a program that is trying to cheat; see [decision 5](0005-watch-with-fanotify-and-seccomp-notification.md).
- If the watcher itself fails, the same setting should say what happens to paused actions. Not designed yet.
