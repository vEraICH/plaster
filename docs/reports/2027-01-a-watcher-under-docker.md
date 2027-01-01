# A watcher left behind under Docker

Report, 1 January 2027. By a builder, for issue #72. Status: what was run. Nothing here is decided.

## Question

plaster's design has a watcher process that lives as long as the container. Docker starts a runtime through a helper process and expects the runtime to exit once the container is created. Does a watcher left behind keep running, who becomes its parent, and does Docker mind?

## Short answer

**Yes, it keeps running. Its parent becomes Docker's helper process, `containerd-shim-runc-v2`. Docker does not mind, if the watcher keeps three rules:**

1. **It lets go of everything it was given**, not only its output. One descriptor the helper leaks by accident can make a later `docker start` hang.
2. **It stays out of the container's cgroup.** Inside it, `docker pause` freezes the watcher, and a watcher that is still working makes `delete` fail.
3. **It ends soon after the container, and `delete` makes sure of it.** Nobody else does. A watcher that does not end by itself is left behind for good.

It was alive at the end of the container in every way of ending that was tried, and saw that end itself. Recommendation: keep the design, one watcher for each container, started by `plaster create`.

## What was run

The example is [`examples/watcher-left-behind`](../../examples/watcher-left-behind/). A shell script stands where `runc` stands and passes every call on. Around `create` it leaves a small Python program behind. That program watches only for the container's end, and writes down who its parent is.

Docker 29.10.2, containerd 2.4.3, `runc` 1.5.3, `alpine` 3.22, in [the lab's virtual machine](../lab.md): x86-64, kernel 6.8, cgroup version 2, no systemd. The engine was put into a cgroup of its own, as on a server.

**Observed** means seen in at least two runs. **Read** means it comes from the source of containerd 2.4.3 or from Docker's files, and was not run. The machine is emulated, so times only say "the same" or "very different".

## The watcher's parent, and its end

Observed:

| When | The watcher's parent |
|---|---|
| `create` is running | The runtime |
| `create` has exited | The container's own helper process |
| The helper has ended, or was killed | Process 1 |

| The container ends by | Alive at the end, and saw it | Parent then | Left behind |
|---|---|---|---|
| Ending by itself, `exit 7` | Yes. `docker run` still gave 7 | The helper | No |
| `docker stop` | Yes | The helper | No |
| `docker kill` | Yes | The helper | No |
| `docker rm -f` | Yes | The helper | No |
| `docker restart` | Yes. The new container gets a new watcher and a new helper | The helper | No |
| `create` failing before there is a container | There is none to watch. It saw its pipe close, and ended | The runtime or the helper | No |
| `create` failing when the container and the watcher are both there | Yes. The helper ends first, then Docker calls `delete --force`, which ends the container | Process 1 | No |
| The helper being killed | Yes. Docker calls `delete --force` | Process 1 | No, if it ends by itself |

**The helper collects it.** A watcher that ended, or was killed, while the helper lived left no zombie. The helper waits for any child (read), and looks the process number up among its containers. An unknown number is ignored. So it did not take the watcher for the container: with the watcher killed, `docker ps` still said `Up`, `docker exec` worked, and `docker stop` was as usual.

**The helper does not wait for it.** With a watcher that worked on for 6 seconds, and a `delete` that did not look, `docker run` returned, the helper ended, and the watcher finished under process 1. Process 1 then collected it. In the lab that is a shell. On a server it is systemd (read).

**So it can be left behind for good.** One told to work on for 1000 seconds stayed after its container and its helper were gone. Nothing in Docker ended it.

## What it must let go of

| The watcher keeps | `docker run` | `docker run -dt`, with a terminal | `docker start` after the helper was killed |
|---|---|---|---|
| Nothing | As usual | As usual | As usual, but only with the old watcher's lock taken out of the way. With the lock in place it **hangs**: see [below](#an-old-watcher-blocks-the-next-create) |
| Only the accidental descriptor | As usual | As usual | **Hangs**, for the 60 seconds it was given |
| Everything | As usual, because it ends with the app | **Hangs.** `create` counts as unfinished until the output is closed, so the app never starts, so the watcher never ends | Not tried |

[The older report](2027-01-what-docker-sends.md) saw a *delay* of 20 seconds, because its left-behind process was a `sleep 20`. A real watcher waits for the container, and then it is a deadlock. The example gives this trial 40 seconds and then stops it. An earlier version of the script had no such limit, and was still waiting after more than 5 minutes.

**The accidental descriptor is a socket**, number 3. 9 of 11 `create` calls got it in one run, 5 of 6 in another. It is the helper's own listening socket. When the helper is killed, a watcher that holds it keeps the address alive. A new helper for the same container uses the same address. It finds that somebody answers there, takes that for a helper that is already running, and hands the address to Docker (read). Nobody ever replies.

So: after the fork, close everything but what the watcher was handed on purpose, such as its watches, and point 0, 1 and 2 at `/dev/null` or a file. Also leave the working folder, which is the bundle.

## Where the watcher is

Observed, for a watcher that does nothing special but start its own session:

| | The watcher | |
|---|---|---|
| cgroup | The engine's, as the helper | Not in the container's limits. `docker top` and `docker stats` do not show it. `docker stop`, `kill`, `pause` and the end of the cgroup do not touch it |
| Namespaces | The host's, as the helper | None of the container's |
| Session and process group | Its own, after `setsid`. Without it, the helper's | Both worked. Its own is safer: a signal to the helper's group does not reach it |
| Chance to be killed when memory runs out | `oom_score_adj` 1, as the helper | The container had 0 |

**Placed in the container's cgroup instead**, it was counted and shown by `docker top` and `docker stats`, and **`docker pause` stopped it**. When it worked on for 5 seconds after the end, `runc delete` failed, because the cgroup was still in use. `docker stop` said nothing, but the helper and the cgroup's folder were left for good, even after `docker rm -f`.

## Does Docker report a fault, or get slower?

No fault, in any trial where the rules above were kept. `docker run` took 7 to 12 seconds without a watcher and 9 to 13 with one, five times each. That includes starting Python, on an emulated processor.

What does cost time is waiting in `delete`. Docker waits with it:

| `delete` waits for the watcher | What was seen |
|---|---|
| 6 seconds, `docker run` | `docker run` returned that much later |
| 25 seconds, `docker kill` and `docker rm -f` | They returned 25 seconds later, with 0 |
| 15 seconds, after a `create` that failed | **Docker did not wait.** `delete` never came back to write its last line. There is a limit of 5 seconds on cleaning up after a failure (read) |

### An old watcher blocks the next `create`

A watcher that is still alive holds its lock. The next watcher of the same container cannot take it, so it is not ready, so `create` does not return. In the example that wait has no limit.

| The old watcher works on for | `delete` does not wait, and then | What was seen |
|---|---|---|
| 15 seconds | `docker restart` | The second watcher started, but was ready only when the first had ended. The restart took about 20 seconds |
| 1000 seconds | The helper is killed, then `docker start` | It hung, for the 60 seconds it was given here, and for 30 in the reviewer's run |

So the lock keeps two watchers from working on one container. But if `delete` does not wait, the wait only moves to `create`. To show the accidental descriptor by itself, `try.sh` deletes the old lock file before its `docker start`.

## The engine restarts, and other commands

| | Observed |
|---|---|
| The engine is stopped and started | It stops its containers first. The watcher sees the end as usual, and is gone |
| The engine is killed and started | Helper, container and watcher live on. The new engine then ends the container, and the watcher with it |
| The same two, with `--live-restore` | Helper, container and watcher live on, and stay. `docker rm -f` afterwards is as usual |
| Two containers at once | A helper and a watcher each. Ending one did not touch the other |
| `docker exec` | Not a sign of the end, whatever its exit status |
| `docker pause` | The watcher works on |
| The watcher is killed early | The container runs on, and **nobody is told**. `delete` can tell, see below |

On a server the engine is a systemd service. Docker's own service files say `KillMode=process`, so stopping the service leaves the helper alone, and should leave a watcher in the same cgroup alone too (read).

## How the watcher knows, and how `delete` knows

**The container ended.** The watcher holds a process descriptor (`pidfd_open`) of the container's first process. It becomes readable when that process ends, and needs no polling. Once it is open, it means that one process for good. It worked in every trial. The exit status is not in it: the watcher is not the parent, and asking was refused.

**There is a gap before it is open.** The watcher is told a process *number*. If the process ends and the helper collects it before `pidfd_open`, the number is free. The reviewer ran both cases:

- Nobody has the number: `pidfd_open` fails, `create` fails, and nothing is left.
- The number has a new owner, which was forced: the watcher said "ready" and **watched a stranger**, and `create` ended with 0.

This is unlikely, but the example does not rule it out. Two ways to close the gap, **neither of them run**:

- **The runtime opens the descriptor and hands it over.** It starts the first process itself, as its parent. A number cannot be used again until the parent has collected the process, so the descriptor is the right one. The kernel can also give the descriptor together with the new process (`CLONE_PIDFD`).
- **The watcher checks after opening.** It opens the descriptor, then checks that the number is in the container's cgroup, then checks that the descriptor does not say "ended". If all three hold, the descriptor is the container's.

With `--pid=host`, other processes of the container can live longer than the first. There the cgroup was empty about a second later. The kernel tells that too, through `cgroup.events` (`populated 0`). In an ordinary container both came together.

**There will be no container.** The watcher is started first, with the reading end of a pipe. `create` writes the process number into it. If `create` fails or is killed, the pipe closes with nothing in it. No other process may hold the writing end.

**The watcher is gone.** The watcher takes a lock (`flock`) on a file in the container's folder before `create` returns, and never lets go. The kernel releases it however the watcher ends, **if no other process has a copy of it**. So `delete` waits for the lock, and after a limit kills the watcher and waits again. A process number alone proves nothing, because it can be used again. If the watcher's last step is to write "done", a lock that is free without that word means that it died early and the record is not complete.

**A child of the watcher can hold the lock too.** A child gets a copy of every open file, and the lock is free only when the last copy is closed. The reviewer gave the watcher a child. The watcher ended well, but `delete` waited for its limit, sent a kill to a number that was gone, and waited again, **without a limit**. `docker rm -f` came back after 33 seconds with 0, and the helper was left for good.

What follows from that. The example does none of these, and none was run:

- **The watcher** starts no process that keeps the lock. Best, it starts none at all. Otherwise the child closes the lock before it does anything else. "Close on exec" is not enough for a child that only forks.
- **`delete`** puts a limit on the second wait as well. After it, `delete` stops waiting and says that the lock is still held.
- **`delete`** does not send a kill to a bare number. It may belong to a stranger by then. It needs a descriptor that was checked, as above.

The three ways themselves were run, in shell and Python, with the gaps named here.

## What it means for the design

**Recommended: one watcher for each container, as the architecture says.** It needs nothing from Docker, ends with its container, outlives the engine, and one that fails harms one container.

What the architecture could add, for the architect to decide:

| Point | Proposed |
|---|---|
| Order in `create` | Start the watcher, make the container, hand over the process, wait for "ready", return. "Ready" means that the watcher **has its lock** and its watches. A `create` whose watcher is not ready within a limit fails |
| What the watcher holds | Only its watches, its lock, its record, and the process descriptor. Close the rest, `setsid`, leave the bundle |
| cgroup | Never the container's. In manual mode this matters most: a frozen watcher cannot answer |
| `delete` | End the container, wait for the lock, kill the watcher if it takes too long, and wait once more. Both waits have a limit, and together they stay below the 5 seconds that Docker allows after a failure. 3 and 1 are a proposal |
| After the container's end | The watcher writes its record first and quickly. Slow work, such as sending telemetry, must not keep `delete` waiting. Where it goes is open |
| A watcher that dies early | `delete` says so in the record. Whether the container should be stopped at once is a question for manual mode: [the layers report](2027-01-watching-a-layered-root.md) found that the kernel then allows every open |

**Two questions for the architect.** The recommended answer is first. Neither was run.

1. **What does `create` do when it finds an old watcher's lock?**
   - *Recommended:* wait for a short time, then kill the old watcher, note that its record is incomplete, and wait once more with a limit. If the lock is still held, fail and say so. It is what `delete` does, so there is one rule. The old container is gone by then, and a stuck watcher cannot keep it from starting again.
   - Fail at once, by name. Simple, and it loses no record. But `docker restart` can then fail because a watcher was a little slow.
   - Wait without a limit, as the example does. Docker hangs, and nobody is told why.
2. **Is the watcher given a process number or a descriptor?**
   - *Recommended:* a descriptor, opened by the runtime while it is the parent. The gap is then gone, and there is nothing to check.
   - A number, which the watcher checks after opening. It works for a runtime that is not the parent, but it is three steps that must be in the right order.

**Other shapes, not tried:**

- **One long-lived service for all containers.** It could send telemetry late and give plastermon one socket. It must be started and kept alive by somebody, and its death would end the watching of every container.
- **The watcher as the container's parent.** It would get the exit status. But the helper expects the container's first process among its own children, to report the same status.

One watcher for each container means that plastermon finds one `serve` for each container, or something that joins them. The architecture does not say which.

The [architecture](../design/architecture.md) said that the watcher's survival was to be confirmed, and listed it as open. Those two lines now point here. Nothing found contradicts that page.

## What was not tried

- **A real watcher.** This one held no file watch and no network filter. Late reports and a full queue are not covered.
- **An ordinary server**, with systemd, its cgroup driver, and a separate containerd service. What is said about it was read.
- **An engine that is itself process 1**, as in Docker inside Docker. A watcher that ends after its helper may stay there as a zombie.
- **ARM, other versions of Docker, Kubernetes, rootless Docker.** In Kubernetes one helper serves several containers (read).
- **Memory running out**, a full disk, and many containers.
- **`docker kill` and `docker stop` on a paused container.**
- **plaster itself.** The runtime was `runc` behind a script.
