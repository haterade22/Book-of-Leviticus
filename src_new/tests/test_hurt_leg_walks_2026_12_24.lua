-- test_hurt_leg_walks_2026_12_24.lua -- on one hurt leg the way out is a walk, not a tumble (v4.7.860, S._hurtWalks; board q47).
-- Live, 2026-12-07 16:44:24.9 (ripple 26, 68% health, one leg broken, standing): "tumble nw" kept us in the room for 3.9 s, and we died of what the room dealt
-- in that time. "You slowly hobble <dir>." is out in about 1 s (OURS, 11 of 11; kb/mechanics/walls-and-jumps.md, "On a hurt leg").
-- The REAL code runs: the map (005), the explorer (008), the swarm (009), the queue alias (ataxia/003).
local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock, sent, said, mounted = 50000, {}, {}, false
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
ataxiaBasher_isMounted = function() return mounted end
ataxiaBasher_isDamageRateExtreme = function() return false end
ataxiaTemp = {}
mnemRollHide, mnemTerrorSkies, mnemMaklaksPromise = false, false, nil

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local ok, err = pcall(function()
  for _, f in ipairs({ "ataxia/003_Queueing_Related.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do
    dofile(SCR .. f)
  end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  local cfg = { swarm = { enabled = true, threshold = 3 } }
  M._cfg = function() return cfg end
  M.echo = function(t) said[#said + 1] = tostring(t) end
  M._denizenCount = function() return 3 end
  M._roomHasDenizens = function() return true end
  M._scheduleTick = function() end
  local realAcrobat, realArm, armed = S._acrobatHeld, M._tacticalArm, nil
  M._tacticalArm = function(d, t) armed = t or "default"; return realArm(d, t) end

  local function vitals(bal) gmcp.Char = { Vitals = { hp = "6800", maxhp = "10000", bal = bal, eq = "1" } } end
  -- An escape out of room 200, south, to the cleared room 100, with these afflictions; off balance unless said.
  local function scene(affs, bal)
    S.onRipple(); MAP.reset()
    M.run = { ripple = 26 }
    ataxiaTemp, ataxia.afflictions, mounted = {}, {}, false
    mnemRollHide, mnemTerrorSkies, S._acrobatHeld = false, false, realAcrobat
    S.wallRaised, S.icyRooms, S._moveWatch, S._moveResendCarry, S._retreat, S._fled = {}, {}, nil, nil, nil, nil
    MAP.onRoom(100, "cleared", { north = 200 }, nil)
    M.explore.on, M.explore.moving = true, false
    MAP.onRoom(200, "swarm", { south = 100, west = 300 }, "north")
    S.state, S.mode, S._escaping, S.swarmRoom, S.funnelRoom = "pulling", "pull", true, 200, 100
    S.backShort, S.backLong, S.fwdShort = "s", "south", "n"
    ataxia.afflictions = {}
    for k, v in pairs(affs or {}) do ataxia.afflictions[k] = v end
    vitals(bal or "0")
    sent, said, armed = {}, {}, nil
  end
  local function moves()
    local out = {}
    for _, c in ipairs(sent) do
      local b = c:match("^setalias lvmove (.+)$")
      if b then out[#out + 1] = b end
    end
    return table.concat(out, " | ")
  end
  local function go() sent = {}; S._tacticalGo("s", "DYING FAST"); return moves() end
  local LEG = { brokenrightleg = true }

  describe("a hurt leg and the way out", function()
    it("one leg out, standing, on foot: the walk, with the time of a walk", function()
      for _, a in ipairs({ { brokenrightleg = true }, { damagedleftleg = true }, { hamstrung = true } }) do
        scene(a)
        expect(S.moveVerb("s")).toBe("tumble")
        expect(go()).toBe("stand/s")
        expect(armed).toBe(8)                                  -- the balance is still to come: not the 5 s of a move that goes at once
        expect(S._moveWatch.verb).toBe("walk")
        expect(S._moveWatch.hurtWalk).toBeTrue()
        expect(S._moveWatch.legTumble).toBeNil()
        expect(table.concat(said):find("the walk takes about 1 s", 1, true) ~= nil).toBeTrue()
      end
    end)
    it("the landing is a walk's: an older tumble is forgotten", function()
      scene(LEG)
      ataxiaTemp.swarmTumbleSentAt = clock - 1
      go()
      expect(ataxiaTemp.swarmTumbleSentAt).toBeNil()
    end)
    it("what a walk cannot do stays the tumble, each with its reason", function()
      local cases = {
        { "both legs", { brokenrightleg = true, brokenleftleg = true } },
        { "on the ground", { brokenrightleg = true, prone = true } },
        { "saddle", LEG, function() mounted = true end },
        { "Acrobat", LEG, function() S._acrobatHeld = function() return true end end },
        { "Roll Hide", LEG, function() mnemRollHide = true end },
        { "ice", LEG, function() S.icyRooms = { [200] = true } end },
        { "more is hurt than we know", { hamstrung = true }, function() ataxiaTemp.swarmLegRefusedAt = clock - 1 end },
        { "more is hurt than we know", {}, function() ataxiaTemp.swarmLegRefusedAt = clock - 1 end },
      }
      for _, c in ipairs(cases) do
        scene(c[2])
        if c[3] then c[3]() end
        local walks, why = S._hurtWalks("s")
        expect(walks).toBeFalse()
        if not why:find(c[1], 1, true) then error(c[1] .. ": " .. why, 0) end
        expect(go()).toBe("stand/tumble s")
        expect(armed).toBe(S.TUMBLE_ARM)
        expect(S._moveWatch.hurtWalk).toBeNil()
      end
    end)
    it("a cured affliction that stands at 0 is none", function()
      scene({ brokenrightleg = true, prone = 0 })
      expect(go()).toBe("stand/s")
      scene({ brokenrightleg = 0 })
      expect((S._hurtWalks("s"))).toBeFalse()
      expect(go()).toBe("stand/leap s")
    end)
    it("one leg that we know explains the refusal line: the STAND prints it, and the walk behind it goes", function()
      scene(LEG)
      ataxiaTemp.swarmLegRefusedAt = clock - 1
      expect(go()).toBe("stand/s")
    end)
    it("Roll Hide beside a boss alone, where the plan is a step: the walk", function()
      scene(LEG)
      mnemRollHide = true
      local real = S._bossStepFirst
      S._bossStepFirst = function() return true end
      local walks = S._hurtWalks("s")
      S._bossStepFirst = real
      expect(walks).toBeTrue()
    end)
    it("Roll Hide where the terror of the skies sheds them anyway: the walk", function()
      scene(LEG)
      mnemRollHide, mnemTerrorSkies = true, true
      expect(go()).toBe("stand/s")
    end)
    it("no walk into our own wall", function()
      scene(LEG)
      S.wallRaised[200] = "south"
      expect((S._hurtWalks("s"))).toBeFalse()
      expect((S._hurtWalks("w"))).toBeTrue()                   -- the wall stands on one door
      for _, dropped in ipairs({ true, false }) do             -- it rises after all while the walk waits: at its line, or on the next prompt
        scene(LEG)
        go(); sent = {}
        ataxiaTemp.mnemWallDropped = dropped and { room = 200, at = clock } or nil
        S.onIcewall("south")
        if not dropped then expect(moves()).toBe(""); S._legMendCheck() end
        expect(moves()).toBe("stand/tumble s")
      end
      scene({ hamstrung = true })                              -- the tumble stays on the next prompt: a leap is refused while hamstrung
      go(); sent = {}
      ataxiaTemp.mnemWallDropped = { room = 200, at = clock }
      S.onIcewall("south"); S._legMendCheck()
      expect(moves()).toBe("stand/tumble s")
      scene(LEG)                                               -- the leg mended as well: the leap crosses it
      go(); sent = {}
      ataxia.afflictions = {}
      ataxiaTemp.mnemWallDropped = { room = 200, at = clock }
      S.onIcewall("south")
      expect(moves()).toBe("stand/leap s")
    end)
    it("a new order at a door with our wall is not this rule's (S._backDir takes another door on a hurt leg)", function()
      scene(LEG)
      S.wallRaised[200] = "south"
      expect(go()).toBe("stand/leap s")
    end)
    it("the way back in keeps its own rule", function()
      scene(LEG)
      MAP.current = 100
      S.state = "reenter"
      expect(S.moveVerb("n")).toBe("tumble")
      sent = {}
      S._tacticalGo("n", "back in")
      expect(moves():find("stand/n", 1, true)).toBeNil()
    end)
  end)

  describe("the walk that did not go", function()
    it("lost: the re-send is the tumble", function()
      scene(LEG, "1")
      expect(go()).toBe("stand/s")
      sent = {}
      S._checkMoveWatch(); clock = clock + 1.2
      expect((S._checkMoveWatch())).toBe("resent")
      expect(moves()).toBe("stand/tumble s")
      expect(S._moveWatch.resends).toBe(1)
    end)
    it("stopped by a denizen at the door: the tumble, which no denizen stops", function()
      scene(LEG)
      go(); sent = {}
      local okB, verb = S.onStepBlocked("Duke Semiro")
      expect(okB).toBeTrue()
      expect(verb).toBe("tumble")
      expect(moves()).toBe("stand/tumble s")
    end)
    it("a pull's own step out is a walk already: an escape ordered while it waits walks, its re-send tumbles", function()
      for _, blocked in ipairs({ false, true }) do
        scene(LEG)
        S._escaping = false
        S._watchMove("s", function() return S._tacticalGo("s") end, "walk")
        if blocked then expect((S.onStepBlocked("Duke Semiro"))).toBeTrue() else go() end
        expect(moves()).toBe(blocked and "stand/tumble s" or "stand/s")
      end
    end)
    it("thrown by dizziness or held by the hands, again and again: the tumble each time, although it counts as no re-send", function()
      scene(LEG)
      go(); sent = {}
      expect(S.onDizzyFall()).toBeTrue()
      expect(S.onGraveGrab()).toBeTrue()
      expect(S.onGraveGrab()).toBeTrue()
      expect(moves()).toBe("stand/tumble s | stand/tumble s | stand/tumble s")
      expect(S._moveWatch.resends).toBe(0)
      S._moveWatch.lost = "the tumble is lost"                 -- then a new order is a new order
      expect(go()).toBe("stand/s")
    end)
    it("a wall that nobody noted: the tumble, not a leap that the leg refuses", function()
      scene(LEG, "1")
      go(); sent = {}
      M.onWallBlocked()                                        -- "A wall blocks your way."
      expect(moves()).toBe("stand/tumble s")
      scene(LEG, "1")                                          -- a pull's own step out on that leg
      S._escaping = false
      S._watchMove("s", function() return S._tacticalGo("s") end, nil) -- as S._onPullSent does it: a plain step names no verb
      M._tacticalArm("s")
      M.onWallBlocked()
      expect(moves()).toBe("stand/tumble s")
      scene(LEG, "1")                                          -- the way back in is not this rule's
      go(); sent = {}
      S.state = "reenter"
      expect(S.onHurtWalkWalled()).toBeFalse()
      scene({}, "1")                                           -- nor is a leap that waits while the leg breaks (its own refusal answers), nor a walk on whole legs
      go()
      ataxia.afflictions.brokenrightleg = true
      expect(S.onHurtWalkWalled()).toBeFalse()
      ataxia.afflictions.brokenrightleg, S._moveWatch.verb = nil, "walk"
      expect(S.onHurtWalkWalled()).toBeFalse()
      scene({}, "1")                                           -- a leap at such a wall is the explorer's, as before
      go(); sent = {}
      M.onWallBlocked()
      expect(moves()).toBe("stand/leap s")
      expect(M.explore.iceSlips).toBe(1)
    end)
    it("a watch of long ago (the saved table can bring one back) says nothing", function()
      scene(LEG)
      go()
      clock = clock + 3600
      expect((S._hurtWalks("s"))).toBeTrue()
    end)
    it("the same order once more is the tumble; another door walks", function()
      scene(LEG)
      go()
      expect(go()).toBe("stand/tumble s")
      scene(LEG)
      go(); sent = {}
      S._tacticalGo("w", "another door")
      expect(moves()).toBe("stand/w")
      MAP.current = 300                                        -- the watch of the room before is not this order's
      sent = {}; S.swarmRoom = 300
      expect((S._hurtWalks("w"))).toBeTrue()
    end)
  end)

  describe("the walk that still waits in the queue", function()
    it("we fall, or the second leg breaks: the tumble at once, and it is no lost move", function()
      for _, more in ipairs({ "prone", "brokenleftleg" }) do
        scene({ brokenrightleg = true })
        go(); sent = {}
        expect((S._legMendCheck())).toBeNil()                  -- nothing changed
        expect(#sent).toBe(0)
        expect(S._moveWatch.hurtWalk).toBeTrue()
        ataxia.afflictions[more] = true
        expect((S._legMendCheck())).toBe("resent")
        expect(moves()).toBe("stand/tumble s")
        expect(S._moveWatch.resends).toBe(0)
        expect(S._moveWatch.legTumble).toBeTrue()
        expect(ataxiaTemp.mnemMendSentAt).toBeNil()            -- that stamp takes back a leap; this is none
        sent = {}
        expect((S._legMendCheck())).toBeNil()                  -- once
        expect(#sent).toBe(0)
      end
    end)
    it("a watch from the saved table has no sender: nothing is said and nothing goes", function()
      scene({ brokenrightleg = true })
      go(); sent, said = {}, {}
      S._moveWatch.resend = nil
      ataxia.afflictions.prone = true
      expect((S._legMendCheck())).toBeNil()
      expect(#sent + #said).toBe(0)
    end)
    it("off balance at the explorer's timer: the walk goes into the queue again, watched, twice; then the tactic ends, as for every move", function()
      scene(LEG)
      S._pullRetries = nil
      go()
      for i = 1, 2 do                                          -- the timer's own body
        sent, armed, clock = {}, nil, clock + 8
        M._explMoveOnTimeout()
        expect(moves()).toBe("stand/s")
        expect(armed).toBe(8)
        expect(S._moveWatch.hurtWalk).toBeTrue()
        expect(S._moveWatch.sentAt).toBe(clock)
        expect(S._pullRetries).toBe(i)
        expect(table.concat(said):find("still waits for us", 1, true) ~= nil).toBeTrue()
      end
      ataxia.afflictions.prone = true                          -- a fall is still answered
      sent = {}; S._legMendCheck()
      expect(moves()).toBe("stand/tumble s")
      sent = {}; clock = clock + 8; M._explMoveOnTimeout()
      expect(moves()).toBe("")
      expect(S.state).toBe("idle")
    end)
    it("the timer comes while it hobbles: nothing goes into it, and the hold stays up; then the watch sends the tumble", function()
      scene(LEG, "1")
      go(); sent = {}
      clock = clock + 7.5
      S.onMoveLine("[System]: Running queued free command: LVMOVE"); S.onMoveLine("You slowly hobble south.")
      clock, armed = clock + 0.5, nil
      ataxiaTemp.swarmHold, ataxiaTemp.escapeMode = nil, nil
      M._explMoveOnTimeout()
      expect(#sent).toBe(0)
      expect(ataxiaTemp.swarmHold and true).toBeTrue()         -- no attack of ours wipes the queue
      expect(ataxiaTemp.escapeMode).toBeTrue()
      expect(armed).toBe("default")
      expect(M.explore.moving).toBeTrue()
      clock = clock + 2.1; S._checkMoveWatch(); clock = clock + 1.1; S._checkMoveWatch()
      expect(moves()).toBe("stand/tumble s")
    end)
    it("the same for a pull's own step, whose watch has no mark", function()
      scene(LEG, "1")
      S._watchMove("s", function() return S._tacticalGo("s") end, nil)
      M._tacticalArm("s")
      S.onMoveLine("[System]: Running queued free command: LVMOVE"); S.onMoveLine("You slowly hobble south.")
      clock = clock + 0.8; M._explMoveOnTimeout()
      expect(#sent).toBe(0)
    end)
    it("a stun holds the hobble: the watch stays until the timer's next end, and then the tumble goes", function()
      scene(LEG, "1")
      go(); sent = {}
      clock = clock + 7.5
      S.onMoveLine("[System]: Running queued free command: LVMOVE"); S.onMoveLine("You slowly hobble south.")
      clock = clock + 0.5; M._explMoveOnTimeout()
      ataxia.afflictions.stun = true
      for _ = 1, 9 do clock = clock + 0.5; expect((S._checkMoveWatch())).toBe("waiting") end
      clock = clock + 0.5; M._explMoveOnTimeout()
      expect(moves()).toBe("stand/tumble s")
    end)
    it("a watch of another door or room, or a lost one, holds nothing at the timer", function()
      for _, c in ipairs({ { "dir", "w" }, { "room", 100 }, { "lost", "gone" } }) do
        scene(LEG, "1")
        go(); sent = {}
        S._moveWatch.slowAt = clock
        S._moveWatch[c[1]] = c[2]
        clock = clock + 1; M._explMoveOnTimeout()
        expect(#sent > 0).toBeTrue()
      end
    end)
    it("the way back in ends at the timer, as before", function()
      scene(LEG, "1")
      go()
      S.state, S._moveWatch.slowAt = "reenter", clock
      clock = clock + 1; M._explMoveOnTimeout()
      expect(S.state).toBe("idle")
    end)
    it("a slip on ice in the hobble is no timer: the tumble goes at once", function()
      scene(LEG, "1")
      go(); sent = {}
      S.onMoveLine("[System]: Running queued free command: LVMOVE"); S.onMoveLine("You slowly hobble south.")
      clock = clock + 1
      M.onIceSlip()                                            -- "You slip and fall on the ice as you try to leave."
      expect(moves()).toBe("stand/tumble s")
    end)
    it("the timer of a walk that we do not hold up: sent again, as the tumble", function()
      scene(LEG, "1")
      go(); sent = {}
      clock = clock + 8; M._explMoveOnTimeout()
      expect(moves()).toBe("stand/tumble s")
      scene(LEG)                                               -- the queue ran it, and it did not go
      go(); sent = {}
      S._moveWatch.ranAt, S._moveWatch.slowAt = clock, clock
      clock = clock + 8; M._explMoveOnTimeout()
      expect(moves()).toBe("stand/tumble s")
      scene(LEG)                                               -- the tumble that took its place has the old timer
      go(); S.onDizzyFall(); sent = {}
      clock = clock + 8; M._explMoveOnTimeout()
      expect(moves()).toBe("stand/tumble s")
    end)
    it("the leg mends: the walk goes on, also from the ground (we can stand now)", function()
      scene({ brokenrightleg = true })
      go(); sent = {}
      ataxia.afflictions = { prone = true }
      expect((S._legMendCheck())).toBeNil()
      expect(#sent).toBe(0)
      expect(S._moveWatch.hurtWalk).toBeTrue()
    end)
    it("the queue has run it: we wait for the room", function()
      scene({ brokenrightleg = true })
      go(); sent = {}
      S._moveWatch.ranAt = clock
      ataxia.afflictions.prone = true
      expect((S._legMendCheck())).toBeNil()
      expect(#sent).toBe(0)
    end)
    it("\"You slowly hobble south.\" gives it 2.5 s, not 0.3", function()
      scene(LEG, "1")
      go(); sent = {}
      clock = clock + 0.1
      S.onMoveLine("[System]: Running queued free command: LVMOVE")
      S.onMoveLine("Both of your legs must be free and unhindered to do that.") -- the answer to our STAND; the walk goes all the same
      S.onMoveLine("You slowly hobble south.")
      expect(ataxiaTemp.swarmLegRefusedAt).toBeNil()
      expect(S._moveWatch.hurtWalk).toBeTrue()
      clock = clock + 1.4
      expect((S._checkMoveWatch())).toBe("pending")
      expect(#sent).toBe(0)
    end)
  end)

  describe("a jump that waited while the leg broke", function()
    it("refused on one leg, standing: the walk; on the ground, unknown, or sent again already: the tumble", function()
      for _, c in ipairs({ { LEG, "s" }, { { brokenrightleg = true, prone = true }, "tumble s" }, { {}, "tumble s" }, { LEG, "tumble s", 1 } }) do
        scene({}, "0")
        expect(go()).toBe("stand/leap s")
        ataxia.afflictions = c[1]
        S._moveWatch.resends = c[3] or 0
        vitals("1"); sent = {}
        S.onMoveLine("Both of your legs must be free and unhindered to do that.")
        if c[2] == "s" then
          expect(moves()).toBe("stand/s")
          expect(S._moveWatch.hurtWalk).toBeTrue()
        else
          expect(moves()).toBe("")
          expect(sent[#sent]).toBe("queue add free tumble s")
        end
        expect(S._moveResendCarry).toBeNil()
      end
    end)
    it("not a way out (the Magi kite's own step, state idle): the tumble, as before", function()
      scene({}, "1")
      go()
      S.state, S._escaping = "idle", false
      ataxia.afflictions = LEG; sent = {}
      S.onMoveLine("Both of your legs must be free and unhindered to do that.")
      expect(moves()).toBe("")
      expect(sent[#sent]).toBe("queue add free tumble s")
    end)
    it("a tumble is in flight: the move is lost to it, and nothing is said to walk", function()
      scene({}, "1")
      go(); sent, said = {}, {}
      ataxia.afflictions, ataxiaTemp.tumbleDir = LEG, "south"
      S.onMoveLine("Both of your legs must be free and unhindered to do that.")
      expect(#sent).toBe(0)
      expect(S._moveWatch.lost).toBe("a tumble is already in flight")
    end)
    it("next door, hamstrung: a leg that mends still turns the tumble in into the walk", function()
      scene({ brokenrightleg = true, hamstrung = true })
      MAP.current, S.state = 100, "reenter"
      local real = S._tumbleInPrice
      S._tumbleInPrice = function() return nil end
      sent = {}; S._tacticalGo("n", "back in")
      local first = moves()
      ataxia.afflictions.brokenrightleg = nil
      sent = {}; S._legMendCheck()
      S._tumbleInPrice = real
      expect(first).toBe("stand/tumble n")
      expect(moves()).toBe("stand/n")
    end)
    it("hamstrung on whole legs: the walk", function()
      scene({}, "1")
      go(); sent = {}
      ataxia.afflictions.hamstrung = true
      S.onHamstrungRefusal()
      expect(moves()).toBe("stand/s")
    end)
    it("a door that the room no longer lists: nothing goes, and the move is lost", function()
      scene({}, "1")
      go(); sent = {}
      local w = S._moveWatch
      ataxia.afflictions = LEG
      MAP.rooms[200].exits = { west = 300 }
      S.onMoveLine("Both of your legs must be free and unhindered to do that.")
      expect(moves()).toBe("")
      expect(w.lost ~= nil).toBeTrue()
      expect(S._moveResendCarry).toBeNil()
    end)
  end)

  describe("the alarm of an Echo of Nemuritoaure", function()
    it("counts the 4 s of a tumble, not for a walk of 1 s", function()
      scene(LEG)
      S.state, S._escaping = "idle", false
      S._canHover, S._backDir, S._retreatBlock = function() return false end, function() return "s" end, function() return false end
      local can, why = S._tumbleOut(50)
      expect(can).toBeFalse()
      expect(why).toBe("the way out is no tumble")
      S.state = "pulling"; go(); S.state = "idle"
      expect((S._tumbleOut(50))).toBeFalse()                   -- the walk itself waits
      ataxia.afflictions.prone = true
      expect((S._tumbleOut(50))).toBeTrue()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
