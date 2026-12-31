# plaster

Status: approved. Draft 2, 2026-12-31, agreed by the owner as the project's direction.

plaster is what we call a band-aid in Thai. It is small, quick to apply, and it stops blood loss. It is also what seals a wall.

This plaster is a container runtime that learns what your app needs, and asks before anything new happens.

Written in Blood.

## The problem

A container today is given far more access than its app uses, because nobody knows what the app really needs. The developer is busy building features and is not a security expert. The devops person keeps things running and does not know the code. So the safe-looking choice is to allow everything, and nobody finds out what the app actually does until something goes wrong.

The tools that could help are built for security teams, assume Kubernetes, and arrive as one more thing to install and tune.

## What plaster is

plaster is a permission harness for containers. It sits where runc sits, so Docker works as before:

```
docker run --runtime=plaster myapp
```

It does three things, in this order:

1. **Watches.** It records what the app does from the outside: files read and written, ports opened, hosts contacted, programs started. The app is not changed.
2. **Asks.** The first time something new happens, or when it sees a red flag, it asks a human.
3. **Remembers.** The answer becomes a rule, so it does not ask again.

Over time the rules describe exactly what the app needs. That description is useful telemetry on day one and a wall when you choose to make it one.

## What we believe

- **Telemetry first, wall second.** A report cannot break anything. Blocking is a later step that you opt into.
- **Ask, don't cut.** Unknown behaviour is a question for a person, not something to remove automatically.
- **Mistakes must be cheap.** Observe before you warn, and warn before you block.
- **Watch from outside.** No agent in the image, no library in the code, no change to the app.
- **One flag is the whole setup.** If it needs a cluster or a security team to get started, we have failed.
- **Written for two hats.** The developer sees how a new version's behaviour changed. The devops person sees when production strays from normal. Neither has to become a security expert.
- **Do not wear people out.** Rules generalise, low-risk actions pass silently, and questions are saved for what matters.

## Modes

| Mode | What happens to something new | Where it fits |
|---|---|---|
| Observe | Recorded and reported | First runs, any environment |
| Manual | The harness asks, and the answer becomes a rule | Development and CI, where a person is present |
| Auto | Known behaviour passes; only red flags are raised | Production |
| Dry run | Writes and network calls are simulated | CI, and trying something untrusted |

## Where this goes

The same harness that supervises an app can supervise an AI agent. An agent is another process that touches files, the network and programs, and the question is the same: is this allowed, and who says so? For an app the rules are learned and approved. For an agent they can be written per task. plaster starts with apps, and is designed so that agents are a natural next step, not a rewrite.

## What plaster is not

- Not a replacement for Docker. It is one component underneath it.
- Not a security product for security teams. Those exist.
- Not a strong isolation boundary on its own. It shares the host kernel, like any ordinary container.
- Not production-ready. Blood is pre-alpha, and this is an experiment.

## Open decisions

- ~~In production, with no rule and nobody to ask: let it through, or block it?~~ Decided: a setting per container, letting through by default. See [decision 7](decisions/0007-no-rule-and-nobody-to-ask.md).
- Which actions count as red flags by default.
- Whether the rule file travels with the image. Where rules live is decided: in the project and on the host ([decision 10](decisions/0010-rules-live-in-the-project-and-on-the-host.md)). The format is decided: TOML ([decision 11](decisions/0011-the-rule-file-is-toml.md)), with four keys and a small set of patterns ([decision 13](decisions/0013-rule-keys-and-patterns.md)).
- ~~Which kernel mechanism does the watching, and whether Blood can drive it.~~ Decided: fanotify for files and seccomp notification for the network, both driven from Blood. See [decision 5](decisions/0005-watch-with-fanotify-and-seccomp-notification.md).
- ~~Where a person answers plaster's questions.~~ Decided: in plastermon, a separate program. See [decision 8](decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md).

## A note on the name

Always lowercase, `plaster`, the same as the command you type.
