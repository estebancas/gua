---
name: e2e-test
description: Write, change or debug GUA's end-to-end smoke test, which runs the addon headless in wowless with Forever's real Blizzard UI code. Use when a change touches load order, `ns` sharing between files, events, slash commands, timers or saved variables; when adding a feature that should be checked end to end; when the `e2e` CI job fails; or when asked for an "e2e", "smoke" or "wowless" test.
---

# GUA end-to-end tests with wowless

busted (`spec/`) tests pure logic in `Logic.lua`. The e2e test covers what busted can't: GUA loading in a WoW client with the other files, events, `/gua`, timers and the `GUADB` round trip. It runs in [wowless](https://github.com/wowless/wowless), a headless WoW client, with WoW Forever's real FrameXML. Research and trial: issue #47. CI job: issue #62.

## Files

| Path | What |
|---|---|
| `tests/e2e/GUASmokeTest/` | The test addon: `GUASmokeTest.toc` (`## Dependencies: gua`) and `Smoke.lua`. Dev only: not in `gua.toc`, ignored by `.pkgmeta`, never shipped. |
| `scripts/e2e.sh` | Runs the baseline and two GUA runs, then prints `PASS` or `FAIL` (exit 0 or 1). On macOS it runs itself inside Docker. |
| `scripts/setup-wowless.sh` | Builds wowless at the pinned commit, with `tests/e2e/wowless.patch`, outside the repo (`~/.cache/gua-wowless`; on macOS the Docker volume `gua-wowless`). |
| `scripts/wowless-env.sh` | The pinned wowless commit, the paths, and the switch to Docker on anything but Linux. |
| `tests/e2e/Dockerfile` | The Linux build tools for macOS. CI installs the same packages natively. |
| `tests/e2e/wowless.patch` | Skips `db2/Item.db2`, which wowless can't download for Forever build 70888. Drop it once upstream is fixed. |

## Run it

```sh
sh scripts/setup-wowless.sh   # once; from scratch 20 to 40 minutes, then seconds
sh scripts/e2e.sh             # about 10 seconds
```

On macOS both need Docker Desktop running. Logs land in `$TMPDIR/gua-e2e/` (the last lines of the output say where); set `E2E_WORK` to change it.

`e2e.sh` runs wowless three times:

1. **Baseline:** Blizzard's UI with an empty addon. wowless can't run every Blizzard file (about 23 error locations in gamepad bars, keybindings and loot UI). These are recorded and ignored.
2. **Run 1:** GUA and `GUASmokeTest`. Login events fire, the smoke steps run, logout saves `GUADB`.
3. **Run 2:** the same, starting from run 1's saved `GUADB`, like a `/reload`.

It fails when:

- a step prints `GUASMOKE FAIL`;
- `GUASMOKE END` never prints (something errored before it);
- an error location appears that the baseline doesn't have;
- the `enabled` value at the end of run 1 isn't the value at the start of run 2.

## How wowless runs an addon

These are facts from the trial on #47. Rely on them when writing steps.

- **Load order:** Blizzard addons, then the addon folders given with `-a`, dependencies first. Addons in sibling folders of a given folder load too, so the baseline's empty addon lives in its own parent folder.
- **Saved variables:** read from `out/wowf/SavedVariables/<addon>.lua` before `ADDON_LOADED`, written after `PLAYER_LOGOUT`. `e2e.sh` deletes them before run 1.
- **Events that fire,** in this order: `UPDATE_BINDINGS` (during loading), `ADDON_LOADED` for each addon (GUA, then `GUASmokeTest`), `PLAYER_LOGIN`, `UPDATE_CHAT_WINDOWS`, `VARIABLES_LOADED`, `PLAYER_ENTERING_WORLD (true, false)`, `TRIAL_STATUS_UPDATE`, `DISPLAY_SIZE_CHANGED`, `SPELLS_CHANGED`, `COOLDOWN_VIEWER_DATA_LOADED`, `COMBAT_LOG_APPLY_FILTER_SETTINGS`; then the `update` script; then `PLAYER_LOGOUT`. Nothing else, so no combat, taxi, zone or level events. `e2e.sh` runs only the `update` script (`-s update`); the other wowless scripts (`combat`, `events`, `slashcmds`, `clicks` and more) hit too many wowless gaps.
- **Time:** `GetTime()` starts at 1234. The `update` script moves the clock 2, 4, 8 up to 4096 seconds (8190 in all), then 10 steps of 0.1 seconds. `C_Timer.After` and `NewTimer` callbacks fire as the clock passes them.
  - **`C_Timer.NewTicker` runs once** when no iteration count is given (in WoW it repeats forever). Don't test repeat behaviour of tickers.
- **Output:** `print` goes to the default chat frame and shows in the log as `[ChatFrame1] <text>`, with color codes kept. `e2e.sh` reads results only from these lines.
- **Errors** are logged as `[time] error: <path>:<line>: <message>`, with a Lua traceback after it. wowless keeps running and **always exits 0**, so the log is the only verdict. Paths use backslashes for Blizzard files.
- **What it does not model:** rendering (no sizes, positions or visibility you can trust), combat lockdown, taint and protected frames, real unit or world data (`UnitLevel`, XP, zone, flight paths return stubs or nothing).
- **Full mode is required.** `--lite` skips FrameXML, so `SlashCmdList`, `print` and the chat frame don't exist.

## Write a step

Steps live in `tests/e2e/GUASmokeTest/Smoke.lua`. Read it first and follow its helpers rather than adding a new style.

- **`check(name, ok, detail)`** prints `GUASMOKE PASS <name>` or `GUASMOKE FAIL <name>: <detail>`. One check per behaviour, with a name that says what should be true ("/gua toggle flips enabled"), and a `detail` that shows the actual value.
- **Drive GUA only through what a player or WoW could do:** `SlashCmdList.GUA("<args>")`, globals GUA owns (`GUADB`), and events wowless fires. `ns` is private to GUA's files. Don't add a test hook to the shipped addon just for the e2e test; ask the owner first if a feature can't be reached any other way.
- **Wrap every call into GUA in `pcall`** and `check` the result, so one error fails that step and the rest still run. An error that escapes stops `END` from printing, which still fails the run, but with less detail.
- **Paths in errors** of GUA files start with the work folder, like `\e2e\addons\gua\Core.lua:69`.
- **Restore what you change,** except `enabled`, which the reload check relies on. For example, `/gua debug` is run twice so debug ends off.
- **Timed behaviour** (reminders, delays): use `later(seconds, name, fn)` from the login steps, with `seconds` past the moment GUA's own timer should have fired and at most `LAST` (7000). `fn` checks what GUA's timer should have done, so a timer that never fired fails that check. `END` prints at `LAST + 1`, after every timed check.
- **Saved data:** when a feature adds a key to `DEFAULTS` or a migration step, check the key after login in both runs. In run 2 the value must be the one run 1 saved, not the default.
- **Lint:** `Smoke.lua` is checked by luacheck like any other file. Add WoW globals it uses to `.luacheckrc` `read_globals` the same as for addon code.

### Prove the step can fail

A step that can't fail proves nothing. Before finishing, break the behaviour in your working copy, run `sh scripts/e2e.sh`, and confirm it fails with your step's name. Then undo the break. These breaks were each caught in the trial and should stay caught:

| Break | Fails with |
|---|---|
| `Commands.lua`: toggle writes `ns.db.enabeld` | `FAIL /gua toggle flips enabled` |
| `Core.lua`: a call to `C_Timer.Aftr(1, function() end)` | New error `Core.lua:<line>: attempt to call field 'Aftr'` |
| `gua.toc`: `Commands.lua` removed | `FAIL /gua is registered` |
| `Core.lua`: `ns.db = GUADB` removed | Errors in `Core.lua` and `Commands.lua`: `attempt to index field 'db' (a nil value)` |

## When the e2e job fails

1. Read the `FAIL` lines and the error block under them. The full logs are `run1.log`, `run2.log` and `baseline.log` in the folder `e2e.sh` prints at the end (in CI, the `e2e-logs` artifact of the failed run).
2. **An error in a GUA file:** our bug. Fix the code, not the test.
3. **An error only inside Blizzard code:** suspect wowless first (it is pre-alpha). Check whether GUA's change could cause it, for example by hooking or replacing a Blizzard frame. If it is wowless's own gap, say so in the PR and leave the fix to the owner. Never add an allowlist of errors to make the job pass.
4. **A wowless or Forever build bump** can change the baseline and the data download. Bump `WOWLESS_COMMIT` in `scripts/wowless-env.sh` by hand, in its own PR, and check whether `wowless.patch` still applies and is still needed.

## What still needs the game

The e2e test does not replace the manual steps in `.claude/testing-debugging/checklist.md`: how frames look, anything in combat, taint, and real game data (XP, rested state, flights, zones). Say in the PR which of those a change needs and that they were not checked.
