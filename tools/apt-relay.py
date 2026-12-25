#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sandbox-only apt download relay, opt-in via MARKHOR_APT_RELAY=1.

Some sandboxes route egress through a proxy that curl/Python can use
but APT's own HTTP client cannot ("Reading from proxy failed -
select (115)"). This tiny localhost server fetches
https://deb.debian.org/<path> with urllib (which honours the proxy
environment) and streams it to apt in the chroot. APT still verifies
Debian's GPG signatures and package hashes end to end, so the relay
cannot smuggle anything in. The shipped image points at
deb.debian.org directly; the relay exists only during the build.
"""
import subprocess
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

UPSTREAM = "https://deb.debian.org"


class Relay(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *args):
        pass

    def _fetch(self, body=True):
        # curl, not urllib: the egress proxy truncates urllib reads
        # (IncompleteRead) on larger index files; curl retries cleanly.
        url = UPSTREAM + self.path
        for attempt in range(5):
            try:
                r = subprocess.run(
                    ["curl", "-fsSL", "--retry", "3", "-A",
                     "markhor-os-build-relay", url],
                    capture_output=True, timeout=300)
                if r.returncode == 0:
                    data = r.stdout if body else b""
                    self.send_response(200)
                    self.send_header("Content-Type", "application/octet-stream")
                    self.send_header("Content-Length",
                                     str(len(data) if body else len(r.stdout)))
                    self.end_headers()
                    if body:
                        self.wfile.write(data)
                    return
                if r.returncode == 22:  # HTTP error, e.g. 404
                    self.send_response(404)
                    self.send_header("Content-Length", "0")
                    self.end_headers()
                    return
                print(f"relay try {attempt}: {url}: curl rc={r.returncode}",
                      file=sys.stderr)
            except Exception as e:
                print(f"relay try {attempt}: {url}: {e}", file=sys.stderr)
        try:
            self.send_response(502); self.send_header("Content-Length", "0"); self.end_headers()
        except Exception:
            pass

    def do_GET(self):
        self._fetch(True)

    def do_HEAD(self):
        self._fetch(False)


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 3142
    ThreadingHTTPServer(("127.0.0.1", port), Relay).serve_forever()
