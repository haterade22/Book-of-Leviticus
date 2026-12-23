-- The Bard refrains against the game's song records, re-captured 2026-12-16 (kb/raw/abadmin/README.md):
-- each Composition song now states "When refrained: ..." (kb/combat/bard-composition.md).
-- Each case names its break-back: the regression that must make it fail.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local fileOk, fileErr = pcall(function()
local TL = dofile("src_new/tests/trigger_lib.lua")
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local NOMOS_TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/composition/008_Nomos_-_Shield_or_Rebounding.lua"
local AB = "kb/raw/abadmin/"

local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), p)) end

-- The record in force of each song: the 2026-12-16 capture (the newest file of its id).
local SONGS = { paean = 3170, bhajan = 3174, gusheh = 3176, ode = 3182, ghazal = 3183, elegy = 3184, prosodion = 3186 }
local function refrainOf(song)
  local text = read(AB .. "composition_" .. song .. "_" .. SONGS[song] .. "@2026-12-16.txt")
  return text:match("When refrained: gives (%a+)%.")
end

local function load()
  target, tAffs, ataxiaTemp, affTimers = "Bob", {}, {}, {}
  ataxia = { settings = { separator = ";" }, afflictions = {} }
  stopClock = function() end
  haveAffV3 = function(a) return tAffs[a] == true end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  bard = nil
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
end

describe("Bard refrains follow the song records of 2026-12-16", function()
  -- Break-back: give one REFRAIN_AFFS row another affliction (prosodion -> deafness).
  it("each REFRAIN_AFFS row gives what its song's record says", function()
    load()
    local seen = {}
    for _, row in ipairs(bard.REFRAIN_AFFS) do
      expect(row.aff).toBe(refrainOf(row.song))
      seen[row.song] = true
    end
    for song in pairs(SONGS) do expect(seen[song]).toBe(true) end
  end)

  it("the nomos record breaks shield or prismatic first, rebounding only when neither is up", function()
    local text = read(AB .. "composition_nomos_3175@2026-12-16.txt"):gsub("\r?\n", " ")
    expect(text:find("When refrained: breaks shield and prismatic if either is present. If neither is present, breaks any aura of rebounding", 1, true) ~= nil).toBe(true)
  end)

  -- Break-back: the old body, `if tAffs.shield then erAff("shield") else erAff("rebounding") end`.
  it("the nomos anti-weapon line erases rebounding, and the shield we believed", function()
    load()
    tAffs.shield, tAffs.rebounding = true, true
    local text = "Your nomos sings out as it shatters the anti-weapon field surrounding Bob."
    matches, line = TL.captures(TL.patterns(NOMOS_TRIG), text), text
    expect(matches ~= nil).toBe(true)
    body(NOMOS_TRIG)()
    expect(tAffs.rebounding).toBe(false)
    expect(tAffs.shield).toBe(false)
  end)

  it("the rapier's anti-weapon line erases rebounding and leaves the shield", function()
    load()
    tAffs.shield, tAffs.rebounding = true, true
    local text = "The anti-weapon field surrounding Bob shatters under the point of your rapier."
    matches, line = TL.captures(TL.patterns(NOMOS_TRIG), text), text
    expect(matches ~= nil).toBe(true)
    body(NOMOS_TRIG)()
    expect(tAffs.rebounding).toBe(false)
    expect(tAffs.shield).toBe(true)
  end)

  -- Break-back: drop the target guard (the review of cab4f6d9: a group fight, another victim's aura).
  it("another victim's anti-weapon line leaves our target's rebounding", function()
    load()
    tAffs.shield, tAffs.rebounding = true, true
    local text = "Your nomos sings out as it shatters the anti-weapon field surrounding Alice."
    matches, line = TL.captures(TL.patterns(NOMOS_TRIG), text), text
    expect(matches ~= nil).toBe(true)
    body(NOMOS_TRIG)()
    expect(tAffs.rebounding).toBe(true)
    expect(tAffs.shield).toBe(true)
  end)

  it("the trigger is live", function()
    expect((TL.isLive(NOMOS_TRIG))).toBe(true)
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
if not fileOk then error("test_bard_refrain_records_2026_12_16.lua stopped early: " .. tostring(fileErr)) end
