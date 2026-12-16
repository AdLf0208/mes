# mes — Moog's End Structures for Horizon (regenerated first slice)

First slice at pin `7ec3f5b`: **one original, procedurally regenerated**
End structure (`mes:astral_meteorite`) as 26.3 worldgen data, proven in
game on the licensed no-repo local fallback leg (Tier G skipped — no
author repo, see below). This supersedes the pin-`11cd443` local-only
carry (slices 1–3, 2026-12-10/11), which shipped jar NBT bytes verbatim;
under the assets-ARR hard gate that route is refused, so the carried
data was removed and regenerated from scratch.

| | |
|---|---|
| mod | MoogsEndStructures 2.1.1 (FinnDog, Phantax), jar `MoogsEndStructures-universal-1.21-2.1.1.jar`, 2,285,901 B, sha256 `00726445a0b2aaa9ab61ac5fa8a165280a45a0e22f1d67898d0b4934614729d5` (Modrinth `r4PuRGfV`, 1.21.1 NeoForge file) |
| class · tier | `content` · `data` (ledger), approach: **carry-over shape, regenerated content** (`modpacks.md` Worldgen carry-over route; no behaviour code in slice 1) |
| licence | jar `license = 'GNU Lesser General Public License v3.0'`; gate verdict **assets-ARR only, code LGPL-3.0-only** (below) |
| pin | Horizon `7ec3f5b46c2cd06bff377e8080bffef3e7edff19` + mixins `e59da9094f0c2fdda6c627fe9eff22dec6a906f0`, game 26.3, `api = "0.2"`, version `0.1.0` |
| kind | **native-mod from 0.1.0** (crate carries the design tests; slice 1 needs no hook behaviour) |
| package | `mes.hmod` (see Verification for size/sha256 of the final bytes) |

Skills: superpowers/using-superpowers, writing-plans, test-driven-development, verification-before-completion, brainstorming; BeautifulRust/rust-best-practices

## Gate (run first, before any scaffold/build)

Evidence: `ports/_shared/evidence/mes-first-7ec3f5b/gate.log`.

- `python3 var/autopilot/licence-gate.py mes` → exit **0**:
  `mes: assets-ARR only, code=LGPL-3.0-only -> dispatchable; regenerate every asset (0 bytes from the jar), never carry art`
- `python3 var/autopilot/dispatch-gate.py mes` → exit **0**: assets-ARR
  (code LGPL-3.0-only); registry: `not on main: a first publication`.
- `python3 ports/tools/precheck-mod.py mes` → exit **0** DISPATCHABLE
  (`licence=LGPL rank=1`, `class=content tier=data`). Note: it says the
  port directory exists (the superseded pin-`11cd443` carry); this slice
  replaces its data with regenerated assets rather than scaffolding anew.
- Registry re-check (`gh api .../contents/mods/mes.toml`, legacy-token
  prefix per campaign ruling): **404 Not Found** — `mes` is not on
  upstream main. Sibling `mvs` (ours, ported-partial) was not touched;
  its registry read hit a secondary rate limit (403) on the first probe
  and was not retried in a loop.
- Author repo: `gh repo view AdLf0208/mes` → `Could not resolve to a
  Repository`; `ports/tools/gh-slice.sh prepare mes --dry-run` →
  `ERROR: no author repo resolves for mes ... record 'Tier G skipped
  (no-repo)'`, exit 1. **Tier G skipped (no-repo)**; no repo was created.
  The e2e therefore ran as the licensed local fallback leg stated in
  the brief (shared pin game + ctl), honestly labelled in the harness.
- Merge-state check: `mes` has no registry entry on main (404 above),
  so there is no merged/open PR state to append to; nothing was
  published, PR'd or commented.

## Jar inventory (measured from the jar in licence-cache)

289 entries, **0 Java classes**, 0 mixins, 0 placed/configured features:

| family | jar count |
|---|---:|
| `data/mes/structure/**/*.nbt` templates | 115 |
| `worldgen/structure/*.json` | 25 |
| `worldgen/structure_set/*.json` | 25 |
| `worldgen/template_pool/**/*.json` | 60 |
| `worldgen/processor_list` | 0 (all elements `minecraft:empty`) |
| `loot_table/**/*.json` | 9 |
| `tags/worldgen/biome/has_structure/end_biomes.json` | 1 |
| `assets/mes/lang/en_us.json`, `icon.png` | 2 |
| blocks / items / recipes registered | 0 |

Census method: `zipfile` namelist + per-family predicates (quoted in the
slice report); jar sha256 above. Structure definitions name the Moog's
library type `moogs_structures:moogs_structures_generic_jigsaw_structure`
(25), sets `moogs_structures:advanced_random_spread` (25), pool elements
`moogs_structures:versioned_single_pool_element` (70).

## Asset classification verdict (per file class)

Licence text: upstream `COPYING.md` at tag `2.1.1-1.21`
(`FinnSetchell/MoogsEndStructures@a2a0864b07c75eb2df4d88858ef0143f17318bb6`,
cloned to `ports/_shared/upstream/mes/` for analysis, deleted after
these notes):

- **LGPL-3.0** — "Everything **except `.nbt` structure files**": Java,
  JSON data (loot tables, worldgen, recipes, tags, pools, processor
  lists), lang files, manifests, docs, scripts (COPYING.md §1).
- **All Rights Reserved** — "All `.nbt` files anywhere within this
  repository … © FinnDog (Moog)"; they may not be redistributed,
  modified and republished, extracted from the compiled jar and reused,
  or used in derivative works without explicit written permission
  (COPYING.md §2).

| jar file class | licence class | this slice |
|---|---|---|
| `.nbt` structure templates (115) | **ARR assets** | **regenerated** — never copied, never extracted; original procedural design (below) |
| JSON worldgen/loot/tags/pools | LGPL-3.0 data | regenerated by `tools/gen_assets.py` anyway (0-byte gate is stricter than the licence) |
| lang / icon | LGPL (lang) / asset art | not carried (slice 1 registers no blocks/items) |
| Java/code | LGPL-3.0 (0 classes in jar) | n/a |

Classification is **clear** (not unclear), so the gate passes with the
regeneration method: an original ellipsoid design defined in code
(`src/runtime.rs`, mirrored by `tools/gen_assets.py`), generated NBT
(gzip `mtime=0`, List\<Int\> size/pos per the pin's template reader,
DataVersion 5023) + generated JSON. `--check` proves on-disk bytes equal
generated bytes **and** that no generated file's sha256 matches any jar
entry (`JAR_DERIVED_MATCHES:0`) — the 0-byte proof method.

## Parent binding

| part | parent surface consumed | create_reborn id |
|---|---|---|
| all | Moog library types → pin data route (`minecraft:jigsaw` / `minecraft:random_spread` / `minecraft:single_pool_element`, per pin `modpacks.md` Worldgen carry-over) | **none** |

Owner wiring correction (2026-12-16): addons wire to our `create_reborn:`
ids, never upstream `create:`. Mes is **not** a Create addon: the jar's
only required dependency is `moogs_structures [1.1.0,)` (mods.toml),
0 `create:` ids in the census, and `ports/mes` binds no Create surface.
Verdict: no `create_reborn:` binding exists or is needed;
**not** `blocked(parent-surface: …)`. `ports/mvs` was read-only
precedent only and was not edited.

Pin surfaces per part (pin `7ec3f5b`): structure definition =
`data/mes/worldgen/structure/*.json` (`minecraft:jigsaw`, `size` required
0..20 — `start.rs`); template placement = single pool element →
`data/mes/structure/<path>.nbt` (List\<Int\> size/pos, palette `id`/`Name`
both read — `template.rs`); placed-feature registration = **0 in jar,
not needed** (surface exists at the pin per content-mods.md, unused);
End generation = `random_spread` set + `#mes:has_structure/end_biomes`
→ `#minecraft:is_end`. No absent surface for the landed subset; the
other 24 structures are `not ported` (slice scope), not blocked.

## What the port does (slice 1)

- `src/runtime.rs`: pure design — one structure id, template size
  `[9,6,9]`, exact census **116 gilded_blackstone / 9 crying_obsidian /
  1 chest** (ellipsoid centre (4,2,4), radii (4,2,4), core ≤0.4 crying,
  chest at (4,5,4) on the top block), unknown ids refused. TDD: baseline
  template tests 3 passed → RED 2 failed (stub design) → GREEN 4 passed.
- `tools/gen_assets.py`: writes the 6 data files (template NBT, structure,
  pool, set, biome tag, loot table) deterministically; `--check` also
  audits jar-hash matches (0).
- Measured harness lesson: structure `size`/`pos` must be List\<Int\>,
  not IntArray — with IntArray the pin read size `[0,0,0]` and placed an
  empty piece while still replying `Generated structure …` (probe logs
  in evidence). Fixed in the generator; exact-count assertions caught it.
- Kind: **native-mod** (empty `Hooks`, `[native]` pin 7ec3f5b) — decided
  at scaffold per the permanent-kind rule because the crate carries code
  (design tests) from 0.1.0.

## Coverage

| jar family | status |
|---|---|
| `astral_meteorite` (regenerated design) | **tested** — placed in the End, exact 116/9/1 readbacks, chest loot parsed, unknown + unmodded-control refusals, SELFTEST inversion (Verification) |
| other 24 structures (17 size-1 + 8 mega ships incl. variants) | `not ported` — slice scope is ONE structure; each is a follow-up slice from the census |
| structure sets / pools / biome tag beyond the landed one | `not ported` (only the landed structure's set/pool/tag generated) |
| loot table `mes:astral_meteorite_treasure` (generated) | **tested** — chest interact + parsed container ids within table entries |
| other 9 jar loot tables | `not ported` |
| lang / icon | `not ported` (no registered blocks/items in slice 1) |
| placed features | none in jar — n/a |
| mob spawns / `spawn_overrides` of mega ships | `blocked(mega-ship scope)` — not in slice 1 subset |

## Verification

Evidence: `ports/_shared/evidence/mes-first-7ec3f5b/` (`gate.log`,
`gate-final.log`, `red-runtime.log`, `baseline-test.log`,
`ladder-final.log`, `e2e/e2e-main.log`, `e2e/e2e-selftest.log`,
`e2e/shots-verdict.txt`).

Ladder (`tools/check.sh`, local fallback leg): `cargo test` **4 passed**
(baseline template 3 → RED 2 failed/2 passed → GREEN 4), clippy
`-D warnings` clean, `cargo fmt --check` clean,
`python3 tools/gen_assets.py --check` → `GEN_CHECK:PASS`,
`JAR_DERIVED_MATCHES:0`; package built twice byte-identical;
`cargo horizon-mod check mes.hmod` exit 0 (`native-mod,
native-1/7ec3f5b…/e59da909…, 11791 bytes`); `fits` →
`7ec3f5b  made for`; `CHECK_EXIT:0`. Final package
`ports/mes/mes.hmod`: **11,791 B, sha256
`a466cd467c22df435bfc7ca34a6bffafdc5fc47b45eaa5a3919923d9589356c5`**,
version `0.1.0` inside, horizon pin `7ec3f5b…` inside. Final gates:
`licence-gate.py mes` exit 0, `dispatch-gate.py mes` exit 0;
`check-e2e-logs.py mes-first-7ec3f5b --strict` → `logs=2 ok=2` exit 0;
`check-skills.py --notes ports/mes --strict` PASS.

In game (no-repo fallback form, honestly stated): Tier G hosted leg is
`blocked(no author repo)` (gh-slice prepare exit 1, above). The local
leg ran the **shared pin-7ec3f5b game + ctl** with a **content-only
scratch build of the same data** (`--dev-mod`, `[native]` stripped in
the scratch copy only): the shared binary cannot compile the delivered
native package, and `--dev-mod` of the native `.hmod` on it registered
no structures (measured: `There is no structure with type
"mes:astral_meteorite"`), while the content build of identical `data/`
places them. The delivered package remains native-mod; its native
empty-hooks build was not exercised locally. Logs quoted:

- `place reply: Generated structure "mes:astral_meteorite" at 0, 64, 0`
- `after: gilded_blackstone=116 crying_obsidian=9 chest=1 (design: 116 / 9 / 1)` (exact, from 0/0/0 before)
- chest `ctl block`: `minecraft:chest[facing=south,type=single,waterlogged=false]` at `(-4,67,-4)`;
  `LootTable: … "mes:astral_meteorite_treasure"`;
  parsed loot `minecraft:ender_pearl minecraft:iron_ingot` (within table)
- unknown refusals in-run: `There is no structure with type "mes:not_a_structure"`,
  `… "mes:mega_ship"` (outside the regenerated subset)
- control leg (same game, no package): `There is no structure with type
  "mes:astral_meteorite"`, `control gilded_blackstone=0`
- `PASS: … E2E EXIT:0` (main+control); SELFTEST leg:
  `FAIL: SELFTEST: the meteorite signature IS in the box
  (gilded_blackstone=116 crying_obsidian=9 chest=1, design 116/9/1)…`
  `E2E EXIT:1`.
- Screenshots: two frames read-opened (verdict + sha256 in
  `e2e/shots-verdict.txt`, PNGs deleted locally). Frames corroborate
  placement/refusals via chat text; the meteorite body is mostly below
  the island surface at its projected start, so the frames do not
  visually show the census — parsed exact counts carry that claim.
  First frame missed the subject entirely (level aim); re-aimed frame
  stored its hash `436c6642…` before deletion.

## Gaps

1. Published slice is **one of 25** structures; the remaining 24, their
   sets/pools/loot, mega-ship spawn overrides and mob templates are
   follow-up slices (each needs its own regenerated design — upstream
   layouts are ARR and must not be recreated block-for-block).
2. Tier G hosted leg: `blocked(no author repo)` — `AdLf0208/mes` does
   not exist and creating repos is out of scope for this agent. When a
   repo exists, re-run via `gh-slice.sh` on `test/github-actions-mes`.
3. The delivered package is native-mod but the local fallback e2e leg
   loaded a content-only scratch build of the same data on the shared
   pin game (the shared binary cannot compile native code; the
   unmodded game's `--dev-mod` of the native package registers no
   structures — measured). The harness states this form honestly; the
   native empty-hooks build itself was not exercised locally.
4. No `horizon:start_checks` on the regenerated definition (upstream
   Moog terrain checks are library behaviour, not reproduced; recorded
   deviation — `/place structure` and natural generation both use the
   plain jigsaw route).

## Next slice

**Family:** a second regenerated structure from the census — next
smallest size-1 family after the meteorite (e.g. `enderpin_spikes`).
**Exact gap line:** Coverage row "other 24 structures … `not ported`"
and Gaps #1 above.
**Why it fits the tier:** `data` carry-over shape; same generator +
jigsaw route, new original design in `runtime.rs`.
**In-game assertion:** generate its template (design census pinned in a
unit test first), then in the End `place structure mes:<id> 0 64 0` →
anchor block counts exact vs the design list via `ctl find-block`, any
chest/barrel loot rolled and parsed within its generated table,
unknown-id refusal, unmodded control refusal, `SELFTEST=structure`
inverting one exact count to FAIL/`EXIT:1`.
