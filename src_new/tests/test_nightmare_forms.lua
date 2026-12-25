-- test_nightmare_forms.lua -- the nightmare forms trigger and its reaction (the maintainer, 2026-12-14: "build the
-- nightmare forms trigger"). Trigger mnemosyne/143, handler mnemosyne/009 S.onSpawnFormed.
--
-- The lines, verbatim from the death records of our own client (<profile>/wades/deaths/, not filed in kb/raw):
--   2026-12-14_154419.txt, 15:44:04.473: the form line. It came to us in 69942 while the nightmare formed in 70035:
--     our damage over time killed the razer we had left there ("Damage dealt: 558 (psychic)." 04.464, "You have
--     slain a muscular angelic razer." 04.470); 69942's look at 04.074 has no denizen; 70035 at 11.291: "The corpse
--     of a muscular angelic razer is crumpled on the ground here ... A manifested nightmare drifts here".
--   2026-12-03_103733.txt, 10:33:49.670: the walk-in line.
--   2026-12-14_154419.txt, 15:44:11.291: the room-list sentence (must NOT fire the trigger).
-- Room ids and denizen ids are the record's rooms and test values.
--
-- REAL code: basher/001, mnemosyne/008, 009 and trigger 143. One shared Lua state: every global is restored at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/143_Nightmare_Forms.lua"
local TRIG_AWAY = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/144_Slain_Away.lua"
-- 2026-12-14_154419.txt 15:44:04.470 (the kill in 70035 while we stood in 69942) and 2026-12-10_133835.txt 13:35:44.645
local L_SLAIN_AWAY = "You have slain a muscular angelic razer."
local L_SLAIN_HERE = "You have slain an haruspex of Life, retrieving the corpse."
local L_FORM = "A twisted nightmare forms in the wake of fresh death, nebulous dreamflames giving way to a haunting melody."
local L_WALK = "Pale vapour spills across the ground as a manifested nightmare drifts silently into view."
local L_LIST = "The stars twinkle in the clear night sky. The ground is slick with ice. There are 2 lightwalls here. The corpse of a "
  .. "muscular angelic razer is crumpled on the ground here, mangled almost beyond recognition. A towering angelic razer "
  .. "stands motionlessly here. A manifested nightmare drifts here, a mass of tormented faces bound within pale ectoplasm."
local RAZER, NIGHTMARE = "a muscular angelic razer", "a manifested nightmare"
local MAX = 13108
local WAIT_ROOM, SWARM_ROOM = 69942, 70035

local clock = 50000
getEpoch = function() return clock end
local echoes, decisions, sends = {}, {}, {}
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
function leviEcho(_, m) echoes[#echoes + 1] = tostring(m) end
cecho = function() end
send = function(c) sends[#sends + 1] = tostring(c) end
expandAlias = function() end
tempTimer = function() return 1 end
killTimer = function() end
ataxia_decision = function(sys, action, why) decisions[#decisions + 1] = { sys = sys, action = action, why = why } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
mmp = { speedWalkCounter = 0, paused = false, pause = function() end }

gmcp = { Room = { Info = { area = "", num = WAIT_ROOM, details = { "indoors" } } },
         Char = { Status = { class = "Serpent" }, Vitals = { hp = MAX, maxhp = MAX, bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";", sipping = {}, defences = { current = "" } },
           vitals = { hpp = 100, hp = MAX, maxhp = MAX, mp = 7788, maxmp = 7788, rage = 0 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = false, inMnemosyne = true, targetList = {}, noShieldBreak = { mobs = {} } }
ataxiaTemp = {}
bashStats = {}

local cfg = { swarm = { enabled = true, threshold = 3 } }
ataxia.mnemosyne = {
  map = { current = WAIT_ROOM, rooms = {} }, run = { ripple = 40, active = true },
  explore = { on = true, lavaRooms = {}, lavaEdges = {} },
  _cfg = function() return cfg end,
  _scheduleTick = function() end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  _quiet = function() return false end,
}

local function load(path)
  local okL, errL = pcall(dofile, path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
load(SCR .. "basher/001_Bashing_Functions.lua")
load(SCR .. "mnemosyne/008_Explorer.lua")
load(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
local M = ataxia.mnemosyne
local S = M.swarm

local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end
local function lastDecision() return decisions[#decisions] or {} end
local function fire(text, path)
  local caps = {}
  if path == TRIG_AWAY then caps = { text:match("^You have slain (.+)%.$") } end
  line, matches = text, { text, unpack(caps) }
  local okT, errT = pcall(dofile, path or TRIG)
  line, matches = nil, nil
  if not okT then error(errT, 0) end
end

-- The 15:44 situation: the hit and run left the two razers of 70035 and waits in 69942, whose list is empty.
local function nextDoor()
  clock = clock + 100
  echoes, decisions, sends = {}, {}, {}
  ataxiaTemp = {}
  ataxia.denizensHere = {}
  M.map.current = WAIT_ROOM
  gmcp.Room.Info.num = WAIT_ROOM
  M.run = { ripple = 40, active = true }
  S.state, S.swarmRoom, S.funnelRoom, S.funnelAt = "funnel", SWARM_ROOM, WAIT_ROOM, clock - 0.4
  S.entrySnap = {}
  S.flying = nil
  target = nil
  S._hitRun = { room = SWARM_ROOM, count = 2, kinds = { "muscular angelic razer", "muscular angelic razer" },
                at = clock - 3, landedAt = clock - 0.4 }
end

local ok, err = pcall(function()

describe("trigger 143: the lines it reads", function()
  local pats = TL.patterns(TRIG)
  it("the form line and the walk-in line match its patterns", function()
    expect(TL.anyMatches(pats, L_FORM)).toBeTrue()
    expect(TL.anyMatches(pats, L_WALK)).toBeTrue()
  end)
  it("the room list's 'A manifested nightmare drifts here' does not", function()
    expect(TL.anyMatches(pats, L_LIST)).toBeFalse()
  end)
  it("each line is one row of the server's wrap", function()
    expect(#TL.wrap(L_FORM, 118)).toBe(1)
    expect(#TL.wrap(L_WALK, 118)).toBe(1)
  end)
end)

describe("S.onSpawnFormed: where the nightmare is", function()
  it("15:44:04.473: the form line next door is counted in the room the hit and run waits to go back into", function()
    nextDoor()
    fire(L_FORM)
    local hr = S._hitRun
    expect(hr ~= nil).toBeTrue()
    expect(hr.count).toBe(3)
    local n = 0
    for _, k in ipairs(hr.kinds) do if k == "manifested nightmare" then n = n + 1 end end
    expect(n).toBe(1)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
    expect(ataxiaTemp.mnemSpawnFormed.cur).toBe(WAIT_ROOM)
    expect(ataxiaTemp.mnemSpawnFormed.how).toBe("formed")
    expect(lastDecision().action).toBe("count")
    expect(has(lastDecision().why, "the line comes to the killer")).toBeTrue()
    -- the echo the live-check row 119 proof pattern reads (docs/live-checks-proof.json)
    expect(has(lastDecision().why, "a manifested nightmare formed in room 70035 (")).toBeTrue()
    expect(#sends).toBe(0)                                     -- no panic, no escape, no move: state only
    expect(S.state).toBe("funnel")
  end)

  it("the round price of that room has three denizens now", function()
    nextDoor()
    fire(L_FORM)
    local _, n = S._roomRound(S._hitRun.kinds, S._hitRun.count, true)
    expect(n).toBe(3)
  end)

  it("in the swarm room itself the live list counts it (no double count)", function()
    nextDoor()
    M.map.current, gmcp.Room.Info.num = SWARM_ROOM, SWARM_ROOM
    ataxiaTemp.denizensRoom = SWARM_ROOM
    ataxia.denizensHere = { [247953] = RAZER, [505517] = NIGHTMARE }
    S.state = "idle"
    fire(L_FORM)
    expect(S._hitRun.count).toBe(2)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
  end)

  it("a room an escape left alive keeps its mark after the kill cleared it", function()
    nextDoor()
    ataxiaTemp.escapeBound = { ripple = 40, rooms = { [SWARM_ROOM] = { armed = true, leftLanded = true, leftId = 247952, leftCount = 1 } } }
    S.onSlain(247952)                                           -- 04.470: the kill clears the mark
    expect(S._leftAlive(SWARM_ROOM)).toBeFalse()
    ataxiaTemp.mnemLeftRooms = { ripple = 40, rooms = { [SWARM_ROOM] = { at = 0, ids = {} } } }
    fire(L_FORM)
    expect(S._leftAlive(SWARM_ROOM)).toBeTrue()
    expect(ataxiaTemp.mnemLeftRooms.rooms[SWARM_ROOM].spawned).toBeTrue() -- S._stayedIn: then nobody of that room is taken for gone
    -- A room that a pull or a hit and run left has no mark of an escape: the nightmare is noted in there all the same.
    ataxiaTemp.escapeBound = nil
    ataxiaTemp.mnemLeftRooms = { ripple = 40, rooms = { [SWARM_ROOM] = { at = 0, ids = {} } } }
    S.onSpawnFormed("formed")
    expect(ataxiaTemp.mnemLeftRooms.rooms[SWARM_ROOM].spawned).toBeTrue()
    ataxiaTemp.escapeBound = { ripple = 40, rooms = { [SWARM_ROOM] = { armed = true, leftLanded = true, leftId = "spawn", leftCount = 1 } } }
    S.onSlain(505517)                                           -- the nightmare's own id does not clear it
    expect(S._leftAlive(SWARM_ROOM)).toBeTrue()
  end)

  it("nowhere to put it: a note with its reason, nothing changed", function()
    nextDoor()
    S._hitRun, S.state, S.swarmRoom = nil, "idle", nil
    local okH, did, why = pcall(S.onSpawnFormed, "formed")
    expect(okH).toBeTrue()
    expect(did).toBeFalse()
    expect(has(why, "not known")).toBeTrue()
    expect(lastDecision().action).toBe("note")
  end)
end)

-- The Opus review of the first version (2026-12-14): the room was a guess from our room list. It is the VICTIM's room:
-- the slain line comes first (04.470, then the form line at 04.473), and S.onSlain(id) (trigger 340) stamps the id.
describe("S.onSpawnFormed: placed by the victim", function()
  it("a kill next door with a follower here: the spawn is next door, not here", function()
    nextDoor()
    S._hitRun.seen = { [247952] = true }                        -- the razer we hit in 70035
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [600001] = RAZER }                   -- a follower in the waiting room
    S.onSlain(247952)                                             -- our damage over time kills the one next door
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "victim: 247952 was in the room the hit and run left")).toBeTrue()
    expect(S._hitRun.count).toBe(2)                               -- the victim out, the nightmare in
  end)

  it("the last follower killed here, already gone from the list: the spawn is here, the wait is over", function()
    nextDoor()
    S._hitRun.seen = { [247952] = true }
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [600001] = RAZER }
    S._noteRoomIds()                                              -- the prompt before the kill (S.onVitals)
    ataxia.denizensHere = {}                                      -- Char.Items.Remove came before the slain line
    S.onSlain(600001)
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "victim: 600001 was in our room's list")).toBeTrue()
    expect(S._hitRun).toBeNil()
    expect(lastDecision().action).toBe("fight here")
  end)

  -- 2026-12-24: the corpse's id. Two of 70035 followed us; one dies while our target is the other. The Remove, a prompt, the line, the form line.
  it("one of two followers killed here, a prompt between its Remove and the line: the spawn is here", function()
    nextDoor()
    S._hitRun.seen = { [600001] = true, [600002] = true }
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [600001] = RAZER, [600002] = RAZER }
    S._noteRoomIds()
    ataxia.denizensHere = { [600002] = RAZER }
    S._noteRoomIds()
    S.onSlain(600001, RAZER, nil, true)
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "victim: 600001 was in our room's list")).toBeTrue()
    expect(S._hitRun).toBeNil()
  end)

  it("a kill more than 1 s before the form line does not place it: the guess, said", function()
    nextDoor()
    S._hitRun.seen = { [247952] = true }
    S.onSlain(247952)
    clock = clock + 2
    fire(L_FORM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "guess:")).toBeTrue()
  end)

  it("the room's count at the last pull grows too, for the ordinary way back in", function()
    nextDoor()
    S.entrySnap[SWARM_ROOM] = { n = 2, id = 247952, hp = 12, g = 0 }
    fire(L_FORM)
    expect(S.entrySnap[SWARM_ROOM].n).toBe(3)
  end)

  it("a nightmare in the list of the room we LEFT is not 'here'", function()
    nextDoor()
    ataxiaTemp.denizensRoom = SWARM_ROOM                          -- Room.Info is 69942, the List still 70035's
    ataxia.denizensHere = { [505517] = NIGHTMARE }
    expect(S._nightmareListedHere()).toBeFalse()
    ataxiaTemp.denizensRoom = WAIT_ROOM
    expect(S._nightmareListedHere()).toBeTrue()
  end)
end)

-- The Gemini review (2026-12-14).
describe("S.onSpawnFormed: the Gemini review", function()
  it("trigger 144 reads the kill in another room; 340's corpse line is skipped", function()
    local pats = TL.patterns(TRIG_AWAY)
    expect(TL.anyMatches(pats, L_SLAIN_AWAY)).toBeTrue()
    nextDoor()
    target = 247952
    fire(L_SLAIN_HERE, TRIG_AWAY)
    expect(ataxiaTemp.mnemLastSlain).toBeNil()
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    expect(ataxiaTemp.mnemLastSlain.id).toBe(247952)
    expect(ataxiaTemp.mnemLastSlain.key).toBe("muscular angelic razer")
  end)

  it("a kill elsewhere while our target stands here: the victim is not known", function()
    nextDoor()
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [600001] = RAZER }
    target = 600001
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    expect(ataxiaTemp.mnemLastSlain).toBeNil()
  end)

  -- The Opus review of b0594b4e (its scratch test): the basher's `target` is not cleared after a kill, so the target of an
  -- away kill can be a follower we killed HERE before. It found `place=69942 why=victim: 700001 was in our room's list`.
  it("a follower killed here, then a kill next door: the stale target is no victim, the spawn is next door", function()
    nextDoor()
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [700001] = RAZER }                    -- a follower in the waiting room
    S._noteRoomIds()                                              -- the prompt (S.onVitals)
    target = 700001
    S.onSlain(700001, RAZER)                                      -- killed here (trigger 340, the corpse line)
    ataxia.denizensHere = {}
    clock = clock + 5
    fire(L_SLAIN_AWAY, TRIG_AWAY)                                 -- our damage over time, next door; target still 700001
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "guess:")).toBeTrue()
    expect(S._hitRun ~= nil).toBeTrue()
  end)

  it("the same, with the follower seen in 70035 before it followed: still no victim (no 'victim:' by the stale id)", function()
    nextDoor()
    S._hitRun.seen = { [700001] = true, [247952] = true }         -- it came out of 70035 after us
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [700001] = RAZER }
    S._noteRoomIds()
    target = 700001
    S.onSlain(700001, RAZER)
    ataxia.denizensHere = {}
    clock = clock + 5
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "guess:")).toBeTrue()
    expect(S._hitRun.count).toBe(3)                               -- no victim known: one more
  end)

  it("a body slain once more is no kill (OURS, 2026-12-22 16:23:49.154, 0.09 s after its own line)", function()
    nextDoor()
    target = 247952
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    fire("You have slain the corpse of a disfigured ghost.", TRIG_AWAY)
    expect(ataxiaTemp.mnemLastSlain.key).toBe("muscular angelic razer")
  end)

  it("an away kill never says 'here', even for an id in our list", function()
    nextDoor()
    ataxiaTemp.denizensRoom = WAIT_ROOM
    ataxia.denizensHere = { [600002] = RAZER }
    S._noteSlain(600002, RAZER, true)
    expect(ataxiaTemp.mnemLastSlain.here).toBeNil()
  end)

  it("15:44: the victim's kind gives way to the nightmare: the count stays, the pull's count too", function()
    nextDoor()
    S._hitRun.seen = { [247952] = true }
    S.entrySnap[SWARM_ROOM] = { n = 2, id = 247952, hp = 12, g = 0 }
    target = 247952
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    clock = clock + 0.003
    fire(L_FORM)
    expect(S._hitRun.count).toBe(2)
    expect(table.concat(S._hitRun.kinds, ",")).toBe("manifested nightmare,muscular angelic razer")
    expect(S.entrySnap[SWARM_ROOM].n).toBe(2)
  end)

  it("after a panic tumble (no hit and run, no swarm room): the victim's left-alive room gets its mark back", function()
    nextDoor()
    S._hitRun, S.swarmRoom, S.state = nil, nil, "recovering"
    ataxiaTemp.escapeBound = { ripple = 40, rooms = { [70041] = { armed = true, leftLanded = true, leftId = 247952, leftCount = 1 } } }
    target = 247952
    fire(L_SLAIN_AWAY, TRIG_AWAY)
    expect(S._leftAlive(70041)).toBeFalse()                       -- the kill cleared it
    clock = clock + 0.003
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(70041)
    expect(S._leftAlive(70041)).toBeTrue()
  end)

  it("the mark comes back only for an escape that landed, and an unknown count stays unknown", function()
    nextDoor()
    ataxiaTemp.escapeBound = { ripple = 40, rooms = { [SWARM_ROOM] = { armed = true, leftLanded = nil, leftId = nil } } }
    fire(L_FORM)
    expect(ataxiaTemp.escapeBound.rooms[SWARM_ROOM].leftId).toBeNil()
    nextDoor()
    ataxiaTemp.escapeBound = { ripple = 40, rooms = { [SWARM_ROOM] = { armed = true, leftLanded = true, leftId = 999, leftCount = nil } } }
    fire(L_FORM)
    expect(ataxiaTemp.escapeBound.rooms[SWARM_ROOM].leftCount).toBeNil()
  end)

  it("recovering: a note, no claim to fight", function()
    nextDoor()
    S._hitRun, S.state = nil, "recovering"
    ataxia.denizensHere = { [505600] = NIGHTMARE }
    local okH, did = pcall(S.onSpawnFormed, "formed")
    expect(okH).toBeTrue()
    expect(did).toBeFalse()
    expect(lastDecision().action).toBe("note")
    expect(S.state).toBe("recovering")
  end)

  it("reenter: the queued way back runs `stand` alone, and the funnel fights it here", function()
    nextDoor()
    S.state = "reenter"
    ataxiaTemp.escapeMode = true
    ataxiaTemp.swarmTumbleSentAt = clock - 1
    local aliases = {}
    local realAlias = ataxia_setChainAlias
    ataxia_setChainAlias = function(name, cmds) aliases[#aliases + 1] = name .. "=" .. table.concat(cmds, "/"); return "x" end
    ataxia.denizensHere = { [505600] = NIGHTMARE }
    fire(L_FORM)
    expect(aliases[1]).toBe("lvmove=stand")
    expect(S.state).toBe("funnel")
    expect(ataxiaTemp.escapeMode).toBeNil()
    expect(ataxiaTemp.swarmTumbleSentAt).toBeNil()                -- no false "the tumble goes on"
    expect(lastDecision().action).toBe("fight here")
    -- a tumble under way cannot be called back: a note
    nextDoor()
    S.state = "reenter"
    ataxiaTemp.tumbleDir = "se"
    ataxia.denizensHere = { [505600] = NIGHTMARE }
    aliases = {}
    fire(L_FORM)
    expect(#aliases).toBe(0)
    expect(lastDecision().action).toBe("note")
    ataxia_setChainAlias = realAlias
  end)

  it("hovering: the sky's empty list is not 'nobody here'; the ground below is this room", function()
    nextDoor()
    S.flying = true
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "we hover over this room")).toBeTrue()
  end)

  -- Register case A-009 (a reviewer's LOW, 2026-12-14): the hover branch said "in our room" for a kill that the line puts
  -- in another room.
  it("hovering: an away kill is not placed in the room below us", function()
    nextDoor()
    S._hitRun, S.swarmRoom, S.state = nil, nil, "recovering"
    S._noteRoomIds()                                            -- on the ground: nobody here
    S.flying = true
    target = 700009                                             -- a denizen of a room we left earlier
    fire("You have slain a muscular angelic razer.", TRIG_AWAY)
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBeNil()
    expect(has(ataxiaTemp.mnemSpawnFormed.why, "where it formed is not known")).toBeTrue()
  end)

  it("hovering: an away kill of a room we left is placed there, and one of the room below us here", function()
    nextDoor()
    S.flying = true
    S._hitRun.hitTarget = 700001
    target = 700001
    fire("You have slain a muscular angelic razer.", TRIG_AWAY)
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(SWARM_ROOM)
    -- The damage over time kills the denizen we flew up from: its id was saved for this room on the ground.
    nextDoor()
    S._hitRun, S.swarmRoom, S.state = nil, nil, "recovering"
    ataxia.denizensHere = { [700002] = "a muscular angelic razer" }
    S._noteRoomIds()
    S.flying, ataxia.denizensHere = true, {}
    target = 700002
    fire("You have slain a muscular angelic razer.", TRIG_AWAY)
    fire(L_FORM)
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
  end)

  it("another ripple's stamp holds nothing", function()
    nextDoor()
    fire(L_WALK)
    expect(S._spawnHoldsReentry() ~= nil).toBeTrue()
    M.run.ripple = 41
    expect(S._spawnHoldsReentry()).toBeNil()
  end)
end)

describe("S.onSpawnFormed: a nightmare in our waiting room", function()
  it("formed here (the list shows it): the hit and run's wait is over, fought here", function()
    nextDoor()
    ataxia.denizensHere = { [505600] = NIGHTMARE }
    fire(L_FORM)
    expect(S._hitRun).toBeNil()
    expect(S.state).toBe("funnel")
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
    expect(lastDecision().action).toBe("fight here")
    expect(has(lastDecision().why, "the wait next door is over; fighting it here")).toBeTrue()
    expect(#sends).toBe(0)
  end)

  it("appeared before the list shows it: no way back in for 3 s, then the ordinary gate", function()
    nextDoor()
    fire(L_WALK)
    expect(ataxiaTemp.mnemSpawnFormed.how).toBe("appeared")
    expect(ataxiaTemp.mnemSpawnFormed.room).toBe(WAIT_ROOM)
    expect(S._hitRun).toBeNil()
    expect(S._beginReenter()).toBeTrue()
    expect(#sends).toBe(0)                                      -- nothing moved us back into 70035
    expect(has(lastDecision().why, "the room list does not show it yet")).toBeTrue()
    clock = clock + 3
    expect(S._spawnHoldsReentry()).toBeNil()                    -- the guarded start has its stop
  end)

  it("the list shows it: the hold gives way to the funnel's fight", function()
    nextDoor()
    fire(L_WALK)
    ataxia.denizensHere = { [505601] = NIGHTMARE }
    expect(S._spawnHoldsReentry()).toBeNil()
  end)
end)

end)

S._hitRun, S.state, S.swarmRoom, S.funnelRoom, S.funnelAt, S.flying = nil, "idle", nil, nil, nil, nil
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
