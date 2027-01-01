"""Stands between the example and the bus, for trials.sh: between.py <mode> [process]. Listens on ./<mode>.

slow     sends every answer on one byte at a time
hold     holds the question about the scope back until there is a file named `go`
early    the same with the question before it: which address is systemd's
another  puts another process into that question, so the scope is made, but not around the child
"""
import os, re, socket, struct, sys, threading, time
mode = sys.argv[1]
here = socket.socket(socket.AF_UNIX); here.bind(mode); here.listen()
near, _ = here.accept()
far = socket.socket(socket.AF_UNIX); far.connect("/run/dbus/system_bus_socket")
def wait():
    while not os.path.exists("go"): time.sleep(0.1)
def up():
    while data := near.recv(65536):
        if b"StartTransientUnit" in data:
            if mode == "hold": wait()
            # The list of processes: its type, a gap, its length in bytes, and one number.
            if mode == "another": data = re.sub(rb"(\x02au\0+\x04\0\0\0)....", lambda m: m[1] + struct.pack("<I", int(sys.argv[2])), data, flags=re.S)
        if mode == "early" and b"GetNameOwner" in data: wait()
        far.sendall(data)
    os._exit(0)
threading.Thread(target=up).start()
while data := far.recv(1 if mode == "slow" else 65536): near.sendall(data)
