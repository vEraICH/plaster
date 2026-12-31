# plaster docs

For people and agents working on plaster itself. To learn what plaster is, start with the [project README](../README.md). The rules for working here are in [AGENTS.md](../AGENTS.md).

| Page | Covers |
| --- | --- |
| [`manifesto.md`](manifesto.md) | Why plaster exists, what it is and is not, what we believe, and the decisions still open |
| [`working-agreement.md`](working-agreement.md) | Who does what, how risk is decided, and which machine does what |
| [`decisions/`](decisions/) | Numbered records of decisions that have been made, one page each |
| [`design/architecture.md`](design/architecture.md) | Where plaster sits, its processes and parts, how it watches, and the milestones |
| [`design/seeds.md`](design/seeds.md) | The four ideas the project grew from, and how three of them became the permission harness |
| [`reports/2026-12-blood-first-contact.md`](reports/2026-12-blood-first-contact.md) | What Blood offers a container runtime, and the first kernel calls made from it |
| [`research/2026-12-31-competitors.md`](research/2026-12-31-competitors.md) | Who else watches container behaviour, where plaster has room, and lessons from Mint |

## Folders

| Folder | Holds | File names |
| --- | --- | --- |
| `decisions/` | What was decided, why, and what was not tried | `0001-short-name.md`, numbered in order |
| `design/` | How something is meant to work, before and while it is built | `short-name.md` |
| `research/` | Input for a design: what others do, what was read. Not a decision | `YYYY-MM-DD-short-name.md` |
| `reports/` | What happened when something was run or tested | `YYYY-MM-short-name.md` |

## Conventions

- File names are lowercase with hyphens.
- Each page says what it is in its first lines: a status, or a date and who decided.
- When a decision changes, add a new decision page. Do not rewrite an old one.
- The product name is always written `plaster`, in lowercase.
