#!/usr/bin/env python3
"""Minimal, dependency-free, local stdio MCP bridge for negrWinter's Blender tools.

This supports the connection-scoped MCP protocol revisions listed below, not
the newer sessionless discovery protocol. It never accepts shell arguments,
Python snippets, paths, or arbitrary commands from clients. Only an already
trusted repository's fixed cloud.sh entry points may be executed.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import selectors
import signal
import subprocess
import sys
import time

SUPPORTED = ("2024-11-05", "2025-03-26", "2025-06-18")
MAX_REQUEST = 64 * 1024
MAX_OUTPUT = 24 * 1024
ROOT = Path(__file__).resolve().parents[2]
WRAPPER = ROOT / "tools" / "blender" / "cloud.sh"

COMMANDS = {
    "blender_doctor": ("doctor", 120, "Inspect the pinned Blender installation, host resources, and tool readiness; may prepare local cache directories.", False),
    "blender_demo": ("smoke", 900, "Run the fixed Blender-to-Godot demo pipeline in this trusted checkout. It can create local build artifacts.", False),
}


class RPCError(Exception):
    def __init__(self, code: int, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


def tool_list():
    return [
        {
            "name": name,
            "description": description,
            "inputSchema": {
                "type": "object",
                "properties": {},
                "additionalProperties": False,
            },
            "annotations": {
                "readOnlyHint": read_only,
                "destructiveHint": False,
                "openWorldHint": name == "blender_demo",
            },
        }
        for name, (_, _, description, read_only) in COMMANDS.items()
    ]


def call_tool(name: str):
    action, timeout, _, _ = COMMANDS[name]
    try:
        # Refuse symlink redirects out of the authorized repository, even if
        # the path happens to have the expected filename.
        if not WRAPPER.is_file() or WRAPPER.resolve() != WRAPPER:
            raise RuntimeError("Missing or redirected tools/blender/cloud.sh")
        with subprocess.Popen(
            ["bash", str(WRAPPER), action],
            cwd=ROOT,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            start_new_session=True,
            bufsize=0,
        ) as proc:
            tail = bytearray()
            bytes_seen = 0
            deadline = time.monotonic() + timeout
            timed_out = False
            try:
                assert proc.stdout is not None
                with selectors.DefaultSelector() as selector:
                    selector.register(proc.stdout, selectors.EVENT_READ)
                    while selector.get_map():
                        remaining = deadline - time.monotonic()
                        if remaining <= 0:
                            timed_out = True
                            break
                        events = selector.select(remaining)
                        if not events:
                            timed_out = True
                            break
                        for key, _ in events:
                            chunk = os.read(key.fd, 8192)
                            if not chunk:
                                selector.unregister(key.fileobj)
                                continue
                            bytes_seen += len(chunk)
                            tail.extend(chunk)
                            if len(tail) > MAX_OUTPUT:
                                del tail[:-MAX_OUTPUT]
                        if time.monotonic() >= deadline:
                            timed_out = True
                            break
                if not timed_out:
                    try:
                        proc.wait(timeout=max(0.0, deadline - time.monotonic()))
                    except subprocess.TimeoutExpired:
                        timed_out = True
            finally:
                # The subprocess can spawn Blender, Godot, and other children.
                # Kill its dedicated process group when it exceeds the timeout.
                # This is not an arbitrary kill action from the caller.
                if timed_out or proc.poll() is None:
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                    proc.wait()
            prefix = ""
            if bytes_seen > len(tail):
                prefix = f"[Earlier output omitted: {bytes_seen-len(tail)} bytes]\n"
            output = tail.decode("utf-8", errors="replace")
            if timed_out:
                status = f"Timed out after {timeout}s."
            else:
                status = f"Exit status: {proc.returncode}."
            failed = timed_out or proc.returncode != 0
            return {"isError": failed, "content": [{"type": "text", "text": f"{status}\n{prefix}{output}"}]}
    except (OSError, RuntimeError) as exc:
        return {"isError": True, "content": [{"type": "text", "text": f"Unable to run fixed Blender tool: {exc}"}]}


def send(obj):
    # Nothing except protocol messages is written to stdout.
    sys.stdout.write(json.dumps(obj, ensure_ascii=True, separators=(",", ":")) + "\n")
    sys.stdout.flush()


def error(request_id, code, message):
    send({"jsonrpc": "2.0", "id": request_id, "error": {"code": code, "message": message}})


def dispatch(method, params, state):
    if method == "initialize":
        if state != "new":
            raise RPCError(-32600, "Already initialized")
        version = params.get("protocolVersion")
        if not isinstance(version, str):
            raise RPCError(-32602, "Missing protocolVersion")
        if not isinstance(params.get("capabilities"), dict) or not isinstance(params.get("clientInfo"), dict):
            raise RPCError(-32602, "Invalid initialize parameters")
        chosen = version if version in SUPPORTED else SUPPORTED[-1]
        return {
            "protocolVersion": chosen,
            "serverInfo": {"name": "negrwinter-blender", "version": "1.0.0"},
            "capabilities": {"tools": {"listChanged": False}},
            "instructions": "Trusted repository only. Use doctor to check readiness, then the fixed demo to verify Blender and Godot. For custom assets use normal CLI/bpy scripts in the sandbox.",
        }, "initializing"
    if method == "ping":
        return {}, state
    if state != "ready":
        raise RPCError(-32002, "MCP initialization is not complete")
    if method == "tools/list":
        if set(params) - {"cursor", "_meta"} or params.get("cursor") not in (None, ""):
            raise RPCError(-32602, "Unexpected cursor or parameters")
        return {"tools": tool_list()}, state
    if method == "tools/call":
        if set(params) - {"name", "arguments", "_meta"}:
            raise RPCError(-32602, "Unexpected tool-call parameters")
        name = params.get("name")
        if not isinstance(name, str) or name not in COMMANDS:
            raise RPCError(-32602, "Unknown tool")
        args = params.get("arguments", {})
        if not isinstance(args, dict) or args:
            raise RPCError(-32602, "This fixed tool accepts no arguments")
        return call_tool(name), state
    raise RPCError(-32601, "Method not found")


def serve():
    state = "new"
    while True:
        line = sys.stdin.buffer.readline(MAX_REQUEST + 1)
        if not line:
            return
        if len(line) > MAX_REQUEST:
            # Consume the remainder of the oversized frame, without keeping it.
            while line and not line.endswith(b"\n"):
                line = sys.stdin.buffer.readline(MAX_REQUEST + 1)
            error(None, -32700, "Request exceeds size limit")
            continue
        try:
            request = json.loads(line)
        except (ValueError, UnicodeError, RecursionError):
            error(None, -32700, "Parse error")
            continue
        if not isinstance(request, dict) or request.get("jsonrpc") != "2.0" or not isinstance(request.get("method"), str):
            error(None, -32600, "Invalid Request")
            continue
        if "id" not in request:
            # Notifications MUST NOT receive responses (even unknown ones).
            if request["method"] == "notifications/initialized" and state == "initializing":
                state = "ready"
            continue
        request_id = request["id"]
        if isinstance(request_id, bool) or not isinstance(request_id, (str, int)):
            error(None, -32600, "Invalid request ID")
            continue
        params = request.get("params", {})
        if not isinstance(params, dict):
            error(request_id, -32602, "Parameters must be an object")
            continue
        try:
            result, state = dispatch(request["method"], params, state)
        except RPCError as exc:
            error(request_id, exc.code, exc.message)
        except Exception as exc:
            print(f"Internal bridge error: {type(exc).__name__}", file=sys.stderr)
            error(request_id, -32603, "Internal error")
        else:
            send({"jsonrpc": "2.0", "id": request_id, "result": result})


if __name__ == "__main__":
    try:
        serve()
    except BrokenPipeError:
        pass
