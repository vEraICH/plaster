# Decision 18: what the second round of research changed

2 January 2027. Points 1 to 3 were decided by the owner, on the architect's proposals. Points 4 and 5 were decided by the architect, on the reports' recommendations. The reports: [a device filter from Blood](../reports/2027-01-a-device-filter-from-blood.md), [when plastermon loses plaster](../reports/2027-01-when-plastermon-loses-plaster.md) and [a network filter from Blood](../reports/2027-01-a-network-filter-from-blood.md).

## Decision

1. **The device filter moves into 0.1.0**, as part of 0.0.5. This changes [decision 16](0016-what-0-1-0-holds-and-what-it-says-it-does-not.md) and point 1 of [decision 17](0017-what-the-first-research-round-changed.md), which left it out. With it, 0.1.0 has every guard Docker asks a runtime for. As for the system call filter: it must pass on ARM too, and if ARM turns out hard it ships for x86-64, and plaster says at every run on ARM that it is not applied.
2. **plastermon may ask once after about 10 quiet seconds, only to learn whether plaster still replies.** This is the one exception to [decision 12](0012-plaster-pushes-and-plaster-writes.md), which says that plastermon does not ask on a timer. News still comes by notice. Looking for a plaster that has gone away is the same exception: plastermon tries again, with waits that grow to 2 seconds, and only while plaster is away.
3. **When a container's watcher ends, what plaster does depends on the mode.** While plaster only observes, the container runs on, and the record and the log say when the watching ended. Where rules are meant to block, the container is stopped.
4. **For plastermon and the protocol in 0.2.0:**
   - The protocol gets the request `record.read` and the notice `record.changed`, with the fields `number`, `run` and `newest`. plaster does not push the items themselves.
   - When a plaster that watched a container has died, plastermon shows `NOT LIVE` and why, and nothing more. The record says "not watched from here", and is written by whoever finds it: `delete`, or a watcher that is started again. plastermon never writes the record.
   - There is one socket for each container, in one folder that plastermon looks through.
   - When another run has taken the place of one that was not read to its end, plastermon says so. It does not ask for the rest of the old run.
   - When plaster is full and somebody waits, it hangs up on the monitor that has been silent longest, if that is longer than about 30 seconds. If nobody has been silent for so long, the new one waits.
5. **For the network in 0.2.0 and after:**
   - plaster also asks about `sendto` when an address is given, as a task of its own. For `sendmsg` and `sendmmsg` it asks only when the flag `MSG_FASTOPEN` is set, and the docs say that other addresses in these two are not seen.
   - On a kernel before 5.19, plaster refuses the mode that asks a person. It still observes there, and says in the log that an app may see a `connect` fail or be asked twice.

## Why

- **The device filter.** Decision 16 left it out as large and unproven. The research built it from Blood in about 240 lines, with the same answers as `runc` on 58,368 questions for Docker's setting. It also showed what is lost without it: root in an ordinary Docker container can read the host's disks, because Docker leaves it the right to make device files, and a device file can also come from an image or a volume. A 0.1.0 without this guard would not be safe for any image nobody vouches for.
- **The quiet check.** A stuck plaster keeps its connection open. Without a question now and then, plastermon went on saying `LIVE` above a plaster that did nothing, and that is the one thing a monitor must never do. Decision 12 was against asking for news on a timer, and that still holds: this question carries no news.
- **The watcher that ends.** The kernel then allows every file and refuses every new `connect`. A container in that state is neither stopped nor whole. While plaster only observes, stopping an app because plaster crashed would make plaster the least reliable part of the machine, and the honest thing is to say that the record has a hole. Where rules are meant to block, a container that runs on has the ways out open that the rules closed, so it is stopped.
- **Points 4 and 5** follow the reports, which say why for each.

## What was not chosen

- **Keeping the device filter out**, or refusing to start a container that asks for it.
- **No timer at all**, with "last heard from" shown beside `LIVE`: the person would have to judge. **A sign of life pushed by plaster**: a new message, and work for monitors that only wait.
- **Always stopping a container whose watcher ended**, or **never stopping it**: one rule for every mode is simpler, and wrong in one mode each.

## What this costs, and what stays open

- 0.0.5 grows by the device filter. Four of the reviewer's 23 deliberate mistakes in the example were caught only by trials and not by its tests. The task needs tighter tests before this is a guard.
- The device filter on ARM has not been tried.
- 10 seconds and 30 seconds are starting values. Neither was tried.
- How plaster stops a container when its own watcher has ended is not designed: somebody else must notice. That is a question for the tasks of the version that blocks.
- Points 2 to 5 are built from 0.2.0 on. They are decided now so that nothing built before then has to be undone.
