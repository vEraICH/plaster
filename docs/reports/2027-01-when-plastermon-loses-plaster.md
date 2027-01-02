# When plastermon loses plaster

Report, 2 January 2027. By a builder, for issue #75. Status: what was run. Nothing here is decided.

## Question

The sketch has one monitor and one service, and stops when either goes. What should happen when plaster restarts while plastermon is open, and when two people open plastermon on the same machine?

## Short answer

**plastermon stays open, says at once that it is not live, and finds plaster again by itself. Several can be open at once, and while plaster has room for them, none can hold up plaster or another.** Room has a limit, and what plaster does when it is full [is open](#when-plaster-is-full).

It takes little, because of four things:

1. **Every item has a number, and every record has a name.** After any interruption plastermon asks "what came after 57?". A missing number is a missed item that it can name. Another name means another run: plastermon starts over, and says that the end of the old run may be unread.
2. **Only a reply proves that plaster is there.** A connection does not: the kernel accepts one for a plaster that is stuck.
3. **What plaster holds for each monitor has a limit:** one reply, one notice, and a question that has not ended yet. The question is the largest, up to 1 MiB, which is what one message may have. One notice is enough, because it says only "ask again".
4. **A lock, and not the socket file, says whether plaster runs.** A killed plaster leaves its socket file behind.

**What the protocol must add for 0.2.0: one request and one notice, with three fields and three rules.** See [the proposal](#what-the-protocol-must-add).

## What was run

The example is [`examples/lose-and-find-again`](../../examples/lose-and-find-again/): two programs in Blood, and a script, `drive.py`, that does to them what goes wrong in real life. Blood 0.0.30, x86-64, kernel 6.18, no root needed. The service is a stand-in: what the container "does" is typed. It uses plaster's own `protocol` package for telling one message from the next.

**Observed** means seen in each run of `drive.py`, unless the text says otherwise. There were three on a quiet machine, and three with 16 busy programs on its 4 processors. **Read** means it was not run.

**The times are those of the quiet machine.** On the busy one all trials passed as well, and the times were longer: see [the times on a busy machine](#the-times-on-a-busy-machine).

## The service goes away

Observed:

| What happened | What the monitor showed | After |
|---|---|---|
| Killed (`KILL`) | `NOT LIVE. plaster went away` | Less than 1 ms |
| | and then `plaster ended without tidying up` | 0.1 s, at the first try to connect |
| Ended in good order | `NOT LIVE. plaster is not running here` | 0.1 s |
| Died in the middle of a reply | `NOT LIVE. plaster went away`. Nothing of the half reply was shown, and it asked the same question again | At once |
| Stuck (`STOP`) while the monitor was live | `NOT LIVE. plaster is there but does not reply` | 4 s, a time the example chose |
| Stuck before the monitor started | The same. It never said `LIVE` | 1 s, chosen too |
| Stuck, and its queue of 8 waiting connections full | `NOT LIVE. plaster has not been reached yet` | At once, because it is said before the first try |

**The kernel tells three cases apart**, with nothing added to the protocol: no socket file, a file that nobody holds, and no permission. The last was tried once, by hand, with a monitor run as another user.

**A stuck plaster is the hard case.** The connection stays open, and silence looks like a container that does nothing. So the monitor asks again after 3 quiet seconds, and gives plaster 1 second to reply. Without that check, a monitor went on saying `LIVE` above a stuck plaster. That was tried too.

**It does not hang up on a stuck plaster.** Each new connection would wait in the queue behind the last, until the queue is full and even connecting hangs. Kept open, it was live again less than 1 ms after plaster went on.

## What it shows while it is alone

```
NOT LIVE. plaster ended without tidying up. Looking for it. Last heard from: <time>
  run 'web-1', read up to 3004
  MISSED 4 to 2003: they happened, and plaster no longer has them
? 3003 web-api open /app/file-3003
? 3004 web-api connect 203.0.113.40:443
```

The old rows stay, because they are the last thing a person knows. But they are never shown as the present: the first words say so, and **each row is marked**, for a person who looks at the rows and not at the top.

## Looking for plaster

It waits 0.1 seconds, then twice as long each time, up to 2 seconds. Observed: in 10 seconds alone it used no processor time that the kernel could measure (less than 10 ms). Plaster killed and started again at once was found in about 0.1 seconds. After 13 seconds away it took 2 seconds, which is the longest wait. How long it takes depends on the wait, and on how busy the machine is.

The wait starts again from 0.1 only after a real reply. Otherwise a plaster that accepts and then crashes would be tried ten times a second for ever.

## When plaster is back

| plaster came back as | The monitor |
|---|---|
| The same record, `web-1` | Asked for what came after 3004, and got only that. Nothing twice |
| Another run, `web-2`, whose numbers had already passed the old ones | Saw the other name, and read from the beginning. It said `ANOTHER RUN BEGAN. 'web-1' was read up to 3006, and its end may be unread` |

The second row is why the name is needed. With the name ignored, the monitor put the other run's items under the old ones and noticed nothing.

**There are three kinds of hole, and only one has numbers.**

- **plaster saw it, and no longer has it.** The stand-in keeps the last 1000 items. A monitor that was stopped while 3000 things happened said `MISSED 4 to 2003`.
- **Nobody was watching.** When plaster itself is gone, nobody counts. No number is missing, so the record must say it in words. The stand-in writes an item for it when it starts on a record that is already there.
- **The end of a run that was replaced.** Something happened in the old run, and then another run took its place before the monitor had read it. `number` and `run` name a hole only inside one run, and the new run knows nothing of the old one. In the trial the monitor had read up to 3006, and 3007 had happened. It cannot know that there was a 3007. It can only say that the end may be unread, and it does.

**An item is written to the file before any monitor hears of it.** Otherwise a monitor could know number 58, and a restarted plaster could give 58 to something else. A last line that was cut short is left out.

## Two monitors, and bad ones

Observed:

| | The service and the other monitors |
|---|---|
| Two at once | Both were told of each new item in less than 1 ms |
| One stopped (`STOP`) while 3000 things happened | The other showed the last after about 30 ms. The stopped one caught up in less than 3 ms when it went on |
| One left in the middle of a question | Nothing noticed |
| One left with replies it never read | Nothing noticed |
| 16 connected, which is the limit here | The next one waited, and said that plaster does not reply. It was live as soon as another left |
| One asks and never reads | After about 3000 questions the kernel took no more from it. The service's memory grew by less than 150 kB. The others noticed nothing |

Two rules do this, and both are needed:

- **No socket may block.** With sockets that wait, the monitor that never reads stopped the service for everybody.
- **Say "something is new" once, until the monitor has asked.** And read no question while a reply still waits to be sent. Without the second rule, the service's memory grew with every question.

So below the limit, plaster need not hang up on a slow monitor, and need not decide how slow is too slow.

### When plaster is full

**Monitors that are stuck keep everybody else out, for as long as they stay.** The reviewer stopped 16 monitors and started one more. After 13 seconds it still said `NOT LIVE. plaster is there but does not reply`, although plaster was well. It was live less than 1 ms after one of the 16 was killed. Those already connected are not held up. The one that waits is, and what it says is not the real reason.

A real plaster needs a limit too. So at the limit it must either decide who has been silent for too long, or tell the new one that it is full. The example does neither. See question 6.

**The question that never ends is the most that one monitor can cost.** The reviewer sent 1 MiB with no newline from each of 20 clients, and the service went from 2.4 MB to 22.8 MB. With a limit on the number of monitors there is a limit to that too. The limit also keeps the service from running out of open files: before it had one, the reviewer saw it use a whole processor, because the door woke it again and again and nobody could be let in.

## plaster started twice

The second one refused, with status 1, and the first was not disturbed.

plaster must remove an old socket file before it can listen. If that is all it does, as our two earlier examples do, the second takes the place of the first: **the first still runs, and nobody can reach it.** That was tried in Python, with two plain sockets. Asking first "does anybody answer?" is not safe either: two that start together can both hear no (read, not run).

The kernel lets go of a lock when its holder ends, also after `KILL`. So whoever has the lock may remove the file. A watcher already holds a lock like this one ([the watcher report](2027-01-a-watcher-under-docker.md)), and that one is enough.

**Anyone who can read the lock file can take the lock**, and then plaster does not start. Tried once, as another user: with the usual permissions (`644`) it worked, with `600` it was refused. The example makes the lock, the socket and the record for their owner only. A file that is there already keeps the permissions it has, so the example refuses to start with one that others may use.

**Known, and not solved here:**

- **The lock holds only while its file stays.** The reviewer removed `plaster.lock`, and a second service started. The first ran on, where no new monitor could reach it. So the folder must belong to plaster, and nothing may tidy it up.
- **The monitor believes any socket in the folder.** The reviewer showed it one that belonged to another user, and it said `LIVE`. The real plastermon must ask the kernel who is at the other end, as plaster does.
- **A `600` file that belongs to another user is accepted when the service runs as root.** The check looks at the permissions and not at the owner. This is the same need: the folder must belong to plaster.
- **The refusal of a record file that others may use has no test.** Only the lock file's has one. The reviewer took the check on the record file out, and everything passed.
- **After two changes of run, only the last one is named.** That the run before it may have an unread end is then no longer said.

## Two people, later, when plaster asks

Nothing here was built.

- **The first answer wins.** plaster is the only one that decides, and it handles one message at a time. The second person is told that the question was answered, how, and by whom. Nothing is silently replaced. To change an "always", they delete the rule.
- **A question leaves every screen** when it is answered, or when its app has ended. The notice we have does that: `pending.changed`, and each monitor reads the list again.
- **An answer must name its run.** Questions are numbered from 1 in each run. A person reads question 7, plaster is replaced, and the answer arrives at another question 7. Without the run's name, "always allow" can be written for something nobody has read.
- **After a loss, no answer is sent late.** What was typed while not live is dropped, and the person sees the list as it is now.
- **A connected monitor is not a person.** It may be stopped, or nobody is looking. So "is somebody there to ask?" cannot be answered by counting connections, and the time limit stays.
- **Who answered** comes from the kernel, as a user. If everybody uses `sudo`, they are all root. Two people with names of their own need a socket that a group may use, as Docker's is. That is open in [decision 8](../decisions/0008-plaster-is-the-service-plastermon-is-the-surface.md).

## What the protocol must add

For 0.2.0 the protocol has no message for the record yet. Recommended, the smallest that worked:

```
plastermon asks   record.read      { "after": 57 }
plaster replies                    { "run": "web-1", "newest": 60, "items": [ { "number": 58, ... }, ... ] }
plaster says      record.changed
```

| Addition | Without it |
|---|---|
| `number` in each item: one higher each time, never used twice in a run | Nobody can say what was missed |
| `run` in the reply: a new name for every `create` | Another run's items are mixed with the old ones |
| `newest` in the reply: the newest number plaster has | plastermon cannot tell that there is more, or that a record has become shorter |
| A reply has a limit. The example has 32 items, which always fit in the 1 MiB one message may have | A long record breaks the connection |

The container's id is not enough for `run`. `docker restart` keeps the id and calls `create` again (read).

**The three fields are enough only with three rules.** They belong in the protocol as much as the fields do:

| Rule | If it is broken |
|---|---|
| After one notice, plaster sends no other until it is asked. So plastermon asks after each one | If plastermon does not ask, it hears nothing more |
| Replies and notices leave in the order in which they became true. So plastermon may ignore a notice while it waits for a reply: the reply is newer | An older reply after a notice hides the news until the next notice |
| A reply gives the oldest items first, and is never empty when `newest` is larger than `after` | Items are skipped, or plastermon says `LIVE` and does not know that it is behind |

The example keeps all three, and each has a test that was seen to fail. One loop gives the second rule for free. **A plaster with two tasks, one for replies and one for notices, would not.** The reviewer broke the second and the third with a service of their own, and saw what the table says.

**If the end of a replaced run must be readable:** the question could name a run as well, `{ "run": "web-1", "after": 3006 }`, and plaster would answer from the old record, if it still has it. Not tried. See question 5.

**Not needed:** a greeting, a heartbeat, a subscription, a goodbye, or the gap as a field. `record.read` does each of these jobs.

**For asking, later:** add `run` to `Pending` and to `Answer`. And say what the reply to `pending.answer` is: taken, or already answered, with the answer and the user. Today nothing defines it.

**Two things about adding a field.** The first is a test in the example. An old program reads a message with a new field, and ignores it. A new program does **not** read an old message, unless the new field has a default: `pub run: str = ""`. So each added field needs one, and plaster should refuse an answer whose `run` is empty. The second: `pending.list` replies with a bare list in the sketch, and a bare list has no place for a field. New replies should be an object, as above.

## Questions for the architect

The recommended answer is first.

1. **Does 0.2.0 take `record.read` and `record.changed`, with `number`, `run` and `newest`?**
   - *Recommended:* yes, as above.
   - Push the items themselves. One step less, but then plaster must keep a queue for each monitor, and decide what to do when it is full.
2. **May plastermon ask once after some quiet seconds, to see whether plaster is stuck?** [Decision 12](../decisions/0012-plaster-pushes-and-plaster-writes.md) says that plastermon does not ask on a timer, and the [architecture](../design/architecture.md) says "Nothing runs on a timer". Looking for plaster again is a timer too: 0.1 to 2 seconds, and only while plaster is away. So both lines need a word about it, whatever the answer is.
   - *Recommended:* yes, after about 10 seconds without a word, and only for this. The example used 3; 10 was not tried. News still comes by notice. It needs no new message.
   - No, and show "last heard from" beside `LIVE`. Then the person has to judge.
   - plaster sends a sign of life. It is a new message, and plaster then works for monitors that only wait.
3. **What does a person see when a plaster that watched a container has died?**
   - *Recommended:* nothing more in plastermon than `NOT LIVE` and why. The record says "not watched from here", written by whoever finds it: `delete`, or a watcher that is started again.
   - plastermon writes it down itself. Then two programs write the record.
4. **One socket for each container, or one for the machine?** The design has one watcher for each container. All of this holds for one connection, and plastermon would have one for each container.
   - *Recommended:* one for each, in one folder that plastermon looks through. One that dies harms one container.
   - One service that joins them. A single place to connect, and one more thing that can die.
5. **Another run took the place of one that was not read to its end. What does plastermon do?**
   - *Recommended:* it says so, as the example does. It needs nothing new in the protocol.
   - It can also ask for the rest of the old run. That needs `run` in the question, and a plaster that answers for runs that have ended.
6. **What does a real plaster do when it is full?** Neither was run.
   - *Recommended:* when somebody waits, it hangs up on the one that has been silent longest, if that is longer than, say, 30 seconds. A monitor that works asks after every quiet time (question 2), so only one that is stuck is silent for so long. It loses nothing: when it goes on, it connects again and asks for what it missed. It needs no new message, but it needs a yes to question 2. If nobody has been silent for so long, the new one waits.
   - It tells the new one that it is full, and closes the connection. That is honest, and it needs a new message. But stuck monitors still keep a person out until somebody stops them.
   - It lets the new one wait, as the example does. Then the person is told that plaster does not reply, which is not true.

## The times on a busy machine

16 programs that only used the processor, on 4 processors. Three runs:

| | Quiet | Busy |
|---|---|---|
| A new item is shown | Less than 1 ms | Up to 16 ms |
| `NOT LIVE` after a kill | Less than 1 ms | Up to 5 ms |
| Killed and started at once, and live again | 0.1 s | 0.3 s. The reviewer saw up to 0.7 |
| The last of 3000 items, with the other monitor stopped | About 30 ms | 106 to 143 ms. The reviewer saw up to 230 |

## What was not tried

- **The real plastermon or the real plaster.** The monitor prints its picture and does not draw a screen. In [the sketch](2026-12-plastermon-sketch.md)'s shape, this loop is the work of the task that owns the socket. A person's key presses at the same time were not tried.
- **Many sockets**, one for each container, and how plastermon finds a new one.
- **More than 16 monitors here.** The reviewer ran 30 without the limit, and all of them ended with every item.
- **Running out of open files below the limit of 16.** Then the door would still keep a processor busy.
- **Notices that never stop, without a reply.** The reviewer saw that they keep the monitor `LIVE`, because each one starts the time limit again.
- **A file name with control characters.** The monitor prints it as it is. A real screen must not.
- **A full disk**, so that an item cannot be written. And a power cut: what the kernel had not yet put on the disk is lost, and then the record needs a new name.
- **Being told by the kernel when a socket file appears**, instead of waiting up to 2 seconds. Blood has a package for it, `watch`.
- **A person's answer, and two people.** That section is reasoning.
- **ARM and macOS.**
