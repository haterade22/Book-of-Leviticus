--- test_bard_songstep_2026_12_15.lua -- the Songstep dance chosen from the numbers (basher/002), and held until it lands (basher/001)
--
-- The maintainer, 2026-12-15: "I want the system to automatically choose the correct dance based on the situation when in
-- bard in a wade, if we have this boon". The wade of 2026-12-15 (30 ripples, the private record behind
-- tools/songstep_report.py): 139 `dance` sends, 93 switches, about 212 s of balance on them, Harrying <-> Hawkstep at each
-- arrival and kill; 41 sends queued by the game and wiped by the next round's `queue addclearfull`; `hawkstep` added under
-- blackout at 13:44:53 while the defence list kept `harrying` for 55 minutes; the Imp Lord and Dr. Kortoxian never seen as
-- the boss. The numbers here are the record's (ripple, denizens, health) and its lines.
--
-- Real code: basher/001 (the round and its hold, ataxiaBasher_targetIsBoss), basher/002 (the Bard round and the dance),
-- the triggers 043 (a fire line) and 351 (Health lost) through their own patterns. One Lua state: every global is restored.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local clock = 1797362584       -- 12:43:04 of the record
getEpoch = function() return clock end
ataxiaEcho = function() end
get_Battlerage = function() end
tempTimer = function() return 1 end
killTimer = function() end
haveDef = function() return false end
battleRage_Timers = {}
selectString, setBold, fg, deselect, resetFormat = function() end, function() end, function() end, function() end, function() end

-- The GMCP handlers basher/002 registers: kept, so the test can play the game's Char.Defences.Add.
local handlers = {}
registerAnonymousEventHandler = function(ev, fn)
  handlers[ev] = handlers[ev] or {}
  table.insert(handlers[ev], fn)
  return #handlers[ev]
end
killAnonymousEventHandler = function() end

ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, bardStuff = {} }
ataxiaBasher = {}
ataxiaTemp = {}
ataxiaTables = {}
gmcp = { Room = { Info = { area = "", num = 68155 } }, Char = { Status = { class = "Bard", level = "100 " }, Vitals = {} },
         IRE = { Target = { Info = {} } } }
for _, f in ipairs({ "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/005_Tower_Boons.lua",
                     "src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua",
                     "src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua" }) do
  local okF, errF = pcall(dofile, f)
  if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
end
function ataxiaBasher_assembleBattlerage() return "" end
ataxiaBasher_bashingFuncs = { Bard = "ataxiaBasher_bardBashing" }
ataxia_escapeOwnsEq = function() return false end
ataxia_loadCureRound = function() return nil end
ataxiaBasher_mnemLdeck = function() return "" end

-- The decision log, recorded.
local rec = {}
ataxiaWhy = {
  live = function() return true end, on = function() return true end, open = function() end, close = function() end,
  useLadder = function() end,
  hold = function(r, ...) rec[#rec + 1] = "hold " .. string.format(r, ...) end,
  pick = function(n, r, ...) rec[#rec + 1] = "pick " .. n .. ": " .. string.format(r, ...) end,
  skip = function(n, r, ...) rec[#rec + 1] = "skip " .. n .. ": " .. string.format(r, ...) end,
}
local function said(needle)
  for _, r in ipairs(rec) do if r:find(needle, 1, true) then return r end end
  return nil
end

local MAXHP = 8915
local function reset(o)
  o = o or {}
  mock.reset()
  rec = {}
  clock = clock + 1000
  mnemSongstep, mnemDeadlyFlourish, bardWarmarch, bardtempo, bardtempostance = true, false, false, nil, nil
  ataxiaTemp = {}
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxia.bardStuff = { bashPunctuate = false, footworkFlourish = false }
  ataxia.vitals = { hp = math.floor(MAXHP * (o.hp or 100) / 100), maxhp = MAXHP, hpp = o.hp or 100, bal = true, eq = true, mp = 7000 }
  ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.shielded = true, true, false
  ataxiaBasher.denizenResist = {}
  target, secondTarget = o.target or 317506, o.name or "a Dyissan archer"
  ataxia.denizensHere = {}
  for i = 1, (o.n or 1) do ataxia.denizensHere[317500 + i] = o.name or "a Dyissan archer" end
  ataxia.mnemosyne = { _denizenCount = function() return o.n or 1 end, run = { ripple = o.ripple or 1, boss = o.boss },
                       map = { _ripple = o.ripple or 1 } }
  gmcp.IRE.Target.Info = { id = tostring(target), hpperc = tostring(o.tgt or 100) .. "%" }
  gmcp.Room.Info.num = 68155
  if o.dance then ataxiaBasher_bardDanceLanded(o.dance) end
end

-- The game says a defence came up (GMCP Char.Defences.Add), through the handler basher/002 registered.
local function defAdd(name)
  gmcp.Char.Defences = { Add = { name = name, desc = name } }
  for _, fn in ipairs(handlers["gmcp.Char.Defences.Add"] or {}) do fn("gmcp.Char.Defences.Add") end
end

-- A trigger file, fired with a line of the record through its own pattern.
local function fire(path, text)
  local pats = TL.patterns(path)
  if not TL.anyMatches(pats, text) then return false end
  line, matches = text, TL.captures(pats, text)
  local okF, errF = pcall(dofile, path)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
  return true
end

-- Our health falls from `from` % to `to` % over 10 s, with the hits that took it (Health lost lines of the record's size).
local function falling(from, to, hitSize)
  local start = clock
  clock = start - 10
  ataxia.vitals.hp = math.floor(MAXHP * from / 100)
  ataxiaBasher_bardDanceSituation(clock)
  for i = 1, 10 do
    clock = start - 10 + i
    fire(TRG .. "351_Health_Lost_By_Type.lua", "Health lost: " .. hitSize .. " (physical cutting).")
  end
  clock = start
  ataxia.vitals.hp = math.floor(MAXHP * to / 100)
end

local function round()
  mock.sent_commands = {}
  rec = {}
  ataxiaBasher_assembleAttack()
  return table.concat(mock.sent_commands, " | ")
end

describe("Songstep: which dance, from the numbers", function()
  -- 12:43:20 of the record: a second Dyissan archer came in and the bare rule switched to Hawkstep, at 92% health.
  -- Break-back: the count rule (`n >= 2 -> hawkstep`) wants Hawkstep here.
  it("a second denizen in a calm room is no reason to leave Harrying", function()
    reset({ n = 2, hp = 92, dance = "harrying" })
    local want, pays, why = ataxiaBasher_bardDancePick(ataxiaBasher_bardDanceSituation())
    expect(want).toBe("harrying")
    expect(pays).toBeFalse()
    expect(why:find("already dancing harrying", 1, true) ~= nil).toBeTrue()
    expect(ataxiaBasher_bardDance(";")).toBe("")
  end)

  -- 14:06:40 of the record (ripple 20, two denizens): our health at 67% and falling about 3%/s.
  -- Break-back: without the danger branch the pick stays in Harrying.
  it("Hawkstep when our health falls and the projection ends below the floor", function()
    reset({ n = 2, ripple = 20, dance = "harrying" })
    falling(95, 67, 300)
    expect(ataxiaBasher_bardDance(";")).toBe("dance hawkstep;")
    expect(ataxiaTemp.bardDanceWhy:find("danger: room", 1, true) ~= nil).toBeTrue()
    expect(ataxiaTemp.bardDanceWhy:find("Harrying ends at", 1, true) ~= nil).toBeTrue()
  end)

  -- Break-back: without the calm hold, Hawkstep gives way at the first calm round.
  it("Hawkstep stays until the room has been calm for `calm` s, then Harrying is bought back", function()
    reset({ n = 2, ripple = 20, dance = "harrying" })
    falling(95, 67, 300)
    expect(ataxiaBasher_bardDance(";")).toBe("dance hawkstep;")
    defAdd("hawkstep")
    ataxiaTemp.bardHits, ataxiaTemp.bardHpRing = {}, {}       -- the room went calm and we healed
    ataxia.vitals.hp = MAXHP
    clock = clock + 3
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("staying in hawkstep: calm for 3.0 of 10 s") ~= nil).toBeTrue()
    clock = clock + 8
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- Break-back: without the pay test a last archer at 20% would cost a balance to switch.
  it("a last denizen low on health is never worth a switch, and the refusal names the numbers", function()
    reset({ n = 1, tgt = 20, ripple = 4, dance = "hawkstep" })
    expect(ataxiaBasher_bardDance(";")).toBe("")
    local row = said("harrying wanted, but the fight has")
    expect(row ~= nil).toBeTrue()
    expect(row:find("pays from 12.6 s", 1, true) ~= nil).toBeTrue()
    -- the same room with three archers at full health pays
    reset({ n = 3, ripple = 4, dance = "hawkstep" })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- Break-back: the exit at floor + exit (65%) reverted to the entry floor (50%) leaves Hawkstep here.
  it("Hawkstep stays while the Harrying projection is under 65%, though above the 50% floor", function()
    reset({ n = 3, ripple = 20, hp = 75, dance = "hawkstep" })
    ataxiaTemp.bardHpRing = { { t = clock - 20, hp = 100 } }                  -- 25 points in 20 s
    ataxiaTemp.bardHits = { { t = clock - 5, amount = 1783, f = 0.75 } }        -- taken in Hawkstep
    local want, pays, why, num = ataxiaBasher_bardDancePick(ataxiaBasher_bardDanceSituation())
    expect(num.endH > 50 and num.endH < 65).toBeTrue()
    expect(want).toBe("hawkstep")
    expect(why:find("already dancing hawkstep", 1, true) ~= nil).toBeTrue()
  end)

  -- THE RIPPLE-25 FLOOR (the review of 2026-12-15). Break-back: without it a calm two-denizen room at ripple 26 keeps
  -- Harrying, as below ripple 25.
  it("from ripple 25, Hawkstep in a room of 2+ denizens or with a big blow; the boss keeps its Wavedance", function()
    reset({ n = 2, ripple = 26, dance = "harrying" })
    expect(ataxiaBasher_bardDance(";")).toBe("dance hawkstep;")
    expect(ataxiaTemp.bardDanceWhy:find("the ripple-25 floor: 2 denizens here", 1, true) ~= nil).toBeTrue()
    reset({ n = 2, ripple = 24, dance = "harrying" })
    expect(ataxiaBasher_bardDance(";")).toBe("")                               -- below 25: the reactive rule
    -- one denizen whose biggest blow, by the mob database, is 45% of our health
    reset({ n = 1, ripple = 25, dance = "harrying", name = "a frenzied wendigo" })
    ataxiaMobs = { key = function(n) return n:lower() end,
                   room = function() return { ten = 20, worst = { one = 45 } } end }
    expect(ataxiaBasher_bardDance(";")).toBe("dance hawkstep;")
    expect(ataxiaTemp.bardDanceWhy:find("its biggest blow is 45% of our health", 1, true) ~= nil).toBeTrue()
    ataxiaMobs = nil
    reset({ n = 1, ripple = 25, dance = "harrying", name = "a frenzied wendigo" })
    expect(ataxiaBasher_bardDance(";")).toBe("")                               -- one denizen, no big blow known
    reset({ n = 2, ripple = 25, boss = "Duke Semiro", name = "Duke Semiro", dance = "harrying" })
    expect(ataxiaBasher_bardDance(";")).toBe("dance wavedance;")
  end)

  -- THE ROUND TRIP (the coordinator's ruling, 2026-12-15). Break-back: with the single 12.6 s threshold, one denizen at
  -- ripple 26 (13.0 s of fight left in Hawkstep) is handed back to Harrying.
  it("from ripple 25 a hand-back to Harrying must pay for the switch back too, and a lone big hitter never gets one", function()
    reset({ n = 1, ripple = 26, dance = "hawkstep" })
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("harrying wanted, but the fight has 13.0 s left in hawkstep and the switch pays from 25.2 s") ~= nil).toBeTrue()
    reset({ n = 1, ripple = 24, dance = "hawkstep", tgt = 100 })
    ataxiaBasher_BARD_DANCE.killBase = 4.6                       -- 13.4 s left below the floor: the single threshold pays
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    ataxiaBasher_BARD_DANCE.killBase = 4.0
    reset({ n = 1, ripple = 26, dance = "hawkstep", name = "a frenzied wendigo" })
    ataxiaMobs = { key = function(n) return n:lower() end,
                   room = function() return { ten = 20, worst = { one = 45 } } end }
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("already dancing hawkstep: the ripple-25 floor: its biggest blow is 45% of our health") ~= nil).toBeTrue()
    ataxiaMobs = nil
  end)

  it("the floor keeps Hawkstep for 10 s of calm after the room thins to one", function()
    reset({ n = 2, ripple = 26, dance = "hawkstep" })
    expect(ataxiaBasher_bardDance(";")).toBe("")                               -- the floor: already dancing it
    ataxia.mnemosyne._denizenCount = function() return 1 end
    clock = clock + 2
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("staying in hawkstep: calm for 2.0 of 10 s") ~= nil).toBeTrue()
  end)

  it("from no dance at all the first one is bought for any fight that outlasts it", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- 13:43:14 and 14:05:43 of the record: "Objective: defeat the Imp Lord", "defeat Dr. Kortoxian". The first word was
  -- too short, so neither was the boss. Break-back: the old match (`match("[%a]+")`, at least 4 letters) fails both.
  it("Wavedance on the boss of the ripple, also when its name starts with a short word", function()
    for _, b in ipairs({ { "Celepharn, High Priest of Life", "Celepharn, High Priest of Life" },
                         { "the Imp Lord", "the Imp Lord" }, { "Dr. Kortoxian", "Dr. Kortoxian" } }) do
      reset({ n = 1, ripple = 15, boss = b[1], name = b[2], dance = "harrying" })
      expect(ataxiaBasher_targetIsBoss()).toBeTrue()
      expect(ataxiaBasher_bardDance(";")).toBe("dance wavedance;")
    end
    reset({ n = 2, ripple = 15, boss = "the Imp Lord", name = "a wizened imp mage", dance = "harrying" })
    expect(ataxiaBasher_targetIsBoss()).toBeFalse()   -- an add in the boss room is not the boss
  end)

  it("Wavedance on a denizen that CONSIDER showed resisting the damage of our swing", function()
    -- psychic alone: the round punctuates instead (cutting), so the resistance is routed around, not danced against
    reset({ n = 3, ripple = 8, name = "a stout footsoldier", dance = "harrying" })
    ataxiaBasher_considerResist("a stout footsoldier", "strong", "psychic")
    expect(ataxiaBasher_bardDance(";")).toBe("")
    ataxiaBasher_considerResist("a stout footsoldier", "strong", "physical cutting")
    expect(ataxiaBasher_bardDance(";")).toBe("dance wavedance;")
    -- one of them at full health dies in Harrying before a Wavedance pays for itself
    reset({ n = 1, ripple = 8, name = "a stout footsoldier", dance = "harrying" })
    ataxiaBasher_considerResist("a stout footsoldier", "strong", "physical cutting")
    ataxiaBasher_considerResist("a stout footsoldier", "strong", "psychic")
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("wavedance wanted, but the fight has") ~= nil).toBeTrue()
  end)
end)

describe("Songstep: one send, and the queue held until it lands", function()
  -- Break-back: without the wait, the second call (a new decision) is free to send again.
  it("no second dance while the first is unanswered; it lands by GMCP; an unanswered one backs off", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    clock = clock + 1
    expect(ataxiaBasher_bardDanceWaiting()).toBe("harrying")
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("harrying was sent 1.0 s ago and has not landed") ~= nil).toBeTrue()
    defAdd("harrying")
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
    expect(ataxiaBasher_bardDanceNow()).toBe("harrying")
    -- unanswered: given up after `confirm`, and not tried again for `backoff`
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    clock = clock + 4
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("harrying waits 10.0 s more (it did not land in 4.0 s)") ~= nil).toBeTrue()
    clock = clock + 11
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- Break-back: without the note, a dance wiped by our own `cq all` waits out its bound and then 10 s more.
  it("a dance wiped by one of our own clears is asked again at once, with no backoff", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    ataxiaBasher_diagnoseNoteSent("queue addclearfull freestand stand", "the attack round")    -- its own round
    expect(ataxiaBasher_bardDanceWaiting()).toBe("harrying")
    ataxiaBasher_diagnoseNoteSent("queue addclear freestand touch shield", "the shield")      -- another queue: kept
    expect(ataxiaBasher_bardDanceWaiting()).toBe("harrying")
    ataxiaBasher_diagnoseNoteSent("cq all", "the shield's flush")
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
    expect(said("the shield's flush wiped the queued harrying (cq all): asked again, no backoff") ~= nil).toBeTrue()
    clock = clock + 0.3
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- The record has the line 25 times. Break-back: without the call in clean-up/015 the hold waits out 3.5 s.
  it("the game's paralysis refusal releases the hold, and the dance waits 2 s, not 10", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    deleteLine = function() end
    expect(fire(TRG .. "clean-up/015_Cut_down_paralysis_spam.lua", "Your state of paralysis prevents you from doing that.")).toBeTrue()
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
    clock = clock + 1
    expect(ataxiaBasher_bardDance(";")).toBe("")
    clock = clock + 1.5
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  it("prone releases the wait: the round's stand must go", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    ataxia.afflictions.prone = true
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
  end)

  -- 12:43:21.714 to 12:43:22.485 of the record: `dance harrying` was added to the balance queue, and the next round's
  -- `queue addclearfull` cleared it. Break-back: without the hold in basher/001 the second round is sent.
  it("the round that sends the dance goes; every round after it holds until the dance lands", function()
    reset({ n = 1, ripple = 1 })
    local first = round()
    expect(first:find("dance harrying", 1, true) ~= nil).toBeTrue()
    expect(first:find("blade flick", 1, true)).toBeNil()           -- the dance replaces the swing
    clock = clock + 0.3
    expect(round()).toBe("")
    expect(said("hold the dance harrying was sent 0.3 s ago and has not landed") ~= nil).toBeTrue()
    defAdd("harrying")
    clock = clock + 0.3
    local after = round()
    expect(after:find("blade flick 317506 nomos", 1, true) ~= nil).toBeTrue()
    expect(after:find("dance ", 1, true)).toBeNil()
  end)

  -- Break-back: with the hold above the emergency layer, the class cure waits behind the dance.
  it("the class cure and an emergency card go through the hold, and their clear drops the dance", function()
    reset({ n = 1, ripple = 1 })
    expect(round():find("dance harrying", 1, true) ~= nil).toBeTrue()
    ataxia_loadCureRound = function() return "fitness" end
    clock = clock + 0.3
    expect(round()).toBe("queue addclearfull freestand stand | fitness")
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
    ataxia_loadCureRound = function() return nil end
  end)

  -- Break-back: without the pull's exception, the pull's hit waits behind the dance and the step out goes alone.
  it("a round that carries a swarm pull's hit goes through the hold", function()
    reset({ n = 1, ripple = 1 })
    expect(round():find("dance harrying", 1, true) ~= nil).toBeTrue()
    ataxia.mnemosyne.swarm = { pullHitPending = function() return true end }
    clock = clock + 0.3
    expect(round():find("blade flick", 1, true) ~= nil).toBeTrue()
    ataxia.mnemosyne.swarm = nil
  end)
end)

describe("Songstep: what is danced now", function()
  -- 13:44:53 of the record: `+def hawkstep` under blackout, no `-def harrying`; the defence list held both until 14:42.
  -- Break-back: reading `ataxia.defences.harrying` says "already dancing harrying" and never buys it back.
  it("the last dance that landed is the dance, whatever the defence list still holds", function()
    reset({ n = 3, ripple = 15, dance = "harrying" })
    defAdd("hawkstep")
    ataxia.defences.harrying, ataxia.defences.hawkstep = true, true    -- the game's list, both
    expect(ataxiaBasher_bardDanceNow()).toBe("hawkstep")
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
  end)

  -- A death removes about 20 defences in ONE Remove. Break-back: reading only the first name keeps the dance.
  it("a Remove of many names drops the dance; a whole list with no dance clears it", function()
    reset({ n = 1, ripple = 1, dance = "harrying" })
    gmcp.Char.Defences = { Remove = { "deathsight", "levitation", "harrying", "speed" } }
    for _, fn in ipairs(handlers["gmcp.Char.Defences.Remove"] or {}) do fn("gmcp.Char.Defences.Remove") end
    expect(ataxiaBasher_bardDanceNow()).toBeNil()
    reset({ n = 1, ripple = 1, dance = "hawkstep" })
    gmcp.Char.Defences = { List = { { name = "deathsight" }, { name = "levitation" } } }
    for _, fn in ipairs(handlers["gmcp.Char.Defences.List"] or {}) do fn("gmcp.Char.Defences.List") end
    expect(ataxiaBasher_bardDanceNow()).toBeNil()
    reset({ n = 1, ripple = 1, dance = "hawkstep" })
    gmcp.Char.Defences = { List = { { name = "harrying" }, { name = "hawkstep" } } }   -- the stale list of 13:44
    for _, fn in ipairs(handlers["gmcp.Char.Defences.List"] or {}) do fn("gmcp.Char.Defences.List") end
    expect(ataxiaBasher_bardDanceNow()).toBe("hawkstep")
  end)

  it("the fire line lands the dance (trigger 043, the record's line)", function()
    reset({ n = 1, ripple = 1 })
    expect(ataxiaBasher_bardDance(";")).toBe("dance harrying;")
    ataxiaTemp.bardDancePending = { name = "hawkstep", at = clock }
    expect(fire(TRG .. "highlighting/043_Dance_-_Hawkstep.lua",
      "Spiral steps bleed into a perfect staccato as for the briefest moment you move in a harrying hawkstep.")).toBeTrue()
    expect(ataxiaBasher_bardDanceNow()).toBe("hawkstep")
    expect(ataxiaBasher_bardDanceWaiting()).toBeNil()
  end)

  it("a Health lost line of the record feeds the measured rate (trigger 351)", function()
    reset({ n = 1, ripple = 1, dance = "hawkstep" })
    expect(fire(TRG .. "351_Health_Lost_By_Type.lua", "Health lost: 445 (physical cutting).")).toBeTrue()
    local h = ataxiaTemp.bardHits[#ataxiaTemp.bardHits]
    expect(h.amount).toBe(445)
    expect(h.f).toBe(0.75)                                             -- taken in Hawkstep
  end)

  it("nothing without the boon, at a shielded denizen, or at a player", function()
    reset({ n = 2 }); mnemSongstep = false
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(ataxiaBasher_bardWantDance()).toBeNil()
    reset({ n = 2 }); ataxiaBasher.shielded = true
    expect(ataxiaBasher_bardDance(";")).toBe("")
    reset({ n = 2 }); target = "someplayer"
    expect(ataxiaBasher_bardDance(";")).toBe("")
  end)
end)

-- The Bard record of 2026-12-16 (D:/LEVI-Data/.wades/raw/2026-12-16_122823_Bard.log.gz and its decision log): WADE STILL at
-- 13:16:59, WADE LEAVE at 13:17:01, SURVEY "the Prime Material Plane"; at 13:17:28 in Tasur'ke the basher sent
-- `dance hawkstep` for "the ripple-25 floor" (decision 2564) and `blade flick 78823 paean` for "the Warmarch boon" (2565).
describe("the tower's boons stay in the tower (the Bard record of 2026-12-16)", function()
  local PAUSE = TRG .. "mnemosyne/016_Run_Pause.lua"
  local ELSEWHERE = TRG .. "352_Mnemosyne_Survey_Elsewhere.lua"
  local function loadParsers()
    local M = ataxia.mnemosyne
    M._auto, M._quiet = function() return false end, function() return true end
    M.echo, M.decho = function() end, function() end
    local okP, errP = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua")
    if not okP then error(errP, 0) end
  end

  -- Break-back: without the clear in basher/001 ataxiaBasher_mnemLeft the round in Tasur'ke flicks "on the paean refrain".
  it("WADE STILL keeps them; the way out clears them; a round in Tasur'ke sends no dance and no tower flick", function()
    reset({ n = 2, ripple = 26, dance = "hawkstep" })
    bardWarmarch = true
    loadParsers()
    expect(fire(PAUSE, "You whisper to the Mnemosyne and beseech that it grow still for a time.")).toBeTrue() -- 13:16:59.511
    expect(ataxia.mnemosyne.run.paused).toBeTrue()
    expect(mnemSongstep).toBeTrue()                    -- still in the tower: the still clears nothing
    expect(ataxiaBasher.inMnemosyne).toBeTrue()
    -- 13:17:01.121 "The Mnemosyne relinquishes memory's grip upon you.": a real room, and our SURVEY names a real place
    gmcp.Room.Info.area, gmcp.Room.Info.num = "the Daoric Plains", 27129
    ataxiaBasher_mnemLeftMaybe()
    -- trigger_lib cannot read 352's lazy `(.+?)`; the capture is the record's own ("Left Mnemosyne (SURVEY: the Prime
    -- Material Plane)", decision log 13:17:01.176), so the trigger runs with Mudlet's matches.
    line, matches = "You are in the Prime Material Plane.", { "You are in the Prime Material Plane.", "the Prime Material Plane" }
    local okE, errE = pcall(dofile, ELSEWHERE)
    line, matches = nil, nil
    if not okE then error(errE, 0) end
    expect(ataxiaBasher.inMnemosyne).toBeFalse()
    expect(mnemSongstep).toBeFalse()
    expect(bardWarmarch).toBeFalse()
    expect(ataxiaTemp.mnemBoonsRelatched).toBeNil()   -- the next wade line, ripple or sweep asks `boon claimed` again
    -- 13:17:28.829: two denizens in Tasur'ke, the target a stout harbourmaster (#78823); the climb's ripple is still 26
    gmcp.Room.Info.area, gmcp.Room.Info.num = "the village of Tasur'ke", 28627
    target = 78823
    ataxia.denizensHere = { [78823] = "a stout harbourmaster", [78824] = "a stout harbourmaster" }
    gmcp.IRE.Target.Info = { id = "78823", hpperc = "100%" }
    local out = round()
    expect(out:find("dance", 1, true)).toBeNil()
    expect(out:find("paean", 1, true)).toBeNil()
    expect(out:find("blade flick 78823", 1, true) ~= nil).toBeTrue()
    expect(said("skip dance: no Songstep boon") ~= nil).toBeTrue()
    expect(said("the Warmarch boon")).toBeNil()
    gmcp.Room.Info.area = ""
  end)

  -- The review of 2026-12-16. A leave that is only a guess (three silent SURVEY windows, e.g. under a stun) is no way out:
  -- the flags and the armour stay. A confirmed one (SURVEY names a real place) clears them, puts the paragon back, sends
  -- `fury off`, and puts the Berserker's Edge rage floor back even when the flag was lost (a restart: the floor is saved).
  local function towerWithBoons()
    reset({ n = 1, ripple = 20 })
    loadParsers()
    mnemSongstep, mnemBorrowedPower, mnemBerserkersEdge, infFuryOfAges = true, true, false, true
    ataxiaTemp.infFuryOn = true
    local calls = { armour = {}, edge = 0 }
    ataxia.armour = { borrowedPower = function(on) calls.armour[#calls.armour + 1] = on end }
    local realRevert = ataxiaBasher_berserkersEdgeRevert
    ataxiaBasher_berserkersEdgeRevert = function() calls.edge = calls.edge + 1 end
    return calls, function() ataxiaBasher_berserkersEdgeRevert = realRevert; ataxia.armour = nil end
  end

  -- Break-back: clear on every reason of ataxiaBasher_mnemLeft, and this pries the paragon out mid-fight.
  it("three silent SURVEYs clear no boon and touch no armour", function()
    local calls, undo = towerWithBoons()
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    undo()
    expect(ataxiaBasher.inMnemosyne).toBeFalse()       -- no-flee goes, as before: that half is not this fix
    expect(mnemSongstep).toBeTrue()
    expect(mnemBorrowedPower).toBeTrue()
    expect(#calls.armour).toBe(0)
    expect(mock.was_sent("fury off")).toBeFalse()
  end)

  -- Break-back: `fury off` only in onRunEnd, or the Berserker's Edge revert only when its flag is up.
  it("a confirmed leave clears them, puts the paragon and the rage floor back, and turns OUR FURY off", function()
    local calls, undo = towerWithBoons()
    -- our boon path raises FURY (basher/002 ataxiaBasher_infFury), and the game confirms it
    ataxiaTemp.infFuryOn, ataxiaTemp.infFuryAt = nil, nil
    gmcp.Char.Vitals = { ep = 30000, maxep = 40000 }
    expect(ataxiaBasher_infFury(";")).toBe("fury on;")
    expect(fire(TRG .. "highlighting/055_Fury_Raised.lua", "Your eyes rage with fury.")).toBeTrue()
    gmcp.Char.Vitals = {}
    ataxiaBasher_mnemLeftMaybe()
    line, matches = "You are in the Prime Material Plane.", { "You are in the Prime Material Plane.", "the Prime Material Plane" }
    local okE, errE = pcall(dofile, ELSEWHERE)
    line, matches = nil, nil
    undo()
    if not okE then error(errE, 0) end
    expect(mnemSongstep).toBeFalse()
    expect(mnemBorrowedPower).toBeFalse()
    expect(calls.armour[1]).toBe(false)
    expect(calls.edge >= 1).toBeTrue()
    expect(mock.was_sent("fury off")).toBeTrue()
    expect(ataxiaTemp.infFuryOn).toBeNil()
  end)

  -- Issue #180: only a SURE leave takes back the resume that no ripple has proved yet.
  it("a confirmed leave takes the unproved resume back; a guessed one does not", function()
    reset({ n = 1, ripple = 20 })
    loadParsers()
    local n = 0
    ataxia.mnemosyne._resumeOff = function() n = n + 1 end
    ataxiaBasher_mnemLeft("no SURVEY reply")
    local guessed = n
    ataxiaBasher_mnemLeft("SURVEY: Ashtan")
    ataxia.mnemosyne._resumeOff = nil
    expect(guessed).toBe(0)
    expect(n).toBe(1)
  end)

  -- The review of b92dd919 (2026-12-16): three silent SURVEY windows also come INSIDE, under a stun (ripple 41,
  -- kb/raw/live/survey_silence_death_2026-12-03.txt:77, a death 45 s later). A guessed leave keeps every boon on, asks SURVEY
  -- again every 15 s, and the answer settles it. Break-back: the gate reads inMnemosyne (the paean goes), or no re-ask.
  it("a false leave inside keeps the boons on; SURVEY is asked again; the tower's answer restores the normal state", function()
    reset({ n = 2, ripple = 26 })
    bardWarmarch = true
    loadParsers()
    local rows, realDecision = {}, ataxia_decision
    ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. " | " .. tostring(action) .. " " .. tostring(why) end
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    local guessed = ataxiaBasher.inMnemosyne
    local armed = ataxiaTemp.mnemReaskTimer            -- the 15 s re-ask is set
    local boonOn = ataxiaBasher_towerBoon(mnemSongstep)
    local out = round()
    mock.sent_commands = {}
    ataxiaBasher_mnemReask()                          -- the 15 s timer
    local asked = mock.was_sent("survey")
    ataxia_decision = realDecision
    expect(guessed).toBeFalse()                       -- no-flee goes, as before
    expect(armed ~= nil).toBeTrue()
    expect(boonOn).toBeTrue()
    expect(out:find("dance hawkstep", 1, true) ~= nil).toBeTrue()   -- Songstep and the ripple-25 floor still hold
    expect(asked).toBeTrue()
    expect(table.concat(rows, " | "):find("SURVEY asked again (1 of 20), the boons stay on", 1, true) ~= nil).toBeTrue()
    expect(fire(TRG .. "351_Mnemosyne_Survey.lua", "You are in wading the Mnemosyne.")).toBeTrue()
    expect(ataxiaBasher.inMnemosyne).toBeTrue()
    expect(ataxiaTemp.mnemLeaveGuess).toBeNil()
    expect(ataxiaTemp.mnemReaskTimer).toBeNil()
    expect(mnemSongstep).toBeTrue()
  end)

  -- A real exit that was silent: the re-ask's answer names the place, and then the boons and OUR FURY go. Break-back: a
  -- settle that does not run clearTowerFlags, or a gate that ignores the confirmed outside.
  -- The review of b803be25 (2026-12-16): "You are in perfect health." is our DIAGNOSE answer (the Runewarden records of
  -- 2026-12-15, 10:24:32 and 11:27:47), and the basher sends DIAGNOSE in the tower. During a guessed leave it must confirm
  -- nothing. Two fixes: trigger 352 matches only the SURVEY shape ("You are in the Prime Material Plane.", the 12 answers of
  -- the decision logs), and each re-ask's window closes after 2 s. Break-back: the old pattern, or a window that stays open.
  it("a DIAGNOSE answer during a guessed leave keeps the boons; only the SURVEY shape matches 352", function()
    local pats = TL.patterns(ELSEWHERE)
    expect(TL.anyMatches(pats, "You are in perfect health.")).toBeFalse()
    expect(TL.anyMatches(pats, "You are in wading the Mnemosyne.")).toBeFalse()   -- trigger 351's line
    expect(TL.anyMatches(pats, "You are in the Prime Material Plane.")).toBeTrue()
    expect(TL.anyMatches(pats, "You are in Nirvana.")).toBeTrue()            -- HELP 12.15.1 names planes without "the"
    reset({ n = 1, ripple = 20 })
    loadParsers()
    local timers, realTimer = {}, tempTimer
    tempTimer = function(s, fn) timers[#timers + 1] = { s = s, fn = fn }; return #timers end
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    ataxiaBasher_mnemReask()
    local window
    for _, tm in ipairs(timers) do if tm.s == 2 then window = tm end end
    ataxiaBasher_mnemLeftFor("perfect health")         -- what the old lazy pattern captured from the DIAGNOSE line
    local keptAtOnce = mnemSongstep
    if window then window.fn() end
    local pendingAfter = ataxiaTemp.mnemSurveyPending
    tempTimer = realTimer
    expect(keptAtOnce).toBeTrue()
    expect(ataxiaTemp.mnemOutside).toBeNil()
    expect(window ~= nil).toBeTrue()
    expect(pendingAfter).toBeNil()
  end)

  -- The loop waits while we are dead or the link is down (one row per reason), asks with the basher off (a guessed leave turns
  -- the explorer's basher off), and gives up after 20 tries with one line; the boons stay. The reviews of b803be25 and
  -- 0b9b3b5f. Break-back: a re-ask with no wait, a halt that ends the loop, a basher-off halt, or no cap.
  it("the re-ask waits while dead, asks with the basher off, and gives up after 20 tries with one line", function()
    reset({ n = 1, ripple = 20 })
    loadParsers()
    local rows, realDecision, said, realEcho = {}, ataxia_decision, {}, leviEcho
    ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. " | " .. tostring(action) .. " " .. tostring(why) end
    leviEcho = function(tag, text) said[#said + 1] = tostring(text) end
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    mock.sent_commands = {}
    ataxia.vitals.hp = 0
    ataxiaBasher_mnemReask()
    ataxiaBasher_mnemReask()
    local deadSent = mock.was_sent("survey")
    local deadArmed = ataxiaTemp.mnemReaskTimer ~= nil
    local deadRows = select(2, table.concat(rows, " | "):gsub("we are dead", ""))
    ataxia.vitals.hp = 8000
    ataxiaBasher.enabled = false
    ataxiaBasher_mnemReask()
    local offSent = mock.was_sent("survey")
    ataxiaBasher.enabled = true
    mock.sent_commands = {}
    ataxiaTemp.mnemReaskTries = 20
    ataxiaBasher_mnemReask()
    local cappedSent = mock.was_sent("survey")
    local armedAfterCap = ataxiaTemp.mnemReaskTimer
    ataxia_decision, leviEcho = realDecision, realEcho
    expect(deadSent).toBeFalse()
    expect(deadArmed).toBeTrue()
    expect(deadRows).toBe(1)
    expect(offSent).toBeTrue()
    expect(cappedSent).toBeFalse()
    expect(armedAfterCap).toBeNil()
    expect(table.concat(rows, " | "):find("we are dead", 1, true) ~= nil).toBeTrue()
    expect(table.concat(said, " | "):find("The tower state is unknown", 1, true) ~= nil).toBeTrue()
    expect(mnemSongstep).toBeTrue()
  end)

  -- The re-ask's answer window lives through the re-arm of the next tick, with the mock's real tempTimer and killTimer (the
  -- review of 0b9b3b5f: the re-arm killed the window it had just made, so the window never closed). Break-back: an arm that
  -- also kills the window.
  it("the 2 s answer window survives the re-arm and closes the pending ask", function()
    reset({ n = 1, ripple = 20 })
    loadParsers()
    local live, nextId, realTimer, realKill = {}, 0, tempTimer, killTimer   -- this file stubs tempTimer: a real one here
    tempTimer = function(_, fn) nextId = nextId + 1; live[nextId] = fn; return nextId end
    killTimer = function(id) live[id] = nil end
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    ataxiaBasher_mnemReask()
    local window = ataxiaTemp.mnemReaskWindow
    local alive = window ~= nil and live[window] ~= nil
    local pendingBefore = ataxiaTemp.mnemSurveyPending
    if alive then live[window]() end
    local armed = ataxiaTemp.mnemReaskTimer ~= nil and live[ataxiaTemp.mnemReaskTimer] ~= nil
    ataxiaBasher_mnemReaskStop()
    tempTimer, killTimer = realTimer, realKill
    expect(alive).toBeTrue()
    expect(pendingBefore).toBeTrue()
    expect(ataxiaTemp.mnemSurveyPending).toBeNil()
    expect(armed).toBeTrue()
  end)

  -- A reload of the package kills the old re-ask timer and arms a new one while the guess stands. Break-back: no kill at load.
  it("a reload kills the re-ask timer and arms one again while the guess stands", function()
    reset({ n = 1, ripple = 20 })
    ataxiaTemp.mnemLeaveGuess, ataxiaTemp.mnemReaskTimer = clock, 99
    local killed, realKill, armed, realTimer = {}, killTimer, 0, tempTimer
    killTimer = function(id) killed[#killed + 1] = id end
    tempTimer = function() armed = armed + 1; return 100 + armed end
    local saved = {}
    for k, v in pairs(_G) do saved[k] = v end
    local okR, errR = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua")
    for k in pairs(_G) do if saved[k] == nil then _G[k] = nil end end
    for k, v in pairs(saved) do _G[k] = v end              -- the reload put the real functions over this file's stubs
    killTimer, tempTimer = realKill, realTimer
    if not okR then error(errR, 0) end
    expect(table.concat(killed, ",")).toBe("99")
    expect(ataxiaTemp.mnemReaskTimer ~= nil and ataxiaTemp.mnemReaskTimer ~= 99).toBeTrue()
  end)

  it("a real silent exit: the next SURVEY names the place, then the boons and our FURY go, and the round sends no paean", function()
    local calls, undo = towerWithBoons()
    bardWarmarch = true
    ataxiaTemp.infFuryOn, ataxiaTemp.infFuryAt = nil, nil
    gmcp.Char.Vitals = { ep = 30000, maxep = 40000 }
    expect(ataxiaBasher_infFury(";")).toBe("fury on;")
    expect(fire(TRG .. "highlighting/055_Fury_Raised.lua", "Your eyes rage with fury.")).toBeTrue()
    gmcp.Char.Vitals = {}
    ataxiaBasher_mnemLeftMaybe()
    for _ = 1, 3 do ataxiaBasher_mnemLeftConfirm() end
    local furyAtGuess = mock.was_sent("fury off")
    ataxiaBasher_mnemReask()
    line, matches = "You are in the Prime Material Plane.", { "You are in the Prime Material Plane.", "the Prime Material Plane" }
    local okE, errE = pcall(dofile, ELSEWHERE)
    line, matches = nil, nil
    undo()
    if not okE then error(errE, 0) end
    expect(furyAtGuess).toBeFalse()
    expect(ataxiaTemp.mnemOutside).toBeTrue()
    expect(ataxiaTemp.mnemReaskTimer).toBeNil()
    expect(mnemSongstep).toBeFalse()
    expect(bardWarmarch).toBeFalse()
    expect(calls.armour[1]).toBe(false)
    expect(mock.was_sent("fury off")).toBeTrue()
    gmcp.Room.Info.area, gmcp.Room.Info.num = "the village of Tasur'ke", 28627
    target = 78823
    ataxia.denizensHere = { [78823] = "a stout harbourmaster", [78824] = "a stout harbourmaster" }
    gmcp.IRE.Target.Info = { id = "78823", hpperc = "100%" }
    local out = round()
    gmcp.Room.Info.area = ""
    expect(out:find("dance", 1, true)).toBeNil()
    expect(out:find("paean", 1, true)).toBeNil()
  end)

  -- AB #558: FURY turned off and on in one Achaean day costs 500 willpower each time. A FURY the player raised is his, and
  -- the run start turns nothing off. Break-back: send `fury off` whenever ataxiaTemp.infFuryOn is set.
  it("a FURY the player raised stays up on the way out", function()
    local _, undo = towerWithBoons()
    ataxiaTemp.infFuryOn = nil
    expect(fire(TRG .. "highlighting/055_Fury_Raised.lua", "Your eyes rage with fury.")).toBeTrue()  -- no send of ours before it
    ataxiaBasher_mnemLeftMaybe()
    line, matches = "You are in the Prime Material Plane.", { "You are in the Prime Material Plane.", "the Prime Material Plane" }
    local okE, errE = pcall(dofile, ELSEWHERE)
    line, matches = nil, nil
    undo()
    if not okE then error(errE, 0) end
    expect(mnemSongstep).toBeFalse()
    expect(mock.was_sent("fury off")).toBeFalse()
  end)

  it("the run start turns no FURY off, ours or not", function()
    local _, undo = towerWithBoons()
    ataxiaTemp.infFuryOurs = true
    ataxia.mnemosyne.clearTowerFlags("the run start")
    undo()
    expect(mnemSongstep).toBeFalse()
    expect(mock.was_sent("fury off")).toBeFalse()
    expect(ataxiaTemp.infFuryOn).toBeTrue()
  end)

  -- Break-back: the bare pcall at the way out; a failed clear said nothing.
  it("a clear that fails says why", function()
    reset({ n = 1, ripple = 20 })
    loadParsers()
    local said, realEcho = {}, leviEcho
    leviEcho = function(tag, text) said[#said + 1] = tostring(tag) .. " " .. tostring(text) end
    ataxia.mnemosyne.clearTowerFlags = function() error("boom") end
    ataxiaBasher_mnemLeft("SURVEY: the Prime Material Plane")
    leviEcho = realEcho
    expect(table.concat(said, " | "):find("boom", 1, true) ~= nil).toBeTrue()
  end)

  -- Break-back: drop the gate in 057_Songstep.lua and a BOONS row in a town arms the dance.
  it("outside the tower a BOONS row arms nothing, and the decision log says why", function()
    reset({ n = 1, ripple = 20 })
    mnemSongstep = false
    ataxiaBasher.inMnemosyne = false
    local rows, realDecision = {}, ataxia_decision
    ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. " | " .. tostring(action) .. " " .. tostring(why) end
    fire(TRG .. "mnemosyne/057_Songstep.lua", "Songstep                       1      legendary")
    local outside = mnemSongstep
    ataxiaBasher.inMnemosyne = true
    fire(TRG .. "mnemosyne/057_Songstep.lua", "Songstep                       1      legendary")
    ataxia_decision = realDecision
    expect(outside).toBeFalse()
    expect(mnemSongstep).toBeTrue()
    expect(table.concat(rows, " | "):find("boon latch | skip Songstep: ", 1, true) ~= nil).toBeTrue()
  end)

  -- Every BOONS-row trigger that raises a boon flag asks the one check first. Break-back: remove it from any one of them.
  it("every boon-row trigger asks ataxiaBasher_boonRowHere before it arms a flag", function()
    local h = assert(io.popen('find src_new/triggers -path "*mnemosyne*" -name "*.lua" 2>/dev/null'
      .. ' || dir /b /s src_new\\triggers\\*.lua 2>nul'))
    local bad, rows = {}, 0
    for p in h:lines() do
      p = p:gsub("\r$", ""):gsub("\\", "/")
      local f = p:find("mnemosyne", 1, true) and io.open(p, "r")
      if f then
        local t = f:read("*a"); f:close()
        local rowPat = t:match("%- pattern: %^([^\n]-)\\s%+\\d%+\\s%+\\w%+")
        local flagLine = t:match("\n((%l+%u[%w_]*) = true)")
        if rowPat and flagLine then
          rows = rows + 1
          local gate = t:find("if ataxiaBasher_boonRowHere and not ataxiaBasher_boonRowHere(", 1, true)
          local at = t:find("\n" .. flagLine, 1, true)
          if not gate or gate > at then bad[#bad + 1] = p:match("[^/]+$") end
        end
      end
    end
    h:close()
    expect(rows >= 40).toBeTrue()
    expect(table.concat(bad, ", ")).toBe("")
  end)

  -- The one list: every boon flag that a Mnemosyne trigger or the BOON CLAIM alias raises is in M.TOWER_FLAGS or
  -- M.BOON_FLAGS, or it is an affix (M.affixesOver). Break-back: take `mnemSongstep` out of M.TOWER_FLAGS.
  it("every flag a boon line raises is on the one list that the way out clears", function()
    reset({ n = 1 })
    loadParsers()
    local M = ataxia.mnemosyne
    local known = { mnemBorrowedPower = true, mnemBerserkersEdge = true }
    for _, f in ipairs(M.TOWER_FLAGS) do known[f] = true end
    for _, f in pairs(M.BOON_FLAGS) do known[f] = true end
    for _, f in ipairs({ "mnemHaemophiliac", "mnemLastWord", "mnemBravado", "mnemRimewrought", "mnemFamine", "mnemDeluge" }) do
      known[f] = true                                 -- the affixes: M.affixesOver, read in the tower only (basher/001)
    end
    local h = assert(io.popen('find src_new/triggers src_new/aliases -path "*mnemosyne*" -name "*.lua" 2>/dev/null'
      .. ' || dir /b /s src_new\\triggers\\*.lua src_new\\aliases\\*.lua 2>nul'))
    local missing, files, raised = {}, 0, 0
    for p in h:lines() do
      p = p:gsub("\r$", ""):gsub("\\", "/")
      local f = p:find("mnemosyne", 1, true) and io.open(p, "r")
      if f then
        files = files + 1
        for l in f:lines() do
          local name = l:match("^%s*([%a_][%w_]*)%s*=%s*true%s*$") or l:match("^%s*([%a_][%w_]*)%s*=%s*true%s*%-%-")
          if name and (name:find("^mnem%u") or name:find("^bard%u") or name:find("^bm%u") or name:find("^magi%u")
              or name:find("^psion%u") or name:find("^dragon%u") or name:find("^dw%u") or name:find("^inf%u")) then
            raised = raised + 1
            if not known[name] then missing[#missing + 1] = name .. " (" .. p:match("src_new/.*$") .. ")" end
          end
        end
        f:close()
      end
    end
    h:close()
    expect(files > 100).toBeTrue()                    -- the scan read the triggers, not an empty list
    expect(raised > 30).toBeTrue()
    expect(table.concat(missing, ", ")).toBe("")
  end)

  -- Break-back: with `s.ripple` read from `M.run.ripple` in any room, a flag left up gives the floor in a town.
  -- Once we are SURE we are outside (misc_scripts/005), a flag still up does nothing, and the log says why.
  it("the ripple-25 floor holds only in the tower, even with the flag still up", function()
    reset({ n = 2, ripple = 26, dance = "harrying" })
    ataxiaBasher.inMnemosyne = false
    ataxiaTemp.mnemOutside = true
    expect(ataxiaBasher_bardDance(";")).toBe("")
    expect(said("ripple-25 floor")).toBeNil()
    expect(said("skip dance: outside the tower") ~= nil).toBeTrue()
    expect(ataxiaBasher_bardDanceSituation().ripple).toBe(0)
  end)

  -- `.claude/classes/bard.md`, "Songstep: which dance", rule 3: Wavedance on a resister wherever the floor does not hold,
  -- at ripple 25+ too. Break-back: `s.resists and ripple < floorRipple` hands this denizen Harrying.
  it("Wavedance on a resisting denizen from ripple 25 too, where the floor does not hold", function()
    local s = { dance = "harrying", ripple = 27, n = 1, tgt = 100, hp = 100, resists = true, swingType = "cutting" }
    expect((ataxiaBasher_bardDancePick(s))).toBe("wavedance")
    s.n = 2                                           -- the floor holds: Hawkstep
    expect((ataxiaBasher_bardDancePick(s))).toBe("hawkstep")
    s.n, s.worstOne = 1, 45                           -- a big blow: the floor holds
    expect((ataxiaBasher_bardDancePick(s))).toBe("hawkstep")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
