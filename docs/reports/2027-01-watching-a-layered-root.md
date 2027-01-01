# Watching a root folder that Docker builds from layers

Report, 1 January 2027. By a builder, for issue #71. Status: what was run. Nothing here is decided.

## Question

plaster's file watch was tried on a plain folder. Docker stacks a container's root folder from layers with an overlay mount. Does a watch set from outside still report what the app opens, with a path plaster can turn back into the app's own?

And one recording for [decision 16](../decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md): how does `-e PLASTER_RULES=...` reach the runtime?

## Short answer

**Yes. Opens are reported, and the path that arrives is already the app's own, unless the app has changed its own root folder.** It made no difference whether a layered root folder was mounted by hand or by Docker, nor which of Docker's two ways of storing layers was used.

- **No single place hears everything.** A watch on the root folder's **file system** hears no volume, but nothing tried got out of it. A watch on **every mount inside** hears volumes, but an app can step out of it without any privilege. Proposed: **both together, set between `create` and `start`**. What stays open is a volume, after the app has stepped out.
- **The mounts must be read from the kernel, not from `config.json`**, and opened with care. An image can otherwise lead the watch to the host's own files.
- **A rule about a name can be avoided** wherever the watch is set: the app gives the file another name first.
- **The path is the real file, as the container's mounts give it at the moment plaster reads the report.** A symbolic link is already followed. A file renamed since has its new name. Once the container has ended, a volume's file loses the folder it was mounted on, unless plaster holds the container's mounts open.
- **Asking works too.** A refused app gets "Operation not permitted".
- **Some things are never reported**: devices such as `/dev/null`, files that do not exist, and deleting, renaming or looking at a file.
- **`PLASTER_RULES` arrives as one line in `process.env`.** The image can set it too, and the runtime cannot tell the two apart.

## What was run

The example is [`examples/watch-layers`](../../examples/watch-layers/). A watch written in Blood is started several times on one container, each in another place. A wrapper around `runc` sets some before `create` and some between `create` and `start`, which is where plaster will stand.

| | |
|---|---|
| Machine | The [throwaway virtual machine](../lab.md). x86-64, **kernel 6.8 only** |
| By hand | Two layers and an overlay mount, run with `runc` 1.5.3. No Docker |
| Docker | 29.10.2, containerd 2.4.3, an image on top of `alpine` 3.22. Once with the default storage (containerd's snapshotter, `overlayfs`), once with the older `overlay2` driver |

In this report, **observed** means it was in the output of a run. Everything is observed unless the line says **read** or **not tried**. Nothing here comes from reading the kernel's source. The reviewer's findings on the first version were repeated here before they were written down.

## Where the watch can be set

The same app was watched from eight places at once. "Report only".

| Set on | When | Root folder | Volume, `/etc/hosts`, `/proc`, `/dev/shm` | What else it hears |
|---|---|---|---|---|
| The root folder's **file system**, from the host | Before `create` | Yes | No | `runc` inside, `docker exec`, `docker cp`, and host programs that open the merged folder |
| The root folder's **mount** on the host | Before `create` | **Nothing at all** | No | Not tried |
| **One folder** of it, `/data` | Before `create` | Only files directly in it | No | Not tried |
| The disk that holds **the layers** | Before `create` | Yes, and the copying up as well | No volume. `/etc/hosts` yes, under Docker | Everything else on that disk: Docker's own files, and with them every other container |
| The **mount** of the root folder, through `/proc/<pid>/root` | After `create`, before `start` | Yes | No | |
| **Every mount** inside, the same way, in one watch | After `create`, before `start` | Yes | **Yes** | `runc` inside, `docker exec`. Not `docker cp` |
| The file system that holds the volume | After `create` | No | The volume only | Every host program that opens a file there |
| The **file system behind every mount** inside | After `create`, before `start` | Yes | Yes | The host's disk behind each volume and behind `/etc/hosts`, which is Docker's own disk: its images, settings and logs, and the other containers. `/sys` of the whole machine |

- **The container's own set of mounts is a copy.** That is why a watch on the host's mount hears nothing, and why a watch on the file system does not care.
- **All mounts inside fit in one watch** with one queue.
- **A watch can be added to a container that is already running.** From then on it reports every new open. A file that was already open stays readable, and nothing is reported about it.
- **Each container has an overlay of its own.** A second container from the same image caused no report on the first one's watch.
- The watch on the layers reported the app's opens on this kernel, and for a changed file also the kernel's copying. Its paths do not say which container they belong to. It is the wrong place.

### Finding the mounts

**`config.json` is not the list of mounts.** The first version of this example took it from there, and the reviewer showed that this is wrong. Repeated here on Docker:

| What was opened | With the mounts from `config.json` |
|---|---|
| `/proc/sys/kernel/ostype` | Not reported. `runc` makes `/proc/sys` a mount of its own, because of `readonlyPaths` |
| `/vol/sub/deeper`, where the host has another mount below the volume's folder | Not reported. One line in `config.json` brings two mounts |
| A volume at `/var/run/plug`, in an image where `/var/run` is a link to `/run` | Not reported. **The watch was set on the host's `/run`**, and the host's own files were reported as if the app had opened them |

The last one is dangerous. An image chooses its own links. When asking, the host's own programs would wait for plaster's answers.

**What works**, by hand and on Docker:

1. Read `/proc/<pid>/mountinfo` between `create` and `start`. It is the kernel's own list, as the container sees it, and its paths have no links in them. A space, tab, line break or backslash is written as `\` and three digits, such as `\040`, and must be turned back.
2. Open each place with `openat2`, without opening the file itself (`O_PATH`), with two conditions: the container's root counts as `/` (`RESOLVE_IN_ROOT`), and no link is followed (`RESOLVE_NO_SYMLINKS`). So the path cannot lead to the host.
3. Compare the mount's number. `/proc/self/fdinfo/<fd>` has it, and so has the list. If they differ, another mount is in its place.
4. Set the watch on what is open, through `/proc/self/fd/<fd>`, not on the path again.

With that, all three files above were reported, and nothing of the host's. A mount that is hidden under another is named as not watched. In a separate check, the program was held for some seconds between step 1 and step 2. Meanwhile one place was replaced by a link to the host's `/run`, one mount was taken away, and one got another mount on top. None of the three was watched, and each was named.

`openat2` needs kernel 5.6 (read).

### Stepping out of the watch

An app asked about names with `refuse` in them, and then tried to get at such files all the same. Docker ran without its system call filter here, because [decision 16](../decisions/0016-what-0-1-0-holds-and-what-it-says-it-does-not.md) leaves that filter out of 0.1.0.

| The watch is on | Hears | Misses | How an app gets out of it | Hears too much |
|---|---|---|---|---|
| The root folder's **file system** | Every file of the root folder | Volumes, `/etc/hosts`, `/proc`, `/dev/shm` | For the root folder's files, nothing tried got out | `docker cp`, host programs in the merged folder |
| **Every mount** inside | All of these | Mounts made later | **Without privilege:** new user and mount namespaces. Their mounts are copies with no watch on them, and every refused file could be read. **With `CAP_SYS_ADMIN`:** any new mount | Only what `runc` does inside |
| **Both**, in one watch | All of these, asked once | The same, except for the root folder's files | The same ways, but **only to files of volumes** and of new file systems | What the first two rows say. `docker cp` was run by the reviewer: it was reported, and when asking, `dockerd` waited. A refusal ended it with "unexpected EOF". Host programs were not run on this row |
| The **file system behind every mount** | All of these | A file system mounted later | New file systems only. Volumes stayed watched | **Very much**: see the table above. When asking, all of these would wait for plaster |

- **With Docker's own system call filter, the way without privilege was closed**: the new namespaces were refused. **With `CAP_SYS_ADMIN` the filter does not close it** (run by the reviewer, asking on both): the refused file of a volume was read through a new bind mount, and through new namespaces.
- **A mount made later** was tried as the same folder in a second place, as an overlay of it, and as a new `tmpfs`. A watch on the root folder's file system heard the first two, and not the `tmpfs`, which starts empty.
- **A rule about a name could be avoided.** The app made a hard link to the refused file, which needs no privilege beyond writing to a folder on the same file system. Or it mounted the refused file over an allowed one. The name it then used arrived, and the rule let it pass. Where each trick worked:
  - On the root folder's file system, on every mount and on both: both tricks, by hand and on Docker.
  - On the file system behind every mount, by hand: both tricks.
  - The same on Docker, in the root folder: **both failed**, with both kinds of storage. Inside a volume, a hard link worked (run by the reviewer).
- A new mount or overlay changes the folder in the path too: `/new/refuse-read` or `/refuse-read` instead of `/data/refuse-read`.
- One oddity of the last row: with the layers on a watched disk, the kernel's own copying up was asked about as well. The hard link failed for that reason on Docker.

## Which path arrives

| The app opened | What arrived | The app's own path? |
|---|---|---|
| A file from the lowest layer, from a later layer, a new file | The path | Yes |
| A file it then changed, so that it was copied up | The same path, before and after | Yes |
| A file it deleted and made again | The path | Yes |
| A file it then renamed | The old name or the new one, depending on when the report was read | A race |
| A file it then deleted | The path with ` (deleted)` behind it | After cutting that off |
| A symbolic link | The file behind it | The real file. The link's name is lost |
| Either of two hard links | The name that was used | Yes |
| A file in a volume, or `/etc/hosts` | `/vol/from-host`, `/etc/hosts` | Yes, while the mounts exist |
| `/proc/self/status` | `/proc/1/status` | The real file |
| `/from-image`, after `chroot("/data")` | `/data/from-image` | The path from the container's root, not from the app's new one. It is the better one for a rule |
| A name with a line break, or one that is not UTF-8 | The bytes, unchanged | See below |
| A program, `/bin/cat` in `alpine` | `/bin/busybox`, because `cat` is a link to it | The real file |

**So plaster hardly has to translate.** The kernel writes the path as the mounts of whoever opened it give it. The app stands inside, so its path has nothing of the host's in front. The host's folder is in front only when somebody on the host opens the file through the merged folder (`/var/lib/docker/rootfs/overlayfs/<id>/data/from-image`, or `/var/lib/docker/overlay2/<id>/merged/...` with the older driver). The path of the folder is `root.path` in `config.json`, so cutting it off is simple.

**A name is bytes, not text.** It may hold a line break, and it need not be UTF-8. The kernel gives it as it is. A first version of the example turned a name that was not UTF-8 into `?`, and then no rule by name matched it: the file was allowed. A line break made a second line in the list, which an app could use to write a false report. The example now writes such bytes as `\351` or `\012`, as the kernel does, and a backslash too, so that no two names look the same. `/data/refuse-\377` was then refused. plaster's record and its rule file need the same care. A path the kernel cannot give, because it is too long, is refused by the example (not run).

**When the container is gone, its mounts are gone.** Reports read after the end gave `/from-host` instead of `/vol/from-host`, `/` instead of `/etc/hosts`, and `/1/status` instead of `/proc/1/status`. Files of the root folder kept their paths. This is not rare: it also hit the last opens of an app that ended right after them, with a watch that was reading all the time. **Holding `/proc/<pid>/ns/mnt` open cured it.** With that, the same late reports had full paths, even after `docker rm`, which worked all the same. Docker had deleted the file behind `/etc/hosts` by then, so that one came as `/etc/hosts (deleted)`.

## Programs, loaders and libraries

- **Starting a program is reported as running.** For a dynamic program there are more reports: its loader, also as "ran", and each library as "opened".
- **A script** gives the script, the shell named in its first line, and then the shell's own opens, the script among them.
- **The program's name** beside a report is the one at the time of reading. For the first program it was `runc:[2:INIT]` or `app`, by chance. For a program that has ended there is none.

## Asking for permission

The app waits for each answer. The rule refused every path with a given word in it.

| Refused | What the app, or the person, saw |
|---|---|
| Opening a file to read, to write, or to empty it | `Operation not permitted`. The file was not changed, not emptied and not copied up |
| **Making a new file** | `Operation not permitted`, **and an empty file is there all the same** |
| Starting a program | `Operation not permitted` from the call that starts it |
| The loader of a dynamic program | The same as if the program was refused |
| A library | The loader's own message: `Error loading shared library libz.so.1: Operation not permitted`. Docker's exit status 127 |
| The container's first program | `exec /bin/app: operation not permitted` in the app's own output. `start` counts as done, and `docker run` ends with 255 |

- **Each program is asked about twice**: "may run", then "may open". The loader too. So one `cat`, with this machine's own libraries, was five questions before it came to its file.
- **Set between `create` and `start`, the first question is about the app's program.** Set before `create`, `runc`'s own opens inside are asked first, and `create` would wait for plaster.
- **`/proc` cannot be asked about.** The kernel refuses that watch with "Invalid argument". Reporting on it works. The same goes for the mounts below it, such as `/proc/sys`. The other mounts took the asking watch. No question came from `/sys`, because the app opened nothing there.
- **Nobody answers:** the app hangs, in state `D`. It can still be killed. `docker exec` on that container hangs too. `docker rm -f` works.
- **The watcher dies:** every waiting open is **allowed**, and all later ones.

## What is missed

| Missed | |
|---|---|
| Opening a device, `/dev/null` | Neither reported nor asked, in any watch, also outside a container. A quick check showed the same for `/dev/zero` and a named pipe. The check is not in the example |
| A file that does not exist | No report. The app's failed try is invisible |
| Deleting, renaming, looking at a file (`stat`) | Not an open. Renaming or deleting needs other flags (read, not tried) |
| Whether a file was read or written | Both are "opened". The kernel has other flags for writing (read, not tried) |
| How often | Two equal reports are joined while the first still waits. Two reads in a row were sometimes one report, sometimes two |
| Everything after the queue is full | 17,000 new files with nobody reading: 16,383 opens arrived, then one notice that reports were lost |
| A file that was open before the watch | See above |
| What an app does after it has stepped out | See [above](#stepping-out-of-the-watch). It depends on where the watch is |
| Folder listings | Not asked for here. See [the container report](2026-12-container-in-blood.md) |

## What is reported that the app did not do

| Who | What | With every mount inside | With the root folder's file system |
|---|---|---|---|
| `runc`, starting the container | `/etc/passwd`, and the program | The program only | Both |
| `docker exec` | `/etc/passwd`, files in `/proc` and `/sys`, then the program | Yes | Yes, without `/proc` and `/sys` |
| `docker cp`, both ways | The file, opened by `dockerd`, **with a path that looks like the app's** | No | Yes |
| `cat` on the host, in the merged folder | The file, with the host's path | No | Yes |
| `docker diff`, `logs`, `top`, `commit`, and another container of the same image | Nothing | No | No |

The path alone does not say who it was. The process number does, if it is looked up while the process lives. Before plaster has answered, the process is still waiting, unless somebody killed it. That is the best moment to look.

## How `PLASTER_RULES` arrives

`config.json` as the runtime was given it, before `create`:

| Typed | In `process.env` |
|---|---|
| `docker run -e PLASTER_RULES=/some/path` | `PLASTER_RULES=/some/path` |
| `PLASTER_RULES=/from/the/shell docker run -e PLASTER_RULES` | `PLASTER_RULES=/from/the/shell` |
| The same setting in a compose file, `environment:` | `PLASTER_RULES=/some/path` |
| `PLASTER_RULES=./plaster.toml` in a compose file | `PLASTER_RULES=./plaster.toml`, **unchanged** |
| Nothing, but the image has `ENV PLASTER_RULES=/from/the/image` | `PLASTER_RULES=/from/the/image` |
| Both the image and `-e` | The value from `-e` |

It was nowhere else: not in another part of `config.json`, not in the runtime's arguments or its own environment.

**This confirms the working idea in decision 16, with four things to know:**

1. **An image can set it.** The runtime sees no difference between the person's setting and the image's. An image could then point plaster at rules of its own choice.
2. **A relative path means nothing.** The compose project's folder is not in `config.json`, and the runtime's working folder is the bundle. plaster should ask for a full path and refuse another.
3. **The app sees it too**, unless plaster takes it out of the list.
4. **It is a path on the host or in the container**, and the text does not say which.

## What it means for the design

- **The watch holds on Docker's layers.** [Decision 5](../decisions/0005-watch-with-fanotify-and-seccomp-notification.md) listed "a real container with several mounts" and "watching programs being started" as not tried. For files, both now work. Nothing found here reopens it.
- **Proposed: one watch on both the root folder's file system and every mount inside**, set between `create` and `start`, with the container's mounts held open. The evidence is in [the table](#stepping-out-of-the-watch). The choice is the architect's.
  - **This differs from the architecture page.** That page marks the root folder's file system alone, before the child exists. It is right that the child's own mounts do not hide from it. But it hears nothing of volumes and `/etc/hosts`. Every mount alone would hear them, and give up what the page promises. So the proposal adds to the page and takes nothing away.
  - The file system can still be marked before `create`. Then `runc`'s own opens inside are heard too, or asked about. When plaster is the runtime, they are its own.
  - **What stays open:** volumes, for an app that makes new namespaces or mounts. The options:
    - **A system call filter like Docker's** ([issue #101](https://github.com/vEraICH/plaster/issues/101)). It closes the way for a container without `CAP_SYS_ADMIN`, and not for one with it.
    - **Refusing new user namespaces inside the container.** Run by the reviewer, without a filter: with `user.max_user_namespaces` at 0, making them failed with "No space left on device", and the refused file stayed refused. That was set for the whole machine. Whether plaster can set it for one container was not tried. It does nothing about `CAP_SYS_ADMIN`.
    - **A watch that does not depend on mounts**, on the file system behind every mount. Volumes stayed watched in both ways out. It hears too much, as the table says.
    - **Leaving it open**, and saying in the report to the person that volumes are not guarded.
  - Watching the file system behind every mount hears the most, but when asking, Docker's own work would wait for plaster's answers. Not proposed.
- **A rule by name stops mistakes, not an app that wants to get round it.** That fits what the architecture says about the network: telemetry first, not a wall. It should be said for files as well.
- **A correction that is left to the architect.** [The container report](2026-12-container-in-blood.md) says "Paths arrive as the host sees them", and [the architecture](../design/architecture.md) gives the `watch` part the job to turn "the host's view" back. The container example printed its paths only after translating them. Run again here with the kernel's own text printed, it gave `/bin/inside` and `/etc/motd`, with nothing in front. The requirement is smaller than written, and a different one: keep the mounts, cut off ` (deleted)`, and tell the app from others.
- **Rules name real files.** A rule for `/bin/cat` never matches in `alpine`. A rule that refuses `/bin/busybox` refuses nearly every command there. plastermon should show the path that arrived.
- **plaster is not a wall when its watcher dies.** The kernel then allows everything. Manual mode needs an answer to that: for example, stop the container when the watcher ends.
- **A refused new file leaves an empty one.** The report to a person should say so, or plaster will seem to have failed.
- **The record must say when it is incomplete.** The kernel does send a notice when the queue was full.
- **The app's first program can be asked about, but the refusal looks like the app's own output.** plaster, as the runtime, can decide on it before `start` instead.

## What was not tried

- **Any kernel but 6.8**, and ARM. What the watch on the layers hears, and that devices are not reported, may differ elsewhere.
- **`podman`, other storage drivers** (`btrfs`, `zfs`, `fuse-overlayfs`), rootless Docker, and user namespaces.
- **Adding a watch to mounts made after `start`.** Whether plaster could notice them in time was not looked at. A volume with shared changes, `--tmpfs`, `--read-only` and named volumes were not tried either.
- **`io_uring`, and opening a file by its handle.**
- **Telling the kernel to stop asking about an allowed file**, and the report forms that name a file without opening it.
- **Speed.** The machine is emulated, so no time here means anything.
- **Who put the setting there.** Whether plaster can ask Docker if `PLASTER_RULES` came from the image was not looked at.
