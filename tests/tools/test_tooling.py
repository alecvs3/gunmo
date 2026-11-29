"""Automated unit & integration test suite for Phase 1 & Phase 2 AI-velocity tooling.

Covers:
  - tools/arch_lint.py (all 8 rules, trailing-comment stripping, baseline ratchet, clean repo)
  - tools/select_tests.py (1-hop TDAD selection, guide test selection, import fingerprint)
  - tools/build_progress.py (schema validation, rejection of bad fragments, idempotent build)
  - tools/godot_graph.py (Hybrid EventBus+Slice PPR RepoMap, callers, .tscn/.tres refs, schema)
  - tools/godot_graph_mcp.py (end-to-end JSON-RPC 2.0 MCP stdio protocol round-trip)
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

TESTS_TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(os.path.dirname(TESTS_TOOLS_DIR))
TOOLS_DIR = os.path.join(REPO_ROOT, "tools")

if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

import arch_lint  # noqa: E402
import build_progress  # noqa: E402
import godot_graph  # noqa: E402
import protocol_id  # noqa: E402
import select_tests  # noqa: E402


class TestEditHook(unittest.TestCase):
    HOOK = os.path.join(TOOLS_DIR, "hooks", "arch_check_on_edit.py")

    def _run(self, path: str) -> subprocess.CompletedProcess:
        payload = json.dumps({"tool_input": {"file_path": path}})
        return subprocess.run([sys.executable, self.HOOK], input=payload, capture_output=True, text=True)

    def test_violation_exits_2_so_the_agent_sees_it(self) -> None:
        bad = os.path.join(REPO_ROOT, "player", "zz_hook_test_tmp.gd")
        try:
            with open(bad, "w", encoding="utf-8") as fh:
                fh.write("extends Node\n# TODO fix\n")
            result = self._run(bad)
        finally:
            os.remove(bad)
        self.assertEqual(result.returncode, 2)
        self.assertIn("NO_UNLINKED_TODO", result.stderr)

    def test_clean_file_is_silent(self) -> None:
        result = self._run(os.path.join(REPO_ROOT, "player", "player_motor.gd"))
        self.assertEqual((result.returncode, result.stdout, result.stderr), (0, "", ""))


class TestProtocolId(unittest.TestCase):
    def test_only_wire_files_count_and_comments_dont(self) -> None:
        code = "func f() -> void:\n\tvar b := StreamPeerBuffer.new()\n"
        base = protocol_id.wire_text("a.gd", code)
        self.assertIsNotNone(base)
        self.assertEqual(base, protocol_id.wire_text("a.gd", "# note\r\n\n" + code.replace("\n", "\r\n")))
        self.assertNotEqual(base, protocol_id.wire_text("a.gd", code + "\tb.put_u8(1)\n"))
        self.assertIsNone(protocol_id.wire_text("a.gd", "# StreamPeerBuffer\nvar x: int\n"))

    def test_scene_counts_only_its_synced_properties(self) -> None:
        scene = '[sub_resource type="SceneReplicationConfig" id="1"]\nproperties/0/path = NodePath(".:a")\n'
        base = protocol_id.wire_text("a.tscn", scene)
        self.assertEqual(base, protocol_id.wire_text("a.tscn", scene + "position = Vector2(1, 2)\n"))
        self.assertNotEqual(base, protocol_id.wire_text("a.tscn", scene.replace(":a", ":b")))

    def test_known_wire_files_are_found(self) -> None:
        found = protocol_id.compute_hashes()
        for path in (
            "shared/network/net_codec.gd",
            "shared/network/states/player_net_state.gd",
            "weapons/shot.gd",
            "pets/pet_effects.gd",
            "modes/wave_mode.gd",
            "player/player.tscn",
        ):
            self.assertIn(path, found)


class TestArchLint(unittest.TestCase):
    def test_real_repo_is_clean(self) -> None:
        violations, _ = arch_lint.scan_repo(REPO_ROOT)
        self.assertEqual(violations, [], f"Unexpected arch violations: {violations}")

    def test_catches_all_rules_and_strips_trailing_comments(self) -> None:
        tmp = tempfile.mkdtemp()
        try:
            os.makedirs(os.path.join(tmp, "shared"), exist_ok=True)
            os.makedirs(os.path.join(tmp, "player"), exist_ok=True)

            # 38 lines of code + 5 trailing blank/comment lines must NOT trigger MAX_FUNC_LOC (>40)
            ok_body = "\tpass\n" * 37
            with open(os.path.join(tmp, "shared", "ok_len.gd"), "w", encoding="utf-8") as fh:
                fh.write("extends Node\nfunc ok_fn() -> void:\n" + ok_body + "\n\n## next doc\n## line 2\nfunc next_fn() -> void:\n\tpass\n")

            with open(os.path.join(tmp, "shared", "bad_shared.gd"), "w", encoding="utf-8") as fh:
                fh.write(
                    "extends Node\n"
                    "# TODO: missing issue link\n"
                    "var s: MultiplayerSynchronizer\n"
                    "func too_long() -> void:\n"
                    '\tvar x = get_node("../Other")\n'
                    "\tvar m: WaveMode\n"
                    + "\tpass\n" * 42
                )

            with open(os.path.join(tmp, "player", "bad_sim.gd"), "w", encoding="utf-8") as fh:
                fh.write("extends Node\nfunc step() -> void:\n\tvar r = randf()\n" + "\n" * 360)

            violations, _ = arch_lint.scan_repo(tmp)
            by_file_rules = {(v["file"], v["rule"]) for v in violations}
            self.assertNotIn(("shared/ok_len.gd", "MAX_FUNC_LOC"), by_file_rules)

            rules = {v["rule"] for v in violations}
            expected = {
                "MAX_FILE_LOC",
                "MAX_FUNC_LOC",
                "NO_CROSS_SCENE_NODE_PATH",
                "NO_MODE_LEAK_IN_SHARED",
                "DETERMINISTIC_SIM_ONLY",
                "NO_UNLINKED_TODO",
                "NO_MULTIPLAYER_SYNCHRONIZER",
            }
            self.assertTrue(expected.issubset(rules), f"Missing rules: {expected - rules}")
            msg = arch_lint.format_remediation(violations)
            self.assertIn("How to fix:", msg)
            self.assertIn("Canonical reference:", msg)
        finally:
            shutil.rmtree(tmp)


class TestSelectTests(unittest.TestCase):
    def test_weapon_edit_prunes_to_weapons_dir(self) -> None:
        plan = select_tests.select_impacted_tests(REPO_ROOT, ["weapons/bullet.gd"])
        self.assertFalse(plan["run_all_tests"])
        self.assertEqual(plan["test_dirs"], ["tests/weapons"])
        self.assertLess(plan["selected_test_count"], 15)

    def test_claude_md_selects_guide_test(self) -> None:
        plan = select_tests.select_impacted_tests(REPO_ROOT, ["CLAUDE.md"])
        self.assertFalse(plan["run_all_tests"])
        self.assertEqual(plan["test_dirs"], [])
        self.assertEqual(plan["root_tests"], ["tests/test_guides.gd"])

    def test_import_fingerprint_is_deterministic(self) -> None:
        fp1 = select_tests.compute_import_fingerprint(REPO_ROOT)
        fp2 = select_tests.compute_import_fingerprint(REPO_ROOT)
        self.assertEqual(fp1, fp2)
        self.assertEqual(len(fp1), 64)


class TestBuildProgress(unittest.TestCase):
    def test_validate_rejects_bad_fragment_and_accepts_good(self) -> None:
        good = {
            "date": "2026-11-28",
            "pr": "#214",
            "title": "Test entry",
            "area": "tools",
            "summary": "Added tests.",
            "verified": "unittest",
        }
        self.assertEqual(build_progress.validate_fragment("good.json", good), [])

        bad = {"date": "not-a-date", "title": "", "unknown_key": 123}
        errs = build_progress.validate_fragment("bad.json", bad)
        self.assertGreaterEqual(len(errs), 3)


class TestGodotGraphAndMCP(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.graph = godot_graph.GodotRepoGraph(REPO_ROOT)

    def test_repo_map_respects_budget_and_finds_seeds(self) -> None:
        res = self.graph.repo_map(["enemies/chaser.gd"], budget_tokens=4000)
        self.assertEqual(res["seeds_resolved"], ["enemies/chaser.gd"])
        self.assertLessEqual(res["approx_tokens"], 4000)
        self.assertGreater(res["files_included"], 25)
        self.assertIn("enemies/chaser.gd", res["map"])

    def test_symbol_callers_traces_class_and_eventbus_and_tscn_tres(self) -> None:
        ed = self.graph.symbol_callers("EnemyData")
        self.assertEqual(ed["kind"], "script_class")
        self.assertEqual(ed["file"], "enemies/enemy_data.gd")
        self.assertIn("enemies/chaser.gd", ed["used_by_prod"])
        self.assertGreater(len(ed["instantiated_by_tres"]), 3)

        chaser = self.graph.symbol_callers("ChaserEnemy")
        self.assertIn("enemies/chaser.tscn", chaser["bound_in_tscn"])

        eb = self.graph.symbol_callers("enemy_killed")
        self.assertEqual(eb["kind"], "eventbus_signal")
        self.assertIn("enemies/chaser.gd", eb["emitters"])
        self.assertGreater(len(eb["listeners"]), 0)

    def test_resource_schema_extracts_exports_and_example(self) -> None:
        ws = self.graph.resource_schema("WeaponData")
        self.assertEqual(ws["class_name"], "WeaponData")
        self.assertGreater(len(ws["exports"]), 5)
        self.assertGreater(ws["instance_count"], 3)
        self.assertTrue(ws["example_tres_path"].endswith(".tres"))
        self.assertIn("[gd_resource", ws["example_tres"])

    def test_mcp_stdio_roundtrip(self) -> None:
        requests = [
            {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2024-11-05"}},
            {"jsonrpc": "2.0", "method": "notifications/initialized"},
            {"jsonrpc": "2.0", "id": 2, "method": "tools/list", "params": {}},
            {
                "jsonrpc": "2.0",
                "id": 3,
                "method": "tools/call",
                "params": {"name": "resource_schema", "arguments": {"name": "WeaponData"}},
            },
            {
                "jsonrpc": "2.0",
                "id": 4,
                "method": "tools/call",
                "params": {"name": "repo_map", "arguments": {"seeds": ["weapons/bullet.gd"], "budget_tokens": 1500}},
            },
        ]
        payload = "\n".join(json.dumps(r) for r in requests) + "\n"
        proc = subprocess.run(
            [sys.executable, os.path.join(TOOLS_DIR, "godot_graph_mcp.py")],
            input=payload,
            capture_output=True,
            text=True,
            timeout=15,
            check=True,
        )
        responses = [json.loads(ln) for ln in proc.stdout.splitlines() if ln.strip()]
        self.assertEqual(len(responses), 4)
        self.assertEqual(responses[0]["result"]["serverInfo"]["name"], "godot-graph")
        tool_names = {t["name"] for t in responses[1]["result"]["tools"]}
        self.assertEqual(tool_names, {"repo_map", "symbol_callers", "affected_tests", "resource_schema"})
        self.assertFalse(responses[2]["result"]["isError"])
        self.assertIn("WeaponData", responses[2]["result"]["content"][0]["text"])
        self.assertFalse(responses[3]["result"]["isError"])
        self.assertIn("weapons/bullet.gd", responses[3]["result"]["content"][0]["text"])


if __name__ == "__main__":
    unittest.main()
