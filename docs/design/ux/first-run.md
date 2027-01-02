# The first run

Status: a design sketch, agreed by the owner on 2 January 2027. By the Designer. It says how plastermon treats a container plaster has not seen before. It is drawn for a terminal form that paints in line, and that form waits for the research in issue #165. **Design is paused until that research reports.** If the answer is no, the five rules below still hold, and the drawing is done again for a separate screen.

The drawing is [`assets/first-run.pdf`](assets/first-run.pdf): five moments, one tall page sized for a phone. The script that draws it is beside it.

## The problem

The first time plaster watches a container, everything it does is new. Shown one by one, that is hundreds of things to review. A person would stop reading, and the list would mean nothing by the second day.

## The idea

**A first run is one thing to review, however much the container did.**

## The five rules

1. **One item.** A first run is one thing to review. It shows the container's name, the words `FIRST RUN`, and counts: addresses and files.
2. **It folds.** Until a person marks it seen, everything more the container does joins that one item. It never becomes two.
3. **Then known.** Once it is marked seen, the container is known. After that, only what differs is new.
4. **Never by itself.** plastermon does not mark a first run seen for anybody. The manifesto says new behaviour waits for a person.
5. **No new word.** It is called a first run, and a person marks it seen, as with anything else. The word "baseline" is not used.

## The five moments in the drawing

| Moment | What she sees |
|---|---|
| A new container, the day after it was deployed | One line in the feed, and one item to review |
| She opens it | What it did, grouped by folder under network, files and programs. Five or six lines. The full list is one key away |
| She marks it seen | The feed records that she did, and says: "From now on, only what differs is new" |
| The next morning | One new connection, one item. It behaves like every other container |
| The very first time plastermon is opened | Every container is on its first run. Six containers, six items, one each |

A first run that is still going says "so far".

## What is open

- **What "differs" means.** A new file in a folder the container already used should not be new, or every deploy floods the list. Where the line goes, for files, addresses and programs, needs real data from a real app. It is research issue #174.
- **A container with no name.** [Decision 19](../../decisions/0019-a-container-is-named-by-a-setting.md) says a container is the same one tomorrow when it carries the same name, given by a setting. Without a name plaster cannot compare, and plastermon marks nothing as new or as known. That third case is not yet drawn.
- **An ended container.** "Seen" is kept by plaster, with who marked it. Who takes it for a container that has ended is owed by the architect.
- **Sixty at once.** A machine with sixty first runs shows sixty items. Not designed.
- **Later.** A first run that a person has seen is the natural start of a rule file. Not designed, and not in 0.2.0.

## What was not tried

- Nothing here has been built or run. The data in the drawing is made up.
- Nobody who does this job has been asked.
