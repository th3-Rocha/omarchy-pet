#!/usr/bin/python3 -I
"""The MCP server Claude Code asks before it changes anything: approve.py SOCKET.

It passes each request to talk.py over the socket; the pet shows it with Allow and
Deny buttons, and only a click there allows it. No answer means no.
"""
import json
import socket
import sys

TOOL = {"name": "approve", "description": "Asks the user, on screen, before a tool runs.",
        "inputSchema": {"type": "object", "properties": {"tool_name": {"type": "string"}, "input": {"type": "object"}},
                        "required": ["tool_name", "input"]}}


def decide(tool, value):
    try:
        with socket.socket(socket.AF_UNIX) as line:
            line.connect(sys.argv[1])
            line.sendall(json.dumps({"tool": tool, "input": value}).encode() + b"\n")
            answer = line.makefile().readline().strip()
            if answer == "yes":
                return {"behavior": "allow", "updatedInput": value}
            if answer == "long":
                return {"behavior": "deny", "message": "Too long for the user to read on screen. Split it into shorter steps."}
    except OSError:
        pass
    return {"behavior": "deny", "message": "The user did not allow this. Do not try another way around it."}


for text in sys.stdin:
    try:
        message = json.loads(text)
    except ValueError:
        continue
    method, params = message.get("method"), message.get("params") or {}
    if "id" not in message:
        continue
    reply = {"jsonrpc": "2.0", "id": message["id"]}
    if method == "initialize":
        reply["result"] = {"protocolVersion": params.get("protocolVersion", "2025-06-18"), "capabilities": {"tools": {}},
                           "serverInfo": {"name": "pet", "version": "1"}}
    elif method == "tools/list":
        reply["result"] = {"tools": [TOOL]}
    elif method == "tools/call":
        asked = params.get("arguments") or {}
        answer = decide(str(asked.get("tool_name", "")), asked.get("input") or {})
        reply["result"] = {"content": [{"type": "text", "text": json.dumps(answer)}]}
    elif method == "ping":
        reply["result"] = {}
    else:
        reply["error"] = {"code": -32601, "message": "unknown method"}
    print(json.dumps(reply), flush=True)
