#!/bin/sh
# Builds wowless (a headless WoW client) for WoW Forever, for scripts/e2e.sh.
# Pinned commit and paths: scripts/wowless-env.sh. On macOS it runs in Docker.
# From scratch it takes 20 to 40 minutes: it compiles wowless and its C/C++
# libraries (vcpkg) and downloads about 58 MB of Forever game data from
# Blizzard's public CDN. When the pinned commit and patch are already built,
# it only says so.
# Usage (repo root): sh scripts/setup-wowless.sh
set -eu
. scripts/wowless-env.sh
run_on_linux scripts/setup-wowless.sh "$@"

PATCH=tests/e2e/wowless.patch
stamp="$WOWLESS_COMMIT $(sha256sum "$PATCH" | cut -d' ' -f1)"
if [ -f "$WOWLESS_RT/STAMP" ] && [ "$(cat "$WOWLESS_RT/STAMP")" = "$stamp" ]; then
  echo "wowless $WOWLESS_COMMIT is built."
  exit 0
fi

patch=$(cd "$(dirname "$PATCH")" && pwd)/$(basename "$PATCH")
src=$WOWLESS_DIR/wowless
mkdir -p "$src"
cd "$src"
[ -d .git ] || { git init -q; git remote add origin "$WOWLESS_REPO"; }
if [ "$(git rev-parse -q --verify HEAD || true)" != "$WOWLESS_COMMIT" ]; then
  git fetch -q --depth 1 origin "$WOWLESS_COMMIT"
  git checkout -q -f "$WOWLESS_COMMIT"
fi
git submodule update --init --depth 1 -q

# Local fix until upstream has one: tools/fetch.lua can't download db2/Item.db2
# for Forever build 70888, which stops the data build. The patch skips that
# table; GUA uses no item data.
if ! git apply --reverse --check "$patch" 2>/dev/null; then
  git checkout -q -- .
  git apply "$patch"
fi

cmake --preset default >/dev/null
cmake --build --preset default --target wowless_wowf wowf wowf_schema.sqlite3

# A run needs only these, read relative to the folder it runs in.
rm -rf "$WOWLESS_RT"
mkdir -p "$WOWLESS_RT/build/extracts"
cp build/wowless_wowf build/wowf_data.sqlite3 "$WOWLESS_RT/build/"
cp -R build/extracts/wowf "$WOWLESS_RT/build/extracts/"
echo "$stamp" > "$WOWLESS_RT/STAMP"
echo "wowless $WOWLESS_COMMIT is built."
