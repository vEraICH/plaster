# Runs the service, then the monitor inside a pretend terminal, and presses the keys a person
# would. It prints the words that reached the screen after each step.
import os, pty, sys, time, select, re, struct, fcntl, termios, subprocess
service, monitor = sys.argv[1], sys.argv[2]
for leftover in ("/tmp/plaster-sketch-rules.toml",):
    if os.path.exists(leftover): os.remove(leftover)
svc = subprocess.Popen([service], stdout=subprocess.PIPE, text=True)
time.sleep(0.5)
pid, fd = pty.fork()
if pid == 0:
    os.environ["TERM"] = "xterm-256color"
    os.execv(monitor, [monitor])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 20, 76, 0, 0))
def read(seconds):
    out = b""; end = time.time() + seconds
    while time.time() < end:
        ready, _, _ = select.select([fd], [], [], 0.1)
        if ready:
            try: out += os.read(fd, 65536)
            except OSError: break
    return out
def words(raw):
    text = re.sub(rb"\x1b\[[0-9;:?<>=]*[A-Za-z~]|\x1b[\]P_][^\x07\x1b]*(\x07|\x1b\\)|\x1b[=>]", b" ", raw)
    return sorted(set(w.strip() for w in re.findall(r"[A-Za-z>:\-][A-Za-z0-9 .:/>\-]{3,}", text.decode("utf8", "replace"))))
def step(label, keys, seconds):
    if keys: os.write(fd, keys)
    print(label); [print("   ", w) for w in words(read(seconds))]
step("1. the screen opens and fills from the service", b"", 1.2)
step("2. Enter on the first button: always allow", b"\r", 0.8)
step("3. nothing pressed; the service gains a new item", b"", 3.0)
step("4. Tab, Tab, Enter: refuse", b"\t\t\r", 0.8)
os.write(fd, b"q"); read(0.5)
_, status = os.waitpid(pid, 0); print("monitor exit status", os.waitstatus_to_exitcode(status))
print(svc.communicate(timeout=5)[0].strip())
print("--- rule file on disk"); print(open("/tmp/plaster-sketch-rules.toml").read())
