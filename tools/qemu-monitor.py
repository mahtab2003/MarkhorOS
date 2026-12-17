#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Send one QEMU human-monitor command to a unix socket, print reply.
Usage: qemu-monitor.py SOCKET "screendump /path/shot.ppm"
"""
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(5)
time.sleep(0.2)
try: s.recv(65536)
except Exception: pass
s.sendall((sys.argv[2] + "\n").encode()); time.sleep(0.5)
try: print(s.recv(65536).decode(errors="replace"))
except Exception: pass
