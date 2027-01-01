#!/usr/bin/env python3
"""A stand-in for plaster's watcher. It watches nothing but the container's end.

watcher.py <folder>: reads the number of the container's first process from standard input, and writes
what happens to <folder>/notes. runtime.sh starts it.
"""
import fcntl, os, select, sys, time

KEEP, LINGER, SESSION = os.environ["KEEP"], float(os.environ["LINGER"]), os.environ["SESSION"]
folder = sys.argv[1]
TICK = 0.1  # seconds between two looks at who the parent is


def name(pid):
    try:
        with open(f"/proc/{pid}/comm") as f:
            return f"{f.read().strip()}({pid})"
    except OSError:
        return f"?({pid})"


def note(text):
    with open(f"{folder}/notes", "a") as f:
        f.write(f"{time.time() % 10000:.3f} watcher {os.getpid()}: {text}. Parent: {name(os.getppid())}\n")


if SESSION == "own":
    os.setsid()
os.chdir("/")  # it was started in the bundle, and would keep that folder in use
pipe = os.dup(0)
if KEEP != "all":  # standard output and error are the app's own. Errors of this program go to a file
    errors = os.open(f"{folder}/errors", os.O_WRONLY | os.O_CREAT | os.O_APPEND)
    os.dup2(os.open("/dev/null", os.O_RDONLY), 0), os.dup2(errors, 1), os.dup2(errors, 2)
if KEEP == "none":
    os.closerange(3, pipe), os.closerange(pipe + 1, 1024)

# Held until this process is gone. `delete` waits for it.
lock = os.open(f"{folder}/lock", os.O_WRONLY | os.O_CREAT)
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    note("ANOTHER WATCHER of this container is still at work")
    fcntl.flock(lock, fcntl.LOCK_EX)
with open(f"{folder}/pid", "w") as f:
    f.write(str(os.getpid()))
if os.path.exists(f"{folder}/last-word"):
    os.unlink(f"{folder}/last-word")


def finish(text):
    note(text)
    with open(f"{folder}/last-word", "w") as f:
        f.write(text + "\n")
    sys.exit()


told = os.read(pipe, 100)
if not told:
    finish("`create` ended without a container, so there is nothing to watch")
os.close(pipe)
app = int(told)

# Two ways to learn of the end. A process descriptor names one process for good, unlike its number, and
# becomes readable when that process ends. It needs no polling and no right to `wait` for the process.
ended = os.pidfd_open(app)
with open(f"/proc/{app}/cgroup") as f:
    cgroup = "/sys/fs/cgroup" + f.read().split(":")[2].strip()
# The kernel changes `cgroup.events` when the last process leaves the cgroup.
events = os.open(f"{cgroup}/cgroup.events", os.O_RDONLY)
poll = select.poll()
poll.register(ended, select.POLLIN)
poll.register(events, select.POLLPRI)

note("ready")
open(f"{folder}/ready", "w").close()
parent, app_gone, empty, stop = os.getppid(), False, False, None
while stop is None or time.time() < stop:
    poll.poll(TICK * 1000)
    open(f"{folder}/alive", "w").close()  # a sign of life, for try.sh
    if os.getppid() != parent:
        parent = os.getppid()
        note("a new parent")
    if not app_gone and select.select([ended], [], [], 0)[0]:
        app_gone = True
        poll.unregister(ended)
        note("the container's first process ended")
        try:
            os.waitid(os.P_PIDFD, ended, os.WEXITED | os.WNOHANG)
        except ChildProcessError:
            note("its exit status is not for me: it is not my child")
        stop = time.time() + LINGER
    if not empty:
        try:
            empty = b"populated 0" in os.pread(events, 200, 0)
        except OSError:
            empty = True  # the cgroup itself is gone
        if empty:
            poll.unregister(events)
            note("the container's cgroup is empty")
finish("done")
