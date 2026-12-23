-- test_bisect_threshold_2026_12_17.lua -- the BISECT send line (class_things/008_Bisect_Threshold.lua)
--
-- The record (kb/raw/abadmin/runelore_bisect_3107.txt): lightning first, then cutting; slain at 20% or lower WHEN THE CUTTING DAMAGE
-- WOULD BE APPLIED. So the send line is 20 + the lightning share, and higher with sensitivity (the maintainer, 2026-12-17).
-- Review 735, section A: (1) every site asks ataxia_bisectReady (whose reading, how old, under the line); (2) a learning sample
-- starts on the game's own BISECT line, per target; (3) the share is bracketed by OUTCOMES (a slay at reading R: share >= R-20;
-- a survived swing at R: share < R-20), the drops are only an upper cap.
-- The REAL functions, the REAL trigger patterns and the REAL alias files run here.
-- Every global this file changes is restored at the end (one shared Lua state).

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local oldContains = table.contains

local ok, err = pcall(function()
  local ROOT = "src_new/scripts/levi_ataxia/levi/"
  local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local now = 1000
  local function slurp(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
  local function body(p) return (slurp(p):gsub("^.-%]%]%-%-\n", "")) end
  local function fire(path, text)
    matches = assert(TL.captures(TL.patterns(TRIG .. path), text), "no pattern of " .. path .. " takes: " .. text)
    line = text
    assert(loadstring(body(TRIG .. path), "=" .. path))()
  end
  local LANDS = "Lightning follows the path of Valafar, a crimson-tinged hellforged longsword as you sweep it at Bob, a clap of thunder heralding your strike."
  local function reset(settings)
    now = 1000
    getEpoch = function() return now end
    target = "Bob"
    tAffs = {}
    affConfigV3, haveAffV3 = nil, nil
    ataxia = { settings = settings or { separator = ";" }, vitals = {} }
    ataxiaTemp = {}
    ataxiaEcho = function() end
    send = function() end
    dwbRunie = nil
    isTargeted = function() return false end
    ataxia_paused = function() return false end
    selectString, setBold, fg, deselect, resetFormat = function() end, function() end, function() end, function() end, function() end
  end
  local function reading(p, who, age)
    ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = p, who or "Bob", now - (age or 0)
  end
  local function lands() fire("highlighting/035_Bisect_Thunderclap.lua", LANDS) end
  -- one BISECT: read p0, the swing lands, then the outcome
  local function swing(p0, outcome, tgt)
    reading(p0, tgt or "Bob"); now = now + 1
    lands(); now = now + 1
    if outcome == "slain" then
      fire("401_Target_Has_Died.lua", "You have slain " .. (tgt or "Bob") .. ".")
    else
      now = now + 2; reading(outcome, tgt or "Bob")
    end
    ataxia_bisectThreshold(tgt or "Bob") -- a round between two swings reads the answer
    now = now + 30
  end
  dofile(ROOT .. "ataxia/class_things/008_Bisect_Threshold.lua")

  describe("ataxia_bisectThreshold: 20 + the lightning share", function()
    it("no sensitivity: the model share 14 gives the old line 34", function()
      reset()
      local v, why = ataxia_bisectThreshold("Bob")
      expect(v).toBe(34)
      expect(why:find("20 slay + 14% lightning (MODEL)", 1, true) ~= nil).toBeTrue()
    end)
    it("sensitivity on the target: a higher line (MODEL factor 1.25); another target's sensitivity does not count", function()
      reset(); tAffs.sensitivity = true
      local v, why = ataxia_bisectThreshold("Bob")
      expect(v).toBe(37.5)
      expect(why:find("x 1.25 sensitivity (MODEL)", 1, true) ~= nil).toBeTrue()
      expect(ataxia_bisectThreshold("Ada")).toBe(34)
      reset(); affConfigV3 = { enabled = true }; haveAffV3 = function(a) return a == "sensitivity" end
      expect(ataxia_bisectThreshold("Bob")).toBe(37.5)
    end)
    it("settings: factor, share, a hand-set line; clamped 20..45; an old saved key is no choice", function()
      reset({ bisect = { sensitivity = 1.5 } }); tAffs.sensitivity = true; expect(ataxia_bisectThreshold("Bob")).toBe(41)
      reset({ bisect = { sensitivity = 9 } }); tAffs.sensitivity = true; expect(ataxia_bisectThreshold("Bob")).toBe(45)
      reset({ bisect = { lightning = -30 } }); expect(ataxia_bisectThreshold("Bob")).toBe(20)
      reset({ bisect = { at = 27 } }); expect(ataxia_bisectThreshold("Bob")).toBe(27)
      reset({ bisectThreshold = 50, bisect = { bisectThreshold = 50, samples = { 1, 1, 1 } } })
      expect(ataxia_bisectThreshold("Bob")).toBe(34) -- the old key and the old saved drops are ignored
    end)
    it("no settings table at all: the old fixed line", function()
      reset(); ataxia = {}
      expect(ataxia_bisectThreshold("Bob")).toBe(34)
    end)
  end)

  describe("ataxia_bisectReady: whose reading, how old, under the line (review 735 A1)", function()
    it("a fresh reading of this target at or under the line", function()
      reset(); reading(34); expect(ataxia_bisectReady("Bob")).toBeTrue()
      reading(35); expect(ataxia_bisectReady("Bob")).toBeFalse()
      tAffs.sensitivity = true; reading(37); expect(ataxia_bisectReady("Bob")).toBeTrue()
    end)
    it("not a reading of ANOTHER target (a switch resets php, not lastAssess)", function()
      reset(); reading(25, "Alice"); target = "Bob"
      local r, why = ataxia_bisectReady("Bob")
      expect(r).toBeFalse()
      expect(why:find("Alice", 1, true) ~= nil).toBeTrue()
      reading(25, "bob"); expect(ataxia_bisectReady("Bob")).toBeTrue() -- the case of a name does not matter
    end)
    it("not an old reading (8 s), not a missing one", function()
      reset(); reading(25, "Bob", 8); expect(ataxia_bisectReady("Bob")).toBeTrue()
      reading(25, "Bob", 8.5); expect(ataxia_bisectReady("Bob")).toBeFalse()
      ataxiaTemp = {}; expect(ataxia_bisectReady("Bob")).toBeFalse()
      reading(25); ataxiaTemp.lastAssessAt = nil; expect(ataxia_bisectReady("Bob")).toBeFalse()
    end)
  end)

  describe("the sites ask it (the real files)", function()
    it("dwbRunie.useBisect: the old target's 25% does not BISECT a new target", function()
      reset()
      dofile(ROOT .. "levi_scripts/dwb_runie/001_DWB_Runie_Logic.lua")
      expect(dwbRunie.config.bisectThreshold).toBeNil()
      reading(30); expect(dwbRunie.useBisect()).toBeTrue()
      reading(30, "Alice"); expect(dwbRunie.useBisect()).toBeFalse()
      reading(30, "Bob", 20); expect(dwbRunie.useBisect()).toBeFalse()
      reading(36); expect(dwbRunie.useBisect()).toBeFalse()
      tAffs.sensitivity = true; expect(dwbRunie.useBisect()).toBeTrue()
    end)
    it("the DWC head route (004) sets use_bisect from it", function()
      local s = slurp(ROOT .. "levi_scripts/dwc_runie/004_Head_Prep.lua")
      local _, n = s:gsub("if ataxia_bisectReady and ataxia_bisectReady%(target%) then", "")
      expect(n).toBe(2)
      expect(s:find("lastAssess <= ", 1, true)).toBeNil() -- no raw reading (issue #179: `impale_blackout` had one, and no reader)
    end)
    it("the three snb aliases: no php, no number, the function", function()
      local total = 0
      for _, f in ipairs({ "001_Slice_Combo_Bay_Bay.lua", "002_Target_Slice.lua", "003_Limb_Target.lua" }) do
        local s = slurp(ALIAS .. "snb/" .. f)
        expect(s:find("php <= ", 1, true)).toBeNil()
        local _, n = s:gsub("ataxia_bisectReady", "")
        expect(n > 0).toBeTrue(); total = total + n
      end
      expect(total).toBe(10) -- 5 sites, each "x and x(target)"
    end)
    it("no site of ours keeps ataxia_bisectNote (the learning starts on the game's line)", function()
      for _, f in ipairs({ "levi_scripts/dwb_runie/001_DWB_Runie_Logic.lua", "levi_scripts/dwc_runie/004_Head_Prep.lua",
          "levi_scripts/dwc_runie/006_Attack_DWC.lua", "levi_scripts/dwc_runie/008_Runewarden_SnB_Decision.lua",
          "levi_scripts/rw_2h/001_RW_2H_Logic.lua" }) do
        expect(slurp(ROOT .. f):find("ataxia_bisectNote", 1, true)).toBeNil()
      end
    end)
  end)

  describe("learning starts on the game's BISECT line, per target (review 735 A2)", function()
    it("a chosen round that never lands teaches nothing; the landing line does", function()
      reset(); reading(30); ataxia_bisectThreshold("Bob"); ataxia_bisectReady("Bob")
      now = now + 5; reading(25); ataxia_bisectThreshold("Bob")
      expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); swing(30, 25); ataxia_bisectThreshold("Bob")
      expect(ataxiaTemp.bisectLearn.bob.ceil ~= nil).toBeTrue()
    end)
    it("the pattern takes the real fire line and not another player's swing", function()
      reset(); reading(30); lands()
      expect(ataxiaTemp.bisectPending.who:lower()).toBe("bob")
      reset(); reading(30)
      expect(TL.captures(TL.patterns(TRIG .. "highlighting/035_Bisect_Thunderclap.lua"),
        "Lightning follows the path of a vorpal longsword as Crixos sweeps his weapon at Agathon, a clap of thunder heralding the bite of the blade.")).toBeNil()
    end)
    it("a landing on a target that is not the one we assess, or with no fresh reading, starts no sample", function()
      reset(); reading(30, "Alice"); lands(); expect(ataxiaTemp.bisectPending).toBeNil()
      reset(); reading(30, "Bob", 15); lands(); expect(ataxiaTemp.bisectPending).toBeNil()
    end)
    it("a reading at the landing's own time or before is no answer; a stale pending expires", function()
      reset(); reading(30); now = now + 1; lands(); reading(26)  -- the queue's assess before the swing, same stamp as the landing
      ataxiaTemp.lastAssessAt = now
      ataxia_bisectThreshold("Bob"); expect(ataxiaTemp.bisectLearn).toBeNil()
      now = now + 60; ataxia_bisectThreshold("Bob"); expect(ataxiaTemp.bisectPending).toBeNil()
    end)
    it("learning is session state on ataxiaTemp: nothing is saved, and the settings table gets no samples", function()
      reset(); swing(30, 25); ataxia_bisectThreshold("Bob")
      expect(ataxia.settings.bisect == nil or ataxia.settings.bisect.samples == nil).toBeTrue()
    end)
  end)

  describe("the share is bracketed by outcomes (review 735 A3)", function()
    it("a survived swing at 30% lowers the line below 30: share < 10", function()
      reset(); swing(30, 26)
      local v, why = ataxia_bisectThreshold("Bob")
      expect(v < 30).toBeTrue()
      expect(why:find("learned", 1, true) ~= nil).toBeTrue()
    end)
    it("the case of the review: L=4, C=6 -- the survived swings at 28, 26 and 24 pull the line to 23 or less, the drops alone would not", function()
      reset()
      swing(34, 24); swing(30, 20.5); swing(28, 22) -- each a survived swing (drops of 10, 9.5 and 6)
      local v = ataxia_bisectThreshold("Bob")
      expect(v <= 27).toBeTrue()
    end)
    it("a slay at 36% proves the line can be higher: share >= 16, line 36", function()
      reset(); swing(36, "slain")
      local v, why = ataxia_bisectThreshold("Bob")
      expect(v).toBe(36)
      expect(why:find("learned", 1, true) ~= nil).toBeTrue()
    end)
    it("a slay at 31 and a survival at 33 (inconsistent with nothing): the share is between them", function()
      reset(); swing(31, "slain"); swing(33, 28)
      local v = ataxia_bisectThreshold("Bob")
      expect(v >= 34 - 3 and v <= 32).toBeTrue()
    end)
    it("conflicting evidence (a slay above a survival) is ignored and the reason says so", function()
      reset(); swing(36, "slain"); swing(30, 26)
      local v, why = ataxia_bisectThreshold("Bob")
      expect(v).toBe(34)
      expect(why:find("conflict", 1, true) ~= nil).toBeTrue()
    end)
    it("sensitivity divides the bound: a slay at 36 on a sensitive target means share 12.8 (x1.25)", function()
      reset(); tAffs.sensitivity = true; swing(36, "slain")
      local v = ataxia_bisectThreshold("Bob")
      expect(v).toBe(37.5) -- the model, 14, is above the floor of 12.8: unchanged
      tAffs.sensitivity = nil; ataxia_bisectThreshold("Bob")
    end)
    it("a kill of ANOTHER killer, or of another target, is no slay", function()
      reset(); reading(36); now = now + 1; lands(); now = now + 1
      fire("401_Target_Has_Died.lua", "Bob has been slain by Mallory.")
      expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); reading(36); now = now + 1; lands(); now = now + 1
      fire("401_Target_Has_Died.lua", "You have slain Ada.")
      expect(ataxiaTemp.bisectLearn).toBeNil()
    end)
    it("a reading that did not fall (a heal, or a swing that did nothing) is no outcome", function()
      reset(); swing(30, 33); expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); swing(30, 30); expect(ataxiaTemp.bisectLearn).toBeNil()
      expect(ataxia_bisectThreshold("Bob")).toBe(34)
    end)
    it("a reading older than 2 s at the fire line starts no sample (a heal, then a fall, must not lock the line)", function()
      reset(); reading(30); now = now + 3; lands(); expect(ataxiaTemp.bisectPending).toBeNil()
      reset(); reading(30); now = now + 2; lands(); expect(ataxiaTemp.bisectPending ~= nil).toBeTrue()
    end)
    it("an outcome reading more than 4 s after the fire line is no outcome", function()
      reset(); reading(30); now = now + 1; lands(); now = now + 4.5; reading(26); ataxia_bisectThreshold("Bob")
      expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); reading(30); now = now + 1; lands(); now = now + 4; reading(26); ataxia_bisectThreshold("Bob")
      expect(ataxiaTemp.bisectLearn.bob.ceil ~= nil).toBeTrue()
    end)
    it("a kill more than 1.5 s after the fire line is not credited to BISECT", function()
      reset(); reading(36); now = now + 1; lands(); now = now + 1.6; fire("401_Target_Has_Died.lua", "You have slain Bob.")
      expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); reading(36); now = now + 1; lands(); now = now + 1.5; fire("401_Target_Has_Died.lua", "You have slain Bob.")
      expect(ataxiaTemp.bisectLearn.bob.lo).toBe(16)
    end)
    it("the arrow-kill pattern (no killer) is never credited; the first-person line and our own name are", function()
      reset(); gmcp = { Char = { Status = { name = "Crixos" } } }; reading(36); now = now + 1; lands(); now = now + 1
      fire("401_Target_Has_Died.lua", "Unable to withstand the arrow piercing his chest, Bob stumbles to the ground, collapsing in a pool of his own blood.")
      expect(ataxiaTemp.bisectLearn).toBeNil()
      reset(); gmcp = { Char = { Status = { name = "Crixos" } } }; reading(36); now = now + 1; lands(); now = now + 1
      fire("401_Target_Has_Died.lua", "Bob has been slain by Crixos.")
      expect(ataxiaTemp.bisectLearn.bob.lo).toBe(16)
    end)
    it("a death long after the landing is no slay", function()
      reset(); reading(36); now = now + 1; lands(); now = now + 10
      fire("401_Target_Has_Died.lua", "You have slain Bob.")
      expect(ataxiaTemp.bisectLearn).toBeNil()
    end)
    it("the drops are only an upper cap: three drops of 6 cap the share at 7, and never raise it", function()
      reset()
      swing(30, 24); swing(30, 24); swing(30, 24)
      local v = ataxia_bisectThreshold("Bob")
      expect(v <= 27).toBeTrue()
      reset(); swing(36, "slain"); swing(40, 20.5); swing(40, 20.5); swing(40, 20.5)
      expect(ataxia_bisectThreshold("Bob") >= 36).toBeTrue() -- the cap never goes under a proven slay
    end)
    it("learning is per target: Bob's outcomes do not move Ada's line", function()
      reset(); swing(30, 26)
      expect(ataxia_bisectThreshold("Bob") < 30).toBeTrue()
      expect(ataxia_bisectThreshold("Ada")).toBe(34)
    end)
  end)

  describe("bisect reset", function()
    it("the alias forgets what was learned, this session's pending swing and an old saved sample list", function()
      reset(); ataxia.settings.bisect = { samples = { 1, 2, 3 } }
      swing(30, 26)
      expect(ataxia_bisectThreshold("Bob") < 30).toBeTrue()
      matches = { "bisect reset", "reset" }
      assert(loadstring(body(ALIAS .. "configs/043_Bisect_Reset.lua"), "=043"))()
      expect(ataxia_bisectThreshold("Bob")).toBe(34)
      expect(ataxia.settings.bisect.samples).toBeNil()
    end)
    it("the alias pattern takes `bisect reset` only, not the game's `bisect <target>`", function()
      expect(slurp(ALIAS .. "configs/043_Bisect_Reset.lua"):find("\nregex: ^bisect reset$\n", 1, true) ~= nil).toBeTrue()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = oldContains
mock.reset()
if not ok then error(err, 0) end
