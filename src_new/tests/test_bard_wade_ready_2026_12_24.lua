-- test_bard_wade_ready_2026_12_24.lua -- the readiness check of a Bard before a wade: the faults it found, each through the real files.
--
-- REAL code: ataxia/003, basher/001, 002 and 022, can(x)/003, mnemosyne/009, misc_scripts/005 and 031, genrunning/004, and the bodies of the
-- triggers 350, 824, 825, performance_tracking/002 and /006 and highlighting/062. It drives the prompt as the package does (the swarm's vitals, then
-- the basher's driver) and reads what was sent. Report: docs/reviews/rca-bard-song-and-avatar-2026-12-24.md. Every global is put back at the end.
ataxia_isMaintainer = function() return true end
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
local clock = 50000
getEpoch = function() return clock end
local sent, timers = {}, {}
function ataxiaEcho() end
cecho = function() end
function get_Battlerage() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
send = function(c) sent[#sent + 1] = tostring(c) end
tempTimer = function(d, fn) timers[#timers + 1] = { at = clock + (tonumber(d) or 0), fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end end
enableTimer, disableTimer = function() end, function() end
ataxia_decision = function() end
function affed(what)
  local v = ataxia.afflictions[tostring(what):lower()]
  return type(v) == "number" and v > 0 or v ~= nil and v ~= false and type(v) ~= "number"
end
ataxiaBasher_isMounted = function() return false end
battleRage_Timers = {}
gmcp = { Room = { Info = { area = "", num = 7200, details = { "indoors" } } },
         Char = { Status = { class = "Bard" }, Vitals = { hp = 8000, maxhp = 20000, bal = "1", eq = "1" }, Defences = {} },
         IRE = { Target = { Info = {} } } }
ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
           vitals = { hpp = 50, hp = 10000, maxhp = 20000, mp = 10000, maxmp = 10000, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {}, bardStuff = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, ownDenizens = {}, fleeThresholdPct = 25, shieldThresholdPct = 40 }
ataxiaTemp, ataxiaTables, target = {}, {}, 101
bashStats = {}
local cfg = { swarm = { enabled = true, threshold = 3 } }
local MAP = { current = 200, rooms = {},
  OFFSETS = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 } },
  OPPOSITE = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up" } }
local LONG, SHORT = { n = "north", s = "south", e = "east", w = "west", u = "up", d = "down" }, {}
for s, l in pairs(LONG) do SHORT[l] = s end
function MAP.normDir(d) return LONG[d] or (SHORT[d] and d) or nil end
function MAP.shortDir(d) return SHORT[d] or d end
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
ataxia.mnemosyne = { map = MAP, run = { ripple = 20 }, explore = { on = true, fromRoom = 100, fromDir = "n" },
  _navRefusal = function() return nil end, _cfg = function() return cfg end, _roomHasDenizens = function() return count() > 0 end,
  _denizenCount = count, _scheduleTick = function() end, _tacticalArm = function() end, _disarmMove = function() end,
  _exploreEcho = function() end, echo = function() end, runHasAffix = function() return false end }
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
for _, f in ipairs({ "misc_scripts/005_Tower_Boons", "ataxia/003_Queueing_Related", "basher/001_Bashing_Functions", "basher/002_Class_Bashing",
  "basher/022_Attack_DPS", "can(x)/003_Lock_breakers", "mnemosyne/009_Swarm_Tactics" }) do dofile(SCR .. f .. ".lua") end
trueDef = function(d) return tostring(d):lower() end
dofile(SCR .. "deffing/001_Defence_API.lua")
do
  local fh = assert(io.open(SCR .. "affliction_tracking_core/008_V3_Integration.lua", "r"))
  local src = fh:read("*a"); fh:close()
  assert((loadstring or load)(assert(src:match("(treeCurableAffsV3 = %b{})"))))()
end
dofile(SCR .. "misc_scripts/031_Traits.lua") -- the real send wrapper
dofile(SCR .. "genrunning/004_Autobashing_Functions.lua")
function ataxia_paused() return false end
local M = ataxia.mnemosyne
local S = M.swarm
function ataxiaBasher_assembleBattlerage() return "" end
ataxiaBasher_isDamageRateExtreme = function() return false end
ataxiaBasher_secondsToLive = function() return 6 end
ataxiaBasher_bashingFuncs = { Bard = "ataxiaBasher_bardBashing" }
leviHighlight = nil

local function setHp(p)
  ataxia.vitals.hpp, ataxia.vitals.hp, ataxia.vitals.maxhp = p, p * 200, 20000
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = p * 200, 20000
end
local function bal(b, e)
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = b and "1" or "0", e and "1" or "0"
  ataxia.vitals.bal, ataxia.vitals.eq = b, e
end
-- A new room with `n` denizens at `hp` percent; `exits` false: no way out.
local function world(n, hp, exits)
  clock = clock + 1000
  S.onRipple()
  sent, timers = {}, {}
  ataxiaTemp = { class = "Bard", denizenState = {} }
  attemptedLockBreak = nil
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
  ataxiaBasher_bardComposeT, ataxiaBasher_bardSongT = nil, nil
  for _, k in ipairs({ "_lastEmergencyAt", "_lastDisengageAt", "_hsSaid", "_lastPanicAt", "_dyingFastAt", "_leftAt", "_escapeStartedAt", "retreatSpentAt",
    "_retreat", "swarmRoom", "_hitRun", "recoverGround", "recoverTarget", "recoverStarted" }) do S[k] = nil end
  S.state = "idle"
  if S._stopMoveWatch then S._stopMoveWatch("fixture") end
  if S._clearHold then S._clearHold() end
  cfg.swarm = { enabled = true, threshold = 3 }
  S.wallRaised, S.pulls, S.entrySnap = {}, {}, {}
  MAP.current = 200
  MAP.rooms = exits == false and { [200] = { visited = true, exits = {} } }
    or { [100] = { visited = true, exits = { north = 200 } }, [200] = { visited = true, exits = { south = 100 } } }
  M.explore.on, M.explore.fromRoom, M.explore.fromDir = true, exits ~= false and 100 or nil, exits ~= false and "n" or nil
  M.run.ripple = 20
  ataxiaBasher.enabled, ataxiaBasher.shielded, ataxiaBasher.inMnemosyne = true, false, true
  ataxiaBasher.wandReflection, ataxiaBasher.lastStand = nil, nil
  ataxia.afflictions, ataxia.defences, ataxia.denizensHere = {}, {}, {}
  ataxia.bardStuff = { bashPunctuate = false, footworkFlourish = false }
  mnemSongstep, mnemDeadlyFlourish, bardWarmarch, mnemShadowTempo, mnemRollHide = false, false, false, false, false
  mnemLycClaws, mnemLycFury, mnemLycFangs = false, false, false
  bardtempo, bardtempostance, target = nil, nil, 101
  gmcp.IRE.Target.Info = { id = "101", hpperc = "100%" }
  for i = 1, n do ataxia.denizensHere[tostring(100 + i)] = "a Dyissan " .. i end
  bal(true, true)
  setHp(hp)
end
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function trigger(path) -- the body of a trigger file
  local fh = assert(io.open(TR .. path, "r")); local s = fh:read("*a"); fh:close()
  return assert((loadstring or load)((s:gsub("^%-%-%[%[mudlet.-%]%]%-%-", ""))))
end
local function has(what) for _, c in ipairs(sent) do if c:find(what, 1, true) then return true end end return false end
local function prompt()
  found_target = true; ataxiaBasher_atk, ataxiaBasher_atkTimer = false, nil
  ataxiaBasher.paused, ataxiaBasher_skipRoom = nil, nil
  sent = {}
  S.onVitals()
  return ataxiaBasher_tryAttack()
end

describe("a song in flight mutes no emergency (HIGH)", function()
  it("control: at 90% the attack waits for the song, and goes when the 3 s are over", function()
    world(1, 90)
    ataxiaBasher_bardCompose()
    expect(has("queue addclearfull free lvsong")).toBeTrue()
    clock = clock + 0.3; prompt()
    expect(has("blade flick")).toBeFalse()
    ataxiaBasher_bardComposeFree(); ataxiaTemp.bardSongOwed = nil
    clock = clock + 3; prompt()
    expect(has("blade flick 101 nomos")).toBeTrue()
  end)

  it("at 20% with no way out the shield goes 0.3 s after the compose", function()
    world(2, 80, false)
    ataxiaBasher_bardCompose()
    setHp(20); clock = clock + 0.3; prompt()
    expect(has("touch shield")).toBeTrue()
  end)

  it("at 8% the wand of reflection is pointed", function()
    world(2, 80, false)
    ataxiaBasher.wandReflection, ataxiaBasher.lastStand = true, false
    ataxiaBasher_bardCompose()
    setHp(8); clock = clock + 0.3; prompt()
    expect(has("point wand at me")).toBeTrue()
  end)

  -- The last stand's own line can be above 50% (the review of 2026-12-24): there the hold must end too, and no new song may start.
  it("50% is the line where nothing else is higher, and no song starts under a line", function()
    for hp, holds in pairs({ [50] = false, [51] = true }) do
      world(1, 90)
      ataxiaBasher_bardCompose()
      setHp(hp)
      expect(ataxiaBasher_bardComposeHolds()).toBe(holds)
      world(1, hp)
      ataxiaBasher_bardCompose()
      expect(has("lvsong")).toBe(holds)
      expect(ataxiaTemp.bardSongOwed ~= nil).toBeTrue()
    end
  end)

  local function stand(setup, hp, raw)
    world(2, 90, false)
    setup()
    ataxiaBasher_bardCompose()
    local held = ataxiaTemp.bardComposeHold
    setHp(hp)
    if raw then ataxia.vitals.hp, ataxia.vitals.maxhp = raw[1], raw[2]; gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = raw[1], raw[2] end
    clock = clock + 0.3; prompt()
    local shield = has("touch shield")
    ataxiaBasher_bardComposeFree()
    ataxiaTemp.lastStandAt, ataxiaTemp.lastStandSentAt, ataxiaTemp.shieldQueuedAt = nil, nil, nil -- only the health speaks
    clock, sent = clock + 10, {}
    ataxiaBasher_bardSongTry()
    local again = has("lvsong")
    mnemNemuritoaure = nil
    return held, shield, again
  end
  it("the last stand's shield goes at its own line: 55% with Echo of Nemuritoaure, a saved escapeAt, a high panicHp", function()
    for _, c in ipairs({ { function() mnemNemuritoaure = true end, 53 }, { function() cfg.swarm.escapeAt = 60 end, 54 },
        { function() cfg.swarm.panicHp = 4500 end, 56, { 4480, 8000 } } }) do
      local held, shield, again = stand(c[1], c[2], c[3])
      expect(held).toBeTrue()
      expect(shield).toBeTrue()
      expect(again).toBeFalse()
    end
  end)

  it("control: above that line the hold stays", function()
    local held, shield, again = stand(function() mnemNemuritoaure = true end, 70)
    expect(held).toBeTrue()
    expect(shield).toBeFalse()
    expect(again).toBeTrue()
  end)

  it("outside the tower a saved flee or shield line above 50% and the damage alarm end it, and the last stand's line does not", function()
    local function holds(set)
      world(1, 90)
      ataxiaBasher.inMnemosyne = false
      ataxiaBasher_bardCompose()
      setHp(58)
      local flee, shield = ataxiaBasher.fleeThresholdPct, ataxiaBasher.shieldThresholdPct
      set()
      local r = ataxiaBasher_bardComposeHolds()
      ataxiaBasher.fleeThresholdPct, ataxiaBasher.shieldThresholdPct = flee, shield
      return r
    end
    expect(holds(function() end)).toBeTrue()
    expect(holds(function() cfg.swarm.panicHp = 12000 end)).toBeTrue() -- a stand is for the areas that we never flee from
    expect(holds(function() ataxiaBasher.fleeThresholdPct = 60 end)).toBeFalse()
    local can = ataxiaBasher_canShield
    ataxiaBasher_canShield = function() return true end
    expect(holds(function() ataxiaBasher.shieldThresholdPct = 60 end)).toBeFalse()
    ataxiaBasher_canShield = can
    local alarm = ataxiaBasher_isDamageRateExtreme
    expect(holds(function() ataxiaBasher_isDamageRateExtreme = function() return true end end)).toBeFalse()
    ataxiaBasher_isDamageRateExtreme = alarm
  end)

  it("the decision log says why the hold ended, with no round open", function()
    world(1, 90)
    ataxiaBasher_bardCompose()
    setHp(40)
    local rows, why, decision = {}, ataxiaWhy, ataxia_decision
    ataxiaWhy = setmetatable({ on = function() return true end }, { __index = function() return function() end end })
    ataxia_decision = function(sys, action, reason) rows[#rows + 1] = sys .. "|" .. action .. "|" .. reason end
    ataxiaBasher_bardComposeHolds()
    ataxiaTemp.bardSongQueuedAt = clock -- the hold is over, the song still waits
    ataxiaBasher_bardComposeHolds()
    ataxiaWhy, ataxia_decision = why, decision
    expect(rows[1]).toBe("basher.BardSong|hold ended|our health is 40%")
    expect(rows[2]).toBe("basher.BardSong|song dropped|our health is 40%")
    expect(#rows).toBe(2)
  end)

  it("a shield clears a song that still waits in the queue, once", function()
    local can = ataxiaBasher_canShield
    ataxiaBasher_canShield = function() return true end -- no denizen here is on the target list
    world(1, 90, false)
    bal(false, true)
    ataxiaBasher_bardCompose()
    expect(has("queue addclearfull free lvsong")).toBeTrue()
    setHp(38); clock = clock + 0.3; prompt()
    local first = {}
    for i, c in ipairs(sent) do first[c] = i end
    expect(first["queue addclear freestand touch shield"] ~= nil).toBeTrue()
    expect((first["clearqueue free"] or 99) < first["queue addclear freestand touch shield"]).toBeTrue()
    ataxiaTemp.shieldQueuedAt = nil
    clock = clock + 0.5; prompt()
    expect(has("touch shield")).toBeTrue()
    expect(has("clearqueue")).toBeFalse()
    world(1, 38, false) -- control: with no song there is nothing to clear
    prompt()
    expect(has("touch shield")).toBeTrue()
    expect(has("clearqueue")).toBeFalse()
    ataxiaBasher_canShield = can
  end)
end)

-- The third review (2026-12-24): a bind lets no round and no shield go, so nothing took the song out of `free`. `free` runs at the cure
-- (kb/mechanics/balance-and-queueing.md, 2026-12-18), so its 2.12 s of equilibrium came before the shield.
describe("a queued song leaves the queue when danger comes, whether a round goes or not (MEDIUM)", function()
  local function queued(n, hp, exits)
    world(n, hp, exits)
    bal(false, true) -- our swing is still off balance: the song waits in `free`
    ataxiaBasher_bardCompose()
    expect(has("queue addclearfull free lvsong")).toBeTrue()
  end
  local function after(sec) clock = clock + sec; prompt() end

  it("under each bind, once", function()
    for _, aff in ipairs({ "paralysis", "aeon", "peace", "stun", "webbed", "entangled", "transfixation", "impaled", "sleep" }) do
      queued(2, 80, false)
      ataxia.afflictions[aff] = true
      after(0.3)
      expect(has("clearqueue free")).toBeFalse() -- control: healthy, the song may run at the cure
      setHp(20); after(0.3)
      expect(has("clearqueue free")).toBeTrue()
      expect(ataxiaTemp.bardSongOwed ~= nil).toBeTrue()
      after(0.3)
      expect(has("clearqueue free")).toBeFalse()
    end
  end)

  it("also after the 3 s of the hold, and after a stun of 5.5 s", function()
    queued(2, 80, false)
    ataxia.afflictions.stun = true
    ataxiaTemp.bardComposeHold = nil -- its timer ran
    after(5.5)
    expect(has("clearqueue free")).toBeFalse()
    setHp(20); after(0.1)
    expect(has("clearqueue free")).toBeTrue()
  end)

  it("a step out that waits in the same queue is never deleted", function()
    for _, line in ipairs({ "queue addclear free lvmove", "wield left shield;blade flick 101 nomos;queue addclear free lvmove",
        "queue add free lvmove", "queue insert free 1 lvmove", "cq all", "queue addclearfull freestand stand" }) do
      queued(2, 80, false)
      send(line)
      setHp(20); after(0.3)
      expect(has("clearqueue free")).toBeFalse()
    end
    -- control: these leave the song where it is
    for _, line in ipairs({ "queue add free lvbash", "queue addclear freestand touch shield", "queue prepend eqbal stand" }) do
      queued(2, 80, false)
      send(line)
      setHp(20); after(0.3)
      expect(has("clearqueue free")).toBeTrue()
    end
  end)

  it("a DIAGNOSE behind the song goes with it, and the rounds do not wait for its answer", function()
    queued(2, 80, false)
    ataxia.afflictions.webbed = true
    ataxiaTemp.bardComposeHold = nil -- its timer ran: until then the DIAGNOSE waits for the song
    send("queue add free diagnose") -- ataxia/004 confirmedUnknownAff
    ataxiaBasher_diagnoseSent()
    setHp(20); after(0.3)
    expect(has("clearqueue free")).toBeTrue()
    expect(ataxiaTemp.diagWaitUntil).toBeNil()
  end)

  it("an escape ends the hold and takes the song out at good health too", function()
    for _, escape in ipairs({ function() S._dyingFastAt = clock end, function() ataxiaTemp.escapeMode = true end, function() end }) do
      queued(2, 80, false)
      ataxia.afflictions.webbed = true
      escape()
      local owns = ataxia_escapeOwnsEq()
      sent = {}
      expect(ataxiaBasher_bardComposeHolds()).toBe(not owns)
      expect(has("clearqueue free")).toBe(owns)
    end
    expect(ataxia_escapeOwnsEq()).toBeFalse() -- control: the last of the three has no escape
  end)

  it("nothing is cleared for a song that ran: the game refused it, it plays, or half a minute is over", function()
    for _, gone in ipairs({ trigger("performance_tracking/008_Song_Refused.lua"), trigger("performance_tracking/007_Song_Started.lua"),
        function() clock = clock + 31 end }) do
      queued(2, 80, false)
      gone()
      setHp(20); after(0.3)
      expect(has("clearqueue free")).toBeFalse()
    end
  end)

  it("a shield that no danger asked for takes it out too, in lava also", function()
    for _, lava in ipairs({ false, true }) do
      queued(2, 80, false)
      M.roomLava = function() return lava end
      sent = {}
      ataxiaBasher_queueShield(lava)
      expect(sent[1]).toBe("clearqueue free")
      expect(has("cq all")).toBeFalse()
      expect(has("queue addclear freestand touch shield")).toBeTrue()
      M.roomLava = nil
    end
  end)

  it("nothing goes while LEVI is paused", function()
    queued(2, 80, false)
    local paused = ataxia_paused
    ataxia_paused = function() return true end
    ataxia.afflictions.paralysis = true
    setHp(20); after(0.3)
    local went = has("clearqueue free")
    ataxia_paused = paused
    expect(went).toBeFalse()
  end)
end)

describe("a song needs no danger that is not there (MEDIUM)", function()
  local function small(n, exits) -- 2900 of 2900 health, under the panic floor of 3000
    world(n, 100, exits)
    ataxia.vitals.hp, ataxia.vitals.maxhp, gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = 2900, 2900, 2900, 2900
    ataxiaBasher_bardCompose()
    return has("lvsong")
  end
  it("a Bard whose full health is under the panic floor sings in a clear room, and beside a denizen when there is a way out", function()
    expect(small(0, true)).toBeTrue()
    expect(small(0, false)).toBeTrue()
    expect(small(1, true)).toBeTrue()
    expect(small(1, false)).toBeFalse() -- a last stand starts here
  end)

  it("a stand that is on keeps the song back", function()
    world(1, 65, false)
    ataxiaTemp.lastStandAt = clock
    ataxia.defences.shield = true
    ataxiaBasher_bardCompose()
    expect(has("lvsong")).toBeFalse()
    ataxiaTemp.lastStandAt = nil
    ataxiaBasher_bardSongTry()
    expect(has("lvsong")).toBeTrue()
  end)

  it("the shield's line counts only when a shield can go", function()
    local can, line = ataxiaBasher_canShield, ataxiaBasher.shieldThresholdPct
    local function holds(may, up)
      world(1, 90)
      ataxiaBasher_bardCompose()
      setHp(58)
      ataxiaBasher.shieldThresholdPct = 60
      ataxiaBasher_canShield = function() return may end
      ataxia.defences.shield = up
      local r = ataxiaBasher_bardComposeHolds()
      ataxiaBasher_canShield, ataxiaBasher.shieldThresholdPct = can, line
      return r
    end
    expect(holds(true, nil)).toBeFalse()
    expect(holds(false, nil)).toBeTrue()
    expect(holds(true, true)).toBeTrue()
  end)

  it("an old flee line in health points counts before the first round made a percentage of it", function()
    world(1, 90)
    ataxiaBasher_bardCompose()
    setHp(58)
    ataxiaBasher.fleeThresholdPct, ataxiaBasher.fleeThreshold = nil, 12000 -- 60% of 20000
    local r = ataxiaBasher_bardComposeHolds()
    ataxiaBasher.fleeThresholdPct, ataxiaBasher.fleeThreshold = 25, nil
    expect(r).toBeFalse()
  end)
end)

describe("the 15 minute timer of the song", function()
  local run = "../../../../timers/levi_ataxia/for_levi/levi_062424/my_timers/004_Bard_Performance.lua"
  it("sings only while the basher is on: the song clears every queue and takes the shield off", function()
    world(0, 100)
    ataxiaBasher.enabled = false
    trigger(run)()
    expect(#sent).toBe(0)
    expect(ataxiaTemp.bardSongOwed).toBeNil()
    ataxiaBasher.enabled = true
    trigger(run)()
    expect(has("lvsong")).toBeTrue()
  end)
end)

describe("the song asks who owns the queue (HIGH)", function()
  it("a step out that waits for balance is not cleared by the line that a performance ends", function()
    world(2, 25)
    bal(false, true)
    prompt()
    expect(has("queue addclear free lvmove")).toBeTrue()
    expect(S._moveWatch ~= nil).toBeTrue()
    setHp(80) -- a sip came in: only the question who owns the queue holds the song now
    clock, sent = clock + 0.4, {}
    trigger("performance_tracking/002_Performance_Ended.lua")()
    expect(#sent).toBe(0)
    expect(ataxiaTemp.bardSongOwed ~= nil).toBeTrue() -- and the song is owed for later
  end)

  it("a compose that nothing answered goes again", function()
    world(1, 100)
    ataxiaBasher_bardCompose()
    local n = 0
    for _ = 1, 24 do
      clock = clock + 0.5
      for _, t in ipairs(timers) do if not t.dead and not t.ran and t.at <= clock then t.ran = true; t.fn() end end
      prompt()
    end
    for _, t in pairs(timers) do t.dead = true end
    n = ataxiaTemp.bardSongOwed and ataxiaTemp.bardSongOwed.tries or 0
    expect(n >= 2).toBeTrue()
  end)
end)

describe("the Hunter's Avatar of a Bard (HIGH)", function()
  it("each round brings the rapier and the shield back: a song leaves the lyre in the hand", function()
    world(2, 90)
    mnemLycClaws = true
    prompt()
    expect(has("wield right rapier;wield left shield;claw 101")).toBeTrue()
    mnemLycFury = true
    clock = clock + 2; prompt()
    expect(has("wield right rapier;wield left shield;frenzy")).toBeTrue()
    expect((ataxiaBasher_armsFreeRound("Bard", ";"))).toBe("") -- with no arm free there is nothing to wield with
  end)

  it("Hawkstep goes under the claws from ripple 25 on, and the claws wait until it lands", function()
    world(2, 90)
    mnemLycClaws, mnemSongstep, M.run.ripple = true, true, 30
    prompt()
    expect(has("dance hawkstep")).toBeTrue()
    expect(has("claw")).toBeFalse()
    clock = clock + 0.5; prompt()
    expect(has("claw")).toBeFalse()
    ataxiaBasher_bardDanceLanded("hawkstep")
    clock = clock + 2; prompt()
    expect(has("claw 101")).toBeTrue()
    expect(has("dance")).toBeFalse()
  end)

  it("no other dance there: what Harrying does for a CLAW is not known", function()
    world(2, 90)
    mnemSongstep, M.run.ripple = true, 5
    prompt()
    expect(has("dance harrying")).toBeTrue() -- control: the blade's round dances
    world(2, 90)
    mnemLycClaws, mnemSongstep, M.run.ripple = true, true, 5
    prompt()
    expect(has("dance")).toBeFalse()
    expect(has("claw 101")).toBeTrue()
    expect(ataxiaTemp.bardDancePending).toBeNil()
  end)

  it("a tempo that froze at the back does not hold charm and trill", function()
    world(2, 90)
    mnemShadowTempo, bardtempo = true, "back"
    expect(ataxiaBasher_bardDoubledBack()).toBeTrue()
    mnemLycClaws = true
    expect(ataxiaBasher_bardDoubledBack()).toBeFalse()
    ataxiaBasher.shielded = true -- the blade's round breaks a denizen's shield
    expect(ataxiaBasher_bardDoubledBack()).toBeTrue()
  end)
end)

describe("the hit of a pull is a swing", function()
  it("a dance that is due waits, and the way back in repeats a hit that does harm", function()
    world(4, 95)
    mnemSongstep = true
    S.onTick()
    sent, found_target = {}, true
    ataxiaBasher_attack()
    expect(has("blade flick 101 nomos")).toBeTrue()
    expect(has("queue addclear free lvmove")).toBeTrue()
    expect(S._hitRun.hit).toBe("wield right rapier;wield left shield;blade flick 101 nomos")
    MAP.current, S.funnelRoom, S.state = 100, 100, "funnel"
    clock = clock + 4
    expect(S._hitRunEntry():find("blade flick 101 nomos", 1, true) ~= nil).toBeTrue()
  end)

  it("a denizen's shield in a pull: one punctuate that goes past it", function()
    world(4, 95)
    bardWarmarch = true
    S.onTick()
    ataxiaBasher.shielded = true
    sent, found_target = {}, true
    ataxiaBasher_attack()
    expect(has("wield right rapier;wield left shield;blade punctuate 101 nomos;queue addclear free lvmove")).toBeTrue()
    expect(has("flick")).toBeFalse()
  end)
end)

-- The block of 2026-12-17 09:45:25.302 to .330 (death log, OURS), the names changed: the paean strikes first, then the flick, each with its venom.
describe("what the client measures of a swing", function()
  local attack, dealt, balance = trigger("824_Attack_Line.lua"), trigger("350_Damage_Dealt.lua"), trigger("curing_bals/014_Recovery_Used.lua")
  local function game(text)
    line = text
    local amount, kind = text:match("^Damage dealt: (%d+) %(([^)]+)%)%.$")
    local sec = text:match("^Balance used: ([%d.]+)s%.$")
    if amount then matches = { text, amount, kind }; dealt()
    elseif sec then matches = { text, "Balance", sec }; balance()
    else attack() end
  end
  local FLICK = "You flick out with the point of a Soulpiercer, song blessed steel singing a keening note towards an acolyte of Life."
  local PAEAN = "Your paean slams into an acolyte of Life with all the weight of history's greatest triumphs."
  local PUNCT = "Your blade's song punctuates every jab as your movements become a flurry of blows aimed at an acolyte of Life."
  local FLOURISH = "You weave a Soulpiercer through the air in a dazzling display, the music of your bladesong sweeping forth to wash over an acolyte"

  it("trigger 824 has a pattern for each of the lines, and no other line of a weave", function()
    local head = assert(io.open(TR .. "824_Attack_Line.lua")):read("*a"):match("^%-%-%[%[mudlet(.-)%]%]%-%-")
    local function hits(text)
      for pat, kind in head:gmatch("%- pattern: ([^\n]+)\n%s+type: (%d)") do
        pat = pat:gsub("%s+$", "")
        if kind == "2" and text:sub(1, #pat) == pat or kind == "1" and text:find(pat) then return true end
      end
      return false
    end
    for _, text in ipairs({ FLICK, PAEAN, PUNCT, FLOURISH }) do expect(hits(text)).toBeTrue() end
    expect(hits("You weave a layer of protective magic about your open elemental channels.")).toBeFalse()
  end)

  it("the paean's damage belongs to the swing behind it; each swing of the Bard has its name", function()
    world(1, 100)
    ataxiaAttackDps.reset()
    for _, l in ipairs({ PAEAN, "Damage dealt: 564 (psychic).", "Damage dealt: 7 (poison).", FLICK, "Damage dealt: 2276 (psychic).",
      "Damage dealt: 67 (poison).", "Balance used: 2.0s.", PUNCT, "Damage dealt: 2070 (physical cutting).", "Balance used: 1.8s.",
      FLOURISH, "Damage dealt: 1009 (physical cutting).", "Damage dealt: 12 (poison).", "Balance used: 1.9s.",
      PAEAN, "Damage dealt: 900 (psychic).", "Balance used: 2.0s." }) do game(l) end
    local by = {}
    for _, r in ipairs(ataxiaAttackDps.rows()) do by[r[1]] = r[2] end
    expect(by.flick).toBe(2914 / 2)
    expect(by.punctuate).toBe(2070 / 1.8)
    expect(by.flourish).toBe(1021 / 1.9)
    expect(by.Bard).toBe(450) -- the paean killed: no line of a swing came
    ataxiaAttackDps.reset()
  end)

  it("the bonus from the back is measured from the blade's own hit: a true 20% is 20%", function()
    world(1, 100)
    ataxiaAttackDps.reset()
    ataxia_isClass = function(c) return c == "bard" end
    for i = 1, 100 do
      bardtempo = i % 4 == 0 and "back" or "side"
      clock = clock + 2
      for _, l in ipairs({ PAEAN, "Damage dealt: 564 (psychic).", FLICK, "Damage dealt: " .. (bardtempo == "back" and 1200 or 1000) .. " (psychic).",
        "Damage dealt: 45 (physical cutting).", "Balance used: 2.0s.", "Damage dealt: 49 (psychic)." }) do game(l) end
    end
    local m = ataxia.bardStuff.backBonus
    expect(m.n).toBe(25)
    expect(math.abs(m.sum / m.n - 0.2) < 1e-6).toBeTrue()
    bardtempostance = "vivace"
    ataxia.bardStuff.footworkFlourish = true
    expect(ataxiaBasher_bardFootworkFlourishPays()).toBeFalse() -- a flourish costs a balance and pays from 56% on
    ataxiaAttackDps.reset()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then describe("test_bard_wade_ready_2026_12_24", function() it("loads", function() error(err) end) end) end
