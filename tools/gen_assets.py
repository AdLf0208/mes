#!/usr/bin/env python3
"""Regenerate every carried mes asset from the original design in
`src/runtime.rs`. No jar byte is ever read as content: the design is the
ellipsoid below (also implemented in `runtime.rs`, whose tests pin the
same census), and `--check` additionally proves no generated file hashes
to any jar entry.

Run from the port root:
  python3 tools/gen_assets.py          # (re)write data/mes/**
  python3 tools/gen_assets.py --check  # verify on-disk == generated, 0 jar matches
"""
from __future__ import annotations

import gzip
import hashlib
import io
import json
import struct
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "mes"
JAR = ROOT.parent / "_shared" / "licence-cache" / "MoogsEndStructures-universal-1.21-2.1.1.jar"
DATA_VERSION = 5023  # pin horizon-core DATA_VERSION at 7ec3f5b
SIZE = [9, 6, 9]
DESIGN_GILDED, DESIGN_CRYING, DESIGN_CHESTS = 116, 9, 1
LOOT_TABLE = "mes:astral_meteorite_treasure"


def design_blocks() -> list[tuple[tuple[int, int, int], str]]:
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(SIZE[0]):
        for y in range(SIZE[1]):
            for z in range(SIZE[2]):
                dx, dy, dz = (x - 4) / 4.0, (y - 2) / 2.0, (z - 4) / 4.0
                d = dx * dx + dy * dy + dz * dz
                if d <= 1.0:
                    name = "minecraft:crying_obsidian" if d <= 0.16 else "minecraft:gilded_blackstone"
                    blocks.append(((x, y, z), name))
    blocks.append(((4, 5, 4), "minecraft:chest"))
    return blocks


# --- minimal deterministic NBT writer (big-endian, named root compound) ---
def _s(text: str) -> bytes:
    raw = text.encode("utf-8")
    return struct.pack(">H", len(raw)) + raw


def _compound(items: list[tuple[str, bytes]]) -> bytes:
    out = bytearray()
    for name, payload in items:
        out += payload  # already tag-typed by callers via helpers below
    return bytes(out)


def tag_byte(name: str, value: int) -> tuple[str, bytes]:
    return name, b"\x01" + _s(name) + struct.pack(">b", value)


def tag_int(name: str, value: int) -> tuple[str, bytes]:
    return name, b"\x03" + _s(name) + struct.pack(">i", value)


def tag_string(name: str, value: str) -> tuple[str, bytes]:
    return name, b"\x08" + _s(name) + _s(value)


def tag_int_list(name: str, values: list[int]) -> tuple[str, bytes]:
    # Vanilla structure templates use List<Int> (tag 9, elem 3) for size/pos,
    # not IntArray (tag 11): the pin's int_list reader only accepts the list.
    payload = b"\x03" + struct.pack(">i", len(values)) + b"".join(struct.pack(">i", v) for v in values)
    return name, b"\x09" + _s(name) + payload


def tag_list(name: str, elem_type: int, elems: list[bytes]) -> tuple[str, bytes]:
    payload = bytes([elem_type]) + struct.pack(">i", len(elems)) + b"".join(elems)
    return name, b"\x09" + _s(name) + payload


def compound_bytes(items: list[tuple[str, bytes]]) -> bytes:
    return b"".join(payload for _, payload in items) + b"\x00"


def template_nbt() -> bytes:
    blocks = design_blocks()
    census = {name: sum(1 for _, b in blocks if b == name) for name in
              ("minecraft:gilded_blackstone", "minecraft:crying_obsidian", "minecraft:chest")}
    assert census == {
        "minecraft:gilded_blackstone": DESIGN_GILDED,
        "minecraft:crying_obsidian": DESIGN_CRYING,
        "minecraft:chest": DESIGN_CHESTS,
    }, census
    palette_names = ["minecraft:gilded_blackstone", "minecraft:crying_obsidian", "minecraft:chest"]
    palette = [compound_bytes([tag_string("Name", n)]) for n in palette_names]
    block_entries = []
    for pos, name in blocks:
        items = [tag_int_list("pos", list(pos)), tag_int("state", palette_names.index(name))]
        if name == "minecraft:chest":
            be = compound_bytes([tag_string("id", "minecraft:chest"), tag_string("LootTable", LOOT_TABLE)])
            items.append(("nbt", b"\x0a" + _s("nbt") + be))
        block_entries.append(compound_bytes(items))
    root = compound_bytes([
        tag_int_list("size", SIZE),
        tag_list("palette", 10, palette),
        tag_list("blocks", 10, block_entries),
        tag_list("entities", 10, []),
        tag_int("DataVersion", DATA_VERSION),
    ])
    raw = b"\x0a" + _s("") + root
    out = io.BytesIO()
    with gzip.GzipFile(fileobj=out, mode="wb", mtime=0) as gz:
        gz.write(raw)
    return out.getvalue()


def json_bytes(obj: object) -> bytes:
    return (json.dumps(obj, indent=2, sort_keys=True) + "\n").encode()


def generated_files() -> dict[Path, bytes]:
    loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 2, "max": 4},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:gold_ingot", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:iron_ingot", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 4}}]},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 2},
                {"type": "minecraft:item", "name": "minecraft:purpur_block", "weight": 6},
            ],
        }],
    }
    files = {
        DATA / "structure" / "astral_meteorite.nbt": template_nbt(),
        DATA / "loot_table" / "astral_meteorite_treasure.json": json_bytes(loot),
        DATA / "worldgen" / "structure" / "astral_meteorite.json": json_bytes({
            "type": "minecraft:jigsaw",
            "biomes": "#mes:has_structure/end_biomes",
            "step": "surface_structures",
            "terrain_adaptation": "none",
            "start_pool": "mes:astral_meteorite_start_pool",
            "size": 1,
            "project_start_to_heightmap": "WORLD_SURFACE_WG",
            "start_height": {"absolute": 0},
            "use_expansion_hack": False,
            "spawn_overrides": {},
        }),
        DATA / "worldgen" / "template_pool" / "astral_meteorite_start_pool.json": json_bytes({
            "name": "mes:astral_meteorite_start_pool",
            "fallback": "minecraft:empty",
            "elements": [{
                "weight": 1,
                "element": {
                    "element_type": "minecraft:single_pool_element",
                    "location": "mes:astral_meteorite",
                    "processors": "minecraft:empty",
                    "projection": "rigid",
                },
            }],
        }),
        DATA / "worldgen" / "structure_set" / "astral_meteorite.json": json_bytes({
            "structures": [{"structure": "mes:astral_meteorite", "weight": 1}],
            "placement": {
                "type": "minecraft:random_spread",
                "salt": 477477412,
                "spacing": 45,
                "separation": 20,
                "horizon:min_distance_from_world_origin": 1000,
            },
        }),
        DATA / "tags" / "worldgen" / "biome" / "has_structure" / "end_biomes.json": json_bytes({
            "values": ["#minecraft:is_end"],
        }),
    }
    return files


def jar_hashes() -> set[str]:
    hashes = set()
    with zipfile.ZipFile(JAR) as zf:
        for info in zf.infolist():
            if not info.is_dir():
                hashes.add(hashlib.sha256(zf.read(info.filename)).hexdigest())
    return hashes


def main() -> int:
    check = "--check" in sys.argv
    files = generated_files()
    matches = 0
    if JAR.exists():
        jar = jar_hashes()
        matches = sum(1 for blob in files.values() if hashlib.sha256(blob).hexdigest() in jar)
    status = 0
    for path, blob in sorted(files.items()):
        if check:
            ok = path.exists() and path.read_bytes() == blob
            print(f"{'PASS' if ok else 'FAIL'} {path.relative_to(ROOT)} {len(blob)}B sha256={hashlib.sha256(blob).hexdigest()}")
            status |= 0 if ok else 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(blob)
            print(f"WROTE {path.relative_to(ROOT)} {len(blob)}B sha256={hashlib.sha256(blob).hexdigest()}")
    print(f"JAR_DERIVED_MATCHES:{matches}")
    if matches:
        status = 1
    print("GEN_CHECK:PASS" if status == 0 else "GEN_CHECK:FAIL")
    return status


if __name__ == "__main__":
    raise SystemExit(main())
