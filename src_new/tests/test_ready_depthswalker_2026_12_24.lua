--- test_ready_depthswalker_2026_12_24.lua -- the readiness check of a Depthswalker before a wade (v4.7.859)
--
-- 1. The hit and run kept a round of the aeonic cash-in: `chrono deteriorate <id>` went in on up to 12 ways in a row, with no affliction and no swing.
-- 2. The cash-in's replay ended on the atrophy line of our GEAR; now it ends on the game's run line, when our balance or equilibrium falls, or our age rises.
-- 3. The Timequake distortion was marked as cast when the round was built; now it is replayed until the game answers. Not under Haemophiliac.
-- 4. The unboosted CHRONO BLUR costs no age, so the age cap is off it.
-- 5. Drain and lash are confirmed by their fire lines (that of lash is trigger 331's old pattern, not captured); a refused second copy does not give a used
--    free charge back; the ready line of Drain is read.
--
-- REAL code: ataxia/003 (ataxia_roundHeld), basher/001, 002, 008, 011 and the triggers 329, 330, 331, 375, clean-up/001, misc lines/015, highlighting/028 to 032 and 048, mnemosyne/073 and 074. Every global is restored.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local S = "src_new/scripts/levi_ataxia/levi/ataxia/basher/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local clock = 900000
getEpoch = function() return clock end
function ataxiaEcho() end
function tempTimer() return 1 end
function killTimer() end
for _, f in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat", "bashConsoleEcho", "deleteFull" }) do _G[f] = function() end end
ataxiaWhy, ataxiaWades, ataxia_escapeOwnsEq = nil, nil, nil
bashStats = { attacks = 0 }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {} }
ataxiaBasher, ataxiaTemp, ataxiaTables, battleRage_Timers = {}, {}, {}, {}
gmcp = { Room = { Info = { area = "", num = 500 } }, Char = { Status = { class = "Depthswalker" }, Vitals = {} }, IRE = { Target = { Info = {} } } }
dofile("src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua")
for _, f in ipairs({ "001_Bashing_Functions.lua", "002_Class_Bashing.lua", "008_Denizen_State.lua", "011_Battlerage_Ready_Lines.lua" }) do dofile(S .. f) end

local denizens, affs
ataxiaBasher_dsHasAff = function(_, a) return affs[a] == true end
ataxiaBasher_dsClearAff = function(_, a) affs[a] = nil end
ataxiaBasher_dsSetAff = function(_, a) affs[a] = true end
queue_Scan = function() end
ataxiaBasher_dsAlert = function() end
ataxiaBasher_validTargets = function() return denizens end

local function reset()
  mock.reset()
  clock = clock + 1000
  denizens, affs = 1, {}
  target = 9001
  dwTimequake, dwFlashforward, dwHeraldInfirmity, mnemHaemophiliac = false, false, false, false
  ataxiaTemp, battleRage_Timers = { denizenState = {} }, {}
  ataxiaTables = { depthswalker = { wordBal = true, age = 0 } }
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, dwKeepers = false, dwAgeCap = 400, battlerage = {} }
  ataxia.vitals, ataxia.defences, ataxia.afflictions = { rage = 0, hpp = 100 }, {}, {}
  ataxia.mnemosyne = { _denizenCount = function() return denizens end }
  gmcp.Room.Info.num = 500
  gmcp.Char.Status.class = "Depthswalker"
  gmcp.Char.Vitals = { bal = "1", eq = "1" }
end
local function bal(b, e) gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = b, e or gmcp.Char.Vitals.eq end
local function fire(path, text)
  local m = TL.captures(TL.patterns(TRIG .. path), text)
  assert(m, path .. " does not take: " .. text)
  matches, line = m, text
  dofile(TRIG .. path)
end
local round = ataxiaBasher_depthswalkerBashing
local function later(s) clock = clock + (s or 0.3) end
local ATROPHY = "Time wreaks ruin upon a steel-encased Death Knight, deteriorating before your eyes."

describe("a kept hit of the Depthswalker as it goes in again", function()
  local function kept(hit) return ataxiaBasher_refreshHit(hit, clock - 5, 9001) end

  it("a cash-in goes in as the plain swing at the same denizen, never again as itself", function()
    reset()
    expect(kept("chrono deteriorate 9001")).toBe("shadow reap 9001")
    expect(kept("chrono degenerate 9001")).toBe("shadow reap 9001")
    affs.aeon = true -- also when the model still has it: next door it is not kept
    expect(kept("chrono deteriorate 9001")).toBe("shadow reap 9001")
    ataxiaBasher.dwCull = true
    expect(kept("chrono deteriorate 9001")).toBe("shadow cull 9001")
  end)

  it("the round that the cash-in really builds: the battlerage by its own rules, then the swing", function()
    reset()
    affs.aeon = true
    ataxia.vitals.rage = 14
    local built = round()
    expect(built).toBe("shadow drain 9001;chrono deteriorate 9001")
    expect(kept(built)).toBe("shadow reap 9001") -- drain cannot be ready again
  end)

  it("a distortion is once per room; the words need the word balance and their defence down", function()
    reset()
    expect(kept("chrono distortion boost;shadow reap 9001")).toBe("shadow reap 9001")
    expect(kept("chrono distortion;shadow reap 9001")).toBe("shadow reap 9001")
    expect(kept("intone tsuura;shadow reap 9001")).toBe("intone tsuura;shadow reap 9001")
    ataxia.defences.durability = true
    expect(kept("intone tsuura;shadow reap 9001")).toBe("shadow reap 9001")
    ataxia.defences = {}
    ataxiaTables.depthswalker.wordBal = false
    expect(kept("intone tsuura;shadow reap 9001")).toBe("shadow reap 9001")
    ataxiaTables.depthswalker.wordBal = true
    expect(kept("intone nakail 9001;shadow reap 9001")).toBe("shadow reap 9001")
    expect(kept("chrono blur;shadow reap 9001")).toBe("chrono blur;shadow reap 9001")
    ataxia.defences.blur = true
    expect(kept("chrono blur;shadow reap 9001")).toBe("shadow reap 9001")
  end)

  it("curse stays a battlerage: ready and paid it goes, else not", function()
    reset()
    ataxia.vitals.rage = 24
    expect(kept("chrono curse 9001;shadow reap 9001")).toBe("chrono curse 9001;shadow reap 9001")
    ataxia.vitals.rage = 10
    expect(kept("chrono curse 9001;shadow reap 9001")).toBe("shadow reap 9001")
  end)

  it("no other class asks these rules", function()
    reset()
    gmcp.Char.Status.class = "Runewarden"
    expect(kept("chrono deteriorate 9001")).toBe("chrono deteriorate 9001")
  end)
end)

describe("the cash-in is replayed until it ran", function()
  it("the atrophy of our gear is no landing: the replay and the affliction stay", function()
    reset()
    affs.aeon = true
    bal("0")
    expect(round()).toBe("chrono deteriorate 9001")
    fire("highlighting/029_Atrophy_Dot.lua", ATROPHY)
    later()
    expect(round()).toBe("chrono deteriorate 9001")
    expect(affs.aeon).toBeTrue()
    local gone = io.open(TRIG .. "highlighting/049_Aeonic_Deteriorate_Proc.lua")
    if gone then gone:close() end
    expect(gone).toBeNil() -- the trigger that took it for the landing is gone
  end)

  it("built off balance: the balance that comes back is no landing, the one that goes is", function()
    reset()
    affs.aeon = true
    bal("0"); expect(round()).toBe("chrono deteriorate 9001")
    later(); bal("1"); expect(round()).toBe("chrono deteriorate 9001")
    later(); bal("0"); expect(round()).toBe("shadow reap 9001")
    expect(affs.aeon).toBeNil()
  end)

  it("equilibrium that goes, or an age that rose, ends it too; a second affliction starts the next one", function()
    reset()
    affs.aeon = true
    expect(round()).toBe("chrono deteriorate 9001")
    later(); bal("1", "0"); expect(round()).toBe("shadow reap 9001")
    reset()
    affs.aeon, affs.charm = true, true
    expect(round()).toBe("chrono deteriorate 9001")
    later(); ataxiaTables.depthswalker.age = 300
    expect(round()).toBe("chrono deteriorate 9001")
    expect(ataxiaTemp.dwAeonicPending.aff).toBe("charm")
  end)

  -- The game runs a queued command at the moment when the balance returns, and GMCP then never says that it was up.
  it("the game's run line ends it, also when no build saw our balance up; another command's line does not", function()
    reset()
    affs.amnesia = true
    bal("0"); expect(round()).toBe("chrono deteriorate 9001")
    local function ran(cmd) fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: " .. cmd) end
    ran("SHADOW REAP 9001"); ran("CHRONO DETERIORATE 90017")
    later(); expect(round()).toBe("chrono deteriorate 9001")
    ran("CHRONO DETERIORATE 9001")
    later(); expect(round()).toBe("shadow reap 9001")
    expect(affs.amnesia).toBeNil()
    affs.aeon = true -- on the bash alias the line names the alias
    expect(round()).toBe("chrono deteriorate 9001")
    ataxia_roundRan = function(c) return c == "LVBASH" and "stand;chrono deteriorate 9001" or c end
    ran("LVBASH"); ataxia_roundRan = nil
    later(); expect(round()).toBe("shadow reap 9001")
    expect(affs.aeon).toBeNil()
  end)

  -- 2026-12-23 12:56:19.754, a Serpent of ours: the run line, the refusal, and `leap sw was added to your equilibrium queue.`
  it("a run line that a refusal follows is no landing: behind a blur the cash-in waits for the equilibrium", function()
    reset()
    dwFlashforward, affs.amnesia = true, true
    bal("0"); expect(round()).toBe("chrono blur;chrono deteriorate 9001")
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued balance command: CHRONO BLUR")
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued balance command: CHRONO DETERIORATE 9001")
    ataxia_roundHeld("chrono deteriorate 9001")
    later(); ataxia.defences.blur = true; bal("0", "0")
    expect(round()).toBe("chrono deteriorate 9001"); expect(affs.amnesia).toBeTrue()
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued equilibrium command: CHRONO DETERIORATE 9001")
    ataxia_roundHeld("chrono distortion")
    later(); expect(round()).toBe("shadow reap 9001"); expect(affs.amnesia).toBeNil()
  end)

  -- v4.7.860: SATIATION and DIAGNOSE go beside the round, and their own lines call ataxiaBasher_eqTaken.
  it("an equilibrium that another order took is no landing, whether its line comes before our next round or after it", function()
    for _, after in ipairs({ false, true }) do
      reset()
      local entry = { endsAt = clock + 7 }
      affs.amnesia = entry
      ataxiaBasher_dsGet = function() return { affs = affs } end
      ataxiaBasher_dsHasAff = function(_, a) return affs[a] ~= nil end
      expect(round()).toBe("chrono deteriorate 9001")
      later(); bal("1", "0")
      if after then
        expect(round()).toBe("shadow reap 9001"); expect(affs.amnesia).toBeNil()
        later(0.05)
      end
      ataxiaBasher_eqTaken()
      expect(round()).toBe("chrono deteriorate 9001")
      expect(affs.amnesia).toBe(entry) -- its own end, not a new clock
      later(); bal("1", "1"); expect(round()).toBe("chrono deteriorate 9001")
      later(); bal("1", "0"); expect(round()).toBe("shadow reap 9001") -- its own fall still counts
      later(0.5); ataxiaBasher_eqTaken() -- and a line 0.5 s later is of another moment
      expect(affs.amnesia).toBeNil(); expect(ataxiaTemp.dwAeonicPending).toBeNil()
    end
    -- our balance fell too, or our age rose: it ran, and that line takes nothing back
    reset()
    affs.amnesia = {}
    expect(round()).toBe("chrono deteriorate 9001")
    later(); bal("0", "0"); expect(round()).toBe("shadow reap 9001")
    ataxiaBasher_eqTaken(); expect(affs.amnesia).toBeNil()
    -- and one whose run line we saw did run
    reset()
    affs.amnesia = {}
    expect(round()).toBe("chrono deteriorate 9001")
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued freestand command: CHRONO DETERIORATE 9001")
    bal("1", "0"); ataxiaBasher_eqTaken(); later()
    expect(round()).toBe("shadow reap 9001"); expect(affs.amnesia).toBeNil()
    ataxiaBasher_dsGet = function() return { affs = affs } end
    ataxiaBasher_dsHasAff = function(_, a) return affs[a] == true end
  end)

  it("the run line of the one that ended does not end the next one of the same words", function()
    reset()
    affs.aeon, affs.charm = true, true
    expect(round()).toBe("chrono deteriorate 9001")
    later(); bal("0"); expect(round()).toBe("chrono deteriorate 9001") -- GMCP comes before the text
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued balance command: CHRONO DETERIORATE 9001")
    later(); expect(round()).toBe("chrono deteriorate 9001"); expect(affs.charm).toBeTrue()
    fire("clean-up/001_Queue_Scanning.lua", "[System]: Running queued balance command: CHRONO DETERIORATE 9001")
    later(); expect(round()).toBe("shadow reap 9001"); expect(affs.charm).toBeNil()
  end)

  it("the equilibrium of a rider in front of it is no landing: the blur's, a plain distortion's; a boosted one takes none", function()
    for _, c in ipairs({ { "chrono blur;", "dwFlashforward" }, { "chrono distortion;", "dwTimequake" }, { "chrono distortion boost;", "dwTimequake", true } }) do
      reset()
      _G[c[2]], denizens, affs.amnesia, ataxiaBasher.dwDistortBoost = true, 2, true, c[3] == true
      expect(round()).toBe(c[1] .. "chrono deteriorate 9001")
      if c[2] == "dwTimequake" then ataxiaBasher_dwDistortMark(false) else ataxia.defences.blur = true end
      later(); bal("1", "0")
      expect(round()).toBe(c[3] and "shadow reap 9001" or "chrono deteriorate 9001")
      expect(affs.amnesia).toBe(not c[3] and true or nil)
      if not c[3] then -- the rider is gone: its own landing is seen
        later(); bal("1", "1"); expect(round()).toBe("chrono deteriorate 9001")
        later(); bal("1", "0"); expect(round()).toBe("shadow reap 9001")
      end
    end
    reset() -- the blur falls while the cash-in waits already
    dwFlashforward, ataxia.defences.blur, affs.amnesia = true, true, true
    bal("0", "1"); expect(round()).toBe("chrono deteriorate 9001")
    later(); ataxia.defences.blur = nil; expect(round()).toBe("chrono blur;chrono deteriorate 9001")
    later(); ataxia.defences.blur = true; bal("0", "0"); expect(round()).toBe("chrono deteriorate 9001")
    expect(affs.amnesia).toBeTrue()
  end)

  it("another target: the held cash-in is not sent for the old one, and only the old one's affliction is spent", function()
    reset()
    local on = { [9001] = { aeon = true }, [9002] = { aeon = true, charm = true } }
    local has, clear = ataxiaBasher_dsHasAff, ataxiaBasher_dsClearAff
    ataxiaBasher_dsHasAff = function(id, a) return on[id] and on[id][a] == true end
    ataxiaBasher_dsClearAff = function(id, a) on[id][a] = nil end
    bal("0"); expect(round()).toBe("chrono deteriorate 9001")
    later(); target = 9002; expect(round()).toBe("chrono deteriorate 9002")
    target = 9001 -- the target turns once more before the line comes
    ataxiaBasher_dwAeonicRan("CHRONO DETERIORATE 9002")
    later(); expect(round()).toBe("chrono deteriorate 9001")
    ataxiaBasher_dsHasAff, ataxiaBasher_dsClearAff = has, clear
    expect(on[9001].aeon).toBeTrue(); expect(on[9002].aeon).toBeNil(); expect(on[9002].charm).toBeTrue()
  end)
end)

describe("Timequake: the room counts as distorted when the game says so", function()
  local CAST = "Bending your considerable will upon the temporal flow, you distort its nature within this location."
  local HIT = "Your surroundings crack like broken glass as your aeonic distortion shakes reality, violently wracking everything within the fracture's reach."
  local NO = "You have already distorted time in this location."
  local GO = "chrono distortion boost;shadow reap 9001"
  local function quake() reset(); dwTimequake, denizens = true, 3 end

  it("it stays in the round until the cast line, the hit of the boon or the refusal", function()
    for path, text in pairs({ ["mnemosyne/073_Distortion_Cast.lua"] = CAST, ["highlighting/048_Aeonic_Distortion_Proc.lua"] = HIT,
      ["mnemosyne/074_Distortion_Refused.lua"] = NO }) do
      quake(); bal("0")
      expect(round()).toBe(GO)
      later(); expect(round()).toBe(GO)
      fire(path, text)
      later(); expect(round()).toBe("shadow reap 9001")
    end
  end)

  it("with no answer it stops after 4 s, and the next room has its own", function()
    quake()
    local tries = 0
    for _ = 1, 40 do if round() == GO then tries = tries + 1 end later(0.5) end
    expect(tries).toBe(8)
    gmcp.Room.Info.num = 501
    expect(round()).toBe(GO)
  end)

  it("time in which no round carries it does not count, three times at most", function()
    quake()
    expect(round()).toBe(GO)
    later(); ataxiaBasher.shielded = true
    for _ = 1, 10 do later(0.5); expect(round()).toBe("shadow reap 9001") end
    ataxiaBasher.shielded = false
    expect(round()).toBe(GO) -- the shield fell after 5 s
    local tries = 0
    for _ = 1, 40 do later(2); if round() == GO then tries = tries + 1 end end
    expect(tries).toBe(3) -- two pauses more, and one build inside the last 4 s
  end)

  it("each room of the ripple is kept: back in the first one nothing goes, and the next room gets its cast", function()
    quake()
    for _, num in ipairs({ 500, 501 }) do
      gmcp.Room.Info.num = num
      expect(round()).toBe(GO)
      fire("mnemosyne/073_Distortion_Cast.lua", CAST)
    end
    gmcp.Room.Info.num = 500
    expect(round()).toBe("shadow reap 9001")
    fire("mnemosyne/074_Distortion_Refused.lua", NO) -- a late answer in a room that is known holds nothing
    gmcp.Room.Info.num = 502
    expect(round()).toBe(GO)
  end)

  it("the refusal of our own second copy holds nothing in the next room; a refusal with no cast before it does", function()
    quake()
    round()
    fire("mnemosyne/073_Distortion_Cast.lua", CAST)
    fire("mnemosyne/074_Distortion_Refused.lua", NO)
    gmcp.Room.Info.num = 501
    expect(round()).toBe(GO)
    fire("mnemosyne/074_Distortion_Refused.lua", NO)
    gmcp.Room.Info.num = 502
    expect(round()).toBe("shadow reap 9001")
    later(20); expect(round()).toBe(GO)
  end)

  it("not while Haemophiliac holds the area hits, and the room keeps its cast", function()
    quake(); mnemHaemophiliac = true
    expect(round()).toBe("shadow reap 9001")
    later(10); mnemHaemophiliac = false
    expect(round()).toBe(GO)
  end)
end)

describe("chrono blur", function()
  it("goes at any age, and is replayed until our equilibrium goes", function()
    reset()
    dwFlashforward = true
    ataxiaTables.depthswalker.age = 600
    bal("1", "0")
    expect(round()).toBe("chrono blur;shadow reap 9001")
    later(); bal("1", "1"); expect(round()).toBe("chrono blur;shadow reap 9001")
    later(); bal("1", "0"); expect(round()).toBe("shadow reap 9001")
  end)
end)

describe("drain and lash are confirmed by their fire lines", function()
  local LASH = "You summon whips of shadow to viciously lash the form of a rat."
  local DRAIN = "You command the shadow of a rat to begin siphoning away the life of its host."
  local WAIT = "You must wait a short time before you can use a battlerage ability again."

  it("the held pick ends at the line, so no second copy goes out", function()
    for rage, t in pairs({ [36] = { "331_Battlerage_Large.lua", LASH, "lash" }, [14] = { "330_Battlerage_Small.lua", DRAIN, "drain" } }) do
      reset()
      ataxia.vitals.rage = rage
      ataxiaTemp.dwBrAt = { curse = clock }
      expect(round()).toBe("shadow " .. t[3] .. " 9001;shadow reap 9001")
      later(0.2); fire(t[1], t[2])
      expect(ataxiaTemp.dwBrAt[t[3]]).toBe(clock)
      later(0.1); expect(round()).toBe("shadow reap 9001")
    end
  end)

  it("a refusal after the fire line does not give the free charge back; with no fire line it does", function()
    reset()
    ataxiaTemp.brFreeCharge = true
    round()
    expect(ataxiaTemp.brFreeCharge).toBeNil()
    later(0.2); fire("331_Battlerage_Large.lua", LASH)
    later(0.2); fire("329_Battlerage_Global_Cooldown.lua", WAIT)
    expect(ataxiaTemp.brFreeCharge).toBeNil()
    reset()
    ataxiaTemp.brFreeCharge, ataxiaTemp.dwBrAt = true, { lash = clock }
    expect(round()).toBe("chrono curse 9001;shadow reap 9001")
    later(0.2); fire("denizen_attacks_misc_lines/015_Denizen_Aeon_Applied.lua",
      "Bending your formidable will upon a steel-encased Death Knight, you slow the passage of time about him to a crawl.")
    later(0.2); fire("329_Battlerage_Global_Cooldown.lua", WAIT)
    expect(ataxiaTemp.brFreeCharge).toBeNil()
    reset()
    ataxiaTemp.brFreeCharge = true
    ataxiaTemp.brFiredAt = clock - 0.5 -- the battlerage before it
    round()
    later(0.2); fire("329_Battlerage_Global_Cooldown.lua", WAIT)
    expect(ataxiaTemp.brFreeCharge).toBeTrue()
  end)

  it("each fire line that confirms a battlerage says so to the free charge, also of the other classes", function()
    for path, text in pairs({
      ["375_Runewarden_Etch_Landed.lua"] = "You trace the outline of a rune in the air with Valafar, a crimson-tinged hellforged longsword. The edges catch fire as it hurtles towards a decaying zombie, clipping him slightly as it dissipates.",
      ["highlighting/028_Psidaze_Lands.lua"] = "You summon sparkles of psi energy around a decaying zombie, causing him to forget his actions as the sparkles distract him.",
      ["highlighting/030_Deaden_Lands.lua"] = "You psychically slam your mind into a decaying zombie's, deadening his reactions.",
      ["highlighting/032_Overwhelm_Lands.lua"] = "You charge quickly at a decaying zombie, throwing your mighty form into him and sending him staggering back.",
    }) do
      reset()
      ataxiaTemp.brFreeSpentAt = clock - 0.2
      fire(path, text)
      expect(ataxiaTemp.brFiredAt).toBe(clock)
      fire("329_Battlerage_Global_Cooldown.lua", WAIT)
      expect(ataxiaTemp.brFreeCharge).toBeNil()
    end
  end)

  it("the ready line of Drain ends its cooldown", function()
    reset()
    ataxiaTemp.dwBrAt = { drain = clock - 10 }
    expect(ataxiaBasher_brReady("Drain")).toBe("drain")
    expect(ataxiaTemp.dwBrAt.drain).toBeNil()
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
