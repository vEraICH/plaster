"""Runs the example inside tmux, a real terminal program, and prints what a person would see.

    python3 in_tmux.py ./inline

It starts a tmux server of its own, under its own name, and stops it at the end.
`|` marks the window. Lines above it have scrolled into the history.
"""
import os, subprocess, sys, time

PROGRAM = os.path.abspath(sys.argv[1])
SERVER = "paint-in-line"


def tmux(*args):
    return subprocess.run(["tmux", "-L", SERVER, "-f", "/dev/null", *args], capture_output=True, text=True).stdout


def start(rows, cols):
    """A plain shell with a short prompt and nothing of this machine's settings."""
    shell = "env -i TMUX=\"$TMUX\" TERM=\"$TERM\" PATH=/usr/bin:/bin PS1='$ ' sh"
    tmux("new-session", "-d", "-x", str(cols), "-y", str(rows), shell)
    tmux("set", "-g", "window-size", "manual")
    time.sleep(0.5)


def keys(*names, wait=0.6):
    tmux("send-keys", *names)
    time.sleep(wait)


def run(args="news=60"):
    # A short name for the program keeps local paths out of what is printed.
    keys(f"inline() {{ {PROGRAM} \"$@\"; }}; clear", "Enter")
    tmux("clear-history")
    keys(f"inline {args}", "Enter", wait=1)


def size(rows, cols):
    tmux("resize-window", "-x", str(cols), "-y", str(rows))
    time.sleep(0.6)


def look(title, last=14):
    past = int(tmux("display", "-p", "#{history_size}"))
    lines = tmux("capture-pane", "-p", "-S", "-").rstrip("\n").split("\n")
    print(f"-- {title} (cursor {'shown' if tmux('display', '-p', '#{cursor_flag}').strip() == '1' else 'hidden'})")
    first = max(0, len(lines) - last)
    for n, line in enumerate(lines[first:], first):
        print("  " if n < past else " |", line)
    return lines


def stop():
    tmux("kill-server")
    time.sleep(0.3)


def trial(title):
    print(f"\n== {title}")


try:
    trial("the usual way, and q")
    start(16, 80), run("news=3"), keys("Down"), keys("Enter")
    look("a row is open")
    time.sleep(2.5)
    look("news has arrived, nothing pressed")
    keys("q"), keys("echo typed", "Enter")
    look("after q, and a command typed")
    stop()

    for name in ("C-c", "TERM", "KILL"):
        trial(f"ends by {name}")
        start(16, 80), run()
        if name == "C-c":
            keys("C-c")
        else:
            subprocess.run(["pkill", f"-{name}", "-f", f"^{PROGRAM} news=60$"])
            time.sleep(0.6)
        keys("echo typed", "Enter")
        look("after it, and a command typed")
        if name == "KILL":
            keys("C-j", "C-j"), keys("reset", "C-j", wait=2), keys("echo typed", "Enter")
            look("after `reset` and Ctrl-J, and a command typed")
        stop()

    trial("narrower and wider")
    start(16, 80), run(), keys("Enter")
    size(16, 40), look("40 columns", 20)
    size(16, 24), look("24 columns", 20)
    size(16, 100), look("100 columns")
    keys("q"), look("after q")
    stop()

    trial("narrower and wider, with the live area at the foot of the window")
    start(9, 80), run(), keys("Enter")
    look("before", 20)
    size(9, 30), look("30 columns", 24)
    size(9, 80), look("80 columns", 24)
    keys("q"), look("after q", 24)
    stop()

    trial("narrower one column at a time, as when a person drags the edge")
    start(9, 80), run(), keys("Enter")
    for cols in range(79, 39, -1):
        tmux("resize-window", "-x", str(cols), "-y", "9")
        time.sleep(0.05)
    time.sleep(0.5)
    look("40 columns", 30)
    stop()

    trial("the window is lower than the live area")
    start(16, 80), run(), keys("Enter")
    size(4, 80), look("4 rows")
    keys("Down", "Down"), look("4 rows, Down twice")
    size(1, 80), look("1 row")
    size(16, 80), look("16 rows again", 24)
    keys("q"), look("after q", 24)
    stop()

    trial("a printed line wider than the window")
    start(16, 30), run("news=2"), time.sleep(2)
    look("30 columns")
    size(16, 80), look("80 columns")
    stop()

    trial("200 at once")
    start(16, 80), run("news=1 burst=200"), time.sleep(5)
    lines = look("afterwards")
    got = [l for l in lines if l.startswith("new: web-api opened /app/start/")]
    print("lines of the burst in the history:", len(got), "in order:", got == [f"new: web-api opened /app/start/{i}" for i in range(1, 201)])
    keys("q"), look("after q", 5)
finally:
    stop()
