# Decision 17: what the first round of research changed

2 January 2027. Decided by the owner, on the architect's proposals, after five reviewed research reports: [what Docker sends](../reports/2027-01-what-docker-sends.md), [watching a layered root](../reports/2027-01-watching-a-layered-root.md), [a watcher under Docker](../reports/2027-01-a-watcher-under-docker.md), [a system call filter from Blood](../reports/2027-01-a-system-call-filter-from-blood.md) and [a cgroup from systemd](../reports/2027-01-a-cgroup-from-systemd.md).

## Decision

1. **The system call filter moves into 0.1.0**, as part of 0.0.5. This changes [decision 16](0016-what-0-1-0-holds-and-what-it-says-it-does-not.md), which left it out.
   - It must pass on ARM too before 0.1.0. If ARM turns out hard, the filter ships for x86-64, and plaster says at every run on ARM that it is not applied.
   - The device filter stays out of 0.1.0, as decision 16 says.
2. **In 0.2.0, plaster watches files in two places at once:** the root folder's file system, and every mount inside the container. Its record says, in words, when a container could have stepped out of the watch.
3. **A project names its rule file with an environment setting on the container, guarded on the host.** The machine's owner tells plaster which folders rule files may come from. plaster accepts a rule file only if it is a full path inside one of them. Anything else is refused by name, and the container does not start.
4. **File rules stop mistakes, not a program that wants to get round them.** plaster says so plainly, and plastermon shows the real path that arrived. A stricter mode that allows only what is listed stays possible for later.
5. **The owner makes every version tag.** This changes [decision 15](0015-how-a-version-is-released.md), which gave the tag before 0.1.0 to the Orchestrator.

## Why

- **The filter.** Decision 16 left it out because it was large and unproven. The research built it from Blood with no C library, in about 430 lines, with the same answers as `runc` on 8,290 questions. The reason is gone. It also closes the way out of a file watch through new namespaces, for a container without `CAP_SYS_ADMIN`.
- **Two places to watch.** No single place hears everything. The root folder's file system hears no volume, and for many apps the volume holds what matters. Every mount hears volumes, and an app can step out of it. Both together leave one named gap, and an honest record with one named gap is worth more than a record that is silently blind.
- **The guard on the rule file.** The research showed that the setting arrives, and that an image can set it too, with nothing to tell the two apart. Unguarded, an image could point plaster at a file of its own choosing. With the guard it can only name a file the machine's owner already allowed to be a rule file. A path that is not full cannot be found at all, because the runtime does not know where a project lives.
- **File rules.** A rule by name can be avoided with a hard link or a mount, in most of the ways tried. And names are not always what they look like: in `alpine`, `/bin/cat` is one program under many names. Saying so costs nothing and is true. It matches what the architecture already says of the network.
- **The tag.** No agent's machine may push a tag: both were refused, and neither looked for another way. A tag says "this is version X", which is the same kind of act as merging into `main`, and that is the owner's alone.

## What was not chosen

- **Keeping the filter for 0.1.x.** 0.1.0 would come sooner, and would lack a guard we know we can build.
- **Watching the root folder only**, which is blind to volumes. **Watching the file system behind every mount**, which hears the rest of the machine, and would make Docker's own work wait for plaster's answers once plaster asks.
- **Only the machine's owner maps containers to rules.** Safest, and away from the project's code. **Trusting the setting as it arrives.** It lets an image steer plaster.
- **Rules that follow the file and not the name.** Stronger, much more to build, harder to review, and broken by every program that saves by writing a new file.
- **Giving the Orchestrator's machine the right to push tags**, or **no tags before 0.1.0**.

## What this costs, and what stays open

- 0.0.5 grows by the filter. A filter is code where a small mistake is silent: the first version of the example was wrong, and no check complained. It is built as a part of its own, with ordinary tests, and compared with `runc` as the research did.
- The table of call numbers for ARM has not been tried.
- With two allowed folders, an image from one project could name the rule file of another. That can loosen rules only as far as some reviewed rule file on that machine goes, and plastermon shows which file is in use.
- Volumes stay unguarded against an app that steps out and has `CAP_SYS_ADMIN`.
- Points 2, 3 and 4 are built with watching, asking and rules, from 0.2.0 on. They are decided now so that nothing built before then has to be undone.

## Changed later the same day

The last line of point 1 no longer holds: the device filter moves into 0.1.0 too ([decision 18](0018-what-the-second-research-round-changed.md)).
