import os, pty, sys, time, select, re, struct, fcntl, termios
pid, fd = pty.fork()
if pid == 0:
    os.environ["TERM"] = "xterm-256color"
    os.execv(sys.argv[1], [sys.argv[1]])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 16, 70, 0, 0))
def read(t):
    out = b""; end = time.time() + t
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try: out += os.read(fd, 65536)
            except OSError: break
    return out
def words(b):
    s = re.sub(rb"\x1b\[[0-9;:?<>=]*[A-Za-z~]|\x1b[\]P_][^\x07\x1b]*(\x07|\x1b\\)|\x1b[=>]", b" ", b)
    return sorted(set(re.findall(r"[A-Za-z>:\-][A-Za-z0-9 .:/>\-]{3,}", s.decode("utf8", "replace"))))
a = read(1.5); print("first screen:", len(a), "bytes"); print(words(a))
os.write(fd, b"\r"); b = read(1.0); print("after Enter:", len(b), "bytes"); print(words(b))
os.write(fd, b"\t\t\r"); c = read(1.0); print("after Tab Tab Enter:", len(c), "bytes"); print(words(c))
os.write(fd, b"q"); read(0.5)
_, st = os.waitpid(pid, 0); print("exit status", os.waitstatus_to_exitcode(st))
