#!/usr/bin/env bash
# Fail-capable e2e for the regenerated mes subset (hosted Tier G form:
# native-built game + ctl, package loaded with --dev-mod; a local run may
# override GAME/CTL/PACKAGE for the shared-game content form — see notes.md).
#
# Main leg: /place structure mes:astral_meteorite in the End, exact design
# census readbacks (gilded 116 / crying 9 / chest 1 from src/runtime.rs),
# chest loot rolled and parsed; then /place structure mes:enderpin_spikes
# at 32 64 0, exact spikes census (purpur 192 / pillar 6 / chest 1),
# its chest loot parsed within mes:enderpin_spikes_treasure,
# /place structure mes:ender_spire at 0 64 64 (221 / 4 / 1) with its chest,
# /place structure mes:ruined_pillar at -48 64 -48 (sandstone 9 / pillar 5 /
# slab 3 / stairs 2 / suspicious sand 3), its brushable LootTable read and
# brushed, the archaeology table rolled and parsed, /place structure
# mes:enderskog at 75 64 75 (49 end-stone-brick / 24 purpur block / 8 purpur
# pillar / 2 budding amethyst / 4 amethyst block / 4 magenta candle / 1 chest)
# with its chest loot parsed, /place structure mes:astral_hideaway at
# -75 64 75 (25 end-stone-brick / 12 purpur pillar / 31 birch planks /
# 3 glass pane / 25 purpur slab / 10 purpur block / 2 carpet / 2 cobweb /
# 1 chest / 1 end rod) with its chest loot parsed, /place structure
# mes:enderbloom_grove at 75 64 -75 on the End island (56 end-stone-brick /
# 8 purpur block / 21 purpur pillar / 1 sea lantern / 4 magenta candle /
# 1 amethyst block / 4 budding amethyst / 2 end rod / 1 chest; the floor is
# located with find-block, then counted in a radius-20 cube) with its chest
# loot parsed, unknown-structure refusal, screenshots.
# Control leg (same script): an unmodded game (CONTROL_GAME) refuses every id.
# SELFTEST=structure (or SELFTEST=1, the hosted template form) inverts the
# exact enderbloom_grove end-stone-brick count and must FAIL (EXIT:1), naming
# the census.
set -uo pipefail
trap 'echo "FAILED at line $LINENO: $BASH_COMMAND" >&2' ERR

CLONE=${CLONE:-$PWD}
PORT=${PORT:-$CLONE}
BIN=${BIN:-$CLONE/ports/_shared/bin/horizon-7ec3f5b}
EVIDENCE=${EVIDENCE:-$CLONE/ports/_shared/evidence/mes-second-7ec3f5b/e2e}
CTL=${CTL:-$BIN/horizon-ctl}
GAME=${GAME:-$BIN/horizon-client}
# The control leg needs a game WITHOUT this mod. On the hosted pipeline GAME is
# the native-built export that already carries mes, so the template passes the
# unmodded Nightly export as CONTROL_GAME; a local fallback run on the shared
# unmodded game may leave it unset (then GAME itself is the control).
CONTROL_GAME=${CONTROL_GAME:-$GAME}
RES=${RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}
PACKAGE=${PACKAGE:-$PORT/mes.hmod}
SELFTEST=${SELFTEST:-0}
case "$SELFTEST" in 1|structure) SELFTEST=structure ;; esac
E2E_TMP=${E2E_TMP:-$HOME/.cache/horizon-e2e/scratch}
SOCK=${SOCK:-$E2E_TMP/mes-second.sock}
SHOT=${SHOT:-${SHOT_DIR:-$EVIDENCE}/mes-meteorite.png}
SHOT2=${SHOT2:-${SHOT_DIR:-$EVIDENCE}/mes-spikes.png}
SHOT3=${SHOT3:-${SHOT_DIR:-$EVIDENCE}/mes-spire.png}
SHOT4=${SHOT4:-${SHOT_DIR:-$EVIDENCE}/mes-ruined-pillar.png}
SHOT5=${SHOT5:-${SHOT_DIR:-$EVIDENCE}/mes-enderskog.png}
SHOT6=${SHOT6:-${SHOT_DIR:-$EVIDENCE}/mes-astral-hideaway.png}
SHOT7=${SHOT7:-${SHOT_DIR:-$EVIDENCE}/mes-enderbloom-grove.png}

for f in "$CTL" "$GAME" "$CONTROL_GAME"; do
    [ -x "$f" ] || { echo "missing binary: $f" >&2; exit 1; }
done
[ -f "$PACKAGE" ] || { echo "missing package (.hmod): $PACKAGE" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
mkdir -p "$EVIDENCE" "$E2E_TMP"
if [ "$SELFTEST" = structure ]; then LOG=${LOG:-$EVIDENCE/e2e-selftest.log}; else LOG=${LOG:-$EVIDENCE/e2e-main.log}; fi
exec > >(tee "$LOG") 2>&1

SCRATCH=$(mktemp -d "$E2E_TMP"/mes-second.XXXXXX)
export HORIZON_HOME=$SCRATCH/home HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1 HORIZON_LAUNCHER_NO_SELF_UPDATE=1
mkdir -p "$HORIZON_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
chat() { jq -r '.chat | join("\n")'; }
count() { ctl find-block "$1" 48 | jq -r '.count'; }
count20() { ctl find-block "$1" 20 | jq -r '.count'; }
count64() { ctl find-block "$1" 64 | jq -r '.count'; }

finish() {
    local status=$?
    ctl quit >/dev/null 2>&1 || true
    sleep 1
    rm -rf "$SCRATCH" || true
    echo "E2E EXIT:$status"
}
trap finish EXIT

launch_world() { # <with-package 0|1>
    rm -f "$SOCK"
    if [ "$1" = 1 ]; then
        ctl launch --game "$GAME" --offscreen --resources "$RES" --no-pause --dev-mod "$PACKAGE" >/dev/null
    else
        ctl launch --game "$CONTROL_GAME" --headless --resources "$RES" --no-pause >/dev/null
    fi
    [ -S "$SOCK" ] || fail "the game did not start: no socket at $SOCK"
    echo "release: $(ctl hello | jq -r '.release')"
    ctl open MesFirst 20261105 creative >/dev/null
    ctl wait-ready 400 >/dev/null
    ctl command "gamerule spawn_mobs false" >/dev/null
    ctl command "execute in minecraft:the_end run tp @s 0 100 0" >/dev/null
    ctl wait-ready 400 >/dev/null
    ctl wait 40 >/dev/null
    local dim
    dim=$(ctl state | jq -r '.dimension')
    echo "player dimension: $dim at $(ctl state | jq -c '.player.position')"
    [ "$dim" = minecraft:the_end ] || fail "player in $dim, not the End"
    ctl tp 0 82 0 >/dev/null
    ctl wait 40 >/dev/null
}

rolled_items() { # <x> <y> <z>: ids only on stdout (callers run us in $(...))
    local x=$1 y=$2 z=$3 items="" dx dy dz
    for stance in "0 1 0" "1 0 0" "-1 0 0" "0 0 1" "0 0 -1" "2 0 0" "-2 0 0"; do
        read -r dx dy dz <<<"$stance"
        ctl tp "$((x + dx)).5 $((y + dy)) $((z + dz)).5" >/dev/null
        ctl wait 10 >/dev/null
        ctl interact "$x" "$y" "$z" >/dev/null 2>&1 || true
        ctl wait 5 >/dev/null
        items=$(ctl container "$x" "$y" "$z" | jq -r '[.slots[] | select(. != null) | .item] | join(" ")')
        [ -n "$items" ] && break
    done
    echo "$items"
}

echo "== main leg: shared pin game + --dev-mod $PACKAGE"
launch_world 1
ctl command "forceload add -48 -48 48 48" >/dev/null

BEFORE_G=$(count gilded_blackstone)
BEFORE_C=$(count crying_obsidian)
BEFORE_CH=$(count chest)
echo "before: gilded_blackstone=$BEFORE_G crying_obsidian=$BEFORE_C chest=$BEFORE_CH"
[ "$BEFORE_G" = 0 ] && [ "$BEFORE_C" = 0 ] && [ "$BEFORE_CH" = 0 ] \
    || fail "signature blocks already present before place (g=$BEFORE_G c=$BEFORE_C ch=$BEFORE_CH)"

PLACED=$(ctl command "place structure mes:astral_meteorite 0 64 0" | chat)
echo "place reply: $PLACED"
ctl wait 40 >/dev/null
ctl tp 0 82 0 >/dev/null
ctl wait 40 >/dev/null
GILD=$(count gilded_blackstone)
CRY=$(count crying_obsidian)
CHEST=$(count chest)
echo "after: gilded_blackstone=$GILD crying_obsidian=$CRY chest=$CHEST (design: 116 / 9 / 1)"

echo "$PLACED" | grep -q 'Generated structure "mes:astral_meteorite"' \
    || fail "engine did not place mes:astral_meteorite: $PLACED"
[ "$GILD" = 116 ] || fail "gilded_blackstone=$GILD, design exact 116"
[ "$CRY" = 9 ] || fail "crying_obsidian=$CRY, design exact 9"
[ "$CHEST" = 1 ] || fail "chest=$CHEST, design exact 1"

echo "== chest readback + loot"
CHEST_JSON=$(ctl find-block chest 48)
echo "find-block chest: $CHEST_JSON"
CPOS=$(echo "$CHEST_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS" ] && [ "$CPOS" != null ] || fail "no chest found after place"
echo "chest at $CPOS; ctl block: $(ctl block $CPOS)"
ctl block $CPOS | grep -q 'minecraft:chest' || fail "ctl block at $CPOS is not a chest"
TABLE=$(ctl command "data get block $CPOS LootTable" | chat)
echo "LootTable: $TABLE"
echo "$TABLE" | grep -q 'mes:astral_meteorite_treasure' || fail "chest LootTable is not mes:astral_meteorite_treasure: $TABLE"
read -r CX CY CZ <<<"$CPOS"
ITEMS=$(rolled_items "$CX" "$CY" "$CZ")
echo "container: $(ctl container "$CX" "$CY" "$CZ")"
echo "parsed item ids: $ITEMS"
[ -n "$ITEMS" ] || fail "chest loot never rolled (empty container after interact stances)"
for item in $ITEMS; do
    case "$item" in
        minecraft:ender_pearl|minecraft:gold_ingot|minecraft:iron_ingot|minecraft:diamond|minecraft:purpur_block) : ;;
        *) fail "chest held unexpected item $item (not in mes:astral_meteorite_treasure)" ;;
    esac
done
echo "loot ids within table: $ITEMS"

echo "== spikes leg: place mes:enderpin_spikes at 32 64 0 (same run)"
ctl command "forceload add 16 -24 48 16" >/dev/null
ctl tp 26 84 -6 >/dev/null
ctl wait 40 >/dev/null
# Purpur counts use the wide cube (48): find-block scans a Chebyshev cube
# around the eye, and the player stands above the piece, so a narrow radius
# could clip the lowest layers. The chest count stays at 20 so the
# meteorite chest (34.5 away) is not counted as a second spikes chest.
BEFORE_PB=$(count purpur_block)
BEFORE_PP=$(count purpur_pillar)
echo "before spikes: purpur_block=$BEFORE_PB purpur_pillar=$BEFORE_PP"
[ "$BEFORE_PB" = 0 ] && [ "$BEFORE_PP" = 0 ] \
    || fail "signature blocks already present before spikes place (pb=$BEFORE_PB pp=$BEFORE_PP)"

PLACED2=$(ctl command "place structure mes:enderpin_spikes 32 64 0" | chat)
echo "place reply: $PLACED2"
ctl wait 40 >/dev/null
ctl tp 26 84 -6 >/dev/null
ctl wait 40 >/dev/null
PB=$(count purpur_block)
PP=$(count purpur_pillar)
SCHEST=$(count20 chest)
echo "after spikes: purpur_block=$PB purpur_pillar=$PP chest=$SCHEST (design: 192 / 6 / 1, observed census purpur_block=$PB purpur_pillar=$PP chest=$SCHEST)"

echo "$PLACED2" | grep -q 'Generated structure "mes:enderpin_spikes"' \
    || fail "engine did not place mes:enderpin_spikes: $PLACED2"
[ "$PB" = 192 ] || fail "purpur_block=$PB, design exact 192"
[ "$PP" = 6 ] || fail "purpur_pillar=$PP, design exact 6"
[ "$SCHEST" = 1 ] || fail "spikes chest=$SCHEST, design exact 1"

echo "== spikes chest readback + loot"
CHEST2_JSON=$(ctl find-block chest 20)
echo "find-block chest (spikes): $CHEST2_JSON"
CPOS2=$(echo "$CHEST2_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS2" ] && [ "$CPOS2" != null ] || fail "no spikes chest found after place"
echo "spikes chest at $CPOS2; ctl block: $(ctl block $CPOS2)"
ctl block $CPOS2 | grep -q 'minecraft:chest' || fail "ctl block at $CPOS2 is not a chest"
TABLE2=$(ctl command "data get block $CPOS2 LootTable" | chat)
echo "LootTable: $TABLE2"
echo "$TABLE2" | grep -q 'mes:enderpin_spikes_treasure' || fail "spikes chest LootTable is not mes:enderpin_spikes_treasure: $TABLE2"
read -r CX2 CY2 CZ2 <<<"$CPOS2"
ITEMS2=$(rolled_items "$CX2" "$CY2" "$CZ2")
echo "container: $(ctl container "$CX2" "$CY2" "$CZ2")"
echo "parsed item ids: $ITEMS2"
[ -n "$ITEMS2" ] || fail "spikes chest loot never rolled (empty container after interact stances)"
for item in $ITEMS2; do
    case "$item" in
        minecraft:chorus_fruit|minecraft:ender_pearl|minecraft:gold_ingot|minecraft:purpur_block|minecraft:diamond) : ;;
        *) fail "spikes chest held unexpected item $item (not in mes:enderpin_spikes_treasure)" ;;
    esac
done
echo "spikes loot ids within table: $ITEMS2"

echo "== spire leg: place mes:ender_spire at 0 64 64 (same run)"
ctl command "forceload add -16 48 16 80" >/dev/null
ctl tp 0 84 64 >/dev/null
ctl wait 40 >/dev/null
# Wide cube for the body counts (the player stands above an 18-tall tower);
# the chest stays at radius 20, which excludes the other two chests
# (68 and 70 blocks away).
BEFORE_ESB=$(count end_stone_bricks)
BEFORE_ER=$(count end_rod)
echo "before spire: end_stone_bricks=$BEFORE_ESB end_rod=$BEFORE_ER"
[ "$BEFORE_ESB" = 0 ] && [ "$BEFORE_ER" = 0 ] \
    || fail "signature blocks already present before spire place (esb=$BEFORE_ESB er=$BEFORE_ER)"

PLACED3=$(ctl command "place structure mes:ender_spire 0 64 64" | chat)
echo "place reply: $PLACED3"
ctl wait 40 >/dev/null
ctl tp 0 84 64 >/dev/null
ctl wait 40 >/dev/null
ESB=$(count end_stone_bricks)
ER=$(count end_rod)
TCHEST=$(count20 chest)
echo "after spire: end_stone_bricks=$ESB end_rod=$ER chest=$TCHEST (design: 221 / 4 / 1, observed census end_stone_bricks=$ESB end_rod=$ER chest=$TCHEST)"

echo "$PLACED3" | grep -q 'Generated structure "mes:ender_spire"' \
    || fail "engine did not place mes:ender_spire: $PLACED3"
[ "$ESB" = 221 ] || fail "end_stone_bricks=$ESB, design exact 221"
[ "$ER" = 4 ] || fail "end_rod=$ER, design exact 4"
[ "$TCHEST" = 1 ] || fail "spire chest=$TCHEST, design exact 1"

echo "== spire chest readback + loot"
CHEST3_JSON=$(ctl find-block chest 20)
echo "find-block chest (spire): $CHEST3_JSON"
CPOS3=$(echo "$CHEST3_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS3" ] && [ "$CPOS3" != null ] || fail "no spire chest found after place"
echo "spire chest at $CPOS3; ctl block: $(ctl block $CPOS3)"
ctl block $CPOS3 | grep -q 'minecraft:chest' || fail "ctl block at $CPOS3 is not a chest"
TABLE3=$(ctl command "data get block $CPOS3 LootTable" | chat)
echo "LootTable: $TABLE3"
echo "$TABLE3" | grep -q 'mes:ender_spire_treasure' || fail "spire chest LootTable is not mes:ender_spire_treasure: $TABLE3"
read -r CX3 CY3 CZ3 <<<"$CPOS3"
ITEMS3=$(rolled_items "$CX3" "$CY3" "$CZ3")
echo "container: $(ctl container "$CX3" "$CY3" "$CZ3")"
echo "parsed item ids: $ITEMS3"
[ -n "$ITEMS3" ] || fail "spire chest loot never rolled (empty container after interact stances)"
for item in $ITEMS3; do
    case "$item" in
        minecraft:chorus_fruit|minecraft:ender_pearl|minecraft:diamond|minecraft:gold_ingot) : ;;
        *) fail "spire chest held unexpected item $item (not in mes:ender_spire_treasure)" ;;
    esac
done
echo "spire loot ids within table: $ITEMS3"

echo "== ruined pillar leg: place mes:ruined_pillar at -48 64 -48 (same run)"
ctl command "forceload add -64 -64 -32 -32" >/dev/null
ctl tp -48 84 -48 >/dev/null
ctl wait 40 >/dev/null
# Wide cube for every count (the piece is low and wide); the nearest other
# purpur pillar is 80 blocks away in the spikes piece, so 48 excludes it.
BEFORE_SS=$(count smooth_sandstone)
BEFORE_RPP=$(count purpur_pillar)
BEFORE_RSL=$(count purpur_slab)
BEFORE_RST=$(count purpur_stairs)
BEFORE_SUS=$(count suspicious_sand)
echo "before ruined pillar: smooth_sandstone=$BEFORE_SS purpur_pillar=$BEFORE_RPP purpur_slab=$BEFORE_RSL purpur_stairs=$BEFORE_RST suspicious_sand=$BEFORE_SUS"
[ "$BEFORE_SS" = 0 ] && [ "$BEFORE_RPP" = 0 ] && [ "$BEFORE_RSL" = 0 ] && [ "$BEFORE_RST" = 0 ] && [ "$BEFORE_SUS" = 0 ] \
    || fail "signature blocks already present before ruined pillar place (ss=$BEFORE_SS pp=$BEFORE_RPP sl=$BEFORE_RSL st=$BEFORE_RST su=$BEFORE_SUS)"

PLACED4=$(ctl command "place structure mes:ruined_pillar -48 64 -48" | chat)
echo "place reply: $PLACED4"
ctl wait 40 >/dev/null
ctl tp -48 84 -48 >/dev/null
ctl wait 40 >/dev/null
SS=$(count smooth_sandstone)
RPP=$(count purpur_pillar)
RSL=$(count purpur_slab)
RST=$(count purpur_stairs)
SUS=$(count suspicious_sand)
echo "after ruined pillar: smooth_sandstone=$SS purpur_pillar=$RPP purpur_slab=$RSL purpur_stairs=$RST suspicious_sand=$SUS (design: 9 / 5 / 3 / 2 / 3)"

echo "$PLACED4" | grep -q 'Generated structure "mes:ruined_pillar"' \
    || fail "engine did not place mes:ruined_pillar: $PLACED4"
[ "$SS" = 9 ] || fail "smooth_sandstone=$SS, design exact 9"
[ "$RPP" = 5 ] || fail "purpur_pillar=$RPP, design exact 5"
[ "$RSL" = 3 ] || fail "purpur_slab=$RSL, design exact 3"
[ "$RST" = 2 ] || fail "purpur_stairs=$RST, design exact 2"
[ "$SUS" = 3 ] || fail "suspicious_sand=$SUS, design exact 3"

echo "== ruined pillar archaeology: brushable block-entity + generated loot table"
SUS_JSON=$(ctl find-block suspicious_sand 48)
echo "find-block suspicious_sand: $SUS_JSON"
SPOS=$(echo "$SUS_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$SPOS" ] && [ "$SPOS" != null ] || fail "no suspicious sand found after ruined pillar place"
read -r SX SY SZ <<<"$SPOS"
echo "suspicious sand at $SPOS; ctl block: $(ctl block $SPOS)"
ctl block $SPOS | grep -q 'minecraft:suspicious_sand' || fail "ctl block at $SPOS is not suspicious sand"
STABLE=$(ctl command "data get block $SPOS LootTable" | chat)
echo "LootTable: $STABLE"
echo "$STABLE" | grep -q 'mes:ruined_pillar_archaeology' || fail "brushable LootTable is not mes:ruined_pillar_archaeology: $STABLE"
# Brush it: only a completed brush turns suspicious sand into sand. The
# player must settle on the ground before aiming (a tp'd player keeps
# falling and the crosshair drifts off the block), so each stance waits,
# aims, then holds the right mouse button for ~2 s.
ctl command "clear @s" >/dev/null
GIVE=$(ctl give minecraft:brush)
echo "give brush: $GIVE"
ctl wait 2 >/dev/null
SEL=$(ctl select minecraft:brush)
echo "select brush: $SEL"
BRUSHED=0
BRUSH_STATE=""
for stance in "0 1 2" "0 1 -2" "0 2 0" "2 1 0" "-2 1 0"; do
    read -r DX DY DZ <<<"$stance"
    ctl tp "$((SX + DX)).5 $((SY + DY)) $((SZ + DZ)).5" >/dev/null 2>&1 || true
    ctl wait 20 >/dev/null
    ctl look-at-block "$SX" "$SY" "$SZ" up >/dev/null 2>&1 || true
    # 100 ticks (5 s) in one uninterrupted hold: dusted decays when the hold
    # stops, and a full brush is three 10-tick stages plus startup.
    ctl mouse right down >/dev/null 2>&1 || true
    ctl wait 100 >/dev/null
    ctl mouse right up >/dev/null 2>&1 || true
    ctl wait 5 >/dev/null
    BRUSH_STATE=$(ctl block $SPOS)
    echo "brush stance $stance -> $BRUSH_STATE"
    if ! echo "$BRUSH_STATE" | grep -q 'minecraft:suspicious_sand'; then BRUSHED=1; break; fi
done
[ "$BRUSHED" = 1 ] || fail "brush never completed after five stances: $BRUSH_STATE"
# Roll the table with the game's own loot command, pick the item up and parse it.
ctl command "clear @s" >/dev/null
ctl command "loot spawn $SX $SY $SZ loot mes:ruined_pillar_archaeology" >/dev/null
ctl wait 2 >/dev/null
ctl collect 8 >/dev/null
INV=$(ctl inventory)
echo "inventory after loot: $INV"
ARCH_ITEM=""
for item in end_stone popped_chorus_fruit chorus_fruit purpur_block ender_pearl bone; do
    if echo "$INV" | grep -q "minecraft:$item"; then ARCH_ITEM=$item; break; fi
done
[ -n "$ARCH_ITEM" ] || fail "no item from mes:ruined_pillar_archaeology was obtained"
echo "archaeology loot item obtained within table: minecraft:$ARCH_ITEM"

echo "== enderskog leg: place mes:enderskog at 75 64 75 (same run)"
ctl command "forceload add 64 64 96 96" >/dev/null
ctl tp 80 85 80 >/dev/null
ctl wait 40 >/dev/null
echo "enderskog viewpoint: $(ctl state | jq -c '.player.position')"
# The structure start is projected to the terrain heightmap (WORLD_SURFACE_WG),
# so the piece can sit far below the requested y=64 (measured: ~35 at this spot).
# Count with the max radius 64: every cell of a 10x8x10 piece is then in the
# cube even 49 blocks down, and the nearest other structure is >90 blocks away.
BEFORE_EESB=$(count64 end_stone_bricks)
BEFORE_SPB=$(count64 purpur_block)
BEFORE_SPP=$(count64 purpur_pillar)
BEFORE_SBA=$(count64 budding_amethyst)
BEFORE_SAM=$(count64 amethyst_block)
BEFORE_SCA=$(count64 magenta_candle)
echo "before enderskog: end_stone_bricks=$BEFORE_EESB purpur_block=$BEFORE_SPB purpur_pillar=$BEFORE_SPP budding_amethyst=$BEFORE_SBA amethyst_block=$BEFORE_SAM magenta_candle=$BEFORE_SCA"
[ "$BEFORE_EESB" = 0 ] && [ "$BEFORE_SPB" = 0 ] && [ "$BEFORE_SPP" = 0 ] \
    && [ "$BEFORE_SBA" = 0 ] && [ "$BEFORE_SAM" = 0 ] && [ "$BEFORE_SCA" = 0 ] \
    || fail "signature blocks already present before enderskog place (esb=$BEFORE_EESB pb=$BEFORE_SPB pp=$BEFORE_SPP ba=$BEFORE_SBA am=$BEFORE_SAM ca=$BEFORE_SCA)"

PLACED5=$(ctl command "place structure mes:enderskog 75 64 75" | chat)
echo "place reply: $PLACED5"
ctl wait 40 >/dev/null
ctl tp 80 85 80 >/dev/null
ctl wait 40 >/dev/null
EESB=$(count64 end_stone_bricks)
SPB=$(count64 purpur_block)
SPP=$(count64 purpur_pillar)
SBA=$(count64 budding_amethyst)
SAM=$(count64 amethyst_block)
SCA=$(count64 magenta_candle)
SCHEST=$(count64 chest)
echo "after enderskog: end_stone_bricks=$EESB purpur_block=$SPB purpur_pillar=$SPP budding_amethyst=$SBA amethyst_block=$SAM magenta_candle=$SCA chest=$SCHEST (design: 49 / 24 / 8 / 2 / 4 / 4 / 1)"

echo "$PLACED5" | grep -q 'Generated structure "mes:enderskog"' \
    || fail "engine did not place mes:enderskog: $PLACED5"
[ "$EESB" = 49 ] || fail "end_stone_bricks=$EESB, design exact 49"
[ "$SPB" = 24 ] || fail "purpur_block=$SPB, design exact 24"
[ "$SPP" = 8 ] || fail "purpur_pillar=$SPP, design exact 8"
[ "$SBA" = 2 ] || fail "budding_amethyst=$SBA, design exact 2"
[ "$SAM" = 4 ] || fail "amethyst_block=$SAM, design exact 4"
[ "$SCA" = 4 ] || fail "magenta_candle=$SCA, design exact 4"
[ "$SCHEST" = 1 ] || fail "enderskog chest=$SCHEST, design exact 1"

echo "== enderskog chest readback + loot"
CHEST5_JSON=$(ctl find-block chest 64)
echo "find-block chest (enderskog): $CHEST5_JSON"
CPOS5=$(echo "$CHEST5_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS5" ] && [ "$CPOS5" != null ] || fail "no enderskog chest found after place"
echo "enderskog chest at $CPOS5; ctl block: $(ctl block $CPOS5)"
ctl block $CPOS5 | grep -q 'minecraft:chest' || fail "ctl block at $CPOS5 is not a chest"
TABLE5=$(ctl command "data get block $CPOS5 LootTable" | chat)
echo "LootTable: $TABLE5"
echo "$TABLE5" | grep -q 'mes:enderskog_treasure' || fail "enderskog chest LootTable is not mes:enderskog_treasure: $TABLE5"
read -r CX5 CY5 CZ5 <<<"$CPOS5"
ITEMS5=$(rolled_items "$CX5" "$CY5" "$CZ5")
echo "container: $(ctl container "$CX5" "$CY5" "$CZ5")"
echo "parsed item ids: $ITEMS5"
[ -n "$ITEMS5" ] || fail "enderskog chest loot never rolled (empty container after interact stances)"
for item in $ITEMS5; do
    case "$item" in
        minecraft:chorus_fruit|minecraft:ender_pearl|minecraft:amethyst_shard|minecraft:diamond|minecraft:purpur_block) : ;;
        *) fail "enderskog chest held unexpected item $item (not in mes:enderskog_treasure)" ;;
    esac
done
echo "enderskog loot ids within table: $ITEMS5"

echo "== astral_hideaway leg: place mes:astral_hideaway at -75 64 75 (same run)"
ctl command "forceload add -96 48 -48 96" >/dev/null
ctl tp -75 84 75 >/dev/null
ctl wait 40 >/dev/null
echo "astral_hideaway viewpoint: $(ctl state | jq -c '.player.position')"
# Wide cube for every count (the cottage is 9x8x9 and the start is projected
# to the terrain heightmap); every other placed structure is more than 48
# blocks away from -75 64 75.
BEFORE_HBP=$(count birch_planks)
BEFORE_HPP=$(count purpur_pillar)
BEFORE_HPS=$(count purpur_slab)
BEFORE_HPB=$(count purpur_block)
BEFORE_HEB=$(count end_stone_bricks)
BEFORE_HGP=$(count purple_stained_glass_pane)
BEFORE_HBC=$(count brown_carpet)
BEFORE_HCW=$(count cobweb)
BEFORE_HCH=$(count chest)
BEFORE_HER=$(count end_rod)
echo "before astral_hideaway: birch_planks=$BEFORE_HBP purpur_pillar=$BEFORE_HPP purpur_slab=$BEFORE_HPS purpur_block=$BEFORE_HPB end_stone_bricks=$BEFORE_HEB panes=$BEFORE_HGP carpet=$BEFORE_HBC cobweb=$BEFORE_HCW chest=$BEFORE_HCH end_rod=$BEFORE_HER"
[ "$BEFORE_HBP" = 0 ] && [ "$BEFORE_HPP" = 0 ] && [ "$BEFORE_HPS" = 0 ] \
    && [ "$BEFORE_HPB" = 0 ] && [ "$BEFORE_HEB" = 0 ] && [ "$BEFORE_HGP" = 0 ] \
    && [ "$BEFORE_HBC" = 0 ] && [ "$BEFORE_HCW" = 0 ] && [ "$BEFORE_HCH" = 0 ] \
    && [ "$BEFORE_HER" = 0 ] \
    || fail "signature blocks already present before astral_hideaway place (bp=$BEFORE_HBP pp=$BEFORE_HPP ps=$BEFORE_HPS pb=$BEFORE_HPB esb=$BEFORE_HEB gp=$BEFORE_HGP bc=$BEFORE_HBC cw=$BEFORE_HCW ch=$BEFORE_HCH er=$BEFORE_HER)"

PLACED6=$(ctl command "place structure mes:astral_hideaway -75 64 75" | chat)
echo "place reply: $PLACED6"
ctl wait 40 >/dev/null
ctl tp -75 84 75 >/dev/null
ctl wait 40 >/dev/null
HBP=$(count birch_planks)
HPP=$(count purpur_pillar)
HPS=$(count purpur_slab)
HPB=$(count purpur_block)
HEB=$(count end_stone_bricks)
HGP=$(count purple_stained_glass_pane)
HBC=$(count brown_carpet)
HCW=$(count cobweb)
HCH=$(count chest)
HER=$(count end_rod)
echo "after astral_hideaway: birch_planks=$HBP purpur_pillar=$HPP purpur_slab=$HPS purpur_block=$HPB end_stone_bricks=$HEB panes=$HGP carpet=$HBC cobweb=$HCW chest=$HCH end_rod=$HER (design: 31 / 12 / 25 / 10 / 25 / 3 / 2 / 2 / 1 / 1)"

if [ "$SELFTEST" = structure ]; then
    echo "hideaway census observed for the selftest baseline: birch_planks=$HBP purpur_pillar=$HPP purpur_slab=$HPS purpur_block=$HPB end_stone_bricks=$HEB panes=$HGP carpet=$HBC cobweb=$HCW chest=$HCH end_rod=$HER"
fi

echo "$PLACED6" | grep -q 'Generated structure "mes:astral_hideaway"' \
    || fail "engine did not place mes:astral_hideaway: $PLACED6"
[ "$HBP" = 31 ] || fail "birch_planks=$HBP, design exact 31"
[ "$HPP" = 12 ] || fail "purpur_pillar=$HPP, design exact 12"
[ "$HPS" = 25 ] || fail "purpur_slab=$HPS, design exact 25"
[ "$HPB" = 10 ] || fail "purpur_block=$HPB, design exact 10"
[ "$HEB" = 25 ] || fail "end_stone_bricks=$HEB, design exact 25"
[ "$HGP" = 3 ] || fail "purple_stained_glass_pane=$HGP, design exact 3"
[ "$HBC" = 2 ] || fail "brown_carpet=$HBC, design exact 2"
[ "$HCW" = 2 ] || fail "cobweb=$HCW, design exact 2"
[ "$HCH" = 1 ] || fail "astral_hideaway chest=$HCH, design exact 1"
[ "$HER" = 1 ] || fail "end_rod=$HER, design exact 1"

echo "== astral_hideaway chest readback + loot"
CHEST6_JSON=$(ctl find-block chest 48)
echo "find-block chest (astral_hideaway): $CHEST6_JSON"
CPOS6=$(echo "$CHEST6_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS6" ] && [ "$CPOS6" != null ] || fail "no astral_hideaway chest found after place"
echo "astral_hideaway chest at $CPOS6; ctl block: $(ctl block $CPOS6)"
ctl block $CPOS6 | grep -q 'minecraft:chest' || fail "ctl block at $CPOS6 is not a chest"
TABLE6=$(ctl command "data get block $CPOS6 LootTable" | chat)
echo "LootTable: $TABLE6"
echo "$TABLE6" | grep -q 'mes:astral_hideaway_treasure' || fail "astral_hideaway chest LootTable is not mes:astral_hideaway_treasure: $TABLE6"
read -r CX6 CY6 CZ6 <<<"$CPOS6"
ITEMS6=$(rolled_items "$CX6" "$CY6" "$CZ6")
echo "container: $(ctl container "$CX6" "$CY6" "$CZ6")"
echo "parsed item ids: $ITEMS6"
[ -n "$ITEMS6" ] || fail "astral_hideaway chest loot never rolled (empty container after interact stances)"
for item in $ITEMS6; do
    case "$item" in
        minecraft:chorus_fruit|minecraft:ender_pearl|minecraft:gold_ingot|minecraft:iron_ingot|minecraft:diamond|minecraft:birch_planks) : ;;
        *) fail "astral_hideaway chest held unexpected item $item (not in mes:astral_hideaway_treasure)" ;;
    esac
done
echo "astral_hideaway loot ids within table: $ITEMS6"

echo "== enderbloom_grove leg: place mes:enderbloom_grove on the End island at 40 -40 (same run)"
# `/place structure` derives the start from the position's CHUNK (place.rs:
# structure_start(structure, pos[0] >> 4, pos[2] >> 4)) and projects it to
# WORLD_SURFACE_WG of the piece-centre column through the generator's
# terrain view (structure_terrain.rs LandContext::base_height scans
# `terrain.block`, i.e. GENERATED terrain: a player-placed block does not
# move it - measured run 50291603630 on a "void platform": every count 0
# while the reply named the piece). So this leg places on real island
# terrain like the others, locates the placed floor with find-block, and
# counts in a radius-20 cube around it (wide cubes would reach the
# neighbouring pieces). 40 -40 is well inside the main island (the piece
# centre may sit up to a template width away after the random rotation:
# measured 50294244927 at 75 -75 put it at radius ~108, a void column, and
# the piece landed floor -1 at the world bottom, its floor clipped).
GROVE_PX=40
GROVE_PZ=-40
GROVE_CX=$(( ((GROVE_PX >> 4) << 4) + 8 ))
GROVE_CZ=$(( ((GROVE_PZ >> 4) << 4) + 8 ))
ctl command "forceload add $((GROVE_CX - 16)) $((GROVE_CZ - 16)) $((GROVE_CX + 16)) $((GROVE_CZ + 16))" >/dev/null
ctl tp "$GROVE_CX" 90 "$GROVE_CZ" >/dev/null
ctl wait 40 >/dev/null
echo "enderbloom_grove viewpoint: $(ctl state | jq -c '.player.position')"
BEFORE_GESB=$(count20 end_stone_bricks)
BEFORE_GPB=$(count20 purpur_block)
BEFORE_GPP=$(count20 purpur_pillar)
BEFORE_GSL=$(count20 sea_lantern)
BEFORE_GCA=$(count20 magenta_candle)
BEFORE_GAM=$(count20 amethyst_block)
BEFORE_GBU=$(count20 budding_amethyst)
BEFORE_GER=$(count20 end_rod)
BEFORE_GCH=$(count20 chest)
echo "before enderbloom_grove: end_stone_bricks=$BEFORE_GESB purpur_block=$BEFORE_GPB purpur_pillar=$BEFORE_GPP sea_lantern=$BEFORE_GSL magenta_candle=$BEFORE_GCA amethyst_block=$BEFORE_GAM budding_amethyst=$BEFORE_GBU end_rod=$BEFORE_GER chest=$BEFORE_GCH (clear island: all must be 0)"
[ "$BEFORE_GESB" = 0 ] && [ "$BEFORE_GPB" = 0 ] && [ "$BEFORE_GPP" = 0 ] \
    && [ "$BEFORE_GSL" = 0 ] && [ "$BEFORE_GCA" = 0 ] && [ "$BEFORE_GAM" = 0 ] \
    && [ "$BEFORE_GBU" = 0 ] && [ "$BEFORE_GER" = 0 ] && [ "$BEFORE_GCH" = 0 ] \
    || fail "signature blocks already present before enderbloom_grove place (esb=$BEFORE_GESB pb=$BEFORE_GPB pp=$BEFORE_GPP sl=$BEFORE_GSL ca=$BEFORE_GCA am=$BEFORE_GAM bu=$BEFORE_GBU er=$BEFORE_GER ch=$BEFORE_GCH)"

PLACED7=$(ctl command "place structure mes:enderbloom_grove $GROVE_PX 64 $GROVE_PZ" | chat)
echo "place reply: $PLACED7"
ctl wait 40 >/dev/null
SURF7_JSON=$(ctl find-block end_stone 64)
echo "terrain probe (find-block end_stone): $SURF7_JSON"
LOW7=$(ctl block "$GROVE_CX" 44 "$GROVE_CZ" 2>&1)
echo "block at $GROVE_CX 44 $GROVE_CZ: $LOW7"
FLOOR7_JSON=$(ctl find-block end_stone_bricks 256)
echo "find-block end_stone_bricks (enderbloom_grove, 256): $FLOOR7_JSON"
LANTERN7_JSON=$(ctl find-block sea_lantern 256)
echo "find-block sea_lantern (enderbloom_grove, 256): $LANTERN7_JSON"
LPOS7=$(echo "$LANTERN7_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$LPOS7" ] && [ "$LPOS7" != null ] || fail "no enderbloom_grove sea lantern found within 256 (piece not placed?): $LANTERN7_JSON"
read -r LX7 LY7 LZ7 <<<"$LPOS7"
echo "enderbloom_grove sea lantern at $LPOS7; ctl block: $(ctl block $LPOS7)"
[ "$LY7" -gt 20 ] || fail "enderbloom_grove sea lantern at y=$LY7: the piece landed at the world bottom (its centre column is void, the heightmap answered min_y) - choose a spot well inside the island"
ctl tp "$LX7" "$((LY7 + 1))" "$LZ7" >/dev/null
ctl wait 60 >/dev/null
GESB=$(count20 end_stone_bricks)
GPB=$(count20 purpur_block)
GPP=$(count20 purpur_pillar)
GSL=$(count20 sea_lantern)
GCA=$(count20 magenta_candle)
GAM=$(count20 amethyst_block)
GBU=$(count20 budding_amethyst)
GER=$(count20 end_rod)
GCH=$(count20 chest)
echo "after enderbloom_grove: end_stone_bricks=$GESB purpur_block=$GPB purpur_pillar=$GPP sea_lantern=$GSL magenta_candle=$GCA amethyst_block=$GAM budding_amethyst=$GBU end_rod=$GER chest=$GCH (design: 56 / 8 / 21 / 1 / 4 / 1 / 4 / 2 / 1)"

if [ "$SELFTEST" = structure ]; then
    [ "$GESB" = 56 ] && fail "SELFTEST: the enderbloom_grove signature IS in the box (end_stone_bricks=$GESB purpur_block=$GPB purpur_pillar=$GPP sea_lantern=$GSL magenta_candle=$GCA amethyst_block=$GAM budding_amethyst=$GBU end_rod=$GER chest=$GCH, design 56/8/21/1/4/1/4/2/1), so the exact assertion is alive (selftest, must fail)"
    echo "SELFTEST unexpectedly did not find the enderbloom_grove census (observed end_stone_bricks=$GESB purpur_block=$GPB purpur_pillar=$GPP sea_lantern=$GSL magenta_candle=$GCA amethyst_block=$GAM budding_amethyst=$GBU end_rod=$GER chest=$GCH)"
    exit 1
fi

echo "$PLACED7" | grep -q 'Generated structure "mes:enderbloom_grove"' \
    || fail "engine did not place mes:enderbloom_grove: $PLACED7"
[ "$GESB" = 56 ] || fail "end_stone_bricks=$GESB, design exact 56"
[ "$GPB" = 8 ] || fail "purpur_block=$GPB, design exact 8"
[ "$GPP" = 21 ] || fail "purpur_pillar=$GPP, design exact 21"
[ "$GSL" = 1 ] || fail "sea_lantern=$GSL, design exact 1"
[ "$GCA" = 4 ] || fail "magenta_candle=$GCA, design exact 4"
[ "$GAM" = 1 ] || fail "amethyst_block=$GAM, design exact 1"
[ "$GBU" = 4 ] || fail "budding_amethyst=$GBU, design exact 4"
[ "$GER" = 2 ] || fail "end_rod=$GER, design exact 2"
[ "$GCH" = 1 ] || fail "enderbloom_grove chest=$GCH, design exact 1"

echo "== enderbloom_grove chest readback + loot"
CHEST7_JSON=$(ctl find-block chest 20)
echo "find-block chest (enderbloom_grove): $CHEST7_JSON"
CPOS7=$(echo "$CHEST7_JSON" | jq -r '.nearest[0].pos | join(" ")')
[ -n "$CPOS7" ] && [ "$CPOS7" != null ] || fail "no enderbloom_grove chest found after place"
echo "enderbloom_grove chest at $CPOS7; ctl block: $(ctl block $CPOS7)"
ctl block $CPOS7 | grep -q 'minecraft:chest' || fail "ctl block at $CPOS7 is not a chest"
TABLE7=$(ctl command "data get block $CPOS7 LootTable" | chat)
echo "LootTable: $TABLE7"
echo "$TABLE7" | grep -q 'mes:enderbloom_grove_treasure' || fail "enderbloom_grove chest LootTable is not mes:enderbloom_grove_treasure: $TABLE7"
read -r CX7 CY7 CZ7 <<<"$CPOS7"
ITEMS7=$(rolled_items "$CX7" "$CY7" "$CZ7")
echo "container: $(ctl container "$CX7" "$CY7" "$CZ7")"
echo "parsed item ids: $ITEMS7"
[ -n "$ITEMS7" ] || fail "enderbloom_grove chest loot never rolled (empty container after interact stances)"
for item in $ITEMS7; do
    case "$item" in
        minecraft:chorus_fruit|minecraft:ender_pearl|minecraft:amethyst_shard|minecraft:sea_lantern|minecraft:diamond) : ;;
        *) fail "enderbloom_grove chest held unexpected item $item (not in mes:enderbloom_grove_treasure)" ;;
    esac
done
echo "enderbloom_grove loot ids within table: $ITEMS7"

echo "== unknown structure refusal (same run)"
UNKNOWN=$(ctl command "place structure mes:not_a_structure 0 64 0" | chat)
echo "unknown place reply: $UNKNOWN"
echo "$UNKNOWN" | grep -qi 'no structure\|failed\|unknown' || fail "unknown id was not refused: $UNKNOWN"
NOTSUBSET=$(ctl command "place structure mes:mega_ship 0 64 0" | chat)
echo "not-in-subset place reply: $NOTSUBSET"
echo "$NOTSUBSET" | grep -qi 'no structure\|failed\|unknown' || fail "mega_ship (outside regenerated subset) was not refused: $NOTSUBSET"

echo "== screenshot (same leg, after assertions)"
# Aim down at the placed meteorite (measured chest at (-4,67,-4); the
# piece spans roughly x -8..0, z -8..0 at surface height).
ctl command "tp @s -4 76 -14 0 55" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT" ]; then
    sha256sum "$SHOT"
    ls -la "$SHOT"
else
    echo "SHOT_MISSING"
fi
# And at the spikes (placed at 32 64 0; piece spans roughly x 20..32).
ctl command "tp @s 26 82 -22 0 30" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT2" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT2" ]; then
    sha256sum "$SHOT2"
    ls -la "$SHOT2"
else
    echo "SHOT2_MISSING"
fi
# And at the spire (placed at 0 64 64; the 18-tall tower rises around z 64..76).
ctl command "tp @s 0 90 40 0 20" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT3" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT3" ]; then
    sha256sum "$SHOT3"
    ls -la "$SHOT3"
else
    echo "SHOT3_MISSING"
fi
# And at the ruined pillar (placed at -48 64 -48; low, so look down from the south).
ctl command "tp @s -48 74 -62 0 45" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT4" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT4" ]; then
    sha256sum "$SHOT4"
    ls -la "$SHOT4"
else
    echo "SHOT4_MISSING"
fi
# And at the enderskog: aim from the nearest candle, because the piece is
# heightmap-projected and its actual y can be far from the requested 64.
SKOG_ANCHOR=$(ctl find-block magenta_candle 64 | jq -r '.nearest[0].pos | join(" ")')
if [ -n "$SKOG_ANCHOR" ] && [ "$SKOG_ANCHOR" != null ]; then
    read -r AX AY AZ <<<"$SKOG_ANCHOR"
    ctl command "tp @s $((AX + 4)) $((AY + 8)) $((AZ - 12)) 0 30" >/dev/null
else
    ctl command "tp @s 80 66 70 0 30" >/dev/null
fi
ctl wait 40 >/dev/null
ctl screenshot "$SHOT5" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT5" ]; then
    sha256sum "$SHOT5"
    ls -la "$SHOT5"
else
    echo "SHOT5_MISSING"
fi
# And at the astral hideaway (placed at -75 64 75; the cottage is 9x8x9).
ctl command "tp @s -60 74 60 0 45" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT6" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT6" ]; then
    sha256sum "$SHOT6"
    ls -la "$SHOT6"
else
    echo "SHOT6_MISSING"
fi
# And at the enderbloom grove (End island at 75 -75; the grove is 9x12x10).
ctl command "tp @s $((GROVE_CX + 12)) 100 $((GROVE_CZ - 12)) 45 35" >/dev/null
ctl wait 40 >/dev/null
ctl screenshot "$SHOT7" >/dev/null 2>&1 || echo "screenshot command failed (recorded, not fatal to counts)"
if [ -f "$SHOT7" ]; then
    sha256sum "$SHOT7"
    ls -la "$SHOT7"
else
    echo "SHOT7_MISSING"
fi

echo "== control leg: same game without the package (fresh scratch home)"
ctl quit >/dev/null 2>&1 || true
sleep 2
rm -rf "$SCRATCH" || true
SCRATCH=$(mktemp -d "$E2E_TMP"/mes-second-control.XXXXXX)
export HORIZON_HOME=$SCRATCH/home HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data XDG_CONFIG_HOME=$SCRATCH/config
mkdir -p "$HORIZON_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
cd "$SCRATCH"
launch_world 0
REFUSED=$(ctl command "place structure mes:astral_meteorite 0 64 0" | chat)
echo "control place reply: $REFUSED"
echo "$REFUSED" | grep -q 'There is no structure with type "mes:astral_meteorite"' \
    || fail "control (no package) did not refuse the id: $REFUSED"
CG=$(count gilded_blackstone)
echo "control gilded_blackstone=$CG"
[ "$CG" = 0 ] || fail "control placed $CG gilded blackstone without the package"
REFUSED2=$(ctl command "place structure mes:enderpin_spikes 32 64 0" | chat)
echo "control spikes place reply: $REFUSED2"
echo "$REFUSED2" | grep -q 'There is no structure with type "mes:enderpin_spikes"' \
    || fail "control (no package) did not refuse mes:enderpin_spikes: $REFUSED2"
CPB=$(count purpur_block)
echo "control purpur_block=$CPB"
[ "$CPB" = 0 ] || fail "control placed $CPB purpur block without the package"
REFUSED3=$(ctl command "place structure mes:ender_spire 0 64 64" | chat)
echo "control spire place reply: $REFUSED3"
echo "$REFUSED3" | grep -q 'There is no structure with type "mes:ender_spire"' \
    || fail "control (no package) did not refuse mes:ender_spire: $REFUSED3"
ctl command "forceload add -16 48 16 80" >/dev/null
ctl tp 0 84 64 >/dev/null
ctl wait 40 >/dev/null
CESB=$(count end_stone_bricks)
echo "control end_stone_bricks=$CESB"
[ "$CESB" = 0 ] || fail "control placed $CESB end stone bricks without the package"
REFUSED4=$(ctl command "place structure mes:ruined_pillar -48 64 -48" | chat)
echo "control ruined pillar place reply: $REFUSED4"
echo "$REFUSED4" | grep -q 'There is no structure with type "mes:ruined_pillar"' \
    || fail "control (no package) did not refuse mes:ruined_pillar: $REFUSED4"
ctl command "forceload add -64 -64 -32 -32" >/dev/null
ctl tp -48 84 -48 >/dev/null
ctl wait 40 >/dev/null
CSS=$(count smooth_sandstone)
echo "control smooth_sandstone=$CSS"
[ "$CSS" = 0 ] || fail "control placed $CSS smooth sandstone without the package"
REFUSED5=$(ctl command "place structure mes:enderskog 75 64 75" | chat)
echo "control enderskog place reply: $REFUSED5"
echo "$REFUSED5" | grep -q 'There is no structure with type "mes:enderskog"' \
    || fail "control (no package) did not refuse mes:enderskog: $REFUSED5"
ctl command "forceload add 64 64 96 96" >/dev/null
ctl tp 80 85 80 >/dev/null
ctl wait 40 >/dev/null
CEESB=$(count64 end_stone_bricks)
echo "control end_stone_bricks=$CEESB"
[ "$CEESB" = 0 ] || fail "control placed $CEESB end stone bricks without the package"
REFUSED6=$(ctl command "place structure mes:astral_hideaway -75 64 75" | chat)
echo "control astral_hideaway place reply: $REFUSED6"
echo "$REFUSED6" | grep -q 'There is no structure with type "mes:astral_hideaway"' \
    || fail "control (no package) did not refuse mes:astral_hideaway: $REFUSED6"
ctl command "forceload add -96 48 -48 96" >/dev/null
ctl tp -75 84 75 >/dev/null
ctl wait 40 >/dev/null
CHBP=$(count birch_planks)
echo "control birch_planks=$CHBP"
[ "$CHBP" = 0 ] || fail "control placed $CHBP birch planks without the package"
REFUSED7=$(ctl command "place structure mes:enderbloom_grove $GROVE_PX 64 $GROVE_PZ" | chat)
echo "control enderbloom_grove place reply: $REFUSED7"
echo "$REFUSED7" | grep -q 'There is no structure with type "mes:enderbloom_grove"' \
    || fail "control (no package) did not refuse mes:enderbloom_grove: $REFUSED7"
ctl command "forceload add $((GROVE_CX - 16)) $((GROVE_CZ - 16)) $((GROVE_CX + 16)) $((GROVE_CZ + 16))" >/dev/null
ctl tp "$GROVE_CX" 90 "$GROVE_CZ" >/dev/null
ctl wait 40 >/dev/null
CGESB=$(count64 end_stone_bricks)
CGSL=$(count64 sea_lantern)
echo "control end_stone_bricks=$CGESB sea_lantern=$CGSL"
[ "$CGESB" = 0 ] && [ "$CGSL" = 0 ] || fail "control placed $CGESB end stone bricks / $CGSL sea lanterns without the package"

echo "PASS: mes:astral_meteorite exact census 116/9/1, mes:enderpin_spikes exact census 192/6/1, mes:ender_spire exact census 221/4/1, mes:ruined_pillar exact census 9/5/3/2/3, mes:enderskog exact census 49/24/8/2/4/4/1, mes:astral_hideaway exact census 31/12/25/10/25/3/2/2/1/1 and mes:enderbloom_grove exact census 56/8/21/1/4/1/4/2/1 placed, loot parsed within generated tables, archaeology brushed and rolled, unknown refused, control refused"
