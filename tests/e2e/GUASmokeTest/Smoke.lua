-- GUA's end-to-end smoke test (#62). scripts/e2e.sh runs it in wowless, after
-- GUA, twice: run 2 starts from the GUADB that run 1 saved.
-- Each check prints "GUASMOKE PASS <name>" or "GUASMOKE FAIL <name>: <detail>"
-- to the chat frame, which wowless writes to its log, where e2e.sh reads it.
-- How to add a step: .claude/skills/e2e-test/SKILL.md.

local failures = 0

local function say(...)
  print("GUASMOKE", ...)
end

local function check(name, ok, detail)
  if ok then
    say("PASS", name)
  else
    failures = failures + 1
    say("FAIL", name .. ": " .. tostring(detail))
  end
end

-- Runs fn; an error in it fails the step called name instead of ending the test.
local function step(name, fn)
  local ok, err = pcall(fn)
  if not ok then
    check(name, false, err)
  end
end

-- Timed checks run as wowless moves the game clock (8190 seconds in all), so
-- every check must be due before END at LAST + 1.
local LAST = 7000
local function later(seconds, name, fn)
  assert(seconds <= LAST, "later() past " .. LAST .. " seconds: " .. name)
  C_Timer.After(seconds, function()
    step(name, fn)
  end)
end

local function slash(args)
  return pcall(SlashCmdList.GUA, args)
end

local function onLogin()
  check("GUADB exists", type(GUADB) == "table", type(GUADB))
  if type(GUADB) ~= "table" then
    return -- END never prints, so the run fails
  end
  say("START enabled=" .. tostring(GUADB.enabled))
  check("defaults merged", GUADB.version == 1 and type(GUADB.debug) == "boolean", GUADB.version)

  local cmd = SlashCmdList and SlashCmdList.GUA
  check("/gua is registered", type(cmd) == "function", type(cmd))
  if type(cmd) ~= "function" then
    return
  end

  -- enabled stays flipped: run 2 checks that the reload kept it.
  local before = GUADB.enabled
  local ok, err = slash("toggle")
  check("/gua toggle runs", ok, err)
  check("/gua toggle flips enabled", GUADB.enabled == not before, GUADB.enabled)

  before = GUADB.debug
  ok, err = slash("debug")
  check("/gua debug runs", ok, err)
  check("/gua debug flips debug", GUADB.debug == not before, GUADB.debug)
  slash("debug") -- put debug back

  ok, err = slash("version")
  check("/gua version runs", ok, err)
  ok, err = slash("nonsense")
  check("/gua unknown command falls back to help", ok, err)

  later(60, "game time passes and GUADB is still there", function()
    check("game time passes and GUADB is still there", type(GUADB) == "table", type(GUADB))
  end)

  C_Timer.After(LAST + 1, function()
    say("END enabled=" .. tostring(GUADB.enabled), "failures=" .. failures)
  end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  step("login steps", onLogin)
end)
