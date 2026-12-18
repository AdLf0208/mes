#!/usr/bin/env python3
"""Regenerate every carried mes asset from the original designs in
`src/runtime.rs`. No jar byte is ever read as content: the designs are
the ellipsoid and the square-layer spikes below (also implemented in
`runtime.rs`, whose tests pin the same censuses), and `--check`
additionally proves no generated file hashes to any jar entry.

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
SPIKES_SIZE = [13, 10, 13]
DESIGN_PURPUR, DESIGN_PILLAR, DESIGN_SPIKES_CHESTS = 192, 6, 1
SPIKES_LOOT_TABLE = "mes:enderpin_spikes_treasure"
SPIRE_SIZE = [7, 18, 7]
DESIGN_ESB, DESIGN_RODS, DESIGN_SPIRE_CHESTS = 221, 4, 1
SPIRE_LOOT_TABLE = "mes:ender_spire_treasure"
RUINED_SIZE = [5, 4, 7]
DESIGN_SANDSTONE, DESIGN_RP_PILLAR = 9, 5
DESIGN_SLAB, DESIGN_STAIRS, DESIGN_SAND = 3, 2, 3
RUINED_ARCHAEOLOGY = "mes:ruined_pillar_archaeology"
SKOG_SIZE = [10, 8, 10]
DESIGN_SKOG_ESB, DESIGN_SKOG_PURPUR = 49, 24
DESIGN_SKOG_PILLAR, DESIGN_SKOG_BUDDING = 8, 2
DESIGN_SKOG_AMETHYST, DESIGN_SKOG_CANDLE = 4, 4
DESIGN_SKOG_CHESTS = 1
SKOG_LOOT_TABLE = "mes:enderskog_treasure"
HIDEAWAY_SIZE = [9, 8, 9]
DESIGN_H_ESB, DESIGN_H_PILLAR, DESIGN_H_BIRCH = 25, 12, 31
DESIGN_H_PANE, DESIGN_H_SLAB, DESIGN_H_PURPUR = 3, 25, 10
DESIGN_H_CARPET, DESIGN_H_COBWEB = 2, 2
DESIGN_H_CHESTS, DESIGN_H_RODS = 1, 1
HIDEAWAY_LOOT_TABLE = "mes:astral_hideaway_treasure"
BLOOM_SIZE = [9, 12, 10]
DESIGN_BLOOM_ESB, DESIGN_BLOOM_PURPUR = 56, 8
DESIGN_BLOOM_PILLAR, DESIGN_BLOOM_LANTERN = 21, 1
DESIGN_BLOOM_CANDLE, DESIGN_BLOOM_AMETHYST = 4, 1
DESIGN_BLOOM_BUDDING, DESIGN_BLOOM_RODS = 4, 2
DESIGN_BLOOM_CHESTS = 1
BLOOM_LOOT_TABLE = "mes:enderbloom_grove_treasure"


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


def spikes_blocks() -> list[tuple[tuple[int, int, int], str]]:
    blocks: list[tuple[tuple[int, int, int], str]] = []

    def spike(cx: int, cz: int, half_widths: list[int]) -> None:
        for y, half in enumerate(half_widths):
            name = "minecraft:purpur_pillar" if half == 0 else "minecraft:purpur_block"
            for x in range(cx - half, cx + half + 1):
                for z in range(cz - half, cz + half + 1):
                    blocks.append(((x, y, z), name))

    spike(6, 6, [2, 2, 2, 1, 1, 1, 1, 0, 0])
    spike(2, 10, [1, 1, 1, 1, 0, 0])
    spike(10, 2, [1, 1, 1, 1, 1, 0, 0])
    blocks.append(((6, 9, 6), "minecraft:chest"))
    return blocks


def spire_blocks() -> list[tuple[tuple[int, int, int], str]]:
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(7):
        for z in range(7):
            blocks.append(((x, 0, z), "minecraft:end_stone_bricks"))
    for y in range(1, 16):
        half = max(3 - y // 4, 0)
        for x in range(3 - half, 3 + half + 1):
            for z in range(3 - half, 3 + half + 1):
                edge = half == 0 or x in (3 - half, 3 + half) or z in (3 - half, 3 + half)
                if edge:
                    blocks.append(((x, y, z), "minecraft:end_stone_bricks"))
    for x, z in ((1, 1), (1, 5), (5, 1), (5, 5)):
        blocks.append(((x, 16, z), "minecraft:end_rod"))
    blocks.append(((3, 16, 3), "minecraft:chest"))
    return blocks


def ruined_pillar_blocks() -> list[tuple[tuple[int, int, int], str]]:
    # Mirrors src/runtime.rs ruined_pillar_blocks: original design, not the jar's.
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(1, 4):
        for z in range(2, 5):
            blocks.append(((x, 0, z), "minecraft:smooth_sandstone"))
    for y in range(1, 4):
        blocks.append(((2, y, 3), "minecraft:purpur_pillar"))
    blocks.append(((2, 1, 5), "minecraft:purpur_pillar"))
    blocks.append(((2, 2, 5), "minecraft:purpur_pillar"))
    for x, z in ((1, 2), (3, 2), (1, 4)):
        blocks.append(((x, 1, z), "minecraft:purpur_slab"))
    blocks.append(((3, 1, 4), "minecraft:purpur_stairs"))
    blocks.append(((3, 2, 4), "minecraft:purpur_stairs"))
    for x, z in ((1, 5), (3, 5), (2, 6)):
        blocks.append(((x, 1, z), "minecraft:suspicious_sand"))
    return blocks


def enderskog_blocks() -> list[tuple[tuple[int, int, int], str]]:
    # Mirrors src/runtime.rs enderskog_blocks: original design, not the jar's.
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(2, 9):
        for z in range(2, 9):
            blocks.append(((x, 0, z), "minecraft:end_stone_bricks"))
    for y in range(1, 5):
        blocks.append(((5, y, 5), "minecraft:purpur_pillar"))
    for x, z in ((4, 5), (6, 5), (5, 4), (5, 6)):
        blocks.append(((x, 4, z), "minecraft:purpur_block"))
    for x in range(4, 7):
        for z in range(4, 7):
            blocks.append(((x, 5, z), "minecraft:purpur_block"))
    blocks.append(((5, 6, 5), "minecraft:purpur_block"))
    for cx, cz in ((2, 2), (8, 8)):
        for y in range(1, 3):
            blocks.append(((cx, y, cz), "minecraft:purpur_pillar"))
        blocks.append(((cx, 3, cz), "minecraft:purpur_block"))
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            blocks.append(((cx + dx, 3, cz + dz), "minecraft:purpur_block"))
    for x, z in ((3, 5), (7, 5)):
        blocks.append(((x, 1, z), "minecraft:budding_amethyst"))
    for x, z in ((4, 4), (6, 4), (4, 6), (6, 6)):
        blocks.append(((x, 1, z), "minecraft:amethyst_block"))
    for x, z in ((2, 8), (8, 2), (4, 2), (6, 8)):
        blocks.append(((x, 1, z), "minecraft:magenta_candle"))
    blocks.append(((5, 1, 2), "minecraft:chest"))
    return blocks


def astral_hideaway_blocks() -> list[tuple[tuple[int, int, int], str]]:
    # Mirrors src/runtime.rs astral_hideaway_blocks: original design, not the jar's.
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(2, 7):
        for z in range(2, 7):
            blocks.append(((x, 0, z), "minecraft:end_stone_bricks"))
    for x, z in ((2, 2), (6, 2), (2, 6), (6, 6)):
        for y in range(1, 4):
            blocks.append(((x, y, z), "minecraft:purpur_pillar"))
    wall = []
    for x in range(3, 6):
        wall.append((x, 2))
        wall.append((x, 6))
    for z in range(3, 6):
        wall.append((2, z))
        wall.append((6, z))
    for y in range(1, 4):
        for x, z in wall:
            if (x, z) == (4, 6) and y <= 2:
                continue  # doorway
            pane = y == 2 and (x, z) in ((4, 2), (2, 4), (6, 4))
            name = "minecraft:purple_stained_glass_pane" if pane else "minecraft:birch_planks"
            blocks.append(((x, y, z), name))
    for x in range(2, 7):
        for z in range(2, 7):
            blocks.append(((x, 4, z), "minecraft:purpur_slab"))
    for x in range(3, 6):
        for z in range(3, 6):
            blocks.append(((x, 5, z), "minecraft:purpur_block"))
    blocks.append(((4, 6, 4), "minecraft:purpur_block"))
    blocks.append(((5, 1, 5), "minecraft:chest"))
    blocks.append(((4, 1, 4), "minecraft:brown_carpet"))
    blocks.append(((5, 1, 4), "minecraft:brown_carpet"))
    blocks.append(((3, 3, 5), "minecraft:cobweb"))
    blocks.append(((5, 3, 3), "minecraft:cobweb"))
    blocks.append(((4, 3, 4), "minecraft:end_rod"))
    return blocks


def enderbloom_grove_blocks() -> list[tuple[tuple[int, int, int], str]]:
    # Mirrors src/runtime.rs enderbloom_grove_blocks: original design, not the jar's.
    blocks: list[tuple[tuple[int, int, int], str]] = []
    for x in range(1, 8):
        for z in range(1, 9):
            blocks.append(((x, 0, z), "minecraft:end_stone_bricks"))
    for y in range(1, 7):
        blocks.append(((4, y, 4), "minecraft:purpur_pillar"))
    for x in range(3, 6):
        for z in range(3, 6):
            if (x, z) != (4, 4):
                blocks.append(((x, 7, z), "minecraft:purpur_block"))
    blocks.append(((4, 7, 4), "minecraft:sea_lantern"))
    for x, z in ((4, 8), (4, 3), (3, 4), (5, 4)):
        blocks.append(((x, 8, z), "minecraft:magenta_candle"))
    blocks.append(((4, 9, 4), "minecraft:amethyst_block"))
    blocks.append(((4, 10, 4), "minecraft:end_rod"))
    for cx, cz, height in ((2, 2, 3), (6, 2, 4), (2, 7, 3), (6, 7, 5)):
        for y in range(1, height + 1):
            blocks.append(((cx, y, cz), "minecraft:purpur_pillar"))
        blocks.append(((cx, height + 1, cz), "minecraft:budding_amethyst"))
    blocks.append(((2, 5, 2), "minecraft:end_rod"))
    blocks.append(((4, 1, 7), "minecraft:chest"))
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


def template_nbt(blocks: list[tuple[tuple[int, int, int], str]], size: list[int],
                 palette_names: list[str], expected: dict[str, int], loot_table: str,
                 block_entities: dict[str, tuple[str, str]] | None = None) -> bytes:
    census = {name: sum(1 for _, b in blocks if b == name) for name in palette_names}
    assert census == expected, census
    palette = [compound_bytes([tag_string("Name", n)]) for n in palette_names]
    block_entries = []
    for pos, name in blocks:
        items = [tag_int_list("pos", list(pos)), tag_int("state", palette_names.index(name))]
        if name == "minecraft:chest":
            be = compound_bytes([tag_string("id", "minecraft:chest"), tag_string("LootTable", loot_table)])
            items.append(("nbt", b"\x0a" + _s("nbt") + be))
        elif block_entities and name in block_entities:
            be_id, be_table = block_entities[name]
            be = compound_bytes([tag_string("id", be_id), tag_string("LootTable", be_table)])
            items.append(("nbt", b"\x0a" + _s("nbt") + be))
        block_entries.append(compound_bytes(items))
    root = compound_bytes([
        tag_int_list("size", size),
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
    spikes_loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 2, "max": 3},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 2}}]},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:gold_ingot", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:purpur_block", "weight": 6,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 2}}]},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 2},
            ],
        }],
    }
    spire_loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 3, "max": 5},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 4},
                {"type": "minecraft:item", "name": "minecraft:gold_ingot", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 4}}]},
            ],
        }],
    }
    # Upstream's archaeology table is typed minecraft:chest; ours is typed
    # minecraft:archaeology (the brushable-block table kind) with our own entries.
    ruined_loot = {
        "type": "minecraft:archaeology",
        "pools": [{
            "rolls": 1,
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:end_stone", "weight": 35},
                {"type": "minecraft:item", "name": "minecraft:popped_chorus_fruit", "weight": 30},
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 30},
                {"type": "minecraft:item", "name": "minecraft:purpur_block", "weight": 25},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 20},
                {"type": "minecraft:item", "name": "minecraft:bone", "weight": 15},
            ],
        }],
    }

    skog_loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 2, "max": 4},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:amethyst_shard", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 2, "max": 5}}]},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 3},
                {"type": "minecraft:item", "name": "minecraft:purpur_block", "weight": 6,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 2}}]},
            ],
        }],
    }

    hideaway_loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 2, "max": 4},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 2}}]},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:gold_ingot", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:iron_ingot", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 4}}]},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 2},
                {"type": "minecraft:item", "name": "minecraft:birch_planks", "weight": 6,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 2, "max": 4}}]},
            ],
        }],
    }

    bloom_loot = {
        "type": "minecraft:chest",
        "pools": [{
            "rolls": {"type": "minecraft:uniform", "min": 2, "max": 4},
            "entries": [
                {"type": "minecraft:item", "name": "minecraft:chorus_fruit", "weight": 10,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 3}}]},
                {"type": "minecraft:item", "name": "minecraft:ender_pearl", "weight": 10},
                {"type": "minecraft:item", "name": "minecraft:amethyst_shard", "weight": 8,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 2, "max": 5}}]},
                {"type": "minecraft:item", "name": "minecraft:sea_lantern", "weight": 6,
                 "functions": [{"type": "minecraft:set_count", "count": {"type": "minecraft:uniform", "min": 1, "max": 2}}]},
                {"type": "minecraft:item", "name": "minecraft:diamond", "weight": 3},
            ],
        }],
    }

    def structure_json(start_pool: str) -> bytes:
        return json_bytes({
            "type": "minecraft:jigsaw",
            "biomes": "#mes:has_structure/end_biomes",
            "step": "surface_structures",
            "terrain_adaptation": "none",
            "start_pool": start_pool,
            "size": 1,
            "project_start_to_heightmap": "WORLD_SURFACE_WG",
            "start_height": {"absolute": 0},
            "use_expansion_hack": False,
            "spawn_overrides": {},
        })

    def pool_json(pool_id: str, location: str) -> bytes:
        return json_bytes({
            "name": pool_id,
            "fallback": "minecraft:empty",
            "elements": [{
                "weight": 1,
                "element": {
                    "element_type": "minecraft:single_pool_element",
                    "location": location,
                    "processors": "minecraft:empty",
                    "projection": "rigid",
                },
            }],
        })

    def set_json(structure_id: str, salt: int, spacing: int, separation: int) -> bytes:
        return json_bytes({
            "structures": [{"structure": structure_id, "weight": 1}],
            "placement": {
                "type": "minecraft:random_spread",
                "salt": salt,
                "spacing": spacing,
                "separation": separation,
                "horizon:min_distance_from_world_origin": 1000,
            },
        })

    files = {
        DATA / "structure" / "astral_meteorite.nbt": template_nbt(
            design_blocks(), SIZE,
            ["minecraft:gilded_blackstone", "minecraft:crying_obsidian", "minecraft:chest"],
            {"minecraft:gilded_blackstone": DESIGN_GILDED,
             "minecraft:crying_obsidian": DESIGN_CRYING,
             "minecraft:chest": DESIGN_CHESTS},
            LOOT_TABLE),
        DATA / "structure" / "enderpin_spikes.nbt": template_nbt(
            spikes_blocks(), SPIKES_SIZE,
            ["minecraft:purpur_block", "minecraft:purpur_pillar", "minecraft:chest"],
            {"minecraft:purpur_block": DESIGN_PURPUR,
             "minecraft:purpur_pillar": DESIGN_PILLAR,
             "minecraft:chest": DESIGN_SPIKES_CHESTS},
            SPIKES_LOOT_TABLE),
        DATA / "structure" / "ender_spire.nbt": template_nbt(
            spire_blocks(), SPIRE_SIZE,
            ["minecraft:end_stone_bricks", "minecraft:end_rod", "minecraft:chest"],
            {"minecraft:end_stone_bricks": DESIGN_ESB,
             "minecraft:end_rod": DESIGN_RODS,
             "minecraft:chest": DESIGN_SPIRE_CHESTS},
            SPIRE_LOOT_TABLE),
        DATA / "loot_table" / "astral_meteorite_treasure.json": json_bytes(loot),
        DATA / "loot_table" / "enderpin_spikes_treasure.json": json_bytes(spikes_loot),
        DATA / "loot_table" / "ender_spire_treasure.json": json_bytes(spire_loot),
        DATA / "structure" / "ruined_pillar.nbt": template_nbt(
            ruined_pillar_blocks(), RUINED_SIZE,
            ["minecraft:smooth_sandstone", "minecraft:purpur_pillar",
             "minecraft:purpur_slab", "minecraft:purpur_stairs",
             "minecraft:suspicious_sand"],
            {"minecraft:smooth_sandstone": DESIGN_SANDSTONE,
             "minecraft:purpur_pillar": DESIGN_RP_PILLAR,
             "minecraft:purpur_slab": DESIGN_SLAB,
             "minecraft:purpur_stairs": DESIGN_STAIRS,
             "minecraft:suspicious_sand": DESIGN_SAND},
            RUINED_ARCHAEOLOGY,
            block_entities={"minecraft:suspicious_sand":
                            ("minecraft:brushable_block", RUINED_ARCHAEOLOGY)}),
        DATA / "loot_table" / "ruined_pillar_archaeology.json": json_bytes(ruined_loot),
        DATA / "worldgen" / "structure" / "astral_meteorite.json":
            structure_json("mes:astral_meteorite_start_pool"),
        DATA / "worldgen" / "structure" / "enderpin_spikes.json":
            structure_json("mes:enderpin_spikes_start_pool"),
        DATA / "worldgen" / "structure" / "ender_spire.json":
            structure_json("mes:ender_spire_start_pool"),
        DATA / "worldgen" / "template_pool" / "astral_meteorite_start_pool.json":
            pool_json("mes:astral_meteorite_start_pool", "mes:astral_meteorite"),
        DATA / "worldgen" / "template_pool" / "enderpin_spikes_start_pool.json":
            pool_json("mes:enderpin_spikes_start_pool", "mes:enderpin_spikes"),
        DATA / "worldgen" / "template_pool" / "ender_spire_start_pool.json":
            pool_json("mes:ender_spire_start_pool", "mes:ender_spire"),
        DATA / "worldgen" / "structure_set" / "astral_meteorite.json":
            set_json("mes:astral_meteorite", 477477412, 45, 20),
        DATA / "worldgen" / "structure_set" / "enderpin_spikes.json":
            set_json("mes:enderpin_spikes", 133287874, 31, 8),
        DATA / "worldgen" / "structure_set" / "ender_spire.json":
            set_json("mes:ender_spire", 132545875, 46, 38),
        DATA / "worldgen" / "structure" / "ruined_pillar.json":
            structure_json("mes:ruined_pillar_start_pool"),
        DATA / "worldgen" / "template_pool" / "ruined_pillar_start_pool.json":
            pool_json("mes:ruined_pillar_start_pool", "mes:ruined_pillar"),
        DATA / "worldgen" / "structure_set" / "ruined_pillar.json":
            set_json("mes:ruined_pillar", 322652548, 12, 7),
        DATA / "structure" / "enderskog.nbt": template_nbt(
            enderskog_blocks(), SKOG_SIZE,
            ["minecraft:end_stone_bricks", "minecraft:purpur_block",
             "minecraft:purpur_pillar", "minecraft:budding_amethyst",
             "minecraft:amethyst_block", "minecraft:magenta_candle",
             "minecraft:chest"],
            {"minecraft:end_stone_bricks": DESIGN_SKOG_ESB,
             "minecraft:purpur_block": DESIGN_SKOG_PURPUR,
             "minecraft:purpur_pillar": DESIGN_SKOG_PILLAR,
             "minecraft:budding_amethyst": DESIGN_SKOG_BUDDING,
             "minecraft:amethyst_block": DESIGN_SKOG_AMETHYST,
             "minecraft:magenta_candle": DESIGN_SKOG_CANDLE,
             "minecraft:chest": DESIGN_SKOG_CHESTS},
            SKOG_LOOT_TABLE),
        DATA / "loot_table" / "enderskog_treasure.json": json_bytes(skog_loot),
        DATA / "worldgen" / "structure" / "enderskog.json":
            structure_json("mes:enderskog_start_pool"),
        DATA / "worldgen" / "template_pool" / "enderskog_start_pool.json":
            pool_json("mes:enderskog_start_pool", "mes:enderskog"),
        DATA / "worldgen" / "structure_set" / "enderskog.json":
            set_json("mes:enderskog", 525248754, 52, 22),
        DATA / "structure" / "astral_hideaway.nbt": template_nbt(
            astral_hideaway_blocks(), HIDEAWAY_SIZE,
            ["minecraft:end_stone_bricks", "minecraft:purpur_pillar",
             "minecraft:birch_planks", "minecraft:purple_stained_glass_pane",
             "minecraft:purpur_slab", "minecraft:purpur_block",
             "minecraft:brown_carpet", "minecraft:cobweb",
             "minecraft:chest", "minecraft:end_rod"],
            {"minecraft:end_stone_bricks": DESIGN_H_ESB,
             "minecraft:purpur_pillar": DESIGN_H_PILLAR,
             "minecraft:birch_planks": DESIGN_H_BIRCH,
             "minecraft:purple_stained_glass_pane": DESIGN_H_PANE,
             "minecraft:purpur_slab": DESIGN_H_SLAB,
             "minecraft:purpur_block": DESIGN_H_PURPUR,
             "minecraft:brown_carpet": DESIGN_H_CARPET,
             "minecraft:cobweb": DESIGN_H_COBWEB,
             "minecraft:chest": DESIGN_H_CHESTS,
             "minecraft:end_rod": DESIGN_H_RODS},
            HIDEAWAY_LOOT_TABLE),
        DATA / "loot_table" / "astral_hideaway_treasure.json": json_bytes(hideaway_loot),
        DATA / "worldgen" / "structure" / "astral_hideaway.json":
            structure_json("mes:astral_hideaway_start_pool"),
        DATA / "worldgen" / "template_pool" / "astral_hideaway_start_pool.json":
            pool_json("mes:astral_hideaway_start_pool", "mes:astral_hideaway"),
        DATA / "worldgen" / "structure_set" / "astral_hideaway.json":
            set_json("mes:astral_hideaway", 136568741, 40, 18),
        DATA / "structure" / "enderbloom_grove.nbt": template_nbt(
            enderbloom_grove_blocks(), BLOOM_SIZE,
            ["minecraft:end_stone_bricks", "minecraft:purpur_block",
             "minecraft:purpur_pillar", "minecraft:sea_lantern",
             "minecraft:magenta_candle", "minecraft:amethyst_block",
             "minecraft:budding_amethyst", "minecraft:end_rod",
             "minecraft:chest"],
            {"minecraft:end_stone_bricks": DESIGN_BLOOM_ESB,
             "minecraft:purpur_block": DESIGN_BLOOM_PURPUR,
             "minecraft:purpur_pillar": DESIGN_BLOOM_PILLAR,
             "minecraft:sea_lantern": DESIGN_BLOOM_LANTERN,
             "minecraft:magenta_candle": DESIGN_BLOOM_CANDLE,
             "minecraft:amethyst_block": DESIGN_BLOOM_AMETHYST,
             "minecraft:budding_amethyst": DESIGN_BLOOM_BUDDING,
             "minecraft:end_rod": DESIGN_BLOOM_RODS,
             "minecraft:chest": DESIGN_BLOOM_CHESTS},
            BLOOM_LOOT_TABLE),
        DATA / "loot_table" / "enderbloom_grove_treasure.json": json_bytes(bloom_loot),
        DATA / "worldgen" / "structure" / "enderbloom_grove.json":
            structure_json("mes:enderbloom_grove_start_pool"),
        DATA / "worldgen" / "template_pool" / "enderbloom_grove_start_pool.json":
            pool_json("mes:enderbloom_grove_start_pool", "mes:enderbloom_grove"),
        DATA / "worldgen" / "structure_set" / "enderbloom_grove.json":
            set_json("mes:enderbloom_grove", 965235487, 36, 12),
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
