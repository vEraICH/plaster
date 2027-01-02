# Designs for what a person sees and reads

This folder is the Designer's. It holds how a person meets plaster: the screens and the flow of plastermon, in a terminal first and a web page later, and the words plaster prints to a person.

The other pages in [`docs/design/`](../) say how plaster works. The pages here say how it looks and reads.

| Page | What it is |
|---|---|
| [`morning-check.md`](morning-check.md) | The first user journey: a devops person asks whether a container did anything new last night. Six steps, and what she must see at each |
| [`first-run.md`](first-run.md) | How plastermon treats a container plaster has not seen before: one thing to review, and five rules. Agreed as a sketch; waits for issue #165 |

Pages are named `short-name.md`, like the rest of the docs. Who does what, and how work passes between the Designer and the architect, is in the [working agreement](../../working-agreement.md#the-designer-and-the-architect).

## For the Designer: where to start

The Designer has no memory between sessions. At the start of each one: read [`AGENTS.md`](../../../AGENTS.md), this page, and the open issues labelled `needs-designer`.

Written by the architect on 2 January 2027, as a first list. It is the Designer's to change.

### Read first, for 0.2.0

0.2.0 is "plaster observes, and plastermon shows it", on one machine. There is no asking and there are no rules yet.

1. [The manifesto](../../manifesto.md) and [the road map](../../roadmap.md).
2. Decisions [8](../../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md) and [9](../../decisions/0009-plastermon-lives-here-and-has-two-forms.md): plaster never talks to a person, and plastermon is the one surface, with two forms.
3. Decision [12](../../decisions/0012-plaster-pushes-and-plaster-writes.md), and points 2 to 4 of [decision 18](../../decisions/0018-what-the-second-research-round-changed.md): how news reaches plastermon, and what it must show when plaster is gone or stuck.
4. [The observe report](../observe-report.md): the architect's sketch of what a person reads after a run. It is a sketch, and yours to replace.
5. [The architecture](../architecture.md), the parts about plastermon and the protocol, and [the system overview](../system-overview.md).
6. Reports: [plastermon from Blood](../../reports/2026-12-plastermon-from-blood.md), [the plastermon sketch](../../reports/2026-12-plastermon-sketch.md) and [when plastermon loses plaster](../../reports/2027-01-when-plastermon-loses-plaster.md). They say what a terminal screen in Blood can do today.
7. [Watching a layered root](../../reports/2027-01-watching-a-layered-root.md), for what plaster cannot see. plastermon must say it.
8. The examples [`review-screen`](../../../examples/review-screen/), [`plastermon-sketch`](../../../examples/plastermon-sketch/) and [`lose-and-find-again`](../../../examples/lose-and-find-again/): read the reports beside them, which hold the captured screens. The Designer works in drawings and pages and runs no code.

For later versions, when plaster asks: decisions [7](../../decisions/0007-no-rule-and-nobody-to-ask.md), [10](../../decisions/0010-rules-live-in-the-project-and-on-the-host.md), [13](../../decisions/0013-rule-keys-and-patterns.md) and [17](../../decisions/0017-what-the-first-research-round-changed.md), and the report on [rule patterns](../../reports/2026-12-rule-patterns.md).

### Open questions that are the Designer's

For 0.2.0:

- **The observe screen.** What a person sees first, and how network, files and programs are laid out in a terminal. What "new since the last run" looks like.
- **Not live.** How plastermon shows `NOT LIVE`, old rows, missed items and a new run in place of an old one. The report has words that worked in a trial, not a design.
- **What plaster did not see or guard.** A volume an app could have stepped out of, watching that ended, a guard that is not applied. The manifesto asks for honesty here, and it must not read as noise.
- **More than one container.** There is one socket for each. How a person moves between them.
- **Counts against lists.** A container opens thousands of files. What is a row, and what is a number.

For the words plaster prints, from now on:

- **One voice for refusals, failures and warnings.** They exist today, each written by its builder. See `plaster/report.blood` and the "Known limits" in the README.
- **The long warning.** plaster names every setting it did not apply, up to 100 names at a run.

Later, when plaster asks:

- The question screen, and how a person picks how wide a rule is.
- How a very wide rule is marked. Decision 13 left this open.
- How a rule that lives only on the host is shown as "not yet in the project".

### Research questions the Designer keeps

Decided by the owner on 2 January 2027: the Designer writes the specification and the acceptance criteria for research that a design depends on, as issues labelled `kind:research`. The architect reviews them, and the Orchestrator assigns them. The list so far, all in issue #165:

- **Painting in line.** Can plastermon draw in the terminal's normal flow, as Claude Code does, and repaint only its last lines when news arrives, with no flicker? The trials of Blood's `tui` package all took the whole screen. The owner wants the terminal form to work this way.
- **What is left behind.** When plastermon ends after painting in line, is what it showed still in the terminal's history, so that a person can select and copy it?
- **A hard place.** The same, through a remote login, inside `tmux`, and when the window changes size.

In issue #174, which does not wait for #165:

- **What "differs" means.** On real apps, across two runs and a deploy: how many things are new when a file counts by its own path, by its folder, or by a folder and everything under it? And the same for addresses and programs. The answer sets where [the first run](first-run.md) draws the line, and what one item in the record is.

### The direction, and what waits

The owner's direction of 2 January 2027, not yet a decision page: **the terminal form follows what Claude Code is good at.** It paints in line. What happened is a feed that scrolls up into history, and what nobody has reviewed is a list that stays at the bottom. The drawing is [`assets/morning-check-in-line.pdf`](assets/morning-check-in-line.pdf). It becomes a decision, and then a design page, when issue #165 has reported.

**Design is paused, by the owner, on 2 January 2027, until issue #165 has reported.** The design rests on what Blood can paint, and the owner does not want work that may be thrown away. Pieces that were next, and wait: the fuller view of one container, how the feed says plaster is not live, and one voice for the words.

Ideas the owner named for later, and not on the road map: a question card like Claude Code's, for when plaster asks; setting a container's mode, manual or auto, from plastermon; and a command beside the screen that prints and ends, for scripts and agents.

### What the architect answered, to design with when design goes on

From issue #163, closed on 2 January 2027. None of this is drawn yet.

- **A container is named by a setting** on it, such as `PLASTER_NAME=web-api` ([decision 19](../../decisions/0019-a-container-is-named-by-a-setting.md)). Runs with the same name are the same container. **Without a name, plaster cannot compare**: plastermon says so, says how to give a name, and marks nothing as new or as known. So the morning check's step 3 and the first run each have a third case, "no name". The name is shown as what the container said of itself, because an image can set it too.
- **The record will say which program did it**: the real file, and the name it was called by. The two can differ: in an `alpine` image, `cat` is the file `/bin/busybox`. The second name is chosen by the program, so it can lie. For a file, the program can be **not known**, and that row must not look like an error.
- **"Seen" is kept by plaster**, in a file of its own beside the record, with who marked it. Marking can never change or hide what happened.
- **Owed by the architect:** a container that has ended has no plaster running for it, so who serves its record and takes "seen" is not designed. Design as if it works the same for a running and an ended container.

### Limits to design within

- **Docker reads some of plaster's words.** Kernel phrases such as `no such file or directory`, `permission denied`, `container not running` and `does not exist` must stay in a message as they are. The reports [what Docker sends](../../reports/2027-01-what-docker-sends.md) and [plaster beside runc](../../reports/2027-01-plaster-beside-runc.md) list them.
- **Text that comes from a file or an image is escaped** before it is shown, so it cannot move the cursor or hide a line.
- **The terminal form is built with Blood's `tui` package.** What it cannot do, a design cannot ask for yet. The reports above say what was tried.
- **The protocol only grows.** A field may be added to a message, and is never removed or renamed. To get a field, ask the architect with an issue labelled `needs-architect`.
- **Writing rules.** Plain words, short sentences, `plaster` in lowercase: see [`AGENTS.md`](../../../AGENTS.md).
