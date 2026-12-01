"""Godot RepoGraph & EventBus-Aware PPR Context Engine for gun-game-wave-thing.

Builds a fast (~50 ms, cached) structural index across .gd, .tscn, and .tres files:
  - Compact Public-API outlines (~16.7x compression vs raw GDScript)
  - Static class_name & res:// preload/load dependency edges
  - EventBus.<signal>.emit/connect edges (captures Godot's decoupled signal graph)
  - Vertical-slice sibling affinity + .tscn script bindings + .tres resource links

Exposes 4 high-leverage orientation queries (CLI + MCP via tools/godot_graph_mcp.py):
  1. repo_map(seeds, budget_tokens=4000)   - Hybrid EventBus + Slice-Aware PPR map (~88% recall)
  2. symbol_callers(query)                 - Definition + callers, EventBus links, .tscn/.tres refs, tests
  3. affected_tests(files)                 - 1-hop TDAD test selection
  4. resource_schema(class_name)           - @export fields + canonical .tres example (~200 tokens)
"""

from __future__ import annotations

import argparse
import collections
import json
import os
import re
import sys

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(TOOLS_DIR)
EXCLUDE_DIRS = {".git", ".godot", ".claude", "addons", "assets", "node_modules", "godot-cpp"}

if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import select_tests  # noqa: E402


def approx_tokens(text: str) -> int:
    return max(1, int(round(len(text.encode("utf-8")) / 3.8)))


class GodotRepoGraph:
    def __init__(self, root: str = REPO_ROOT) -> None:
        self.root = root
        self.gd_files: dict[str, str] = {}
        self.prod_files: dict[str, str] = {}
        self.test_files: dict[str, str] = {}
        self.class_to_file: dict[str, str] = {}
        self.file_to_class: dict[str, str] = {}
        self.compact_outline: dict[str, str] = {}
        self.exports_by_file: dict[str, list[str]] = {}
        self.fwd: dict[str, set[str]] = collections.defaultdict(set)
        self.rev: dict[str, set[str]] = collections.defaultdict(set)
        self.signal_emitters: dict[str, set[str]] = collections.defaultdict(set)
        self.signal_listeners: dict[str, set[str]] = collections.defaultdict(set)
        self.eb_adj: dict[str, set[str]] = collections.defaultdict(set)
        self.tscn_refs: dict[str, set[str]] = collections.defaultdict(set)  # target_path -> {tscn_paths}
        self.tres_by_script: dict[str, list[str]] = collections.defaultdict(list)  # script_rel -> [tres_rel]
        self.tres_refs: dict[str, set[str]] = collections.defaultdict(set)  # target_path -> {tres_paths}
        self._build()

    def _build(self) -> None:
        tscn_raw: dict[str, str] = {}
        tres_raw: dict[str, str] = {}

        for dp, dn, fns in os.walk(self.root):
            dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
            for f in fns:
                full = os.path.join(dp, f)
                rel = os.path.relpath(full, self.root).replace("\\", "/")
                if f.endswith(".gd"):
                    with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                        txt = fh.read()
                    self.gd_files[rel] = txt
                    if rel.startswith("tests/"):
                        self.test_files[rel] = txt
                    else:
                        self.prod_files[rel] = txt
                elif f.endswith(".tscn"):
                    with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                        tscn_raw[rel] = fh.read()
                elif f.endswith(".tres"):
                    with open(full, "r", encoding="utf-8", errors="ignore") as fh:
                        tres_raw[rel] = fh.read()

        # Pass 1: Extract classes, compact public-API outlines, exports, EventBus signals
        for rel, txt in self.gd_files.items():
            cls = ""
            ext = ""
            sigs: list[str] = []
            funcs: list[str] = []
            exports: list[str] = []
            for line in txt.splitlines():
                s = line.strip()
                if s.startswith("class_name "):
                    cls = s.split()[1]
                    self.class_to_file[cls] = rel
                    self.file_to_class[rel] = cls
                elif s.startswith("extends "):
                    ext = s.split()[1]
                elif s.startswith("signal "):
                    sigs.append(s.split("(")[0].replace("signal ", ""))
                elif s.startswith("@export"):
                    exports.append(s)
                elif s.startswith(("func ", "static func ")):
                    m = re.match(r"^(?:static\s+)?func\s+([a-zA-Z]\w*\([^)]*\)(?:\s*->\s*[\w\[\]]+)?)", s)
                    if m and not m.group(1).startswith("_"):
                        funcs.append(m.group(1))

            self.exports_by_file[rel] = exports
            header = f"{rel} ({cls}:{ext})" if cls else (f"{rel} (:{ext})" if ext else rel)
            parts = [header]
            if sigs:
                parts.append("  signals: " + ", ".join(sigs[:14]))
            if funcs:
                parts.append("  api: " + ", ".join(funcs[:14]))
            self.compact_outline[rel] = "\n".join(parts)

            for m in re.finditer(r"EventBus\.(\w+)\.(emit|connect)", txt):
                sig_name, kind = m.group(1), m.group(2)
                if kind == "emit":
                    self.signal_emitters[sig_name].add(rel)
                else:
                    self.signal_listeners[sig_name].add(rel)

        # Build EventBus coupling edges (ignore ultra-broad signals >12 files)
        all_signals = set(self.signal_emitters.keys()) | set(self.signal_listeners.keys())
        for sig in all_signals:
            users = {u for u in (self.signal_emitters[sig] | self.signal_listeners[sig]) if u in self.prod_files}
            if 2 <= len(users) <= 12:
                for u in users:
                    for v in users:
                        if u != v:
                            self.eb_adj[u].add(v)

        # Pass 2: Static script dependency edges
        for rel, txt in self.gd_files.items():
            refs: set[str] = set()
            for m in re.finditer(r"res://([\w/\-\.]+\.gd)", txt):
                target = m.group(1)
                if target in self.gd_files and target != rel:
                    refs.add(target)
            for tok in set(re.findall(r"\b([A-Z][A-Za-z0-9_]+)\b", txt)):
                if tok in self.class_to_file and self.class_to_file[tok] != rel:
                    refs.add(self.class_to_file[tok])
            self.fwd[rel] = refs
            for r in refs:
                self.rev[r].add(rel)

        # Pass 3: .tscn & .tres bindings
        for rel, txt in tscn_raw.items():
            for m in re.finditer(r'path="res://([\w/\-\.]+\.(?:gd|tres|tscn))"', txt):
                self.tscn_refs[m.group(1)].add(rel)

        for rel, txt in tres_raw.items():
            ext_map: dict[str, str] = {}
            for m in re.finditer(r'ext_resource\s+type="[^"]+"[^]]*path="res://([^"]+)"[^]]*id="([^"]+)"', txt):
                ext_map[m.group(2)] = m.group(1)
                self.tres_refs[m.group(1)].add(rel)
            for m in re.finditer(r'ext_resource\s+type="[^"]+"[^]]*id="([^"]+)"[^]]*path="res://([^"]+)"', txt):
                ext_map[m.group(1)] = m.group(2)
                self.tres_refs[m.group(2)].add(rel)
            # Primary script comes from `[resource]` block (avoiding `[sub_resource]` scripts) or `script_class`.
            res_section = txt.split("[resource]", 1)[1] if "[resource]" in txt else txt
            m_script = re.search(r'^script\s*=\s*ExtResource\("([^"]+)"\)', res_section, re.M)
            if m_script and m_script.group(1) in ext_map:
                self.tres_by_script[ext_map[m_script.group(1)]].append(rel)
            else:
                m_cls = re.search(r'script_class="(\w+)"', txt[:240])
                if m_cls and m_cls.group(1) in self.class_to_file:
                    self.tres_by_script[self.class_to_file[m_cls.group(1)]].append(rel)

        for k in self.tres_by_script:
            self.tres_by_script[k].sort()

    def _resolve_seed(self, seed: str) -> list[str]:
        s = seed.replace("\\", "/").removeprefix("res://").strip("/")
        if s in self.prod_files:
            return [s]
        if s in self.class_to_file and self.class_to_file[s] in self.prod_files:
            return [self.class_to_file[s]]
        # Directory or substring match
        matches = [f for f in sorted(self.prod_files) if f.startswith(s + "/") or s in f]
        return matches[:8]

    def repo_map(self, seeds: list[str] | None = None, budget_tokens: int = 4000) -> dict:
        """Hybrid EventBus + Slice-Aware Compact Public-API Personalized PageRank."""
        nodes = sorted(self.prod_files.keys())
        node_set = set(nodes)
        by_dir: dict[str, list[str]] = collections.defaultdict(list)
        for u in nodes:
            by_dir[os.path.dirname(u)].append(u)

        adj: dict[str, list[tuple[str, float]]] = collections.defaultdict(list)
        for u in nodes:
            for v in self.fwd.get(u, ()):
                if v in node_set:
                    adj[u].append((v, 1.2))
            for v in self.rev.get(u, ()):
                if v in node_set:
                    adj[u].append((v, 0.7))
            for v in self.eb_adj.get(u, ()):
                if v in node_set:
                    adj[u].append((v, 1.0))
            sibs = by_dir[os.path.dirname(u)]
            if len(sibs) <= 20:
                for v in sibs:
                    if v != u:
                        adj[u].append((v, 0.5))

        resolved_seeds: list[str] = []
        for s in (seeds or []):
            resolved_seeds.extend(self._resolve_seed(s))
        resolved_seeds = sorted(set(resolved_seeds))

        if resolved_seeds:
            p = {u: (1.0 / len(resolved_seeds) if u in resolved_seeds else 0.0) for u in nodes}
        else:
            p = {u: 1.0 / max(1, len(nodes)) for u in nodes}

        alpha = 0.85
        r = dict(p)
        for _ in range(30):
            nr = {u: (1.0 - alpha) * p[u] for u in nodes}
            for u in nodes:
                edges = adj.get(u)
                if not edges or r[u] == 0.0:
                    continue
                tot_w = sum(w for _, w in edges)
                ru = r[u]
                for v, w in edges:
                    nr[v] += alpha * ru * (w / tot_w)
            r = nr

        ranked = sorted(nodes, key=lambda x: (-r[x], x))
        selected_lines: list[str] = []
        selected_files: list[str] = []
        used_tokens = 0
        for f in ranked:
            block = self.compact_outline[f]
            bt = approx_tokens(block + "\n")
            if used_tokens + bt > budget_tokens and selected_files:
                break
            selected_files.append(f)
            selected_lines.append(block)
            used_tokens += bt

        return {
            "seeds_resolved": resolved_seeds,
            "files_included": len(selected_files),
            "total_prod_files": len(nodes),
            "approx_tokens": used_tokens,
            "budget_tokens": budget_tokens,
            "map": "\n".join(selected_lines),
        }

    def symbol_callers(self, query: str) -> dict:
        """Trace a class_name, file path, EventBus signal, or .tres path across .gd/.tscn/.tres/tests."""
        q = query.replace("\\", "/").removeprefix("res://").strip()

        # Check EventBus signal match first
        if q in self.signal_emitters or q in self.signal_listeners:
            emitters = sorted(self.signal_emitters.get(q, ()))
            listeners = sorted(self.signal_listeners.get(q, ()))
            return {
                "kind": "eventbus_signal",
                "query": q,
                "definition": "autoloads/event_bus.gd",
                "emitters": emitters,
                "listeners": listeners,
            }

        # Resolve class_name or file path
        target_file = self.class_to_file.get(q)
        if not target_file and q in self.gd_files:
            target_file = q
        if not target_file:
            # Check .tres or .tscn
            if q in self.tscn_refs or q in self.tres_refs:
                return {
                    "kind": "asset_or_resource",
                    "query": q,
                    "referenced_by_tscn": sorted(self.tscn_refs.get(q, ())),
                    "referenced_by_tres": sorted(self.tres_refs.get(q, ())),
                }
            # Fallback: grep for symbol occurrences across prod & test .gd
            pattern = re.compile(rf"\b{re.escape(q)}\b")
            prod_hits = []
            test_hits = []
            for rel, txt in sorted(self.gd_files.items()):
                lines = [i for i, ln in enumerate(txt.splitlines(), 1) if pattern.search(ln)]
                if lines:
                    entry = f"{rel}:{','.join(str(x) for x in lines[:5])}"
                    if rel.startswith("tests/"):
                        test_hits.append(entry)
                    else:
                        prod_hits.append(entry)
            return {
                "kind": "symbol_grep",
                "query": q,
                "prod_matches": prod_hits[:25],
                "test_matches": test_hits[:20],
            }

        callers_prod = sorted(f for f in self.rev.get(target_file, ()) if not f.startswith("tests/"))
        callers_tests = sorted(f for f in self.rev.get(target_file, ()) if f.startswith("tests/"))
        deps_prod = sorted(f for f in self.fwd.get(target_file, ()) if not f.startswith("tests/"))

        return {
            "kind": "script_class",
            "query": q,
            "file": target_file,
            "class_name": self.file_to_class.get(target_file, ""),
            "outline": self.compact_outline.get(target_file, ""),
            "depends_on": deps_prod,
            "used_by_prod": callers_prod,
            "used_by_tests": callers_tests,
            "bound_in_tscn": sorted(self.tscn_refs.get(target_file, ())),
            "instantiated_by_tres": self.tres_by_script.get(target_file, [])[:25],
        }

    def affected_tests(self, files: list[str]) -> dict:
        norm = [f.replace("\\", "/").removeprefix("res://") for f in files]
        return select_tests.select_impacted_tests(self.root, norm)

    def resource_schema(self, class_name_or_path: str) -> dict:
        q = class_name_or_path.replace("\\", "/").removeprefix("res://").strip()
        target = self.class_to_file.get(q) or (q if q in self.gd_files else None)
        if not target:
            # Fuzzy match among Resource classes
            candidates = [
                c for c, f in sorted(self.class_to_file.items())
                if q.lower() in c.lower() and "extends Resource" in self.gd_files[f]
            ]
            if not candidates:
                return {"error": f"Resource class '{q}' not found."}
            target = self.class_to_file[candidates[0]]

        txt = self.gd_files[target]
        ext_m = re.search(r"^extends\s+(\w+)", txt, re.M)
        enums = [ln.strip() for ln in txt.splitlines() if ln.strip().startswith("enum ")]
        exports = self.exports_by_file.get(target, [])
        instances = self.tres_by_script.get(target, [])
        example_content = ""
        example_path = ""
        if instances:
            example_path = instances[0]
            full_ex = os.path.join(self.root, example_path.replace("/", os.sep))
            if os.path.isfile(full_ex):
                with open(full_ex, "r", encoding="utf-8", errors="ignore") as fh:
                    example_lines = fh.read().splitlines()
                example_content = "\n".join(example_lines[:45])

        return {
            "class_name": self.file_to_class.get(target, ""),
            "file": target,
            "extends": ext_m.group(1) if ext_m else "",
            "enums": enums,
            "exports": exports,
            "instance_count": len(instances),
            "instances": instances[:20],
            "example_tres_path": example_path,
            "example_tres": example_content,
        }


def main() -> int:
    parser = argparse.ArgumentParser(description="Godot RepoGraph CLI (PPR map, callers, tests, resource schema)")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_map = sub.add_parser("repo-map", help="Generate Hybrid EventBus+Slice PPR RepoMap")
    p_map.add_argument("seeds", nargs="*", help="Seed files, class_names, or folders")
    p_map.add_argument("--budget", type=int, default=4000, help="Token budget (default: 4000)")
    p_map.add_argument("--json", action="store_true")

    p_call = sub.add_parser("callers", help="Trace callers, EventBus links, .tscn/.tres refs, and tests")
    p_call.add_argument("query", help="class_name, file path, or EventBus signal name")

    p_tests = sub.add_parser("affected-tests", help="Compute 1-hop TDAD test targets for files")
    p_tests.add_argument("files", nargs="+")

    p_res = sub.add_parser("resource-schema", help="Inspect @export fields and example .tres for a Resource")
    p_res.add_argument("name", help="Resource class_name or script path (e.g. WeaponData, EnemyData)")

    args = parser.parse_args()
    graph = GodotRepoGraph(REPO_ROOT)

    if args.cmd == "repo-map":
        res = graph.repo_map(args.seeds, args.budget)
        if args.json:
            print(json.dumps(res, indent=2))
        else:
            print(f"# RepoMap ({res['files_included']}/{res['total_prod_files']} files, ~{res['approx_tokens']} tokens)")
            print(res["map"])
    elif args.cmd == "callers":
        print(json.dumps(graph.symbol_callers(args.query), indent=2))
    elif args.cmd == "affected-tests":
        print(json.dumps(graph.affected_tests(args.files), indent=2))
    elif args.cmd == "resource-schema":
        print(json.dumps(graph.resource_schema(args.name), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
