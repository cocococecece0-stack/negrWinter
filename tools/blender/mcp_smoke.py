#!/usr/bin/env python3
"""Exercise the actual local MCP server over newline-delimited stdio.

Run python3 tools/blender/mcp_smoke.py [--build].
Success proves protocol/tool execution in this environment, NOT registration
with an already-running hosted Codex or ChatGPT harness.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import selectors
import subprocess
import sys
import time

SERVER = Path(__file__).resolve().with_name("mcp_server.py")
MAX_RESPONSE = 512 * 1024


class Client:
    def __init__(self):
        self.proc = subprocess.Popen(
            [sys.executable, str(SERVER)],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=None,
            bufsize=0,
        )
        self.buffer = bytearray()
        self.request_id = 0

    def send(self, data):
        assert self.proc.stdin is not None
        self.proc.stdin.write(json.dumps(data, separators=(",", ":")).encode() + b"\n")
        self.proc.stdin.flush()

    def notify(self, method):
        self.send({"jsonrpc": "2.0", "method": method})

    def receive(self, timeout=20):
        assert self.proc.stdout is not None
        deadline = time.monotonic() + timeout
        with selectors.DefaultSelector() as selector:
            selector.register(self.proc.stdout, selectors.EVENT_READ)
            while True:
                index = self.buffer.find(b"\n")
                if index >= 0:
                    if index > MAX_RESPONSE:
                        raise RuntimeError("Oversized MCP response")
                    line = bytes(self.buffer[:index])
                    del self.buffer[:index + 1]
                    return json.loads(line)
                remaining = deadline - time.monotonic()
                if remaining <= 0 or not selector.select(remaining):
                    raise RuntimeError("MCP response timeout")
                chunk = os.read(self.proc.stdout.fileno(), 8192)
                if not chunk:
                    raise RuntimeError(f"MCP server exited: {self.proc.poll()}")
                self.buffer.extend(chunk)
                if len(self.buffer) > MAX_RESPONSE:
                    raise RuntimeError("Oversized MCP response")

    def call(self, method, params=None, timeout=20):
        self.request_id += 1
        message = {"jsonrpc": "2.0", "id": self.request_id, "method": method}
        if params is not None:
            message["params"] = params
        self.send(message)
        reply = self.receive(timeout)
        assert reply.get("jsonrpc") == "2.0" and reply.get("id") == self.request_id, reply
        return reply

    def close(self):
        assert self.proc.stdin is not None
        self.proc.stdin.close()
        try:
            self.proc.wait(timeout=5)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()
        if self.proc.stdout:
            self.proc.stdout.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="Run actual Blender/Godot demo via MCP")
    parser.add_argument("--protocol", choices=["2024-11-05", "2025-03-26", "2025-06-18"], default="2025-06-18")
    arguments = parser.parse_args()
    client = Client()
    try:
        init = client.call("initialize", {
            "protocolVersion": arguments.protocol,
            "capabilities": {},
            "clientInfo": {"name": "negrwinter-smoke", "version": "1.0.0"},
        })["result"]
        assert init["protocolVersion"] == arguments.protocol, init
        client.notify("notifications/initialized")
        client.notify("notifications/unknown")
        # Ping must be the next response, proving notifications were silent.
        assert client.call("ping")["result"] == {}
        tools = client.call("tools/list")["result"]["tools"]
        assert {t["name"] for t in tools} == {"blender_doctor", "blender_demo"}
        rejected = client.call("tools/call", {"name": "arbitrary_shell", "arguments": {}})
        assert rejected["error"]["code"] == -32602
        rejected = client.call("tools/call", {"name": "blender_doctor", "arguments": {"command": "not allowed"}})
        assert rejected["error"]["code"] == -32602
        doctor = client.call("tools/call", {"name": "blender_doctor", "arguments": {}}, timeout=135)["result"]
        print(doctor["content"][0]["text"])
        if doctor["isError"]:
            raise RuntimeError("MCP doctor did not succeed")
        if arguments.build:
            demo = client.call("tools/call", {"name": "blender_demo", "arguments": {}}, timeout=915)["result"]
            print(demo["content"][0]["text"])
            if demo["isError"]:
                raise RuntimeError("MCP demo did not succeed")
        print(f"MCP PASS: {arguments.protocol}; protocol, tools/list, unknown and arbitrary argument rejection, doctor"
              + (", actual demo" if arguments.build else "") + ". Hosted registration not tested.")
    finally:
        client.close()


if __name__ == "__main__":
    main()
