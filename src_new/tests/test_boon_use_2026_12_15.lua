--- test_boon_use_2026_12_15.lua -- the automatic use of a boon (mnemosyne/024), Robust Restoration first.
---
--- The maintainer, 2026-12-15: "I want all boons that we know about to be incorporated into our system to be used automatically when
--- they should be used. For example here Robust Restoration isn't set up."
---
--- The REAL code runs: mnemosyne/024 (the registry), basher/001 (the round, the rider gate, the danger level's wait), mnemosyne/009 (the
--- escape's question and the waits), mnemosyne/008 (the clear room before the step). The run line and the cost line go through the REAL
--- triggers (clean-up/001, curing_bals/014). All files share ONE Lua state: each global is restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local CAST = "queue add eq restore"
local ROUND = "queue addclearfull freestand restore"
-- CAPTURED shapes: "[System]: Running queued eq command: ..." (kb/raw/live/shield-touch-prone_2026-11-24.txt) and
-- "Equilibrium used: 0.78s." (kb/raw/live/bloodshield_eq_2026-12-01.txt). RESTORE's own lines were never captured.
local RAN = "[System]: Running queued eq command: RESTORE"
local COST = "Equilibrium used: 2.55s."

local clock = 50000
getEpoch = function() return clock end
local timers, sent, rows, echoes = {}, {}, {}, {}
tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end return true end
send = function(c) sent[#sent + 1] = tostring(c) end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
leviEcho = function(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. tostring(why) end
ataxia_paused = function() return false end
ataxia_eqSeconds = function(b) return b * 0.85 end
local curable = 0
ataxia_randomCurableCount = function() return curable end
get_Battlerage = function() end
haveDef = function() return false end
queue_Scan = function() end
ataxiaWades, ataxiaWhy, ataxia_healthHidden, ataxia_effHp, ataxia_effHpp = nil, nil, nil, nil, nil
ataxia_attackQueueRan, ataxia_attackQueueCleared, ataxiaBasher_bashRan, ataxiaBasher_bashRound, ataxiaBasher_bashCycle = nil, nil, nil, nil, nil
ataxia_loadCureRound, ataxiaBasher_mnemLdeck, ataxia_noteRecovery, ataxia_deathRoomHold = nil, nil, nil, nil
battleRage_Timers = {}
target, secondTarget = 501, nil -- no resistance recon beside the round
gmcp = { Room = { Info = { area = "", num = 7200, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden", level = "100 " }, Vitals = { bal = "1", eq = "1", hp = 1, maxhp = 1 }, Defences = {} },
         IRE = { Target = { Info = { hpperc = "90%", id = "501" } } } }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher, ataxiaTemp, ataxiaTables = { battlerage = {} }, {}, {} -- battlerage: get_Battlerage fills it in the game
ataxiaBoonUse = nil

local MAP = { current = 200, rooms = {}, OFFSETS = {}, OPPOSITE = {} }
MAP.normDir = function(d) return d end
MAP.shortDir = function(d) return d end
local function count() local n = 0 for _ in pairs(ataxia.denizensHere) do n = n + 1 end return n end
local cfg = { swarm = { enabled = true, threshold = 3 } }
local held, info = {}, {}
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 5 }, explore = { on = true },
  _navRefusal = function() return nil end, _cfg = function() return cfg end,
  _roomHasDenizens = function() return count() > 0 end, _denizenCount = count,
  _scheduleTick = function() end, _tacticalArm = function() end, _disarmMove = function() end,
  _exploreEcho = function() end, echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end, _heldBoons = function() return held end,
  boonInfo = function(n) return info[n] end,
}
local function load(path)
  local ok, err = pcall(dofile, path)
  if not ok then error("failed to load " .. path .. ": " .. tostring(err), 0) end
end
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "self_limb_tracking/002_Track_The_Damage.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
load(SCR .. "mnemosyne/024_Boon_Use.lua")
ataxiaBasher_bashingFuncs = setmetatable({}, { __index = function() return "tAttackUse" end })
tAttackUse = function() return "bash 501" end
local M, U = ataxia.mnemosyne, ataxiaBoonUse
local S = M.swarm
local rate = 0
-- A second rule that spends the equilibrium in a wait, for the tests of what two rules share (Mind Palace was it until 2026-12-24).
testWard = false
U.RULES["Test Ward"] = {
  boon = "Test Ward", flag = "testWard", command = "raise ward", eq = 4.50, mana = 250, reserve = 45, perLimb = 0, blocks = {},
  due = function(_, kind)
    if kind == "round" then return false, "not in a fight", true end
    return true, "the ward is down"
  end,
}
ataxiaBasher_incomingRate = function() return rate, 5 end

local function body(file)
  local fh = assert(io.open(file, "r")); local src = fh:read("*a"); fh:close()
  return assert((loadstring or load)(assert(src:match("%]%]%-%-\r?\n(.*)$"), "no header: " .. file), file))
end
-- Deliver one line through the real trigger file, with the captures of its (regex) pattern.
local function deliver(file, l, caps)
  line = l
  local hit = TL.anyMatches(TL.patterns(file), l)
  if hit then matches = { l, unpack(caps or {}) }; body(file)() end
  line, matches = nil, nil
  return hit
end
local function ran(l) return deliver(LEV .. "clean-up/001_Queue_Scanning.lua", l or RAN, { (l or RAN):match("command: (.+)$") }) end
local function costLine() return deliver(LEV .. "curing_bals/014_Recovery_Used.lua", COST, { "Equilibrium", "2.55" }) end
local function pass(s)
  local till = clock + s
  while true do
    local nextT
    for _, t in ipairs(timers) do if t.f and t.at <= till and (not nextT or t.at < nextT.at) then nextT = t end end
    if not nextT then break end
    clock = math.max(clock, nextT.at)
    local f = nextT.f; nextT.f = nil; f()
  end
  clock = till
end
local function row(part)
  for _, r in ipairs(rows) do if r:find(part, 1, true) then return r end end
end
local function setHp(p)
  ataxia.vitals.hpp, ataxia.vitals.hp, ataxia.vitals.maxhp = p, p * 130, 13000
end

local function world(hp)
  clock = clock + 1000
  timers, sent, rows, echoes = {}, {}, {}, {}
  ataxiaTemp = {}
  mnemRobustRestoration, curable, rate, held, info = true, 0, 0, {}, {}
  ataxiaBasher_groundRuneFree = nil -- the ground runes have a test of their own
  testWard, mnemHomebound, mnemSeclusion, ataxiaTemp.raidoRipple, ataxiaTemp.hermitRipple = false, false, false, nil, nil
  ataxia_healthHidden, bashStats = nil, nil -- a test that set them and failed must not leak into the next
  ataxia.settings = { separator = ";" }
  ataxia.afflictions, ataxia.defences, ataxia.denizensHere = {}, {}, {}
  ataxia.vitals.mp, ataxia.vitals.maxmp = 7000, 7788
  setHp(hp)
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  gmcp.IRE.Target.Info.hpperc = "90%"
  ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.paused = true, true, nil
  ataxiaBasher.manual = true -- the explorer's way: the swarm is on
  ataxiaBasher.targetList, ataxiaBasher.fleeThresholdPct, ataxiaBasher.shieldThresholdPct = {}, 25, 40
  M.run.ripple, M.explore.on, MAP.current = 5, true, 200
  S.state, S.recoverStarted, S.recoverGround, S.flying, S._retreat = "idle", nil, nil, nil, nil
  S._leftAt, S._lastDyingAt = nil, nil
  ataxia_escapeOwnsEq = ataxia_escapeOwnsEq
end
local realOwns = ataxia_escapeOwnsEq
local function owns(v) ataxia_escapeOwnsEq = v and function() return true, "a tumble is in flight", "tumble" end or realOwns end

describe("Robust Restoration in a wait: the equilibrium idles", function()
  it("at 80% it sends RESTORE once, as one entry of the eq queue, and says why", function()
    world(80)
    expect(U.wait("in the ground recovery")).toBe(true)
    expect(#sent).toBe(1)
    expect(sent[1]).toBe(CAST)
    expect(row("boon use|restore|Robust Restoration: in the ground recovery: health 80%") ~= nil).toBe(true)
    expect(U.wait("in the ground recovery")).toBe(false) -- no second one before the answer
    expect(#sent).toBe(1)
  end)

  it("the funnel's wait asks it through the swarm's own tick (review, Grok: the first form called the helper itself)", function()
    world(80)
    S.state, S.funnelRoom, S.funnelAt = "funnel", MAP.current, clock
    S.onTick()
    expect(table.concat(sent, "|"):find(CAST, 1, true) ~= nil).toBe(true)
    S.state, S.funnelRoom, S.funnelAt = "idle", nil, nil
  end)

  it("not while a bloodboil waits for GMCP: the Hot Springs heal goes first (review, Grok)", function()
    world(80)
    local keep = ataxiaBasher_magiBloodboilPending
    ataxiaBasher_magiBloodboilPending = function() return true end
    expect(U.wait("x")).toBe(false)
    expect(row("a bloodboil was just sent") ~= nil).toBe(true)
    ataxiaBasher_magiBloodboilPending = keep
  end)

  it("without the boon, outside the tower, or switched off: nothing", function()
    world(50); mnemRobustRestoration = false
    expect(U.wait("x")).toBe(false)
    world(50); ataxiaBasher.inMnemosyne = false
    expect(U.wait("x")).toBe(false)
    expect(#rows).toBe(0)
    world(50); ataxia.settings.boonUse = false
    expect(U.wait("x")).toBe(false)
    expect(row("is off") ~= nil).toBe(true)
    expect(#sent).toBe(0)
  end)

  it("the registry itself refuses a boon that we do not hold", function()
    world(50); mnemRobustRestoration = false
    local ok, why, quiet = U.ready("Robust Restoration", "wait")
    expect(ok).toBe(false); expect(why).toBe("the boon is not held"); expect(quiet).toBe(true)
    expect((U.ready("No Such Boon", "wait"))).toBe(false)
  end)

  it("not on the tick that ends the recovery: healed, the DIAGNOSE and the landing go first (review, Gemini)", function()
    world(60)
    S._recoverHere("test"); sent = {}
    S.recoverTarget = 50 -- healed at 60%
    S.onTick()
    expect(table.concat(sent, "|"):find("restore", 1, true)).toBeNil()
    S.state = "idle"
  end)

  it("the recovery's own ticks ask it: the explorer's (S.onTick), and the one by hand", function()
    world(60)
    S._recoverHere("test"); sent = {}
    S.onTick()
    expect(table.concat(sent, "|"):find(CAST, 1, true) ~= nil).toBe(true)
    world(60); M.explore.on = false
    S.state, S.recoverGround, S.recoverStarted = "recovering", true, clock
    S._handRecoverTick()
    expect(table.concat(sent, "|"):find(CAST, 1, true) ~= nil).toBe(true)
    S.state = "idle"
  end)

  it("healed, with nothing to cure: no, and the reason is one row", function()
    world(95)
    U.wait("x"); U.wait("x")
    expect(#sent).toBe(0)
    expect(#rows).toBe(1)
    expect(rows[1]:find("not worth it", 1, true) ~= nil).toBe(true)
  end)

  it("healed with two afflictions: yes; with one, only when the recovery has waited 6 s for it", function()
    world(95); curable = 2
    expect(U.wait("x")).toBe(true)
    world(95); curable = 1
    S.state, S.recoverStarted = "recovering", clock - 3
    expect(U.wait("x")).toBe(false)
    S.recoverStarted = clock - 7
    expect(U.wait("x")).toBe(true)
  end)

  it("afflictions that the last one did not take are no reason for another (an incurable one)", function()
    world(95); curable = 2
    expect(U.wait("x")).toBe(true); ran(); costLine(); pass(11)
    expect(U.wait("x")).toBe(false)
    expect(row("the last one took none") ~= nil).toBe(true)
    setHp(80)
    expect(U.wait("x")).toBe(true)  -- the heal alone is a reason
    world(95); curable = 3
    U.wait("x"); ran(); costLine(); curable = 2; pass(10)
    expect(U.wait("x")).toBe(true)  -- it took one: go on
  end)

  it("10 s between two uses in a wait, so the equilibrium stays up most of a recovery (tier 1 review)", function()
    world(60)
    expect(U.wait("x")).toBe(true); ran(); costLine(); pass(3)
    expect(U.wait("x")).toBe(false)
    expect(row("one landed 3 s ago: 10 s between two") ~= nil).toBe(true)
    pass(7)
    expect(U.wait("x")).toBe(true)
  end)

  it("with our health hidden: after a hit, but not again within 10 s (review, Gemini)", function()
    local keep = ataxia_healthHidden
    local function hidden() return "recklessness" end
    world(100); bashStats = { lastDamageAt = clock - 5 }; ataxia_healthHidden = hidden
    expect(U.wait("x")).toBe(true); ran(); costLine(); pass(3)
    expect(U.wait("x")).toBe(false)
    expect(row("between two") ~= nil).toBe(true)
    clock = clock + 11; bashStats.lastDamageAt = clock - 1
    expect(U.wait("x")).toBe(true)
    world(100); bashStats = { lastDamageAt = clock - 40 }; ataxia_healthHidden = hidden
    expect(U.wait("x")).toBe(false)
    ataxia_healthHidden, bashStats = keep, nil
  end)

  it("a reason is one row for each site, also when two sites take turns (review, Gemini)", function()
    world(95)
    for _ = 1, 3 do U.wait("in the funnel"); U.wait("in the recovery") end
    expect(#rows).toBe(2)
  end)

  it("the mana floor is the server curing's 45%, and each broken limb adds the base cost (tier 1 review)", function()
    world(60); ataxia.vitals.maxmp = 10000; ataxia.vitals.mp = 4550
    expect(U.wait("x")).toBe(false)               -- 4550 < 100 + 4500
    expect(row("the reserve of 45%") ~= nil).toBe(true)
    ataxia.vitals.mp = 4650
    expect(U.wait("x")).toBe(true)
    world(60); ataxia.vitals.maxmp = 10000; ataxia.vitals.mp = 4650; ataxia.afflictions.brokenleftleg = true
    expect(U.wait("x")).toBe(false)               -- 4650 < 200 + 4500
  end)

  it("v4.7.849: where a corrupted priest can come the reserve is the raised line of the curing, 56%", function()
    local has = M.runHasAffix
    load(SCR .. "mnemosyne/032_Priest_Mana.lua")
    world(60); ataxia.vitals.maxmp = 10000; ataxia.vitals.mp = 5600
    expect(U.wait("x")).toBe(true)                -- no such affix: 45% as before
    M.runHasAffix = function(a) return a == "Heretical" end
    world(60); ataxia.vitals.maxmp = 10000; ataxia.vitals.mp = 5600
    expect(U.wait("x")).toBe(false)               -- 5600 < 100 + 5600
    expect(row("the reserve of 56%") ~= nil).toBe(true)
    world(60); ataxia.vitals.maxmp = 10000; ataxia.vitals.mp = 5750
    expect(U.wait("x")).toBe(true)
    -- The affixes of this ripple not known yet: as the line that stands in the game.
    local may, up = M.priest.may, ataxia.priestFloor
    M.priest.may = function() return nil end
    for _, c in ipairs({ { 56, false }, { false, true } }) do
      world(60); ataxia.vitals.maxmp, ataxia.vitals.mp, ataxia.priestFloor = 10000, 5600, c[1] or nil
      expect(U.wait("x")).toBe(c[2])
    end
    M.priest.may, ataxia.priestFloor = may, up
    M.runHasAffix, M.priest = has, nil
  end)

  it("not while the basher holds for a phial lock, a dissect or the Magi kite (tier 1 review)", function()
    for _, k in ipairs({ "phialHold", "dissectHold", "magiKiteHold" }) do
      world(60); ataxiaTemp[k] = true
      expect(U.wait("x")).toBe(false)
    end
    expect(#sent).toBe(0)
  end)

  it("not in the hover above the swarm's room: a compromised hover's escape needs the equilibrium (tier 1 review)", function()
    world(60)
    S._recoverHere("test"); sent = {}
    S.recoverGround, S.flying, S.flightConfirmed = nil, true, true
    S.onTick()
    expect(table.concat(sent, "|"):find("restore", 1, true)).toBeNil()
    S.state, S.flying, S.flightConfirmed = "idle", nil, nil
  end)

  it("a broken limb counts as one to cure", function()
    world(95); curable = 1; ataxia.afflictions.brokenleftarm = true
    expect(U.wait("x")).toBe(true)
  end)

  it("never paralysed, entangled, short of mana, off balance or equilibrium, or while an escape waits", function()
    for _, a in ipairs({ "paralysis", "entangled", "webbed", "aeon", "stun" }) do
      world(40); ataxia.afflictions[a] = true
      expect(U.wait("x")).toBe(false)
      expect(row(a) ~= nil).toBe(true)
    end
    world(40); ataxia.vitals.mp = 1600
    expect(U.wait("x")).toBe(false)
    expect(row("the reserve") ~= nil).toBe(true)
    world(40); gmcp.Char.Vitals.eq = "0"
    expect(U.wait("x")).toBe(false)
    world(40); gmcp.Char.Vitals.bal = "0"
    expect(U.wait("x")).toBe(false)
    world(40); owns(true)
    expect(U.wait("x")).toBe(false)
    expect(row("the escape owns the equilibrium") ~= nil).toBe(true)
    owns(false)
    expect(#sent).toBe(0)
  end)

  it("the real question of the escape: escape mode holds it", function()
    world(40); ataxiaTemp.escapeMode = true
    expect(U.wait("x")).toBe(false)
    expect(#sent).toBe(0)
  end)
end)

describe("Mind Palace: LEVI never casts CURSEWARD, our first attack ends it (2026-12-24)", function()
  it("held, with the curseward down: nothing goes, in a wait, before a step, in a clear room or in a fight", function()
    world(95); mnemRobustRestoration = false
    held["Mind Palace"], mnemMindPalace = true, true -- as the claim of the boon left it
    expect(U.beforeStep()).toBe(false) -- the sweep's next step does not wait for it
    expect(U.wait("x")).toBe(false)
    M.explore.on = false
    expect(U.roomClear()).toBe(false)
    expect(U.round()).toBeNil()
    expect(#sent).toBe(0)
    expect(#rows).toBe(0)
    mnemMindPalace = nil
    for _, rule in pairs(U.RULES) do expect(rule.command == "curseward").toBe(false) end
  end)
end)

describe("two rules that spend the equilibrium in a wait", function()
  it("one wait: the walk holds while either one's use is in flight (Gemini's review)", function()
    world(60); testWard = true -- RESTORE is due too
    expect(U.beforeStep()).toBe(true)
    expect(#sent).toBe(1)
    expect(U.beforeStep()).toBe(true) -- whichever rule pairs() asks first, the use in flight holds the walk
    expect(#sent).toBe(1)
  end)

  it("the cost line lands it; the mana floor holds it; never in a fight", function()
    world(95); mnemRobustRestoration, testWard = false, true
    expect(U.wait("x")).toBe(true)
    expect(sent[1]).toBe("queue add eq raise ward")
    ran("[System]: Running queued eq command: RAISE WARD"); costLine()
    expect(row("landed|Test Ward") ~= nil).toBe(true)
    world(95); mnemRobustRestoration, testWard = false, true; ataxia.vitals.maxmp, ataxia.vitals.mp = 10000, 4700
    expect(U.wait("x")).toBe(false) -- 4700 < 250 + 4500
    world(50); mnemRobustRestoration, testWard = false, true; rate = 100
    expect(U.round()).toBeNil()
  end)
end)

describe("Homebound: the ride home at the panic floor (stage 2, on by default: the maintainer, 2026-12-15)", function()
  local function arm()
    world(20); mnemRobustRestoration = false
    mnemHomebound, ataxiaTemp.raidoRipple = true, true
    ataxiaTemp.raidoRoom = 100
    S._panicHpHit = function() return true end
  end
  local realPanic = S._panicHpHit
  it("on by default; `off` and `sketch` send no ride home", function()
    arm()
    local def = S._maybeSeclusion(20)
    arm(); ataxia.settings.homeboundReturn = false
    local off = S._maybeSeclusion(20)
    arm(); ataxia.settings.homeboundReturn = "sketch"
    local sk = S._maybeSeclusion(20)
    S._panicHpHit = realPanic
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    S.state = "idle"; ataxiaTemp.swarmHold = nil
    expect(def).toBe(true)
    expect(off).toBe(false)
    expect(sk).toBe(false)
  end)
  it("on: one SAY RIDE HOME as one queued entry, once a ripple; not in the raido's room; not unable to speak", function()
    arm(); ataxia.settings.homeboundReturn = true
    expect(S._maybeSeclusion(20)).toBe(true)
    expect(table.concat(sent, "|"):find("say ride home", 1, true) ~= nil).toBe(true)
    expect(ataxiaTemp.raidoUsed).toBe(true)
    ataxiaTemp.seclusionSentAt = nil
    expect(S._maybeSeclusion(20)).toBe(false) -- once a ripple
    arm(); ataxia.settings.homeboundReturn = true; MAP.current = 100
    expect(S._maybeSeclusion(20)).toBe(false) -- "Not effective in the same location"
    arm(); ataxia.settings.homeboundReturn = true; ataxia.afflictions.laceratedthroat = true
    expect(S._maybeSeclusion(20)).toBe(false)
    -- the affliction database's names (tier 1 review of v4.7.696): slashedthroat, speechless and petrified stop a SAY too
    for _, k in ipairs({ "slashedthroat", "speechless", "petrified" }) do
      arm(); ataxia.settings.homeboundReturn = true; ataxia.afflictions[k] = true
      expect(S._maybeSeclusion(20)).toBe(false)
    end
    for _, k in ipairs(S.SPEECH_BLOCKS) do expect(k ~= "aphasia").toBe(true) end
    S._panicHpHit, MAP.current = realPanic, 200
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    S.state = "idle"; ataxiaTemp.swarmHold = nil
  end)
  it("the hermit goes first when both are armed, and a spent hermit leaves the raido (Kimi's and Gemini's review)", function()
    arm(); ataxia.settings.homeboundReturn, ataxia.settings.seclusionReturn = true, true; mnemSeclusion, ataxiaTemp.hermitRipple = true, true
    expect(S._maybeSeclusion(20)).toBe(true)
    expect(table.concat(sent, "|"):find("fling hermit at ground", 1, true) ~= nil).toBe(true)
    expect(table.concat(sent, "|"):find("say ride home", 1, true)).toBeNil()
    ataxiaTemp.seclusionSentAt = nil
    expect(S._maybeSeclusion(20)).toBe(true)
    expect(table.concat(sent, "|"):find("say ride home", 1, true) ~= nil).toBe(true)
    S._panicHpHit = realPanic
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    S.state = "idle"; ataxiaTemp.swarmHold = nil
  end)
end)

describe("the hermit: on by default, `off` and `sketch`, and a short wait (tier 1 review of v4.7.696)", function()
  local realPanic = S._panicHpHit
  local function arm()
    world(20); mnemRobustRestoration = false
    mnemSeclusion, ataxiaTemp.hermitRipple = true, true
    ataxiaTemp.seclusionRoom = 100
    S._panicHpHit = function() return true end
  end
  local function done()
    S._panicHpHit = realPanic
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    S.state = "idle"; ataxiaTemp.swarmHold = nil; ataxiaTemp.escapeMode = nil
  end
  it("no fling with `mnem use seclusion off`, and none with `sketch`", function()
    arm(); ataxia.settings.seclusionReturn = false
    local off = S._maybeSeclusion(20)
    arm(); ataxia.settings.seclusionReturn = "sketch"
    local sk = S._maybeSeclusion(20)
    done()
    expect(off).toBe(false)
    expect(sk).toBe(false)
    expect(table.concat(sent, "|"):find("fling hermit", 1, true)).toBeNil()
  end)
  it("on (the default): the fling holds the escape for one balance at most, then the hermit is spent", function()
    arm()
    local realD, said = S._decide, {}
    S._decide = function(a, m, r) said[#said + 1] = tostring(m); return realD(a, m, r) end
    expect(S._maybeSeclusion(20)).toBe(true)
    pass(2.5)
    local held = ataxiaTemp.seclusionSentAt -- the escape still waits ("a Seclusion fling is in flight", S._outLeave)
    pass(1)
    local gone = ataxiaTemp.seclusionSentAt
    S._decide = realD
    done()
    expect(held ~= nil).toBe(true)
    expect(gone).toBeNil() -- 3.5 s on, the wait is over (it was 8 s): the panic tumble may go
    expect(ataxiaTemp.seclusionUsed).toBe(true)
    expect(table.concat(said, "|"):find("never landed", 1, true) ~= nil).toBe(true)
  end)
end)

describe("a return that did not land gives the room back (re-review of v4.7.696)", function()
  local realPanic = S._panicHpHit
  local function arm(kind)
    world(20); mnemRobustRestoration = false
    if kind == "raido" then mnemHomebound, ataxiaTemp.raidoRipple, ataxiaTemp.raidoRoom = true, true, 100
    else mnemSeclusion, ataxiaTemp.hermitRipple, ataxiaTemp.seclusionRoom = true, true, 100 end
    S._panicHpHit = function() return true end
  end
  local function done()
    S._panicHpHit = realPanic
    if S._seclusionT then killTimer(S._seclusionT); S._seclusionT = nil end
    S._clearHold(); S.escapeOff(); S.state = "idle"
  end
  it("no landing and no tumble after: the hold and escape mode end with the wait, not 8 and 12 s later", function()
    for _, kind in ipairs({ "hermit", "raido" }) do
      arm(kind)
      expect(S._maybeSeclusion(20)).toBe(true)
      local held = ataxiaTemp.swarmHold and ataxiaTemp.escapeMode
      pass(3.5)
      local hold, esc = ataxiaTemp.swarmHold, ataxiaTemp.escapeMode
      done()
      expect(held).toBe(true)
      expect(hold).toBeNil() -- the attack round and the last stand's shield may go again
      expect(esc).toBeNil()
    end
  end)
  it("another escape that began meanwhile keeps its own hold and escape mode", function()
    arm("hermit")
    expect(S._maybeSeclusion(20)).toBe(true)
    pass(1)
    ataxiaTemp.swarmHold = true
    S._holdT = tempTimer(8, function() S._holdT = nil; ataxiaTemp.swarmHold = nil end)
    S.escapeOn("panic tumble")
    pass(2.5)
    local hold, esc = ataxiaTemp.swarmHold, ataxiaTemp.escapeMode
    done()
    expect(hold).toBe(true)
    expect(esc).toBe(true)
  end)
end)

describe("one gap for the equilibrium in a wait (tier 1 review of v4.7.696)", function()
  it("another rule does not follow a landed RESTORE on the next tick", function()
    world(60)
    testWard = true
    ataxiaTemp.boonUse = { ["Robust Restoration"] = { refused = 0, lapsed = 0, landed = 1, landedAt = clock - 2 } }
    local ok, why = U.ready("Test Ward", "wait")
    testWard = false
    expect(ok).toBe(false)
    expect(tostring(why):find("Robust Restoration landed", 1, true) ~= nil).toBe(true)
  end)
  it("nor while the other's answer is not in", function()
    world(60)
    testWard = true
    ataxiaTemp.boonUse = { ["Robust Restoration"] = { refused = 0, lapsed = 0, landed = 0, sentAt = clock - 1, lastAt = clock - 1 } }
    local ok, why = U.ready("Test Ward", "wait")
    testWard = false
    expect(ok).toBe(false)
    expect(tostring(why):find("its answer is not in", 1, true) ~= nil).toBe(true)
  end)
end)

describe("the answer decides: landed, refused, lapsed", function()
  it("the run line and the cost line: landed, and the next one may go when the equilibrium is back", function()
    world(60)
    U.wait("x")
    expect(ran()).toBe(true)
    expect(U.wait("x")).toBe(false)
    expect(costLine()).toBe(true)
    expect(row("landed|Robust Restoration: equilibrium used: 2.55 s, health 60% before it") ~= nil).toBe(true)
    pass(10)
    expect(U.wait("x")).toBe(true)
    expect(#sent).toBe(2)
  end)

  it("no cost line (SEEBALANCES off): our equilibrium down at the verdict says landed", function()
    world(60)
    U.wait("x"); ran(); gmcp.Char.Vitals.eq = "0"; pass(2)
    expect(row("landed|Robust Restoration: our equilibrium is down") ~= nil).toBe(true)
  end)

  it("it ran and took no equilibrium: refused; twice, and not again in this ripple; the next ripple tries again", function()
    world(60)
    U.wait("x"); ran(); pass(2)
    expect(row("refused|") ~= nil).toBe(true)
    expect(U.wait("x")).toBe(true); ran(); pass(2)
    expect(U.wait("x")).toBe(false)
    expect(#sent).toBe(2)
    expect(row("not again this ripple") ~= nil).toBe(true)
    M.run.ripple = 6
    expect(U.wait("x")).toBe(true)
  end)

  it("a landing between two refusals starts the count again", function()
    world(60)
    U.wait("x"); ran(); pass(2)
    U.wait("x"); ran(); costLine(); pass(10)
    U.wait("x"); ran(); pass(2)
    expect(U.wait("x")).toBe(true)
  end)

  it("it never ran: a lapse, no refusal; three in a row and it rests 20 s", function()
    world(60)
    for _ = 1, 3 do expect(U.wait("x")).toBe(true); pass(5.1) end
    expect(row("lapse|") ~= nil).toBe(true)
    expect(row("refused|")).toBeNil()
    expect(U.wait("x")).toBe(false)
    pass(20)
    expect(U.wait("x")).toBe(true)
  end)

  it("an answer whose timer was lost holds it for 4.5 s at most", function()
    world(60)
    U.wait("x"); ran(); timers = {}
    clock = clock + 2
    expect(U.wait("x")).toBe(false)
    clock = clock + 3
    expect(U.wait("x")).toBe(true)
  end)

  it("the run line of another command is not ours; ours is (review, Kimi: the first form passed without the hook)", function()
    world(60)
    U.wait("x")
    ran("[System]: Running queued eq command: DIAGNOSE"); pass(2)
    expect(row("refused|")).toBeNil()
    ran(); costLine()
    expect(row("landed|") ~= nil).toBe(true)
  end)

  it("a cost line that comes late is another action's", function()
    world(60)
    U.wait("x"); ran(); gmcp.Char.Vitals.eq = "1"; clock = clock + 0.6; costLine(); pass(2)
    expect(row("landed|")).toBeNil()
    expect(row("refused|") ~= nil).toBe(true)
  end)

  it("no resend while the first one waits for its run line: the recovery's 2 s tick cannot restart its lapse", function()
    world(60)
    expect(U.wait("x")).toBe(true)
    pass(2); expect(U.wait("x")).toBe(false)
    pass(1.1); expect(row("lapse|") ~= nil).toBe(true)
    pass(2); expect(U.wait("x")).toBe(true)
  end)

  it("a new run starts it again, also at the same ripple number (WADE SKIP)", function()
    world(60)
    U.wait("x"); ran(); pass(2); U.wait("x"); ran(); pass(2)
    expect(U.wait("x")).toBe(false)
    M.clearBoonFlags = nil
    load(SCR .. "mnemosyne/004_Parsers.lua")
    ataxia.mnemosyne.clearBoonFlags(); mnemRobustRestoration = true
    expect(U.wait("x")).toBe(true)
  end)

  it("the fire line (CAPTURED 2026-12-21) says landed too", function()
    world(60)
    U.wait("x"); ran()
    expect(deliver(LEV .. "mnemosyne/147_Restore_Landed.lua", "Energy wreathes itself about your body to heal your limbs.")).toBe(true)
    expect(row("landed|Robust Restoration: the fire line") ~= nil).toBe(true)
  end)
end)

describe("a fight: only when the heal beats the room", function()
  local function round()
    mock.sent_commands, sent = {}, {}
    ataxiaBasher_assembleAttack()
    return table.concat(sent, " | ")
  end
  local SWING = "queue addclearfull freestand stand;bash 501"

  it("at 50% in a slow room: RESTORE is the round, replayed until it ran, and then the attack", function()
    world(50); rate = 300; ataxia.denizensHere = { ["501"] = "a witch" }
    expect(round()).toBe(ROUND)
    clock = clock + 0.3
    expect(round()).toBe(ROUND)
    ran("[System]: Running queued freestand command: RESTORE"); costLine()
    expect(round()).toBe(SWING)
    clock = clock + 5
    expect(round()).toBe(SWING)  -- the attack goes first for 6 s
    clock = clock + 2
    expect(round()).toBe(ROUND)
  end)

  it("a room that takes more in those seconds than it heals: the attack", function()
    world(50); rate = 800  -- 800 x 2.55 = 2040 against 1950
    expect(round()).toBe(SWING)
    expect(row("attack or leave") ~= nil).toBe(true)
    world(50); rate = 650  -- 1657 x 1.25 = 2072: inside the margin
    expect(round()).toBe(SWING)
  end)

  it("at 60% the attack; with two afflictions RESTORE", function()
    world(60); rate = 100
    expect(round()).toBe(SWING)
    world(60); rate = 100; curable = 2
    expect(round()).toBe(ROUND)
  end)

  it("with Echo of Nemuritoaure (escape line 55) the fight's line stays at 70, not 90 (tier 1 review)", function()
    local keep = S.escapeLine
    S.escapeLine = function() return 55 end
    world(80); rate = 100; curable = 2
    expect(round()).toBe(SWING)
    setHp(70)
    expect(round()).toBe(ROUND)
    S.escapeLine = keep
  end)

  it("the last denizen nearly dead: the attack ends it", function()
    world(50); rate = 100; ataxia.denizensHere = { ["501"] = "a witch" }
    gmcp.IRE.Target.Info.hpperc = "12%"
    expect(round()).toBe(SWING)
    ataxia.denizensHere["502"] = "a second witch"
    expect(round()).toBe(ROUND)
  end)

  it("prone, or an escape under way: the rider gate is shut", function()
    world(50); rate = 100; ataxia.afflictions.prone = true
    expect(round()).toBe(SWING)
    world(50); rate = 100; owns(true)
    expect(round():find("restore", 1, true)).toBeNil()
    owns(false)
  end)

  it("replayed for 5 s and never run: the attack for 20 s", function()
    world(50); rate = 100
    for _ = 1, 17 do round(); clock = clock + 0.3 end
    expect(round()).toBe(SWING)
    expect(row("lapse|") ~= nil).toBe(true)
  end)

  it("it ran: the round holds for its answer (0.5 s), so no attack of ours spends the equilibrium first (review, Gemini)", function()
    world(50); rate = 100
    expect(round()).toBe(ROUND)
    ran("[System]: Running queued freestand command: RESTORE")
    clock = clock + 0.3
    expect(round()).toBe("")
    pass(0.3)
    expect(row("refused|") ~= nil).toBe(true)
    expect(round()).toBe(ROUND)  -- refused once: one more try
  end)

  it("without the boon the round is the attack", function()
    world(50); rate = 100; mnemRobustRestoration = false
    expect(round()).toBe(SWING)
  end)
end)

describe("a clear room", function()
  it("before the sweep's step: at most two, and the walk waits for each", function()
    world(60)
    expect(U.beforeStep()).toBe(true)
    expect(U.beforeStep()).toBe(true) -- waits
    expect(#sent).toBe(1)
    ran(); costLine(); gmcp.Char.Vitals.eq = "0"; pass(1)
    expect(U.beforeStep()).toBe(true)
    gmcp.Char.Vitals.eq = "1"; pass(2)
    expect(U.beforeStep()).toBe(false)   -- the 10 s between two uses: the walk goes on
    expect(#sent).toBe(1)
    pass(8)
    expect(U.beforeStep()).toBe(true)
    expect(#sent).toBe(2)
    ran(); costLine(); pass(10)
    expect(U.beforeStep()).toBe(false)   -- two in this clear room
    expect(#sent).toBe(2)
    U.fightHere()
    expect(U.beforeStep()).toBe(true)
  end)

  it("fit: the walk goes on at once; off equilibrium it waits 6 s at most", function()
    world(90)
    expect(U.beforeStep()).toBe(false)
    world(60); gmcp.Char.Vitals.eq = "0"
    expect(U.beforeStep()).toBe(true)
    pass(6.1)
    expect(U.beforeStep()).toBe(false)
  end)

  it("a use with no answer holds the walk 6 s, and then not again for the equilibrium (review, Gemini)", function()
    world(60)
    expect(U.beforeStep()).toBe(true)          -- sent
    gmcp.Char.Vitals.eq = "0"
    clock = clock + 5; expect(U.beforeStep()).toBe(true)
    clock = clock + 1.1; expect(U.beforeStep()).toBe(false)
    expect(#sent).toBe(1)
  end)

  it("a room number of the last ripple is a new room", function()
    world(60)
    U.beforeStep(); ran(); costLine(); pass(10)
    U.beforeStep(); ran(); costLine(); pass(10)
    expect(U.beforeStep()).toBe(false)
    MAP._ripple = 6
    expect(U.beforeStep()).toBe(true)
    MAP._ripple = nil
  end)

  it("the explorer off: only at 60% or less, and the player's step is not held above it", function()
    world(70); M.explore.on = false
    expect(U.roomClear()).toBe(false)
    setHp(55)
    expect(U.roomClear()).toBe(true)
    expect(sent[1]).toBe(CAST)
    world(55)
    expect(U.roomClear()).toBe(false) -- the explorer's own tick asks
  end)

  it("the basher's dispatcher asks in a room with no target, by hand only (genrunning/004)", function()
    local keep = { found_target, affed, ataxiaBasher_clearRoomHold, mmp }
    load(SCR .. "genrunning/004_Autobashing_Functions.lua")
    affed = function() return false end
    ataxiaBasher_clearRoomHold, found_target = nil, false
    world(55); M.explore.on = false; ataxiaBasher.manual = true
    ataxiaBasher_tryAttack()
    expect(sent[1]).toBe(CAST)
    found_target, affed, ataxiaBasher_clearRoomHold, mmp = keep[1], keep[2], keep[3], keep[4]
  end)
end)

describe("the last stand behind our shield", function()
  it("no RESTORE behind the shield: its re-raise needs the equilibrium (tier 1 review)", function()
    local danger, holding, ready = ataxiaBasher_dangerLevel, ataxiaBasher_lastStandHolding, ataxiaBasher_checkPlayerFlee
    ataxiaBasher_dangerLevel = function() return "wait", "the last stand holds until 70%" end
    ataxiaBasher_lastStandHolding = function() return true end
    world(40)
    ataxiaBasher_attack()
    expect(#sent).toBe(0)
    ataxia.defences.shield = true
    ataxiaBasher_attack()
    expect(#sent).toBe(0)
    ataxiaBasher_dangerLevel, ataxiaBasher_lastStandHolding, ataxiaBasher_checkPlayerFlee = danger, holding, ready
  end)
end)

-- 2026-12-21, ripple 52 (OURS): the mending ran out at 11:51:18; with both arms broken the game refused every attack and SSC ate no
-- mineral. RESTORE needs no boon to mend broken limbs.
describe("broken limbs that no salve mends (v4.7.787)", function()
  local LIMB = "queue addclearfull eqbal restore"
  local keepWatch = ataxiaCureWatch
  local none -- the Cure Watch's answer about mending
  local function limbs(...)
    world(80); rate = 500; none = false; mnemRobustRestoration = false
    ataxiaCureWatch = { out = function(f) return f == "mending" and none end }
    for _, k in ipairs({ ... }) do ataxia.afflictions[k] = true end
    U.limbState() -- the GMCP event of the break starts its clock (029)
  end
  local function round()
    ataxiaTemp._atkGate, sent = nil, {}
    ataxiaTemp.armsRefusedAt = clock -- the game refused the last attack ("both of your arms must be whole and unbound")
    ataxiaBasher_assembleAttack()
    return table.concat(sent, " | ")
  end

  it("both arms out: the attack for 4 s (the salve's turn), then RESTORE as its own round", function()
    limbs("brokenleftarm", "brokenrightarm")
    clock = clock + 3
    expect(round():find("restore", 1, true)).toBeNil()
    clock = clock + 1.1
    expect(U.round()).toBeNil() -- not the boons' own place, behind the cards
    expect(round()).toBe(LIMB)
    expect(select(3, U.limbRound())).toContain("both arms are out")
  end)

  it("the clock is the later arm's: one arm long broken does not count as both", function()
    limbs("brokenleftarm")
    clock = clock + 20
    ataxia.afflictions.brokenrightarm = true; U.limbState()
    clock = clock + 1
    expect(round():find("restore", 1, true)).toBeNil()
  end)

  it("no mending left: it goes at once", function()
    limbs("brokenleftarm", "brokenrightarm"); none = true
    clock = clock + 0.6
    expect(round()).toBe(LIMB)
    expect(select(3, U.limbRound())).toContain("no mending is left")
  end)

  it("one good arm: the attack goes on in a fight, for the CLAW lands with one", function()
    limbs("brokenleftarm", "brokenleftleg"); none = true
    clock = clock + 30
    expect(round():find("restore", 1, true)).toBeNil()
  end)

  it("a damaged arm beside a broken one is two arms out; damaged alone is nothing for RESTORE", function()
    limbs("brokenleftarm", "damagedrightarm")
    clock = clock + 5
    expect(round()).toBe(LIMB)
    limbs("damagedleftarm", "damagedrightarm")
    clock = clock + 30
    expect(round():find("restore", 1, true)).toBeNil()
  end)

  it("down on a broken leg: RESTORE, prone as we are; not with a mangled leg, which keeps us down", function()
    limbs("brokenleftleg", "prone")
    clock = clock + 5
    expect(round()).toBe(LIMB)
    limbs("brokenleftleg", "mangledrightleg", "prone")
    clock = clock + 5
    expect(round():find("restore", 1, true)).toBeNil()
  end)

  it("an escape under way, a paralysis, and no mana: not now", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; owns(true)
    expect(round():find("restore", 1, true)).toBeNil()
    owns(false)
    limbs("brokenleftarm", "brokenrightarm", "paralysis"); clock = clock + 5
    expect(U.limbRound()).toBeNil()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; ataxia.vitals.mp = 500
    expect(round():find("restore", 1, true)).toBeNil()
    expect(row("mana 500 is under") ~= nil).toBe(true)
  end)

  it("it is replayed until it ran; the fire line lands it; the next break of both arms is a new reason", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5
    expect(round()).toBe(LIMB)
    clock = clock + 2
    expect(round()).toBe(LIMB)
    ran("[System]: Running queued eqbal command: RESTORE")
    expect(deliver(LEV .. "mnemosyne/147_Restore_Landed.lua", "Energy wreathes itself about your body to heal your limbs.")).toBe(true)
    expect(row("landed|Broken limbs: the fire line") ~= nil).toBe(true)
    ataxia.afflictions = {}; U.limbState()
    expect(round():find("restore", 1, true)).toBeNil()
    ataxia.afflictions = { brokenleftarm = true, brokenrightarm = true }; U.limbState()
    clock = clock + 5
    expect(round()).toBe(LIMB)
  end)

  it("refused twice: 15 s of rest, not the whole ripple", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5
    for _ = 1, 2 do
      expect(round()).toBe(LIMB)
      ran("[System]: Running queued eqbal command: RESTORE")
      pass(2)
    end
    expect(round():find("restore", 1, true)).toBeNil()
    pass(16)
    expect(round()).toBe(LIMB)
  end)

  it("a quiet room: any broken limb after 8 s, at once with no mending; and the walk waits", function()
    limbs("brokenleftleg"); rate = 0
    clock = clock + 7
    expect(U.beforeStep()).toBe(false)
    clock = clock + 2
    expect(U.beforeStep()).toBe(true)
    expect(sent[#sent]).toBe(CAST)
    limbs("brokenleftleg"); rate = 0; none = true
    clock = clock + 0.6
    expect(U.wait("x")).toBe(true)
  end)

  it("a RESTORE that the player typed lands nothing of ours", function()
    limbs("brokenleftarm")
    expect(U.onLine("restore")).toBe(false)
  end)

  it("the price: two arms are 4.28 s; where the room brings us to the escape line in it, we leave instead", function()
    local route = S._escapeRouteReady
    S._escapeRouteReady = function() return true end
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5
    rate = 1300 -- 10400 - 5564 = 4836, above the line of 4550
    expect(round()).toBe(LIMB)
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; rate = 1400 -- 4408
    expect(round():find("restore", 1, true)).toBeNil()
    expect(row("4408 health is left, the escape goes first") ~= nil).toBe(true)
    limbs("brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg"); clock = clock + 5; rate = 900 -- 7.14 s: 3974
    expect(round():find("restore", 1, true)).toBeNil()
    limbs("brokenleftarm"); clock = clock + 9; rate = 3000 -- a wait: one arm, 2.14 s, 3980
    expect(U.wait("x")).toBe(false)
    rate = 2000
    expect(U.wait("x")).toBe(true)
    S._escapeRouteReady = route
  end)

  it("no way out: it goes at any health, also while DYING FAST; with a way out the escape keeps the equilibrium", function()
    local route = S._escapeRouteReady
    local function dying() ataxia_escapeOwnsEq = function() return true, "DYING FAST 0.5s ago: the escape goes first", "dying" end end
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; rate = 2000; ataxiaTemp.armsRefusedAt = clock
    S._escapeRouteReady = function() return true end
    dying()
    expect(U.limbRound()).toBeNil()
    owns(false)
    expect(U.limbRound()).toBeNil() -- 2780 left: we leave
    S._escapeRouteReady = function() return false end
    for _, hp in ipairs({ 60, 40, 20, 5 }) do
      setHp(hp); dying()
      expect(U.limbRound() ~= nil).toBe(true)
      expect(select(3, U.limbRound())).toContain("no way out")
      owns(false)
      expect(U.limbRound() ~= nil).toBe(true)
    end
    owns(true) -- a tumble in flight always goes first
    expect(U.limbRound()).toBeNil()
    owns(false)
    S._escapeRouteReady = function() error("no map") end -- not known: the escape is asked first
    expect(U.limbRound()).toBeNil()
    S._escapeRouteReady = function() return true end
    M.explore.on = false -- the swarm is off, so nothing of ours can leave
    expect(U.limbRound() ~= nil).toBe(true)
    M.explore.on, S._escapeRouteReady = true, route
  end)

  it("under the escape line with nothing hitting us it mends", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 20; rate = 0; setHp(30)
    local ready = S._escapeRouteReady
    S._escapeRouteReady = function() return true end -- a way out is open, so only the rate answers here
    local yes = U.wait("in the ground recovery")
    S._escapeRouteReady = ready
    expect(yes).toBe(true)
  end)

  it("a class that attacks without arms goes on: no RESTORE while no attack was refused and a salve is left", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5
    expect(U.limbRound()).toBeNil()
    expect(row("our attack still goes") ~= nil).toBe(true)
    none = true
    expect(U.limbRound() ~= nil).toBe(true)
  end)

  it("a DIAGNOSE that empties our list and fills it again keeps the clocks", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5
    ataxia.afflictions = { brokenrightarm = true }; U.limbClock() -- the first of the refill's events
    ataxia.afflictions.brokenleftarm = true; U.limbClock()
    expect(round()).toBe(LIMB)
  end)

  it("two rules, one RESTORE: the newest stamp owns the answer, and it answers both", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; mnemRobustRestoration = true
    ataxiaTemp.boonUse = {}
    ataxiaTemp.boonUse["Robust Restoration"] = { refused = 0, lapsed = 0, landed = 0, sentAt = clock - 40, lastAt = clock - 40 }
    expect(round()).toBe(LIMB)
    expect(U.onLine("restore")).toBe(true)
    expect(row("landed|Broken limbs: the fire line") ~= nil).toBe(true)
    local boon = ataxiaTemp.boonUse["Robust Restoration"]
    expect(boon.sentAt).toBeNil()
    expect(boon.landedAt).toBe(clock)
    expect(boon.landed).toBe(0)
    ataxiaTemp.boonUse = { ["Broken limbs"] = { refused = 0, lapsed = 0, landed = 0, sentAt = clock - 40 } }
    for _, newer in ipairs({ "Broken limbs", "Robust Restoration" }) do -- both fresh: the later one, whatever order the table gives
      local function st(name) return { refused = 0, lapsed = 0, landed = 0, sentAt = clock - (name == newer and 1 or 3) } end
      local both = { ["Broken limbs"] = st("Broken limbs"), ["Robust Restoration"] = st("Robust Restoration") }
      ataxiaTemp.boonUse = both
      expect(U.onLine("restore")).toBe(true)
      expect(both[newer].landed).toBe(1)
    end
    ataxiaTemp.boonUse = { ["Broken limbs"] = { refused = 0, lapsed = 0, landed = 0, sentAt = clock - 40 } }
    expect(U.onLine("restore")).toBe(false) -- a forgotten stamp owns no line that the player's RESTORE made
  end)

  it("the stamp of a fight's round that never ran holds the walk 6 s, not for good", function()
    limbs("brokenleftleg"); rate = 0; clock = clock + 9
    ataxiaTemp.boonUse = { ["Test Ward"] = { refused = 0, lapsed = 0, landed = 0, sentAt = clock - 60 } }
    expect(U.beforeStep()).toBe(true)
    pass(1); ran(); pass(0.1); U.onLine("restore")
    ataxia.afflictions = { brokenleftleg = true } -- the same leg again: the room is still the same clear
    expect(U.beforeStep()).toBe(false)
  end)

  it("off, or outside the tower: nothing", function()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; ataxia.settings.boonUse = false
    expect(U.limbRound()).toBeNil()
    limbs("brokenleftarm", "brokenrightarm"); clock = clock + 5; ataxiaBasher.inMnemosyne = false
    expect(U.limbRound()).toBeNil()
  end)
  ataxiaCureWatch = keepWatch
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
