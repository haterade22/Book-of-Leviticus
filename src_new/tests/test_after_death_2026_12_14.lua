--- test_after_death_2026_12_14.lua -- what follows a tower death (mnemosyne/023): curing after the rebirth, the warning while
-- curing is off, and the death room; and (2026-12-17) the setting `mnem explore afterdeath`. The numbers and the times are those of the deaths 2026-12-10 17:36:56 (reborn with curing
-- paused, dead 44 s later with no denizen near) and 2026-12-14 10:39:43 (back by hand into the room of the death before).
-- Real code: mnemosyne/023, genrunning/001 (onDeath), update_stuff/004 (the vitals), trigger 317, basher/001 (the round),
-- genrunning/004 (the dispatcher) and the bash key.

require("mock_mudlet")
local LEVI = "src_new/scripts/levi_ataxia/levi/ataxia/"
local NAMES = { "ataxia", "ataxiaBasher", "ataxiaTemp", "gmcp", "mmp", "send", "getEpoch", "tempTimer", "killTimer", "cecho",
  "raiseEvent", "expandAlias", "registerAnonymousEventHandler", "killAnonymousEventHandler", "ataxiaEcho", "leviEcho",
  "ataxia_boxEcho", "ataxia_decision", "ataxiaTables", "ataxia_paused", "ataxiaToggle", "deleteLine", "matches", "found_target", "target",
  "autoBashRotation", "ship_unstable", "ataxiaCape", "ataxiaWhy", "ataxiaBasherApi_handlers", "ataxiaBasher_gmcpDispatchHandler",
  "ataxiagui_updateVitals", "ataxia_hiddenHpTick", "ataxia_numbNoteDrop", "ataxia_eqWatchTick", "ataxiaBasher_assembleAttack",
  "ataxiaBasher_bashingFuncs", "ataxiaBasher_dangerLevel", "ataxiaBasher_checkPlayerFlee", "ataxiaBasher_getAreaSafeRoom",
  "ataxiaBasher_dmgSamples", "ataxiaBasher_atk", "ataxiaBasher_atkTimer", "ataxiaBasher_skipRoom", "ataxiaBasher_bashIdle",
  "ataxiaBasher_bashCycle", "ataxiaBasher_bashMode", "ataxiaBasher_isMount", "ataxia_escapeOwnsEq", "ataxia_mindseyeRound",
  "ataxia_proneShieldHolding", "ataxia_playerOutWaits", "ataxiaBasher_alert", "affed", "ataxiaBasher_cmdWindowStart",
  "ataxiaBasher_cmdCount", "SHIELD_RESEND_GAP", "ldm", "get_Battlerage", "ataxia_hiddenHp", "ataxia_effHp", "ataxia_goldPack",
  "ataxiaBasher_mnemLdeck", "ataxiaBasher_mnemLdeckPick", "secondTarget", "testSwing", "ataxia_lockComponents", "ataxia_canActive", "mnemBravado", "haveDef", "battleRage_Timers", "ataxiaBasher_mountForget", "ataxiaBasher_lastStandForget",
  "ataxia_hiddenHpReset", "ataxiaBasher_diagnoseEnd", "found_target", "ataxiaBasher_onDeath", "ataxiaBasher_requeueNow",
  "ataxia_afterDeathOn", "ataxia_afterDeathPause", "ataxia_afterDeathWaits", "ataxia_afterDeathCancel", "ataxia_afterDeathAgain", "ataxia_deathRooms", "ataxia_afterDeathWatch", "ataxia_afterDeathNoteHit",
  "ataxia_afterDeathNoteSend", "ataxia_roomListClaim", "ataxia_RoomContents_Update", "ataxia_Update_RoomContents", "mob_isHere",
  "ataxiaBasher_isGiftGiver", "ataxiaBasher_invalidateStormhammer", "ataxiaBasher_profanedForget", "atempDenizens", "waterGuards",
  "item_Pickup" }
local saved = {}
for _, n in ipairs(NAMES) do saved[n] = { _G[n] } end

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local NOW, timers, nextId, sent, boxes, said, swings = 0, {}, 0, {}, {}, {}, 0

local function advance(to)
  while true do
    local first
    for id, t in pairs(timers) do if t.at <= to and (not first or t.at < timers[first].at) then first = id end end
    if not first then break end
    local t = timers[first]
    timers[first] = nil
    NOW = math.max(NOW, t.at)
    if type(t.fn) == "string" then assert((loadstring or load)(t.fn))() else t.fn() end
  end
  NOW = to
end
local function count(cmd) local n = 0 for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end return n end
local function boxed(text) local n = 0 for _, b in ipairs(boxes) do if b:find(text, 1, true) then n = n + 1 end end return n end
local function told(text) for _, b in ipairs(said) do if b:find(text, 1, true) then return true end end return false end

-- The game's answer: trigger 317, the real body.
local function answer(word) matches = { "Curing " .. word .. ".", word }; body(
  "src_new/triggers/levi_ataxia/for_levi/leviticus/317_Paused_Unpaused.lua")() end

local function vitals(hp, bal)
  local V = gmcp.Char.Vitals
  V.hp, V.maxhp, V.bal, V.eq = tostring(hp), tostring(V.maxhp or 8683), bal == false and "0" or "1", "1"
  ataxia_Vitals_Update()
end

local function reset(opts)
  opts = opts or {}
  NOW, timers, nextId, sent, boxes, said, swings = 1000, {}, 0, {}, {}, {}, 0
  getEpoch = function() return NOW end
  tempTimer = function(s, fn) nextId = nextId + 1; timers[nextId] = { at = NOW + s, fn = fn }; return nextId end
  killTimer = function(id) timers[id] = nil end
  send = function(c) sent[#sent + 1] = c end
  cecho, raiseEvent, expandAlias, deleteLine = function() end, function() end, function() end, function() end
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() end
  ataxiaEcho = function(s) said[#said + 1] = tostring(s) end
  leviEcho = function(_, s) said[#said + 1] = tostring(s) end
  ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
  ataxia_decision, ataxiaWhy, ataxiaCape, mmp = nil, nil, nil, nil
  -- The setting of part 4 is on by default since 2026-12-21; the cases of parts 1 to 3 are about the hold without it.
  ataxia = { settings = { paused = false, separator = ";", mnemAfterDeath = false }, afflictions = {}, defences = {}, denizensHere = {},
             vitals = { hp = 8683, maxhp = 8683, hpp = 100, mp = 100, maxmp = 100, oldhealth = 8683, oldmana = 100,
             bal = true, eq = true }, lowhpalert = 35 }
  ataxia.mnemosyne = { explore = { on = opts.explore == true } }
  ataxiaTemp = { class = "Serpent" }
  ataxiaBasher = { enabled = opts.basher == true, manual = true, inMnemosyne = opts.tower ~= false }
  gmcp = { Room = { Info = { num = 62057, area = "" } }, Char = { Status = { class = "Serpent" }, Vitals = {
    hp = "8683", maxhp = tostring(opts.maxhp or 8683), mp = "100", maxmp = "100", ep = "100", maxep = "100", wp = "100",
    maxwp = "100", nl = "1", bal = "1", eq = "1", charstats = { "Bleed: 0" } } } }
  affed = function(a) return ataxia.afflictions[a] end
  ataxia_paused = function() return ataxia.settings.paused and true or false end
  ataxiaToggle = function(o) send("curing " .. (o or "?")) end
  dofile(LEVI .. "basher/001_Bashing_Functions.lua")
  dofile(LEVI .. "basher/010_Mnemosyne_Legend_Deck.lua")
  dofile(LEVI .. "genrunning/001_Bashing_API.lua")
  dofile(LEVI .. "genrunning/004_Autobashing_Functions.lua")
  dofile(LEVI .. "update_stuff/004_ataxia_Vitals_Update.lua")
  dofile(LEVI .. "mnemosyne/023_After_Death.lua")
  ataxiaBasher_getAreaSafeRoom = function() return nil end
  ataxiagui_updateVitals, ataxiaBasher_alert = function() end, function() end
  ataxia_hiddenHpTick, ataxia_numbNoteDrop, ataxia_eqWatchTick = nil, nil, nil
  ataxia_escapeOwnsEq, ataxia_mindseyeRound, ataxia_proneShieldHolding, ataxia_playerOutWaits = nil, nil, nil, nil
  ataxiaBasher_bashIdle, ataxiaBasher_bashCycle, ataxiaBasher_bashMode, ataxiaBasher_isMount = nil, nil, nil, nil
  ataxiaBasher_mountForget, ataxiaBasher_lastStandForget, ataxia_hiddenHpReset, ataxia_canActive = nil, nil, nil, nil
  ataxia_lockComponents = function() return {} end
  ataxiaBasher_dangerLevel = function() return opts.danger or "attack", "test" end
  ataxiaBasher_checkPlayerFlee = function() return false end
  -- The real ataxiaBasher_assembleAttack, with its rescues; only the class's own swing is a stub.
  ataxiaBasher_bashingFuncs = { Serpent = "testSwing" }
  testSwing = function() swings = swings + 1; return "bite 471967" end
  get_Battlerage, ataxia_goldPack, haveDef = function() end, function() return "pack" end, function() return false end
  ldm, secondTarget, mnemBravado, battleRage_Timers = {}, nil, nil, {}
  ataxia_hiddenHp, ataxia_effHp = nil, nil
  ataxiaBasher_atk, ataxiaBasher_atkTimer, ataxiaBasher_skipRoom, found_target, target = false, nil, nil, true, 471967
  ship_unstable = nil
  ataxiaBasher_cmdCount, ataxiaBasher_cmdWindowStart = 0, 0
end

local okAll, errAll = pcall(function()

describe("curing after a tower rebirth (death 2026-12-10 17:36:56)", function()
  -- Paused 17:35:55.596, slain 17:36:11.931 (t = 1016.3), reborn .232 with 8,683 health, the basher already off.
  local function dieAndLive()
    advance(1016.3)
    ataxiaBasher_onDeath("player death"); ataxiaBasher_onDeath(); ataxiaBasher_onDeath(true)
    advance(1016.6)
    vitals(8683)
  end

  it("paused at the death: curing on, once, 2 s after it, and a loud line", function()
    reset()
    answer("disabled")
    dieAndLive()
    expect(count("curing on")).toBe(0)
    advance(1018.4)
    expect(count("curing on")).toBe(1)
    expect(boxed("CURING WAS OFF")).toBe(1)
    answer("activated")
    advance(1060)
    expect(count("curing on")).toBe(1)
  end)

  it("our own switch at 0 health, answered after the slain line, is turned back on too", function()
    reset()
    advance(1016.2)
    vitals(0)
    expect(count("curing off")).toBe(1)
    advance(1016.3)
    ataxiaBasher_onDeath(true)
    advance(1016.5); answer("disabled") -- the game's answer comes after the slain line (0.07 to 0.8 s in 13 of our logs)
    advance(1016.6); vitals(8683)
    advance(1018.4)
    expect(count("curing on")).toBe(1)
  end)

  it("no health yet after 2 s: it waits for the rebirth, and it stops after 15 more tries", function()
    reset()
    answer("disabled")
    advance(1016.3)
    ataxia.vitals.hp = 0
    ataxiaBasher_onDeath(true)
    advance(1020)
    expect(count("curing on")).toBe(0)
    ataxia.vitals.hp = 8683
    advance(1022)
    expect(count("curing on")).toBe(1)
    reset()
    answer("disabled")
    ataxia.vitals.hp = 0
    ataxiaBasher_onDeath(true)
    advance(1100)
    expect(count("curing on")).toBe(0)
    expect(next(timers)).toBeNil()
  end)

  it("five sends of ours at 0 health and five answers: none of them is the player's pause", function()
    reset()
    advance(1016.2)
    for _ = 1, 5 do vitals(0) end
    expect(count("curing off")).toBe(5)
    advance(1016.3); ataxiaBasher_onDeath(true)
    advance(1016.5)
    for _ = 1, 5 do answer("disabled") end
    ataxia.vitals.hp = 8683
    advance(1018.4)
    expect(count("curing on")).toBe(1)
  end)

  it("NOT when the player pauses within 1.5 s of our own switch: each send of ours counts for one answer", function()
    -- activated between: the switch is over. And with no activated line: one send, two answers, the second is the player's.
    for _, between in ipairs({ true, false }) do
      reset()
      advance(1016.2); vitals(0)
      advance(1016.3); ataxiaBasher_onDeath(true)
      advance(1016.4); answer("disabled")
      ataxia.vitals.hp = 8683
      if between then advance(1016.9); answer("activated") end
      advance(1017.4); answer("disabled")
      advance(1030)
      expect(count("curing on")).toBe(0)
    end
    reset() -- two sends of ours, one answered, then on: the send that is left does not cover the player's pause
    advance(1016.2); vitals(0); vitals(0)
    advance(1016.3); ataxiaBasher_onDeath(true)
    advance(1016.4); answer("disabled"); ataxia.vitals.hp = 8683
    advance(1016.9); answer("activated"); advance(1017.4); answer("disabled")
    advance(1030)
    expect(count("curing on")).toBe(0)
  end)

  it("while a SURVEY asks whether we left: it waits; inside: on. Left, or the climb paused: never", function()
    local function paused()
      reset(); ataxia.mnemosyne.run = { ripple = 19 }
      answer("disabled"); dieAndLive(); ataxiaTemp.mnemLeftTimer = 77
      advance(1021)
      expect(count("curing on")).toBe(0)
    end
    paused(); ataxiaTemp.mnemLeftTimer = nil; advance(1023)
    expect(count("curing on")).toBe(1)
    paused(); ataxiaTemp.mnemLeftTimer = nil; ataxiaBasher.inMnemosyne = false; advance(1040)
    expect(count("curing on")).toBe(0)
    reset(); ataxia.mnemosyne.run = { ripple = 19, paused = true }
    answer("disabled"); dieAndLive(); advance(1040)
    expect(count("curing on")).toBe(0)
  end)

  it("a second death within 5 s of the first, in another room: its own time and its own room", function()
    reset(); answer("disabled"); dieAndLive()
    advance(1018.4); answer("activated")
    advance(1019); answer("disabled")                  -- the player, after the first death
    gmcp.Room.Info.num = 62058
    advance(1020); ataxiaBasher_onDeath(); ataxiaBasher_onDeath(true)
    expect(ataxiaTemp.deathRoom.room).toBe(62058)
    expect(ataxiaTemp.deathRoom.at).toBe(1020)
    advance(1022.1)
    expect(count("curing on")).toBe(2)                 -- paused before THIS death
  end)

  it("a second death in another room while the first rebirth check still waits: the wait starts again", function()
    reset(); answer("disabled"); dieAndLive()
    gmcp.Room.Info.num = 62058
    advance(1018); ataxiaBasher_onDeath(true)
    expect(ataxiaTemp.deathRoom.room).toBe(62058)
    advance(1019.9)
    expect(count("curing on")).toBe(0)
    advance(1020.1)
    expect(count("curing on")).toBe(1)
  end)

  it("a second death in the same room, after the first rebirth check, within 5 s", function()
    reset(); answer("disabled"); dieAndLive()
    advance(1018.4); answer("activated"); advance(1019); answer("disabled")
    advance(1020); ataxiaBasher_onDeath(true)
    expect(ataxiaTemp.deathRoom.at).toBe(1020)
    advance(1022.1)
    expect(count("curing on")).toBe(2)
  end)

  it("NOT when the player paused again after the rebirth", function()
    reset()
    answer("disabled")
    dieAndLive()
    advance(1017); answer("activated")
    advance(1017.5); answer("disabled")
    advance(1030)
    expect(count("curing on")).toBe(0)
  end)

  -- 2026-12-22 16:42:51: the last life of the wade; the tower let us go while we were dead, and 16:45:21 we rose in our city with a text that
  -- trigger 319 does not know. Curing was still off 9 minutes later.
  it("our own pause ends when we live again, outside the tower too and whatever the game prints", function()
    for _, tower in ipairs({ true, false }) do
      reset({ tower = tower })
      advance(1016.2); vitals(0)
      advance(1016.3); if tower then ataxiaBasher_onDeath(true) end
      advance(1016.4); answer("disabled"); ataxiaBasher.inMnemosyne = false
      advance(1150); vitals(0)
      expect(count("curing on")).toBe(0)                 -- still dead
      advance(1166); vitals(8963); vitals(8963)
      expect(count("curing on")).toBe(1)
      advance(1170); vitals(8963)                         -- no answer came: once more
      expect(count("curing on")).toBe(2)
      answer("activated"); advance(1180); vitals(8963)
      expect(count("curing on")).toBe(2)
      expect(told("ALIVE AGAIN")).toBeTrue()
    end
    reset({ tower = false }); answer("disabled"); vitals(8000); advance(1100); vitals(8963) -- the player's own pause stays
    expect(count("curing on")).toBe(0)
  end)

  it("lag: the game's answer 3 s after our switch is still ours; and ALIVE AGAIN is said once while the game does not answer", function()
    reset({ tower = false })
    advance(1016); vitals(0)
    advance(1019); answer("disabled")
    local n, real = 0, leviEcho
    leviEcho = function(tag, text) if tostring(text):find("ALIVE AGAIN", 1, true) then n = n + 1 end end
    for i = 1, 5 do advance(1100 + 4 * i); vitals(8963) end
    leviEcho = real
    expect(count("curing on")).toBe(5)
    expect(n).toBe(1)
  end)

  it("an error in the map's code does not leave the tower's rebirth check open", function()
    reset()
    advance(1016.2); vitals(0)
    advance(1016.3); ataxiaBasher_onDeath(true); answer("disabled")
    ataxia.mnemosyne = ataxia.mnemosyne or {}
    local keep = ataxia.mnemosyne.map
    ataxia.mnemosyne.map = { drActive = function() error("map") end, drResetPos = function() end }
    ataxia.vitals.hp = 8683
    pcall(advance, 1018.4)
    ataxia.mnemosyne.map = keep
    expect(ataxiaTemp.rebornFrom).toBeNil()
    vitals(8683)
    expect(count("curing on")).toBe(1)
  end)

  it("in the tower the rebirth check goes first: one `curing on`", function()
    reset()
    advance(1016.2); vitals(0)
    advance(1016.3); ataxiaBasher_onDeath(true); answer("disabled")
    advance(1016.6); vitals(8683)
    expect(count("curing on")).toBe(0)
    advance(1018.4); answer("activated"); vitals(8683)
    expect(count("curing on")).toBe(1)
  end)

  it("NOT outside the tower, not when we left it in the 2 s, and nothing when curing was on", function()
    reset({ tower = false }); answer("disabled"); dieAndLive(); advance(1030)
    expect(count("curing on")).toBe(0)
    reset(); answer("disabled"); dieAndLive(); ataxiaBasher.inMnemosyne = false; advance(1030)
    expect(count("curing on")).toBe(0)
    reset(); dieAndLive(); advance(1030)
    expect(count("curing on")).toBe(0)
    expect(#boxes).toBe(0)
  end)
end)

describe("curing is off and our health falls (the same death: 7,428 health at the pause, dead 16 s later)", function()
  it("warns at the second hit that makes 20%, then each 3 s, and sends nothing", function()
    reset()
    vitals(7428); answer("disabled"); vitals(7428)
    advance(1001); vitals(6167)                       -- 17:35:56.62: -14.5%
    expect(boxed("CURING IS OFF")).toBe(0)
    advance(1003.5); vitals(4906)                     -- 59.11: -29%
    expect(boxed("CURING IS OFF")).toBe(1)
    expect(told("`pp on`")).toBe(true)
    advance(1006); vitals(4103)                       -- 01.68
    expect(boxed("CURING IS OFF")).toBe(1)
    advance(1008.6); vitals(3488)                     -- 04.19
    expect(boxed("CURING IS OFF")).toBe(2)
    expect(#sent).toBe(0)
  end)

  it("NOT with curing on, outside the tower, for a slow fall, or for a fall from before the pause", function()
    local function fall(gap)
      for i, hp in ipairs({ 8683, 7428, 6167, 4906, 4103 }) do advance(1000 + i * gap); vitals(hp) end
      return boxed("CURING IS OFF")
    end
    reset(); expect(fall(1)).toBe(0)
    reset({ tower = false }); answer("disabled"); expect(fall(1)).toBe(0)
    reset(); answer("disabled"); expect(fall(7)).toBe(0)
    reset(); vitals(8683); advance(1001); vitals(5000); answer("disabled"); vitals(5000); advance(1002); vitals(4900)
    expect(boxed("CURING IS OFF")).toBe(0)
  end)

  it("reads the estimate while recklessness hides our health, and the numbness debt", function()
    for _, how in ipairs({ "hidden", "numb" }) do
      reset(); answer("disabled")
      local est = 8683
      if how == "hidden" then ataxia_hiddenHp = function() return est, 100 * est / 8683 end end
      ataxia_effHp = function() return est end
      vitals(8683); advance(1001.5); est = 7300; vitals(8683); advance(1003); est = 5900; vitals(8683)
      expect(boxed("CURING IS OFF")).toBe(1)
    end
  end)

  it("NOT for the step between the game's number and the estimate, in either direction", function()
    reset(); answer("disabled")
    vitals(8683); advance(1001)
    local est = 5000
    ataxia_hiddenHp = function() return est, 57 end
    ataxia_effHp = function() return est or tonumber(gmcp.Char.Vitals.hp) end
    vitals(8683); advance(1002); vitals(8683)
    expect(boxed("CURING IS OFF")).toBe(0)
    est = 8000; advance(1003); vitals(8683)
    est = nil; ataxia_hiddenHp = function() return nil end
    advance(1004); vitals(5200)                         -- hidden ends: the true number is lower than the estimate
    expect(boxed("CURING IS OFF")).toBe(0)
    advance(1005); vitals(3000)                         -- and then a real fall counts
    expect(boxed("CURING IS OFF")).toBe(1)
  end)

  -- The wade entry of 2026-12-21: 09:46:34.919 hp 20494 of maxhp 9425, 09:46:56.739 maxhp 20494.
  it("NOT for a change of the maximum health (the wade entry), and a real fall after it counts", function()
    reset({ maxhp = 9425 }); answer("disabled")
    vitals(20494); advance(1002)
    gmcp.Char.Vitals.maxhp = "20494"; vitals(20494)
    expect(boxed("CURING IS OFF")).toBe(0)
    advance(1004); vitals(12000)                        -- inside 6 s of the change
    expect(boxed("CURING IS OFF")).toBe(1)
  end)

  it("turned on and off again: the old samples are gone", function()
    reset(); answer("disabled"); vitals(8683); answer("activated"); answer("disabled")
    advance(1002); vitals(5000)
    expect(boxed("CURING IS OFF")).toBe(0)
  end)
end)

describe("the death room (death 2026-12-14 10:39:43)", function()
  -- Slain 10:39:08.577 in 62057 with the explorer on; landed there again at 10:39:37.860, 29.3 s later, explorer off.
  local function crowd(n)
    ataxia.denizensHere = {}
    for i = 1, n do ataxia.denizensHere[i] = "a lava wyrm" end
  end
  local function back(opts)
    opts = opts or {}
    reset({ basher = true, explore = true, danger = opts.danger })
    ataxia.mnemosyne._denizenCount = function() local c = 0 for _ in pairs(ataxia.denizensHere) do c = c + 1 end return c end
    ataxia.mnemosyne.map = { OPPOSITE = { west = "east" }, normDir = function(d) return d end }
    ataxia.mnemosyne._inboundDir = function() return "west" end
    ataxiaBasher_onDeath()
    gmcp.Room.Info.num = 36990                       -- the rebirth's room
    ataxiaBasher.enabled = true                      -- 10:39:21.178, by hand
    ataxia.mnemosyne.explore.on = opts.explore == true
    found_target = true
    advance(1000 + (opts.after or 29.3))
    gmcp.Room.Info.num = opts.room or 62057
    crowd(opts.n or 6)
    ataxiaTemp.denizensRoom = opts.list or gmcp.Room.Info.num
    sent = {}
  end

  it("holds the first attack and names the way back; balance is back at +1.0 s and nothing has spent it", function()
    back()
    ataxiaBasher_tryAttack()
    expect(swings).toBe(0)
    expect(#sent).toBe(0)
    expect(boxed("DEATH ROOM - 6 DENIZENS - GO BACK east")).toBe(1)
    for _, t in ipairs({ 0.4, 1.04, 2.0, 2.9 }) do advance(1029.3 + t); ataxiaBasher_tryAttack() end
    expect(swings).toBe(0)
    expect(#boxes).toBe(1)
  end)

  it("3 s later it attacks by itself, also with no prompt, and never holds again for that death", function()
    back()
    ataxiaBasher_tryAttack()
    advance(1032.4)
    expect(swings).toBe(1)
    gmcp.Room.Info.num = 36990; advance(1040); ataxiaBasher_tryAttack()
    gmcp.Room.Info.num = 62057; advance(1050); ataxiaBasher_tryAttack()
    expect(swings).toBe(3)
    expect(#boxes).toBe(1)
  end)

  it("the direct callers of the round wait too (stun gone, 723)", function()
    back()
    ataxiaBasher_attack()
    expect(swings).toBe(0)
  end)

  it("the bash key in the hold attacks now", function()
    back()
    ataxiaBasher_tryAttack()
    body("src_new/keys/levi_ataxia/levitax/movement_bashing/001_Bash.lua")()
    expect(swings).toBe(1)
  end)

  it("the flee goes on in the hold", function()
    back({ danger = "flee" })
    local fled, real = 0, ataxiaBasher_executeFlee
    ataxiaBasher_executeFlee = function() fled = fled + 1 end
    ataxiaBasher_attack()
    ataxiaBasher_executeFlee = real
    expect(fled).toBe(1)
    expect(#boxes).toBe(0)
  end)

  it("NOT with the explorer on, 4 denizens, another room, 120 s later, or with no death", function()
    for _, o in ipairs({ { explore = true }, { n = 4 }, { room = 62058 }, { after = 121 } }) do
      back(o)
      ataxiaBasher_tryAttack()
      expect(swings).toBe(1)
      expect(#boxes).toBe(0)
    end
    reset({ basher = true }); crowd(6); ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
  end)

  it("the rescues go in the hold: the wand at 7%", function()
    back()
    ataxiaBasher.wandReflection, ataxiaBasher.wandId = true, "wand1"
    ataxiaBasher_tryAttack()
    expect(#boxes).toBe(1)
    expect(#sent).toBe(0)
    ataxia.vitals.hp, ataxia.vitals.hpp = 608, 7
    advance(1030); ataxiaBasher_tryAttack()
    expect(count("cq all;point wand1 at me")).toBe(1)
    expect(swings).toBe(0)
  end)

  it("Maran goes in the hold at 20%, alone, also behind a Matic that was picked before; no other card goes", function()
    back()
    ataxiaBasher.mnemLdeck.enabled = true
    ldm = { getCharges = function(k) return (k == "Maran" or k == "Matic" or k == "Seasone") and 2 or 0 end }
    local realCount = ataxia.mnemosyne._denizenCount
    ataxiaTemp.mnemLdeckPending = { key = "Matic", cmd = "ldeck draw matic", at = NOW }
    ataxia.vitals.hp, ataxia.vitals.hpp = 2600, 30     -- Seasone's line (35), 6 denizens (Matic's 3)
    ataxiaBasher_tryAttack()
    expect(#sent).toBe(0)
    expect(realCount()).toBe(6)
    ataxia.vitals.hp, ataxia.vitals.hpp = 1500, 17
    advance(1030); ataxiaBasher_tryAttack()
    expect(count("queue addclearfull freestand ldeck draw maran")).toBe(1)
    expect(#sent).toBe(1)
    expect(swings).toBe(0)
  end)

  local function cards()
    ataxiaBasher.mnemLdeck.enabled = true
    ldm = { getCharges = function(k) return (k == "Maran" or k == "Matic" or k == "Seasone") and 2 or 0 end }
  end
  local SEASONE, MARAN = "queue addclearfull freestand ldeck draw seasone elixir", "queue addclearfull freestand ldeck draw maran"

  it("a Seasone that was picked before the hold, and not sent, goes out after it", function()
    back(); cards()
    ataxiaTemp.mnemLdeckPending = { key = "Seasone", cmd = "ldeck draw seasone elixir", at = NOW - 2 }
    ataxia.vitals.hp, ataxia.vitals.hpp = 2600, 30
    for _, s in ipairs({ 0, 1, 2, 2.9 }) do advance(1029.3 + s); ataxiaBasher_tryAttack() end
    expect(#sent).toBe(0)
    advance(1032.4)
    expect(count(SEASONE)).toBe(1)
    -- One that was sent just before the hold is still the pending draw: its replay goes on inside its 4 s.
    back(); cards()
    ataxiaTemp.mnemLdeckPending = { key = "Seasone", cmd = "ldeck draw seasone elixir", at = NOW - 0.5, sent = true }
    ataxia.vitals.hp, ataxia.vitals.hpp = 2600, 30
    ataxiaBasher_tryAttack()
    expect(#sent).toBe(0)
    advance(1032.4)
    expect(count(SEASONE)).toBe(1)
  end)

  it("Maran sets a pending Seasone aside: one that was sent keeps its interval, one that was not can go later", function()
    for _, wasSent in ipairs({ true, false }) do
      back(); cards()
      ataxiaTemp.mnemLdeckPending = { key = "Seasone", cmd = "ldeck draw seasone elixir", at = NOW, sent = wasSent or nil }
      ataxia.vitals.hp, ataxia.vitals.hpp = 1500, 17
      ataxiaBasher_tryAttack()
      expect(count(MARAN)).toBe(1)
      expect((ataxiaTemp.mnemLdeckAt or {}).Seasone ~= nil).toBe(wasSent)
      ataxiaBasher_mnemLdeckConfirm("Maran")
      ataxia.vitals.hp, ataxia.vitals.hpp = 2600, 30
      advance(1033); ataxiaBasher_tryAttack()
      expect(count(SEASONE) > 0).toBe(not wasSent)
    end
  end)

  -- Probe of the narrow review: the DIAGNOSE went first, the banner came at 1.3 s and the first swing at 4.3 s.
  local DIAG = "queue addclear freestand diagnose"
  local function hidden() ataxia.afflictions.unknown = 2; ataxia_lockComponents = function() return { "ast" } end end -- worth asking
  it("two hidden afflictions on arrival: the first round gives the banner and sends nothing; the swing comes within 3 s", function()
    -- Control: in another room the same round does send the DIAGNOSE.
    back({ room = 62058 }); hidden(); ataxiaBasher_tryAttack()
    expect(count(DIAG)).toBe(1)
    back(); hidden()
    ataxiaBasher_tryAttack()
    expect(#boxes).toBe(1)
    expect(#sent).toBe(0)
    for _, s in ipairs({ 1, 2, 2.9 }) do advance(1029.3 + s); ataxiaBasher_tryAttack() end
    expect(#sent).toBe(0)
    advance(1032.36)                                   -- the hold's own timer, 3.05 s after the landing
    expect(swings).toBe(1)
    expect(count(DIAG)).toBe(0)
    advance(1033); ataxiaBasher_tryAttack()            -- then the rounds are as before
    expect(count(DIAG)).toBe(1)
  end)

  it("a DIAGNOSE that already waits does not come before the hold, nor add its wait to it; the bash key swings at once", function()
    for _, key in ipairs({ false, true }) do
      back()
      ataxiaTemp.diagWaitUntil, ataxiaTemp.diagQueue = NOW + 4, "free"
      hidden()
      ataxiaBasher_tryAttack()
      expect(#boxes).toBe(1)
      if key then body("src_new/keys/levi_ataxia/levitax/movement_bashing/001_Bash.lua")() else advance(1032.36) end
      expect(swings).toBe(1)
      expect(count(DIAG)).toBe(0)
    end
  end)

  it("a rescue goes in the hold with two hidden afflictions too", function()
    back(); cards(); hidden()
    ataxia.vitals.hp, ataxia.vitals.hpp = 1500, 17
    ataxiaBasher_tryAttack()
    expect(count(MARAN)).toBe(1)
    expect(#sent).toBe(1)
  end)

  it("the bloodshield goes in the hold when its charge is ready", function()
    back()
    ataxiaBasher.bloodMaiden, ataxiaTemp.bloodshieldReady = true, true
    ataxiaBasher_tryAttack()
    expect(#sent).toBe(1)
    expect(sent[1]:find("bloodshield", 1, true) ~= nil).toBe(true)
    expect(swings).toBe(0)
  end)

  it("fought there with the explorer on, then the explorer goes off: no hold in the middle of the fight", function()
    back({ explore = true })
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    ataxia.mnemosyne.explore.on = false
    advance(1033); ataxiaBasher_tryAttack()
    expect(swings).toBe(2)
    expect(#boxes).toBe(0)
  end)

  it("the list of the room we left does not judge: the attack waits for this room's list, then holds", function()
    back({ n = 1, list = 62056 })
    ataxiaBasher_tryAttack()
    expect(swings).toBe(0)
    expect(#boxes).toBe(0)
    advance(1029.65); crowd(6); ataxiaTemp.denizensRoom = 62057
    ataxiaBasher_tryAttack()
    expect(swings).toBe(0)
    expect(boxed("DEATH ROOM - 6 DENIZENS")).toBe(1)
  end)

  it("review L1 (2026-12-21): the game's order, the List 2 ms BEFORE the Room.Info: this room's list at once, the hold fires", function()
    back({ n = 0, list = 36990 })
    dofile(LEVI .. "update_stuff/003_ataxia_RoomContents_Update.lua") -- the real List reader and the claim
    ataxiaBasher_invalidateStormhammer, ataxiaBasher_profanedForget = function() end, nil
    atempDenizens, waterGuards, item_Pickup = {}, {}, {}
    gmcp.Room.Info.num = 36990                       -- still the rebirth's room when the List comes
    local items = {}
    for i = 1, 6 do items[i] = { id = tostring(7000 + i), name = "a lava wyrm", attrib = "m", icon = "humanoid" } end
    gmcp.Char.Items = { List = { location = "room", items = items } }
    ataxia_RoomContents_Update("gmcp.Char.Items.List")
    expect(ataxiaTemp.denizensRoom).toBe(36990)      -- stamped with the room we are leaving
    advance(NOW + 0.002)
    gmcp.Room.Info.num = 62057                       -- the Room.Info; no handler runs here: only 023's own read claims the List
    ataxiaBasher_tryAttack()
    expect(ataxiaTemp.denizensRoom).toBe(62057)
    expect(swings).toBe(0)
    expect(boxed("DEATH ROOM - 6 DENIZENS")).toBe(1) -- no "denizen list is not here yet" wait
  end)

  it("a list that never comes: the attack goes after 1 s, by itself, and no hold comes later", function()
    back({ n = 6, list = 62056 })
    ataxiaBasher_tryAttack()
    advance(1030.2); expect(swings).toBe(0)
    advance(1030.5); expect(swings).toBe(1)
    ataxiaTemp.denizensRoom = 62057
    advance(1031); ataxiaBasher_tryAttack()
    expect(swings).toBe(2)
    expect(#boxes).toBe(0)
  end)

  it("a Righteous Fire save is no death, and the real death after it has its own room and time", function()
    -- Both orders: the save answers a held slain line, or its jump in health came before the slain line.
    for _, seen in ipairs({ false, true }) do
      for _, room in ipairs({ 62057, 62058 }) do
        reset({ basher = true })
        local S = { _rfAt = seen and 999.9 or nil }
        ataxia.mnemosyne.swarm = S
        S.deathHold = function() if not seen then ataxiaTemp.rfDeathHold = {} end; return true end
        ataxiaBasher_onDeath()
        expect(ataxiaTemp.deathRoom).toBeNil()
        ataxiaTemp.rfDeathHold = nil
        if not seen then S._rfAt = 1000.5 end
        S.deathHold = function() return false end
        gmcp.Room.Info.num = room
        advance(1003.5); ataxiaBasher_onDeath()
        expect(ataxiaTemp.deathRoom.room).toBe(room)
        expect(ataxiaTemp.deathRoom.at).toBe(1003.5)
      end
    end
  end)

  it("a held death that is real keeps the room of its slain line, not the rebirth's", function()
    reset({ basher = true })
    local held
    ataxia.mnemosyne.swarm = { deathHold = function(_, fn) held = fn; ataxiaTemp.rfDeathHold = {}; return true end }
    ataxiaBasher_onDeath()
    gmcp.Room.Info.num = 36990
    advance(1001.5); held()
    expect(ataxiaTemp.deathRoom.room).toBe(62057)
    expect(ataxiaTemp.deathRoom.at).toBe(1000)
  end)

  it("forgotten when the ripple changes, and when we leave the tower", function()
    local left
    back()
    ataxia.mnemosyne.run, ataxiaTemp.deathRoom.ripple = { ripple = 34 }, 33
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    expect(ataxiaTemp.deathRoom).toBeNil()
    back()
    registerAnonymousEventHandler = function(e, fn) if e == "mnemosyne left" then left = fn end return 1 end
    dofile(LEVI .. "mnemosyne/023_After_Death.lua")
    expect(ataxiaTemp.deathRoom ~= nil).toBe(true)
    left()
    expect(ataxiaTemp.deathRoom).toBeNil()
    reset({ basher = true }); ataxia.mnemosyne.run = { ripple = 33 }; ataxiaBasher_onDeath(true)
    expect(ataxiaTemp.deathRoom.ripple).toBe(33)
  end)

  it("a first attack on 4 denizens settles it: a fifth that walks in does not stop the fight", function()
    back({ n = 4 })
    ataxiaBasher_tryAttack()
    crowd(5); advance(1031); ataxiaBasher_tryAttack()
    expect(swings).toBe(2)
  end)
end)

describe("after a tower death we stay in the start room (deaths 2 and 3 of 2026-12-15, ripple 52)", function()
  -- "Moving to safe room (v69024) to heal up." after the second death: 69024 held 4 robed dwarves; v69087 after the third held 2.
  local function died(tower)
    reset({ basher = true, tower = tower })
    local walks = {}
    expandAlias = function(c) walks[#walks + 1] = c end
    mmp = { previousroom = 69024, pause = function() end }
    advance(1016.3); ataxiaBasher_onDeath(true); advance(1020)
    return walks
  end
  it("in the tower: no walk to the room before the death, and the reason is a decision row", function()
    local rows = {}
    local walks = (function()
      reset({ basher = true })
      local w = {}
      expandAlias = function(c) w[#w + 1] = c end
      ataxia_decision = function(_, _, why) rows[#rows + 1] = tostring(why) end
      mmp = { previousroom = 69024, pause = function() end }
      advance(1016.3); ataxiaBasher_onDeath(true); advance(1020)
      return w
    end)()
    expect(#walks).toBe(0)
    expect(rows[1] and rows[1]:find("the room before the death is the fight", 1, true) ~= nil).toBeTrue()
  end)
  it("in the tower the mapper is un-paused 2 s after the death (review L7: the walk's timer used to do it)", function()
    reset({ basher = true })
    local calls = {}
    mmp = { previousroom = 69024, pause = function(v) calls[#calls + 1] = v end }
    advance(1016.3); ataxiaBasher_onDeath(true)
    expect(calls[#calls]).toBe("on")
    advance(1020)
    expect(calls[#calls]).toBe("off")
  end)
  it("outside the tower the walk to the room before stays as it was", function()
    local walks = died(false)
    expect(walks[1]).toBe("goto 69024")
  end)
end)

describe("after a death the sweep comes back, the rooms of the death last (mnem explore afterdeath, 2026-12-17)", function()
  -- Deaths 2026-12-15, ripple 52, Runewarden: four robed dwarves in 69024; the first death (11:56:25) in the dead end 69056
  -- southeast of it, reborn in 67405 (the ripple's start); 143 s later back by hand into 69024 (4 dwarves) and dead at 11:58:59.
  -- The hits are the scenario's (replay/scenarios/2026-12-15_115625.lua: 912 fire in 69024 at 24.797, 802 fire in 69056 at
  -- 25.720). The setting is OFF unless a case turns it on, and the pause (the next describe) is 0 s here.
  local opened
  local function crowd(n)
    ataxia.denizensHere = {}
    for i = 1, n do ataxia.denizensHere[i] = "a robed dwarf" end
  end
  local function died(on, explore)
    reset({ basher = true, explore = explore })
    ataxia.settings.mnemAfterDeath, ataxia.settings.mnemAfterDeathPause = on, 0
    ataxia.mnemosyne.run = { ripple = 52 }
    ataxia.mnemosyne._denizenCount = function() local c = 0 for _ in pairs(ataxia.denizensHere) do c = c + 1 end return c end
    ataxia.mnemosyne.map = { OPPOSITE = { northwest = "southeast" }, normDir = function(d) return d end }
    ataxia.mnemosyne._inboundDir = function() return "northwest" end
    opened = 0
    ataxia.mnemosyne.exploreOn = function() opened = opened + 1; ataxia.mnemosyne.explore.on = true end
    gmcp.Room.Info.num = 69024
    advance(998.9); ataxiaBasher_recordIncoming(912, "fire")
    gmcp.Room.Info.num = 69056
    advance(999.8); ataxiaBasher_recordIncoming(802, "fire")
    advance(1000)
    ataxiaBasher_onDeath(true)
    -- 008 M.exploreOnDeath with the explorer on: the sweep stops, then the restart waits (008's own call: test_mnemosyne.lua).
    if explore then ataxia_afterDeathWatch("a robed dwarf"); ataxia.mnemosyne.explore.on = false end
    gmcp.Room.Info.num = 67405 -- reborn in the ripple's start
  end
  local function vit(pct) ataxia.vitals.hp = math.floor(8683 * pct / 100) end

  it("ON by default: a save with no setting is on (the maintainer, 2026-12-21); false is off, and that death keeps only its own room", function()
    died(nil, true)
    expect(ataxia_afterDeathOn()).toBeTrue()
    expect(ataxiaTemp.deathRoom.rooms[69024]).toBeTrue()
    expect(ataxiaTemp.afterDeathSweep ~= nil).toBeTrue()
    died(false, true)
    expect(ataxia_afterDeathOn()).toBeFalse()
    expect(ataxiaTemp.deathRoom.room).toBe(69056)
    expect(ataxiaTemp.deathRoom.rooms).toBeNil()
    expect(ataxiaTemp.afterDeathSweep).toBeNil()
    advance(1100)
    expect(opened).toBe(0)
  end)

  it("on: the rooms of the death are the death room and the room that hit us in the 30 s before it, not the rebirth's", function()
    died(true, false)
    local r = ataxiaTemp.deathRoom.rooms
    expect(r[69056]).toBeTrue()
    expect(r[69024]).toBeTrue()
    advance(1003) -- the rebirth check (part 1) has run
    expect(r[67405]).toBeNil()
  end)

  it("the live order of 11:56:25: the rebirth's room (67405) came before the slain line, and is dropped at the rebirth", function()
    reset({ basher = true })
    ataxia.settings.mnemAfterDeath = true
    ataxia.mnemosyne.run = { ripple = 52 }
    gmcp.Room.Info.num = 69024
    advance(998.9); ataxiaBasher_recordIncoming(912, "fire")       -- 11:56:24.797
    gmcp.Room.Info.num = 69056
    advance(999.8); ataxiaBasher_recordIncoming(802, "fire")       -- 11:56:25.720
    gmcp.Room.Info.num = 67405                                     -- 11:56:25.825, Room.Info of the rebirth
    advance(999.9); ataxiaBasher_recordIncoming(692, "unblockable") -- 11:56:25.825, our own salve
    advance(1000); ataxiaBasher_onDeath(true)                       -- 11:56:25.826 "You have slain yourself."
    local r = ataxiaTemp.deathRoom.rooms
    expect(r[67405]).toBeTrue()
    expect(r[69024]).toBeTrue()
    advance(1003)
    expect(r[67405]).toBeNil()
    expect(r[69024]).toBeTrue()
    expect(r[69056]).toBeTrue()
    -- Review of 0103825a4 (HIGH): the death's own room was the start room too. A hand attack there on one denizen must not spend the
    -- hold, and the killers' room 143 s later is held.
    expect(ataxiaTemp.deathRoom.room).toBeNil()
    ataxia.mnemosyne._denizenCount = function() local c = 0 for _ in pairs(ataxia.denizensHere) do c = c + 1 end return c end
    ataxia.mnemosyne.map = { OPPOSITE = { northwest = "southeast" }, normDir = function(d) return d end }
    ataxia.mnemosyne._inboundDir = function() return "northwest" end
    ataxiaBasher.enabled, found_target = true, true
    advance(1010)
    ataxia.denizensHere = { "a robed dwarf" }
    ataxiaTemp.denizensRoom = 67405
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    expect(#boxes).toBe(0)
    advance(1143)
    gmcp.Room.Info.num = 69024
    ataxia.denizensHere = { "a robed dwarf", "a robed dwarf", "a robed dwarf", "a robed dwarf" }
    ataxiaTemp.denizensRoom = 69024
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    expect(boxed("DEATH ROOM - 4 DENIZENS")).toBe(1)
  end)

  it("a panic counts as a room of the death only within 30 s of it, and leaving the tower forgets the panic", function()
    for _, o in ipairs({ { age = 12, counted = true }, { age = 41, counted = false } }) do
      reset({ basher = true })
      ataxia.settings.mnemAfterDeath = true
      ataxia.mnemosyne.run = { ripple = 52 }
      ataxiaTemp.mnemPanicFrom = { room = 69088, num = 69088, away = true, ripple = 52, at = 1000 - o.age }
      gmcp.Room.Info.num = 69056
      advance(1000); ataxiaBasher_onDeath(true)
      expect(ataxiaTemp.deathRoom.rooms[69088] == true).toBe(o.counted)
    end
    local left
    registerAnonymousEventHandler = function(e, fn) if e == "mnemosyne left" then left = fn end return 1 end
    dofile(LEVI .. "mnemosyne/023_After_Death.lua")
    left()
    expect(ataxiaTemp.mnemPanicFrom).toBeNil()
  end)

  it("turned off after the death: the hold is the old one at once (the room next door is not held)", function()
    died(true, false)
    ataxia.settings.mnemAfterDeath = false
    ataxiaBasher.enabled = true
    advance(1060)
    gmcp.Room.Info.num = 69024
    crowd(4)
    ataxiaTemp.denizensRoom = 69024
    found_target = true
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    expect(#boxes).toBe(0)
  end)

  it("no restart in a fight: denizens here, a hit here or an attack round of ours in the last 5 s; nor under 80% mana", function()
    died(true, true); crowd(1); advance(1030)
    expect(opened).toBe(0)                        -- reborn among a denizen, fighting by hand
    ataxia.denizensHere = {}
    matches = { "Health lost: 1200 (cold).", "1200", "cold" }  -- its last hit, in this room (67405), at 1030: the real trigger, basher off
    body("src_new/triggers/levi_ataxia/for_levi/leviticus/351_Health_Lost_By_Type.lua")()
    advance(1034)
    expect(opened).toBe(0)
    advance(1037)
    expect(opened).toBe(1)

    died(true, true)
    ataxia_afterDeathNoteSend("queue addclearfull freestand stand;;combination 569868 slice smash") -- the round's own form, at 1000
    advance(1004)
    expect(opened).toBe(0)
    advance(1007)
    expect(opened).toBe(1)

    died(true, true)
    ataxia.vitals.mp = 50
    advance(1040)
    expect(opened).toBe(0)
    ataxia.vitals.mp = 100
    advance(1042)
    expect(opened).toBe(1)

    died(true, true); crowd(2); advance(1181)
    expect(opened).toBe(0)
    expect(told("not ready in 180 s (a fight: 2 denizens in the room)")).toBeTrue()
  end)

  it("on: back by hand into the killers' room next door, 143 s later, with 4 dwarves: the first attack waits", function()
    died(true, false)
    ataxiaBasher.enabled = true
    advance(1143)
    gmcp.Room.Info.num = 69024
    crowd(4)
    ataxiaTemp.denizensRoom = 69024
    found_target = true
    sent = {}
    ataxiaBasher_tryAttack()
    expect(swings).toBe(0)
    expect(boxed("DEATH ROOM - 4 DENIZENS - GO BACK southeast")).toBe(1)
    expect(told("you were hit here or fled from here before your death")).toBeTrue()
    advance(1146.2)
    expect(swings).toBe(1) -- the hold has a time limit: 3 s, then the attack goes by itself
  end)

  it("off: the same return is not held (4 denizens, another room than the death's, 143 s)", function()
    died(false, false)
    ataxiaBasher.enabled = true
    advance(1143)
    gmcp.Room.Info.num = 69024
    crowd(4)
    ataxiaTemp.denizensRoom = 69024
    found_target = true
    ataxiaBasher_tryAttack()
    expect(swings).toBe(1)
    expect(#boxes).toBe(0)
  end)

  it("on: one denizen is enough; a room that did not hit us, and 600 s, are not held", function()
    for _, o in ipairs({ { room = 69024, n = 1, held = true }, { room = 69087, n = 4, held = false },
                         { room = 69024, n = 4, after = 601, held = false } }) do
      died(true, false)
      ataxiaBasher.enabled = true
      advance(1000 + (o.after or 143))
      gmcp.Room.Info.num = o.room
      crowd(o.n)
      ataxiaTemp.denizensRoom = o.room
      found_target = true
      ataxiaBasher_tryAttack()
      expect(swings).toBe(o.held and 0 or 1)
      expect(boxed("DEATH ROOM - " .. o.n .. " DENIZEN")).toBe(o.held and 1 or 0)
    end
  end)

  it("each room of the death has its own hold: one denizen next door does not use up the hold of the room that killed us", function()
    for _, o in ipairs({ { leave = false }, { leave = true } }) do
      died(true, false)
      ataxiaBasher.enabled, found_target = true, true
      advance(1040)
      gmcp.Room.Info.num = 69024
      crowd(1)
      ataxiaTemp.denizensRoom = 69024
      ataxiaBasher_tryAttack()
      expect(boxed("DEATH ROOM - 1 DENIZEN")).toBe(1)
      if o.leave then advance(1041) else advance(1044); expect(swings).toBe(1) end -- stepped out as advised, or fought on
      local n = swings
      gmcp.Room.Info.num = 69056
      crowd(6)
      ataxiaTemp.denizensRoom = 69056
      ataxiaBasher_atk, found_target = false, true
      ataxiaBasher_tryAttack()
      expect(swings).toBe(n)
      expect(boxed("DEATH ROOM - 6 DENIZENS")).toBe(1)
      gmcp.Room.Info.num = 69024 -- back next door: judged already
      crowd(1)
      ataxiaTemp.denizensRoom = 69024
      ataxiaBasher_atk, found_target = false, true
      ataxiaBasher_tryAttack()
      expect(swings).toBe(n + 1) -- we left it once: the hold did its work, also inside its 3 s
      expect(boxed("DEATH ROOM - 1 DENIZEN")).toBe(1)
    end
  end)

  it("an attack with the explorer on settles its own room only", function()
    died(true, false)
    ataxiaTemp.denizensRoom = 69024
    gmcp.Room.Info.num = 69024
    crowd(1)
    ataxia.mnemosyne.explore.on = true
    expect(ataxia_deathRoomHold()).toBeNil()
    ataxia.mnemosyne.explore.on = false
    expect(ataxia_deathRoomHold()).toBeNil()
    gmcp.Room.Info.num, ataxiaTemp.denizensRoom = 69056, 69056
    crowd(6)
    expect(ataxia_deathRoomHold() ~= nil).toBeTrue()
  end)

  it("a second death in the ripple keeps the rooms of the first, also for the hold", function()
    died(true, true)
    advance(1044)
    ataxiaBasher_onDeath(true) -- in the rebirth's room, every hit of the fight older than 30 s
    advance(1048)
    local r = ataxiaTemp.deathRoom.rooms
    expect(r[69024] and r[69056]).toBeTrue()
    expect(r[67405]).toBeNil()
  end)

  it("on, the explorer on at the death: the sweep starts again in the rebirth room once healed, the rooms of the death last", function()
    died(true, true)
    vit(60)
    advance(1030)
    expect(opened).toBe(0) -- reborn, not healed: it waits, quietly
    local before = #said
    vit(100)
    advance(1032)
    expect(opened).toBe(1)
    expect(#said).toBe(before + 1)
    expect(told("the rooms of the death come last (69024, 69056)")).toBeTrue()
    expect(ataxiaTemp.mnemPanicRooms[69024]).toBe(2)
    expect(ataxiaTemp.mnemPanicRooms[69056]).toBe(2)
    expect(ataxiaTemp.mnemPanicRooms[67405]).toBeNil()
    expect(ataxiaTemp.afterDeathSweep).toBeNil()
    advance(1300)
    expect(opened).toBe(1) -- once
  end)

  it("on, the explorer OFF at the death: the sweep is not started (the player was playing by hand)", function()
    died(true, false)
    advance(1300)
    expect(opened).toBe(0)
    expect(ataxiaTemp.afterDeathSweep).toBeNil()
  end)

  it("no restart when the player moves, turns it off, pauses curing past the limit, or starts the sweep by hand", function()
    died(true, true); vit(60); advance(1010)
    gmcp.Room.Info.num = 69099; vit(100); advance(1012)
    expect(opened).toBe(0)
    expect(told("you moved: the sweep stays off")).toBeTrue()

    died(true, true); vit(60); advance(1010)
    ataxia.settings.mnemAfterDeath = false; vit(100); advance(1012)
    expect(opened).toBe(0)

    died(true, true); vit(60); advance(1010); ataxia.settings.paused = true; vit(100); advance(1181)
    expect(opened).toBe(0)
    expect(told("not ready in 180 s (curing is paused)")).toBeTrue()

    died(true, true); vit(60); advance(1010)
    local n = #said
    ataxia.mnemosyne.explore.on = true; vit(100); advance(1012)
    expect(opened).toBe(0)
    expect(#said).toBe(n) -- quiet: the player started it
  end)

  -- Review of 2026-12-18 (small-bugs, letter A): three claims about 023, read against the code.
  it("an unknown mana does not pass the 80% gate: the restart waits until the mana is read", function()
    died(true, true)
    ataxia.vitals.mp = nil
    advance(1040)
    expect(opened).toBe(0)
    expect(ataxiaTemp.afterDeathSweep.waiting).toBe("mana is not known yet")
    ataxia.vitals.mp, ataxia.vitals.maxmp = 100, nil
    advance(1045)
    expect(opened).toBe(0)
    ataxia.vitals.maxmp = 100
    advance(1047)
    expect(opened).toBe(1)
  end)

  it("a hit or an attack round from before the death is not a fight after the rebirth, and leaving the tower forgets both", function()
    reset({ basher = true })
    ataxia.settings.mnemAfterDeath = true
    ataxia.mnemosyne.run = { ripple = 52 }
    ataxia_afterDeathNoteSend("queue addclearfull freestand stand;;combination 569868 slice smash")
    ataxia_afterDeathNoteHit()
    expect(ataxiaTemp.afterDeathAttackAt ~= nil and ataxiaTemp.afterDeathHit ~= nil).toBeTrue()
    ataxia_afterDeathWatch("a robed dwarf") -- a death with the explorer on (008 M.exploreOnDeath)
    expect(ataxiaTemp.afterDeathAttackAt).toBeNil()
    expect(ataxiaTemp.afterDeathHit).toBeNil()
    local left
    registerAnonymousEventHandler = function(e, fn) if e == "mnemosyne left" then left = fn end return 1 end
    dofile(LEVI .. "mnemosyne/023_After_Death.lua")
    ataxia_afterDeathNoteSend("queue addclearfull freestand stand;;combination 569868 slice smash")
    ataxia_afterDeathNoteHit()
    left()
    expect(ataxiaTemp.afterDeathAttackAt).toBeNil()
    expect(ataxiaTemp.afterDeathHit).toBeNil()
  end)

  -- THE PAUSE (the maintainer, 2026-12-21: "it should pause for a period of time to allow the ripple mobs to reset back to their
  -- positions and stop chasing"). The rebirth is seen at 1003 here (the rebirth check ends at 1002).
  local glances
  local function pausing(below, secs, affix)
    died(nil, false) -- helper state only; the death below is with the explorer on
    ataxia.settings.mnemAfterDeathPause = secs
    ataxia.mnemosyne.runHasAffix = function(n) return n == affix end
    glances = {}
    ataxia.mnemosyne._glanceAble = function() return true end
    ataxia.mnemosyne._glanceStart = function(dir, look)
      glances[#glances + 1] = { at = NOW, dir = dir }
      local n = type(below) == "table" and (below[#glances] or below[#below]) or below
      tempTimer(0.3, function() look(n and { n = n } or nil) end)
    end
    said = {}
    ataxia_afterDeathWatch("a robed dwarf")
  end

  -- 2026-12-23 14:12:02: the boss alone killed us; he healed from about 54% to 79% in the 125 s of the pause, and killed us again.
  it("killed by the ripple's boss alone: 20 s and no waiting for the room below; another killer, company or an own length keep the pause", function()
    local W = "Chief Inspector Wavel El-Mellon Cloussoi the Third"
    local function boss(o)
      pausing(1, o.secs)
      advance(NOW)
      local MN = ataxia.mnemosyne
      MN.run = { ripple = 25, boss = W }
      MN.swarm = MN.swarm or {}
      local kinds, here, is = MN.swarm._kindsHere, MN.swarm._bossHere, MN.swarm._isBoss
      MN.swarm._isBoss = function(n) return n == MN.run.boss end
      ataxiaTemp.mnemBossAloneAt = o.alone and NOW - o.alone or nil
      MN.swarm._kindsHere = function() return o.kinds or { W:lower() } end
      MN.swarm._bossHere = function() return true end
      ataxia_afterDeathWatch(o.killer or W)
      MN.swarm._kindsHere, MN.swarm._bossHere, MN.swarm._isBoss = kinds, here, is
      return ataxiaTemp.afterDeathSweep
    end
    expect(boss({}).pause).toBe(20)
    advance(1010); expect(told("pausing 20 s here, for our defences")).toBeTrue()
    expect(opened).toBe(0)
    advance(1030); expect(opened).toBe(1)
    expect(boss({ killer = "a robed dwarf" }).pause).toBe(120)
    expect(boss({ kinds = { "a robed dwarf", W:lower() } }).pause).toBe(120)
    expect(boss({ secs = 90 }).pause).toBe(90)
    expect(boss({ kinds = {}, alone = 2 }).pause).toBe(20)   -- the empty list that comes before the slain line
    expect(boss({ kinds = {}, alone = 9 }).pause).toBe(120)
    expect(boss({ kinds = {} }).pause).toBe(120)
  end)

  it("the pause: healed and cured at once, the sweep starts 120 s after the rebirth, not before, with one line at its start", function()
    pausing(0)
    advance(1010)
    expect(told("pausing 120 s here")).toBeTrue()
    expect(ataxia_afterDeathWaits():find("the pause has 11", 1, true) ~= nil).toBeTrue()
    local lines = #said
    advance(1120)
    expect(opened).toBe(0)
    expect(#said).toBe(lines)
    expect(#glances).toBe(0)
    local rows = {}
    ataxia_decision = function(_, action, why) rows[#rows + 1] = action .. ": " .. why end
    advance(1126)
    expect(opened).toBe(1)
    expect(#glances).toBe(1)
    expect(glances[1].dir).toBe("down")
    expect(rows[#rows]:find("the room below is empty", 1, true) ~= nil).toBeTrue() -- the data for a better number later
    expect(ataxia_afterDeathWaits()).toBeNil()
  end)

  it("without the swarm an affliction holds the start, and the wait names it", function()
    local SW = ataxia.mnemosyne.swarm
    ataxia.mnemosyne.swarm = nil
    local waits, before, after
    local okW, errW = pcall(function()
      pausing(0)
      ataxia.afflictions.asthma = true
      advance(1130)
      waits, before = ataxia_afterDeathWaits() or "", opened
      ataxia.afflictions.asthma = nil
      advance(1140)
      after = opened
    end)
    ataxia.afflictions.asthma, ataxia.mnemosyne.swarm = nil, SW
    if not okW then error(errW, 0) end
    expect(before).toBe(0)
    expect(waits:find("not cured: asthma", 1, true) ~= nil).toBeTrue()
    expect(after).toBe(1)
  end)

  it("the pause runs beside the healing, not after it, and the healing still has its 180 s after the pause", function()
    pausing(0)
    vit(60); advance(1200)
    expect(opened).toBe(0)
    vit(100); advance(1203)
    expect(opened).toBe(1)

    pausing(0)
    vit(60); advance(1299)
    expect(ataxiaTemp.afterDeathSweep ~= nil).toBeTrue()
    advance(1302)
    expect(opened).toBe(0)
    expect(told("not ready in 300 s")).toBeTrue()
  end)

  it("denizens in the room below: 30 s more and another look, three times at most, then we go", function()
    pausing({ 2, 0 })
    advance(1130)
    expect(opened).toBe(0)
    expect(told("2 denizens in the room below; waiting 30 s more (1 of 3 at most)")).toBeTrue()
    expect(ataxia_afterDeathWaits():find("2 denizens in the room below: looking again in", 1, true) ~= nil).toBeTrue()
    advance(1150)
    expect(opened).toBe(0)
    expect(#glances).toBe(1)
    advance(1157)
    expect(opened).toBe(1)
    expect(#glances).toBe(2)
    expect(told("still in the room below")).toBeFalse()

    pausing(1) -- it lives there
    advance(1212)
    expect(opened).toBe(0)
    expect(#glances).toBe(3)
    advance(1222)
    expect(opened).toBe(1)
    expect(#glances).toBe(4)
    expect(told("1 denizen still in the room below")).toBeTrue()
  end)

  it("a glance that gives nothing, or none possible (blind, switched off), does not hold the sweep", function()
    pausing(nil)
    advance(1127)
    expect(opened).toBe(1)
    expect(#glances).toBe(2) -- no answer: once more, then we go
    pausing(3)
    ataxia.mnemosyne._glanceAble = function() return false, "we are blind without mindseye" end
    advance(1125)
    expect(opened).toBe(1)
    expect(#glances).toBe(0)
    pausing(3)
    ataxia.mnemosyne._glanceStart = function() end -- no answer at all
    advance(1130)
    expect(opened).toBe(1)
  end)

  it("the look waits for balance and equilibrium, 5 s at most", function()
    pausing(0)
    local up = false
    ataxia.mnemosyne._balEqUp = function() return up end
    advance(1125)
    expect(#glances).toBe(0)
    up = true
    advance(1129)
    expect(#glances).toBe(1)
    expect(opened).toBe(1)
    pausing(0)
    ataxia.mnemosyne._balEqUp = function() return false end
    advance(1132)
    expect(#glances).toBe(1)
    expect(opened).toBe(1)
  end)

  it("dementia gives the room a new number at each look: that is no move; without it a new number is one", function()
    -- Demented to the end; cured at 1030, the true number at 1040; cured, the true number, then a walk out; never demented, a walk out.
    for _, o in ipairs({ { to = 1300, go = true }, { to = 1030, back = true, go = true }, { to = 1030, back = true, walk = true }, { to = 0, walk = true } }) do
      pausing(0)
      ataxia.mnemosyne.map.drActive = function() return NOW < o.to end
      if o.to > 0 then for s = 1021, 1029, 2 do advance(s); gmcp.Room.Info.num = 80000 + s end end
      advance(1040)
      if o.back then gmcp.Room.Info.num = 67405 end
      advance(1060)
      if o.walk then gmcp.Room.Info.num = 68131 end
      advance(1130)
      expect(opened).toBe(o.go and 1 or 0)
    end
  end)

  it("Sanctioned Wade weakens us each 30 s: 45 s at most, and one more look; an own length counts, 0 is no pause", function()
    pausing(2, nil, "Sanctioned Wade")
    expect(ataxia_afterDeathPause()).toBe(45)
    advance(1045)
    expect(#glances).toBe(0)
    advance(1052)
    expect(#glances).toBe(1)
    advance(1084)
    expect(opened).toBe(1)
    expect(#glances).toBe(2)

    pausing(0, 20)
    advance(1021)
    expect(opened).toBe(0)
    advance(1027)
    expect(opened).toBe(1)

    pausing(0, 0)
    advance(1008)
    expect(opened).toBe(1)
    expect(told("pausing")).toBeFalse()
  end)

  it("`mnem explore on` in the pause goes at once: no line, no second start, and the rooms of the death still come last", function()
    pausing(0)
    advance(1030)
    local n = #said
    ataxia.mnemosyne.explore.on = true
    advance(1300)
    expect(opened).toBe(0)
    expect(#said).toBe(n)
    expect(#glances).toBe(0)
    expect(ataxiaTemp.mnemPanicRooms[69024]).toBe(2)
  end)

  it("two death signals with no room number at all within 5 s are ONE death (the time decides; nothing to compare)", function()
    reset({ basher = true })
    gmcp.Room.Info.num = nil
    advance(1000); ataxia_deathSignal()
    local first = ataxiaTemp.deathSignal
    advance(1001); ataxia_deathSignal()
    expect(ataxiaTemp.deathSignal == first).toBeTrue()
    gmcp.Room.Info.num = 67405 -- a room appears: the rebirth, a new death
    ataxia_deathSignal()
    expect(ataxiaTemp.deathSignal == first).toBeFalse()
  end)
end)

end)
for _, n in ipairs(NAMES) do _G[n] = saved[n][1] end
if not okAll then error(errAll, 0) end
