#!/usr/bin/env python3
"""Deterministic compiler: path/data/tree_spec.json -> path/data/path_tree.tres.

Validates index stability against path/data/node_index_lock.json and emits a native
Godot 4 .tres resource with forward-reference-free SubResource ordering (undirected
neighbors and excludes are emitted on the higher-index node because PathTree
symmetrizes both automatically).

Usage:
    python tools/build_path_tree.py --write
    python tools/build_path_tree.py --check
    python tools/build_path_tree.py --update-lock
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "path" / "data" / "tree_spec.json"
LOCK_PATH = ROOT / "path" / "data" / "node_index_lock.json"
OUT_PATH = ROOT / "path" / "data" / "path_tree.tres"

MAX_NODES = 128

NODE_KINDS = {"ORIGIN": 0, "MINOR": 1, "NOTABLE": 2, "BRIDGE": 3, "CAPSTONE": 4}
UPGRADE_STATS = {
    "DAMAGE": 0,
    "FIRE_RATE": 1,
    "MAGAZINE": 2,
    "RELOAD_SPEED": 3,
    "MOVE_SPEED": 4,
    "MAX_HEALTH": 5,
    "KNOCKBACK": 6,
}
DAMAGE_TYPES = {"KINETIC": 0, "BLAST": 1, "PIERCE": 2, "ARCANE": 3}
PET_KINDS = {"ANY": 0, "HEALER": 1, "WIZARD": 2, "SOLDIER": 3}
PROC_TRIGGERS = {"ON_HIT": 0, "ON_KILL": 1, "ON_WAVE_START": 2}
PROC_ACTIONS = {
    "HEAL_SHARE": 0,
    "TEMP_BUFF_FIRE_RATE": 1,
    "TEMP_BUFF_MOVE": 2,
    "TEMP_BUFF_DAMAGE": 3,
    "BLAST_NOVA": 4,
    "GRANT_CREDITS": 5,
}

EFFECT_SCRIPTS = {
    "StatEffect": ("res://path/stat_effect.gd", "5_stat_effect"),
    "EconomyEffect": ("res://path/economy_effect.gd", "6_economy_effect"),
    "WeaponModEffect": ("res://path/effects/weapon_mod_effect.gd", "7_weapon_mod"),
    "DefenseEffect": ("res://path/effects/defense_effect.gd", "8_defense_effect"),
    "PetModEffect": ("res://path/effects/pet_mod_effect.gd", "9_pet_mod"),
    "CombatProcEffect": ("res://path/effects/combat_proc_effect.gd", "10_combat_proc"),
}


def _gd_str(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return f'"{escaped}"'


def _gd_num(value: float | int) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    text = f"{float(value):.6f}".rstrip("0").rstrip(".")
    return text if "." in text else f"{text}.0"


def _gd_string_names(items: list[str]) -> str:
    inner = ", ".join(f"&{_gd_str(item)}" for item in items)
    return f"Array[StringName]([{inner}])"


def _gd_color(raw: list[float] | str) -> str:
    if isinstance(raw, str):
        hx = raw.lstrip("#")
        r = int(hx[0:2], 16) / 255.0
        g = int(hx[2:4], 16) / 255.0
        b = int(hx[4:6], 16) / 255.0
        a = int(hx[6:8], 16) / 255.0 if len(hx) == 8 else 1.0
        return f"Color({_gd_num(r)}, {_gd_num(g)}, {_gd_num(b)}, {_gd_num(a)})"
    r, g, b = raw[0], raw[1], raw[2]
    a = raw[3] if len(raw) > 3 else 1.0
    return f"Color({_gd_num(r)}, {_gd_num(g)}, {_gd_num(b)}, {_gd_num(a)})"


def _board_pos(node: dict) -> tuple[float, float]:
    if "board_position" in node:
        pos = node["board_position"]
        return float(pos[0]), float(pos[1])
    if "polar" in node:
        rad = math.radians(float(node["polar"]["angle_deg"]))
        dist = float(node["polar"]["radius"])
        return round(math.cos(rad) * dist, 3), round(math.sin(rad) * dist, 3)
    return 0.0, 0.0


def _validate_spec(spec: dict, lock: dict[str, int]) -> tuple[list[str], dict[str, int]]:
    errors: list[str] = []
    nodes = spec.get("nodes", [])
    if len(nodes) > MAX_NODES:
        errors.append(f"Tree has {len(nodes)} nodes, exceeding MAX_NODES={MAX_NODES}.")
    id_to_idx: dict[str, int] = {}
    for i, node in enumerate(nodes):
        nid = node.get("id", "")
        if not nid:
            errors.append(f"Node at index {i} is missing non-empty 'id'.")
        elif nid in id_to_idx:
            errors.append(f"Duplicate node id '{nid}' at indices {id_to_idx[nid]} and {i}.")
        else:
            id_to_idx[nid] = i
    for locked_id, locked_idx in lock.items():
        if locked_id not in id_to_idx:
            errors.append(f"Locked node '{locked_id}' (index {locked_idx}) was removed.")
        elif id_to_idx[locked_id] != locked_idx:
            errors.append(
                f"Locked node '{locked_id}' moved from {locked_idx} to {id_to_idx[locked_id]}."
            )
    for i, node in enumerate(nodes):
        nid = node.get("id", f"#{i}")
        for field in ("neighbors", "requires", "excludes"):
            for ref in node.get(field, []):
                if ref not in id_to_idx:
                    errors.append(f"Node '{nid}' references unknown id '{ref}' in '{field}'.")
                elif ref == nid:
                    errors.append(f"Node '{nid}' references itself in '{field}'.")
                elif field == "requires" and id_to_idx[ref] > i:
                    errors.append(
                        f"Node '{nid}' (idx {i}) requires higher-index '{ref}' ({id_to_idx[ref]})."
                    )
    return errors, id_to_idx


def _enum_val(mapping: dict[str, int], raw: str | int, field: str) -> int:
    if isinstance(raw, int):
        return raw
    if raw not in mapping:
        raise ValueError(f"Unknown {field} value '{raw}'. Valid: {sorted(mapping)}")
    return mapping[raw]


def _render_effect_props(eff: dict) -> list[str]:
    etype = eff["type"]
    lines: list[str] = []
    for key, val in eff.items():
        if key == "type":
            continue
        if etype == "StatEffect" and key == "stat":
            lines.append(f"stat = {_enum_val(UPGRADE_STATS, val, 'stat')}")
        elif etype == "WeaponModEffect" and key == "damage_type_override":
            resolved = -1 if val == -1 else _enum_val(DAMAGE_TYPES, val, "damage_type_override")
            lines.append(f"damage_type_override = {resolved}")
        elif key == "pet_kind":
            lines.append(f"pet_kind = {_enum_val(PET_KINDS, val, 'pet_kind')}")
        elif etype == "CombatProcEffect" and key == "trigger":
            lines.append(f"trigger = {_enum_val(PROC_TRIGGERS, val, 'trigger')}")
        elif etype == "CombatProcEffect" and key == "action":
            lines.append(f"action = {_enum_val(PROC_ACTIONS, val, 'action')}")
        elif key == "weapon_tags":
            lines.append(f"weapon_tags = {_gd_string_names(val)}")
        else:
            lines.append(f"{key} = {_gd_num(val)}")
    return lines


def compile_tres(spec: dict, id_to_idx: dict[str, int]) -> str:
    nodes: list[dict] = spec.get("nodes", [])
    clusters: list[dict] = spec.get("clusters", [])

    # Collect symmetrized undirected pairs so each edge is emitted on max(a, b) -> min(a, b).
    neighbors_emit: list[list[int]] = [[] for _ in nodes]
    excludes_emit: list[list[int]] = [[] for _ in nodes]
    for i, node in enumerate(nodes):
        for ref in node.get("neighbors", []):
            j = id_to_idx[ref]
            hi, lo = max(i, j), min(i, j)
            if lo not in neighbors_emit[hi]:
                neighbors_emit[hi].append(lo)
        for ref in node.get("excludes", []):
            j = id_to_idx[ref]
            hi, lo = max(i, j), min(i, j)
            if lo not in excludes_emit[hi]:
                excludes_emit[hi].append(lo)
    for lst in neighbors_emit + excludes_emit:
        lst.sort()

    used_effect_types: list[str] = []
    icon_paths: list[str] = []
    for node in nodes:
        if node.get("icon") and node["icon"] not in icon_paths:
            icon_paths.append(node["icon"])
        for eff in node.get("effects", []):
            et = eff["type"]
            if et not in EFFECT_SCRIPTS:
                raise ValueError(f"Unknown PathEffect type '{et}'.")
            if et not in used_effect_types:
                used_effect_types.append(et)

    out: list[str] = ['[gd_resource type="Resource" script_class="PathTree" format=3]', ""]
    out.append('[ext_resource type="Script" path="res://path/path_tree.gd" id="1_tree"]')
    out.append('[ext_resource type="Script" path="res://path/path_node.gd" id="2_node"]')
    out.append('[ext_resource type="Script" path="res://path/path_effect.gd" id="3_effect"]')
    if clusters:
        out.append('[ext_resource type="Script" path="res://path/path_cluster.gd" id="4_cluster"]')
    for et in used_effect_types:
        path, eid = EFFECT_SCRIPTS[et]
        out.append(f'[ext_resource type="Script" path="{path}" id="{eid}"]')
    icon_ids: dict[str, str] = {}
    for idx, ipath in enumerate(icon_paths):
        eid = f"{20 + idx}_icon"
        icon_ids[ipath] = eid
        out.append(f'[ext_resource type="Texture2D" path="{ipath}" id="{eid}"]')
    out.append("")

    # 1. Clusters
    cluster_refs: list[str] = []
    for ci, cl in enumerate(clusters):
        cid = f"cluster_{ci}"
        cluster_refs.append(f'SubResource("{cid}")')
        out.append(f'[sub_resource type="Resource" id="{cid}"]')
        out.append('script = ExtResource("4_cluster")')
        out.append(f'id = &{_gd_str(cl["id"])}')
        out.append(f'display_name = {_gd_str(cl.get("display_name", cl["id"]))}')
        if cl.get("family"):
            out.append(f'family = &{_gd_str(cl["family"])}')
        if "color" in cl:
            out.append(f'color = {_gd_color(cl["color"])}')
        if "angle_deg" in cl:
            out.append(f'angle_deg = {_gd_num(float(cl["angle_deg"]))}')
        out.append("")

    # 2. Effects
    node_effect_refs: list[list[str]] = []
    for ni, node in enumerate(nodes):
        refs: list[str] = []
        for ei, eff in enumerate(node.get("effects", [])):
            sub_id = f"eff_{ni}_{ei}"
            refs.append(f'SubResource("{sub_id}")')
            _, script_id = EFFECT_SCRIPTS[eff["type"]]
            out.append(f'[sub_resource type="Resource" id="{sub_id}"]')
            out.append(f'script = ExtResource("{script_id}")')
            out.extend(_render_effect_props(eff))
            out.append("")
        node_effect_refs.append(refs)

    # 3. Nodes (in exact index order)
    node_refs: list[str] = []
    for ni, node in enumerate(nodes):
        sub_id = f"node_{ni}"
        node_refs.append(f'SubResource("{sub_id}")')
        out.append(f'[sub_resource type="Resource" id="{sub_id}"]')
        out.append('script = ExtResource("2_node")')
        out.append(f'id = &{_gd_str(node["id"])}')
        out.append(f'display_name = {_gd_str(node.get("display_name", ""))}')
        if node.get("description"):
            out.append(f'description = {_gd_str(node["description"])}')
        kind_val = _enum_val(NODE_KINDS, node.get("kind", "MINOR"), "kind")
        if kind_val != 1:
            out.append(f"kind = {kind_val}")
        if node.get("family"):
            out.append(f'family = &{_gd_str(node["family"])}')
        if node.get("cluster"):
            out.append(f'cluster = &{_gd_str(node["cluster"])}')
        if node.get("branch"):
            out.append(f'branch = {_gd_str(node["branch"])}')
        if "tier" in node and int(node["tier"]) != 1:
            out.append(f'tier = {int(node["tier"])}')
        if "ring" in node and int(node["ring"]) != 1:
            out.append(f'ring = {int(node["ring"])}')
        if "core_cost" in node and int(node["core_cost"]) != 1:
            out.append(f'core_cost = {int(node["core_cost"])}')
        if neighbors_emit[ni]:
            refs = ", ".join(f'SubResource("node_{j}")' for j in neighbors_emit[ni])
            out.append(f'neighbors = Array[ExtResource("2_node")]([{refs}])')
        req_indices = [id_to_idx[r] for r in node.get("requires", [])]
        if req_indices:
            refs = ", ".join(f'SubResource("node_{j}")' for j in req_indices)
            out.append(f'requires = Array[ExtResource("2_node")]([{refs}])')
        if excludes_emit[ni]:
            refs = ", ".join(f'SubResource("node_{j}")' for j in excludes_emit[ni])
            out.append(f'excludes = Array[ExtResource("2_node")]([{refs}])')
        if node.get("tags"):
            out.append(f'tags = {_gd_string_names(node["tags"])}')
        if node_effect_refs[ni]:
            refs = ", ".join(node_effect_refs[ni])
            out.append(f'effects = Array[ExtResource("3_effect")]([{refs}])')
        bx, by = _board_pos(node)
        if bx != 0.0 or by != 0.0:
            out.append(f"board_position = Vector2({_gd_num(bx)}, {_gd_num(by)})")
        if node.get("icon"):
            out.append(f'icon = ExtResource("{icon_ids[node["icon"]]}")')
        out.append("")

    # 4. Root PathTree resource
    out.append("[resource]")
    out.append('script = ExtResource("1_tree")')
    out.append(f'nodes = Array[ExtResource("2_node")]([{", ".join(node_refs)}])')
    if cluster_refs:
        out.append(f'clusters = Array[ExtResource("4_cluster")]([{", ".join(cluster_refs)}])')
    return "\n".join(out) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description="Compile path/data/tree_spec.json to path_tree.tres")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--write", action="store_true", help="Write compiled path_tree.tres")
    group.add_argument("--check", action="store_true", help="Verify path_tree.tres is up to date")
    group.add_argument("--update-lock", action="store_true", help="Append new IDs to lock file")
    args = parser.parse_args()

    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    lock: dict[str, int] = json.loads(LOCK_PATH.read_text(encoding="utf-8")) if LOCK_PATH.exists() else {}
    errors, id_to_idx = _validate_spec(spec, lock)
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    if args.update_lock:
        updated = dict(lock)
        for nid, idx in id_to_idx.items():
            if nid not in updated:
                updated[nid] = idx
        LOCK_PATH.write_text(json.dumps(updated, indent=2) + "\n", encoding="utf-8", newline="\n")
        print(f"Updated {LOCK_PATH.relative_to(ROOT)} ({len(updated)} locked nodes).")
        return 0

    compiled = compile_tres(spec, id_to_idx)
    if args.write:
        OUT_PATH.write_text(compiled, encoding="utf-8", newline="\n")
        print(f"Wrote {OUT_PATH.relative_to(ROOT)} ({len(id_to_idx)} nodes).")
        return 0

    current = OUT_PATH.read_text(encoding="utf-8") if OUT_PATH.exists() else ""
    if current != compiled:
        print(
            "ERROR: path/data/path_tree.tres is out of date with path/data/tree_spec.json.\n"
            "Run: python tools/build_path_tree.py --write",
            file=sys.stderr,
        )
        return 1
    print(f"OK: path_tree.tres matches tree_spec.json ({len(id_to_idx)} nodes).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
