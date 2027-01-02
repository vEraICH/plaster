# Decision 16: what 0.1.0 holds, and what it says it does not

1 January 2027. Decided by the owner, on the architect's proposal, after [the report on what Docker sends](../reports/2027-01-what-docker-sends.md).

## Decision

1. **0.1.0 does not wait for the two filters.** The system call filter and the device filter come after it, sized by their research (issues #101 and #102).
2. **0.1.0 does include the cheaper guards:** the reduced capabilities, and the masked and read-only paths. Without them a container is full root, and that is not "working".
3. **plaster says, at every run, which guard it did not apply.** The README says it at the top.
4. **The cgroup is made the direct way first.** When Docker asks for the systemd way (`--systemd-cgroup`), plaster refuses by name and says how to switch Docker to the other driver. It never accepts the flag and does something else.
5. **The systemd way is a step of its own**, before or soon after 0.1.0, after a research issue has shown whether plaster can ask systemd for a cgroup from Blood.

## Why

- **0.1.0 means "Docker can call plaster"** ([decision 14](0014-road-map-by-version.md)). Both recorded images start without the filters. They are less contained than under `runc`, and plaster says so.
- **Each filter is large and unproven from Blood.** Waiting for both could move 0.1.0 far out, by an amount nobody can yet name.
- **0.1.0 is for its authors and for curious people, in lab machines.** A loud, honest limit serves them better than a long wait.
- **The direct cgroup way is what both our test machines use.** What we build, we can test. The systemd way could not be tested today.
- **Refusing is better than pretending.** Accepting the systemd flag and doing the direct thing would start containers whose limits systemd does not know about. A quiet difference like that is what plaster exists to prevent.

## What was not chosen

- **0.1.0 waits for both filters.** As contained as `runc` from the first release, and no date.
- **Deciding after the research.** Honest, but the work before the filters is the same either way, and the owner chose now.
- **Both cgroup ways in 0.0.4.** It would work on ordinary servers at once, built blind.
- **Accepting `--systemd-cgroup` and using the direct way.**

## What this costs

- On an ordinary server, where Docker uses the systemd driver by default, 0.1.0 needs one line of set-up in Docker's settings. The README says so.
- Until the filters exist, a container under plaster can use kernel features that `runc` would refuse. plaster is for programs we trust until then.

## Also agreed the same day, as a working idea and not yet a decision

A project tells plaster where its rule file is with **an environment setting on the container**, such as `PLASTER_RULES=/path/to/plaster.toml`. Container labels were the first idea, and the report showed that they do not reach the runtime. To be confirmed in a recording from a real engine before it becomes a decision. It matters only when asking and rules are built.

## Changed on 2 January 2027

Point 1 no longer holds for the system call filter: it moves into 0.1.0, because the research showed it can be built from Blood and is not large ([decision 17](0017-what-the-first-research-round-changed.md)). The device filter stays out. The working idea at the end of this page, the environment setting for the rule file, is now decided there too, with a guard.

The device filter moves into 0.1.0 as well, later the same day ([decision 18](0018-what-the-second-research-round-changed.md)). Of point 1, nothing is left: 0.1.0 waits for both filters.
