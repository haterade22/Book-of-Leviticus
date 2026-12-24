-- test_panic_take_back_2026_12_15.lua -- a panic tumble that health no longer needs is taken back (009 S._panicTakeBack).
-- Three times in one ripple 36 (2026-12-15, Runewarden, one lesser water elemental in the room) DYING FAST queued the Roll
-- Hide tumble off balance, a sip healed us before the balance came, and the tumble ran: 6.2 s without balance in the next
-- room. Two of them are death replays (replay/scenarios/2026-12-15_100638.lua and _100759.lua). This file plays the third
-- (10:12:24 to 10:12:32, the raw wade record's own times, health and `Health lost:` amounts), every case that must
-- keep the tumble, and the race that our clear can lose. Live-check rows 170 to 172.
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
-- Every send raises sysDataSendRequest, as in Mudlet: the handlers are the ones the real files register.
local onSend = {}
registerAnonymousEventHandler = function(ev, fn) if ev == "sysDataSendRequest" then onSend[#onSend + 1] = fn end return #onSend end
killAnonymousEventHandler = function() end
send = function(c)
  sent[#sent + 1] = tostring(c)
  for _, fn in ipairs(onSend) do fn("sysDataSendRequest", tostring(c)) end
end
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
load(SCR .. "basher/013_Mounts.lua")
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
local ANSWER, TUMBLES = TD .. "mnemosyne/114_Escape_Move_Answer.lua", TD .. "misc_alerts/004_We're_tumbling.lua"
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

-- The third fight. { second, health, the hits printed with it }; max 13089. The tumble was queued at 30.427 (72%).
local LOG = {
  { 24.882, 13089 }, { 26.849, 9334, { 3755 } }, { 26.896, 11791 }, { 27.302, 11240, { 551 } }, { 28.861, 9553, { 1687 } },
  { 30.427, 9535 }, { 30.853, 10205, { 841 } },
}
local HEALED = { 31.493, 12820 }           -- 0.82 s before the balance: the tumble began at 32.315
local MOB = { [335789] = "a lesser water elemental" }
local t0
-- Plays the log up to the last prompt before the sip: the tumble waits in the queue. `setup` runs before the first prompt.
local function panicked(setup)
  scene(13089, { south = 201 }, { [201] = { visited = true, exits = { north = 200 } } }, { den = MOB })
  mnemRollHide = true
  target = 335789
  t0 = clock
  ataxiaTemp.mnemRoomEnteredAt = t0 + 24.880
  if setup then setup() end
  lastHp = 13089
  for _, r in ipairs(LOG) do clock = t0 + r[1]; prompt(r[2], r[3], "0", "1") end
  if moves()[1] ~= "stand/tumble s" or S.state ~= "recovering" then
    error("the panic did not queue its tumble: " .. tostring(moves()[1]) .. ", state " .. tostring(S.state), 0)
  end
  return #sent
end
local function heal(hp) clock = t0 + HEALED[1]; prompt(hp or HEALED[2], nil, "0", "1") end
local CLEAR = "clearqueue free"

describe("healed before the tumble went: it is taken back", function()
  it("10:12:31.493, 97%: the free queue is cleared, 0.82 s before the tumble ran", function()
    panicked()
    expect(count(CLEAR)).toBe(0)                       -- not at 78% (30.853)
    heal()
    expect(count(CLEAR)).toBe(1)
    expect(sent[#sent]).toBe(CLEAR)
    expect(has(echoes, "healed before the tumble went")).toBeTrue()
  end)
  it("nothing of the panic is left: the attacks go, no retreat is spent, no escape of ours waits", function()
    panicked(function() S._lastPanicAt = nil end)
    expect(ataxiaTemp.swarmHold).toBe(true)
    heal()
    expect(S.state).toBe("idle")
    expect(ataxiaTemp.swarmHold).toBeNil()
    expect(ataxiaTemp.escapeMode).toBeNil()
    expect(S._retreat).toBeNil()
    expect(S._moveWatch).toBeNil()
    expect(S._lastPanicAt).toBeNil()
    expect(S._retreatSpent()).toBeFalse()
    expect((ataxia_escapeOwnsEq())).toBeFalse()
    expect(S._escapeBoundState().rooms[200].armed).toBeFalse()
    expect(S._leftAlive(200)).toBeFalse()
  end)
  -- Review of 0103825a4: the panic's room record (ataxiaTemp.mnemPanicFrom, 009 S._backInPanicRoom) goes back to the panic before it,
  -- through the real path (S._maybePanic, then S._panicTakeBack on the healed prompt), not only through S._undoPanic.
  it("the room record of the panic goes back to the panic before it", function()
    local older
    panicked(function()
      older = { room = 199, away = true, num = 199, ripple = 48, at = clock - 60 }
      ataxiaTemp.mnemPanicFrom = older
    end)
    expect(ataxiaTemp.mnemPanicFrom.room).toBe(200) -- the tumble's own record while it waits
    heal()
    expect(count(CLEAR)).toBe(1)
    expect(ataxiaTemp.mnemPanicFrom).toBe(older)
  end)

  it("the memory of the old hits does not queue the tumble again on the next prompt", function()
    panicked(); heal()
    clock = t0 + 31.9; prompt(12820, nil, "0", "1")
    clock = t0 + 34.2; prompt(12820, nil, "0", "1")     -- past the 2 s emergency cooldown, inside the 8 s memory
    expect(#moves()).toBe(1)
    expect(S.state).toBe("idle")
  end)
  it("the next real alarm panics again at once: the 10 s panic cooldown is not spent", function()
    panicked(); heal()
    clock = t0 + 32.6; prompt(8800, { 4020 }, "0", "1")
    clock = t0 + 33.0; prompt(7100, { 1700 }, "0", "1")
    clock = t0 + 33.2; prompt(7100, nil, "0", "1")
    expect(#moves()).toBe(2)
    expect(S.state).toBe("recovering")
  end)
  it("the room's panic count goes back too (the sweep holds a door after two)", function()
    local old = M._notePanicRoom
    M._notePanicRoom = function(n) local t = ataxiaTemp.mnemPanicRooms or {}; ataxiaTemp.mnemPanicRooms = t; t[n] = (t[n] or 0) + 1 end
    panicked()
    local during = ataxiaTemp.mnemPanicRooms[200]
    heal()
    M._notePanicRoom = old
    expect(during).toBe(1)
    expect(ataxiaTemp.mnemPanicRooms[200]).toBe(0)
  end)
end)

describe("every case that keeps the tumble", function()
  local realExemption = S._spentExemption
  -- `reason`: the refusal's own words, so no case passes on another one's gate.
  local function kept(name, reason, setup, hp, early)
    it(name, function()
      panicked(early)
      if setup then setup() end
      heal(hp)
      local _, why = S._panicTakeBack()
      expect(count(CLEAR)).toBe(0)
      expect(S.state).toBe("recovering")
      expect(tostring(why):find(reason, 1, true) ~= nil and reason or tostring(why)).toBe(reason)
    end)
  end
  kept("two denizens (the Dyissan death: dying fast outlives one heal)", "not one denizen", function()
    ataxia.denizensHere = { [335789] = "a lesser water elemental", [335841] = "a lesser water elemental" } end)
  kept("no denizen in the list", "not one denizen", function() ataxia.denizensHere = {} end)
  kept("84%: under the bar for a fight", "not fit yet", nil, 11000)
  kept("an affliction we did not cure", "not fit yet", function() ataxia.afflictions.asthma = true end)
  kept("recklessness: the health we read is not ours", "our health is hidden", function() ataxia.afflictions.recklessness = true end)
  kept("we bleed for 5,200: health alone is not healed", "we bleed", function() ataxia.vitals.bleed = 5200 end)
  kept("two of its biggest attacks would kill us", "two of its biggest attacks", function()
    clock = t0 + 31.0; ataxiaTemp.attackHits[#ataxiaTemp.attackHits + 1] = { last = clock - 20, first = clock - 20, sum = 6500, room = 200 } end)
  kept("no attack on record", "no attack on record", function() ataxiaTemp.attackHits = {} end)
  kept("still dying fast", "still dying fast", function() clock = t0 + 31.4; ataxiaBasher_recordIncoming(5000, "cold") end)
  kept("Echo of Nemuritoaure held", "Echo of Nemuritoaure", function() mnemNemuritoaure = true end)
  kept("standing in lava", "standing in lava", function() M.roomLava = function() return true end end)
  M.roomLava = nil
  kept("the queue already ran the move", "the tumble is under way", function() S._moveWatch.ranAt = clock end)
  kept("the one retreat was spent: this tumble went on an exemption", "no tumble of a rate alarm waits", nil, nil, function()
    S.retreatSpentAt = clock
    S._spentExemption = function() return "arms", "both arms out" end end)
  S._spentExemption = realExemption

  it("the balance is back on this very prompt: the queue runs the tumble now", function()
    panicked()
    clock = t0 + HEALED[1]; prompt(HEALED[2], nil, "1", "1")
    expect(count(CLEAR)).toBe(0)
  end)
  it("our health is hidden (Bravado): an estimate takes nothing back", function()
    panicked()
    local old = ataxia_healthHidden
    ataxia_healthHidden = function() return true end
    heal()
    ataxia_healthHidden = old
    expect(count(CLEAR)).toBe(0)
  end)
  it("a lock is forming", function()
    panicked()
    local old = S._lockStage
    S._lockStage = function() return 2, "PRE-LOCK" end
    heal()
    S._lockStage = old
    expect(count(CLEAR)).toBe(0)
  end)
  it("we came in a second ago: the list can be the old room's", function()
    panicked(); ataxiaTemp.mnemRoomEnteredAt = t0 + HEALED[1] - 1
    heal()
    expect(count(CLEAR)).toBe(0)
  end)
  it("the panic FLOOR queued it: a health panic is never taken back", function()
    scene(13089, { south = 201 }, { [201] = { visited = true, exits = { north = 200 } } }, { den = MOB })
    mnemRollHide = true
    t0 = clock; ataxiaTemp.mnemRoomEnteredAt = t0; lastHp = 13089
    clock = t0 + 3; prompt(4000, { 2500 }, "0", "1")    -- 30%
    expect(moves()[1]).toBe("stand/tumble s")
    clock = t0 + 12; prompt(12820, nil, "0", "1")
    expect(count(CLEAR)).toBe(0)
    expect(S.state).toBe("recovering")
  end)
end)

describe("the review of 78f5febf: the player's own moves, the price, the known blow", function()
  it("ESCAPE pressed while the tumble waits: the tumble stays, also when we are healed", function()
    panicked()
    S.playerOut()
    expect(has(echoes, "is already on its way, and it stays")).toBeTrue()
    heal()
    expect(count(CLEAR)).toBe(0)
    expect(S.state).toBe("recovering")
    expect(#moves()).toBe(1)
  end)
  it("ESCAPE after the landing says what it said before", function()
    panicked()
    MAP.current = 201; S._noteLanding()
    S.playerOut()
    expect(has(echoes, "already out and healing")).toBeTrue()
  end)
  it("a click on the map (the real MAP.walkTo): its steps are not cleared", function()
    panicked()
    local src = io.open(SCR .. "mnemosyne/006_Ripple_Map_Window.lua", "rb"):read("*a"):gsub("\r\n", "\n")
    local body = src:match("(function MAP%.walkTo%(num%).-\nend)\n")
    setfenv(assert(loadstring("local MAP = ...\n" .. body)), _G)(MAP)
    MAP.path = function() return { "s" } end
    MAP.walkTo(201)
    MAP.path, MAP.walkTo = nil, nil
    expect(sent[#sent]).toBe("queue addclear free s")
    heal()
    expect(count(CLEAR)).toBe(0)
    expect(S.state).toBe("recovering")
  end)
  it("a refused jump sent again for a mount (the real 013): it is not cleared", function()
    panicked()
    gmcp.Room.Info.num = 200
    ataxiaTemp.lastJump = { verb = "leap", dir = "s", at = clock, room = 200 }
    expect(ataxiaBasher_jumpRefusedMounted()).toBeTrue()
    expect(moves()[2]).toBe("stand/mountjump s")
    heal()
    expect(count(CLEAR)).toBe(0)
  end)
  it("a DIAGNOSE in the free queue and an attack queue do not keep the tumble", function()
    panicked()
    send("queue add free diagnose"); send("queue add freestand wield shield")
    heal()
    expect(count(CLEAR)).toBe(1)
  end)
  it("two blows alone leave us standing, with the bleeding and the fire tick they do not", function()
    -- 12820 health, two blows of 6000: 820 left.
    local function blow() ataxiaTemp.attackHits[#ataxiaTemp.attackHits + 1] = { last = t0 + 20, at = t0 + 20, sum = 6000, room = 200 } end
    panicked(); blow(); heal()
    expect(count(CLEAR)).toBe(1)
    panicked(); blow(); ataxia.vitals.bleed = 820; heal()
    expect(count(CLEAR)).toBe(0)
    panicked(); blow(); affix.Blazing = true                       -- 5% of 13089 is 655: 165 left
    heal()
    expect(count(CLEAR)).toBe(1)
    panicked(); blow(); affix.Blazing = true
    ataxiaTemp.mnemInfernoTick = { ripple = 48, amount = 820 }
    heal()
    expect(count(CLEAR)).toBe(0)
    panicked(); blow(); affix.Volcanic = true                      -- v4.7.846: the same fire
    ataxiaTemp.mnemInfernoTick = { ripple = 48, amount = 820 }
    heal()
    expect(count(CLEAR)).toBe(0)
  end)
  it("the kind's known blow counts when it is larger than this room's", function()
    local old = M.magiKite
    M.magiKite = { knownBlow = function(key) return key:find("water elemental", 1, true) and 6500 or nil, 48 end }
    panicked(); heal()
    M.magiKite = old
    expect(count(CLEAR)).toBe(0)
  end)
end)

describe("the race: the clear reaches the game after the balance", function()
  it("the tumble begins all the same: the recovery, the hold and the retreat are back before we land", function()
    panicked(); heal()
    clock = t0 + 31.7
    fire(ANSWER, "[System]: Running queued free command: LVMOVE")
    fire(TUMBLES, "You begin to tumble agilely to the south.")
    expect(S.state).toBe("recovering")
    expect(S.recoverGround).toBe(true)
    expect(ataxiaTemp.swarmHold).toBe(true)
    expect(ataxiaTemp.escapeMode).toBe(true)
    expect(S._lastPanicAt).toBe(clock)
    expect(sent[#sent]).toBe("cq all")                  -- our attack round must not run where we land
    MAP.current = 201; S._noteLanding()
    expect(S._retreatSpent()).toBeTrue()
  end)
  it("a tumble of the player 3 s later is his own", function()
    panicked(); heal()
    clock = t0 + HEALED[1] + 3
    fire(TUMBLES, "You begin to tumble agilely to the south.")
    expect(S.state).toBe("idle")
  end)
  it("the explorer off (the second death): the basher's panic is taken back on our prompt, its recovery clock ends", function()
    scene(13089, { south = 201 }, { [201] = { visited = true, exits = { north = 200 } } }, { den = MOB })
    mnemRollHide, M.explore.on, lastHp, t0 = true, false, 13089, clock
    ataxiaTemp.mnemRoomEnteredAt = t0 + 24.880
    for _, r in ipairs(LOG) do
      clock = t0 + r[1]; prompt(r[2], r[3], "0", "1")
      if r[1] == 30.427 then expect((S.panicFirst(72))).toBeTrue() end
    end
    expect(S.state).toBe("recovering")
    expect(ataxiaTemp.handRecoverT).toBe(1)
    heal()
    M.explore.on = true
    expect(count(CLEAR)).toBe(1)
    expect(S.state).toBe("idle")
    expect(ataxiaTemp.handRecoverT).toBeNil()
  end)
end)

end)

-- Restore every global this file replaced or made.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
