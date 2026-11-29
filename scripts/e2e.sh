#!/bin/sh
# End-to-end smoke test (#62): runs GUA in wowless, a headless WoW client, with
# WoW Forever's real Blizzard UI code, and prints PASS or FAIL (exit 0 or 1).
# Needs scripts/setup-wowless.sh once. On macOS it runs in Docker.
#
# 1. Baseline: Blizzard's UI with an empty addon, to learn which errors are
#    wowless's own (it can't run every Blizzard file).
# 2. Run 1 and run 2: GUA plus the test addon tests/e2e/GUASmokeTest. Run 2
#    loads the saved variables run 1 wrote at logout, like a /reload.
# FAIL when a smoke step fails or never finishes, when an error location shows
# up that the baseline doesn't have (GUA's own, or GUA breaking Blizzard code),
# or when the setting toggled in run 1 isn't back in run 2. wowless exits 0
# even after errors, so the logs are the only verdict.
# Logs: run1.log, run2.log, baseline.log in $E2E_WORK (printed at the end).
# How to write a step: .claude/skills/e2e-test/SKILL.md.
# Usage (repo root): sh scripts/e2e.sh
set -u
. scripts/wowless-env.sh
run_on_linux scripts/e2e.sh "$@"

if [ ! -x "$WOWLESS_RT/build/wowless_wowf" ]; then
  echo "wowless isn't built. Run: sh scripts/setup-wowless.sh" >&2
  exit 2
fi

tmp=${TMPDIR:-/tmp}
W=${E2E_WORK:-${tmp%/}/gua-e2e}
A=$W/addons
# The baseline addon lives apart: wowless also loads addons in folders next to
# the one it is given.
E=$W/baseline-addons
rm -rf "$A" "$E" "$W"/*.log "$W/baseline.errors"
mkdir -p "$A/gua" "$E/Empty"

# Copy gua.toc and the files it lists, nothing else, like the packaged zip.
cp gua.toc "$A/gua/"
grep -v '^#' gua.toc | tr -d '\r' | while IFS= read -r f; do
  if [ -n "$f" ]; then
    mkdir -p "$A/gua/$(dirname "$f")"
    cp "$f" "$A/gua/$f"
  fi
done
# The test addons get gua.toc's Interface number, so a patch bump needs no edit here.
interface=$(grep '^## Interface:' gua.toc | tr -d '\r')
cp -R tests/e2e/GUASmokeTest "$A/"
sed "s/^## Interface:.*/$interface/" tests/e2e/GUASmokeTest/GUASmokeTest.toc > "$A/GUASmokeTest/GUASmokeTest.toc"
printf '%s\n## Title: Empty\n' "$interface" > "$E/Empty/Empty.toc"

cd "$WOWLESS_RT"
saved=out/wowf/SavedVariables
rm -rf "$saved"

# -s update: only the script that moves the clock (timers fire). The other
# wowless scripts (clicks, combat, events, ...) mostly hit wowless's own gaps.
wl() { build/wowless_wowf run -p wowf -s update -l 1 "$@" >/dev/null 2>&1; }
errors() { grep -o '\] error: [^:]*:[0-9]*' "$1" | sed 's/^\] error: //' | sort -u; }
chat() { grep -o '\[ChatFrame1\] .*' "$1" | sed 's/^\[ChatFrame1\] //'; }

fail=0
bad() { echo "  FAIL: $*"; fail=1; }

echo "Baseline (Blizzard UI only)..."
wl -a "$E/Empty" -o "$W/baseline.log"
errors "$W/baseline.log" > "$W/baseline.errors"
echo "  $(wc -l < "$W/baseline.errors" | tr -d ' ') error locations in Blizzard code (wowless gaps, ignored)"
rm -rf "$saved"

end1=x
start2=y
for run in 1 2; do
  log=$W/run$run.log
  echo
  echo "=== Run $run: GUA loaded, login, smoke steps, logout"
  wl -a "$A/gua" -a "$A/GUASmokeTest" -o "$log"
  echo "--- GUA chat output:"
  chat "$log" | grep -v GUASMOKE | grep -i 'GUA' | sed 's/|c[fF][fF][0-9a-fA-F]\{6\}//g; s/|r//g; s/^/  /'
  echo "--- Smoke steps:"
  chat "$log" | grep GUASMOKE | sed 's/GUASMOKE /  /'
  chat "$log" | grep -q 'GUASMOKE FAIL' && bad "a smoke step failed"
  chat "$log" | grep -q 'GUASMOKE END' || bad "the smoke test did not finish (see the errors below)"
  new=$(errors "$log" | comm -13 "$W/baseline.errors" -)
  if [ -n "$new" ]; then
    bad "errors the baseline doesn't have:"
    # printf, not echo: dash's echo reads the backslashes in paths as escapes.
    printf '%s\n' "$new" | while IFS= read -r loc; do
      grep -F -m1 -A3 "error: $loc" "$log" | sed 's/^/    /'
    done
  else
    echo "  No new errors."
  fi
  start=$(chat "$log" | grep -o 'GUASMOKE START enabled=[a-z]*' | sed 's/.*=//')
  end=$(chat "$log" | grep -o 'GUASMOKE END enabled=[a-z]*' | sed 's/.*=//')
  if [ "$run" = 1 ]; then end1=${end:-?}; else start2=${start:-?}; fi
done

echo
echo "--- Saved variables after run 2 ($saved/gua.lua):"
sed 's/^/  /' "$saved/gua.lua" 2>/dev/null || bad "GUA wrote no saved variables"
if [ "$end1" = "$start2" ]; then
  echo "  Reload kept the setting: run 1 ended with enabled=$end1, run 2 started with enabled=$start2."
else
  bad "reload lost the setting: run 1 ended with enabled=$end1, run 2 started with enabled=$start2"
fi

echo
echo "Logs: ${E2E_HOST_WORK:-$W}"
[ "$fail" = 0 ] && echo "PASS" || echo "FAIL"
exit "$fail"
