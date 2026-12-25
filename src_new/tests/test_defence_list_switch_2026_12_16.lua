--- test_defence_list_switch_2026_12_16.lua -- a curing set carries its own defence list (v4.7.709).
--
-- The fault: 2026-12-16 17:21 Central, `curingset switch infernal` typed by hand as a Bard; the infernal set still held an
-- Infernal list and SSC sent groundwatch, selfishness, conjure, lipread, weaving and scales at every prompt. Three controls:
-- (1) trigger 815 re-applies our list on a switch our own code did not send (ataxia_switchLineSeen), (2) our own switch
-- (marked by ataxia_expectSwitch) writes nothing twice, (3) three unknown-defence lines within 2 s reset the list once
-- (ataxia_defenceSpamLine, trigger 816). The REAL deffing/001 runs; the writes are recorded.

local TL = dofile("src_new/tests/trigger_lib.lua")

local NAMES = { "ataxia", "ataxiaTemp", "ataxiaTables", "ataxiaBasher", "getEpoch", "ataxia_sendCuringPriority", "ataxia_decision",
  "ataxiaEcho", "ataxia_pveListOn", "isDefenceForCurrentClass", "ataxia_defenceTakesPriority", "ataxia_pveFilterDefences",
  "ataxia_reapplyDefencePriorities", "ataxia_expectSwitch", "ataxia_switchLineSeen", "ataxia_defenceSpamLine",
  "ataxia_SWITCH_MARK_SECS", "ataxia_SPAM_LINES", "ataxia_SPAM_WINDOW", "ataxia_SPAM_COOLDOWN", "haveDef",
  "supportedDefence", "addToDefup", "addToKeepup", "toggleKeepup", "buildDefsTable", "sortedDefenceShow", "gmcp",
  "ataxia_defenceSent", "ataxia_SPAM_CAP", "ataxia_SPAM_CAP_SECS", "ataxia_defencePrioLine", "ataxia_defencePrioForget",
  "ataxia_defenceIsZero", "gotDef", "matches",
  "trueDef", "enableTrigger", "levilogin", "ataxia_prioLoginStart", "ataxia_loginTarget", "ataxia_checkMissingSwaps", "ataxia_resetSwaps",
  "ataxia_displaySwaps", "ataxia_toggleSwap", "ataxia_Echo", "echo", "cecho", "fg", "resetFormat", "registerAnonymousEventHandler" }
local saved = {}
for _, n in ipairs(NAMES) do saved[n] = _G[n] end

local sent, rows, echoes = {}, {}, {}
local NOW = 900000
local pve = false
getEpoch = function() return NOW end
ataxia_sendCuringPriority = function(c) sent[#sent + 1] = c end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = tostring(sys) .. "|" .. tostring(action) .. "|" .. tostring(why) end
ataxiaEcho = function(t) echoes[#echoes + 1] = t end
ataxia_pveListOn = function() return pve end
buildDefsTable, sortedDefenceShow = nil, nil
ataxia_pveFilterDefences, ataxia_defenceTakesPriority, isDefenceForCurrentClass = nil, nil, nil

dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua")

local function reset()
  sent, rows, echoes = {}, {}, {}
  NOW = NOW + 1000
  pve = false
  ataxiaTemp = {}
  ataxiaBasher = { enabled = false }
  gmcp = { Char = { Status = { class = "Bard" } } }
  ataxiaTables = { classDefences = { infernal = { groundwatch = "groundwatch", selfishness = "selfishness", scales = "scales" },
    serpent = { weaving = "weaving" }, bard = { lay = "lay", tune = "blade tune" }, shared = { shield = "shield" },
    curatives = { blindness = "blindness" } } }
  ataxia = { defences = {}, settings = {
    defences = { current = "bard", defup = { bard = { blindness = true, deafness = true } }, keepup = { bard = {} } },
    bashcuring = { enabled = true, installed = true, setname = "bash", active = false },
  } }
end

local function count(pat)
  local n = 0
  for _, c in ipairs(sent) do if c:find(pat, 1, true) then n = n + 1 end end
  return n
end

local FATHOM = 'I cannot fathom the meaning of "%s".'
local SORRY = 'I\'m sorry, I don\'t know what "%s" does.'

describe("a switch our own code did not send re-applies our list (trigger 815)", function()
  it("the trigger patterns match the game's lines", function()
    local p815 = TL.patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/815_Curing_Set_Switched.lua")
    expect(TL.anyMatches(p815, "You will now cure using the infernal set.")).toBeTrue()
    local p816 = TL.patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/816_Defence_Unknown_Lines.lua")
    expect(TL.anyMatches(p816, FATHOM:format("groundwatch"))).toBeTrue()
    expect(TL.anyMatches(p816, SORRY:format("lipread"))).toBeTrue()
    expect(TL.anyMatches(p816, "I cannot fathom the meaning of the universe.")).toBeFalse()
  end)

  it("a hand-typed switch: reset, then our list, once", function()
    reset()
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied")
    expect(sent[1]).toBe("curing priority defence list reset")
    expect(sent[2]).toBe("curing priority defence blindness 25 deafness 25")
    expect(#sent).toBe(2)
    expect(rows[1]:find("curing|reapply infernal", 1, true) ~= nil).toBeTrue()
  end)

  it("the same switch line twice inside a second writes once", function()
    reset()
    ataxia_switchLineSeen("infernal")
    sent = {}
    expect(ataxia_switchLineSeen("infernal")).toBe("debounced")
    expect(#sent).toBe(0)
  end)

  it("our own switch (marked) writes nothing on the line, and the mark is used up", function()
    reset()
    ataxia_expectSwitch("infernal")
    expect(ataxia_switchLineSeen("infernal")).toBe("ours")
    expect(#sent).toBe(0)
    NOW = NOW + 5
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied") -- a second, hand-typed switch is not hidden by it
  end)

  it("a mark for another set, or an old mark, hides nothing", function()
    reset()
    ataxia_expectSwitch("normal")
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied")
    reset()
    ataxia_expectSwitch("infernal")
    NOW = NOW + ataxia_SWITCH_MARK_SECS + 1
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied")
  end)

  it("the PvE list goes only into the bash set while the profile holds it", function()
    reset()
    ataxia_reapplyDefencePriorities = function(b) sent[#sent + 1] = "mode:" .. tostring(b); return 1 end
    pve = true
    ataxia_switchLineSeen("infernal")
    expect(sent[1]).toBe("mode:nil") -- nil: the re-apply's own basher rule decides
    NOW = NOW + 5
    ataxia_switchLineSeen("bash")
    expect(sent[2]).toBe("mode:true")
    ataxia_reapplyDefencePriorities = saved.ataxia_reapplyDefencePriorities
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua")
  end)

  it("every real switch site marks the switch or is named as the one that does not", function()
    local sites = {
      { "ataxia/ataxia/002_Prio_Management.lua", 2 }, { "ataxia/ataxia/008_Bash_Curing_Profile.lua", 4 },
      { "ataxia/login/001_Login_Function.lua", 1 }, { "levi_scripts/class_detect/001_Class_Detect_Engine.lua", 1 },
    }
    local marks, unmarked = 0, 0
    for _, s in ipairs(sites) do
      local f = assert(io.open("src_new/scripts/levi_ataxia/levi/" .. s[1], "rb"))
      local text = f:read("*a")
      f:close()
      local _, n = text:gsub("ataxia_expectSwitch%(", "")
      expect(n).toBe(s[2])
      marks = marks + n
    end
    expect(marks).toBe(8) -- 9 send sites; 008's install return to the old set is left to trigger 815 on purpose
    local f = assert(io.open("src_new/scripts/levi_ataxia/levi/ataxia/ataxia/008_Bash_Curing_Profile.lua", "rb"))
    local text = f:read("*a")
    f:close()
    expect(text:find("Deliberately NOT marked", 1, true) ~= nil).toBeTrue()
    unmarked = unmarked + 1
    expect(unmarked).toBe(1)
  end)
end)

describe("the spam guard (trigger 816)", function()
  it("three defence lines within 2 s: one reset, one re-apply, one echo, one decision row", function()
    reset()
    expect(ataxia_defenceSpamLine("groundwatch")).toBeFalse()
    NOW = NOW + 0.5
    expect(ataxia_defenceSpamLine("selfishness")).toBeFalse()
    NOW = NOW + 0.5
    expect(ataxia_defenceSpamLine("weaving")).toBeTrue()
    expect(count("defence list reset")).toBe(1)
    expect(sent[2]).toBe("curing priority defence blindness 25 deafness 25")
    expect(#echoes).toBe(1)
    expect(rows[1]:find("curing|defence list reset", 1, true) ~= nil).toBeTrue()
  end)

  it("the lines still in flight after the reset do not reset again (cooldown)", function()
    reset()
    for _, d in ipairs({ "groundwatch", "selfishness", "weaving" }) do ataxia_defenceSpamLine(d) end
    sent = {}
    for _, d in ipairs({ "scales", "groundwatch", "selfishness", "weaving" }) do
      NOW = NOW + 0.2
      ataxia_defenceSpamLine(d)
    end
    expect(#sent).toBe(0)
    NOW = NOW + ataxia_SPAM_COOLDOWN + 1
    for _, d in ipairs({ "scales", "groundwatch", "selfishness" }) do ataxia_defenceSpamLine(d) end
    expect(count("defence list reset")).toBe(1) -- stale again after the cooldown: a second burst is acted on
  end)

  it("slow lines, and names that are not defences, never trip it", function()
    reset()
    for _, d in ipairs({ "groundwatch", "selfishness", "weaving" }) do
      NOW = NOW + 3
      expect(ataxia_defenceSpamLine(d)).toBeFalse()
    end
    for _ = 1, 5 do expect(ataxia_defenceSpamLine("fling")).toBeFalse() end
    expect(#sent).toBe(0)
  end)

  it("with no defup profile it still resets the server's list", function()
    reset()
    ataxia.settings.defences.defup = {}
    for _, d in ipairs({ "groundwatch", "selfishness", "weaving" }) do ataxia_defenceSpamLine(d) end
    expect(sent[1]).toBe("curing priority defence list reset")
    expect(#sent).toBe(1)
  end)
end)

describe("review of v4.7.709", function()
  local function burst(names)
    local r
    for _, d in ipairs(names) do NOW = NOW + 0.3; r = ataxia_defenceSpamLine(d) end
    return r
  end

  it("MEDIUM: a foreign switch while the basher runs passes nil, so defences already up are kept", function()
    reset()
    local got = "unset"
    ataxia_reapplyDefencePriorities = function(b) got = b; return 1 end
    ataxiaBasher.enabled = true
    ataxia_switchLineSeen("infernal")
    expect(got).toBeNil()
    got = "unset"
    NOW = NOW + 5
    burst({ "groundwatch", "selfishness", "scales" })
    expect(got).toBeNil()
    ataxia_reapplyDefencePriorities = saved.ataxia_reapplyDefencePriorities
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua")
  end)

  it("MEDIUM, real re-apply: with the basher on and a defence up, the foreign switch keeps it", function()
    reset()
    ataxiaBasher.enabled = true
    ataxia.defences = { deafness = true }
    ataxia_switchLineSeen("infernal")
    expect(count("deafness 25")).toBe(1)
  end)

  it("LOW a: a name we sent ourselves in the last 2 s is not counted", function()
    reset()
    ataxia_defenceSent("groundwatch;selfishness;scales")
    expect(burst({ "groundwatch", "selfishness", "scales" })).toBeFalse()
    expect(#sent).toBe(0)
  end)

  it("LOW a: a defence our own class has, or one in no class table, is not counted", function()
    reset()
    expect(burst({ "lay", "tune", "lay", "shield", "shield", "blindness", "conjure", "conjure" })).toBeFalse()
    expect(#sent).toBe(0)
    gmcp.Char.Status.class = "Infernal"
    expect(burst({ "groundwatch", "selfishness", "scales" })).toBeFalse() -- his own class's
    expect(#sent).toBe(0)
  end)

  it("LOW a: a foreign defence list resets (the Bard on the infernal set)", function()
    reset()
    expect(burst({ "groundwatch", "selfishness", "weaving" })).toBeTrue()
    expect(count("defence list reset")).toBe(1)
  end)

  it("LOW a: after 2 resets in 60 s no third; one echo names the defence; it frees after the minute", function()
    reset()
    for _ = 1, 2 do
      expect(burst({ "groundwatch", "selfishness", "scales" })).toBeTrue()
      NOW = NOW + ataxia_SPAM_COOLDOWN + 1
    end
    sent, echoes = {}, {}
    expect(burst({ "groundwatch", "selfishness", "scales" })).toBeFalse()
    expect(#sent).toBe(0)
    expect(#echoes).toBe(1)
    expect(echoes[1]:find("scales", 1, true) ~= nil).toBeTrue()
    NOW = NOW + ataxia_SPAM_COOLDOWN + 1
    burst({ "groundwatch", "selfishness", "scales" })
    expect(#echoes).toBe(1) -- once
    NOW = NOW + ataxia_SPAM_CAP_SECS + 1
    expect(burst({ "groundwatch", "selfishness", "scales" })).toBeTrue()
  end)

  -- Until 2026-12-25 there was ONE mark and the first line took it. Two of our switches inside one round trip
  -- (ours/2026-12-17_194826_Arcturus.log:4279-4378) then made the first line a stranger's.
  it("LOW b: a mark for each switch of ours; the lines come in their order; one that the game refused goes with a later answer", function()
    reset()
    ataxia_expectSwitch("normal")
    NOW = NOW + 0.054
    ataxia_expectSwitch("alchemist")
    expect(ataxia_switchLineSeen("normal")).toBe("ours")
    expect(ataxia_switchesDue()).toBeTrue()
    expect(ataxia_switchLineSeen("alchemist")).toBe("ours")
    expect(ataxia_switchesDue()).toBeFalse()
    expect(#sent).toBe(0)
    reset()
    ataxia_expectSwitch("infernal") -- refused: no line comes
    ataxia_expectSwitch("normal")
    expect(ataxia_switchLineSeen("normal")).toBe("ours") -- the older mark goes with it
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied") -- so it hides no later hand switch
    reset()
    ataxia_expectSwitch("infernal") -- refused, and the reply to a list that we sent after it comes (002 ataxia_prioListHeader)
    local n = ataxiaTemp.switchCount
    expect(ataxia_switchesDue(n)).toBeFalse(); expect(ataxia_switchesDue(n - 1)).toBeTrue()
    ataxia_expectSwitch("normal")
    ataxia_switchesOver(n)
    expect(ataxia_switchLineSeen("infernal")).toBe("reapplied")
    expect(ataxia_switchLineSeen("normal")).toBe("ours")
    reset()
    ataxia_expectSwitch("infernal")
    NOW = NOW + 4
    expect(ataxia_switchesDue()).toBeFalse() -- no answer in 3 s: refused, not on its way
    ataxiaTemp.switchExpect = { to = "normal", at = NOW } -- the one mark of the package before this one
    expect(ataxia_switchLineSeen("normal")).toBe("reapplied")
    reset()
    ataxia_expectSwitch("normal")
    expect(ataxia_switchLineSeen("normal")).toBe("ours")
    expect(ataxia_switchLineSeen("normal")).toBe("reapplied") -- used up by the first line
  end)

  it("LOW c: the game names the bash set while the profile is away: away is cleared and the list follows pveListOn", function()
    reset()
    local s = ataxia.settings.bashcuring
    s.active, s.away = true, "normal"
    local got = "unset"
    ataxia_reapplyDefencePriorities = function(b) got = b; return 1 end
    ataxia_pveListOn = function() return s.active == true and not s.away end
    ataxia_switchLineSeen("bash")
    expect(s.away).toBeNil()
    expect(got).toBe(true)
    -- an unrelated set does not clear it
    s.away = "normal"
    NOW = NOW + 5
    ataxia_switchLineSeen("infernal")
    expect(s.away).toBe("normal")
    ataxia_pveListOn = function() return pve end
    ataxia_reapplyDefencePriorities = saved.ataxia_reapplyDefencePriorities
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua")
  end)
end)

-- 2026-12-18: `curing priority defence endure reset` went 116 times in three fights (OURS): gotDef sent it at each gain.
describe("a defence we do not keep is put to 0 once, by the game's own answer (trigger 820)", function()
  local T820 = "src_new/triggers/levi_ataxia/for_levi/leviticus/820_Defence_Priority_Answered.lua"
  local f = assert(io.open(T820, "r")); local src = f:read("*a"); f:close()
  local run = assert(loadstring(src:match("%]%]%-%-\r?\n(.*)$"), "=820"))
  local ZERO = "You have set the 'endure' defence to the 0 priority." -- ours/2026-12-17_195720_Veera.log
  local function game(text)
    matches = TL.captures(TL.patterns(T820), text)
    expect(matches ~= nil).toBeTrue()
    run()
  end
  local function endure()
    trueDef = function(d) return d end
    gmcp.Char.Defences = { Add = { name = "endure", desc = "x" } }
    gotDef()
  end
  local RESET = "curing priority defence endure reset"

  it("the reset goes until the game answers 0, then no more", function()
    reset()
    endure(); endure()
    expect(count(RESET)).toBe(2) -- no answer yet
    game(ZERO)
    for _ = 1, 10 do endure() end
    expect(count(RESET)).toBe(2)
  end)

  it("a write that raises it, a set switch and a list reset each ask once again", function()
    for _, text in ipairs({ "You have set the 'endure' defence to the 25 priority.",
      "All your defence priorities have been reset to defaults.", "switch" }) do
      reset()
      game(ZERO)
      endure()
      expect(count(RESET)).toBe(0)
      if text == "switch" then ataxia_expectSwitch("infernal"); ataxia_switchLineSeen("infernal") else game(text) end
      endure()
      expect(count(RESET)).toBe(1)
      game(ZERO)
      endure()
      expect(count(RESET)).toBe(1)
    end
  end)

  it("the answer for one defence says nothing of another", function()
    reset()
    game("You have set the 'shield' defence to the 0 priority.")
    endure()
    expect(count(RESET)).toBe(1)
  end)

  -- What we send ourselves ends the belief at once: the game's answer comes later, and a clone has none.
  it("our own write that raises it, and a clone of the set, end the belief; a reset and another defence do not", function()
    for cmd, asks in pairs({ ["curing priority defence endure 25"] = 1, ["curing priority defence shield 25 endure 20"] = 1,
      ["curing priority frozen 2;curing priority defence endure 2"] = 1, ["curingset clone serpent"] = 1,
      ["curing priority defence shield 25"] = 0, [RESET] = 0, ["curing priority defence endure 0"] = 0,
      ["curing priority endure 5"] = 0 }) do
      reset()
      game(ZERO)
      ataxia_defenceSent(cmd)
      endure()
      if count(RESET) ~= asks then error(cmd .. ": " .. count(RESET)) end
    end
  end)

  it("a reload of the script and a login ask once again: the server can be on another set", function()
    reset()
    game(ZERO)
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua")
    endure()
    expect(count(RESET)).toBe(1)
    reset()
    game(ZERO)
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/login/001_Login_Function.lua")
    ataxia_prioLoginStart = function() end
    pcall(levilogin) -- the first lines are what we ask for; the rest needs the whole profile
    endure()
    expect(count(RESET)).toBe(1)
  end)

  it("any letter case, and a defence with two names is never kept quiet", function()
    reset()
    game(ZERO)
    expect(ataxia_defenceIsZero("Endure")).toBeTrue()
    expect(ataxia_defenceIsZero(nil)).toBeFalse()
    ataxiaTables.defences = { caloric = "insulation", endure = "endure" }
    game("You have set the 'caloric' defence to the 0 priority.")
    expect(ataxia_defenceIsZero("caloric")).toBeFalse() -- `curing priority defence insulation 2` can have raised it
    expect(ataxia_defenceIsZero("insulation")).toBeFalse()
    expect(ataxia_defenceIsZero("endure")).toBeTrue()
  end)

  it("alertness still switches its own trigger on", function()
    reset()
    local on = {}
    enableTrigger = function(n) on[#on + 1] = n end
    trueDef = function(d) return d end
    for _, d in ipairs({ "shield", "alertness" }) do
      gmcp.Char.Defences = { Add = { name = d, desc = "x" } }
      gotDef()
    end
    expect(table.concat(on, ",")).toBe("Alertness Tracking")
  end)
end)

describe("the parshield swap of an old save", function()
  it("`aconfig prios` shows the new words, and the switch keeps its value", function()
    reset()
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/swaps/002_Priority_Management.lua")
    local out = {}
    local function keep(s) out[#out + 1] = tostring(s) end
    ataxia_Echo, echo, cecho, fg, resetFormat = keep, keep, keep, function() end, function() end
    ataxia.prioritySwaps = { parshield = { active = false, desc = "Temporarily ignore paralysis when shielding." } }
    ataxia_displaySwaps()
    local text = table.concat(out, "|")
    expect(text:find("Temporarily ignore paralysis when tumbling.", 1, true) ~= nil).toBeTrue()
    expect(text:find("when shielding", 1, true)).toBeNil()
    expect(ataxia.prioritySwaps.parshield.active).toBe(false)
  end)
end)

for _, n in ipairs(NAMES) do _G[n] = saved[n] end
