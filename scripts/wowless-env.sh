# Sourced by scripts/setup-wowless.sh and scripts/e2e.sh (#62).
# wowless is pinned to a commit and bumped by hand: a bump can change which
# Blizzard files wowless can't run, so review the e2e baseline when you do.
WOWLESS_COMMIT=c695caab195f06367aec63b9c7ac86241b1f390d
WOWLESS_REPO=https://github.com/wowless/wowless.git

# Outside the repo, so luacheck and the TOC check never see wowless's own Lua.
#   $WOWLESS_DIR/wowless  source and full build (about 2 GB)
#   $WOWLESS_DIR/rt       what a run needs (about 85 MB; CI caches only this)
WOWLESS_DIR=${WOWLESS_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/gua-wowless}
WOWLESS_RT=$WOWLESS_DIR/rt

# wowless builds and runs on Linux. Anywhere else, rerun the calling script in
# a Linux container (tests/e2e/Dockerfile): the build lives in the Docker
# volume "gua-wowless", the repo is mounted read-only, and logs go to $E2E_WORK
# on this machine. Remove it all with:
#   docker volume rm gua-wowless && docker rmi gua-wowless-env
# Usage: run_on_linux scripts/<script>.sh "$@"
run_on_linux() {
  [ "$(uname -s)" = Linux ] && return 0
  if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
    echo "wowless runs on Linux. On this machine it needs Docker: install or start Docker Desktop." >&2
    exit 2
  fi
  tmp=${TMPDIR:-/tmp}
  E2E_WORK=${E2E_WORK:-${tmp%/}/gua-e2e}
  mkdir -p "$E2E_WORK"
  docker build -q -t gua-wowless-env tests/e2e >/dev/null
  docker volume create gua-wowless >/dev/null
  exec docker run --rm \
    -v gua-wowless:/work -e WOWLESS_DIR=/work \
    -v "$E2E_WORK:/e2e" -e E2E_WORK=/e2e -e E2E_HOST_WORK="$E2E_WORK" \
    -v "$PWD:/gua:ro" -w /gua \
    gua-wowless-env sh "$@"
}
