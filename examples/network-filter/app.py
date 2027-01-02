"""An ordinary app that connects to several places, for trials.sh. It knows nothing of the filter.

    app.py            every kind of connection, once
    app.py again N    the same connection every half second, N times
    app.py orphan     leaves a child behind, which connects after this one has ended
"""
import os, socket, sys, threading, time

def attempt(name, family, kind, address):
    with socket.socket(family, kind) as s:
        s.settimeout(5)
        try:
            s.connect(address)
            print(f"app: {name}: connected", flush=True)
        except OSError as why:
            print(f"app: {name}: error {why.errno}", flush=True)

TCP, UDP = socket.SOCK_STREAM, socket.SOCK_DGRAM
here = socket.create_server(("127.0.0.1", 0))      # somebody who listens, on a free port
outside = ("10.9.9.9", 443)
what = sys.argv[1] if len(sys.argv) > 1 else "all"

if what == "all":
    attempt("this machine, listening", socket.AF_INET, TCP, here.getsockname())
    attempt("this machine, nobody there", socket.AF_INET, TCP, ("127.0.0.1", 1))
    attempt("outside", socket.AF_INET, TCP, outside)
    attempt("outside, a datagram socket", socket.AF_INET, UDP, outside)
    attempt("this machine, IPv6", socket.AF_INET6, TCP, ("::1", 1))
    attempt("outside, IPv6", socket.AF_INET6, TCP, ("2001:db8::7", 443))
    attempt("outside, IPv4 in IPv6 clothes", socket.AF_INET6, TCP, ("::ffff:10.9.9.9", 443))
    attempt("a socket file that is not there", socket.AF_UNIX, TCP, "/tmp/nobody.sock")
    thread = threading.Thread(target=attempt, args=("outside, from a thread", socket.AF_INET, TCP, outside))
    thread.start(); thread.join()
    if os.fork() == 0:
        attempt("outside, from a child of the app", socket.AF_INET, TCP, outside)
        os._exit(0)
    os.wait()
elif what == "again":
    for _ in range(int(sys.argv[2])):
        attempt("this machine", socket.AF_INET, TCP, here.getsockname())
        time.sleep(0.5)
elif what == "orphan":
    if os.fork() == 0:
        time.sleep(2)
        attempt("this machine, from the one left behind", socket.AF_INET, TCP, here.getsockname())
