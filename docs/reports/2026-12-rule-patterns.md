# Patterns in rules

Report, 31 December 2026. By the architect. Status: a design proposal with a tested example. The owner accepted the proposal the same day, as [decision 13](../decisions/0013-rule-keys-and-patterns.md).

## Question

[Decision 11](../decisions/0011-the-rule-file-is-toml.md) left open what a rule's target may say. The rule file trial matched exact text only. An app that writes a new cache file every minute would make plaster ask every minute. What should a pattern look like, and how much does it help?

## Short answer

- A small pattern language is enough: three forms for files and four for the network.
- On a made-up morning of 12 things a web app did, 4 exact rules left **8 questions**. 5 pattern rules left **1**, and it was the one that deserved a person's attention.
- The matching is about 100 lines of Blood with no dependencies, and it is provably unable to touch a file, the network or C.

## The proposed patterns

**Files**

| Pattern | Covers |
|---|---|
| `/etc/app.conf` | That file only |
| `/app/logs/*.log` | `*` fits anything inside one folder name or file name. It never crosses a `/` |
| `/app/cache/**` | That folder and everything under it, at any depth. Only allowed at the end |

**Network**, written as address, colon, port

| Pattern | Covers |
|---|---|
| `203.0.113.40:443` | That address and port only |
| `203.0.113.40:*` | Any port on that address |
| `10.0.0.0/8:5432` | Any address in that range, on that port |
| `*:53` | Any address, on that port |

**Container**: an exact name, or `*` for every container.

**When rules disagree**: a refusal wins over an allow, wherever each sits in the file. So `/app/**` can be allowed and `/app/secrets/**` refused, in either order.

## What was run

Blood 0.0.28 on Linux x86-64. The example is [`examples/rule-patterns`](../../examples/rule-patterns/).

```
12 things happened in the container

with 4 exact rules:   allowed 4, refused 0, asked 8
with 5 pattern rules: allowed 10, refused 1, asked 1

still asked, with patterns:
  web-api: connect 198.51.100.7:4444
```

The 12 things were: one call to a payment provider, three database connections inside `10.0.0.0/8`, four cache files in two folders, two log files, one attempt to open `/etc/shadow`, and one connection to an unknown address on port 4444.

`blood check` passed and 5 tests passed:

- A folder pattern covers everything under it and nothing beside it. `/app/cache/**` does not cover `/app/cache-old/x`.
- A star stays inside one name. `/app/logs/*.log` does not cover `/app/logs/old/today.log`.
- An address range covers its addresses and no others.
- A pattern that cannot be read matches nothing.
- A refusal wins over a wider allow.

## What it means for the design

- **Patterns turn plaster from noisy to quiet.** With exact rules a person would be asked about ordinary behaviour all day and would stop reading the questions. With patterns, what is left is what is truly new.
- **plastermon should offer the wider rule.** When a person answers "always allow" for `/app/cache/a1/index`, plastermon can offer three choices: this file, this folder (`/app/cache/a1/**`), or the folder above. The person picks the width. Nothing widens by itself.
- **A wide allow is a risk the report should show.** `*:*` or `/**` would silence plaster. plastermon should mark very wide rules, and the observe report should say how much each rule covered.
- **plaster sees addresses, not names.** A rule cannot say `api.stripe.com`, because the kernel reports the address the app connected to. Services whose addresses change will need ranges, or a later design that also watches name lookups.

## Proposal for the owner

Each was the architect's suggestion, and the owner accepted all four as [decision 13](../decisions/0013-rule-keys-and-patterns.md).

1. **A rule has four keys**: `container`, `action`, `target`, `verdict`. `action` is `connect`, `open` or `exec`. `verdict` is `allow` or `refuse`.
2. **The pattern forms above**, and no others for now.
3. **A pattern plaster cannot read makes the whole file unreadable**, so the container does not start. This follows decision 11, point 4. The example's "matches nothing" is the second line of defence inside the matcher.
4. **plastermon offers wider rules when a person answers, and never widens by itself.**

## What was not tried

- Internet addresses in the newer, longer form (IPv6). The example reads the four-number form only.
- Reading and writing a file as different actions. The example has one `open`.
- Paths with `..` or links to other files. The kernel is expected to hand plaster the real path, and that was not checked here.
- Matching on which program inside the container did it.
- Speed with thousands of rules. Each question walks the whole list.
- Reading these patterns from the TOML file. This example and the rule file example are separate.
