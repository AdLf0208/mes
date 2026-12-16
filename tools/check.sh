#!/usr/bin/env bash
# Ladder for this port (hosted via gh-slice.sh when an author repo exists;
# local fallback leg when Tier G is skipped (no-repo)):
#   unit tests, clippy -D warnings, fmt, generator --check (incl. the
#   zero-jar-bytes audit), package build twice (byte-identical, deployed to
#   ports/mes/mes.hmod), horizon-mod check, fits at the pin.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
export TMPDIR=${TMPDIR:-$PWD/target/tmp}
mkdir -p "$TMPDIR"
export HORIZON_SDK_BASE=${HORIZON_SDK_BASE:-/home/adlf/Desktop/all_the_mods_10_rust_rewrite/ports/_shared/sdk/7ec3f5b/channel}

status=0
step() {
    echo "== $*"
    "$@" || status=1
}

step env CARGO_INCREMENTAL=0 cargo test --offline
step env CARGO_INCREMENTAL=0 cargo clippy --offline --all-targets -- -D warnings
step cargo fmt --check
step python3 tools/gen_assets.py --check
# `cargo test` writes a root Cargo.lock, and the packer would ship it.
rm -f Cargo.lock
step env CARGO_INCREMENTAL=0 cargo horizon-mod build
step cp target/horizon-mod/mes.hmod ./mes.hmod
sha1=$(sha256sum mes.hmod | cut -d' ' -f1)
step env CARGO_INCREMENTAL=0 cargo horizon-mod build
sha2=$(sha256sum target/horizon-mod/mes.hmod | cut -d' ' -f1)
if [ "$sha1" = "$sha2" ]; then
    echo "== build twice: byte-identical $sha1"
else
    echo "== build twice: DIFFER ($sha1 vs $sha2)"
    status=1
fi
step cargo horizon-mod check mes.hmod
step cargo horizon-mod fits mes.hmod --build 7ec3f5b46c2cd06bff377e8080bffef3e7edff19
echo "== package"
stat -c '%s bytes  %n' mes.hmod || status=1
sha256sum mes.hmod || status=1
echo "CHECK_EXIT:$status"
exit $status
