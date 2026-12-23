"""Run a Lua file in the open Mudlet profile, through Mudlet's own MCP server, and print what it printed.

    timeout 30 python -B tools/mudlet_lua.py <file.lua> [profile]

For a session with no `mcp__mudlet__lua` tool. The rules are those of the skill `ask-the-game`: read, or send only commands
that ask. The port and the token come from ~/.config/mudlet/mcp-server.json; the token is never printed.
Exit 0 = the Lua ran, 1 = it failed, 2 = Mudlet cannot be reached, or its answer cannot be read.
"""
import json
import os
import sys
import urllib.error
import urllib.request

VERSION = "2026-07-28"  # the only protocol Mudlet 5.1.2 speaks
CONFIG = "~/.config/mudlet/mcp-server.json"


def request(config, code, profile=None):
    args = {"code": code}
    if profile:
        args["profile"] = profile
    meta = {"io.modelcontextprotocol/protocolVersion": VERSION, "io.modelcontextprotocol/clientCapabilities": {},
            "io.modelcontextprotocol/clientInfo": {"name": "claude-code", "version": "1"}}
    body = {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "lua", "arguments": args, "_meta": meta}}
    head = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream",
            "Authorization": "Bearer " + config["token"], "MCP-Protocol-Version": VERSION,
            "Mcp-Method": "tools/call", "Mcp-Name": "lua"}
    return urllib.request.Request("http://127.0.0.1:%d/mcp" % config["port"], json.dumps(body).encode(), head)


def answer(raw):
    """The server's answer (plain JSON or one event) as (text, failed)."""
    for line in raw.splitlines():
        if line.startswith("data:"):
            raw = line[5:]
    got = json.loads(raw)
    if "error" in got:
        return str(got["error"].get("message")), True
    result = got["result"]
    return "\n".join(c.get("text", "") for c in result.get("content", [])), bool(result.get("isError"))


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")  # a game line can hold any character
    code = open(argv[0], encoding="utf-8").read()
    try:
        config = json.load(open(os.path.expanduser(CONFIG), encoding="utf-8"))
        # Never through a proxy: the request holds the token.
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open(request(config, code, *argv[1:2]), timeout=20) as r:
            text, failed = answer(r.read().decode("utf-8", "replace"))
    except urllib.error.HTTPError as e:
        print("Mudlet refused the request: HTTP %d" % e.code)
        return 2
    except (OSError, KeyError, ValueError, TypeError) as e:
        print("Cannot reach Mudlet (%s). Is it open, and is Settings, AI assistant access (MCP), on?" % type(e).__name__)
        return 2
    print(text)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
