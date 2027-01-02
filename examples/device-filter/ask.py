#!/usr/bin/python3 -I
"""Asks the kernel, from inside a cgroup, what may be done with a lot of devices. One answer a line.

    ask.py <cgroup folder>

No device is ever opened, because opening some of them does something. `access` asks the same question
as `open`, and the kernel asks the filter for both. The files for the devices are made first, and only
then does this process move into the cgroup.
Run it in the throwaway machine of docs/lab.md."""
import os, socket, stat, sys, tempfile

if socket.gethostname() != "throwaway-vm": sys.exit("only in the throwaway machine")

# Every major number of ordinary devices with a few minor ones, and the largest there can be.
MAJOR = [*range(300), 511, 512, 4094, 4095]
MINOR = [*range(12), 63, 64, 128, 199, 200, 201, 228, 229, 230, 255, 256, 1048575]
KINDS = {"b": stat.S_IFBLK, "c": stat.S_IFCHR}
WANTED = {"r": os.R_OK, "w": os.W_OK, "rw": os.R_OK | os.W_OK}

def may_make(path, kind, device):
    try: os.mknod(path, kind | 0o600, device)
    except PermissionError: return False
    os.unlink(path)
    return True

with tempfile.TemporaryDirectory(dir="/dev/shm") as folder:
    devices = [(name, kind, major, minor) for name, kind in KINDS.items() for major in MAJOR for minor in MINOR]
    for name, kind, major, minor in devices:
        os.mknod(f"{folder}/{name}{major}:{minor}", kind | 0o600, os.makedev(major, minor))
    with open(sys.argv[1] + "/cgroup.procs", "w") as members: members.write("0")
    for name, kind, major, minor in devices:
        path = f"{folder}/{name}{major}:{minor}"
        for word, mode in WANTED.items():
            print(name, f"{major}:{minor}", word, "yes" if os.access(path, mode) else "no")
        # Making character device 0:0 is a mark for layered file systems. The kernel asks no filter about it.
        print(name, f"{major}:{minor}", "m", "yes" if may_make(folder + "/new", kind, os.makedev(major, minor)) else "no")
