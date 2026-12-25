-- test_rate_alarm_empty_room.lua -- a damage-rate alarm in a room with no denizen (2026-12-07 09:02, ripple 40, Magi).
-- Live: a Roll Hide tumble landed us alone in "A dark, cavernous chamber" (one exit, north) at 61%, rising. 1.1 s
-- later the dying-fast memory (the haruspex room's hits) fired "DYING FAST (72% hp) -- Roll Hide tumble n": the only
-- door led back into the room we fled, and we died there. In the dead end we healed to 92% with nothing present.
--
-- Ported to v4.7.673 from death/2026-12-07_090217 (41b398e2), never released before.
-- The REAL code runs: the map (005), the explorer's denizen reader (008), the swarm (009), the queue alias (ataxia/003).
local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said = 50000, {}, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function(t) said[#said + 1] = tostring(t) end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
tempTimer = function() return 1 end
killTimer = function() return true end
gmcp = { Room = { Info = { num = 200, details = { "indoors" } } }, Char = {} }
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}
mnemMaklaksPromise, mnemRollHide, mnemTerrorSkies = nil, false, false
ataxiaBasher_isDamageRateExtreme = function() return false end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local function load(path)
  local okL, errL = pcall(dofile, SCR .. path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end

local ok, err = pcall(function()
  load("ataxia/003_Queueing_Related.lua")
  load("mnemosyne/005_Ripple_Map.lua")
  load("mnemosyne/008_Explorer.lua")
  load("mnemosyne/009_Swarm_Tactics.lua")
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._scheduleTick = function() end

  local function health(pct) ataxia.vitals.hpp = pct; gmcp.Char = { Vitals = { hp = tostring(pct * 100), maxhp = "10000", bal = "1", eq = "1" } } end
  local function all() return (table.concat(sent, "\n"):gsub(";", "/")) end
  local function has(t) return all():find(t, 1, true) ~= nil end
  local function told(t) return table.concat(said, "\n"):find(t, 1, true) ~= nil end

  -- Room 100 holds the haruspexes; we tumbled south out of it into 200, a dead end whose only door is north.
  local function deadEnd(denizens)
    S.onRipple()
    MAP.reset()
    M.run = { ripple = 40 }
    ataxiaTemp, ataxia.afflictions = {}, {}
    S._lastEmergencyAt, S._lastPanicAt, S.wallRaised, S.pursuedAt, S.retreatSpentAt, S._retreat = nil, nil, {}, nil, nil, nil
    S.state = "idle"
    MAP.onRoom(100, "the haruspex room", { south = 200, north = 300 }, nil)
    MAP.onRoom(200, "A dark, cavernous chamber", { north = 100 }, "south")
    M.explore.on, M.explore.moving = true, false
    M.explore.fromRoom, M.explore.fromDir = 100, "south"
    S._fled = { room = 100, at = clock - 1 }
    S._dyingFastAt, S._leftAt = clock - 1, nil   -- the memory of the haruspex room's hits, 1 s old
    mnemRollHide = true
    -- The proof of an empty room (S._roomListProven): we arrived 1.1 s ago, this room's List came 0.5 s ago.
    ataxiaTemp.mnemRoomEnteredAt, ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = clock - 1.1, 200, clock - 0.5
    ataxia.denizensHere = denizens or {}
    health(72)
    sent, said = {}, {}
  end

  describe("a dying-fast alarm with no denizen in the room", function()
    it("the death's prompt: 72%, the memory 1 s old, nobody here -> no tumble back through the only door", function()
      deadEnd()
      expect(M._roomHasDenizens()).toBeFalse()
      S.onVitals()
      expect(has("tumble")).toBeFalse()
      expect(has("leap")).toBeFalse()
      expect(has("cq all")).toBeFalse()
      expect(S.state).toBe("idle")
      expect(told("the rate is from the room we left")).toBeTrue()
    end)

    -- The refusal is asked on every prompt. OURS, 2026-12-24 (Serpent, v4.7.847): 28 of the 82 refusals of one wade repeated the reason within 1 s.
    it("the prompts of 2.7 s write three rows, not nine, and none of them leaves", function()
      deadEnd()
      local why, rows = S._why, 0
      S._why = function(_, msg) if tostring(msg):find("the rate is from the room we left", 1, true) then rows = rows + 1 end end
      local okP, errP = pcall(function()
        for _ = 1, 9 do
          clock = clock + 0.3
          S._dyingFastAt = clock - 1
          S.onVitals()
        end
      end)
      S._why = why
      if not okP then error(errP, 0) end
      expect(rows).toBe(3)
      expect(has("tumble")).toBeFalse()
    end)

    it("the basher's ask (S.panicFirst) does not tumble either, and says why", function()
      deadEnd()
      local shed, why = S.panicFirst(72)
      expect(shed).toBeFalse()
      expect(why).toBe("dying fast, but no denizen is here: the rate is from the room we left")
      expect(has("tumble")).toBeFalse()
    end)

    it("the control: the same prompt with a denizen here tumbles, as before", function()
      deadEnd({ ["9001"] = "an haruspex of Life" })
      S.onVitals()
      expect(has("tumble n")).toBeTrue()
    end)

    -- Gemini review 2026-12-14: the empty room must be PROVEN. The lag case: the last List was the room
    -- we left, and 3 s in the new room no List came. S._roomListFresh fails open after 2 s (for the hit
    -- and run); the strict S._roomListProven does not, and the alarm stands.
    it("the lag: the List is the old room's and 3 s pass with none for this room -> the alarm stands", function()
      deadEnd()
      ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 100, clock - 3.5 -- the haruspex room's List
      ataxiaTemp.mnemRoomEnteredAt = clock - 3
      expect(S._roomListFresh()).toBeFalse() -- starts its 2 s wait now
      clock = clock + 3
      expect(S._roomListFresh()).toBeTrue()   -- the hit and run's fail-open, unchanged
      expect(S._roomListProven()).toBeFalse()
      S._dyingFastAt = clock - 1
      S.onVitals()
      expect(has("tumble n")).toBeTrue()
    end)

    it("no stamp, a List older than the arrival, or dementia: no proof, the alarm stands", function()
      deadEnd()
      ataxiaTemp.denizensRoom = nil
      expect(S._rateAlarmHere()).toBeTrue()
      deadEnd()
      ataxiaTemp.denizensRoomAt = clock - 2 -- before the arrival (clock - 1.1)
      expect(S._rateAlarmHere()).toBeTrue()
      deadEnd()
      local dr = MAP.drActive
      MAP.drActive = function() return true end
      local okD, errD = pcall(function() expect(S._rateAlarmHere()).toBeTrue() end)
      MAP.drActive = dr
      if not okD then error(errD, 0) end
      deadEnd()
      expect(S._rateAlarmHere()).toBeFalse() -- the control: the proof holds
    end)

    it("the panic floor is not a rate alarm: at 30% in an empty room the tumble still goes", function()
      deadEnd()
      health(30)
      S.onVitals()
      expect(has("tumble n")).toBeTrue()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
