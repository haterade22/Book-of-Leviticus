-- test_escape_timing_2026_12_14.lua -- five wade deaths whose escape came too late (the maintainer, 2026-12-14:
-- "proceed with the open death fixes"). Each death is <profile>/wades/deaths/<id>.txt; the times, the health and the
-- `Health lost:` amounts below are that log's own. Live-check rows 125 to 129.
--   1. 2026-12-11_143519  DYING FAST counts down to the 35% where Echo of Nemuritoaure transfixes us
--   2. 2026-12-11_144044  a stun, a knockdown or stupidity does NOT cancel a tumble: no second tumble is sent
--   3. 2026-12-10_133835  a leg that mended turns the queued tumble into a leap at once; a nightmare that summoned us
--                         back is not left again
--   4. 2026-12-11_095124  DYING FAST while bound: the queued wall pull becomes the escape alone
--   5. 2026-12-11_101622  a lethal hit does not open the way back into a room that kills us too
--   6. 2026-12-19_173755  hamstrung refuses every jump: the way out is a tumble (added 2026-12-21)
-- REAL code: ataxia/003 (the queue alias), basher/001 and 008, mnemosyne/009, and the triggers named below. The map, the
-- explorer and the game are stand-ins. One shared Lua state: every global is restored at the end.

ataxia_isMaintainer = function() return true end
local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 50000
getEpoch = function() return clock end
local sent, echoes = {}, {}
send = function(c) sent[#sent + 1] = tostring(c) end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
leviEcho = function(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function() end
ataxia_boxEcho = function() end
tempTimer = function() return 1 end
killTimer = function() end

local OFFSETS = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 }, northeast = { 1, 1 },
                  northwest = { -1, 1 }, southeast = { 1, -1 }, southwest = { -1, -1 } }
local OPP = { north = "south", south = "north", east = "west", west = "east", northeast = "southwest",
              southwest = "northeast", northwest = "southeast", southeast = "northwest", up = "down", down = "up" }
local LONG = { n = "north", s = "south", e = "east", w = "west", d = "down", u = "up", ne = "northeast",
               nw = "northwest", se = "southeast", sw = "southwest" }
local SHORT = {}
for s, l in pairs(LONG) do SHORT[l] = s end
local MAP = { rooms = {}, OFFSETS = OFFSETS, OPPOSITE = OPP }
function MAP.normDir(d) return LONG[d] or (SHORT[d] and d) or nil end
function MAP.shortDir(d) return SHORT[d] or d end

local cfg = { swarm = { enabled = true, threshold = 3 } }
gmcp = { Room = { Info = { num = 200, details = { "indoors" } } },
         Char = { Status = { class = "Serpent" }, Vitals = { bal = "1", eq = "1" } } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100 }, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
local held, affix = {}, {}
local function mobs() local n = 0; for _ in pairs(ataxia.denizensHere) do n = n + 1 end; return n end
ataxia.mnemosyne = {
  map = MAP, run = { ripple = 48, active = true },
  explore = { on = true, lavaRooms = {}, lavaEdges = {} },
  _navRefusal = function() end, roomIsLava = function() return false end, edgeIsLava = function() return false end,
  _cfg = function() return cfg end, _roomHasDenizens = function() return mobs() > 0 end, _denizenCount = mobs,
  _scheduleTick = function() end, _tacticalArm = function() end, _disarmMove = function() end,
  _exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end, echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  _heldBoons = function() return held end, runHasAffix = function(a) return affix[a] == true end,
}
local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "basher/008_Denizen_State.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
local M = ataxia.mnemosyne
local S = M.swarm

local function has(list, part)
  for _, e in ipairs(list) do if tostring(e):find(part, 1, true) then return true end end
  return false
end
-- Run a real trigger on a game line: its own pattern must match, then its body runs.
local function fire(path, text)
  local pats = TL.patterns(path)
  if not TL.anyMatches(pats, text) then error("no pattern of " .. path .. " matches: " .. text, 0) end
  line, matches = text, TL.captures(pats, text)
  local okF, errF = pcall(dofile, path)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
end
local TD = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local ANSWER, WALL = TD .. "mnemosyne/114_Escape_Move_Answer.lua", TD .. "281_Auto_Tumble.lua"
local TUMBLES, LEGS = TD .. "misc_alerts/004_We're_tumbling.lua", TD .. "345_Broken_Legs_Block.lua"
local RUNS = "[System]: Running queued free command: LVMOVE"
-- The GMCP removal of an affliction: 004's handler empties the table, then 009's own handler runs.
local function gmcpCured(aff)
  ataxia.afflictions[aff] = nil
  gmcp.Char.Afflictions = { Remove = { aff } }
  S.onLegAffRemoved(aff)
end
local function count(cmd)
  local n = 0
  for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end
  return n
end
-- The moves we queued: the bodies of the `lvmove` alias, in order.
local function moves()
  local out = {}
  for _, c in ipairs(sent) do local b = c:match("^setalias lvmove (.+)$"); if b then out[#out + 1] = b end end
  return out
end

-- Room 200 is the fight. `exits`: { long dir = room number, or 0 for a door we know nothing behind }.
local function scene(max, exits, rooms, opts)
  opts = opts or {}
  clock = clock + 1000
  sent, echoes = {}, {}
  ataxiaTemp = { denizenState = {} }
  S.onRipple()
  S.wallRaised, S._wallsRipple = {}, nil
  S._lastPanicAt, S._lastEmergencyAt, S._lastDisengageAt, S._dyingFastAt, S._leftAt = nil, nil, nil, nil, nil
  S._fled, S._escapeStartedAt, S._said, S._prevHp = nil, nil, nil, nil
  ataxiaBasher_incSamples, ataxiaBasher_dmgSamples = {}, {}
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxia.vitals = { hp = max, maxhp = max, hpp = 100 }
  gmcp.Char.Vitals = { hp = tostring(max), maxhp = tostring(max), bal = "1", eq = "1" }
  gmcp.Room.Info = { num = 200, details = { "indoors" } }
  MAP.current = 200
  MAP.rooms = rooms or {}
  MAP.rooms[200] = { visited = true, exits = exits }
  M.run.ripple = 48
  M.explore.fromRoom, M.explore.fromDir = opts.from, opts.dir
  ataxia.denizensHere = opts.den or { [679682] = "a manifested nightmare", [680000] = "a manifested nightmare" }
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt, ataxiaTemp.mnemRoomEnteredAt = 200, clock, clock - 5
  mnemNemuritoaure, mnemRollHide, mnemTerrorSkies, mnemMaklaksPromise = nil, false, false, false
  held, affix = {}, {}
  cfg.swarm = { enabled = true, threshold = 3, hitRun = false }
  target = 679682
  sent, echoes = {}, {} -- what the teardown above sent
end

-- One prompt: GMCP vitals first (both handlers read them), then the text with its `Health lost:` lines.
local lastHp
local function prompt(hp, hits, bal, eq)
  local max = ataxia.vitals.maxhp
  if lastHp and hp < lastHp then ataxiaBasher_recordDamage(lastHp - hp) end
  lastHp = hp
  ataxia.vitals.hp, ataxia.vitals.hpp = hp, math.floor(hp * 100 / max)
  local v = gmcp.Char.Vitals
  v.hp, v.bal, v.eq = tostring(hp), tostring(bal or v.bal), tostring(eq or v.eq)
  S.onVitals()
  for _, h in ipairs(hits or {}) do ataxiaBasher_recordIncoming(h, "cold") end
end

local ok, err = pcall(function()

describe("1. 2026-12-11_143519: DYING FAST counts down to the transfix at 35%", function()
  -- 14:34:58.777 to 14:35:10.512: { second, health on the prompt, the hits printed with it }. 08.962 to 09.616 read
  -- 18320 (recklessness hid our health); those prompts are left out, their hit is not.
  local LOG = {
    { 58.777, 17111, { 1209 } }, { 59.622, 18320 }, { 60.280, 17155, { 1165 } }, { 60.500, 14181, { 2974 } },
    { 61.283, 14547 }, { 62.135, 16950 }, { 62.673, 17316 }, { 63.366, 16630, { 686 } }, { 63.733, 17912 },
    { 64.375, 17075, { 837 } }, { 64.865, 16377, { 698 } }, { 65.638, 17293 }, { 65.862, 17659 },
    { 65.964, 14224, { 3435 } }, { 66.376, 13390, { 834 } }, { 66.706, 16262 }, { 67.472, 15576, { 686 } },
    { 67.643, 16674 }, { 67.943, 14924, { 1750 } }, { 68.961, 14118, { 806 } }, { 69.706, 15259 },
    { 69.835, 17349 }, { 70.512, 16106, { 1243 } }, { 70.935, 14517, { 1589 } }, { 71.031, 13513, { 1004 } },
  }
  -- Plays the log; returns the second at which the first tumble was queued (and its body), or nil.
  local function play(setup)
    scene(18320, { south = 0 })                       -- a dead end; the room behind s was not seen
    mnemRollHide, mnemNemuritoaure = true, true
    if setup then setup() end
    local t0 = clock
    lastHp = 18320
    for _, r in ipairs(LOG) do
      clock = t0 + r[1]
      prompt(r[2], r[3], "0", "1")
      if moves()[1] then return r[1], moves()[1] end
    end
  end

  it("the tumble is queued at 06.376, 4.1 s before it was live; the plain alarm was silent there", function()
    local at, body = play()
    expect(at).toBe(66.376)                           -- live: 10.509
    expect(body).toBe("stand/tumble s")
    expect(has(echoes, "to the 35% where Echo of Nemuritoaure transfixes us")).toBeTrue()
  end)
  it("without the boon the same log is as before: not before 10.5", function()
    local at = play(function() mnemNemuritoaure = false end)
    expect(at == nil or at > 70).toBeTrue()
  end)
  it("with Acrobat the tumble lands at once, and with no Roll Hide the leap does: no early alarm", function()
    local at = play(function() held = { ["Acrobat"] = true } end)
    expect(at == nil or at > 70).toBeTrue()
    at = play(function() mnemRollHide = false end)
    expect(at == nil or at > 70).toBeTrue()
  end)
  it("a leg out and on the ground: the way out is a tumble, the alarm counts down to 35% without Roll Hide too", function()
    scene(18320, { south = 0 })
    mnemNemuritoaure = true
    -- The samples of 14:35:03.366 to 06.376, at their own times.
    local t = clock
    for _, h in ipairs({ { 0, 686 }, { 1.009, 837 }, { 1.499, 698 }, { 2.598, 3435 }, { 3.010, 834 } }) do
      clock = t + h[1]; ataxiaBasher_recordIncoming(h[2], "cold")
    end
    ataxia.vitals.hp = 13390
    expect((ataxiaBasher_isDamageRateExtreme())).toBeFalse()
    ataxia.afflictions.brokenrightleg = true
    expect((ataxiaBasher_isDamageRateExtreme())).toBeFalse()  -- standing: a walk of 1 s (S._hurtWalks, v4.7.860)
    ataxia.afflictions.prone = true
    expect((ataxiaBasher_isDamageRateExtreme())).toBeTrue()
  end)
  it("on Tundral ice every way out is a tumble: the alarm counts down there without Roll Hide (v4.7.679, S._icyHere)", function()
    scene(18320, { south = 0 })
    mnemNemuritoaure = true
    local t = clock
    for _, h in ipairs({ { 0, 686 }, { 1.009, 837 }, { 1.499, 698 }, { 2.598, 3435 }, { 3.010, 834 } }) do
      clock = t + h[1]; ataxiaBasher_recordIncoming(h[2], "cold")
    end
    ataxia.vitals.hp = 13390
    expect((ataxiaBasher_isDamageRateExtreme())).toBeFalse()
    affix.Tundral = true
    expect((ataxiaBasher_isDamageRateExtreme())).toBeTrue()
    -- Once that tumble runs the alarm has its answer: a new stamp would hold the DIAGNOSE for 8 s after the landing.
    ataxiaTemp.tumbleDir = "south"
    expect((ataxiaBasher_isDamageRateExtreme())).toBeFalse()
    ataxiaTemp.tumbleDir = nil
  end)
  -- The probes of the two reviews (2026-12-14), through the real samples and the real clock. `hits`: { second, amount }.
  local function alarmAt(hp, at, hits)
    scene(18320, { south = 0 })
    mnemRollHide, mnemNemuritoaure = true, true
    local t = clock
    for _, h in ipairs(hits) do clock = t + h[1]; ataxiaBasher_recordIncoming(h[2], "cold") end
    clock = t + at
    ataxia.vitals.hp, ataxia.vitals.hpp = hp, math.floor(hp * 100 / 18320)
    local rate, span = ataxiaBasher_incomingRate()
    return ataxiaBasher_isDamageRateExtreme(), select(2, S.transfixAlarm(hp, rate, span))
  end
  it("THE FALSE ALARM: one burst of 5900 and then nothing is silent 3 s later at 75%", function()
    local on, why = alarmAt(13800, 3.0, { { 0, 2950 }, { 0.1, 2950 } })
    expect(on).toBeFalse()
    expect(why).toBe("one burst, not damage that goes on")
  end)
  it("a 10-point tick and one hit of 5200 three seconds later are silent at 71%", function()
    local on, why = alarmAt(13007, 3.0, { { 0, 10 }, { 3.0, 5200 } })
    expect(on).toBeFalse()
    expect(why).toBe("one attack is 99% of it")
  end)
  it("damage that has stopped is silent; the same damage that goes on is not", function()
    local on, why = alarmAt(12500, 4.8, { { 0, 2600 }, { 1.5, 2600 }, { 3.0, 2600 } })
    expect(on).toBeFalse()
    expect(why).toBe("no hit for 1.8 s")
    expect((alarmAt(13100, 3.1, { { 0, 2200 }, { 1.5, 2200 }, { 3.0, 2200 } }))).toBeTrue()
  end)
  it("hits every 0.2 s are many attacks, not one that goes on for 3 s", function()
    local hits = {}
    for i = 0, 15 do hits[#hits + 1] = { i * 0.2, 420 } end
    expect((alarmAt(13100, 3.1, hits))).toBeTrue()
  end)
  it("steady damage we outlast, and health under 35%, do not fire it", function()
    expect((alarmAt(16377, 4.59, { { 0, 1165 }, { 0.22, 2974 }, { 3.09, 686 }, { 4.10, 837 }, { 4.59, 698 } }))).toBeFalse()
    scene(18320, { south = 0 })
    mnemRollHide, mnemNemuritoaure = true, true
    expect((S.transfixAlarm(6000, 3000, 4))).toBeFalse()
  end)
  it("when we cannot leave it says nothing: no DYING FAST memory, so the class cure and the DIAGNOSE go on", function()
    local HITS = { { 0, 2200 }, { 1.5, 2200 }, { 3.0, 2200 } }
    local function stamped(setup)
      alarmAt(13100, 3.1, HITS)
      setup()
      S._dyingFastAt = nil
      lastHp = 13100
      prompt(13100, nil, "0", "1")
      return S._dyingFastAt ~= nil
    end
    expect(stamped(function() end)).toBeTrue()
    expect(stamped(function() S.retreatSpentAt = clock end)).toBeFalse()         -- the one retreat is spent
    expect(stamped(function() cfg.swarm.panic = false end)).toBeFalse()           -- no shed, and the leap is no tumble
    expect(stamped(function()                                                      -- a leg out, and the summoner is here
      mnemRollHide = false
      ataxia.afflictions.brokenrightleg = true
      S.onSummoned("a manifested nightmare")
    end)).toBeFalse()
  end)
end)

describe("2. 2026-12-11_144044: what happens during a tumble does not send a second one", function()
  it("a stun, a knockdown and stupidity inside the 4 s send no move; only the 5 s timer does", function()
    scene(18086, { west = 0 }, nil, { den = { [417468] = "a manifested nightmare" } })
    mnemRollHide, mnemNemuritoaure = true, true
    gmcp.Char.Vitals.bal = "0"
    lastHp = nil
    S.onTumbleStart("west")                                   -- 14:40:36.469
    local t0 = clock
    local A = ataxia.afflictions
    for _, r in ipairs({ { 1.3, 7783 }, { 2.9, 6363, "stupidity", true }, { 2.98, 6363, "stupidity" },
                         { 3.0, 6363, "stun", true }, { 3.3, 6363, "stun" }, { 3.4, 6363, "prone", true },
                         { 3.6, 8427, "prone" }, { 4.6, 8427 } }) do
      clock = t0 + r[1]
      if r[3] then A[r[3]] = r[4] end
      prompt(r[2], nil, r[1] > 2.6 and "1" or "0", "1")
      S._checkMoveWatch()
    end
    expect(#moves()).toBe(0)
    expect(ataxiaTemp.tumbleDir).toBe("west")                 -- still the tumble's
    clock = t0 + 5
    S._tumbleCheck()                                          -- the timer's body
    expect(moves()[1]).toBe("stand/tumble west")
    S.onTumbleDone()
  end)
end)

describe("3. 2026-12-10_133835: the leg mended, and the nightmare that summons us back", function()
  -- Room 200 has one door, east, to a cleared room we came from: the escape is `e`.
  local function dead_end()
    scene(17375, { east = 300 }, { [300] = { visited = true, exits = { west = 200 } } },
      { from = 300, dir = "w", den = { [438034] = "a manifested nightmare", [438035] = "a manifested nightmare" } })
    gmcp.Char.Vitals.bal = "0"
    lastHp = nil
  end
  local function queued()                                     -- 13:38:20.925; the state is not the ladder's "pulling" (there it walks, S._hurtWalks): a tumble is what this section needs
    dead_end()
    ataxia.afflictions.brokenrightleg = true
    S._tacticalGo("e", "DYING FAST (65%) -- retreating to recover")
    expect(moves()[1]).toBe("stand/tumble e")
    sent = {}
  end

  it("the prompt that shows the mend (20.951) re-queues the leap, 241 ms before the balance", function()
    queued()
    clock = clock + 0.003
    prompt(11437)                                             -- 20.928: the leg is still out
    expect(#moves()).toBe(0)
    clock = clock + 0.023
    ataxia.afflictions.brokenrightleg = nil
    prompt(13913)                                             -- 20.951
    expect(sent[1]).toBe("cq all")
    expect(moves()[1]).toBe("stand/leap e")
    expect(S._moveWatch.resends).toBe(0)
    sent = {}
    clock = clock + 0.05; prompt(13913)
    expect(#moves()).toBe(0)                                  -- once
  end)
  it("in a recovery (its own early return) the prompt still does it", function()
    queued()
    S.state = "recovering"
    ataxia.afflictions.brokenrightleg = nil
    prompt(13913)
    expect(moves()[1]).toBe("stand/leap e")
  end)
  it("the queue's own line does it too, through the real trigger", function()
    queued()
    ataxia.afflictions.brokenrightleg = nil
    fire(ANSWER, "[System]: Added LVMOVE to your free queue.")
    expect(moves()[1]).toBe("stand/leap e")
  end)
  -- "Able" is not "ran" (second review). 32%, a broken leg, the prompt of the balance: the basher's handler runs first and
  -- sends its swing, then S.onVitals queues the tumble behind it. The swing takes the balance for 2.3 s.
  it("our own swing took the balance of the send: the mend 1 s before the balance still makes it a leap", function()
    dead_end()
    gmcp.Char.Vitals.bal = "1"
    ataxia.afflictions.brokenrightleg, ataxia.afflictions.prone = true, true -- on the ground: a tumble (S._hurtWalks)
    send("queue addclearfull freestand bite 438034 camus")     -- the basher's handler, first
    prompt(5560, nil, "1")                                     -- 32%: S.onVitals queues the escape on this prompt
    expect(moves()[1]).toBe("stand/tumble e")
    sent = {}
    clock = clock + 0.05; prompt(5560, nil, "1")               -- a prompt of before the swing: still "able"
    clock = clock + 0.05; prompt(5560, nil, "0")               -- the swing: "Balance used: 2.3s."
    expect(#moves()).toBe(0)
    clock = clock + 1.2
    gmcpCured("brokenrightleg")
    prompt(5560, nil, "0")
    expect(moves()[1]).toBe("stand/leap e")
    expect(#moves()).toBe(1)
    expect(count("clearqueue free")).toBe(0)
  end)
  it("we could move at the send and the queue did run the tumble: the leap of the same packet is taken back", function()
    dead_end()
    gmcp.Char.Vitals.bal = "1"
    ataxia.afflictions.brokenrightleg = true
    S._tacticalGo("e", "DYING FAST")
    sent = {}
    -- One packet: the tumble's balance and the mend by GMCP, then the lines, "Added" before "Running".
    prompt(13913, nil, "0")
    gmcpCured("brokenrightleg")
    fire(ANSWER, "[System]: Added LVMOVE to your free queue.")
    expect(#moves()).toBe(1)
    fire(ANSWER, RUNS)
    fire(TUMBLES, "You begin to tumble agilely to the east.")
    expect(sent[#sent]).toBe("clearqueue free")
    S.onTumbleDone()
    -- In a later packet than the tumble's lines the mend changes nothing.
    queued()
    clock = clock + 0.1                                       -- the way to the game and back
    prompt(13913, nil, "1")
    prompt(13913, nil, "0")
    fire(ANSWER, RUNS)
    gmcpCured("brokenrightleg")
    prompt(13913, nil, "0")
    expect(#moves()).toBe(0)
    expect(count("clearqueue free")).toBe(0)
  end)

  -- THE RACE: the balance, the old tumble and the mend are one packet. GMCP first: bal 0, no leg out, no line yet.
  it("the tumble of the same packet takes our leap back out of the queue", function()
    queued()
    clock = clock + 0.4
    gmcpCured("brokenrightleg")
    prompt(13913, nil, "0")
    expect(moves()[1]).toBe("stand/leap e")                   -- we could not know
    expect(count("clearqueue free")).toBe(0)
    fire(TUMBLES, "You begin to tumble agilely to the east.")  -- the queue alerts are off: only the tumble's line
    expect(sent[#sent]).toBe("clearqueue free")
    expect(S.moveLocked()).toBeTrue()
    local n = #sent
    MAP.current = 300; S.escapeCheckRoom(); S.onTumbleDone()
    expect(#sent).toBe(n)
  end)
  it("the queue's Running line of that packet does it too, and not 2 s later", function()
    queued()
    gmcpCured("brokenrightleg")
    prompt(13913, nil, "0")
    fire(ANSWER, RUNS)
    expect(count("clearqueue free")).toBe(1)
    queued()
    gmcpCured("brokenrightleg")
    prompt(13913, nil, "0")
    clock = clock + 2
    fire(ANSWER, RUNS)
    expect(count("clearqueue free")).toBe(0)
  end)
  it("a tumble with no mend before it clears nothing", function()
    queued()
    fire(ANSWER, RUNS)
    fire(TUMBLES, "You begin to tumble agilely to the east.")
    expect(count("clearqueue free")).toBe(0)
    S.onTumbleDone()
  end)

  -- A refused leap remembers the hurt leg for 10 s; the mend ends that memory, by GMCP or by either line.
  local function refused()
    dead_end()
    S._tacticalGo("e", "DYING FAST")
    ataxia.afflictions.brokenrightleg = true
    fire(LEGS, "Both of your legs must be free and unhindered to do that.")
    expect(sent[#sent]).toBe("queue add free tumble e")
    expect(ataxiaTemp.swarmLegRefusedAt ~= nil).toBeTrue()
    sent = {}
  end
  it("after a refused leap the GMCP removal of the leg affliction lets the leap go", function()
    refused()
    clock = clock + 1
    gmcpCured("brokenrightleg")
    expect(ataxiaTemp.swarmLegRefusedAt).toBeNil()
    expect(sent[#sent]).toBe("queue add free leap e")
  end)
  it("a leg that steps down from damaged to broken is no mend (GMCP removes one key, then adds the other)", function()
    dead_end()
    ataxia.afflictions.damagedrightleg = true
    S._tacticalGo("e", "DYING FAST")
    expect(moves()[1]).toBe("stand/tumble e")
    sent = {}
    gmcpCured("damagedrightleg")
    expect(#moves()).toBe(0)
    ataxia.afflictions.brokenrightleg = true
    prompt(13913, nil, "0")
    expect(#moves()).toBe(0)
    gmcpCured("brokenrightleg")
    expect(moves()[1]).toBe("stand/leap e")
  end)
  it("so does the mending line; another affliction, and the other leg still broken, do not", function()
    refused()
    ataxia.afflictions.brokenrightleg = nil
    fire(LEGS, "The bones in your right leg mend.")
    expect(sent[#sent]).toBe("queue add free leap e")
    refused()
    expect((S.onLegAffRemoved("brokenleftarm"))).toBeFalse()
    expect(ataxiaTemp.swarmLegRefusedAt ~= nil).toBeTrue()
    ataxia.afflictions.brokenleftleg = true
    gmcpCured("brokenrightleg")
    expect(#sent).toBe(0)
  end)

  local SUMMON = "You've been summoned by the power of a manifested nightmare."    -- 13:38:22.104
  local function summoned()
    fire("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/145_Summoned_Back.lua", SUMMON)
  end
  it("after the summon no retreat leaves that kind again; before it, the retreat goes", function()
    dead_end()
    expect(S._retreatBlock("e")).toBeNil()
    summoned()
    expect(S._retreatBlock("e")).toBe("a manifested nightmare summons us back from every retreat -- fighting here")
    expect((S._pursued())).toBeTrue()
    expect((S._escapeRouteReady())).toBeFalse()
  end)
  it("the rule ends with the kind, with the ripple, and under Roll Hide (no summon in 12 ways out)", function()
    dead_end(); summoned()
    expect((S._pursued())).toBeTrue()
    mnemRollHide = true
    expect(S._retreatBlock("e")).toBeNil()
    mnemRollHide = false
    ataxia.denizensHere = { [680377] = "a shade of magic" }
    expect(S._retreatBlock("e")).toBeNil()
    ataxia.denizensHere = { [438034] = "a manifested nightmare" }
    M.run.ripple = 49
    expect(S._retreatBlock("e")).toBeNil()
  end)
end)

describe("3b. the hit and run does not step out from a summoner", function()
  it("Maklak's Promise stops followers, not a summon: both sites refuse; Roll Hide does not", function()
    scene(17375, { east = 300 }, { [300] = { visited = true, exits = { west = 200 } } },
      { from = 300, dir = "w", den = { [438034] = "a manifested nightmare" } })
    cfg.swarm.hitRun = true
    mnemMaklaksPromise = true
    expect(S._hitRunRefusal(80, nil) == "a manifested nightmare summons us back from every retreat -- fighting here").toBeFalse()
    S.onSummoned("a manifested nightmare")
    expect((S._hitRunRefusal(80, nil))).toBe("a manifested nightmare summons us back from every retreat -- fighting here")
    -- Next door the nightmare is not in our list: the kinds of the room we go back into are asked.
    local key = S._kindsHere()[1]
    ataxia.denizensHere = {}
    expect((S._summonerHere())).toBeFalse()
    expect((S._summonerHere({ key }))).toBeTrue()
    mnemRollHide = true
    expect((S._summonerHere({ key }))).toBeFalse()
    -- The site itself: back in from 300 with the hit recorded. A refusal spends no cycle (S.pulls).
    local realStill, realSend = S._hitRunStill, S._hitRunSendInHit
    local function goIn(roll)
      mnemRollHide = roll
      MAP.current = 300
      S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "funnel", 200, 300, "w", "e"
      target = 438034
      S.pulls = {}
      S._hitRun = { room = 200, hit = "bite 438034", hitTarget = 438034, seen = { [438034] = true }, kinds = { key } }
      S._hitRunStill = function() return true end
      S._hitRunSendInHit = function() return true, nil, false, "w", { "e" } end
      local okG, went = pcall(S._hitRunGoIn)
      S._hitRunStill, S._hitRunSendInHit = realStill, realSend
      S._hitRun, S.state = nil, "idle"
      if not okG then error(went, 0) end
      return went, S.pulls[200]
    end
    local went, spent = goIn(false)
    expect(went).toBeFalse()
    expect(spent).toBeNil()
    went, spent = goIn(true)
    expect(went).toBeTrue()
    expect(spent).toBe(1)
  end)
end)

describe("4. 2026-12-11_095124: bound and DYING FAST, the pull goes out without its wall", function()
  local SHADES = { [680377] = "a shade of nature", [680378] = "a shade of magic", [680379] = "a shade of magic" }
  -- 09:51:08.674 to 09.501: the wall pull is queued behind the bite; then 10.264: paralysed, 3589 more, DYING FAST.
  local affixNext
  local function pulled(icy)
    scene(16200, { northwest = 300 }, { [300] = { visited = true, exits = { southeast = 200 } } },
      { from = 300, dir = "se", den = SHADES })
    target = 680377
    affix, affixNext = affixNext or {}, nil
    expect(S.onTick()).toBeTrue()
    expect(S.mode).toBe(icy and "pull" or "wall")
    S.decorate("bite 680377 camus", ";")
    if icy then return end
    expect(moves()[1]:find("^stand/point .+ northwest/leap nw$") ~= nil).toBeTrue()
    fire(ANSWER, "[System]: Added LVMOVE to your free queue.")
    sent, echoes = {}, {}
    clock = clock + 0.763                                     -- 09.501 to 10.264
  end
  -- 10.264, one packet: GMCP first (paralysis, 14900 -> 12474), so the `Health lost:` lines come after the decision. The
  -- samples before it are the first volley's, at its own time (08.22): 4033 on the prompt.
  local function hit(bal, eq)
    ataxia.afflictions.paralysis = true
    ataxiaBasher_dmgSamples = { { clock - 2.04, 4033 } }
    lastHp = 14900
    prompt(12474, { 1402, 851, 1336 }, bal or "0", eq or "1")
  end

  it("the cure fires the leap: the wall is out of the queue at 10.264, and the free prompt sends no second leap", function()
    pulled(); hit()
    expect(has(echoes, "DYING FAST")).toBeTrue()
    expect(sent[1]).toBe("cq all")
    expect(moves()[1]).toBe("stand/leap nw")
    expect(S.wallRaised[200]).toBeNil()
    expect(has(echoes, "without its wall")).toBeTrue()
    sent = {}
    clock = clock + 0.6; prompt(12800, nil, "1")             -- 10.842: still paralysed
    expect(#sent).toBe(0)
    clock = clock + 0.7; ataxia.afflictions.paralysis = nil  -- 11.608: the prompt of the cure
    prompt(13215, nil, "1")
    expect(#moves()).toBe(0)                                  -- the server's own queue runs the leap
    MAP.current = 300; S.escapeCheckRoom()
    expect(S._moveWatch).toBeNil()
  end)
  it("a pull that is not dying fast keeps its wall, bound or not", function()
    pulled()
    ataxia.afflictions.paralysis = true
    prompt(15000, { 153 }, "0", "1")
    expect(#sent).toBe(0)
    expect(S.mode).toBe("wall")
    expect(S.wallRaised[200]).toBe("northwest")
  end)
  it("once its Running line is read the wall is up: the leap behind it is left alone", function()
    pulled()
    fire(ANSWER, RUNS)
    clock = clock + 0.2
    hit()
    expect(#moves()).toBe(0)
    expect(S.wallRaised[200]).toBe("northwest")
  end)
  -- THE RACE: the pull runs (the wall, 2.67 s of equilibrium, its leap held) and the blow that binds us are one packet.
  local ICE = "You raise your hands dramatically and summon an icewall to the northwest."
  it("the icewall's line after the drop puts the wall back, and the leap waits in the queue", function()
    pulled(); hit("1", "0")
    expect(moves()[1]).toBe("stand/leap nw")                  -- GMCP: no line yet, so the wall was dropped
    expect(S.wallRaised[200]).toBeNil()
    local n = #sent
    fire(ANSWER, RUNS)
    fire(WALL, ICE)
    expect(S.wallRaised[200]).toBe("northwest")
    expect(S.mode).toBe("wall")
    expect(#sent).toBe(n)                                     -- our cq all took the held leap; ours is in the queue
    expect(sent[n]).toBe("queue addclear free lvmove")
    expect(S.moveVerb("nw")).toBe("leap")
  end)
  it("a move that does not cross a wall is sent again as the one that does (a Bard's backflip)", function()
    local class = gmcp.Char.Status.class
    gmcp.Char.Status.class = "Bard"
    local okB, errB = pcall(function()
      pulled(); hit("1", "0")
      expect(moves()[1]).toBe("stand/backflip nw")
      sent = {}
      fire(WALL, ICE)
      expect(moves()[1]).toBe("stand/leap nw")
    end)
    gmcp.Char.Status.class = class
    if not okB then error(errB, 0) end
  end)
  -- The third review of T123 (2026-12-24): the same race where nothing binds us. The low-health escape ends the pull (S.reset, `cq all`), and its note goes.
  local SEEN = TD .. "highlighting/001_Icewall.lua"
  local function bardFlees(before, after)
    local class = gmcp.Char.Status.class
    gmcp.Char.Status.class = "Bard"
    local okB, errB = pcall(function()
      pulled()
      if before then before() end
      lastHp = 14900
      prompt(4500, { 10400 }, "0", "1")
      after()
    end)
    gmcp.Char.Status.class = class
    if not okB then error(errB, 0) end
  end
  it("a low-health escape that read the vitals before the wall's line: the line puts the note back, and the backflip becomes the leap", function()
    bardFlees(nil, function()
      expect(has(sent, "cq all")).toBeTrue()
      expect(moves()[1]).toBe("stand/backflip nw")
      expect(S.wallRaised[200]).toBeNil()
      sent = {}
      fire(WALL, ICE)
      expect(S.wallRaised[200]).toBe("northwest")
      expect(moves()[1]).toBe("stand/leap nw")
      sent = {}
      fire(WALL, ICE)                                          -- once
      expect(#sent).toBe(0)
    end)
  end)
  it("a wall that the room has shown since the order stays noted: the leap at once", function()
    local function seen() -- the real trigger; its colours are Mudlet's
      local names, old = { "selectString", "setBold", "fg", "deselect", "resetFormat" }, {}
      for _, n in ipairs(names) do old[n] = rawget(_G, n); rawset(_G, n, function() end) end
      clock = clock - 0.1
      local okS, errS = pcall(fire, SEEN, "An icewall is here, blocking passage to the northwest.")
      clock = clock + 0.1
      for _, n in ipairs(names) do rawset(_G, n, old[n]) end
      if not okS then error(errS, 0) end
      expect(S.wallSeenAt[200] ~= nil).toBeTrue()
    end
    bardFlees(seen, function()
      expect(moves()[1]).toBe("stand/leap nw")
      expect(S.wallRaised[200]).toBe("northwest")
    end)
  end)
  it("the queue ran the order, and stupidity ate the wall: its Running line proves nothing, the note goes", function()
    bardFlees(function() S._moveWatch.ranAt = clock end, function()
      expect(moves()[1]).toBe("stand/backflip nw")
      expect(S.wallRaised[200]).toBeNil()
    end)
  end)
  it("our order met a wall that stands (the game's refusal, trigger 114): it is noted, and the leap goes", function()
    bardFlees(function()
      clock = clock - 0.1
      fire(ANSWER, "There is already a wall present in that direction.")
      clock = clock + 0.1
      expect(S.wallOrder).toBeNil()
    end, function()
      expect(moves()[1]).toBe("stand/leap nw")
      expect(S.wallRaised[200]).toBe("northwest")
    end)
    S.wallRaised = {}
    expect(S.onWallStands()).toBeFalse() -- no order of ours: the line names no direction
    expect(next(S.wallRaised)).toBeNil()
  end)
  it("the wall's line comes, but the move that waits takes another door: noted, and nothing is sent", function()
    bardFlees(nil, function()
      sent = {}
      S.backShort = "n"
      fire(WALL, ICE)
      expect(S.wallRaised[200]).toBe("northwest")
      expect(#sent).toBe(0)
      expect(S.mode).toBe("pull")
    end)
  end)
  it("a wall that the room showed before the order does not vouch for it", function()
    bardFlees(function() S.wallSeenAt = { [200] = clock - 60 } end, function()
      expect(moves()[1]).toBe("stand/backflip nw")
    end)
  end)
  -- v4.7.679: a tumble crosses our icewall (2026-12-07_132043, 13:18:43.376), and on a hurt leg the leap is refused.
  it("a tumble queued for a hurt leg stays when the wall rose after all; the mend makes it a leap", function()
    pulled()
    ataxia.afflictions.brokenrightleg, ataxia.afflictions.prone = true, true -- on the ground: a tumble (S._hurtWalks)
    hit("1", "0")
    expect(moves()[1]).toBe("stand/tumble nw")
    sent = {}
    fire(WALL, ICE)
    expect(S.wallRaised[200]).toBe("northwest")
    expect(#sent).toBe(0)
    gmcp.Char.Vitals.bal = "0"
    clock = clock + 0.5
    gmcpCured("brokenrightleg")
    expect(moves()[1]).toBe("stand/leap nw")
  end)
  it("no drop through a door the room does not list (S._doorListed): nothing is sent and nothing is marked as fled", function()
    pulled()
    MAP.rooms[200].exits = { south = 0 }
    hit()
    expect(#moves()).toBe(0)
    expect(S._fled).toBeNil()
    expect(S.wallRaised[200]).toBe("northwest")
  end)
  it("on ice the step out is a tumble with no wall, so there is nothing to drop", function()
    affixNext = { Tundral = true }
    pulled(true)
    expect(moves()[1]).toBe("stand/tumble nw")
    sent = {}
    expect((S._dropPullWall("LOW HP"))).toBeFalse()
    expect(#sent).toBe(0)
  end)
  it("an icewall line with no drop before it only notes the wall; outside the tower it does nothing", function()
    pulled()
    S.wallRaised = {}
    fire(WALL, ICE)
    expect(S.wallRaised[200]).toBe("northwest")
    expect(#moves()).toBe(0)
    S.wallRaised = {}
    ataxiaBasher.inMnemosyne = false
    fire(WALL, ICE)
    ataxiaBasher.inMnemosyne = true
    expect(S.wallRaised[200]).toBeNil()
  end)
  it("a wall that already stands (a later cycle: the entry is the leap alone) is not forgotten", function()
    pulled()
    fire(WALL, ICE) -- it rose; an order with no such line is forgotten (test_swarm_tactics)
    S.reset("cycle over")
    expect(S.wallRaised[200]).toBe("northwest")
    M.explore.fromRoom, M.explore.fromDir = 300, "se"
    S.retreatSpentAt, S._retreat = nil, nil
    expect(S.onTick()).toBeTrue()
    sent = {}
    S.decorate("bite 680377 camus", ";")
    expect(moves()[1]).toBe("stand/leap nw")
    sent = {}
    hit()
    expect(#moves()).toBe(0)
    expect(S.wallRaised[200]).toBe("northwest")
  end)
  it("with Maklak's Promise the wall holds them: it stays", function()
    pulled()
    mnemMaklaksPromise = true
    hit()
    expect(#moves()).toBe(0)
    expect(S.mode).toBe("wall")
  end)
end)

describe("5. 2026-12-11_101622: a lethal hit does not open a room that kills us too", function()
  -- Room 200 is the dead end (one door, south) with two lesser earth elementals; room 400 is the greater's: n, s, nw.
  -- Flees 200 at 01.612 (its biggest attack: 2337), lands in 400, and at 18.399 stands at 2717 after a vine of 4124.
  local LESSERS = { [508951] = "a lesser earth elemental", [508952] = "a lesser earth elemental" }
  local function fled(exits, lesserHit, opts)
    opts = opts or {}
    scene(15400, { south = 400 }, { [400] = { visited = true, exits = exits } }, { den = LESSERS })
    target = 508951
    affix.Blazing, affix.Volcanic = opts.blazing ~= false, opts.volcanic
    local t0 = clock
    ataxiaBasher_recordIncoming(lesserHit, "physical blunt")
    lastHp = nil
    ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 11396, 74, "11396"
    ataxiaBasher_recordIncoming(2309 * 3, "physical blunt")  -- enough of a rate to leave on
    ataxiaTemp.attackHits[#ataxiaTemp.attackHits].sum = lesserHit
    expect((S.disengage("incoming damage"))).toBeTrue()
    expect(S._fled.room).toBe(200)
    -- landed
    clock = t0 + 0.5
    MAP.current = 400
    M.explore.fromRoom, M.explore.fromDir = 200, "s"          -- what M._tacticalArm wrote at the send
    gmcp.Room.Info = { num = 400, details = { "indoors" } }
    ataxia.denizensHere = { [429834] = "a greater earth elemental" }
    ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt, ataxiaTemp.mnemRoomEnteredAt = 400, clock, clock
    target = 429834
    S.escapeCheckRoom(); S._noteLanding(); S._leftAliveWatch()
    S.state = "idle"
    if opts.unmarked then ataxiaTemp.escapeBound = nil end
    -- the greater's vines
    clock = t0 + 16.785
    ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 2717, 17, "2717"
    ataxiaBasher_incSamples = {}
    ataxiaBasher_recordIncoming(opts.here or 4124, "poison")
    S._dyingFastAt, S._lastDisengageAt, S._lastEmergencyAt = nil, nil, nil
    sent, echoes = {}, {}
  end

  it("the live flow takes another door (the mark of v4.7.676: the room was left alive)", function()
    fled({ north = 200, south = 0, northwest = 0 }, 2337)
    expect((S._lethalHit())).toBeTrue()
    expect(S._leftAlive(200)).toBeTrue()
    expect((S.disengage("incoming damage"))).toBeTrue()
    expect(moves()[1]).toBe("stand/leap nw")
  end)
  it("with the mark gone it still takes another door: 2337 and a fire tick are more than our 2717", function()
    fled({ north = 200, south = 0, northwest = 0 }, 2337, { unmarked = true })
    expect(S._leftAlive(200)).toBeFalse()
    local on, why = S._fledDeadly(200)
    expect(on).toBeTrue()
    expect(why).toBe("one attack in there took 2337 and the fire takes 770, and we have 2717")
    S.noteRoomHit(712, "fire", "", nil)                       -- no inferno line: not the tick
    ataxiaTemp.infernoLineAt = clock
    S.noteRoomHit(712, "fire", "", nil)                       -- the Blazing tick itself
    expect(select(2, S._fledDeadly(200)):find("the fire takes 712", 1, true) ~= nil).toBeTrue()
    expect((S.disengage("incoming damage"))).toBeTrue()
    expect(moves()[1]).toBe("stand/leap nw")
  end)
  it("no damage-rate alarm, the mark gone: the lethal hit still finds the other door", function()
    fled({ north = 200, northwest = 0 }, 2337, { unmarked = true })
    cfg.swarm.panicHp = 0                                     -- the health floor alone is "dying fast" too
    ataxiaBasher_incSamples = {}                              -- the vine is in the hit record, the rate window is empty
    expect((S._dyingFast())).toBeFalse()
    expect(S._escapeLastResort()).toBe("nw")
  end)
  it("with no other door we stay: no leap and no Roll Hide tumble back in, and the reason is said", function()
    fled({ north = 200 }, 2337)
    local went, why = S.disengage("incoming damage")
    expect(went).toBeFalse()
    expect(why:find("back into the room we just fled: one attack in there took 2337", 1, true) ~= nil).toBeTrue()
    mnemRollHide = true
    local dir, pwhy = S.panicTumbleReady(17, true)
    expect(dir).toBeNil()
    expect(pwhy:find("the only exit is back into the room we just fled", 1, true) ~= nil).toBeTrue()
    expect(#moves()).toBe(0)
  end)
  -- The basher's own danger check, as a round asks it: what does it do after the swarm's answer?
  it("the refusal is followed by a last stand", function()
    fled({ north = 200 }, 2337)
    expect((ataxiaBasher_dangerLevel())).toBe("shield")
    expect(has(echoes, "LAST STAND")).toBeTrue()
    expect(#moves()).toBe(0)
  end)
  it("with no stand possible we go where the biggest attack is smaller (2800 there, 9000 here, a shield breaker)", function()
    fled({ north = 200 }, 2800, { here = 9000 })
    ataxia.denizensHere[429834] = "a firestorm elemental"
    expect((S._fledDeadly(200))).toBeTrue()
    expect((ataxiaBasher_dangerLevel())).toBe("wait")
    expect(moves()[1]).toBe("stand/leap n")
    -- And the Roll Hide tumble, which S._escapeFloorWhyNot takes for a way out.
    fled({ north = 200 }, 2800, { here = 9000 })
    ataxia.denizensHere[429834] = "a firestorm elemental"
    mnemRollHide = true
    expect((S.panicTumbleReady(17, true))).toBe("n")
    -- The other way round we stay, and it says both reasons.
    fled({ north = 200 }, 2800, { here = 2750 })
    ataxia.denizensHere[429834] = "a firestorm elemental"
    local went, why = S.disengage("incoming damage")
    expect(went).toBeFalse()
    expect(why:find("no last stand (a firestorm elemental breaks shields), and this room hits no harder (2750)", 1, true) ~= nil).toBeTrue()
  end)
  it("the way back is recorded through a door the room does not have: the real only door is judged (v4.7.679)", function()
    fled({ south = 200 }, 2800, { here = 9000 })               -- the room has only "s"...
    MAP.rooms[400].edges = { north = 200 }                      -- ...and the map recorded our way in through "n"
    ataxia.denizensHere[429834] = "a firestorm elemental"
    expect(S._backDir()).toBeNil()
    expect(S._backWhyNot():find("the recorded way back is wrong", 1, true) ~= nil).toBeTrue()
    expect((S.disengage("incoming damage"))).toBeTrue()         -- no stand can hold, and 2800 is less than 9000
    expect(moves()[1]).toBe("stand/leap s")
    fled({ south = 200 }, 2337)
    MAP.rooms[400].edges = { north = 200 }                      -- a stand can hold: we stay, and no door is tried
    local went, why = S.disengage("incoming damage")
    expect(went).toBeFalse()
    expect(why:find("the last stand holds here", 1, true) ~= nil).toBeTrue()
    expect(#moves()).toBe(0)
  end)
  it("each thing that stops a stand is known to both readers (ataxiaBasher_lastStandCannot and ...Wanted)", function()
    local bars = {
      ["off"] = function() ataxiaBasher.lastStand = false end,
      ["Bravado"] = function() mnemBravado = true end,
      ["Rimewrought"] = function() mnemRimewrought = true end,
      ["a breaker"] = function() ataxia.denizensHere[1] = "a firestorm elemental" end,
      ["a passer"] = function() ataxia.denizensHere[1] = "a manifested nightmare" end,
      ["hits passed it here"] = function() ataxiaTemp.shieldPassRoom = 400 end,
      ["cooling down"] = function() ataxiaTemp.lastStandCoolUntil = clock + 5 end,
      ["prone on a bad leg"] = function() ataxia.afflictions.prone, ataxia.afflictions.brokenleftleg = true, true end,
      ["the shield is up"] = function() ataxia.defences.shield = true end,
      ["health is fine"] = function() ataxia.vitals.hp = 15000 end,
    }
    local function ask()
      fled({ north = 200 }, 2337)
      mnemBravado, mnemRimewrought, ataxiaBasher.lastStand = false, false, nil
    end
    ask()
    expect(ataxiaBasher_lastStandCannot(17)).toBeNil()
    expect((ataxiaBasher_lastStandWanted(17))).toBeTrue()
    for name, set in pairs(bars) do
      ask(); set()
      local hpp = math.floor(ataxia.vitals.hp * 100 / 15400)
      if type(ataxiaBasher_lastStandCannot(hpp)) ~= "string" then error("lastStandCannot misses: " .. name, 0) end
      if ataxiaBasher_lastStandWanted(hpp) then error("lastStandWanted misses: " .. name, 0) end
    end
    mnemBravado, mnemRimewrought, ataxiaBasher.lastStand = false, false, nil
  end)
  it("under dementia the map's key is no room number: the hits are found by the number", function()
    fled({ north = 200 }, 2337)
    S._fled.room = "dr:2,1"                                   -- what M.map.current is while the ids are invented
    expect(S._fled.num).toBe(200)
    expect((S._fledDeadly("dr:2,1"))).toBeTrue()
    S._fled.num = nil
    expect((S._fledDeadly("dr:2,1"))).toBeFalse()             -- the old record alone finds nothing
  end)
  it("THE OPPOSITE: a fled room that does not kill us stays open to a lethal hit (v4.7.514)", function()
    fled({ north = 200 }, 900, { unmarked = true })           -- 900 + 770 < 2717
    expect((S._fledDeadly(200))).toBeFalse()
    expect((S.disengage("incoming damage"))).toBeTrue()
    expect(moves()[1]).toBe("stand/leap n")
    expect(has(echoes, "LETHAL HIT")).toBeTrue()
    -- 2337 alone does not kill us: without the Blazing tick the room stays open.
    fled({ north = 200 }, 2337, { unmarked = true, blazing = false })
    expect((S._fledDeadly(200))).toBeFalse()
    -- v4.7.846: Volcanic burns like Blazing (its own tick when we saw one, else 5%).
    fled({ north = 200 }, 2337, { unmarked = true, blazing = false, volcanic = true })
    expect(select(2, S._fledDeadly(200))).toBe("one attack in there took 2337 and the fire takes 770, and we have 2717")
    ataxiaTemp.infernoLineAt = clock
    S.noteRoomHit(924, "fire", "", nil)
    expect(select(2, S._fledDeadly(200)):find("the fire takes 924", 1, true) ~= nil).toBeTrue()
    affix.Volcanic = nil
  end)
end)

-- 6. 2026-12-19 17:35:55.983 to 17:36:53.854, Bard, ripple 5: hamstrung by a Delosian guard. Thirteen `backflip s`, each refused,
-- health 90% to 16%; the one tumble went. Two lives in that ripple (docs/reviews/rca-hamstrung-righteous-fire-2026-12-21.md).
describe("6. 2026-12-19_173755: hamstrung refuses the jump, so the way out is a tumble", function()
  local HAM = TD .. "mnemosyne/160_Hamstrung_Jump_Refused.lua"
  local NO = "You can not do that with your legs in their current state."
  local FADE = "You feel the tightness in your hamstring subside, allowing free movement once again."
  local realMounted, realClass = ataxiaBasher_isMounted, gmcp.Char.Status.class
  -- Room 200 with one door, south, to the cleared room we came from. `mounted`: the saddle.
  local function guards(class, mounted)
    scene(18000, { south = 300 }, { [300] = { visited = true, exits = { north = 200 } } }, { from = 300, dir = "n" })
    gmcp.Char.Status.class = class
    ataxiaBasher_isMounted = function() return ataxiaTemp.mounted == true end
    ataxiaTemp.mounted = mounted or false
    lastHp = nil
  end
  local function tumbles() return count("queue add free tumble s") end
  local function each(fn)
    local okE, errE = pcall(fn)
    ataxiaBasher_isMounted, gmcp.Char.Status.class = realMounted, realClass
    if not okE then error(errE, 0) end
  end

  it("17:35:55.983: the first refusal gives exactly one tumble and no second backflip", function() each(function()
    guards("Bard")
    S._tacticalGo("s", "LOW HP (63%) -- retreating to recover")
    expect(moves()[1]).toBe("stand/backflip s")
    sent = {}
    clock = clock + 0.1; fire(HAM, NO)
    expect(tumbles()).toBe(1)
    expect(count("queue addclearfull free stand")).toBe(1)
    expect(S._moveWatch.verb).toBe("tumble")
    expect(has(echoes, "re-sending once as tumble s")).toBeTrue()
    local n = #sent
    fire(HAM, NO); clock = clock + 0.3; fire(HAM, NO)          -- a late line of the first jump: no second tumble
    expect(#sent).toBe(n)
    fire(TUMBLES, "You begin to tumble agilely to the south.")
    clock = clock + 2; fire(HAM, NO); prompt(9000, nil, "0"); S._checkMoveWatch()
    expect(#sent).toBe(n)                                      -- the 4 s are not disturbed
    S.onTumbleDone()
  end) end)

  it("the affliction is enough on foot, for every class: no jump is tried first; without it the fast verb", function() each(function()
    for class, verb in pairs({ Bard = "backflip", Serpent = "leap", Runewarden = "leap", Monk = "leap" }) do
      guards(class)
      expect(S.moveVerb("s")).toBe(verb)
      ataxia.afflictions.hamstrung = true
      expect(S.moveVerb("s")).toBe("tumble")
      S._tacticalGo("s", "LOW HP")
      expect(moves()[1]).toBe("stand/tumble s")
      expect(#moves()).toBe(1)
      ataxia.afflictions.hamstrung = nil
      expect(S.moveVerb("s")).toBe(verb)
    end
  end) end)

  it("a refused leap on foot is replaced the same way", function() each(function()
    guards("Serpent")
    S._tacticalGo("s", "LOW HP")
    expect(moves()[1]).toBe("stand/leap s")
    sent = {}
    fire(HAM, NO)
    expect(tumbles()).toBe(1)
  end) end)

  it("mounted: the affliction changes nothing; the line after a mountjump of ours does, until the hamstring ends", function() each(function()
    guards("Runewarden", true)
    ataxia.afflictions.hamstrung = true
    expect(S.moveVerb("s")).toBe("mountjump")
    S._tacticalGo("s", "LOW HP")
    expect(moves()[1]).toBe("stand/mountjump s")
    sent = {}
    fire(HAM, NO); fire(HAM, NO)
    expect(tumbles()).toBe(1)
    expect(S.moveVerb("s")).toBe("tumble")
    S._stopMoveWatch("test")
    fire(HAM, FADE)
    ataxia.afflictions.hamstrung = nil
    expect(S.moveVerb("s")).toBe("mountjump")
    -- A refusal on foot says nothing about the saddle.
    guards("Runewarden", false)
    S._tacticalGo("s", "LOW HP"); fire(HAM, NO)
    ataxiaTemp.mounted = true
    expect(S.moveVerb("s")).toBe("mountjump")
  end) end)

  it("17:37:43.368: the hamstring ends while the tumble waits for balance: the backflip again, once", function() each(function()
    for _, how in ipairs({ "gmcp", "line", "prompt" }) do
      guards("Bard")
      gmcp.Char.Vitals.bal = "0"
      ataxia.afflictions.hamstrung = true
      S._tacticalGo("s", "LOW HP")
      expect(moves()[1]).toBe("stand/tumble s")
      sent = {}
      prompt(9000, nil, "0")
      expect(#moves()).toBe(0)
      ataxia.afflictions.hamstrung = nil
      if how == "gmcp" then gmcpCured("hamstrung") elseif how == "line" then fire(HAM, FADE) else prompt(9000, nil, "0") end
      expect(moves()[1]).toBe("stand/backflip s")
      prompt(9000, nil, "0"); fire(HAM, FADE)
      expect(#moves()).toBe(1)
    end
  end) end)

  it("a tumble that has started is never cancelled when the hamstring ends", function() each(function()
    guards("Bard")
    gmcp.Char.Vitals.bal = "0"
    ataxia.afflictions.hamstrung = true
    S._tacticalGo("s", "LOW HP")
    fire(ANSWER, RUNS)
    fire(TUMBLES, "You begin to tumble agilely to the south.")
    sent = {}
    gmcpCured("hamstrung"); fire(HAM, FADE); prompt(9000, nil, "0")
    expect(#sent).toBe(0)
    S.onTumbleDone()
    -- A tumble begins while the watch still names our jump: the late refusal takes nothing down.
    guards("Bard")
    S._tacticalGo("s", "LOW HP")
    fire(TUMBLES, "You begin to tumble agilely to the south.")
    sent = {}
    fire(HAM, NO)
    expect(#sent).toBe(0)
    expect(S._moveWatch.lost).toBeNil()
    S.onTumbleDone()
  end) end)

  it("the memory of the line ends after 10 s, and with the ripple", function() each(function()
    guards("Bard")
    S._tacticalGo("s", "LOW HP"); fire(HAM, NO)
    S._stopMoveWatch("test")
    clock = clock + 9.9; expect(S.moveVerb("s")).toBe("tumble")
    clock = clock + 0.2; expect(S.moveVerb("s")).toBe("backflip")
    S._tacticalGo("s", "LOW HP"); fire(HAM, NO)
    expect(ataxiaTemp.swarmHamRefused ~= nil).toBeTrue()
    S.onRipple()
    expect(ataxiaTemp.swarmHamRefused).toBeNil()
  end) end)

  it("the line of another command, or after a walk, proves nothing about a jump of ours", function() each(function()
    guards("Bard")
    fire(HAM, NO)
    expect(#sent).toBe(0)
    S._watchMove("s", function() end, nil)
    fire(HAM, NO)
    expect(#sent).toBe(0)
    expect(ataxiaTemp.swarmHamRefused).toBeNil()
    expect(S.moveVerb("s")).toBe("backflip")
  end) end)

  it("our own wall on the door: the refused leap is lost with its reason, and another door is taken", function() each(function()
    guards("Serpent")
    MAP.rooms[200].exits.east = 400
    MAP.rooms[400] = { visited = true, exits = { west = 200 } }
    S.wallRaised[200] = "south"
    ataxia.afflictions.hamstrung = true
    expect(S.moveVerb("s")).toBe("leap")                       -- the affliction alone changes nothing at a wall
    expect((S._clearedDoor("s"))).toBe("s")
    S._tacticalGo("s", "LOW HP")
    sent = {}
    fire(HAM, NO)
    expect(#sent).toBe(0)
    expect(S._moveWatch.lost).toBe("the game refused the leap; our icewall blocks the tumble")
    echoes = {}
    fire(HAM, NO)
    expect(#echoes).toBe(0)                                    -- said once
    expect((S._clearedDoor("s"))).toBe("e")
    MAP._lastArrival = nil
    M._inbound = function() return 300, "north" end            -- our move waits: the way back is the walled door
    M.explore.fromRoom, M.explore.fromDir = 200, "s"
    local back = S._backDir()
    M._inbound = nil
    expect(back).toBeNil()
  end) end)

  it("a pull that mountjumps our own wall owns the refusal too", function() each(function()
    guards("Runewarden", true)
    S.state, S.mode, S.swarmRoom, S.backShort, S.backLong = "pulling", "wall", 200, "s", "south"
    S.wallRaised[200], ataxiaTemp.swarmPullDir = "south", "s"
    local realVerb = ataxiaBasher_mountVerb
    ataxiaBasher_mountVerb = function() return "mountjump" end
    local okP, errP = pcall(S._pullNoSwing, "no swing", true)
    ataxiaBasher_mountVerb = realVerb
    if not okP then error(errP, 0) end
    expect(moves()[1]).toBe("stand/mountjump s")
    fire(HAM, NO)
    expect((S._jumpRefused())).toBeTrue()
    expect(S._moveWatch.lost).toBe("the game refused the mountjump; our icewall blocks the tumble")
    S.reset("test end")
  end) end)

  it("hamstrung on foot raises no wall of ours: a leap over it would be refused", function() each(function()
    guards("Serpent")
    S.state, S.mode, S.swarmRoom, S.backShort, S.backLong = "pulling", "wall", 200, "s", "south"
    ataxia.afflictions.hamstrung = true
    local cmds = S._escapeCmds()
    expect(#cmds).toBe(1)
    expect(cmds[1]).toBe("s")                                  -- a walk goes ("You slowly hobble east.")
    expect(S.wallRaised[200]).toBeNil()
    -- An escape under Maklak's Promise walks (v4.7.860), on the ground it sends the tumble; never the wall.
    mnemMaklaksPromise = true
    S.state, S.mode, S._escaping = "pulling", "wall", true
    S._tacticalGo("s", "LOW HP")
    expect(moves()[1]).toBe("stand/s")
    ataxia.afflictions.prone = true
    sent = {}
    S._tacticalGo("s", "LOW HP")
    expect(moves()[1]).toBe("stand/tumble s")
    expect((S._escapeWall("s"))).toBeFalse()
  end) end)

  it("the way back in is no tumble: it walks, and a re-send walks too", function() each(function()
    guards("Bard")
    ataxia.afflictions.hamstrung = true
    MAP.rooms[300].exits.north, MAP.current = 200, 300
    S.state, S.swarmRoom, S.funnelRoom, S.fwdShort, S.backShort = "reenter", 200, 300, "n", "s"
    expect(S.moveVerb("n")).toBe("backflip")
    expect((S._reentryWalks("n", "backflip"))).toBeTrue()
    S._moveResendCarry = 1
    local again = S._reentryWalks("n", "backflip")
    ataxia.afflictions.hamstrung = nil
    local jump = S._reentryWalks("n", "backflip")
    S._moveResendCarry = nil
    expect(again).toBeTrue()
    expect(jump).toBeFalse()
    -- Out of that room by the same door it is an escape again.
    ataxia.afflictions.hamstrung = true
    S.state = "pulling"
    expect(S.moveVerb("n")).toBe("tumble")
    S.reset("test end")
  end) end)
end)

end)

-- Restore every global this file replaced or made.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
