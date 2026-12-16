#!/usr/bin/env bash
# Fail-capable e2e for the regenerated mes subset (no-repo local fallback
# form: the shared pin game + ctl, package loaded with --dev-mod; hosted
# Tier G is skipped (no-repo) for this port — see notes.md).
#
# Main leg: /place structure mes:astral_meteorite in the End, exact design
# census readbacks (gilded 116 / crying 9 / chest 1 from src/runtime.rs),
# chest loot rolled and parsed, unknown-structure refusal, screenshot.
# Control leg (same script): same game without the package refuses the id.
# SELFTEST=structure inverts the exact gilded count and must FAIL (EXIT:1).
set -uo pipefail
trap 'echo "FAILED at line $LINENO: $BASH_COMMAND" >&2' ERR

CLONE=${CLONE:-/home/adlf/Desktop/all_the_mods_10_rust_rewrite}
PORT=$CLONE/ports/mes
BIN=${BIN:-$CLONE/ports/_shared/bin/horizon-7ec3f5b}
EVIDENCE=${EVIDENCE:-$CLONE/ports/_shared/evidence/mes-first-7ec3f5b/e2e}
CTL=${CTL:-$BIN/horizon-ctl}
GAME=${GAME:-$BIN/horizon-client}
RES=${RES:-/home/adlf/Desktop/horizon/.local/horizon-client/26.3}
PACKAGE=${PACKAGE:-$PORT/mes.hmod}
SELFTEST=${SELFTEST:-0}
E2E_TMP=${E2E_TMP:-$HOME/.cache/horizon-e2e/scratch}
SOCK=${SOCK:-$E2E_TMP/mes-first.sock}
SHOT=${SHOT:-$EVIDENCE/meteorite.png}

for f in "$CTL" "$GAME"; do
    [ -x "$f" ] || { echo "missing binary: $f" >&2; exit 1; }
done
[ -f "$PACKAGE" ] || { echo "missing package: $PACKAGE" >&2; exit 1; }
[ -d "$RES/assets" ] || { echo "missing prepared resources: $RES" >&2; exit 1; }
mkdir -p "$EVIDENCE" "$E2E_TMP"
if [ "$SELFTEST" = structure ]; then LOG=${LOG:-$EVIDENCE/e2e-selftest.log}; else LOG=${LOG:-$EVIDENCE/e2e-main.log}; fi
exec > >(tee "$LOG") 2>&1

SCRATCH=$(mktemp -d "$E2E_TMP"/mes-first.XXXXXX)
export HORIZON_HOME=$SCRATCH/home HORIZON_LAUNCHER_HOME=$SCRATCH/launcher
export XDG_DATA_HOME=$SCRATCH/data XDG_CONFIG_HOME=$SCRATCH/config
export HORIZON_NO_AUDIO=1 HORIZON_LAUNCHER_NO_SELF_UPDATE=1
mkdir -p "$HORIZON_HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
cd "$SCRATCH"

ctl() { "$CTL" --socket "$SOCK" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
chat() { jq -r '.chat | join("\n")'; }
count() { ctl find-block "$1" 48 | jq -r '.count'; }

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
        ctl launch --game "$GAME" --headless --resources "$RES" --no-pause >/dev/null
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

if [ "$SELFTEST" = structure ]; then
    [ "$GILD" = 116 ] && fail "SELFTEST: the meteorite signature IS in the box (gilded_blackstone=$GILD crying_obsidian=$CRY chest=$CHEST, design 116/9/1), so the exact assertion is alive"
    echo "SELFTEST unexpectedly did not find the design census"
    exit 1
fi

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

echo "== unknown structure refusal (same run)"
UNKNOWN=$(ctl command "place structure mes:not_a_structure 0 64 0" | chat)
echo "unknown place reply: $UNKNOWN"
echo "$UNKNOWN" | grep -qi 'no structure\|failed\|unknown' || fail "unknown id was not refused: $UNKNOWN"
NOTSUBSET=$(ctl command "place structure mes:mega_ship 0 64 0" | chat)
echo "not-in-subset place reply: $NOTSUBSET"
echo "$NOTSUBSET" | grep -qi 'no structure\|failed\|unknown' || fail "mega_ship (outside regenerated subset) was not refused: $NOTSUBSET"

echo "== screenshot (same leg, after assertions)"
# Aim down at the placed structure (measured chest at (-4,67,-4); the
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

echo "== control leg: same game without the package (fresh scratch home)"
ctl quit >/dev/null 2>&1 || true
sleep 2
rm -rf "$SCRATCH" || true
SCRATCH=$(mktemp -d "$E2E_TMP"/mes-first-control.XXXXXX)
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

echo "PASS: mes:astral_meteorite regenerated subset placed with exact census 116/9/1, loot parsed, unknown refused, control refused"
