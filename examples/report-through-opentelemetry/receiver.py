"""A stand-in for an OpenTelemetry collector: listens where a local collector would, and
prints what arrives. Run it, then run the Blood program in another terminal.

    python3 receiver.py            listens on 127.0.0.1:4318 until stopped
    python3 receiver.py 2          stops after two requests
"""
import json
import re
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

remaining = int(sys.argv[1]) if len(sys.argv) > 1 else -1


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        global remaining
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        kind = self.headers.get("Content-Type", "")
        print(f"received {self.path}  {kind}  {len(body)} bytes")
        if "json" in kind:
            print(json.dumps(json.loads(body), indent=2))
            reply, reply_kind = b"{}", "application/json"
        else:
            # Protobuf is binary, but the text inside it is readable. Show the text parts.
            for text in re.findall(rb"[\x20-\x7e]{4,}", body):
                print("   ", text.decode())
            reply, reply_kind = b"", "application/x-protobuf"
        self.send_response(200)
        self.send_header("Content-Type", reply_kind)
        self.send_header("Content-Length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)
        sys.stdout.flush()
        remaining -= 1

    def log_message(self, *args):
        pass


server = HTTPServer(("127.0.0.1", 4318), Handler)
while remaining != 0:
    server.handle_request()
