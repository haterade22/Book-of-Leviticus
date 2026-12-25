--- test_basher_runewarden.lua -- Runewarden PvE bashing + its Mnemosyne boons (v4.7.163)
-- Covers the Hammer and NAIL sowulu rune (2+ denizens, once per room, free queue so it
-- rides ahead of the swing) and the Falconer's Tactics falcon-rake cooldown scaling.
-- The Homebound raido sketch lives in the explorer (mnemosyne/008) and is validated live.

require("mock_mudlet")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua") -- 002 calls it; before our own stubs

target = 7
ataxia = {
  settings = { separator = ";" },
  vitals = { rage = 0, knight = "Sword and Board" },
  defences = {},
}
ataxiaBasher = {
  shielded = false, rageraze = false, falconRakeReady = true,
  battlerage = { Runewarden = { raze = "shiver 7" } },
}
ataxiaTemp = {}
gmcp = {
  Room = { Info = { area = "", num = 5 } },
  Char = { Status = { class = "Runewarden", level = "80 " }, Vitals = { ep = 100, maxep = 100 } },
  IRE = { Target = { Info = {} } },
}
function ataxiaEcho() end
function ataxiaBasher_assembleBattlerage() return "" end
function ataxiaBasher_rageAfford(rage, cost)
  return (tonumber(rage) or 0) >= (cost + (tonumber(ataxiaBasher.rageFloor) or 0))
end
-- Our own two rotation helpers in place of 001's: this file is about 002's order.
function ataxiaBasher_brSent() end
function ataxiaBasher_cullAfford(rage, cost) return (tonumber(rage) or 0) >= (tonumber(cost) or 36) end
local denizenAffs = {}
function ataxiaBasher_dsHasAff(id, aff) return denizenAffs[aff] == true end
local _epoch = getEpoch
local clock = 800000
getEpoch = function() return clock end

local denizens = 0
ataxia.mnemosyne = { _denizenCount = function() return denizens end }

local ok = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua")
if not ok then error("Failed to load class-bashing file") end

local function has(cmd, needle) return cmd:find(needle, 1, true) ~= nil end

local function reset()
  ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
  ataxiaBasher.falconRakeReady = true
  ataxiaBasher.sowuluAt = nil
  ataxia.vitals.rage, ataxia.vitals.knight = 0, "Sword and Board"
  ataxiaTemp = {}
  mnemHammerAndNail, mnemFalconersTactics = false, false
  mnemThunderclap = false
  mnemStormcleaver, infIndiscriminate = false, false
  infFuryOfAges = false
  gmcp.Char.Vitals = { ep = 100, maxep = 100 }
  ataxiaBasher.bisectAt, ataxiaBasher.bisectExecuteAt = nil, nil
  ataxiaBasher.arcAt, ataxiaBasher.infArcAt = nil, nil
  ataxiaBasher.uruzAt = nil
  gmcp.Room.Info.num = 5
  gmcp.Room.Info.area = ""
  gmcp.IRE.Target.Info = {}
  ataxiaBasher.cullingBlade, ataxiaBasher.rageConserveThreshold = nil, nil
  ataxiaBasher.rageFloor = nil
  denizenAffs = {}
  denizens = 0
  clock = clock + 200
end

describe("Hammer and Nail -- the sowulu splash rune", function()
  it("does nothing without the boon", function()
    reset(); denizens = 3
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
  end)

  it("needs a SECOND denizen -- the rune splashes onto another mob", function()
    reset(); mnemHammerAndNail = true; denizens = 1
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
    reset(); mnemHammerAndNail = true; denizens = 2
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;")
  end)

  it("is once per ROOM -- the rune sits on this room's ground", function()
    reset(); mnemHammerAndNail = true; denizens = 3
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;")
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;") -- the round was replaced before it ran: ask again
    local TL, T = dofile("src_new/tests/trigger_lib.lua"), "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/157_Ground_Rune_Begun.lua"
    local savedMatches = matches
    matches = TL.captures(TL.patterns(T), "You begin sketching a sowulu rune on the ground.")
    expect(matches ~= nil).toBeTrue(); dofile(T); matches = savedMatches
    expect(ataxiaBasher_rwSowulu(";")).toBe("")   -- the game says it began
    gmcp.Room.Info.num = 6
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;")
  end)

  it("a pause of the asks starts the 6 s again: a denizen's shield took them (review of v4.7.786)", function()
    reset(); mnemHammerAndNail = true; denizens = 3
    for _ = 1, 5 do expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;"); clock = clock + 0.3 end
    clock = clock + 6.5
    for _ = 1, 5 do expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;"); clock = clock + 0.3 end
  end)
  it("a sketch that never begins is given up after 6 s, for this room only", function()
    reset(); mnemHammerAndNail = true; denizens = 3
    for _ = 1, 5 do expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;"); clock = clock + 1.4 end
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
    gmcp.Room.Info.num = 6
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;")
  end)

  it("is laid BEFORE the swing, and does not displace it", function()
    reset(); mnemHammerAndNail = true; denizens = 3
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "sketch sowulu on ground")).toBeTrue()
    expect(has(cmd, "combination 7 slice smash")).toBeTrue() -- SnB swing still happens
    expect(cmd:find("sketch") < cmd:find("combination")).toBeTrue()
  end)

  it("yields on a shielded round", function()
    reset(); mnemHammerAndNail = true; denizens = 3
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
  end)

  it("honours a custom threshold", function()
    reset(); mnemHammerAndNail = true; denizens = 2
    ataxiaBasher.sowuluAt = 3
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
    denizens = 3
    expect(ataxiaBasher_rwSowulu(";")).toBe("sketch sowulu on ground;")
  end)
end)

describe("ataxiaBasher_rwBattlerage -- the owned rotation", function()
  it("BULWARK first and with NO target gate -- it is Self, and the class's mitigation", function()
    reset(); ataxia.vitals.rage = 100; denizens = 1
    expect(ataxiaBasher_rwBattlerage(";")).toBe("bulwark;") -- solo mob: still fires
  end)

  it("ONSLAUGHT now fires at all -- it never could under the shared assembler", function()
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.rwBrAt = { bulwark = clock } -- bulwark held
    expect(has(ataxiaBasher_rwBattlerage(";"), "onslaught 7")).toBeTrue()
  end)

  it("falls to COLLIDE when onslaught is unaffordable", function()
    reset(); ataxia.vitals.rage = 20
    ataxiaTemp.rwBrAt = { bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "collide 7")).toBeTrue()
  end)

  it("ETCH takes its turn when the denizen carries aeon or stun", function()
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.rwBrAt = { bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at")).toBeFalse() -- onslaught first
    reset(); ataxia.vitals.rage = 100; denizenAffs.aeon = true
    ataxiaTemp.rwBrAt = { bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at 7")).toBeTrue()
    reset(); ataxia.vitals.rage = 100; denizenAffs.stun = true
    ataxiaTemp.rwBrAt = { bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at 7")).toBeTrue()
  end)

  it("honours the AB cooldowns (bulwark 45s, onslaught/etch 23s, collide 16s)", function()
    reset(); ataxia.vitals.rage = 100
    expect(has(ataxiaBasher_rwBattlerage(";"), "bulwark")).toBeTrue()
    clock = clock + 4
    expect(has(ataxiaBasher_rwBattlerage(";"), "onslaught")).toBeTrue()
    clock = clock + 4
    expect(has(ataxiaBasher_rwBattlerage(";"), "collide")).toBeTrue()
    clock = clock + 4
    -- The other three are stamped: etch is the last resort (100 rage covers 25 + onslaught's 36).
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at 7")).toBeTrue()
    clock = clock + 4
    expect(ataxiaBasher_rwBattlerage(";")).toBe("") -- all stamped
    clock = clock + 16  -- collide (16s from t+8) and onslaught (23s from t+4) back
    expect(has(ataxiaBasher_rwBattlerage(";"), "onslaught")).toBeTrue()
    clock = clock + 30  -- 45s past the bulwark stamp
    expect(has(ataxiaBasher_rwBattlerage(";"), "bulwark")).toBeTrue()
  end)

  -- The game's record (ABADMIN 2278): etch does damage, "extra damage if the target is unable
  -- to dodge the attack because of aeon or stun". Without one it is the last resort.
  it("ETCH without aeon or stun fires only when nothing else is ready", function()
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.rwBrAt = { bulwark = clock, onslaught = clock, collide = clock }
    expect(ataxiaBasher_rwBattlerage(";")).toBe("etch rune at 7;")
    expect(ataxiaTemp.rwBrPending.verb).toBe("etch")
    expect(ataxiaTemp.rwBrAt.etch).toBe(clock)
  end)

  it("a last-resort ETCH keeps the rage onslaught needs", function()
    reset(); ataxia.vitals.rage = 60   -- 25 + 36 = 61
    ataxiaTemp.rwBrAt = { bulwark = clock, onslaught = clock, collide = clock }
    expect(ataxiaBasher_rwBattlerage(";")).toBe("")
    reset(); ataxia.vitals.rage = 61
    ataxiaTemp.rwBrAt = { bulwark = clock, onslaught = clock, collide = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at 7")).toBeTrue()
    reset(); ataxia.vitals.rage = 70; ataxiaBasher.rageFloor = 10  -- the floor counts too
    ataxiaTemp.rwBrAt = { bulwark = clock, onslaught = clock, collide = clock }
    expect(ataxiaBasher_rwBattlerage(";")).toBe("")
    ataxiaBasher.rageFloor = nil
  end)

  it("a last-resort ETCH honours its own cooldown", function()
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.rwBrAt = { bulwark = clock, onslaught = clock, collide = clock, etch = clock - 10 }
    expect(ataxiaBasher_rwBattlerage(";")).toBe("")
  end)

  it("owns culling: reap outranks the rotation and ignores the rage floor", function()
    reset(); ataxia.vitals.rage = 36; ataxiaBasher.cullingBlade = true
    ataxiaBasher.rageFloor = 40
    expect(has(ataxiaBasher_rwBattlerage(";"), "reap 7")).toBeTrue()
  end)

  -- 2026-12-07, ripple 26: 33 rage, floor 40, Bulwark ready, DYING FAST; it swung instead and
  -- died 2.2 s later to 5,145 damage, exactly our health. Bulwark (28) alone skips the floor.
  it("BULWARK pays only its own 28 rage under the floor while we are dying", function()
    local saveSwarm, saveHp, saveMax = ataxia.mnemosyne.swarm, ataxia.vitals.hp, ataxia.vitals.maxhp
    local dyingFast = true
    ataxia.mnemosyne.swarm = { _dyingFast = function() return dyingFast end,
                               escapeLine = function() return 35 end }
    local ok, err = pcall(function()
      reset(); ataxia.vitals.rage = 33; ataxiaBasher.rageFloor = 40
      ataxia.vitals.hp, ataxia.vitals.maxhp = 5145, 9972
      expect(ataxiaBasher_rwBattlerage(";")).toBe("bulwark;")
      -- only Bulwark: with it on cooldown, collide (14) still waits for 54
      reset(); ataxia.vitals.rage = 33; ataxiaBasher.rageFloor = 40
      ataxiaTemp.rwBrAt = { bulwark = clock }
      expect(ataxiaBasher_rwBattlerage(";")).toBe("")
      -- at or under the escape line counts as dying too
      dyingFast = false
      reset(); ataxia.vitals.rage = 33; ataxiaBasher.rageFloor = 40
      ataxia.vitals.hp = 3000
      expect(ataxiaBasher_rwBattlerage(";")).toBe("bulwark;")
      -- not dying: the floor holds
      reset(); ataxia.vitals.rage = 33; ataxiaBasher.rageFloor = 40
      ataxia.vitals.hp = 9000
      expect(ataxiaBasher_rwBattlerage(";")).toBe("")
      -- dying, but under Bulwark's own cost: nothing
      dyingFast = true
      reset(); ataxia.vitals.rage = 27; ataxiaBasher.rageFloor = 40
      expect(ataxiaBasher_rwBattlerage(";")).toBe("")
    end)
    ataxia.mnemosyne.swarm, ataxia.vitals.hp, ataxia.vitals.maxhp = saveSwarm, saveHp, saveMax
    ataxiaBasher.rageFloor = nil
    if not ok then error(err) end
  end)

  it("replays the pick across the re-queue loop", function()
    reset(); ataxia.vitals.rage = 100
    local first = ataxiaBasher_rwBattlerage(";")
    clock = clock + 1
    expect(ataxiaBasher_rwBattlerage(";")).toBe(first)
    expect(ataxiaTemp.rwBrAt.onslaught).toBe(nil)
  end)

  it("ETCH's own fire line releases the replay -- it had none, and cost two cycles", function()
    -- Live 2026-07-30: etch fired, then the 3s replay re-queued it twice and the
    -- server rejected both ("You must wait a short time before you can use a
    -- battlerage ability again."). Trigger 375 now confirms it from
    -- "You trace the outline of a rune in the air with <weapon>."
    reset(); ataxia.vitals.rage = 100; denizenAffs.stun = true
    ataxiaTemp.rwBrAt = { bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch rune at 7")).toBeTrue()
    clock = clock + 1
    ataxiaBasher_rwConfirm("etch")
    expect(ataxiaTemp.rwBrPending).toBe(nil)
    expect(ataxiaTemp.rwBrAt.etch).toBe(clock)
  end)

  it("fire-line confirmation restamps bulwark from the LANDED moment", function()
    reset(); ataxia.vitals.rage = 100
    expect(has(ataxiaBasher_rwBattlerage(";"), "bulwark")).toBeTrue()
    clock = clock + 2
    ataxiaBasher_rwConfirm("bulwark")
    expect(ataxiaTemp.rwBrPending).toBe(nil)
    expect(ataxiaTemp.rwBrAt.bulwark).toBe(clock)
  end)
end)

describe("falcon rake -- rides every spec, and Falconer's Tactics shortens it", function()
  it("prepends the rake while it is off cooldown", function()
    reset()
    expect(has(ataxiaBasher_runewardenBashing(), "falcon rake 7")).toBeTrue()
    reset(); ataxiaBasher.falconRakeReady = false
    expect(has(ataxiaBasher_runewardenBashing(), "falcon rake")).toBeFalse()
  end)

  it("a raze without rage carries no rake and asks for none; with rage it carries it", function()
    local real, asked = ataxiaBasher_petAsk, 0
    ataxiaBasher_petAsk = function(pet) asked = asked + 1; return real(pet) end
    reset(); ataxiaBasher.shielded = true
    expect(has(ataxiaBasher_runewardenBashing(), "falcon rake")).toBeFalse()
    expect(asked).toBe(0)
    ataxiaBasher.rageraze, ataxia.vitals.rage = true, 20
    expect(has(ataxiaBasher_runewardenBashing(), "falcon rake 7")).toBeTrue()
    expect(asked).toBe(1)
    ataxiaBasher_petAsk = real
    reset(); ataxia.vitals.rage = 0
  end)

  it("stays out while the falcon does not answer (ataxiaBasher_petAsk)", function()
    reset(); ataxiaTemp.petAsk = { falcon = { out = getEpoch() + 100 } }
    expect(has(ataxiaBasher_runewardenBashing(), "falcon rake")).toBeFalse()
    ataxiaTemp.petAsk = nil
  end)

  it("scales the missed-line safety timer 30s -> ~10s under the boon", function()
    local okc = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/005_Falcon_Cooldowns.lua")
    expect(okc).toBeTrue()
    if not okc then return end
    local seen
    local realTempTimer = tempTimer
    tempTimer = function(secs, _) seen = secs; return 1 end

    mnemFalconersTactics = false
    ataxiaBasher_falconRakeCooldown()
    expect(seen).toBe(30)

    mnemFalconersTactics = true
    ataxiaBasher_falconRakeCooldown()
    expect(math.floor(seen * 10 + 0.5) / 10).toBe(10.2) -- 30 * 0.34, -66%

    tempTimer = realTempTimer
    mnemFalconersTactics = false
  end)
end)


-- ---------------------------------------------------------------------------
-- Own-denizen matching: the substring rule cuts both ways (v4.7.169).
-- ---------------------------------------------------------------------------
describe("ataxiaBasher_isOwnDenizen -- pets vs real denizens that share a word", function()
  local okOwn = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua")

  it("still shields the actual pets by keyword", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = {"falcon", "baalzadeen", "ashbeast", "hyena"}
    ataxiaBasher.notOwnDenizens = {}
    expect(ataxiaBasher_isOwnDenizen("a razor-beaked falcon")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("a daemonic hyena")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("a blazing ashbeast")).toBeTrue()
  end)

  it("WOULD have shielded a real denizen -- this is the bug", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = {"hyena"}
    ataxiaBasher.notOwnDenizens = {}
    expect(ataxiaBasher_isOwnDenizen("a slope-backed hyena")).toBeTrue() -- pre-fix behaviour
  end)

  it("the exemption WINS over the pet keyword", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = {"hyena"}
    ataxiaBasher.notOwnDenizens = {"a slope-backed hyena"}
    expect(ataxiaBasher_isOwnDenizen("a slope-backed hyena")).toBeFalse() -- targetable again
    expect(ataxiaBasher_isOwnDenizen("a daemonic hyena")).toBeTrue()      -- the pet is untouched
  end)

  it("an exempt denizen survives the target-list purge", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = {"hyena"}
    ataxiaBasher.notOwnDenizens = {"a slope-backed hyena"}
    ataxiaBasher.targetList = { ["Mnemosyne"] = {"a slope-backed hyena", "a daemonic hyena"} }
    local removed = ataxiaBasher_purgeOwnFromTargets()
    expect(removed).toBe(1)
    expect(ataxiaBasher.targetList["Mnemosyne"][1]).toBe("a slope-backed hyena")
  end)
end)

describe("mounts on the own-denizen list (v4.7.174)", function()
  local okOwn = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua")
  local MOUNTS = { "black dardanic stallion", "lean grizzly bear", "war elephant",
                   "massive dire wolf", "withered crypt worm" }

  it("shields every mount by its full name", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = MOUNTS
    ataxiaBasher.notOwnDenizens = {}
    expect(ataxiaBasher_isOwnDenizen("A black Dardanic stallion")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("A lean grizzly bear")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("A war elephant")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("A massive dire wolf")).toBeTrue()
    expect(ataxiaBasher_isOwnDenizen("A withered crypt worm")).toBeTrue()
  end)

  it("does NOT shadow the bestiary -- the whole reason the keywords are full names", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = MOUNTS
    ataxiaBasher.notOwnDenizens = {}
    -- Bare creature nouns as keywords would have shielded all of these.
    expect(ataxiaBasher_isOwnDenizen("a grizzly bear")).toBeFalse()
    expect(ataxiaBasher_isOwnDenizen("a dire wolf")).toBeFalse()
    expect(ataxiaBasher_isOwnDenizen("a crypt worm")).toBeFalse()
    expect(ataxiaBasher_isOwnDenizen("a rabid wolf")).toBeFalse()
    expect(ataxiaBasher_isOwnDenizen("a cave bear")).toBeFalse()
  end)

  it("stays exemptable if a real denizen ever does share a full name", function()
    if not okOwn then return end
    ataxiaBasher.ownDenizens = MOUNTS
    ataxiaBasher.notOwnDenizens = { "a wild war elephant" }
    expect(ataxiaBasher_isOwnDenizen("a wild war elephant")).toBeFalse() -- exemption wins
    expect(ataxiaBasher_isOwnDenizen("A war elephant")).toBeTrue()       -- the mount is safe
  end)
end)

describe("Thunderclap -- bisect becomes the crowd swing (v4.7.181)", function()
  it("does nothing without the boon, however many denizens", function()
    reset(); denizens = 5
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
  end)

  it("needs a SECOND denizen -- the third strike is what pays for the 4s balance", function()
    reset(); mnemThunderclap = true; denizens = 1
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    reset(); mnemThunderclap = true; denizens = 2
    expect(ataxiaBasher_rwBisect(";")).toBe("bisect 7")
  end)

  -- 2026-12-21, a death at ripple 47: each kill makes us bleed for about 4,100, so no area attack at two denizens or more.
  it("waits under Haemophiliac, and so does ARC; both go again without it", function()
    local sHeld = ataxiaBasher_areaHeld
    reset(); mnemThunderclap, infIndiscriminate, mnemHammerAndNail, denizens = true, true, true, 3
    ataxiaBasher_areaHeld = function() return true end
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    expect(ataxiaBasher_knightArc()).toBe("")
    expect(ataxiaBasher_rwSowulu(";")).toBe("")
    ataxiaBasher_areaHeld = function() return false end
    expect(ataxiaBasher_rwBisect(";")).toBe("bisect 7")
    expect(ataxiaBasher_knightArc() ~= "").toBeTrue()
    ataxiaBasher_areaHeld = sHeld
  end)

  it("waits while Ironbeard is our guest or under Haemophiliac, and each says which (the real ataxiaBasher_areaHeld)", function()
    reset(); mnemThunderclap, infIndiscriminate, mnemHammerAndNail, denizens = true, true, true, 3
    local sWhy, sGuest, sHaem, sIn, said = ataxiaWhy, ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne, {}
    ataxiaWhy = { skip = function(name, why, ...) said[name] = string.format(why, ...) end }
    local function reasons()
      said = {}
      local swing, arc, nails = ataxiaBasher_rwBisect(";"), ataxiaBasher_knightArc(), ataxiaBasher_rwSowulu(";")
      return swing == nil and arc == "" and nails == "" and (said.bisect .. "|" .. said.arc .. "|" .. said.sowulu) or "one of them went"
    end
    local okR, errR = pcall(function()
      ataxiaTemp.giftGiver = 315982
      local _, n = reasons():gsub("Ironbeard is our guest", "")
      expect(n).toBe(3)
      ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne = nil, true, true
      _, n = reasons():gsub("Haemophiliac: each kill makes us bleed", "")
      expect(n).toBe(3)
    end)
    ataxiaWhy, ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne = sWhy, sGuest, sHaem, sIn
    if not okR then error(errR, 0) end
  end)

  it("CLAMPS the threshold at 2 -- one denizen has nothing to splash to", function()
    reset(); mnemThunderclap = true; denizens = 1
    ataxiaBasher.bisectAt = 1          -- a setting that can never be right
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    ataxiaBasher.bisectAt = 0
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    denizens = 2                        -- ...and 2 still works with the same bad setting
    expect(ataxiaBasher_rwBisect(";")).toBe("bisect 7")
  end)

  it("honours a custom threshold ABOVE the floor", function()
    reset(); mnemThunderclap = true; denizens = 2
    ataxiaBasher.bisectAt = 3
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    denizens = 3
    expect(ataxiaBasher_rwBisect(";")).toBe("bisect 7")
  end)

  it("yields on a shielded round -- bisect bypasses rebounding, not shields", function()
    reset(); mnemThunderclap = true; denizens = 4
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
  end)

  it("is inert in PvP (non-numeric target)", function()
    reset(); mnemThunderclap = true; denizens = 4
    target = "Somebody"
    expect(ataxiaBasher_rwBisect(";")).toBe(nil)
    target = 7
  end)

  it("REPLACES the swing (both spend balance) but keeps the free falcon rake", function()
    reset(); mnemThunderclap = true; denizens = 3
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "bisect 7")).toBeTrue()
    expect(has(cmd, "combination 7 slice smash")).toBeFalse() -- the swing is displaced
    expect(has(cmd, "falcon rake 7")).toBeTrue()              -- a FREE pet order is not
  end)

  it("leaves the normal swing alone below the threshold", function()
    reset(); mnemThunderclap = true; denizens = 1
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "combination 7 slice smash")).toBeTrue()
    expect(has(cmd, "bisect")).toBeFalse()
  end)
end)

-- STORMCLEAVER (v4.7.246): "Your bisect attack now executes denizens with less than 20% of
-- their maximum health." AB Bisect 3107 already carries the clause -- "If your target is an
-- ADVENTURER and at 20% of their health or lower ... slain outright" -- and the boon simply
-- drops the adventurer qualifier. So this turns on a finisher that has been dead weight in
-- PvE since the ability shipped.
describe("Stormcleaver -- bisect EXECUTES a nearly-dead denizen", function()
  local function hp(pct) gmcp.IRE.Target.Info = { hpperc = tostring(pct) .. "%" } end

  -- With Thunderclap the third strike of that BISECT hits everybody in the room (2026-12-24).
  it("with Thunderclap no execute while Ironbeard is our guest; without Thunderclap it kills beside him; Haemophiliac keeps it", function()
    local sGuest, sHaem, sIn = ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne
    local function go(clap, guest, haem)
      reset(); mnemStormcleaver, mnemThunderclap, denizens = true, clap, 2; hp(12)
      ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne = guest, haem, true
      return ataxiaBasher_rwBisect(";")
    end
    local both, alone, bleeds = go(true, 315982), go(false, 315982), go(true, nil, true)
    ataxiaTemp.giftGiver, mnemHaemophiliac, ataxiaBasher.inMnemosyne = sGuest, sHaem, sIn
    expect(both).toBe(nil)
    expect(alone).toBe("bisect 7")
    expect(bleeds).toBe("bisect 7")
  end)

  it("does nothing without the boon", function()
    reset(); denizens = 1; hp(5)
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  -- Review of v4.7.794: 14 rounds of one wade read the dead denizen's health (its row stays about 0.15 s).
  it("the health of the denizen that just died is not our target's", function()
    reset(); mnemStormcleaver = true; denizens = 1
    gmcp.IRE.Target.Info = { id = "999", hpperc = "5%" }
    expect(ataxiaBasher_rwBisect()).toBe(nil)
    gmcp.IRE.Target.Info = { id = tostring(target), hpperc = "5%" }
    expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
  end)

  -- The whole point: ONE denizen, under the threshold. The Thunderclap crowd floor is about
  -- having something to splash to; an execute is a kill and has nothing to splash.
  it("fires at a SINGLE denizen, ignoring the crowd floor", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(12)
    expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
  end)

  it("holds off above the threshold", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(45)
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  it("fires AT the threshold -- hpperc is last-prompt data on a mob we are hitting", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(20)
    expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
  end)

  -- Spending 4s of balance on a finisher that cannot finish anything is the failure to avoid,
  -- so a missing reading must NOT execute -- the opposite default from the legend deck's
  -- targetNearlyDead, where a missing reading merely withholds a card.
  it("refuses to execute on no health reading at all", function()
    reset(); mnemStormcleaver = true; denizens = 1
    gmcp.IRE.Target.Info = {}
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  it("refuses on the server's -1 sentinel", function()
    reset(); mnemStormcleaver = true; denizens = 1
    gmcp.IRE.Target.Info = { hpperc = "-1" }
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  it("still breaks a shield first -- a shield stops the strike before any damage lands", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(5)
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  it("honours a custom execute threshold", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(30)
    expect(ataxiaBasher_rwBisect()).toBe(nil)
    ataxiaBasher.bisectExecuteAt = 35
    expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
  end)

  -- The two bisect boons are INDEPENDENT and pull opposite ways. Before v4.7.246 the function
  -- head-gated on Thunderclap, so Stormcleaver alone would have been silently inert.
  it("works with NO Thunderclap -- the boons are independent", function()
    reset(); mnemStormcleaver = true; mnemThunderclap = false; denizens = 1; hp(8)
    expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
  end)

  it("Thunderclap alone still needs the crowd", function()
    reset(); mnemThunderclap = true; mnemStormcleaver = false; denizens = 1; hp(8)
    expect(ataxiaBasher_rwBisect()).toBe(nil)
  end)

  it("reaches the assembled round, displacing the swing", function()
    reset(); mnemStormcleaver = true; denizens = 1; hp(10)
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "bisect 7")).toBeTrue()
    expect(has(cmd, "combination 7 slice smash")).toBeFalse()
    expect(has(cmd, "falcon rake 7")).toBeTrue() -- the free pet order still rides
  end)

  -- Both spend balance, so only one lands. A guaranteed kill beats spread damage.
  it("outranks ARC even at an arc-sized crowd", function()
    reset(); mnemStormcleaver = true; infIndiscriminate = true; denizens = 4; hp(10)
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "bisect 7")).toBeTrue()
    expect(has(cmd, "arc")).toBeFalse()
  end)

  it("but arc still wins when nothing is executable", function()
    reset(); mnemStormcleaver = true; infIndiscriminate = true; denizens = 4; hp(90)
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "arc")).toBeTrue()
    expect(has(cmd, "bisect")).toBeFalse()
  end)
end)


describe("Rage-Fuelled spends the charge on the MOST EXPENSIVE ready ability (v4.7.189)", function()
  -- RW_BR costs: bulwark 28, etch 25, onslaught 36, collide 14.
  -- Priority order is bulwark first (mitigation); with a free charge, cost stops being a
  -- constraint and onslaught (36) should win instead.
  it("normally takes the PRIORITY pick, not the dearest", function()
    reset(); ataxia.vitals.rage = 100
    expect(has(ataxiaBasher_rwBattlerage(";"), "bulwark")).toBeTrue()
  end)

  it("takes ONSLAUGHT (36) over BULWARK (28) while a charge is banked", function()
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.brFreeCharge = true
    expect(has(ataxiaBasher_rwBattlerage(";"), "onslaught 7")).toBeTrue()
  end)

  it("fires the dearest ability even at ZERO rage -- the charge pays for it", function()
    reset(); ataxia.vitals.rage = 0
    ataxiaTemp.brFreeCharge = true
    expect(has(ataxiaBasher_rwBattlerage(";"), "onslaught 7")).toBeTrue()
  end)

  it("respects cooldowns -- dearest READY, not dearest outright", function()
    reset(); ataxia.vitals.rage = 0
    ataxiaTemp.brFreeCharge = true
    ataxiaTemp.rwBrAt = { onslaught = clock }   -- the 36 is held
    -- bulwark (28) is next dearest; etch (25) is aff-gated off, collide is 14.
    expect(has(ataxiaBasher_rwBattlerage(";"), "bulwark")).toBeTrue()
  end)

  it("still honours the affliction gate -- the charge does not go to an etch with no aeon or stun", function()
    reset(); ataxia.vitals.rage = 0
    ataxiaTemp.brFreeCharge = true
    ataxiaTemp.rwBrAt = { onslaught = clock, bulwark = clock }
    expect(has(ataxiaBasher_rwBattlerage(";"), "etch")).toBeFalse() -- no aff: skipped
    expect(has(ataxiaBasher_rwBattlerage(";"), "collide 7")).toBeTrue()
    -- Nothing else ready: the last resort keeps the charge for an ability worth more.
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.brFreeCharge = true
    ataxiaTemp.rwBrAt = { onslaught = clock, bulwark = clock, collide = clock }
    expect(ataxiaBasher_rwBattlerage(";")).toBe("")
  end)

  it("is behaviour-identical with no charge -- the ordering is untouched", function()
    reset(); ataxia.vitals.rage = 100
    local withoutCharge = ataxiaBasher_rwBattlerage(";")
    reset(); ataxia.vitals.rage = 100
    ataxiaTemp.brFreeCharge = nil
    expect(ataxiaBasher_rwBattlerage(";")).toBe(withoutCharge)
  end)
end)

-- URUZ (v4.7.248, user: "in rooms of 3 or more denizens, the first thing we should do is
-- sketch uruz on ground for healing of health", "when in runewarden"). The package's own rune
-- tables (triggers 738/740) already identify uruz as "hp regen", which corroborates it.
describe("uruz on the ground -- health regen in a crowded room", function()
  it("does nothing below the threshold", function()
    reset(); denizens = 2
    expect(ataxiaBasher_rwUruz(";")).toBe("")
  end)

  it("sketches at 3+ denizens", function()
    reset(); denizens = 3
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  -- The rune sits on this room's ground; re-laying it every round would waste the prefix.
  it("is once per room", function()
    reset(); denizens = 3
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    ataxiaBasher_groundRuneBegun("uruz")
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    gmcp.Room.Info.num = 99                      -- a new room needs its own
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  it("honours a custom threshold", function()
    reset(); denizens = 3
    ataxiaBasher.uruzAt = 5
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    denizens = 5
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  -- Unlike sowulu, which skips a shielded round because splash is pointless while razing.
  -- Uruz heals US, so the target's shield is irrelevant -- and a crowded room whose opener is
  -- a raze is exactly the one we want to be healing through.
  it("rides a SHIELDED round too, unlike sowulu", function()
    reset(); denizens = 3
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    reset(); denizens = 3; mnemHammerAndNail = true
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_rwSowulu(";")).toBe("")   -- the sibling still skips
  end)

  it("is FIRST in the assembled round, ahead of sowulu and the swing", function()
    reset(); denizens = 3; mnemHammerAndNail = true
    local cmd = ataxiaBasher_runewardenBashing()
    local u = cmd:find("sketch uruz on ground", 1, true)
    local w = cmd:find("sketch sowulu on ground", 1, true)
    expect(u).toBe(1)                 -- literally the first thing in the round
    expect(w ~= nil and u < w).toBeTrue()
  end)

  it("reaches a shielded round in the assembled command", function()
    reset(); denizens = 3
    ataxiaBasher.shielded = true
    local cmd = ataxiaBasher_runewardenBashing()
    expect(cmd:find("sketch uruz on ground", 1, true)).toBe(1)
  end)

  it("is absent from a quiet room", function()
    reset(); denizens = 1
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "sketch uruz")).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------
-- FURY OF AGES IS NOT INFERNAL-ONLY (v4.7.285)
-- ---------------------------------------------------------------------------
--
-- Fury is a Runewarden ability -- the SnB combos in `aliases/.../snb/003` and `snb/004` have
-- sent `fury on` beside `falcon slay` for as long as they have existed, and a falcon is a
-- Runewarden's bird. The keeper was reachable only from ataxiaBasher_infernalBashing, so a
-- Runewarden holding the boon got nothing: the same one-class-at-a-time gap as Arc (v4.7.244)
-- and the falcon/hyena redeploy (v4.7.284).
describe("Runewarden -- Fury of Ages", function()
  it("does not touch fury without the boon", function()
    reset()
    expect(has(ataxiaBasher_runewardenBashing(), "fury")).toBeFalse()
  end)

  it("raises fury when the boon is held and endurance is healthy", function()
    reset(); infFuryOfAges = true
    expect(has(ataxiaBasher_runewardenBashing(), "fury on")).toBeTrue()
  end)

  -- THE OFF SWITCH IS THE POINT, not a bonus. The boon QUADRUPLES endurance costs, so turning
  -- fury on for a class with nothing to turn it off would strand a Runewarden mid-grind -- the
  -- exact hazard the EP hysteresis was written for.
  it("drops fury before endurance strands us", function()
    reset(); infFuryOfAges = true
    expect(has(ataxiaBasher_runewardenBashing(), "fury on")).toBeTrue()
    clock = clock + 31
    gmcp.Char.Vitals = { ep = 20, maxep = 100 } -- under the 25% off-threshold
    expect(has(ataxiaBasher_runewardenBashing(), "fury off")).toBeTrue()
  end)

  -- Prefixed to EVERY branch the way the Infernal prefixes its `aura`: fury costs willpower,
  -- not balance or equilibrium, so it never competes with the round it rides on.
  it("rides the shielded round too", function()
    reset(); infFuryOfAges = true
    ataxiaBasher.shielded = true
    expect(has(ataxiaBasher_runewardenBashing(), "fury on")).toBeTrue()
  end)

  it("rides the shielded rage-raze round", function()
    reset(); infFuryOfAges = true
    ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    ataxia.vitals.rage = 50
    expect(has(ataxiaBasher_runewardenBashing(), "fury on")).toBeTrue()
  end)
end)

-- v4.7.455 (user: "we need to use bastard for bisect and arc and not hammer").
describe("the hugalaz rune -- bisect needs it on the blade (the maintainer's wade, 2026-12-15)", function()
  local TL = require("trigger_lib")
  local DIR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local REFUSED = "Valafar, a crimson-tinged hellforged longsword does not have the hugalaz rune sketched upon it."
  local DONE = "With a flourish, you finish sketching a hugalaz rune."
  local said
  local function game(text) -- the real triggers, pattern and body
    local n = 0
    for _, f in ipairs({ "381_No_Hugalaz_Rune.lua", "382_Hugalaz_Sketched.lua" }) do
      for _, p in ipairs(TL.patterns(DIR .. f)) do
        if TL.matches(p.pat, p.type, text) then
          local keep = matches
          matches = { text, (text:match("^(.+) does not have")) }
          dofile(DIR .. f)
          matches, n = keep, n + 1
        end
      end
    end
    return n
  end
  local function with(fn)
    local echo0, hpp0 = ataxiaEcho, ataxia.vitals.hpp
    reset(); said = {}
    ataxiaEcho = function(t) said[#said + 1] = t end
    mnemThunderclap, denizens, ataxia.vitals.hpp = true, 2, 100
    ataxiaBasher.falconRakeReady = false
    local ok, err = pcall(fn)
    ataxiaEcho, ataxia.vitals.hpp = echo0, hpp0
    reset()
    if not ok then error(err, 0) end
  end
  local function round() return ataxiaBasher_runewardenBashing() end

  it("the refusal turns the next round into the sketch, and bisect waits for the finish line", function()
    with(function()
      expect(has(round(), "bisect 7")).toBeTrue()
      expect(game(REFUSED)).toBe(1)
      expect(round()).toBe("sketch hugalaz on longsword")
      expect(ataxiaBasher_rwBisect()).toBeNil()
      expect(game(DONE)).toBe(1)
      expect(has(round(), "bisect 7")).toBeTrue()
    end)
  end)

  it("a rune that is there already ends it too", function()
    with(function()
      game(REFUSED)
      expect(has(round(), "sketch hugalaz on longsword")).toBeTrue()
      game("There is no need to duplicate runes.")
      expect(has(round(), "bisect 7")).toBeTrue()
    end)
  end)

  it("names the wielded sword by its id, and never another longsword", function()
    with(function()
      ataxiaTemp.wieldedItems = { ["441711"] = "a crimson-tinged hellforged longsword", ["5"] = "a tower shield" }
      game(REFUSED)
      expect(round()).toBe("sketch hugalaz on longsword441711")
      ataxiaTemp.wieldedItems = { ["9"] = "a plain steel longsword" }
      expect(round()).toBe("sketch hugalaz on longsword")
    end)
  end)

  it("a refusal that we do not know costs 10 s at most, not more: then the normal attack for good, said once", function()
    with(function()
      game(REFUSED)
      for _ = 1, 10 do expect(round()).toBe("sketch hugalaz on longsword"); clock = clock + 1 end
      for _ = 1, 4 do expect(has(round(), "combination 7 slice smash")).toBeTrue() end
      local n = 0
      for _, t in ipairs(said) do if t:find("no answer", 1, true) then n = n + 1 end end
      expect(n).toBe(1)
    end)
  end)

  it("the begin line starts the wait again: a slow sketch is not given up", function()
    with(function()
      game(REFUSED)
      round(); clock = clock + 9
      expect(game("You begin sketching a hugalaz rune on Valafar, a crimson-tinged hellforged longsword.")).toBe(1)
      clock = clock + 4
      expect(round()).toBe("sketch hugalaz on longsword")
      game(DONE)
      expect(has(round(), "bisect 7")).toBeTrue()
    end)
  end)

  it("the rune went to another sword: bisect is refused again at once, so no second sketch", function()
    with(function()
      game(REFUSED); round()
      game("There is no need to duplicate runes.")
      clock = clock + 3
      game(REFUSED)
      expect(has(round(), "combination 7 slice smash")).toBeTrue()
      expect(has(said[#said], "another sword")).toBeTrue()
    end)
  end)

  it("no sketch without a boon that bisects", function()
    with(function()
      game(REFUSED); mnemThunderclap = false
      expect(has(round(), "combination 7 slice smash")).toBeTrue()
      mnemStormcleaver = true
      expect(round()).toBe("sketch hugalaz on longsword")
    end)
  end)

  it("not under 60% health, and not with a step out on the round: the normal attack goes", function()
    with(function()
      game(REFUSED)
      ataxia.vitals.hpp = 59
      expect(has(round(), "combination 7 slice smash")).toBeTrue()
      ataxia.vitals.hpp = 100
      local keep = ataxiaBasher_classRiderHeld
      ataxiaBasher_classRiderHeld = function() return "a pull" end
      local cmd = round()
      ataxiaBasher_classRiderHeld = keep
      expect(has(cmd, "combination 7 slice smash")).toBeTrue()
    end)
  end)

  it("the battlerage that was picked still goes out with the sketch", function()
    with(function()
      game(REFUSED)
      local keep = ataxiaBasher_rwBattlerage
      ataxiaBasher_rwBattlerage = function() return "collide 7" end
      local cmd = round()
      ataxiaBasher_rwBattlerage = keep
      expect(cmd).toBe("collide 7;sketch hugalaz on longsword")
    end)
  end)

  it("another class does nothing with the line", function()
    with(function()
      gmcp.Char.Status.class = "Infernal"
      game(REFUSED)
      gmcp.Char.Status.class = "Runewarden"
      expect(ataxiaTemp.rwHugalaz).toBeNil()
    end)
  end)

  -- 2026-12-20 08:15:51 (OURS): Stormcleaver claimed, the sketch got no known answer twice, no BISECT for two wades. The rune was there.
  it("the claim of a bisect boon starts no sketch: the first bisect goes, and only the game's refusal asks for the rune", function()
    with(function()
      local Mn, realM, realSend = ataxia.mnemosyne, matches, send
      local text, onClaim, held = Mn.claimText, Mn.onBoonClaim, Mn.claimHeld
      Mn.claimHeld = function() return false end
      Mn.claimText = function(n) return n end
      Mn.onBoonClaim = function(n, arm) arm(n) end          -- the game confirmed it
      send = function() end
      matches = { "boon claim Stormcleaver", "Stormcleaver" }
      mnemThunderclap, mnemStormcleaver = false, false
      local ok, err = pcall(dofile, "src_new/aliases/levi_ataxia/for_levi/levi_062424/mnemosyne/002_Boon_Claim.lua")
      matches, send, Mn.claimText, Mn.onBoonClaim, Mn.claimHeld = realM, realSend, text, onClaim, held
      expect(err).toBeNil()
      expect(ok).toBeTrue()
      expect(mnemStormcleaver).toBeTrue()
      expect(ataxiaTemp.rwHugalaz).toBeNil()
    end)
  end)

  it("a second sketch that waits with no boon (the wade is over) does not hold bisect for good; the wrong sword is not sketched again", function()
    with(function()
      game(REFUSED)
      for _ = 1, 11 do round(); clock = clock + 1 end
      clock = clock + 60
      game(REFUSED)
      expect(ataxiaTemp.rwHugalaz.off).toBeNil()
      local realBoon = ataxiaBasher_towerBoon
      ataxiaBasher_towerBoon = function() return false end
      expect(ataxiaBasher_rwHugalazHolds()).toBeTrue()
      clock = clock + 60
      expect(ataxiaBasher_rwHugalazHolds()).toBeFalse()
      game(REFUSED)                                           -- that one bisect was refused: held for another pause
      expect(ataxiaBasher_rwHugalazHolds()).toBeTrue()
      clock = clock + 60
      expect(ataxiaBasher_rwHugalazHolds()).toBeFalse()
      for _, sent in ipairs({ false, true }) do               -- the wade ends before the sketch went, or before its answer
        ataxiaTemp.rwHugalaz = nil
        game(REFUSED)
        if sent then ataxiaTemp.rwHugalaz.sentAt, ataxiaTemp.rwHugalaz.tries = clock, 1 end
        clock = clock + 59
        expect(ataxiaBasher_rwHugalazHolds()).toBeTrue()
        clock = clock + 1
        expect(ataxiaBasher_rwHugalazHolds()).toBeFalse()
      end
      ataxiaBasher_towerBoon = realBoon
      ataxiaTemp.rwHugalaz, ataxiaTemp.rwHugalazDoneAt = nil, clock
      game(REFUSED)                                           -- the game took a sketch 0 s ago, on another sword
      expect(ataxiaTemp.rwHugalaz.wrong).toBeTrue()
      clock = clock + 60
      expect(has(round(), "bisect 7")).toBeTrue()
      game(REFUSED)
      expect(ataxiaTemp.rwHugalaz.off).toBeTrue()
      expect(has(round(), "sketch hugalaz")).toBeFalse()
      ataxiaTemp.rwHugalaz, ataxiaTemp.rwHugalazDoneAt = nil, nil
    end)
  end)

  it("low for a whole pause: the refusal of the asking bisect takes no try from the first sketches, and the player is told", function()
    with(function()
      game(REFUSED)
      clock = clock + 60
      game(REFUSED)
      expect(ataxiaTemp.rwHugalaz.tries).toBe(0)
      expect(ataxiaBasher_rwHugalazHolds()).toBeTrue()
      local before = #said
      for _ = 1, 11 do round(); clock = clock + 1 end
      expect(ataxiaTemp.rwHugalaz.off).toBeTrue()
      expect(#said).toBe(before + 1)
    end)
  end)

  it("off is not for good: after 60 s one bisect asks the game; refused, off again; it ran, the belief goes", function()
    local LANDED = "Lightning follows the path of Valafar, a crimson-tinged hellforged longsword as you sweep it at a royal guard of Zanzibaar, a clap of thunder heralding your strike."
    with(function()
      game(REFUSED)
      for _ = 1, 11 do round(); clock = clock + 1 end          -- two sketches with no answer: off
      expect(ataxiaTemp.rwHugalaz.off).toBeTrue()
      expect(has(round(), "bisect 7")).toBeFalse()
      expect(ataxiaBasher_rwHugalazHolds()).toBeTrue()
      clock = clock + 60
      expect(ataxiaBasher_rwHugalazHolds()).toBeFalse()
      expect(has(round(), "bisect 7")).toBeTrue()
      local before = #said
      game(REFUSED)
      expect(#said).toBe(before)                              -- not said again
      expect(has(round(), "sketch hugalaz")).toBeTrue()       -- the rune is really not there: one more sketch
      expect(has(round(), "bisect 7")).toBeFalse()
      clock = clock + 5
      expect(has(round(), "sketch hugalaz")).toBeFalse()      -- no answer again: off, twice as long
      expect(ataxiaTemp.rwHugalaz.off).toBeTrue()
      expect(#said).toBe(before)
      clock = clock + 119
      expect(has(round(), "bisect 7")).toBeFalse()
      clock = clock + 1
      expect(has(round(), "bisect 7")).toBeTrue()
      local F = DIR .. "highlighting/035_Bisect_Thunderclap.lua"
      expect(TL.matches(TL.patterns(F)[1].pat, 1, LANDED)).toBeTrue()
      local realM, realL, realB = matches, ataxia_bisectLanded, {}
      for _, fn in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat" }) do realB[fn] = _G[fn]; _G[fn] = function() end end
      ataxia_bisectLanded = nil
      matches = { LANDED, "a royal guard of Zanzibaar" }
      local ok, err = pcall(dofile, F)
      matches, ataxia_bisectLanded = realM, realL
      for _, fn in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat" }) do _G[fn] = realB[fn] end
      if not ok then error(err, 0) end
      expect(ataxiaTemp.rwHugalaz).toBeNil()
      expect(has(round(), "bisect 7")).toBeTrue()
    end)
  end)
end)

describe("Two Handed -- bisect and arc wield the bastard sword", function()
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/015_Two_Hand_Raze.lua")
  local function hammer() ataxiaTemp.wieldedItems = { ["1"] = "a steel warhammer" } end

  it("a Thunderclap bisect wields the bastard first, after the falcon", function()
    reset(); ataxia.vitals.knight = "Two Handed"; hammer()
    mnemThunderclap = true; denizens = 3
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "falcon rake 7;wield bastard;bisect 7")).toBeTrue()
    expect(ataxiaTemp.twoHandRound).toBe("other")
  end)

  it("a Stormcleaver execute and an arc do the same", function()
    reset(); ataxia.vitals.knight = "Two Handed"; hammer()
    mnemStormcleaver = true; denizens = 1; gmcp.IRE.Target.Info = { hpperc = "10" }
    expect(has(ataxiaBasher_runewardenBashing(), "wield bastard;bisect 7")).toBeTrue()
    reset(); ataxia.vitals.knight = "Two Handed"; hammer()
    infIndiscriminate = true; denizens = 3
    expect(has(ataxiaBasher_runewardenBashing(), "wield bastard;arc")).toBeTrue()
  end)

  it("sends no wield with the bastard already in hand", function()
    reset(); ataxia.vitals.knight = "Two Handed"
    ataxiaTemp.wieldedItems = { ["2"] = "a steel bastard sword" }
    mnemThunderclap = true; denizens = 3
    expect(has(ataxiaBasher_runewardenBashing(), "wield")).toBeFalse()
  end)

  it("a normal round keeps the DPS pick and is marked for the ledger", function()
    reset(); ataxia.vitals.knight = "Two Handed"; hammer()
    ataxiaBasher.twoHandMode = "warhammer"
    local cmd = ataxiaBasher_runewardenBashing()
    expect(has(cmd, "wield")).toBeFalse()
    expect(has(cmd, "slaughter 7")).toBeTrue()
    expect(ataxiaTemp.twoHandRound).toBe("single")
    ataxiaBasher.twoHandMode = "bastard"
    expect(has(ataxiaBasher_runewardenBashing(), "wield bastard;slaughter 7")).toBeTrue()
    ataxiaBasher.twoHandMode = nil
  end)

  it("other specs never wield", function()
    reset(); hammer(); mnemThunderclap = true; denizens = 3
    expect(has(ataxiaBasher_runewardenBashing(), "wield")).toBeFalse()
  end)
end)

-- 2026-12-07, the game: "Battlefury speed/precision can now be added inline at the end of a
-- weaponmastery attack (OVERHAND MAKARIOS CURARE SPEED)". The maintainer: no separate command to
-- send battlefury. Every Two Handed knight basher puts SPEED at the end of SLAUGHTER / CARVE /
-- SPLINTER; BATTLEFURY FOCUS is never sent. Literal strings, before -> after:
--   bash  "battlefury focus speed;falcon rake 7;wield bastard;slaughter 7" -> "falcon rake 7;wield bastard;slaughter 7 speed"
--   raze  "battlefury focus speed;carve 7;"                                -> "carve 7 speed;"
describe("Two Handed -- battlefury SPEED rides the attack inline", function()
  local function sword() ataxiaTemp.wieldedItems = { ["2"] = "a steel bastard sword" } end
  local function hammer() ataxiaTemp.wieldedItems = { ["1"] = "a steel warhammer" } end
  local saveBR = ataxiaBasher.battlerage
  local saveClass = ataxiaTemp.class

  it("Runewarden: the normal round is SLAUGHTER <t> SPEED, no BATTLEFURY FOCUS", function()
    reset(); ataxia.vitals.knight = "Two Handed"; hammer()
    ataxiaBasher.twoHandMode = "bastard"
    local cmd = ataxiaBasher_runewardenBashing()
    ataxiaBasher.twoHandMode = nil
    expect(cmd).toBe(";falcon rake 7;wield bastard;slaughter 7 speed")
    expect(has(cmd, "battlefury")).toBeFalse()
  end)

  it("Runewarden: the shield raze is CARVE <t> SPEED (SPLINTER with the hammer)", function()
    reset(); ataxia.vitals.knight = "Two Handed"; sword()
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_runewardenBashing()).toBe("carve 7 speed;")
    hammer()
    expect(ataxiaBasher_runewardenBashing()).toBe("splinter 7 speed;")
  end)

  it("Runewarden: a rage raze rides ahead of the inline SLAUGHTER", function()
    reset(); ataxia.vitals.knight = "Two Handed"; sword()
    ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    ataxia.vitals.rage = 20
    expect(ataxiaBasher_runewardenBashing()).toBe("shiver 7;falcon rake 7;slaughter 7 speed")
  end)

  it("Paladin and the knight fallback (Unnamable): SLAUGHTER / CARVE with SPEED inline", function()
    -- An earlier describe in this file may load basher/001, whose real assembler needs more world.
    local saveAsm = ataxiaBasher_assembleBattlerage
    ataxiaBasher_assembleBattlerage = function() return "" end
    ataxiaBasher.battlerage = { Runewarden = saveBR.Runewarden, Paladin = { raze = "x" }, Unnamable = { raze = "y" } }
    reset(); ataxia.vitals.knight = "Two Handed"; sword(); ataxiaTemp.class = "Unnamable"
    local pal, kn, palRaze, knRaze
    local ok, err = pcall(function()
      pal = ataxiaBasher_paladinBashing()
      kn = ataxiaBasher_knightBashing()
      ataxiaBasher.shielded = true
      palRaze = ataxiaBasher_paladinBashing()
      knRaze = ataxiaBasher_knightBashing()
    end)
    ataxiaBasher.battlerage = saveBR
    ataxiaTemp.class = saveClass
    ataxiaBasher_assembleBattlerage = saveAsm
    if not ok then error(err) end
    expect(has(pal, "slaughter 7 speed")).toBeTrue()
    expect(has(kn, "slaughter 7 speed")).toBeTrue()
    expect(has(palRaze, "carve 7 speed")).toBeTrue()
    expect(has(knRaze, "carve 7 speed")).toBeTrue()
    for _, c in ipairs({ pal, kn, palRaze, knRaze }) do expect(has(c, "battlefury")).toBeFalse() end
  end)
end)

-- THE BLADE IS NOT IN OUR HAND (v4.7.787): 105 refused BISECTs on 2026-12-21, after the engage step unwielded with both arms broken.
describe("the runeblade is not in our hand", function()
  local TL = require("trigger_lib")
  local DIR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local REFUSED = "You are not wielding your runeblade."
  local IN_HAND = "You begin to wield Valafar, a crimson-tinged hellforged longsword in your left hand."
  local out, clock
  local function game(text)
    local n = 0
    for _, f in ipairs({ "829_Runeblade_Not_Wielded.lua", "830_Runeblade_In_Hand.lua" }) do
      for _, p in ipairs(TL.patterns(DIR .. f)) do
        if TL.matches(p.pat, p.type, text) then
          local keep = matches
          matches = { text, (text:match("wield (.+) in your")) }
          dofile(DIR .. f)
          matches, n = keep, n + 1
        end
      end
    end
    return n
  end
  local function with(fn)
    local g = {}
    for _, k in ipairs({ "ataxiaEcho", "send", "getEpoch", "ataxia_selfArmOut", "basher_engaged" }) do g[k] = _G[k] end
    local vit0, en0 = gmcp.Char.Vitals, ataxiaBasher.enabled
    local aff0, w0, knight0, hpp0, st0 = ataxia.afflictions, ataxia.getWeapon, ataxia.vitals.knight, ataxia.vitals.hpp, gmcp.Char.Status
    reset(); out, clock = {}, 90000
    getEpoch = function() return clock end
    send = function(c) out[#out + 1] = c end
    ataxiaEcho = function() end
    do -- the real arm reader alone: the rest of that file (its table, its handlers) must not reach the other test files
      local all, reg = {}, registerAnonymousEventHandler
      for k, v in pairs(_G) do all[k] = v end
      registerAnonymousEventHandler, selfLimbDamage = function() return 0 end, nil
      dofile("src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/002_Track_The_Damage.lua")
      local reader = ataxia_selfArmOut
      for k in pairs(_G) do if all[k] == nil then _G[k] = nil end end
      for k, v in pairs(all) do _G[k] = v end
      ataxia_selfArmOut, registerAnonymousEventHandler = reader, reg
    end
    ataxia.afflictions, ataxia.vitals.knight, ataxia.vitals.hpp = {}, "Sword and Shield", 100
    ataxia.getWeapon = function(n) return n end
    gmcp.Char.Status = { class = "Runewarden", level = "100", gold = "1" }
    gmcp.Char.Vitals, ataxiaBasher.enabled = { bal = "1", eq = "1" }, true
    mnemThunderclap, denizens, ataxiaBasher.falconRakeReady = true, 2, false
    local ok, err = pcall(fn)
    for k in pairs({ ataxiaEcho = 1, send = 1, getEpoch = 1, ataxia_selfArmOut = 1, basher_engaged = 1 }) do _G[k] = g[k] end
    ataxia.afflictions, ataxia.getWeapon, ataxia.vitals.knight, ataxia.vitals.hpp, gmcp.Char.Status = aff0, w0, knight0, hpp0, st0
    gmcp.Char.Vitals, ataxiaBasher.enabled = vit0, en0
    ataxiaTemp.rwNoBlade = nil
    reset()
    if not ok then error(err, 0) end
  end

  it("the refusal stops BISECT; with an arm out no wield, with both whole the wield; the game's line ends it", function()
    with(function()
      expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
      ataxia.afflictions = { brokenleftarm = true }
      expect(game(REFUSED)).toBe(1)
      expect(ataxiaBasher_rwBisect()).toBeNil()
      expect(#out).toBe(0)
      ataxia.afflictions = {}
      expect(ataxiaBasher_rwBisect()).toBeNil()
      expect(out[1]).toBe("wield left longsword;wield right shield")
      ataxiaBasher_rwBisect()
      expect(#out).toBe(1)
      expect(game("You begin to wield a stygian shield in your right hand.")).toBe(1)
      expect(ataxiaBasher_rwBisect()).toBeNil()
      expect(game(IN_HAND)).toBe(1)
      expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
    end)
  end)

  it("off equilibrium no try is spent; a shielded round wields too; not in a fight with a player", function()
    with(function()
      gmcp.Char.Vitals.eq = "0" -- a RESTORE of four limbs: 7 s
      game(REFUSED)
      for _ = 1, 8 do clock = clock + 1; ataxiaBasher_rwBisect() end
      expect(#out).toBe(0)
      gmcp.Char.Vitals.eq = "1"
      ataxiaBasher.shielded = true
      ataxiaBasher_runewardenBashing()
      ataxiaBasher.shielded = false
      expect(#out).toBe(1)
      ataxiaTemp.rwNoBlade, out = nil, {}
      local keep = target
      target = "Seasone"
      game(REFUSED)
      target = keep
      expect(#out).toBe(0)
      expect(ataxiaTemp.rwNoBlade).toBeNil()
    end)
  end)

  it("three wields 3 s apart, then each 30 s; after 60 s one BISECT asks the game again", function()
    with(function()
      game(REFUSED)
      for _ = 1, 20 do clock = clock + 1; ataxiaBasher_rwBisect() end
      expect(#out).toBe(3)
      clock = clock + 41
      expect(ataxiaBasher_rwBisect()).toBe("bisect 7")
    end)
  end)

  it("the engage step leaves our hands alone while an arm is out", function()
    local f = assert(io.open("src_new/scripts/levi_ataxia/levi/ataxia/genrunning/003_Engaged_Disengage.lua", "r"))
    local src = f:read("*a"); f:close()
    local rest = {}
    for l in src:gmatch("[^\n]+") do
      if l:find("[^%a]send%(") and l:find("unwield", 1, true) and l:find(";wield", 1, true) then rest[#rest + 1] = l end
    end
    expect(#rest).toBe(0) -- each one goes through changeHands
    local fn = assert(src:match("(local function changeHands%(cmd%).-\nend\r?\n)"))
    with(function()
      local change = assert((loadstring or load)(fn .. " return changeHands"))()
      ataxia.afflictions = { damagedrightarm = true }
      expect(change("unwield left;unwield right;wield left x")).toBe(false)
      expect(#out).toBe(0)
      ataxia.afflictions = {}
      expect(change("unwield left;unwield right;" .. ataxiaBasher_knightWield())).toBe(true)
      expect(out[1]).toBe("unwield left;unwield right;wield left longsword;wield right shield")
      gmcp.Char.Status.class, ataxia.vitals.knight = "Infernal", "Two Handed"
      expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
      gmcp.Char.Status.class = "Runewarden"
      expect(ataxiaBasher_knightWield()).toBe("wield bastard")
    end)
  end)
end)

target = nil
ataxiaBasher.uruzAt = nil

-- Restore shared state for whoever runs after us (files share one Lua state).
mnemHammerAndNail, mnemFalconersTactics = false, false
mnemThunderclap = false
getEpoch = _epoch
