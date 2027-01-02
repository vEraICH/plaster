# Runs the service and the monitors, and does to them what goes wrong in real life: kill, stop,
# start twice, leave in the middle of a word. Prints what the monitors showed, and the times.
#
#   python3 drive.py <service program> <monitor program>
#
# Needs no root. Everything is in a temporary folder of its own, and every process it stops is one
# it started. It ends with status 1 if anything was not as expected.
import json, os, re, shutil, signal, socket, subprocess, sys, tempfile, threading, time

SERVICE, MONITOR = (os.path.abspath(p) for p in sys.argv[1:3])
FOLDER = tempfile.mkdtemp(prefix="lose-and-find-")
SOCKET = os.path.join(FOLDER, "plaster.sock")
started, wrong = [], []

# The monitor asks by itself after 3 quiet seconds. So news that takes longer than this did not come
# by notice, and the notice is broken. Short enough for that, and long enough for a busy machine.
BY_NOTICE = 1.5


class Program:
    """A program, with every line it printed and the moment it was printed."""

    def __init__(self, *command):
        self.lines = []
        self.p = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, bufsize=1)
        started.append(self)
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.p.stdout:
            self.lines.append((time.monotonic(), line.rstrip("\n")))

    def type(self, text):
        self.p.stdin.write(text + "\n")
        self.p.stdin.flush()

    def signal(self, which):
        self.p.send_signal(which)

    def kill(self):
        self.p.kill()
        self.p.wait()

    def wait_for(self, words, since, seconds=8):
        """The first line after `since` that has these words in it: (seconds it took, line)."""
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            for at, line in list(self.lines):
                if at >= since and (line == "LIVE" if words == "LIVE" else words in line):
                    return at - since, line
            time.sleep(0.002)
        return None, None

    def status(self, name):
        with open(f"/proc/{self.p.pid}/status") as f:
            return int(re.search(rf"^{name}:\s+(\d+)", f.read(), re.M)[1])

    def processor_ms(self):
        with open(f"/proc/{self.p.pid}/stat") as f:
            words = f.read().rsplit(")", 1)[1].split()
        return (int(words[11]) + int(words[12])) * 1000 // os.sysconf("SC_CLK_TCK")

    def picture(self):
        """The last whole picture a monitor printed."""
        text = "\n".join(line for _, line in self.lines)
        return [p for p in text.split("\n\n") if p.strip()][-1].strip("\n")


def service(run):
    s = Program(SERVICE, FOLDER, run)
    s.wait_for("ready", 0)
    return s


def monitor():
    return Program(MONITOR, FOLDER)


def title(text):
    print(f"\n== {text}")


def show(name, program):
    print(f"   {name} shows:")
    for line in program.picture().split("\n"):
        print("      " + re.sub(r"\d{4}-\d\d-\d\dT\S+", "<time>", line))


def expect(what, holds):
    print(f"   {'yes' if holds else 'NO '} {what}")
    if not holds:
        wrong.append(what)


def seen(what, program, words, since, seconds=8):
    took, _ = program.wait_for(words, since, seconds)
    expect(f"{what}" + (f": after {took * 1000:.1f} ms" if took is not None else ""), took is not None)


now = time.monotonic


def quiet_client():
    c = socket.socket(socket.AF_UNIX)
    c.connect(SOCKET)
    return c


def trials():
    title("1. Two monitors at once")
    s = service("web-1")
    a, b = monitor(), monitor()
    a.wait_for("LIVE", 0)
    b.wait_for("LIVE", 0)
    # Three, one after the other: a service could send its first notice and then no more.
    for number, name in enumerate(("config", "index", "cache"), 1):
        t = now()
        s.type(f"open /app/{name}")
        seen(f"A is told of item {number}", a, f"{number} web-api open /app/{name}", t, BY_NOTICE)
        seen("B too", b, f"{number} web-api open /app/{name}", t, BY_NOTICE)

    title("2. A is stopped (STOP) while 3000 things happen")
    a.signal(signal.SIGSTOP)
    before = s.status("VmRSS")
    t = now()
    for i in range(4, 3004):
        s.type(f"open /app/file-{i}")
    seen("B, which is not stopped, shows the last one", b, "3003 web-api open /app/file-3003", t)
    print(f"   the service's memory: {before} kB before, {s.status('VmRSS')} kB after")
    t = now()
    a.signal(signal.SIGCONT)
    seen("A goes on, and catches up", a, "3003 web-api open /app/file-3003", t)
    expect("A names what it missed", "MISSED 4 to 2003" in a.picture())
    show("A", a)

    title("3. Monitors that behave badly")
    c = quiet_client()
    c.sendall(b'{"jsonrpc":"2.0","id":1,"met')
    c.close()
    print("   one left in the middle of a question")
    question = b'{"jsonrpc":"2.0","id":1,"method":"record.read","params":{"after":0}}\n'
    c = quiet_client()
    c.sendall(question * 50)
    time.sleep(0.2)
    c.close()
    print("   one left with replies it never read")
    greedy = quiet_client()
    greedy.setblocking(False)
    before, sent = s.status("VmRSS"), 0
    end = now() + 2
    while now() < end:
        try:
            sent += greedy.send(question * 100)
        except BlockingIOError:
            time.sleep(0.01)
    print(f"   one asks and never reads. It got {sent // len(question)} questions into the socket, then no more")
    print(f"   the service's memory: {before} kB before, {s.status('VmRSS')} kB after")
    expect("the service's memory grew by less than 2 MB", s.status("VmRSS") - before < 2048)
    t = now()
    s.type("connect 203.0.113.40:443")
    seen("A is still told of what is new", a, "3004 web-api connect", t, BY_NOTICE)
    seen("B too", b, "3004 web-api connect", t, BY_NOTICE)
    greedy.close()
    time.sleep(0.2)
    crowd = [quiet_client() for _ in range(14)]
    late = monitor()
    seen("with 16 connected, one more has to wait, and says so", late, "does not reply", now())
    work = s.processor_ms()
    time.sleep(1)
    expect("the service does not run in circles meanwhile", s.processor_ms() - work <= 100)
    t = now()
    crowd.pop().close()
    seen("one leaves: the one that waited is live", late, "LIVE", t)
    late.kill()
    for one in crowd:
        one.close()

    title("4. The service is killed (KILL)")
    t = now()
    s.kill()
    seen("A says it is not live", a, "NOT LIVE", t)
    seen("B too", b, "NOT LIVE", t)
    expect("the socket file is still there", os.path.exists(SOCKET))
    seen("A says why", a, "ended without tidying up", t)
    show("A", a)
    expect("every old row is marked", a.picture().count("\n? ") == 5)
    time.sleep(3)
    # How often it slept is the kernel's count. Each wait is cut into pieces by Blood, so this is
    # more than the number of tries: at 2 seconds a wait, 5 tries.
    work, waits = a.processor_ms(), a.status("voluntary_ctxt_switches")
    time.sleep(10)
    print(f"   in 10 seconds alone, A used {a.processor_ms() - work} ms of processor time, "
          f"and slept {a.status('voluntary_ctxt_switches') - waits} times")
    expect("that is no busy loop", a.processor_ms() - work <= 20 and a.status("voluntary_ctxt_switches") - waits <= 40)

    title("5. It starts again, with the same record")
    t = now()
    s = service("web-1")
    took_a, _ = a.wait_for("3005 web-api not-watched", t)
    took_b, _ = b.wait_for("3005 web-api not-watched", t)
    expect(f"both are live again: A after {took_a and round(took_a * 1000)} ms, B after {took_b and round(took_b * 1000)} ms",
           None not in (took_a, took_b) and a.picture().startswith("LIVE"))
    expect("nothing came twice, and nothing more is missing",
           a.picture().count("3004 web-api") == 1 and a.picture().count("MISSED") == 1)
    show("A", a)
    t = now()
    s.kill()
    a.wait_for("NOT LIVE", t)
    t = now()
    s = service("web-1")
    seen("killed and started at once: A is live again", a, "3006 web-api not-watched", t)

    title("6. It is killed, and another run takes its place")
    a.signal(signal.SIGSTOP)
    t = now()
    s.type("open /the/very/last")
    b.wait_for("3007 web-api open /the/very/last", t)
    s.kill()
    a.signal(signal.SIGCONT)
    a.wait_for("NOT LIVE", t)
    expect("one last thing happened in the first run, and A never read it", "read up to 3006" in a.picture())
    with open(os.path.join(FOLDER, "web-2.record"), "w") as f:
        os.fchmod(f.fileno(), 0o600)
        for i in range(1, 3011):     # already further than web-1 was: the numbers alone look fine
            f.write(json.dumps({"number": i, "container": "web-api", "action": "exec", "target": f"/bin/other-{i}"}) + "\n")
        f.write('{"number":3011,"container":"web-a')     # cut short, as a kill can do
    t = now()
    s = service("web-2")
    seen("A shows the other run", a, "run 'web-2', read up to 3011", t)
    expect("nothing of the first run is left on the screen", "not-watched" in a.picture() and "connect" not in a.picture())
    expect("A says that the end of the first run may be unread", "ANOTHER RUN BEGAN. 'web-1' was read up to 3006" in a.picture())
    expect("the line that was cut short did no harm", "3011 web-api not-watched" in a.picture())
    show("A", a)

    title("7. The service is started twice")
    t = now()
    second = Program(SERVICE, FOLDER, "web-3")
    seen("the second one refuses", second, "another service is already running here", t)
    expect("with status 1", second.p.wait(5) == 1)
    t = now()
    s.type("open /still/the/first")
    seen("the first one is not disturbed", a, "/still/the/first", t, BY_NOTICE)

    title("8. The service is stuck (STOP), and not dead")
    t = now()
    s.signal(signal.SIGSTOP)
    c = monitor()
    seen("a monitor that starts now says so", c, "does not reply", t)
    seen("A, which was live, says so too", a, "does not reply", t)
    show("A", a)
    queue = []
    try:
        while len(queue) < 100:
            queue.append(socket.socket(socket.AF_UNIX))
            queue[-1].setblocking(False)
            queue[-1].connect(SOCKET)
    except BlockingIOError:
        pass
    print(f"   {len(queue) - 1} more could connect, and then the queue at the door was full")
    d = monitor()
    time.sleep(3)
    show("a monitor that cannot even connect", d)
    expect("neither new monitor claimed to be live", not any(line == "LIVE" for _, line in c.lines + d.lines))
    t = now()
    s.signal(signal.SIGCONT)
    seen("the service goes on: the one that could not connect is live", d, "LIVE", t)
    for one in queue:
        one.close()
    d.kill()
    seen("so is the other new one", c, "LIVE", t)
    expect("A is live", a.wait_for("run 'web-2'", t)[0] is not None and a.picture().startswith("LIVE"))
    c.kill()

    title("9. The service ends in good order")
    t = now()
    s.type("end")
    seen("A says that plaster is not running", a, "NOT LIVE. plaster is not running here", t)
    expect("the service ended with status 0", s.p.wait(5) == 0)

    title("10. A service that dies in the middle of a reply")
    b.kill()
    door = socket.socket(socket.AF_UNIX)
    door.bind(SOCKET)
    door.listen()
    conn, _ = door.accept()
    asked = conn.recv(4096)
    print("   A asked:", asked.decode().strip())
    t = now()
    conn.sendall(b'{"jsonrpc":"2.0","id":1,"result":{"run":"web-2","newest":9999,"items":[{"number":9999,"contai')
    time.sleep(0.2)
    conn.close()
    seen("A says it is not live", a, "NOT LIVE. plaster went away", t)
    conn, _ = door.accept()
    expect("and asks the same question again", conn.recv(4096) == asked)
    expect("nothing of the half reply is shown", "9999" not in a.picture())
    conn.close()
    door.close()

    title("11. A lock file that other users may read")
    os.chmod(os.path.join(FOLDER, "plaster.lock"), 0o644)
    t = now()
    refused = Program(SERVICE, FOLDER, "web-4")
    seen("the service refuses it", refused, "other users may use this file", t)
    expect("with status 1", refused.p.wait(5) == 1)

    title("12. What the lock prevents: two services that only remove the old socket file")
    path = os.path.join(FOLDER, "no-lock.sock")
    doors = []
    for _ in range(2):
        if os.path.exists(path):
            os.remove(path)
        doors.append(socket.socket(socket.AF_UNIX))
        doors[-1].bind(path)
        doors[-1].listen()
        doors[-1].settimeout(0.5)
    visitor = socket.socket(socket.AF_UNIX)
    visitor.connect(path)
    def reached(door):
        try:
            door.accept()
            return True
        except TimeoutError:
            return False
    expect("the first still runs, and nobody can reach it", [reached(d) for d in doors] == [False, True])


try:
    trials()
finally:
    for program in started:
        if program.p.poll() is None:
            program.kill()
    shutil.rmtree(FOLDER)
print(f"\n{'Everything was as expected.' if not wrong else 'NOT as expected: ' + '; '.join(wrong)}")
sys.exit(1 if wrong else 0)
