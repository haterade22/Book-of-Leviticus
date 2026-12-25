-- test_fight_state.lua -- DEFEND or LEAVE, and the leave key (docs/plans/pvp-disengage.md, steps 2 to 4).
--
-- The REAL scripts run: 054_Fight_State, 055_Leave, the send wrapper (031), the round and chain alias code (ataxia/003),
-- the group danger count (036), the lock stage and class cure (can(x)/003), the self limb counter, the swarm's helpers
-- (mnemosyne/009), class detect, the kill alarms, and trigger 819 with its own patterns. Events reach every handler.
-- Every global this file changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableSave, tableLoad, ioExists, tableContains = table.save, table.load, io.exists, table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/819_Leave_Move_Lines.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/215_Pvp_Leave.lua"
local now, boxes, lines, sounds, decisions, dropped, handlers, sent
local soundName -- the file name of the last alarm

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert(loadstring(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local function load_modules()
  dofile(LEVI .. "ataxia/misc_scripts/054_Fight_State.lua")
  dofile(LEVI .. "ataxia/misc_scripts/055_Leave.lua")
end

local function vitals() raiseEvent("gmcp.Char.Vitals") end
local function health(pct) gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = tostring(pct * 100), "10000" end
local function room(num, exits, details, name)
  gmcp.Room.Info = { num = num, name = name or ("Room " .. num), exits = exits or {}, details = details or {} }
  raiseEvent("gmcp.Room.Info")
end

local function fresh(class, theirs)
  mock.reset()
  now, boxes, lines, sounds, decisions, dropped, handlers, sent = 1000, {}, {}, 0, {}, {}, {}, {}
  getEpoch = function() return now end
  registerAnonymousEventHandler = function(ev, fn)
    handlers[ev] = handlers[ev] or {}
    handlers[ev][#handlers[ev] + 1] = fn
    return ev .. "|" .. #handlers[ev]
  end
  killAnonymousEventHandler = function(id)
    local ev, i = tostring(id):match("^(.*)|(%d+)$")
    if ev and handlers[ev] then handlers[ev][tonumber(i)] = false end
  end
  raiseEvent = function(ev, ...)
    for _, fn in ipairs(handlers[ev] or {}) do
      if type(fn) == "string" then fn = _G[fn] end
      if fn then fn(ev, ...) end
    end
  end
  send = function(c) sent[#sent + 1] = c end
  ataxia = { settings = { separator = ";" }, playersHere = { "Veera" }, afflictions = {}, defences = {}, channels = {},
    vitals = { bal = true, eq = true, bleed = 0 }, bals = { used = {} }, curingprio = {}, prioritySwaps = {}, parrying = {}, mnemosyne = {} }
  ataxiaTemp = { class = class or "Serpent" }
  ataxiaBasher, ataxiaTables, pariah, partyrelay = { enabled = false }, {}, {}, true
  classDetect, ataxiaDanger, ataxiaFightState, ataxiaLeave, ataxiaOpponent, selfLimbDamage, serpent = nil, nil, nil, nil, nil, nil, nil
  ataxia_sendWrapped, ataxia_traitFilter, ataxia_isFriend, mnemDeluge, engaged = nil, nil, nil, nil, nil
  ataxiaNDB = { players = {} }
  Algedonic = { whatcures = { kelp = { "asthma", "weariness" }, bloodroot = { "paralysis", "slickness" } } }
  gmcp = { Char = { Status = { class = class or "Serpent" }, Name = { name = "Somebody" }, Vitals = {}, Afflictions = {} },
    Room = { Info = { num = 1, name = "Room 1", exits = { n = 2, e = 3 }, details = {} } } }
  health(100)
  target = "Veera"
  affed = function(a) local v = ataxia.afflictions[a]; return v ~= nil and v ~= false and v ~= 0 end
  ataxia_isClass = function(c) return ataxiaTemp.class:lower() == c:lower() end
  ataxiaNDB_getClass = function() return theirs or "Alchemist" end
  haveAff, isAffCertainV3 = function() return false end, function() return false end
  ataxia_healthHidden, ataxia_numbDebt, command = nil, nil, nil
  ataxia_isMaintainer = function() return false end
  mmp = { settings = {} }
  cecho, echo, decho = function() end, function() end, function() end
  ataxiaEcho, leviEcho = function() end, function(_, t) lines[#lines + 1] = t end
  table.save, table.load = function() end, function() end
  io.exists = function() return false end
  dofile(LEVI .. "ataxia/ataxia/007_Pariah_things.lua")
  dofile(LEVI .. "levi_scripts/class_detect/001_Class_Detect_Engine.lua")
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/003_Kill_Alarms.lua")
  dofile(LEVI .. "ataxia/can(x)/003_Lock_breakers.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/002_Track_The_Damage.lua")
  dofile(LEVI .. "ataxia/misc_scripts/036_Group_Danger.lua")
  dofile(LEVI .. "ataxia/misc_scripts/038_Own_Items.lua")
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  dofile(LEVI .. "ataxia/mnemosyne/009_Swarm_Tactics.lua")
  dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
  load_modules()
  ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
  ataxia_alarmSound = function(name) sounds, soundName = sounds + 1, name end
  ataxia_alarmFile = function() return "a file" end
  ataxia_decision = function(sys, act, why) decisions[#decisions + 1] = sys .. " " .. act .. ": " .. tostring(why) end
  ataxia_saveSettings, ataxia_sendCuringPriority, ataxia_switchCuringsetSend = function() end, function() end, function() end
  ataxia_partyCallAllowed = function() return true end
  ataxia_artefact = function() return nil end
  ataxia_canActive = function() return false end
  ataxia_activeCureBlocker = function() return "weariness" end
  sent = {}
end

-- A player's hit on us, by the real class engine.
local function hit(name, cls)
  line = "He hits you."
  classDetect.noteHit(name or "Veera", cls or ataxiaNDB_getClass())
end
local function lock(n)
  for i, a in ipairs({ "asthma", "slickness", "anorexia", "impatience" }) do ataxia.afflictions[a] = i <= n or nil end
end
local function state() return ataxiaTemp.fightState.state end
local function count(list, text)
  local n = 0
  for _, v in ipairs(list) do if v == text then n = n + 1 end end
  return n
end
local function gameLine(text)
  local m = TL.captures(TL.patterns(TRIG), text)
  if not m then return false end
  line, matches = text, m
  body(TRIG)()
  return true
end
-- The same with any trigger file.
local function gameLineOf(file, text)
  local m = assert(TL.captures(TL.patterns(file), text), "no match: " .. text)
  line, matches = text, m
  body(file)()
end
local function key(arg) matches = { "pvpleave", arg }; body(ALIAS)() end

local ok, err = pcall(function()

describe("the signals: one step before his kill", function()
  it("a softlock with our class cure shut is a step; with the cure ready it is not", function()
    fresh(); hit(); lock(3); vitals()
    expect(state()).toBe("LEAVE")
    fresh(); hit(); lock(3)
    ataxia_canActive = function() return true end
    vitals()
    expect(state()).toBe("CALM")
  end)
  it("two of three lock pieces are none", function()
    fresh(); hit(); lock(2); vitals()
    expect(state()).toBe("CALM")
  end)
  it("a kill alarm (the phlegmatic box) counts for its time, and a box that asks for silence does not", function()
    fresh(); hit()
    Algedonic.killBox("silence", "x")
    vitals()
    expect(state()).toBe("CALM")
    ataxia.afflictions.temperedphlegmatic = 6
    Algedonic.killBox("phlegmatic", "x")
    vitals()
    expect(state()).toBe("LEAVE")
    ataxia.afflictions.temperedphlegmatic = 4 -- cured under the line: the box is old news
    expect(ataxiaFightState.boxSignal()).toBeNil()
  end)
  it("limbs: a Sentinel's leg and head, one blow from each break, and not a hit earlier", function()
    fresh(nil, "Sentinel"); hit()
    selfLimbDamage.lasthitAt = now
    selfLimbDamage["right leg"].damage, selfLimbDamage["right leg"].lastHit = 90, 15
    selfLimbDamage["head"].damage, selfLimbDamage["head"].lastHit = 60, 15
    vitals()
    expect(state()).toBe("CALM") -- the head needs three
    selfLimbDamage["head"].damage = 75
    vitals()
    expect(state()).toBe("DEFEND")
  end)
  it("limbs: an old hit says nothing", function()
    fresh(nil, "Sentinel"); hit()
    selfLimbDamage.lasthitAt = now - 20
    selfLimbDamage["right leg"].damage, selfLimbDamage["right leg"].lastHit = 90, 15
    selfLimbDamage["head"].damage, selfLimbDamage["head"].lastHit = 90, 15
    vitals()
    expect(state()).toBe("CALM")
  end)
  it("limbs that only open a lock (Runewarden, dual cutting) are the lock signal's, which reads our class cure", function()
    for _, cure in ipairs({ false, true }) do
      fresh(nil, "Runewarden"); hit(); classDetect.state.attackerSpec = "DWC"
      ataxia_canActive = function() return cure end
      ataxia.afflictions.damagedhead = true; lock(2); vitals()
      expect(state()).toBe("CALM")
      ataxia.afflictions.impatience = true; vitals()
      expect(state()).toBe(cure and "CALM" or "LEAVE")
    end
  end)
  it("a Psion's spirit at 2 under asthma, one level before the alarm box", function()
    fresh(nil, "Psion"); hit()
    ataxia.afflictions.unweavingspirit = 2
    vitals()
    expect(state()).toBe("CALM")
    ataxia.afflictions.asthma = true
    vitals()
    expect(state()).toBe("DEFEND")
  end)
  it("mana near ABSOLVE, only with a Priest", function()
    fresh(nil, "Priest"); hit()
    gmcp.Char.Vitals.mp, gmcp.Char.Vitals.maxmp = "58", "100"
    vitals()
    expect(state()).toBe("LEAVE")
    fresh(nil, "Magi"); hit()
    gmcp.Char.Vitals.mp, gmcp.Char.Vitals.maxmp = "58", "100"
    vitals()
    expect(state()).toBe("CALM")
  end)
  it("an Air Lord's pressure from 3 on", function()
    fresh(nil, "Airlord"); hit()
    ataxia.afflictions.pressure = 2; vitals()
    expect(state()).toBe("CALM")
    ataxia.afflictions.pressure = 3; vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("health: half and falling, not half and steady", function()
    fresh(); hit(); health(50); vitals()
    now = now + 2; hit(); vitals()
    expect(state()).toBe("CALM")
    now = now + 2; hit(); health(32); vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("health: two on us at 75%, one on us not", function()
    fresh(); hit("Veera"); health(70); vitals()
    expect(state()).toBe("CALM")
    hit("Ada", "Magi"); vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("an accepted risk is no signal: justice and a filler stack", function()
    fresh(); hit()
    for _, a in ipairs({ "justice", "clumsiness", "weariness", "sensitivity", "dizziness" }) do ataxia.afflictions[a] = true end
    vitals()
    expect(state()).toBe("CALM")
  end)
end)

describe("defend or leave", function()
  it("one who follows on foot: DEFEND; with wings outdoors LEAVE; indoors DEFEND again", function()
    fresh(nil, "Psion"); hit(); lock(3); vitals()
    expect(state()).toBe("DEFEND")
    fresh(nil, "Psion"); hit(); lock(3)
    mmp.settings.duanathar = true
    vitals()
    expect(state()).toBe("LEAVE")
    fresh(nil, "Psion"); hit(); lock(3)
    mmp.settings.duanathar = true
    gmcp.Room.Info.details = { "indoors" }
    vitals()
    expect(state()).toBe("DEFEND")
  end)
  it("two on us: LEAVE, also from one who follows", function()
    fresh(nil, "Psion"); hit(); hit("Ada", "Runewarden"); lock(3); vitals()
    expect(state()).toBe("LEAVE")
  end)
end)

describe("one line for each change", function()
  it("LEAVE: one box and one sound, however long it stands; it never sends", function()
    fresh(); hit(); lock(3)
    for _ = 1, 40 do now = now + 0.5; hit(); vitals() end
    expect(#boxes).toBe(1)
    expect(sounds).toBe(1)
    expect(soundName).toBe("LowHealth") -- the basher's own spelling: one file for both
    expect(#sent).toBe(0)
    expect(boxes[1]).toContain("LEAVE: EVADE N - LOCKED")
    expect(decisions[1]).toContain("fightstate LEAVE: LOCKED, our class cure is shut by weariness")
  end)
  it("pvpleave status says when the sound has no file, and where it goes", function()
    local was, out = cecho, ""
    local function status(file)
      out = ""
      ataxia_alarmFile = function(name) return name == "LowHealth" and file or nil end
      cecho = function(s) out = out .. s end
      local fine, err = pcall(ataxiaFightState.status)
      cecho = was
      expect(fine and "" or tostring(err)).toBe("")
      return out
    end
    fresh()
    expect(status(nil)).toContain("Alerts/LowHealth.mp3")
    expect(status("a file"):find("no file", 1, true)).toBeNil()
    expect(status("a file"):find("Alerts/", 1, true)).toBeNil()
  end)
  it("DEFEND: one line with what to do, no box, no sound", function()
    fresh(nil, "Psion"); hit(); lock(3); vitals(); vitals()
    expect(#lines).toBe(1)
    expect(lines[1]).toContain("cure weariness")
    expect(lines[1]).toContain("Psion comes after us on foot")
    expect(#boxes + sounds).toBe(0)
  end)
  it("a signal that flickers changes nothing: the hold", function()
    fresh(); hit(); lock(3); vitals()
    for i = 1, 20 do now = now + 1; hit(); lock(i % 2 == 0 and 3 or 2); vitals() end
    expect(state()).toBe("LEAVE")
    expect(#boxes).toBe(1)
    expect(#lines).toBe(0)
  end)
  it("it steps down after the hold and the quiet time, with one line", function()
    fresh(); hit(); lock(3); vitals(); lock(0)
    for _ = 1, 5 do now = now + 1; hit(); vitals() end
    expect(state()).toBe("LEAVE")
    for _ = 1, 2 do now = now + 1; hit(); vitals() end
    expect(state()).toBe("CALM")
    expect(#lines).toBe(1)
    expect(lines[1]).toContain("<grey>EASED") -- no PRESS: the end of a danger is no call to attack
  end)
  it("blocked: the box names the blocker, and impaled says writhe", function()
    fresh(); hit(); lock(3); ataxia.afflictions.paralysis = true; vitals()
    expect(boxes[1]).toContain("EVADE N AFTER PARALYSIS")
    fresh(); hit(); lock(3); ataxia.afflictions.impaled = true; vitals()
    expect(boxes[1]).toContain("AFTER WRITHE (IMPALED)")
    fresh(); hit(); lock(3); gmcp.Room.Info.exits = {}; vitals()
    expect(boxes[1]).toContain("NO WAY OUT (NO EXIT)")
  end)
  it("sound off, advice off", function()
    fresh(); ataxiaFightState.set("sound", false); hit(); lock(3); vitals()
    expect(#boxes).toBe(1)
    expect(sounds).toBe(0)
    fresh(); ataxiaFightState.set("on", false); hit(); lock(3); vitals()
    expect(#boxes).toBe(0)
  end)
  it("one danger, one box: the group warning keeps quiet under LEAVE, its party line stays", function()
    fresh(); ataxia.settings.autoEpitomise = false
    health(45); hit("Veera"); lock(3); vitals(); hit("Ada", "Magi"); hit("Veera")
    expect(#boxes).toBe(1)
    expect(count(sent, "pt Focused: Ada, Veera on me, 45% health.")).toBe(1)
    fresh(); ataxia.settings.autoEpitomise = false; ataxiaFightState.set("on", false)
    health(45); hit("Veera"); hit("Ada", "Magi")
    expect(boxes[1]).toContain("2 ON US, 45%")
  end)
end)

describe("PvP only", function()
  it("never hunting, in the tower, dead, or with nobody on us", function()
    for _, set in ipairs({
      function() ataxiaBasher.enabled = true end,
      function() ataxiaBasher.inMnemosyne = true end,
      function() ataxiaFightState.onDeath() end,
      function() ataxiaTemp.danger.hits, classDetect.state.hits = {}, {} end,
    }) do
      fresh(); hit(); lock(3); set(); vitals()
      expect(#boxes + #lines).toBe(0)
    end
  end)
  it("the fight ends without a line when nobody hits us for 10 s", function()
    fresh(); hit(); lock(3); vitals()
    now = now + 11; vitals()
    expect(state()).toBe("CALM")
    expect(#lines).toBe(0)
  end)
  it("a spar with an ally counts by our target", function()
    fresh()
    ataxia_isFriend = function() return true end
    hit(); lock(3); vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("the leave key says no in the tower and while hunting", function()
    fresh(); ataxiaBasher.inMnemosyne = true
    key()
    expect(#sent).toBe(0)
    expect(lines[1]).toContain("NOT SENT")
  end)
end)

describe("settings and reload", function()
  it("a save from before this version: advice and sound on, the party line off", function()
    fresh()
    expect(ataxia.settings.fightAdvice).toBeNil()
    local F = ataxiaFightState
    expect(F.cfg("on")).toBe(true); expect(F.cfg("sound")).toBe(true)
    expect(F.cfg("call")).toBe(false)
    ataxia.settings = nil
    expect(F.cfg("on")).toBe(true)
  end)
  it("a reload in a fight: no error, one set of handlers, the state on ataxiaTemp only", function()
    fresh(); hit(); lock(3); vitals()
    local function live()
      local n = 0
      for _, fn in ipairs(handlers["self limb damaged"]) do if fn then n = n + 1 end end
      return n
    end
    local before_reload = live()
    load_modules(); load_modules()
    ataxiaTemp = {}
    vitals(); hit(); vitals()
    expect(#boxes).toBe(2) -- a new session says it again, once
    expect(ataxia.fightState).toBeNil(); expect(ataxia.leave).toBeNil()
    expect(live()).toBe(before_reload)
  end)
  it("a fault in a signal never reaches the prompt, is said once, and after five the advice stops until the fight ends", function()
    fresh(); hit()
    ataxiaFightState.lockSignal = function() error("boom") end
    ataxiaTemp.fightState = { state = "LEAVE" }
    for _ = 1, 9 do vitals() end
    expect(#lines).toBe(2)
    expect(lines[1]).toContain("boom")
    expect(lines[2]).toContain("STOPPED")
    expect(state()).toBe("CALM") -- the old state does not stand for ever
    now = now + 11; vitals() -- the fight ends
    expect(ataxiaTemp.fightState.faults).toBe(0)
    load_modules(); hit(); lock(3); vitals()
    expect(state()).toBe("LEAVE")
  end)
end)

describe("the review of 2026-12-18: the signals", function()
  local function affs(t) for k, v in pairs(t) do ataxia.afflictions[k] = v end end
  it("one step before the lock: two pieces with impatience, only with our class cure shut", function()
    fresh(); hit(); lock(2); ataxia.afflictions.impatience = true; vitals()
    expect(state()).toBe("LEAVE")
    expect(boxes[1]).toContain("NEAR THE LOCK")
    fresh(); hit(); lock(2); ataxia.afflictions.impatience = true
    ataxia_canActive = function() return true end; vitals()
    expect(state()).toBe("CALM")
  end)
  it("an Alchemist's phlegmatic at 5, not at 4, and not another class's", function()
    for _, row in ipairs({ { 5, "Alchemist", "LEAVE" }, { 4, "Alchemist", "CALM" }, { 5, "Magi", "CALM" } }) do
      fresh(nil, row[2]); hit(); ataxia.afflictions.temperedphlegmatic = row[1]; vitals()
      expect(state()).toBe(row[3])
    end
  end)
  it("the lock's boundaries: 2 and 3 are one step, 4 is none", function()
    for stage, steps in pairs({ [2] = 1, [3] = 1, [4] = 0 }) do
      fresh(); hit(); ataxia_lockStage = function() return stage end
      expect(ataxiaFightState.lockSignal().steps).toBe(steps)
    end
  end)
  it("the words name what to cure, or say that there is nothing to cure", function()
    fresh(); lock(3)
    expect(ataxiaFightState.lockSignal().fix).toBe("cure weariness")
    ataxia_activeCureBlocker = function() return nil end
    expect(ataxiaFightState.lockSignal().fix).toBe("tree, focus, eat")
    expect(ataxiaFightState.lockSignal().why).toBe("our class cure cannot break it")
    ataxiaTemp.activeCureUsed = true
    expect(ataxiaFightState.lockSignal().why).toBe("our class cure is on its cooldown")
  end)
  it("mana: 60 is near, 61 is not, 50 is one step, 49 is none; pressure 5 and 6", function()
    for mp, want in pairs({ [61] = "none", [60] = 1, [50] = 1, [49] = 0 }) do
      fresh(nil, "Priest"); hit(); gmcp.Char.Vitals.mp, gmcp.Char.Vitals.maxmp = tostring(mp), "100"
      local s = ataxiaFightState.manaSignal()
      expect(s and s.steps or "none").toBe(want)
    end
    fresh(); ataxia.afflictions.pressure = 5
    expect(ataxiaFightState.pressureSignal().steps).toBe(1)
    ataxia.afflictions.pressure = 6
    expect(ataxiaFightState.pressureSignal().steps).toBe(0)
  end)
  it("broken limbs are no ready kill until the record's conditions hold: DISPATCH, IMPALE, MIND SCYTHE", function()
    local function steps() return ataxiaFightState.limbSignal().steps end
    fresh(nil, "Shikudo"); hit(); affs({ damagedhead = true })
    expect(steps()).toBe(1)
    expect(ataxiaFightState.limbSignal().why).toContain("he needs us prone")
    affs({ prone = true }); expect(steps()).toBe(1)
    affs({ crushedthroat = true }); expect(steps()).toBe(0)
    fresh(nil, "Runewarden"); hit(); classDetect.state.attackerSpec = "SnB"; affs({ damagedleftleg = true })
    expect(steps()).toBe(1)
    affs({ prone = true }); expect(steps()).toBe(0)
    fresh(nil, "Shikudo"); hit(); affs({ mangledhead = true, stupidity = true })
    expect(steps()).toBe(1)
    affs({ dizziness = true }); expect(steps()).toBe(0)
  end)
  it("a quarter of our health is 0 steps, above it one", function()
    fresh(); hit(); health(25)
    expect(ataxiaFightState.healthSignal().steps).toBe(0)
    fresh(); hit(); hit("Ada", "Magi"); health(26)
    expect(ataxiaFightState.healthSignal().steps).toBe(1)
  end)
  it("the group window: a hit 8 s old is no second attacker, and one attacker counts once", function()
    fresh(); hit("Ada", "Magi"); now = now + 8; hit("Veera"); health(70); vitals()
    expect(state()).toBe("CALM")
    fresh(); hit("Veera"); hit("Veera"); ataxiaDanger.hit("veera"); health(70); vitals()
    expect(#ataxiaFightState.attackers()).toBe(1)
    expect(state()).toBe("CALM")
  end)
end)

describe("the review of 2026-12-18: LEAVE and DEFEND", function()
  it("DEFEND becomes LEAVE at once", function()
    fresh(nil, "Psion"); hit(); lock(3); vitals()
    expect(state()).toBe("DEFEND")
    hit("Ada", "Magi"); vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("inside LEAVE: once more when his kill is ready, and only once", function()
    fresh(); hit(); lock(3); vitals()
    ataxia.afflictions.impatience, ataxia.afflictions.paralysis = true, true
    now = now + 1
    for _ = 1, 4 do vitals() end
    expect(#boxes).toBe(2)
    expect(sounds).toBe(2)
    expect(boxes[2]).toContain("TRUELOCKED")
  end)
  it("the lock and its last piece in one blow: one box and one sound, then one quiet line", function()
    fresh(); hit(); lock(3); vitals()
    ataxia.afflictions.impatience, ataxia.afflictions.paralysis = true, true; vitals()
    expect(#boxes).toBe(1)
    expect(sounds).toBe(1)
    expect(#lines).toBe(1)
    expect(lines[1]).toContain("LEAVE<NavajoWhite> -- <white>")
    expect(lines[1]).toContain("TRUELOCKED")
  end)
  it("a new LEAVE: a quiet line inside 10 s of the last box, also when his kill is ready already, and a box again at 10 s", function()
    local function again(secs, n)
      fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals()
      now = now + 1; ataxia.playersHere = {}; room(2, { s = 1 })
      expect(state()).toBe("RECOVER")
      now = now + secs - 1; lock(n)
      ataxia.afflictions.paralysis = n == 4 or nil
      lines = {}; hit(); vitals()
      expect(state()).toBe("LEAVE")
      return #boxes, sounds, #lines
    end
    for _, r in ipairs({ { 9.9, 3, 1, 1 }, { 10, 3, 2, 0 }, { 5, 4, 1, 1 } }) do
      local b, s, l = again(r[1], r[2])
      expect(b).toBe(r[3]); expect(s).toBe(r[3]); expect(l).toBe(r[4])
    end
  end)
  it("a knight: the walk is offered with its price; a Serpent after the lock has closed: DEFEND", function()
    fresh("Magi", "Infernal"); hit(); lock(3); vitals()
    expect(boxes[1]).toContain("LEAVE: WALK N - LOCKED (A FREE STRIKE IF YOU WALK)")
    fresh("Magi", "Serpent"); hit(); lock(2); ataxia.afflictions.impatience = true; vitals()
    expect(state()).toBe("LEAVE")
    fresh("Magi", "Serpent"); hit(); lock(3); vitals()
    expect(state()).toBe("DEFEND")
  end)
end)

describe("the review of 2026-12-18: hidden health, death, RECOVER", function()
  it("recklessness and blackout hold the last state; a 0 is no death", function()
    for _, hide in ipairs({ function() ataxia_healthHidden = function() return "recklessness" end; health(100) end,
      function() ataxia.afflictions.blackout = true; health(0) end }) do
      fresh(); hit(); health(20); vitals()
      expect(state()).toBe("LEAVE")
      hide()
      for _ = 1, 20 do now = now + 1; hit(); vitals() end
      expect(state()).toBe("LEAVE")
      expect(ataxiaFightState.health()).toBeNil()
    end
  end)
  it("the debt of numbness counts", function()
    fresh(); health(60); ataxia_numbDebt = function() return 2000 end
    expect(ataxiaFightState.health()).toBe(40)
  end)
  it("the death line ends the fight, its hits, its alarms and a leave that waits (trigger 407)", function()
    fresh(); hit(); lock(3); Algedonic.killBox("catastrophe", "x"); vitals()
    key(); boxes, sent = {}, {}
    ataxiaBasher_onDeath = function() end
    body("src_new/triggers/levi_ataxia/for_levi/leviticus/407_Player_Slain.lua")()
    expect(ataxia_leaving()).toBe(false)
    expect(sent[1]).toBe("clearqueue free")
    vitals()
    expect(state()).toBe("CALM")
    expect(#boxes).toBe(0)
    now = now + 1; hit(); lock(0); vitals() -- a new fight: the old alarm box is no signal
    expect(state()).toBe("CALM")
  end)
  it("a room where nobody is on us never raises a state", function()
    fresh(); hit(); vitals()
    room(2, { s = 1 }); ataxia.playersHere = {}; lock(3); health(20)
    for _ = 1, 5 do now = now + 1; vitals() end
    expect(#boxes).toBe(0)
  end)
  it("a room change empties the hits and keeps the fight open (the grace); he raises it again when he is here", function()
    fresh(); hit(); health(60); vitals()
    room(2, { s = 1 }); ataxia.playersHere = {}; now = now + 1
    expect(ataxiaFightState.gate()).toBeNil()
    ataxia.playersHere = { "Veera" }; lock(3); vitals()
    expect(state()).toBe("LEAVE")
  end)
  it("after a leave: RECOVER, no box, then one READY line when 80% and no lock piece held for 8 s", function()
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); health(50); vitals(); boxes, sounds = {}, 0
    ataxia.playersHere = {}; room(2, { s = 1 })
    expect(state()).toBe("RECOVER")
    expect(lines[#lines]).toContain("RECOVER")
    health(85); now = now + 20; vitals()
    expect(state()).toBe("RECOVER") -- the lock pieces stand
    lock(0); health(79); vitals()
    expect(state()).toBe("RECOVER")
    health(80); now = now + 1; vitals(); now = now + 6.9; vitals()
    expect(state()).toBe("RECOVER")
    health(79); vitals(); health(80); now = now + 7.9; vitals() -- a break: the 8 s start again
    expect(state()).toBe("RECOVER")
    now = now + 0.2; vitals(); vitals()
    expect(state()).toBe("CALM")
    expect(lines[#lines]).toContain("READY")
    expect(#lines).toBe(2)
    expect(#boxes + sounds).toBe(0)
  end)
  it("READY waits for 8 s without a hit too", function()
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals(); now = now + 1
    ataxia.playersHere = {}; room(2, { s = 1 }); lock(0); now = now + 1
    ataxiaTemp.fightState.lastHit = now + 4 -- a hit of one who is gone again
    now = now + 11.9; vitals()
    expect(state()).toBe("RECOVER")
    now = now + 0.2; vitals()
    expect(lines[#lines]).toContain("READY")
  end)
  it("RECOVER: he arrives, one line; his kill near again, the box; with him here no READY", function()
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals(); boxes = {}
    ataxia.playersHere = { "Veera" }; room(2, { s = 1 }); vitals()
    expect(#boxes).toBe(0) -- the list is still the old room's
    ataxia.playersHere = {}; lock(1); now = now + 1; vitals()
    expect(#lines).toBe(1)
    ataxia.playersHere = { "Veera" }; vitals(); vitals()
    expect(#lines).toBe(2)
    expect(lines[2]).toContain("FOLLOWED")
    now = now + 10; lock(3); vitals()
    expect(#boxes).toBe(1)
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals(); ataxia.playersHere = {}; room(2, { s = 1 })
    lock(0); now = now + 1; ataxia.playersHere = { "Veera" }; vitals()
    expect(state()).toBe("CALM")
    expect(lines[#lines]).toContain("FOLLOWED")
  end)
  it("he still hits us by lines that name nobody: `Health lost` keeps a danger open, and starts none", function()
    local HURT = "src_new/triggers/levi_ataxia/for_levi/leviticus/351_Health_Lost_By_Type.lua"
    local function hurt() matches = { "Health lost: 500 (cutting).", "500", "cutting" }; body(HURT)() end
    fresh(); hit(); lock(3); vitals()
    for _ = 1, 6 do now = now + 5; hurt(); vitals() end
    expect(state()).toBe("LEAVE")
    fresh(); hit(); vitals()
    for _ = 1, 3 do now = now + 5; hurt(); vitals() end
    expect(ataxiaFightState.gate()).toBe("no player attacks us")
  end)
  it("trigger 032 reads the knight's blows that name no limb, with every pronoun", function()
    local HIT = "src_new/triggers/levi_ataxia/for_levi/leviticus/determine_class/032_Someone_Hit_Us.lua"
    for _, row in ipairs({ "Lightning-quick, Arcturus jabs you with a Scimitar of Eagles.",
      "Arcturus slashes into you with a Scimitar of Eagles!", "Arcturus swings a Scimitar of Eagles at you with all his might.",
      "Arcturus swings a Scimitar of Eagles at you with all her might.",
      "Arcturus swings a Scimitar of Eagles at you with all faes might." }) do
      fresh()
      local m = TL.captures(TL.patterns(HIT), row)
      expect(m ~= nil).toBe(true)
      matches = m; body(HIT)()
      expect(ataxiaFightState.attackers()[1]).toBe("Arcturus")
    end
    expect(TL.captures(TL.patterns(HIT), "Arcturus slashes into Tabethys with a Scimitar of Eagles.")).toBeNil()
  end)
end)

describe("the second review of 2026-12-18: the advice", function()
  local function certain() isAffCertainV3 = function() return true end end
  it("there is no PRESS: our lock on him is a fact at the end of a line, and changes neither the state nor the box", function()
    fresh(nil, "Psion"); hit(); lock(3); certain(); vitals()
    expect(state()).toBe("DEFEND")
    expect(lines[1]).toContain(", he is locked.")
    fresh(); hit(); lock(3); certain(); gmcp.IRE = { Target = { Info = { hpperc = "3%" } } }; vitals()
    expect(state()).toBe("LEAVE")
    expect(boxes[1]:find("is locked")).toBeNil()
    expect(decisions[1]).toContain(", he is locked")
    expect(ataxiaFightState.ours).toBeNil(); expect(ataxiaFightState.cfg("race")).toBeNil()
  end)
  it("he is locked: not for a belief, not with a second attacker, not for another one than our target", function()
    for _, set in ipairs({ function() haveAff = function() return true end; hit() end, function() certain(); hit(); hit("Zed", "Magi") end,
      function() certain(); hit("Ada", "Psion") end, function() certain(); isAffCertainV3 = nil; hit() end }) do
      fresh(nil, "Psion"); set(); lock(3); vitals()
      expect((decisions[1] or ""):find("is locked, *$") or (decisions[1] or ""):find("he is locked")).toBeNil()
    end
  end)
  it("DEFEND speaks again: his kill is ready, or another kind of danger; at most one line in 5 s", function()
    fresh(nil, "Psion"); hit(); lock(3); vitals()
    ataxia.afflictions.impatience, ataxia.afflictions.paralysis = true, true
    now = now + 4.9; hit(); vitals()
    expect(#lines).toBe(1)
    now = now + 0.1; vitals(); vitals()
    expect(#lines).toBe(2)
    expect(lines[2]).toContain("TRUELOCKED")
    lock(0); health(20); now = now + 4.9; hit(); vitals()
    expect(#lines).toBe(2)
    now = now + 0.2; vitals()
    expect(#lines).toBe(3)
    expect(lines[3]).toContain("HEALTH 20%")
    for _ = 1, 30 do now = now + 1; hit(); vitals() end -- the same danger: nothing new
    expect(#lines).toBe(3)
    expect(#boxes).toBe(0)
  end)
  it("PRESS is no advice state in the code that names the states: only 'no PRESS' and 'why PRESS went' remain", function()
    for _, p in ipairs({ LEVI .. "ataxia/misc_scripts/054_Fight_State.lua", LEVI .. "ataxia/misc_scripts/055_Leave.lua",
        "src_new/triggers/levi_ataxia/for_levi/leviticus/407_Player_Slain.lua", ALIAS }) do
      local n = 0
      for l in read(p):gmatch("[^\n]+") do
        n = n + 1
        if l:find("%f[%a]PRESS%f[%A]") and not l:find("no PRESS", 1, true) and not l:find("why PRESS went", 1, true) then
          error(p .. ":" .. n .. " still names PRESS as a state: " .. l)
        end
      end
    end
  end)
  it("one danger by two signals is one kind: FLURRY by the spirit, then by its alarm box", function()
    fresh(nil, "Psion"); hit(); ataxia.afflictions.asthma, ataxia.afflictions.unweavingspirit = true, 2; vitals()
    now = now + 6; hit(); Algedonic.killBox("psionFlurry", "x"); vitals()
    expect(ataxiaFightState.boxSignal().what).toBe("FLURRY")
    expect(#lines).toBe(1)
  end)
  it("LEAVE: another kind of danger is a quiet line inside the box gap, a box after it", function()
    for _, r in ipairs({ { 6, 1, 1 }, { 10, 2, 0 } }) do
      fresh(); hit(); lock(3); vitals()
      now = now + r[1]; lock(0); hit(); hit("Ada", "Magi"); health(30); vitals()
      expect(#boxes).toBe(r[2])
      expect(#lines).toBe(r[3])
    end
  end)
  it("two dangers that take turns: the early ready box once in 10 s; a danger that is new shows at once", function()
    -- Lock at one step (box), ready (early box), then health at one step (quiet line) and at ready: no third box at 7 s.
    fresh(); hit(); lock(3); vitals()
    now = now + 1; ataxia.afflictions.impatience, ataxia.afflictions.paralysis = true, true; vitals()
    expect(#boxes).toBe(2)
    now = now + 5; lock(0); ataxia.afflictions.paralysis = nil; health(40); hit(); vitals()
    now = now + 1; health(20); hit(); vitals()
    expect(#boxes).toBe(2)
    expect(sounds).toBe(2)
    expect(lines[#lines]).toContain("HEALTH 20%")
    -- The same first box, then a kind that the last 10 s did not show, at ready: it shows at once.
    fresh(); hit(); lock(3); vitals()
    now = now + 1; lock(0); health(20); hit(); vitals()
    expect(#boxes).toBe(2)
    -- The same inside 10 s of an early box: a kind and name not shown yet (PRESSURE 6) does not wait for it.
    fresh(); hit(); lock(3); vitals()
    now = now + 1; ataxia.afflictions.impatience, ataxia.afflictions.paralysis = true, true; vitals()
    now = now + 5; lock(0); ataxia.afflictions.paralysis = nil; health(40); hit(); vitals()
    expect(#boxes).toBe(2)
    now = now + 1; ataxia.afflictions.pressure = 6; hit(); vitals()
    expect(#boxes).toBe(3)
    expect(boxes[3]).toContain("PRESSURE 6")
  end)
  it("a death ends the gap between boxes: the next fight's first LEAVE is a box", function()
    fresh(); hit(); lock(3); vitals()
    expect(#boxes).toBe(1)
    ataxiaFightState.onDeath(); lock(0); vitals()
    now = now + 5; hit(); lock(3); vitals()
    expect(#boxes).toBe(2)
  end)
  it("one heavy blow (72% to 42% in 2 s) is LEAVE, though the fall of 8 s is under 4% a second", function()
    fresh(); hit(); health(72); vitals()
    for _ = 1, 8 do now = now + 1; hit(); vitals() end
    expect(state()).toBe("CALM")
    now = now + 1; hit(); health(42); vitals() -- 30% in the last 8 s at 3.75% a second: the rate alone says nothing
    expect(ataxiaFightState.lossRate() < ataxiaFightState.HP_RATE).toBe(true)
    expect(state()).toBe("LEAVE")
    expect(decisions[#decisions]).toContain("a blow of 30%")
  end)
  it("the blow is read from the highest reading to a later lower one: a sip after it hides nothing, a gain before it is no fall", function()
    fresh(); hit(); health(72); vitals()
    for _ = 1, 8 do now = now + 1; vitals() end
    now = now + 1; health(44); vitals()
    now = now + 1; health(50); vitals() -- a sip: first to last reading is 22% in 8 s, and the rate alone says nothing
    expect(ataxiaFightState.blowDrop()).toBe(28)
    expect(ataxiaFightState.lossRate() < ataxiaFightState.HP_RATE).toBe(true)
    expect(ataxiaFightState.healthSignal() ~= nil).toBe(true)
    fresh(); hit(); health(40); vitals()
    now = now + 1; health(72); vitals()
    now = now + 1; health(70); vitals()
    expect(ataxiaFightState.blowDrop()).toBe(2)
    now = now + 5; health(65); vitals() -- the blow leaves the 3 s
    expect(ataxiaFightState.blowDrop()).toBe(0)
  end)
  it("no blow bar for a slow fall (3% a second to 47%, the box of 311.6 s that was removed), a small blow or health above half", function()
    fresh(); hit(); health(77); vitals()
    for i = 1, 10 do now = now + 1; hit(); health(77 - 3 * i); vitals() end
    expect(state()).toBe("CALM")
    expect(ataxiaFightState.blowDrop() < ataxiaFightState.HP_BLOW).toBe(true)
    fresh(); hit(); health(90); vitals()
    for _ = 1, 8 do now = now + 1; hit(); vitals() end
    now = now + 1; hit(); health(60); vitals() -- 30% in the last 3 s, but still over half
    expect(state()).toBe("CALM")
    fresh(); hit(); health(60); vitals()
    for _ = 1, 6 do now = now + 1; hit(); vitals() end
    now = now + 1; hit(); health(46); vitals() -- under half, 14% in the last 3 s, and 2% a second over 7 s
    expect(state()).toBe("CALM")
  end)
  it("by air the room number stays: the people below neither follow nor raise LEAVE, and to land is not to leave", function()
    fresh("Magi", "Priest"); ataxia_artefact = function() return {} end
    room(1, { n = 2 }, {}, "Room 1"); now = now + 1; hit(); lock(3); key(); vitals()
    boxes, lines = {}, {}; now = now + 1
    room(1, { n = 2 }, {}, "Flying above Room 1"); vitals()
    expect(ataxia_leaving()).toBe(false)
    expect(state()).toBe("RECOVER")
    expect(#boxes).toBe(0)
    expect(#lines).toBe(1) -- RECOVER, and no FOLLOWED
    ataxia.playersHere = {}; now = now + 1; hit(); vitals() -- he came up
    expect(state()).toBe("LEAVE")
    now = now + 1; room(1, { n = 2 }, {}, "Room 1")
    expect(state()).toBe("LEAVE")
  end)
  it("a flight without our key is a leave too", function()
    fresh(); room(1, { n = 2 }, {}, "Room 1"); now = now + 1; hit(); lock(3); vitals(); now = now + 1
    room(1, { n = 2 }, {}, "Flying above Room 1")
    expect(state()).toBe("RECOVER")
    expect((ataxiaFightState.present())).toBe(false)
  end)
  it("a leave that no room packet shows still empties the room (F.onLeft)", function()
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals(); now = now + 1
    ataxiaFightState.onLeft()
    expect((ataxiaFightState.present())).toBe(false)
  end)
  it("the group danger at the hit, before the vitals: one box, and it is the LEAVE", function()
    fresh(); ataxia.settings.autoEpitomise = false; health(45); hit("Veera"); hit("Ada", "Magi")
    expect(#boxes).toBe(1)
    expect(boxes[1]).toContain("LEAVE: ")
    vitals()
    expect(#boxes).toBe(1)
  end)
  it("health at half falls for a reason only from 4% a second", function()
    for _, r in ipairs({ { 47.2, "CALM" }, { 43, "LEAVE" } }) do
      fresh(); hit(); health(55); vitals(); now = now + 3; hit(); health(r[1]); vitals()
      expect(state()).toBe(r[2])
    end
  end)
  it("a fight that ends takes its faults with it, also below five", function()
    fresh(); hit(); local real = ataxiaFightState.lockSignal
    ataxiaFightState.lockSignal = function() error("boom") end
    for _ = 1, 3 do vitals() end
    ataxiaFightState.lockSignal = real
    expect(ataxiaTemp.fightState.faults).toBe(3)
    now = now + 11; vitals()
    expect(ataxiaTemp.fightState.faults).toBe(0)
  end)
  it("`Health lost` holds DEFEND open too", function()
    fresh(nil, "Psion"); hit(); lock(3); vitals()
    for _ = 1, 4 do now = now + 5; ataxiaFightState.onHurt(); vitals() end
    expect(state()).toBe("DEFEND")
  end)
  it("hidden health ends the loss rate: the reading after it is no fall", function()
    fresh(); hit(); health(95); vitals(); now = now + 1
    ataxia_healthHidden = function() return "recklessness" end; vitals(); now = now + 1
    ataxia_healthHidden = nil; health(48); vitals()
    expect(ataxiaFightState.lossRate()).toBe(0)
    expect(state()).toBe("CALM")
  end)
  it("READY waits while his kill is one step away", function()
    fresh(); room(1, { n = 2 }); now = now + 1; hit(); lock(3); vitals(); now = now + 1
    ataxia.playersHere = {}; room(2, { s = 1 }); lock(0)
    ataxia.afflictions.pressure = 3
    for _ = 1, 20 do now = now + 1; vitals() end
    expect(state()).toBe("RECOVER")
    ataxia.afflictions.pressure = nil
    for _ = 1, 9 do now = now + 1; vitals() end
    expect(lines[#lines]).toContain("READY")
  end)
  it("a leave long after the last hit is no RECOVER", function()
    for _, r in ipairs({ { 19, true }, { 21, false } }) do
      fresh(); health(50); hit(); vitals(); now = now + r[1]
      expect(ataxiaFightState.onLeft()).toBe(r[2])
    end
  end)
  it("mana is not read while health is hidden", function()
    fresh(nil, "Priest"); hit(); gmcp.Char.Vitals.mp, gmcp.Char.Vitals.maxmp = "58", "100"
    expect(ataxiaFightState.manaSignal().steps).toBe(1)
    ataxia_healthHidden = function() return "recklessness" end
    expect(ataxiaFightState.manaSignal()).toBeNil()
  end)
end)

local LINE = "queue addclearfull free lvmove"

describe("pvpleave: the move", function()
  it("a Serpent evades, as one queue entry", function()
    fresh(); key()
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
    expect(sent[2]).toBe(LINE)
    expect(#sent).toBe(2)
  end)
  it("another class walks, Bard and Jester roll faster", function()
    fresh("Magi"); key()
    expect(sent[1]).toBe("setalias lvmove stand/n")
    fresh("Bard"); ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = true, true; key()
    expect(sent[1]).toBe("setalias lvmove somersault n")
  end)
  it("back the way we came, or the way that was typed", function()
    fresh("Magi")
    room(1, { n = 2, e = 3 }); room(5, { n = 9, w = 1 })
    key()
    expect(sent[1]).toBe("setalias lvmove stand/w")
    fresh("Magi"); key("east")
    expect(sent[1]).toBe("setalias lvmove stand/e")
    fresh("Magi"); key("nw")
    expect(#sent).toBe(0)
    expect(lines[1]).toContain("no exit nw")
  end)
  it("wings go first, past the queue, also paralysed and impaled; not indoors", function()
    for _, aff in ipairs({ "none", "paralysis", "impaled" }) do
      fresh(); mmp.settings.duanathar = true
      ataxia.afflictions[aff] = true
      key()
      expect(#sent).toBe(2)
      expect(sent[1]).toBe("clearqueue all") -- a round that waits in the queue does not go with us
      expect(sent[2]).toBe("say duanathar")
    end
    fresh(); mmp.settings.duanathar = true; gmcp.Room.Info.details = { "indoors" }; key()
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
  end)
  it("the ring: outdoors, and only when nobody on us brings a flyer down", function()
    local function ring() ataxia_artefact = function(p) return p == "flying" and {} or nil end end
    fresh(nil, "Sentinel"); ring(); hit(); key()
    expect(sent[1]).toBe("setalias lvmove stand/fly")
    for _, cls in ipairs({ "Magi", "Alchemist", "Pariah", "Dragon" }) do
      fresh(nil, cls); ring(); hit(); key()
      expect(sent[1]).toBe("setalias lvmove stand/evade n")
    end
    fresh(nil, "Sentinel"); ring(); hit(); hit("Ada", "Magi"); key()
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
    for _, place in ipairs({ { "indoors" }, { "underwater" } }) do
      fresh(nil, "Sentinel"); ring(); gmcp.Room.Info.details = place; key()
      expect(sent[1]).toBe("setalias lvmove stand/evade n")
    end
    fresh(nil, "Sentinel"); ring(); gmcp.Room.Info.name = "Flying above a road"; key()
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
  end)
  it("what the tower left behind does not ground us in a duel: the latch, the switch, the affixes", function()
    local S = function() return ataxia.mnemosyne.swarm end
    for _, left in ipairs({ function() S().grounded = true end, function() mnemDeluge = true end,
      function() S()._cfg = function() return { fly = false } end end,
      function() ataxia.mnemosyne.runHasAffix = function() return true end end }) do
      fresh(nil, "Sentinel")
      ataxia_artefact = function() return {} end
      left(); key()
      expect(sent[1]).toBe("setalias lvmove stand/fly")
    end
  end)
  it("bad legs: one leg and standing walks, one leg and prone tumbles, both tumble", function()
    fresh("Magi"); ataxia.afflictions.damagedleftleg = true; key()
    expect(sent[1]).toBe("setalias lvmove stand/n")
    fresh("Magi"); ataxia.afflictions.damagedleftleg, ataxia.afflictions.prone = true, true; key()
    expect(sent[1]).toBe("setalias lvmove tumble n")
    fresh("Magi"); ataxia.afflictions.damagedleftleg, ataxia.afflictions.brokenrightleg = true, true; key()
    expect(sent[1]).toBe("setalias lvmove tumble n")
  end)
  it("each thing that binds us is named, and the order still goes into the queue that waits for it", function()
    for _, aff in ipairs({ "webbed", "entangled", "transfixation", "paralysis", "bound", "daeggerimpale", "stun", "sleeping" }) do
      fresh(); ataxia.afflictions[aff] = true; key()
      expect(sent[2]).toBe(LINE)
      expect(lines[1]).toContain("AFTER " .. aff:upper())
    end
  end)
  it("slowed: one plain command", function()
    fresh("Magi"); ataxia.afflictions.aeon = true; key()
    expect(table.concat(sent, "|")).toBe("clearqueue all|n")
    fresh("Magi"); ataxia.retardation, retardDropDetectionTimer = true, 1; key() -- the room's retardation is no affliction
    expect(table.concat(sent, "|")).toBe("clearqueue all|n")
    retardDropDetectionTimer = nil
  end)
end)

describe("pvpleave: the hold", function()
  it("a round, a clear and a class cure wait; a typed stop lets them go", function()
    fresh(); key(); sent = {}
    ataxia.vitals.bal = false
    send("queue addclearfull freestand dstab Veera curare")
    send("queue addclear freestand wield shield;dstab Veera curare")
    send("queue prepend eqbal stand")
    send("cq all")
    expect(#sent).toBe(0)
    send("queue add free diagnose"); send("curing prioaff asthma")
    expect(#sent).toBe(2)
    expect(select(2, Algedonic.killShield())).toBe("pvpleave waits to leave")
    key("stop")
    sent = {}
    send("queue addclearfull freestand dstab Veera curare")
    expect(#sent).toBe(1)
  end)
  it("a true lock breaks anyway", function()
    fresh(); key(); lock(4)
    expect(ataxia_activeCureHeldForEscape()).toBe(false)
  end)
  it("ends by the room change, and the round goes", function()
    fresh(); key()
    room(2, { s = 1 })
    expect(ataxia_leaving()).toBe(false)
    sent = {}
    send("queue addclearfull freestand dstab Veera curare")
    expect(#sent).toBe(1)
  end)
  it("ends in the air for a flight, where the room number stays", function()
    fresh(nil, "Sentinel"); ataxia_artefact = function() return {} end; key()
    room(1, { n = 2 }, {}, "Flying above Room 1")
    expect(ataxia_leaving()).toBe(false)
  end)
  it("pressed while flying: the walk goes, the hold stays in the air, ends by the next room, and the attacks come back", function()
    local ATTACK = "queue addclearfull freestand dstab Veera curare"
    fresh("Magi", "Priest"); ataxia_artefact = function() return {} end
    room(1, { n = 2 }, {}, "Flying above Room 1"); now = now + 1; hit(); lock(3); vitals()
    key()
    expect(sent[1]).toBe("setalias lvmove stand/n") -- the fly option says "we are in the air": the way out is the exit
    expect(sent[2]).toBe(LINE)
    expect(#sent).toBe(2)
    expect(ataxiaTemp.leave.order.up).toBe(true)
    now = now + 1; vitals()
    expect(ataxia_leaving()).toBe(true) -- the air under us is not an end (o.up): without it this ended at the first packet
    sent = {}; send(ATTACK)
    expect(#sent).toBe(0)
    room(2, { s = 1 }, {}, "Flying above Room 2") -- the next room, still in the air
    expect(ataxia_leaving()).toBe(false)
    send(ATTACK)
    expect(sent[#sent]).toBe(ATTACK)
  end)
  it("pressed while flying and not moving: the hold ends by the limit and the attacks come back", function()
    fresh("Magi", "Priest"); ataxia_artefact = function() return {} end
    room(1, { n = 2 }, {}, "Flying above Room 1"); now = now + 1; hit(); lock(3); vitals()
    ataxia.vitals.bal = false; key()
    now = now + 9.9
    expect(ataxia_leaving()).toBe(true)
    now = now + 0.2; sent = {}
    send("queue addclearfull freestand dstab Veera curare")
    expect(sent[#sent]).toBe("queue addclearfull freestand dstab Veera curare")
    expect(ataxia_leaving()).toBe(false)
    expect(lines[#lines]).toContain("NOT OUT")
  end)
  it("ends by the limit, also with no packet and no timer", function()
    fresh(); ataxia.vitals.bal = false; key()
    now = now + 9.9
    expect(ataxia_leaving()).toBe(true)
    now = now + 0.2; sent = {}
    send("queue addclearfull freestand dstab Veera curare")
    expect(table.concat(sent, "|")).toBe("clearqueue free|queue addclearfull freestand dstab Veera curare") -- no walk later
    expect(lines[#lines]).toContain("NOT OUT")
  end)
  it("ends by the game's word when there is no other way", function()
    fresh("Magi"); gmcp.Room.Info.exits = { n = 2 }; key()
    expect(gameLine("There is no exit in that direction.")).toBe(true)
    expect(ataxia_leaving()).toBe(false)
    expect(lines[#lines]).toContain("no exit there")
  end)
  it("a tumble that has begun gets its own time", function()
    fresh("Magi"); ataxia.afflictions.damagedleftleg, ataxia.afflictions.damagedrightleg = true, true; key()
    now = now + 8
    gameLine("You begin to tumble agilely to the north.")
    now = now + 5; vitals()
    expect(ataxia_leaving()).toBe(true)
    expect(count(sent, LINE)).toBe(1)
  end)
end)

describe("pvpleave: the press is not lost", function()
  it("paralysed: it waits in the game's queue, is not sent twice, and the cure does not double it", function()
    fresh(); ataxia.vitals.bal = false; ataxia.afflictions.paralysis = true
    for _ = 1, 10 do key(); now = now + 0.2; vitals() end
    expect(count(sent, LINE)).toBe(1)
    ataxia.afflictions.paralysis, ataxia.vitals.bal = nil, true
    raiseEvent("aff cured", "paralysis")
    expect(count(sent, LINE)).toBe(1)
    room(2, { s = 1 })
    expect(ataxia_leaving()).toBe(false)
  end)
  it("able to move for a second and still here: it goes again", function()
    fresh(); key(); vitals()
    now = now + 1.1; vitals()
    expect(count(sent, LINE)).toBe(2)
  end)
  it("a held key keeps the order alive, each press from its own time", function()
    fresh(); ataxia.afflictions.paralysis = true
    for _ = 1, 8 do key(); now = now + 2 end
    expect(ataxia_leaving()).toBe(true)
  end)
end)

describe("pvpleave: the game refuses", function()
  it("every line of trigger 819 is read, with the next move", function()
    local ROWS = {
      { "There is no exit in that direction.", "setalias lvmove stand/e" },
      { "A wall blocks your way.", "setalias lvmove stand/e" },
      { "Seurimas stops you from moving that way.", "setalias lvmove stand/e" },
      { "A wall bars your path.", "setalias lvmove stand/e" },
      { "You must be standing first.", "setalias lvmove tumble n" },
      { "The hands of the grave grasp at your ankles and throw you off balance.", "setalias lvmove tumble n" },
      { "A rite of piety prevents you from leaving.", "setalias lvmove tumble n" },
      { "You struggle to move, the very air rebelling against your passage.", "setalias lvmove tumble n" },
      { "You slip and fall on the ice as you try to leave.", "setalias lvmove tumble n" },
      { "You cannot move as both your legs are crippled.", "setalias lvmove tumble n" },
      { "As you turn away from Crixos, he delivers a vicious blow to your back, a jolt of power throwing you", "setalias lvmove tumble n" },
      { "As you turn away from Ada, she delivers a vicious blow to your back, a jolt of power throwing you", "setalias lvmove tumble n" },
      { "As you turn away from Ada, fae delivers a vicious blow to your back, a jolt of power throwing you", "setalias lvmove tumble n" },
      { "You cease your tumbling.", "setalias lvmove stand/n" },
    }
    for _, r in ipairs(ROWS) do
      fresh("Magi"); key(); sent = {}
      expect(gameLine(r[1])).toBe(true)
      expect(sent[1]).toBe(r[2])
      expect(sent[2]).toBe(LINE)
    end
  end)
  it("no evade that way: the same way on foot", function()
    fresh(); key(); sent = {}
    gameLine("You can't evade in that direction.")
    expect(sent[1]).toBe("setalias lvmove stand/n")
  end)
  it("the new move goes out also off balance, where the same queue line would be a repeat", function()
    fresh(); ataxia.vitals.bal = false; key()
    gameLine("You can't evade in that direction.")
    expect(count(sent, LINE)).toBe(2)
  end)
  it("no flight: on foot", function()
    for _, text in ipairs({ "You cannot fly indoors.", "You are gripped with fear - you cannot leave the ground.",
      "As you attempt to take to the air a black swarm of insects suddenly explodes from a slender" }) do
      fresh(nil, "Sentinel"); ataxia_artefact = function() return {} end; key(); sent = {}
      expect(gameLine(text)).toBe(true)
      expect(sent[1]).toBe("setalias lvmove stand/evade n")
    end
  end)
  it("wings that do not lift us: by the line at once, without a line after 1.5 s", function()
    fresh(); mmp.settings.duanathar = true; key(); sent = {}
    gameLine("The wings flare with power and shoot you quickly towards the ceiling, stopping just short of impact")
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
    fresh(); mmp.settings.duanathar = true; key(); sent = {}
    now = now + 1.6; vitals()
    expect(sent[1]).toBe("setalias lvmove stand/evade n")
  end)
  it("three moves for one press, then it stops and says so", function()
    fresh("Magi"); gmcp.Room.Info.exits = { n = 1, e = 2, s = 3, w = 4 }; key()
    for _ = 1, 5 do gameLine("A wall blocks your way.") end
    expect(count(sent, LINE)).toBe(3)
    expect(ataxia_leaving()).toBe(false)
  end)
  it("with no order the lines do nothing", function()
    fresh()
    gameLine("A wall blocks your way.")
    expect(#sent).toBe(0)
  end)
end)

describe("the review of 2026-12-18: the hold, piece by piece", function()
  -- What waits (nothing leaves), and what goes: { in, out }.
  local HELD = {
    "queue addclearfull freestand wield left lyre;bladedance Veera", "wield scythe;queue addclear free shadow reap Veera",
    "queue addclear free stand;queue add freestand cast magma at Veera;assess Veera", "queue add free weave overhand Veera",
    "queue add eq deadeyes Veera asthma", "queue prepend free give bomb to Veera", "queue insert free 1 dstab Veera curare",
    "queue insert 1 free dstab Veera curare", "dstab Veera curare kalmia", "cq all", "cq eqbal", "clearqueue all", "clearqueue free",
    "some command that nobody knows", "touch shield", "cq all;touch shield", "queue addclear free touch shield", "cq all;shield",
    "queue addclear freestand curseward", "touch tentacle Veera", "g body;stand;parry left leg;slash Veera",
  }
  local GOES = {
    { "queue prepend eqbal dragonflex", "queue add eqbal dragonflex" }, { "cq all;psi manipulate touch tree", "psi manipulate touch tree" },
    { "queue addclear class recite haidar", "queue add class recite haidar" }, { "cq all;endure;touch shield", "endure" },
    { "queue addclear free restore", "queue add free restore" }, { "queue addclear eqbal restore", "queue add eqbal restore" },
    { "cq all;touch tree", "touch tree" }, { "clearqueue all;touch tree", "touch tree" }, { "cq all;diagnose", "diagnose" },
    { "cq all|chrono accelerate boost", "chrono accelerate boost" }, { "writhe", "writhe" }, { "fitness", "fitness" },
    { "pt Veera: flying!", "pt Veera: flying!" }, { "curing prioaff asthma", "curing prioaff asthma" },
    { "curing queue insert 1 ginseng", "curing queue insert 1 ginseng" }, { "queue add free diagnose", "queue add free diagnose" },
    { "wield left lyre;touch tree", "touch tree" }, { "parry head;queue addclear free diagnose", "parry head;queue add free diagnose" },
  }
  it("every attack, automatic shield and clear waits, with one line for all of them", function()
    fresh("Magi"); ataxia.afflictions.paralysis = true; key(); sent, lines = {}, {}
    for _, c in ipairs(HELD) do send(c) end
    expect(table.concat(sent, "|")).toBe("")
    expect(#lines).toBe(1)
    expect(lines[1]).toContain("attacks wait until you are out")
    expect(ataxia_leaving()).toBe(true)
  end)
  it("every cure and every free command goes, without its clear", function()
    for _, r in ipairs(GOES) do
      fresh("Magi"); ataxia.afflictions.paralysis = true; key(); sent = {}
      send(r[1])
      expect(table.concat(sent, "|")).toBe(r[2])
    end
  end)
  it("the player's own separator is cut too; a stand goes when we are prone", function()
    fresh("Magi"); ataxia.settings.separator = "::"; ataxia.afflictions.prone = true; key(); sent = {}
    send("cq all::stand"); send("parry left leg::slash Veera"); send("cq all::diagnose::parry head")
    expect(table.concat(sent, "|")).toBe("stand|diagnose::parry head")
    ataxia.afflictions.prone = nil; sent = {}; send("stand")
    expect(#sent).toBe(0)
  end)
  it("with no order every line is untouched", function()
    fresh("Magi")
    for _, c in ipairs(HELD) do expect(ataxiaLeave.filter(c)).toBe(c) end
  end)
  it("what the player types: the real aliases move, shield and cure", function()
    local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
    local function typed(file, ...) matches = { ... }; body(A .. file)() end
    local function waiting(cls)
      fresh(cls or "Magi"); gmcp.Room.Info.exits = { n = 2, e = 3, w = 4 }; ataxia.afflictions.paralysis = true; key(); sent = {}
      ataxia.getMount = function() return "horse" end
    end
    jumping, gliding = false, false
    for _, r in ipairs({ { "movement/003_East.lua", "stand/e" }, { "movement/004_West.lua", "stand/w" },
      { "018_TUMBLE.lua", "tumble e", "tu e", "e" }, { "015_FLYING.lua", "spur horse skyward" },
      { "010_GALLOP.lua", "stand/gallop e", "ga e", "e" },
      { "blademaster/002_Evade_Direction.lua", "evade east", "ee", "e", "Blademaster" },
      { "combat_aliases/018_Evade_Stand.lua", "evade e", "evade e", "e" } }) do
      waiting(r[5]); typed(r[1], r[3], r[4])
      expect(table.concat(sent, "|")).toBe("setalias lvmove " .. r[2] .. "|queue addclearfull free lvmove")
      expect(ataxia_leaving()).toBe(true)
    end
    waiting(); typed("movement/001_North.lua") -- the way that the order has already
    expect(#sent).toBe(0)
    waiting(); typed("014_DUANATHAR.lua")
    expect(table.concat(sent, "|")).toBe("clearqueue all|say duanathar")
    waiting(); typed("combat_aliases/015_Diagnose.lua"); typed("026_TOUCH_TREE.lua"); typed("depthswalker/012_Accelerate.lua")
    expect(table.concat(sent, "|")).toBe("diagnose|touch tree|chrono accelerate boost")
    waiting(); typed("combat_aliases/004_shielding_cward.lua", "ts", "ts")
    expect(sent[#sent]).toContain("touch shield")
    expect(sent[#sent]:find("addclear")).toBeNil()
    sent = {}; send("touch shield")
    expect(#sent).toBe(0) -- the mark is for one line
  end)
  it("the attack keys build no round and say so once; the prompt's retry is gated; an old-target clear is not sent", function()
    fresh("Magi"); key(); lines = {}
    expect(ataxia_pvpPress("zz")).toBe(true); expect(ataxia_pvpPress("zz")).toBe(true)
    expect(#lines).toBe(1)
    ataxiaTemp.attackQueue = { entries = { { command = "dstab veera", queue = "free" } }, names = {} }
    sent = {}
    expect((ataxia_roundTargetChanged("Veera", "Ada"))).toBe(false)
    expect(#ataxiaTemp.attackQueue.entries).toBe(1)
    ataxiaTemp.roundSend = { aliases = {}, queued = { free = true }, heldAt = now }
    ataxia_roundTargetChanged()
    expect(#sent).toBe(0)
    key("stop")
    expect(ataxia_pvpPress("zz")).toBe(false)
    expect(read(LEVI .. "ataxia/010_Prompt_Running.lua")).toContain("blademaster.retryTick and not (ataxia_leaving and ataxia_leaving())")
  end)
  it("a class cure waits only while the move can run now", function()
    fresh(); ataxia.afflictions.asthma = true; key()
    expect((ataxia_activeCureHeldForEscape())).toBe(true)
    for _, hold in ipairs({ function() ataxia.afflictions.paralysis = true end, function() ataxia.afflictions.webbed = true end,
      function() ataxia.afflictions.stun = true end, function() ataxia.vitals.bal = false end, function() ataxia.vitals.eq = false end }) do
      fresh(); ataxia.afflictions.asthma = true; key(); hold()
      expect((ataxia_activeCureHeldForEscape())).toBe(false)
      expect(ataxia_leaving()).toBe(true)
    end
  end)
  it("every automatic mover outside the tower asks for the order first", function()
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
    for _, f in ipairs({ T .. "634_LEFT_FOLLOW.lua", T .. "637_Target_Left.lua", T .. "638_GHOST_LEFT.lua", T .. "639_MIND_THROWN.lua",
      T .. "766_Wall.lua", LEVI .. "levi_scripts/serpent/003_Auto_Evade.lua", LEVI .. "ataxia/004_Aff_gains_losses.lua",
      LEVI .. "ataxia/self_limb_tracking/004_Defensive_Reactions.lua" }) do
      expect(read(f)).toContain("ataxia_leaving and ataxia_leaving()")
    end
    fresh(); key(); sent = {}
    chasing_Targets, targetIshere = true, true
    local function nothing() end
    isTargeted, erAff, selectString, fg, bg, resetFormat, enableTimer = function() return true end, nothing, nothing, nothing, nothing, nothing, nothing
    sendAll = function(...) for _, c in ipairs({ ... }) do send(c) end end
    line, matches = "Veera leaves to the east.", { "Veera leaves to the east.", "Veera", "east", "east" }
    body(T .. "637_Target_Left.lua")()
    expect(#sent).toBe(0)
    expect(ataxiaTemp.leave.order.way).toBe("n")
  end)
end)

describe("the review of 2026-12-18: the move", function()
  local function ring() ataxia_artefact = function() return {} end end
  it("wings under a stun go at its end, and the stun is no refusal", function()
    fresh("Magi"); mmp.settings.duanathar = true; ataxia.afflictions.stun = true; key()
    expect(table.concat(sent, "|")).toBe("clearqueue all")
    now = now + 2; vitals()
    expect(count(sent, "say duanathar")).toBe(0)
    ataxia.afflictions.stun = nil; raiseEvent("aff cured", "stun")
    expect(count(sent, "say duanathar")).toBe(1)
    now = now + 0.5; ataxia.afflictions.stun = true; vitals() -- stunned right after the word
    now = now + 1.5; ataxia.afflictions.stun = nil; vitals()
    expect(count(sent, "say duanathar")).toBe(2)
    expect(ataxiaTemp.leave.no.wings).toBeNil()
  end)
  it("slowed and prone: the stand first, the move when we are up, and no re-send inside the slow", function()
    fresh("Magi"); ataxia.afflictions.aeon, ataxia.afflictions.prone = true, true; key()
    expect(table.concat(sent, "|")).toBe("clearqueue all|stand")
    ataxia.afflictions.prone = nil; now = now + 1.1; vitals()
    expect(table.concat(sent, "|")).toBe("clearqueue all|stand|clearqueue all|n")
    vitals(); now = now + 1.6; vitals()
    expect(#sent).toBe(4) -- 1.2 s and the margin
    now = now + 0.2; vitals()
    expect(#sent).toBe(6)
  end)
  it("an order that fails or is stopped leaves no move behind in the queue; one that ran does not clear", function()
    fresh("Magi"); ataxia.vitals.bal = false; key(); key("stop")
    expect(sent[#sent]).toBe("clearqueue free")
    fresh("Magi"); ataxia.vitals.bal = false; key(); now = now + 10.1; vitals()
    expect(sent[#sent]).toBe("clearqueue free")
    fresh("Magi"); key(); room(2, { s = 1 })
    expect(count(sent, "clearqueue free")).toBe(0)
  end)
  it("another direction before the start replaces the order; once the tumble has begun it changes nothing and says so", function()
    fresh("Magi"); ataxia.vitals.bal = false; key("n"); key("e")
    expect(count(sent, "setalias lvmove stand/e")).toBe(1)
    for _, begun in ipairs({ "You begin to tumble agilely to the north.", "You begin somersaulting towards the north." }) do
      fresh("Magi"); ataxia.afflictions.damagedleftleg, ataxia.afflictions.damagedrightleg = true, true; key("n"); sent, lines = {}, {}
      expect(gameLine(begun)).toBe(true)
      key("e"); key("e"); key(); send("queue addclear free e")
      expect(#sent).toBe(0)
      expect(#lines).toBe(1)
      expect(lines[1]).toContain("a press changes nothing")
    end
  end)
  it("the refusal of the STAND is no failed walk", function()
    expect(TL.captures(TL.patterns(TRIG), "Both of your legs must be free and unhindered to do that.")).toBeNil()
    fresh("Magi"); key(); sent = {}
    expect(ataxiaLeave.onLine("Both of your legs must be free and unhindered to do that.")).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("a press that finds no way leaves the running order alone and says why", function()
    fresh("Magi"); ataxia.vitals.bal = false; key("n"); sent, lines = {}, {}
    key("sw")
    expect(ataxia_leaving()).toBe(true)
    expect(ataxiaTemp.leave.order.way).toBe("n")
    expect(lines[1]).toContain("no exit sw")
    expect(lines[1]).toContain("WALK N<NavajoWhite> still waits")
    expect(#sent).toBe(0)
  end)
  it("a press with no way out at all says so and holds nothing", function()
    fresh("Magi"); gmcp.Room.Info.exits = {}; key()
    expect(lines[1]).toContain("NO WAY OUT")
    expect(ataxia_leaving()).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("a wall on the typed way: the tumble through it, not the same wall three times", function()
    for _, r in ipairs({ { "Magi", "tumble" }, { "Bard", "somersault" } }) do
      fresh(r[1]); key("n"); sent = {}
      gameLine("A wall blocks your way.")
      expect(sent[1]).toBe("setalias lvmove " .. r[2] .. " n")
      sent = {}; gameLine("There is no exit in that direction.")
      expect(ataxia_leaving()).toBe(false) -- no exit: not by a tumble either
    end
    fresh("Magi"); gmcp.Room.Info.exits = { n = 2 }; key(); sent = {} -- the only exit, walled
    gameLine("A wall blocks your way.")
    expect(sent[1]).toBe("setalias lvmove tumble n")
  end)
  it("the refused exit: for this room, for 15 s, and the way back comes first", function()
    fresh("Magi"); gmcp.Room.Info.exits = { n = 2, e = 3 }; key()
    gameLine("There is no exit in that direction."); key("stop")
    expect((ataxiaLeave.way(nil, "foot"))).toBe("e")
    gmcp.Room.Info.num = 7
    expect((ataxiaLeave.way(nil, "foot"))).toBe("n")
    gmcp.Room.Info.num = 1; now = now + 15
    expect((ataxiaLeave.way(nil, "foot"))).toBe("n")
    fresh("Magi"); room(3, { w = 1 }); room(1, { n = 2, e = 3 })
    expect((ataxiaLeave.way(nil, "foot"))).toBe("e")
    key(); gameLine("A wall blocks your way.")
    expect((ataxiaLeave.way(nil, "foot"))).toBe("n") -- the way back is walled
    fresh("Magi"); gmcp.Room.Info.exits = { up = 4 }; key("u")
    expect(sent[1]).toBe("setalias lvmove stand/up")
  end)
  it("fear and the swarm in the sky stop the wings and the ring: on foot, and the word goes out once", function()
    for _, text in ipairs({ "You are gripped with fear - you cannot leave the ground.",
      "As you attempt to take to the air a black swarm of insects suddenly explodes from a slender" }) do
      fresh("Magi", "Sentinel"); ring(); mmp.settings.duanathar = true; key()
      gameLine(text)
      expect(count(sent, "say duanathar")).toBe(1)
      expect(count(sent, "setalias lvmove stand/fly")).toBe(0)
      expect(count(sent, "setalias lvmove stand/n")).toBe(1)
    end
  end)
  it("a held key is one send and no NOT OUT", function()
    fresh("Magi"); ataxia.vitals.bal = false
    for _ = 1, 40 do key(); now = now + 0.5; vitals() end
    expect(count(sent, "queue addclearfull free lvmove")).toBe(1)
    for _, l in ipairs(lines) do expect(l:find("NOT OUT")).toBeNil() end
  end)
  it("the timer of the press asks again when no packet comes", function()
    local timers, old = {}, tempTimer
    fresh("Magi"); tempTimer = function(d, fn) timers[#timers + 1] = { d, fn }; return #timers end
    mmp.settings.duanathar = true; key()
    expect(timers[1][1] > ataxiaLeave.WINGS_WAIT).toBe(true)
    now = now + timers[1][1]; timers[1][2]()
    expect(count(sent, "setalias lvmove stand/n")).toBe(1)
    tempTimer = old
  end)
  it("a reload leaves one live handler of each event, and no advisor is no error", function()
    local function live(ev)
      local n = 0
      for _, fn in ipairs(handlers[ev]) do if fn then n = n + 1 end end
      return n
    end
    fresh("Magi")
    local want = { ["gmcp.Room.Info"] = live("gmcp.Room.Info"), ["gmcp.Char.Vitals"] = live("gmcp.Char.Vitals"), ["aff cured"] = live("aff cured") }
    load_modules(); load_modules()
    for ev, n in pairs(want) do expect(live(ev)).toBe(n) end
    ataxiaFightState = nil
    key("status"); key("sound off"); key()
    expect(lines[1]).toContain("NOT LOADED")
    expect(ataxia_leaving()).toBe(true)
  end)
end)

describe("the second review of 2026-12-18: the hold", function()
  it("the limb counter's flee: each of its timers asks, so it never replaces the order", function()
    local timers = {}
    local old = tempTimer
    fresh("Magi"); selfLimbDamage.bothArmsFlee = false
    tempTimer = function(d, fn) timers[#timers + 1] = fn; return #timers end
    dofile(LEVI .. "ataxia/self_limb_tracking/004_Defensive_Reactions.lua")
    selfLimbDamage.config.fleeDir, selfLimbDamage.config.fleeRooms, selfLimbDamage.config.fleeBurstDelay = "e", 2, 1
    local burst -- the local doFleeBurst, through the functions that hold it
    for _, hs in pairs(handlers) do for _, fn in ipairs(hs) do
      for i = 1, type(fn) == "function" and 20 or 0 do
        local n, v = debug.getupvalue(fn, i)
        if not n then break end
        if type(v) == "function" then
          for j = 1, 20 do
            local m, w = debug.getupvalue(v, j)
            if not m then break end
            if m == "doFleeBurst" then burst = w end
          end
          if n == "doFleeBurst" then burst = v end
        end
      end
    end end
    expect(type(burst)).toBe("function")
    selfLimbDamage.bothArmsFlee = true
    timers = {}; burst()
    expect(#timers >= 3).toBe(true)
    local bodies = timers
    tempTimer = nil; key("n"); sent = {} -- the press comes after the burst began
    for _, fn in ipairs(bodies) do fn() end
    expect(#sent).toBe(0)
    expect(ataxiaTemp.leave.order.way).toBe("n")
    key("stop"); sent = {}
    for _, fn in ipairs(bodies) do fn() end
    expect(table.concat(sent, "|")).toBe("tumble e|e|fly")
    tempTimer = old
  end)
  it("`You must be standing first.` answers another command while our move cannot run", function()
    for _, hold in ipairs({ function() ataxia.afflictions.webbed = true end, function() ataxia.vitals.bal = false end,
      function() ataxia.vitals.eq = false end }) do
      fresh("Magi"); hold(); key(); sent = {}
      gameLine("You must be standing first.")
      expect(#sent).toBe(0)
      expect(ataxiaTemp.leave.no.hinder).toBeNil()
    end
  end)
  it("a typed shield goes also beside a chase that waits", function()
    fresh("Magi"); ataxia.afflictions.paralysis = true; key(); sent = {}
    ataxiaLeave.mine = true
    send("queue addclear freestand stand;touch tentacle Veera;touch shield")
    expect(table.concat(sent, "|")).toBe("touch shield")
  end)
  it("the wings word counts only in a SAY", function()
    fresh("Magi"); ataxia.afflictions.paralysis = true; key(); sent = {}
    send("pt Veera went up, duanathar"); send("say *mhaldorian Duanatharan.")
    expect(table.concat(sent, "|")).toBe("pt Veera went up, duanathar|clearqueue all|say *mhaldorian Duanatharan.")
  end)
  it("a Serpent's round held for paralysis is dropped at the cure while we leave", function()
    fresh()
    local source = read(LEVI .. "levi_scripts/serpent/002_Serpent_Offense.lua")
    local text = source:match("\n(function serpent%.onParalysisCured%(%).-\nend)\n")
    local went = 0
    table.contains = function(list, v) for _, x in pairs(list) do if x == v then return true end end return false end
    serpent = { state = { paraHeld = { at = now, tgt = "Veera", room = 1 } }, PARA_HOLD_SECS = 5 }
    local run = assert(loadstring("local roomNum, wOpen, wHold = ...\n" .. text))
    run(function() return 1 end, function() end, function() end)
    serp_ekanelia_offense = function() went = went + 1 end
    key()
    local ok2, why = serpent.onParalysisCured()
    expect(ok2).toBe(false)
    expect(why).toBe("pvpleave waits to leave")
    expect(serpent.state.paraHeld).toBeNil()
    key("stop"); serpent.state.paraHeld = { at = now, tgt = "Veera", room = 1 }
    expect(serpent.onParalysisCured()).toBe(true)
    expect(went).toBe(1)
  end)
  it("the basher switched on ends the order, and takes its entry out of the queue", function()
    for _, set in ipairs({ "enabled", "inMnemosyne" }) do
      fresh("Magi"); ataxia.vitals.bal = false; key(); sent = {}
      ataxiaBasher[set] = true
      expect(ataxia_leaving()).toBe(false)
      expect(sent[1]).toBe("clearqueue free")
    end
  end)
  it("the same evade or tumble typed again keeps the order; another kind of move replaces it", function()
    fresh(); ataxia.vitals.bal = false; key(); sent = {}
    send("evade north")
    expect(#sent).toBe(0)
    send("tumble n")
    expect(sent[1]).toBe("setalias lvmove tumble n")
    sent = {}; send("clearqueue all;tumble north")
    expect(#sent).toBe(0)
  end)
  it("every separator: the alias, and with `/` one entry for each command, because the game cuts an alias there", function()
    for _, sep in ipairs({ ";", "|", "::", "@" }) do
      fresh("Magi"); ataxia.settings.separator = sep; key()
      expect(table.concat(sent, " > ")).toBe("setalias lvmove stand/n > queue addclearfull free lvmove")
    end
    fresh("Magi"); ataxia.settings.separator = "/"; ataxia.vitals.bal = false; key()
    expect(table.concat(sent, " > ")).toBe("queue addclearfull free stand > queue add free n")
    key("stop")
    expect(sent[#sent]).toBe("clearqueue free")
  end)
  it("a move beside an attack is no typed move, and INSERT with its index is an ADD for a cure", function()
    fresh("Magi"); gmcp.Room.Info.exits = { n = 2, e = 3 }; ataxia.vitals.bal = false; key("n"); sent = {}
    send("queue addclear free lunge Veera;e"); send("queue insert free 1 dstab Veera")
    expect(#sent).toBe(0)
    expect(ataxiaTemp.leave.order.way).toBe("n")
    send("queue insert free 1 diagnose"); send("queue insert 2 eqbal restore")
    expect(table.concat(sent, "|")).toBe("queue add free diagnose|queue add eqbal restore")
  end)
end)

describe("the party line", function()
  local function group() hit("Veera"); hit("Ada", "Magi"); sent = {} end
  it("off by default; on, one line for the press in a group", function()
    fresh("Magi"); group(); key()
    expect(#sent).toBe(2)
    fresh("Magi"); ataxiaFightState.set("call", true); group(); key(); key()
    expect(count(sent, "pt LEAVING WALK N: my call.")).toBe(1)
  end)
  it("never without a press, and never alone", function()
    fresh("Magi"); ataxiaFightState.set("call", true); group(); lock(3); vitals()
    expect(#sent).toBe(0)
    fresh("Magi"); ataxiaFightState.set("call", true); hit(); sent = {}; key()
    expect(#sent).toBe(2)
  end)
  it("held: it asks for help and names the blocker", function()
    fresh("Magi"); ataxiaFightState.set("call", true); group()
    ataxia.afflictions.impaled = true; key()
    expect(count(sent, "pt PEEL ME: impaled.")).toBe(1)
  end)
end)

describe("2026-12-18: our own attack that JUSTICE sends back", function()
  local D = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local JUSTICE, HURT = D .. "821_Justice_On_Us.lua", D .. "351_Health_Lost_By_Type.lua"
  local function feed(file, text)
    local m = TL.captures(TL.patterns(file), text)
    expect(m ~= nil).toBe(true)
    line, matches = text, m
    body(file)()
  end
  -- kb/raw/logs/2026-10-11_mystor_shikudo-vs-depthswalker_loss_EveP2TVe.txt:528
  local function justice(n)
    feed(JUSTICE, "Justice is dealt out and your attack rebounds onto you.")
    feed(HURT, "Health lost: " .. n .. " (blunt).")
  end

  it("is written down with its sum, and sends nothing", function()
    fresh(); hit(); sent = {}
    justice(300); now = now + 1; justice(200)
    expect(decisions[#decisions]).toBe("fightstate JUSTICE: our own attack came back for 200; this fight 2 hits, 500 health")
    expect(#sent).toBe(0)
  end)

  it("is no hit of his: it does not keep a danger open, and his own next blow does", function()
    fresh(); hit(); lock(3); vitals()
    local at = ataxiaTemp.fightState.lastHit
    now = now + 5; justice(300)
    expect(ataxiaTemp.fightState.lastHit).toBe(at)
    feed(HURT, "Health lost: 500 (cutting).")
    expect(ataxiaTemp.fightState.lastHit).toBe(now)
  end)

  it("the reason of a health signal names its share, from 5 percent", function()
    for _, x in ipairs({ { 1200, true }, { 300, false } }) do
      fresh(); hit(); health(100); vitals()
      justice(x[1]); health(20)
      local sig = ataxiaFightState.healthSignal()
      expect(sig ~= nil).toBe(true)
      expect(sig.why:find("12% by justice", 1, true) ~= nil).toBe(x[2])
    end
  end)

  local JROW = "Justice is dealt out and your attack rebounds onto you."
  -- The real prompt trigger, up to our two hooks: the rest of its body is not this test's.
  local function prompt()
    ataxiaWades, ataxia_promptCommands = nil, function() error("stop here") end
    pcall(body(D .. "318_Prompt_Trigger.lua"))
  end
  local function fight() return ataxiaTemp.fightState end

  it("the mark lasts 0.5 s, with the edge", function()
    for _, x in ipairs({ { 0.5, 1 }, { 0.625, nil } }) do
      fresh(); hit(); feed(JUSTICE, JROW)
      now = now + x[1]
      feed(HURT, "Health lost: 300 (blunt).")
      expect(fight().justiceN).toBe(x[2])
    end
  end)

  -- kb/raw/logs/2026-12-17_tabethys_magi-vs-priest_loss_pG3d-L8a.txt:900: the justice row, then the prompt, no damage row.
  it("the prompt ends the mark: a blow without a damage row marks nothing later", function()
    fresh(); hit(); lock(3); vitals()
    feed(JUSTICE, JROW); prompt()
    now = now + 0.25
    feed(HURT, "Health lost: 500 (cutting).")
    expect(fight().justiceN).toBeNil()
    expect(fight().lastHit).toBe(now) -- his blow, and it keeps the danger open
  end)

  it("our death ends the mark and the sum; so does the end of the fight", function()
    fresh(); hit(); justice(300); feed(JUSTICE, JROW)
    ataxiaFightState.onDeath()
    feed(HURT, "Health lost: 500 (cutting).")
    expect(fight().justiceN).toBeNil()
    for _, last in ipairs({ "death", "quiet" }) do
      fresh(); hit(); vitals(); justice(300)
      if last == "death" then ataxiaFightState.onDeath() else now = now + 60; vitals() end
      now = now + 1; hit(); vitals(); justice(100)
      expect(decisions[#decisions]).toBe("fightstate JUSTICE: our own attack came back for 100; this fight 1 hits, 100 health")
    end
  end)

  it("the share counts from 5 percent exactly, and a blow leaves it after HP_SPAN", function()
    for _, x in ipairs({ { 500, true }, { 490, false } }) do
      fresh(); hit(); health(100); vitals()
      justice(x[1]); health(20)
      expect(ataxiaFightState.healthSignal().why:find("5% by justice", 1, true) ~= nil).toBe(x[2])
    end
    fresh(); hit(); justice(1200)
    now = now + ataxiaFightState.HP_SPAN
    expect(ataxiaFightState.justiceShare()).toBe(12)
    now = now + 0.125
    expect(ataxiaFightState.justiceShare()).toBe(0)
  end)
end)

describe("2026-12-18: a raised sword (BEHEAD) is a LEAVE", function()
  it("against every class, also one that follows; on our feet it is none", function()
    for _, cls in ipairs({ "Alchemist", "Serpent", "Psion" }) do
      fresh(nil, cls); hit(); ataxia.afflictions.prone = true
      Algedonic.beheadRaise("Veera"); vitals()
      expect(state()).toBe("LEAVE")
      fresh(nil, cls); hit()
      expect(Algedonic.beheadRaise("Veera")).toBe(false)
      vitals()
      expect(state()).toBe("CALM")
    end
  end)

  local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  local F, boxesOf = nil, nil
  local function set(cls) -- a class that follows on foot: without a behead the advice is DEFEND
    fresh(nil, cls or "Psion"); hit()
    ataxia.afflictions.prone = true
    F, boxesOf = ataxiaFightState, function() return ataxiaTemp.killBoxes or {} end
  end
  local function showing() return state() .. " " .. tostring(ataxiaTemp.fightState.what) end

  it("the second row (beheadnow) is a LEAVE too, and the nearer step", function()
    set(); Algedonic.beheadRaise("Veera")
    expect((F.his())).toBe(1)
    Algedonic.beheadNow("Veera")
    expect((F.his())).toBe(0)
    set(); Algedonic.beheadNow("Veera"); vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
  end)

  it("it goes before every other signal: a truelock, a DISPATCH, 20% health", function()
    set(); lock(4); ataxia.afflictions.paralysis = true; vitals()
    expect(showing()).toBe("DEFEND TRUELOCKED") -- his step 0, and the raised sword is a step 1
    set(); lock(4); ataxia.afflictions.paralysis = true; Algedonic.beheadRaise("Veera"); vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
    set(); ataxia.afflictions.crushedthroat = true; Algedonic.killBox("dispatch", "x"); vitals()
    expect(state()).toBe("DEFEND")
    set(); ataxia.afflictions.crushedthroat = true; Algedonic.killBox("dispatch", "x"); Algedonic.beheadRaise("Veera"); vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
    set(); Algedonic.killBox("catastrophe", "x"); health(20); vitals(); Algedonic.beheadNow("Veera")
    now = now + 5; vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
  end)

  it("cured and on our feet it stands: record 1472 asks only if we are in the room", function()
    set(); Algedonic.beheadRaise("Veera")
    ataxia.afflictions = {}
    vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
  end)

  it("another room ends it; a LOOK and a flight above the same room do not", function()
    for _, raise in ipairs({ "beheadRaise", "beheadNow" }) do
      local key = raise == "beheadNow" and "beheadnow" or "behead"
      set(); room(1); Algedonic[raise]("Veera")
      room(1)
      room(1, nil, nil, "Flying above Room 1")
      expect(boxesOf()[key]).toBe(now)
      room(2)
      expect(boxesOf()[key]).toBeNil()
      expect(F.boxSignal()).toBeNil()
    end
  end)

  it("our death ends it, and so does his death or his leaving the room, by his name", function()
    local ends = {
      { true, function() ataxiaFightState.onDeath() end },
      { false, function() gmcp.Room.RemovePlayer = "Ada"; raiseEvent("gmcp.Room.RemovePlayer") end },
      { true, function() gmcp.Room.RemovePlayer = "Veera"; raiseEvent("gmcp.Room.RemovePlayer") end },
      { false, function() gameLineOf(T .. "401_Target_Has_Died.lua", "Ada has been slain by Veera.") end },
      { true, function() gameLineOf(T .. "401_Target_Has_Died.lua", "Veera has been slain by Ada.") end },
    }
    for _, x in ipairs(ends) do
      set(); Algedonic.beheadRaise("Veera"); Algedonic.beheadNow("Veera")
      target = "Nobody"
      isTargeted, ataxia_paused = function() return false end, function() return false end
      x[2]()
      expect(boxesOf().behead == nil).toBe(x[1])
      expect(boxesOf().beheadnow == nil).toBe(x[1])
    end
  end)

  it("the raise names no victim: a raiser who did not hit us is a warning and no LEAVE, until his second row names us", function()
    set(); vitals()
    expect(Algedonic.beheadRaise("Ada")).toBe(true)
    expect(boxes[#boxes]).toBe("BEHEAD NEAR US (ADA) - PRONE: CURE, STAND")
    expect(boxesOf().behead).toBeNil()
    vitals()
    expect(state()).toBe("CALM")
    ataxia.playersHere = { "Veera", "Ada" }
    now = now + 5; Algedonic.beheadNow("Ada"); vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
  end)

  it("our target, one who hit us before in this fight, and any raiser when nobody is known: the full alarm", function()
    set(); target = "Ada"; Algedonic.beheadRaise("Ada")
    expect(boxesOf().behead).toBe(now)
    set(); hit("Ada", "Runewarden"); vitals()
    now = now + F.WINDOW + 1; hit(); vitals() -- only Veera hit us in the window
    Algedonic.beheadRaise("Ada")
    expect(boxesOf().behead).toBe(now)
    fresh(); target = nil; ataxia.afflictions.prone = true
    Algedonic.beheadRaise("Ada")
    expect(ataxiaTemp.killBoxes.behead).toBe(now)
  end)

  it("the second row opens the fight when nobody else hit us", function()
    fresh(nil, "Psion"); ataxia.afflictions.prone = true
    vitals()
    expect(state()).toBe("CALM")
    Algedonic.beheadNow("Veera"); vitals()
    expect(showing()).toBe("LEAVE BEHEAD")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load, io.exists, table.contains = tableSave, tableLoad, ioExists, tableContains
if not ok then error(err, 0) end
