-- test_lupus_avatar_2026_12_19.lua -- the Hunter's Avatar (Season 3, shrine to Lupus): CLAW, FRENZY, DEVOUR in every bash
--
-- The maintainer, 2026-12-19: "We need to add these abilities, when we are this avatar to all bashing immediately so I can
-- use it now." Game text: kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt (the three boons, the sanctify lines).
-- REAL code: misc_scripts/005 (the tower gate), basher/001 (ataxiaBasher_lycanRound and the hook in assembleAttack),
-- mnemosyne/004 (the flags, M.onLupusAvatar), trigger mnemosyne/154 (the howl line). Globals put back at the end.

require("mock_mudlet")

local RAW = "kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt"
local f = assert(io.open(RAW, "rb")); local RAWTEXT = f:read("*a"):gsub("\r\n", "\n"); f:close()
local function raw(l) assert(RAWTEXT:find(l, 1, true), "not in " .. RAW .. ": " .. l); return l end

local saved = {}
for _, k in ipairs({ "target", "getEpoch", "ataxiaBasher_assembleBattlerage", "mnemLycClaws", "mnemLycFury", "mnemLycFangs",
  "ataxiaTemp", "ataxiaAttackDps", "ataxiaBasher_bmPhoenixDue", "ataxiaBasher_bmPhoenixLine", "ataxiaBasher_bmPhoenixSay", "ataxiaBasher_shinNow", "ataxiaBasher_safeHpp", "ataxiaBasher_dsAlert",
  "ataxiaBasher_psionForesight", "ataxiaBasher_psionBattlerage", "ataxiaBasher_goldenDragonBattlerage", "ataxiaBasher_dwKeeper",
  "ataxiaBasher_dwBattlerage", "ataxiaBasher_rwBattlerage" }) do saved[k] = _G[k] end
local savedMnem = ataxia and ataxia.mnemosyne

ataxia = ataxia or {}
ataxia.settings = ataxia.settings or { separator = ";" }
ataxia.vitals = ataxia.vitals or {}
ataxiaBasher = ataxiaBasher or {}
ataxiaTemp = {}
gmcp = gmcp or {}
local LEVI = "src_new/scripts/levi_ataxia/levi/ataxia/"
dofile(LEVI .. "misc_scripts/005_Tower_Boons.lua")
dofile(LEVI .. "basher/001_Bashing_Functions.lua")
-- The phoenix gate lives in basher/002 (beside the Blademaster round); only its three functions are loaded from it.
do
  local fh = assert(io.open(LEVI .. "basher/002_Class_Bashing.lua", "r")); local src = fh:read("*a"); fh:close()
  for _, name in ipairs({ "Due", "Line", "Say" }) do
    local fn = assert(src:match("\n(function ataxiaBasher_bmPhoenix" .. name .. "%(.-\nend)\n"), "no ataxiaBasher_bmPhoenix" .. name .. " in basher/002")
    assert((loadstring or load)(fn))()
  end
end

local clock = 5000
getEpoch = function() return clock end
function ataxiaBasher_assembleBattlerage() return "BRAGE;" end
local denizens = 1
local echoes = {}
ataxia.mnemosyne = {
  _denizenCount = function() return denizens end,
  _quiet = function() return true end,
  echo = function(m) echoes[#echoes + 1] = m end,
}
dofile(LEVI .. "mnemosyne/004_Parsers.lua")
local M = ataxia.mnemosyne

local function reset()
  target = "wolf"
  ataxiaTemp = {}
  clock, denizens = 5000, 1
  mnemLycClaws, mnemLycFury, mnemLycFangs = false, false, false
end

-- FRENZY's own line through the real trigger 824 (kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt).
local function frenzyLine()
  local savedLine, savedHl, savedDps = line, leviHighlight, ataxiaAttackDps
  leviHighlight, ataxiaAttackDps = nil, nil
  line = "With a bestial howl you surrender to lycanthropic fury"
  dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/824_Attack_Line.lua")
  line, leviHighlight, ataxiaAttackDps = savedLine, savedHl, savedDps
end

describe("The Hunter's Avatar in every bash", function()
  it("no Avatar boon: no round of its own, the class's attack goes", function()
    reset()
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
  end)

  it("the howl line (trigger 154) arms all three", function()
    reset()
    raw("issues the first howl of the Hunter's Avatar.")
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/154_Lupus_Avatar.lua")
    expect(mnemLycClaws).toBeTrue(); expect(mnemLycFury).toBeTrue(); expect(mnemLycFangs).toBeTrue()
  end)

  it("the boon names map to the flags (a BOONS row or a claim arms each)", function()
    expect(M.BOON_FLAGS[raw("Claws of Lycanthropy")]).toBe("mnemLycClaws")
    expect(M.BOON_FLAGS[raw("Fury of Lycanthropy")]).toBe("mnemLycFury")
    expect(M.BOON_FLAGS[raw("Fangs of Lycanthropy")]).toBe("mnemLycFangs")
    expect(M.BOON_FLAGS["Legacy of the Scrula"]).toBe("mnemScrula") -- v4.7.781 (self_limb_tracking/003)
  end)

  it("FRENZY whenever it is off its 30 s, one denizen too; CLAW in between, whatever the last uses measured (2026-12-21)", function()
    reset(); M.onLupusAvatar()
    ataxiaAttackDps = { rows = function() return { { "Runewarden", 18027, 20 }, { "claw", 6726, 20 }, { "devour", 5244, 20 } } end }
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    frenzyLine()
    clock = clock + 2
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    clock = clock + 27
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    clock = clock + 1
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
  end)

  -- The maintainer, 2026-12-21: "Free Attacks > Killing Attacks (Bisect) > Lupus Attacks > Runie normal attacks".
  it("the free pet order rides in every Avatar round when it is ready, and BISECT comes before FRENZY", function()
    reset(); M.onLupusAvatar()
    local sChar, sIre, sCl, sF, sH, sRw = gmcp.Char, gmcp.IRE, mnemStormcleaver, ataxiaBasher.falconRakeReady, ataxiaBasher.hyenaMaulReady, ataxiaBasher_rwBattlerage
    local sIn = ataxiaBasher.inMnemosyne
    ataxiaBasher.inMnemosyne = true
    ataxiaBasher_rwBattlerage = function() return "RAGE;" end
    gmcp.Char = { Status = { class = "Runewarden" } }
    gmcp.IRE = { Target = { Info = { hpperc = "80%" } } }
    mnemStormcleaver, ataxiaBasher.falconRakeReady, ataxiaBasher.hyenaMaulReady = true, true, true
    expect(ataxiaBasher_lycanRound(";")).toBe("RAGE;falcon rake wolf;frenzy")
    frenzyLine()
    expect(ataxiaBasher_lycanRound(";")).toBe("RAGE;falcon rake wolf;claw wolf")
    ataxiaBasher.falconRakeReady = false
    expect(ataxiaBasher_lycanRound(";")).toBe("RAGE;claw wolf")
    ataxiaTemp = {}                                             -- FRENZY is ready again
    gmcp.IRE.Target.Info.hpperc = "20%"
    expect(ataxiaBasher_lycanRound(";")).toBeNil()              -- the class's round: BISECT kills
    local sB = ataxiaBasher_rwBladeOut
    local asked = 0
    -- Ironbeard as our guest: with Thunderclap that BISECT hits him too and the class has none, so the Avatar's own round goes; without it, BISECT kills.
    local sThunder = mnemThunderclap
    ataxiaTemp.giftGiver, mnemThunderclap = 315982, true
    local withClap = ataxiaBasher_lycanRound(";")
    mnemThunderclap = nil
    local without = ataxiaBasher_lycanRound(";")
    ataxiaTemp.giftGiver, mnemThunderclap = nil, sThunder
    expect(withClap).toBe("RAGE;claw wolf")
    expect(without).toBeNil()
    ataxiaBasher_rwBladeOut = function() asked = asked + 1; return true end -- no runeblade in the hand: the Avatar's own round
    expect(ataxiaBasher_lycanRound(";")).toBe("RAGE;frenzy")
    gmcp.IRE.Target.Info.hpperc, asked = "90%", 0
    ataxiaBasher_lycanRound(";")
    expect(asked).toBe(1)                                       -- it sends the wield, at any health of the target
    gmcp.IRE.Target.Info.hpperc = "20%"
    ataxiaBasher_rwBladeOut = sB
    gmcp.Char.Status.class = "Infernal"
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;hyena maul wolf;frenzy")
    ataxiaTemp.petAsk = { hyena = { out = getEpoch() + 100 }, falcon = { out = getEpoch() + 100 } } -- no answer: the order stays out
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    gmcp.Char.Status.class, ataxiaBasher.falconRakeReady, gmcp.IRE.Target.Info.hpperc = "Runewarden", true, "80%"
    expect(ataxiaBasher_lycanRound(";"):find("falcon rake", 1, true)).toBeNil()
    ataxiaTemp.petAsk = nil
    gmcp.Char, gmcp.IRE, mnemStormcleaver, ataxiaBasher.falconRakeReady, ataxiaBasher.hyenaMaulReady, ataxiaBasher_rwBattlerage = sChar, sIre, sCl, sF, sH, sRw
    ataxiaBasher.inMnemosyne = sIn
  end)

  -- 2026-12-21, death at ripple 47: under Haemophiliac each kill makes us bleed for about 4,100. User: "We try not to use AOE attacks".
  it("Haemophiliac: no FRENZY and no Culling Blade at two denizens or more, both at one", function()
    reset(); M.onLupusAvatar()
    local sH, sIn, sFree = mnemHaemophiliac, ataxiaBasher.inMnemosyne, ataxiaBasher_brFree
    ataxiaBasher.inMnemosyne = true
    ataxiaBasher_brFree = function() return false end
    mnemHaemophiliac = true
    denizens = 2
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    expect(ataxiaBasher_cullAfford(100, 36)).toBeFalse()
    denizens = 1
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    expect(ataxiaBasher_cullAfford(100, 36)).toBeTrue()
    mnemHaemophiliac = false
    denizens = 2
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    expect(ataxiaBasher_cullAfford(100, 36)).toBeTrue()
    mnemHaemophiliac, ataxiaBasher.inMnemosyne, ataxiaBasher_brFree = sH, sIn, sFree
  end)

  -- 2026-12-23 16:13:44: an attack on the whole room hit him 0.5 s after his gift, and he struck us for 18 s.
  it("Ironbeard as our guest: no FRENZY and no Culling Blade, with one denizen too; both when he has gone", function()
    reset(); M.onLupusAvatar()
    local sFree, sGuest = ataxiaBasher_brFree, ataxiaTemp.giftGiver
    ataxiaBasher_brFree = function() return false end
    local okG, errG = pcall(function()
      denizens, ataxiaTemp.giftGiver = 1, 315982
      expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
      expect(ataxiaBasher_cullAfford(100, 36)).toBeFalse()
      local held, why = ataxiaBasher_areaHeld()
      expect(held).toBeTrue()
      expect(why:find("Ironbeard is our guest", 1, true) ~= nil).toBeTrue()
      ataxiaTemp.giftGiver = nil
      expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
      expect(ataxiaBasher_cullAfford(100, 36)).toBeTrue()
    end)
    ataxiaBasher_brFree, ataxiaTemp.giftGiver = sFree, sGuest
    if not okG then error(errG, 0) end
  end)

  -- v4.7.783: in 10 of 33 cases (OURS, 2026-12-21) a FRENZY that was built and replaced before it ran cost 30 s more.
  it("building FRENZY spends nothing: it is built again until its own line; the ready line ends the 30 s early", function()
    reset(); M.onLupusAvatar()
    for _ = 1, 4 do expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy"); clock = clock + 1 end
    frenzyLine()
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    clock = clock + 27                                          -- 27 s after its line: the game says ready
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    local savedAlert, savedLine, said = ataxiaBasher_dsAlert, line, {}
    ataxiaBasher_dsAlert = function(m, c) said[#said + 1] = m .. "|" .. c end
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/156_Frenzy_Ready.lua"
    line = "Your lycanthropic fury builds once more, ready to be unleashed."
    expect(TL.captures(TL.patterns(T), line) ~= nil).toBe(true)
    dofile(T)
    ataxiaBasher_dsAlert, line = savedAlert, savedLine
    expect(said[1]).toBe("Hunter's Avatar: FRENZY is READY|chartreuse")
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
  end)

  -- Blackout hides FRENZY's own line, so LEVI believed it ready and sent it 8 times in 2.3 s (2026-12-22 16:42:44).
  it("the game's refusal line starts the 30 s: the next round claws; a refusal while we know it is spent changes nothing", function()
    reset(); M.onLupusAvatar()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/166_Frenzy_Refused.lua"
    local f2 = assert(io.open("kb/raw/live/2026-12-22_frenzy_refused.txt", "rb")); local text = f2:read("*a"); f2:close()
    local refusal = "You cannot summon your lycanthropic fury again so soon."
    expect(text:find(refusal, 1, true) ~= nil).toBeTrue()
    expect(TL.captures(TL.patterns(T), refusal) ~= nil).toBeTrue()
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    dofile(T)
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    clock = clock + 20
    dofile(T)                                                   -- a second FRENZY from the queue: the count goes on
    clock = clock + 10
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    dofile(T); clock = clock + 5
    ataxiaBasher_frenzyReady()                                  -- the game's ready line ends it earlier
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
  end)

  it("a FRENZY that the game refuses (no line in 6 s of asking) gives way to CLAW; a pause starts the asking again", function()
    reset(); M.onLupusAvatar()
    for _ = 1, 7 do expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy"); clock = clock + 1 end
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    clock = clock + 30
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
    clock = clock + 20                                          -- a walk between two rooms is no refusal
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
  end)

  -- Review of v4.7.781: what the class round did, and CLAW in every round took away.
  it("a denizen shield: the class breaks it, no FRENZY, DEVOUR or CLAW, and nothing is spent", function()
    reset(); M.onLupusAvatar(); ataxiaBasher.shielded = true
    expect(ataxiaBasher_lycanRound(";")).toBeNil(); expect(ataxiaTemp.lycFrenzyAt).toBeNil()
    ataxiaBasher.shielded = false
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;frenzy")
  end)

  it("Runewarden, Psion and Depthswalker bring their own battlerage; knights bring the FURY keeper; Stormcleaver kills", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local names = { Runewarden = "ataxiaBasher_rwBattlerage", Psion = "ataxiaBasher_psionBattlerage", Depthswalker = "ataxiaBasher_dwBattlerage" }
    local g, savedStatus, savedCleaver, savedFury = {}, gmcp.Char, mnemStormcleaver, ataxiaBasher_infFury
    for class, fn in pairs(names) do g[fn] = _G[fn]; _G[fn] = function(sp) return "own " .. class .. sp end end
    ataxiaBasher_infFury = function(sp) return "fury off" .. sp end
    for class in pairs(names) do
      gmcp.Char = { Status = { class = class } }
      expect(ataxiaBasher_lycanRound(";")).toBe((class == "Runewarden" and "fury off;" or "") .. "own " .. class .. ";claw wolf")
    end
    gmcp.Char = { Status = { class = "Runewarden" } }
    gmcp.IRE = { Target = { Info = { hpperc = "20%" } } }
    mnemStormcleaver = true;  expect(ataxiaBasher_lycanRound(";")).toBeNil()
    mnemStormcleaver = false; expect(ataxiaBasher_lycanRound(";")).toBe("fury off;own Runewarden;claw wolf")
    for fn, f in pairs(g) do _G[fn] = f end
    for _, fn in pairs(names) do _G[fn] = g[fn] end
    gmcp.Char, gmcp.IRE, mnemStormcleaver, ataxiaBasher_infFury = savedStatus, nil, savedCleaver, savedFury
  end)

  -- User, 2026-12-21: "we have hammer and nail, so we can use runewarden to sketch sowulu and use lupus attacks to hit others".
  it("a Runewarden's ground runes ride the Avatar's round, uruz first; no other class sends them; an escape holds them", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s = { gmcp.Char, ataxiaBasher_rwBattlerage, ataxiaBasher_rwUruz, ataxiaBasher_rwSowulu, ataxiaBasher_classRiderHeld }
    gmcp.Char = { Status = { class = "Runewarden" } }
    ataxiaBasher_rwBattlerage = function() return "" end
    ataxiaBasher_rwUruz = function(sp) return "URUZ" .. sp end
    ataxiaBasher_rwSowulu = function(sp) return "SOWULU" .. sp end
    ataxiaBasher_classRiderHeld = function() return false end
    expect(ataxiaBasher_lycanRound(";"):find("URUZ;SOWULU;", 1, true) ~= nil).toBeTrue()
    ataxiaBasher_classRiderHeld = function() return true end
    expect(ataxiaBasher_lycanRound(";"):find("SOWULU", 1, true)).toBeNil()
    ataxiaBasher_classRiderHeld = function() return false end
    gmcp.Char.Status.class = "Infernal"
    expect(ataxiaBasher_lycanRound(";"):find("SOWULU", 1, true)).toBeNil()
    gmcp.Char, ataxiaBasher_rwBattlerage, ataxiaBasher_rwUruz, ataxiaBasher_rwSowulu, ataxiaBasher_classRiderHeld = s[1], s[2], s[3], s[4], s[5]
  end)

  -- Review of v4.7.783: the pick at any rage is only right once, when the free charge pays for it.
  it("the class's own battlerage spends the Rage-Fuelled charge, and a rune that cannot be sketched keeps CLAW and DEVOUR", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local savedChar, savedPsi, savedRw, savedCleaver = gmcp.Char, ataxiaBasher_psionBattlerage, ataxiaBasher_rwBattlerage, mnemStormcleaver
    gmcp.Char = { Status = { class = "Psion" } }
    ataxiaBasher_psionBattlerage = function(sp) return "psi" .. sp end
    ataxiaTemp.brFreeCharge = true
    expect(ataxiaBasher_lycanRound(";")).toBe("psi;claw wolf")
    expect(ataxiaTemp.brFreeCharge).toBeNil()
    ataxiaTemp.brFreeCharge = true
    ataxiaBasher_psionBattlerage = function() return "" end
    ataxiaBasher_lycanRound(";")
    expect(ataxiaTemp.brFreeCharge).toBeTrue()                  -- nothing picked: the charge stays
    gmcp.Char = { Status = { class = "Runewarden" } }
    ataxiaBasher_rwBattlerage = function() return "" end
    gmcp.IRE = { Target = { Info = { hpperc = "10%" } } }
    mnemStormcleaver = true
    ataxiaTemp.rwHugalaz = { off = true }
    expect(ataxiaBasher_lycanRound(";"):find("devour wolf", 1, true) ~= nil).toBeTrue()
    gmcp.IRE.Target.Info.hpperc = "16%"
    ataxiaTemp.rwHugalaz = { tries = 1 }                        -- the sketch is still due: only the class round sketches
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
    gmcp.Char, ataxiaBasher_psionBattlerage, ataxiaBasher_rwBattlerage, mnemStormcleaver = savedChar, savedPsi, savedRw, savedCleaver
    gmcp.IRE = nil
  end)

  -- T16 (2026-12-21, "we should still be using everything in our kit"): the free riders of the other class rounds. Each is free of
  -- balance and equilibrium and needs no arm (ABADMIN: shindo_phoenix_321, psionics_foresight_2726, terminus_trusad_2431).
  it("a Monk's TRANSMUTE goes first, by the rule of the class round; no other class's round has it", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s, mana = { gmcp.Char, ataxiaBasher_monkTransmute }, 5900
    gmcp.Char = { Status = { class = "Monk" } }
    ataxiaBasher_monkTransmute = function() return mana end
    expect(ataxiaBasher_lycanRound(";")).toBe("transmute 5900;BRAGE;claw wolf")
    expect(ataxiaBasher_armsFreeRound("Monk", ";")).toBe("transmute 5900;BRAGE;")
    mana = nil; expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    mana, gmcp.Char.Status.class = 5900, "Infernal"
    expect(ataxiaBasher_lycanRound(";"):find("transmute", 1, true)).toBeNil()
    gmcp.Char, ataxiaBasher_monkTransmute = s[1], s[2]
  end)

  it("a Blademaster at the phoenix line with 80 shin sends SHIN PHOENIX first, with no arms too; above it or at 79 shin it does not", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s = { gmcp.Char, ataxiaBasher_shinNow, ataxiaBasher_safeHpp, ataxia.vitals.hpp, ataxiaBasher.phoenixAt }
    gmcp.Char = { Status = { class = "Blademaster" } }
    ataxiaBasher_safeHpp = function() return nil end
    ataxiaBasher.phoenixAt = nil
    local shin = 80
    ataxiaBasher_shinNow = function() return shin end
    ataxia.vitals.hpp = 10
    local alerts = 0
    ataxiaBasher_dsAlert = function() alerts = alerts + 1 end
    expect(ataxiaBasher_lycanRound(";")).toBe("shin phoenix;BRAGE;claw wolf")
    expect(alerts).toBe(1)                                        -- the player is told, as in the class round
    expect(ataxiaBasher_armsFreeRound("Blademaster", ";")).toBe("shin phoenix;BRAGE;")
    ataxia.vitals.hpp = ataxiaBasher_bmPhoenixLine() + 1
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    ataxia.vitals.hpp, shin = 10, 79
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    ataxia.vitals.hpp, shin = 0, 80                              -- 0 is a blackout, not death
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    ataxia.vitals.hpp, shin = 10, 80
    gmcp.Char.Status.class = "Infernal"
    expect(ataxiaBasher_lycanRound(";"):find("phoenix", 1, true)).toBeNil()   -- only the Blademaster has it
    gmcp.Char, ataxiaBasher_shinNow, ataxiaBasher_safeHpp, ataxia.vitals.hpp, ataxiaBasher.phoenixAt = s[1], s[2], s[3], s[4], s[5]
    ataxiaBasher_dsAlert = saved.ataxiaBasher_dsAlert
  end)

  it("a Psion sends PSI FORESIGHT first when the class round would, even with no arms; no other class does", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s = { gmcp.Char, ataxiaBasher_psionForesight, ataxiaBasher_psionBattlerage }
    gmcp.Char = { Status = { class = "Psion" } }
    local fore = "psi foresight wolf;"
    ataxiaBasher_psionForesight = function() return fore end
    ataxiaBasher_psionBattlerage = function(sp) return "psi" .. sp end
    expect(ataxiaBasher_lycanRound(";")).toBe("psi foresight wolf;psi;claw wolf")
    expect(ataxiaBasher_armsFreeRound("Psion", ";")).toBe("psi foresight wolf;psi;")
    fore = ""                                                   -- on its cooldown: nothing in front
    expect(ataxiaBasher_lycanRound(";")).toBe("psi;claw wolf")
    fore = "psi foresight wolf;"
    gmcp.Char.Status.class = "Infernal"
    expect(ataxiaBasher_lycanRound(";"):find("foresight", 1, true)).toBeNil()
    gmcp.Char, ataxiaBasher_psionForesight, ataxiaBasher_psionBattlerage = s[1], s[2], s[3]
  end)

  it("a Golden Dragon brings its own control rotation as the battlerage, not the shared one", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s = { gmcp.Char, ataxiaBasher_goldenDragonBattlerage }
    gmcp.Char = { Status = { class = "Golden Dragon" } }
    ataxiaBasher_goldenDragonBattlerage = function(sp) return "amnesia wolf" .. sp end
    expect(ataxiaBasher_lycanRound(";")).toBe("amnesia wolf;claw wolf")
    gmcp.Char, ataxiaBasher_goldenDragonBattlerage = s[1], s[2]
  end)

  it("a Depthswalker's Terminus keeper rides in front of the battlerage, which is then told that the word balance is spent", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    local s = { gmcp.Char, ataxiaBasher_dwKeeper, ataxiaBasher_dwBattlerage, ataxiaBasher_rwBattlerage }
    gmcp.Char = { Status = { class = "Depthswalker" } }
    local keeper, told = "intone trusad;", nil
    ataxiaBasher_dwKeeper = function() return keeper end
    ataxiaBasher_dwBattlerage = function(sp, wordUsed) told = wordUsed; return "own;" end
    expect(ataxiaBasher_lycanRound(";")).toBe("intone trusad;own;claw wolf")
    expect(told).toBeTrue()
    expect(ataxiaBasher_armsFreeRound("Depthswalker", ";")).toBe("intone trusad;own;")
    keeper = ""                                                 -- every word up: the battlerage keeps the word balance
    expect(ataxiaBasher_lycanRound(";")).toBe("own;claw wolf")
    expect(told).toBeFalse()
    keeper = "intone trusad;"
    gmcp.Char.Status.class = "Runewarden"
    ataxiaBasher_rwBattlerage = function() return "" end
    expect(ataxiaBasher_lycanRound(";"):find("intone", 1, true)).toBeNil()
    gmcp.Char, ataxiaBasher_dwKeeper, ataxiaBasher_dwBattlerage, ataxiaBasher_rwBattlerage = s[1], s[2], s[3], s[4]
  end)

  -- User, 2026-12-21: DEVOUR "should be used before bisect because it heals us".
  it("DEVOUR before BISECT and FRENZY at 15% or less, BISECT from 16% to 20%, BISECT at 15% too without the fangs", function()
    reset(); M.onLupusAvatar() -- FRENZY is ready
    local savedChar, savedRw, savedCleaver, savedFangs = gmcp.Char, ataxiaBasher_rwBattlerage, mnemStormcleaver, mnemLycFangs
    gmcp.Char = { Status = { class = "Runewarden" } }
    ataxiaBasher_rwBattlerage = function() return "" end
    mnemStormcleaver = true
    gmcp.IRE = { Target = { Info = {} } }
    for _, hp in ipairs({ "0%", "10%", "11%", "15%" }) do
      gmcp.IRE.Target.Info.hpperc = hp
      expect(ataxiaBasher_lycanRound(";"):find("devour wolf", 1, true) ~= nil).toBeTrue()
    end
    for _, hp in ipairs({ "16%", "20%" }) do
      gmcp.IRE.Target.Info.hpperc = hp
      expect(ataxiaBasher_lycanRound(";")).toBeNil()
    end
    gmcp.IRE.Target.Info.hpperc = "15%"
    mnemLycFangs = false
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
    gmcp.Char, ataxiaBasher_rwBattlerage, mnemStormcleaver, mnemLycFangs, gmcp.IRE = savedChar, savedRw, savedCleaver, savedFangs, nil
  end)

  -- Review of v4.7.794, the wade record: a denizen died at 7%, and the round for the next one went out 0.15 s before the game named it.
  it("the health of the denizen that just died is not our target's: FRENZY opens, not DEVOUR and not BISECT", function()
    reset(); M.onLupusAvatar()
    local savedChar, savedRw, savedCleaver, savedTarget = gmcp.Char, ataxiaBasher_rwBattlerage, mnemStormcleaver, target
    gmcp.Char = { Status = { class = "Runewarden" } }
    ataxiaBasher_rwBattlerage = function() return "" end
    mnemStormcleaver = true
    target = 249324
    gmcp.IRE = { Target = { Info = { id = "220954", hpperc = "7%" } } }
    expect(ataxiaBasher_infoHp()).toBeNil()
    expect(ataxiaBasher_lycanRound(";"):find("frenzy", 1, true) ~= nil).toBeTrue()
    gmcp.IRE.Target.Info.id = "249324"
    expect(ataxiaBasher_infoHp()).toBe(7)
    expect(ataxiaBasher_lycanRound(";"):find("devour 249324", 1, true) ~= nil).toBeTrue()
    gmcp.IRE.Target.Info.hpperc = "-1"
    expect(ataxiaBasher_infoHp()).toBeNil()
    expect(ataxiaBasher_lycanRound(";"):find("frenzy", 1, true) ~= nil).toBeTrue()
    gmcp.Char, ataxiaBasher_rwBattlerage, mnemStormcleaver, target, gmcp.IRE = savedChar, savedRw, savedCleaver, savedTarget, nil
  end)

  it("no CLAW held: the class's own attack between FRENZY and DEVOUR", function()
    reset(); M.onLupusAvatar(); mnemLycClaws = false; ataxiaTemp.lycFrenzyAt = clock
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
  end)

  it("DEVOUR only to finish (target at 15% or less), before CLAW: it heals only when it slays, so low health of ours is no reason", function()
    reset(); M.onLupusAvatar(); ataxiaTemp.lycFrenzyAt = clock
    gmcp.IRE = { Target = { Info = { hpperc = "16%" } } }
    ataxia.vitals.hpp = 90
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    gmcp.IRE.Target.Info.hpperc = "15%"
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;devour wolf")
    gmcp.IRE.Target.Info.hpperc = "80%"
    ataxia.vitals.hpp = 20
    expect(ataxiaBasher_lycanRound(";")).toBe("BRAGE;claw wolf")
    ataxia.vitals.hpp = 90
    gmcp.IRE = nil
  end)

  it("a run's start clears them (M.clearBoonFlags), and sure-outside refuses them", function()
    reset(); M.onLupusAvatar()
    M.clearBoonFlags()
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
    M.onLupusAvatar()
    ataxiaTemp.mnemOutside = true
    expect(ataxiaBasher_lycanRound(";")).toBeNil()
  end)

  it("the DPS of each attack: its line to its Balance used, damage over balance seconds, best first", function()
    dofile(LEVI .. "basher/022_Attack_DPS.lua")
    local D = ataxiaAttackDps
    D.reset()
    -- The wade record of 2026-12-19 (OURS): a claw 6141 + a cleave 737 in 1.8 s; a devour 3966 + 116 in 2.6 s.
    D.onAttack("You rake your claws across a Tsol'teth berserker, tearing deeply into his mortal form.")
    D.onDamage(6141); D.onDamage(737); D.onBalance("1.8")
    D.onAttack("You roar mightily and sink your teeth into a Tsol'teth berserker, gouging great wounds when you rip your teeth out of a Tsol'teth berserker.")
    D.onDamage(3966); D.onDamage(116); D.onBalance("2.6")
    local savedGmcp = gmcp
    gmcp = { Char = { Status = { class = "monk" } } }
    D.onDamage(950); D.onDamage(49)                             -- a class attack with no named line: our class's round
    D.onBalance("1.9")
    D.onDamage(500)                                             -- a stray hit, then a named line: the line replaces it
    D.onAttack("You rake your claws across a Tsol'teth berserker, tearing deeply into his mortal form.")
    D.onDamage(100); D.onBalance("2.0")
    D.onAttack("You rake your claws across a Tsol'teth berserker, tearing deeply into his mortal form.")
    D.onDamage(49134, true); D.onBalance("1.7")                 -- a crit round (OURS 2026-12-19): left out whole
    gmcp = savedGmcp
    local r = D.rows()
    expect(#r).toBe(3)
    expect(r[1][1]).toBe("claw")
    expect(math.floor(r[1][2])).toBe(1836)                      -- (6878 + 100) / 3.8
    expect(r[2][1]).toBe("devour")
    expect(math.floor(r[2][2])).toBe(1570)                      -- 4082 / 2.6
    expect(r[3][1]).toBe("Monk")
    expect(math.floor(r[3][2])).toBe(525)                       -- 999 / 1.9
    D.reset()
  end)

  it("trigger 824 matches our claw on a boss and colours it LANDED (the maintainer's line, 2026-12-19)", function()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/824_Attack_Line.lua"
    local L = "You rake your claws across the Imp Lord, tearing deeply into his mortal form."
    expect(TL.captures(TL.patterns(T), L) ~= nil).toBe(true)
    local savedHl, savedLine, calls = leviHighlight, line, {}
    leviHighlight = function(fam, text) calls[#calls + 1] = { fam, text } end
    line = L
    dofile(T)
    line, leviHighlight = savedLine, savedHl
    expect(#calls).toBe(1)
    expect(calls[1][1]).toBe("landed")
    expect(calls[1][2]).toBe(L)
    ataxiaAttackDps.reset()
  end)

  it("assembleAttack asks the Avatar round before the class's attack", function()
    local fh = assert(io.open(LEVI .. "basher/001_Bashing_Functions.lua", "rb")); local src = fh:read("*a"); fh:close()
    expect(src:find("classCmd = ataxiaBasher_lycanRound(sp)", 1, true) ~= nil).toBeTrue()
    expect(src:find("classCmd = _G[ataxiaBasher_bashingFuncs[class]]()", 1, true) ~= nil).toBeTrue()
  end)
end)

for k, v in pairs(saved) do _G[k] = v end
if savedMnem ~= nil then ataxia.mnemosyne = savedMnem end
