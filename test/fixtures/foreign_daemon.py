#!/usr/bin/env python3
"""Answers every request on a Unix socket with the same line. Usage: foreign_daemon.py <socket> <answer>"""

import socket
import sys

server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
server.bind(sys.argv[1])
server.listen(8)
while True:
    conn, _ = server.accept()
    with conn:
        if conn.recv(65536):
            conn.sendall(sys.argv[2].encode() + b"\n")
