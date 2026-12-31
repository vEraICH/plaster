# Decision 13: a rule's keys and patterns

31 December 2026. Decided by the owner, on the architect's proposal. This settles the keys left open in [decision 11](0011-the-rule-file-is-toml.md). The evidence is the [rule patterns report](../reports/2026-12-rule-patterns.md).

## Decision

### 1. A rule has four keys

| Key | Holds |
|---|---|
| `container` | The container's name, or `*` for every container |
| `action` | `connect`, `open` or `exec` |
| `target` | What the action is aimed at, as an exact value or a pattern |
| `verdict` | `allow` or `refuse` |

```toml
[[rule]]
container = "web-api"
action = "open"
target = "/app/cache/**"
verdict = "allow"
```

### 2. The patterns a target may use

For files, with `open` and `exec`:

| Pattern | Covers |
|---|---|
| `/etc/app.conf` | That file only |
| `/app/logs/*.log` | `*` fits anything inside one folder name or file name. It never crosses a `/` |
| `/app/cache/**` | That folder and everything under it, at any depth. Only at the end of a pattern |

For the network, with `connect`, written as address, colon, port:

| Pattern | Covers |
|---|---|
| `203.0.113.40:443` | That address and port only |
| `203.0.113.40:*` | Any port on that address |
| `10.0.0.0/8:5432` | Any address in that range, on that port |
| `*:53` | Any address, on that port |

No other forms for now.

### 3. A person picks how wide a new rule is

When a person answers "always allow" or "always refuse" in plastermon, plastermon offers the exact thing, its folder, or the folder above, and the person chooses. Nothing widens by itself.

### 4. A pattern plaster cannot read makes the whole file unreadable

The container does not start, and plaster says which line. This is decision 11, point 4, applied to patterns.

## Why

- **Exact rules make plaster noisy.** On a made-up morning of 12 things a web app did, 4 exact rules left 8 questions and 5 pattern rules left 1. A person who is asked about ordinary behaviour all day stops reading the questions.
- **Four keys are enough to say who, what, where and the answer**, and each is one word a person can read aloud.
- **A small pattern set can be learned in a minute** and matched by about 100 lines of code that can touch nothing.
- **Widening is a person's choice** because a wide allow is how a harness goes quiet without anyone deciding it should.
- **A rule that is skipped silently could be a refusal.** So a bad pattern stops the container, the same as a bad file.

## What was not chosen

- **A fifth key for a note**, saying who added the rule and when. Left out to keep a rule short. A TOML comment can carry it, and plaster can record who answered in its own record ([decision 12](0012-plaster-pushes-and-plaster-writes.md)).
- **Dropping `*:port`.** It can cover every address on the internet. It was kept because some rules need it, such as name lookups on port 53. plastermon should mark rules this wide.
- **Exact matches only.**
- **plastermon always writing the exact rule**, with wider rules written by hand.
- **Skipping a rule whose pattern cannot be read.**

## What this changes

- When rules disagree, a refusal wins, wherever each rule sits in the file. This was proposed in [decision 10](0010-rules-live-in-the-project-and-on-the-host.md) and the patterns depend on it: `/app/**` can be allowed and `/app/secrets/**` refused.
- plaster matches a path as the app used it. The kernel reports the host's view of a path, so the `watch` part translates it first ([the container report](../reports/2026-12-container-in-blood.md)).
- A rule cannot name a website. The kernel reports the address the app connected to, not the name it looked up.

## Still open

- The rule file's name.
- Internet addresses in the newer, longer form (IPv6).
- Reading and writing a file as different actions.
- Matching on which program inside the container did it.
- How plastermon marks a very wide rule, and how the report shows how much each rule covered.
- How a container is matched to its project's rules.
