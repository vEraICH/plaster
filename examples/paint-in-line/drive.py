"""Runs the example in a pretend terminal, presses keys, and counts the bytes it writes.

    python3 drive.py ./inline

It answers none of the questions the program asks the terminal, except in two trials that say so.
"""
import fcntl, os, pty, re, select, signal, struct, subprocess, sys, termios, time

PROGRAM = sys.argv[1]
ERASE = b"\x1b[J"  # erase from the cursor down: twice in a frame that prints
UP, DOWN, ENTER = b"\x1b[A", b"\x1b[B", b"\r"
# What the program must never send: the alternate screen, and "clear the whole screen".
# Nor may it ask for the mouse: then the terminal could no longer select text by itself.
FORBIDDEN = [rb"\x1b\[\?(9|100[0-36])h", rb"\x1b\[\?(1049|1047|47)h", rb"\x1b\[[23]J", rb"\x1bc"]


class Terminal:
    def __init__(self, *args, rows=24, cols=80, extra=None):
        self.all = b""
        self.master, self.slave = pty.openpty()
        self.resize(rows, cols)
        self.before = termios.tcgetattr(self.slave)
        env = {"TERM": "xterm-256color", "PATH": "/usr/bin:/bin", **(extra or {})}
        self.pid = os.fork()
        if self.pid == 0:
            os.setsid()
            fcntl.ioctl(self.slave, termios.TIOCSCTTY, 0)
            for fd in (0, 1, 2):
                os.dup2(self.slave, fd)
            os.execve(PROGRAM, [PROGRAM, *args], env)

    def resize(self, rows, cols):
        fcntl.ioctl(self.master, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))

    def read(self, quiet=0.4, limit=8):
        """What is written until nothing comes for `quiet` seconds, and in how many reads."""
        out, end = b"", time.time() + limit
        while time.time() < end and select.select([self.master], [], [], quiet)[0]:
            try:
                out += os.read(self.master, 65536)
            except OSError:
                break
        self.all += out
        return out

    def press(self, keys):
        os.write(self.master, keys)
        return self.read()

    def end(self):
        """Waits for the program, and says how it left the terminal."""
        out = self.read()
        status = os.waitstatus_to_exitcode(os.waitpid(self.pid, 0)[1])
        # Typed input works normally again when the settings are what they were.
        same = termios.tcgetattr(self.slave) == self.before
        bad = [p.decode() for p in FORBIDDEN if re.search(p, self.all)]
        os.close(self.master), os.close(self.slave)
        return out, status, same, bad


def show(title, data):
    lines = data.count(b"\n")
    print(f"{title}: {len(data)} bytes, {lines} line feeds")
    if len(data) < 700:
        print("   ", repr(data)[1:])


def leave(title, do):
    t = Terminal("news=60")
    # Nothing answers here, so in the first second the program would wait before it ends.
    t.read(quiet=1.2)
    do(t)
    out, status, same, bad = t.end()
    show(title, out)
    print(f"    exit {status}, settings as before: {same}, cursor shown again: {b'[?25h' in out}, forbidden: {bad}")


print("== keys, and news while a row is open")
t = Terminal("news=3")
show("start", t.read())
show("Down", t.press(DOWN))
show("Enter, the row opens", t.press(ENTER))
show("nothing pressed, news arrives", t.read(quiet=3))
show("Up", t.press(UP))
show("Down", t.press(DOWN))
show("Enter, the row closes", t.press(ENTER))
os.write(t.master, b"q")
out, status, same, bad = t.end()
show("q", out)
print(f"    exit {status}, settings as before: {same}, forbidden: {bad}")

print("\n== ways to end")
leave("q", lambda t: os.write(t.master, b"q"))
leave("Ctrl-C", lambda t: os.write(t.master, b"\x03"))
leave("TERM", lambda t: os.kill(t.pid, signal.SIGTERM))
leave("HUP", lambda t: os.kill(t.pid, signal.SIGHUP))
leave("KILL", lambda t: os.kill(t.pid, signal.SIGKILL))

print("\n== ended before a slow terminal has answered")
for how in ("q", "TERM"):
    t = Terminal("news=60")
    while b"\x1b[c" not in t.all:  # the last question: "what are you?"
        t.read(quiet=0.01, limit=0.05)
    time.sleep(0.1)
    os.write(t.master, b"q") if how == "q" else os.kill(t.pid, signal.SIGTERM)
    time.sleep(0.05)
    os.write(t.master, b"\x1bP>|slow 1\x1b\\\x1b[?1;2;4c")
    os.waitpid(t.pid, 0)
    # Read as a shell would, one character at a time.
    mode = termios.tcgetattr(t.slave)
    mode[3] &= ~(termios.ICANON | termios.ECHO)
    termios.tcsetattr(t.slave, termios.TCSANOW, mode)
    left = os.read(t.slave, 999) if select.select([t.slave], [], [], 0.2)[0] else b""
    print(f"{how}: left for the shell: {left}")
    os.close(t.master), os.close(t.slave)

print("\n== 200 messages in one burst")
t = Terminal("news=1", "burst=200")
t.read(quiet=2)
burst = t.read(quiet=3)
numbers = [int(n) for n in re.findall(rb"new: web-api opened /app/start/(\d+)\r\n", burst)]
print(f"{len(burst)} bytes. Printed {len(numbers)} lines, in order and complete: {numbers == list(range(1, 201))}")
print(f"frames: {burst.count(ERASE) // 2}. The live area at the end says 204: {b'204' in burst}")
show("Down, afterwards", t.press(DOWN))
os.write(t.master, b"q")
print("exit", t.end()[1:])

print("\n== a terminal that knows mode 2026")
t = Terminal("news=2")
t.press(b"\x1b[?2026;2$y")
show("news", t.read(quiet=3))
os.write(t.master, b"q")
t.end()

print("\n== NO_COLOR")
for extra in ({}, {"NO_COLOR": "1"}):
    t = Terminal("news=60", extra=extra)
    out = t.read()
    colours = re.findall(rb"\x1b\[[0-9;:]*m", out)
    print(extra, sorted(set(c.decode()[1:] for c in colours)))
    os.write(t.master, b"q")
    t.end()

print("\n== output that is not a terminal")
piped = subprocess.run([PROGRAM], stdin=subprocess.DEVNULL, capture_output=True, env={"TERM": "xterm-256color"})
print(f"exit {piped.returncode}, {len(piped.stdout)} bytes, escape characters: {piped.stdout.count(0x1b)}")
print(piped.stdout.decode(), end="")
