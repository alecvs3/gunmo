"""Pure-stdlib MCP (Model Context Protocol) stdio server for Godot RepoGraph.

Exposes 4 instant (<60 ms) read-only context-engineering tools to Claude Code
and any MCP-compatible coding agent via `.mcp.json`:
  - repo_map        : Hybrid EventBus + Slice-Aware Compact PPR map (4K token budget)
  - symbol_callers  : Cross-file callers, EventBus signal wiring, .tscn/.tres refs, tests
  - affected_tests  : 1-hop TDAD test directories for a set of changed files
  - resource_schema : @export schema + canonical .tres example for any Godot Resource

Zero external dependencies (Python 3.10+ stdlib only). Rebuilds its in-memory
graph automatically whenever the repo's mtime signature changes.
"""

from __future__ import annotations

import json
import os
import sys
import time

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(TOOLS_DIR)
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from godot_graph import EXCLUDE_DIRS, GodotRepoGraph  # noqa: E402

PROTOCOL_VERSION = "2024-11-05"
SERVER_INFO = {"name": "godot-graph", "version": "1.0.0"}

TOOL_DEFS = [
    {
        "name": "repo_map",
        "description": (
            "Return a budgeted Hybrid EventBus + Slice-Aware Personalized PageRank "
            "compact public-API map of gun-game-wave-thing (~88% recall in <=4K tokens). "
            "Call this FIRST when orienting on a task instead of reading whole folders."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "seeds": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "Seed file paths, class_names, or folders (e.g. ['enemies/chaser.gd', 'WeaponData']). Empty for global overview.",
                },
                "budget_tokens": {
                    "type": "integer",
                    "default": 4000,
                    "description": "Approximate token budget for the returned map (default 4000).",
                },
            },
        },
    },
    {
        "name": "symbol_callers",
        "description": (
            "Find exact definition, callers, EventBus signal emitters/listeners, "
            ".tscn scene attachments, .tres instances, and covering GUT tests for a "
            "class_name, script path, EventBus signal name, or symbol."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "query": {
                    "type": "string",
                    "description": "class_name (e.g. 'EnemyData'), script path ('weapons/bullet.gd'), or EventBus signal ('enemy_killed').",
                }
            },
            "required": ["query"],
        },
    },
    {
        "name": "affected_tests",
        "description": "Compute minimal 1-hop TDAD GUT test targets for a list of modified files.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "files": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "Repo-relative paths of files being changed.",
                }
            },
            "required": ["files"],
        },
    },
    {
        "name": "resource_schema",
        "description": (
            "Return @export fields, enums, instance count, and a canonical .tres example "
            "for any Godot Resource subclass (WeaponData, EnemyData, UpgradeData, PathNode, PetData, WaveModifier, MatchSettings)."
        ),
        "inputSchema": {
            "type": "object",
            "properties": {
                "name": {
                    "type": "string",
                    "description": "Resource class_name or script path (e.g. 'WeaponData' or 'enemies/enemy_data.gd').",
                }
            },
            "required": ["name"],
        },
    },
]


class CachedGraph:
    def __init__(self, root: str) -> None:
        self.root = root
        self._graph: GodotRepoGraph | None = None
        self._sig: tuple[int, int] = (0, 0)
        self._last_check: float = 0.0

    def _repo_sig(self) -> tuple[int, int]:
        count = 0
        max_mtime = 0
        for dp, dn, fns in os.walk(self.root):
            dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
            for f in fns:
                if f.endswith((".gd", ".tscn", ".tres")):
                    count += 1
                    try:
                        mt = os.stat(os.path.join(dp, f)).st_mtime_ns
                        if mt > max_mtime:
                            max_mtime = mt
                    except OSError:
                        pass
        return count, max_mtime

    def get(self) -> GodotRepoGraph:
        now = time.monotonic()
        if self._graph is None or (now - self._last_check) > 1.0:
            self._last_check = now
            sig = self._repo_sig()
            if self._graph is None or sig != self._sig:
                self._graph = GodotRepoGraph(self.root)
                self._sig = sig
        return self._graph


def dispatch_tool(cache: CachedGraph, name: str, arguments: dict) -> str:
    g = cache.get()
    if name == "repo_map":
        res = g.repo_map(
            seeds=arguments.get("seeds") or [],
            budget_tokens=int(arguments.get("budget_tokens", 4000)),
        )
        header = (
            f"# RepoMap ({res['files_included']}/{res['total_prod_files']} prod files, "
            f"~{res['approx_tokens']} tok, seeds={res['seeds_resolved']})\n"
        )
        return header + res["map"]
    if name == "symbol_callers":
        return json.dumps(g.symbol_callers(str(arguments.get("query", ""))), indent=2)
    if name == "affected_tests":
        return json.dumps(g.affected_tests(list(arguments.get("files") or [])), indent=2)
    if name == "resource_schema":
        return json.dumps(g.resource_schema(str(arguments.get("name", ""))), indent=2)
    raise ValueError(f"Unknown tool: {name}")


def handle_request(cache: CachedGraph, req: dict) -> dict | None:
    req_id = req.get("id")
    method = req.get("method", "")
    params = req.get("params") or {}

    # Notifications have no id and require no response
    if req_id is None and method.startswith("notifications/"):
        return None

    try:
        if method == "initialize":
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {
                    "protocolVersion": PROTOCOL_VERSION,
                    "capabilities": {"tools": {}},
                    "serverInfo": SERVER_INFO,
                },
            }
        if method == "ping":
            return {"jsonrpc": "2.0", "id": req_id, "result": {}}
        if method == "tools/list":
            return {"jsonrpc": "2.0", "id": req_id, "result": {"tools": TOOL_DEFS}}
        if method == "tools/call":
            tool_name = params.get("name", "")
            tool_args = params.get("arguments") or {}
            text = dispatch_tool(cache, tool_name, tool_args)
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "result": {"content": [{"type": "text", "text": text}], "isError": False},
            }
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "error": {"code": -32601, "message": f"Method not found: {method}"},
        }
    except Exception as exc:  # noqa: BLE001
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "result": {"content": [{"type": "text", "text": f"Error: {exc}"}], "isError": True},
        }


def main() -> int:
    cache = CachedGraph(REPO_ROOT)
    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue
        resp = handle_request(cache, req)
        if resp is not None:
            sys.stdout.write(json.dumps(resp) + "\n")
            sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main())
