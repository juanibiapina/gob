#!/usr/bin/env python3
"""Runs `gob tui` in a terminal of its own and plays a script on it.
Usage: tui.py <gob> <step>... where a step is wait:TEXT (until TEXT is on the screen), key:TEXT or hangup.
Prints everything the TUI wrote to the terminal."""

import fcntl
import os
import pty
import select
import signal
import struct
import sys
import termios
import time

pid, fd = pty.fork()
if pid == 0:
    os.environ["TERM"] = "xterm-256color"
    os.execv(sys.argv[1], [sys.argv[1], "tui"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 120, 0, 0))
os.kill(pid, signal.SIGWINCH)

seen = b""


def read_for(seconds, wanted=None):
    global seen
    start = len(seen)
    deadline = time.time() + seconds
    while time.time() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.05)
        if ready:
            try:
                chunk = os.read(fd, 65536)
            except OSError:
                return False
            if not chunk:
                return False
            seen += chunk
        if wanted and wanted in seen[max(0, start - 20000):]:
            return True
    return wanted is None


for step in sys.argv[2:]:
    kind, _, value = step.partition(":")
    if kind == "wait":
        if not read_for(10, value.encode()):
            sys.stdout.buffer.write(seen)
            sys.exit(f"never saw {value!r}")
        seen = b""
    elif kind == "key":
        os.write(fd, value.encode())
    elif kind == "hangup":
        os.close(fd)
        os.waitpid(pid, 0)
        sys.exit(0)

read_for(10)
_, status = os.waitpid(pid, 0)
sys.stdout.buffer.write(seen)
sys.exit(os.waitstatus_to_exitcode(status))
