# The morning check

Status: a user journey, agreed by the owner on 2 January 2027. By the Designer. It is the first use case plastermon's screens are measured against. It says what a person needs at each step, not how the screen looks. No layout is chosen yet.

It is for 0.2.0, where plaster observes and plastermon shows it. Nobody is asked anything, and there are no rules.

## Who, where, when

- **Who:** the devops person. She keeps services running. She does not know the code, and she is not a security expert.
- **Where:** logged into the host from her laptop, in a plain terminal.
- **When:** morning. A new version of `web-api` went out last night. Five other containers run beside it.
- **Her question:** did it do anything it never did before?
- **Her time:** two minutes, then other work.

## The six steps

| Step | She wants to know | She must see |
|---|---|---|
| 1. Arrive. She types `plastermon` | That it works, and what it is looking at | Her containers, and whether each is watched right now |
| 2. Find. She looks for `web-api` among six | Which container needs her, without opening each one | A mark on any container that did something new |
| 3. Answer | Yes or no: anything new? | The new things, by themselves. On a quiet day, "nothing new", just as clearly, so she can stop |
| 4. Look closer. She picks one new thing | When, how often, and whether it still happens | The detail of that one thing, with the rest still in reach |
| 5. Trust | Whether plaster saw everything | Watching that stopped for a while, and places plaster could not see. Honest, and not noise |
| 6. Leave | How to pass it on to the developer | Lines she can take with her. Her terminal as it was before |

Step 3 is the one that matters. A screen that answers it late, or unclearly, has failed whatever else it does well.

In the example the owner and the Designer use, step 3 shows two new things: `web-api` connected to `203.0.113.40:443`, and it wrote under `/app/cache`.

## How a design fails this journey

- She has to open all six containers to find the one that changed (step 2).
- "New" is buried among 412 files that were read (step 3).
- A gap in the watching looks the same as a quiet night (step 5).
- She has to know a kernel word to read a row (any step).

## What the journey needs that is not settled

- **Which program inside the container did it.** She would ask at step 4. Answered by the architect on 2 January 2027: the record will hold it, and for a file it can be "not known". Step 4 is not yet drawn with it.
- **What "last run" means.** Decided as [decision 19](../../decisions/0019-a-container-is-named-by-a-setting.md): a container is named by a setting on it, and the last run is the newest earlier run with that name. Without a name plaster cannot compare, so step 3 has a third case, "no name", which is not yet drawn.
- **Names beside addresses.** The kernel sees numbers. Step 4 says so plainly for now.

## What comes next

The same journey is drawn in three families of console program, to compare them by eye: fixed panels, drill-down, and a summary above one list. The drawing is [`assets/morning-check-three-ways.pdf`](assets/morning-check-three-ways.pdf), one tall page sized for a phone, and the script that draws it is beside it. It is kept as a reference.

A second drawing, [`assets/morning-check-in-line.pdf`](assets/morning-check-in-line.pdf), shows the journey painted in line, in the terminal's own flow, as Claude Code does. It joins three ideas: what happened is a feed that scrolls up into history, what nobody has looked at yet is an inbox that stays at the bottom, and both are plain text. The owner asked for the terminal form to work this way. It needs two things that are not known yet: somewhere to keep "seen", and a Blood that can paint in line.

The owner has not chosen, and keeps the choice open. The layout gets its own page when it is chosen.

## What was not tried

- No screen has been built or run for this journey. The drawings are sketches.
- Nobody who does this job has been asked. The journey is the owner's and the Designer's view of it.
- The developer's journey, comparing two versions of an image, is not written.
