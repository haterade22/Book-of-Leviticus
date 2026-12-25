-- src_new/tests/replay/harness.lua -- the death replay harness (README.md in this folder).
--
-- One analysed wade death (<repo>/../.wades/deaths/<id>.md) becomes a scenario (scenarios/<id>.lua): a
-- timeline of what the game told us, in time order, and the PROPERTIES that the analysis says a correct
-- system keeps. This file loads the REAL tower code (the map 005, the explorer 008, the swarm 009, the
-- basher 001/002 and its dispatcher genrunning/004, the queue helper ataxia/003), feeds the timeline
-- through the same entry points the client uses (gmcp events and their handlers, the prompt's basher round,
-- the bodies of the real triggers in H.TRIGGERS), advances a fake clock and fires the code's own timers, and
-- records every send() and every decision-log row. A property is a Lua function over that record.
--
-- What is NOT real here, and why (each is a mock, not a guess about the game):
--   * the game: our sends are recorded, never executed. What the game did (a room change, a hit, a
--     vitals prompt) comes from the timeline, which the generator (tools/death_replay.py) takes from the
--     death's own log. So a replay shows the DECISIONS our code makes on the evidence it got; it cannot
--     show what the game would have done after a different decision.
--   * the decision log writer (misc_scripts/034): a recorder with the same entry points (ataxia_decision,
--     ataxiaWhy.open/hold/pick/skip/close).
--   * M._cfg (the saved settings): the scenario's `swarm` table; the rest are the code's own defaults.
--   * echo functions: recorded. search_targets (genrunning/002): not loaded, the target is the timeline's.
--   * where the log is not enough: the explorer's route (init.walk = "log"), a tick's phase (`tick`), a `pin`.
--     Each is listed in rec.pins (README.md, "Where the log is not enough").
--
-- All test files share ONE Lua state (src_new/tests/test_runner.lua): run() snapshots every global and
-- the fields of `table`/`string`/`math` it may replace, and restores them before it returns, also when a
-- step fails.
local H = {}

H.SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
-- The real files, in the client's load order (folder order in src_new/scripts/_groups.yaml: ataxia,
-- basher, genrunning, mnemosyne). Registration order decides handler order, as in Mudlet: the basher's
-- gmcp.Char.Vitals dispatcher (genrunning/004) runs before the swarm's (009), which is the order the
-- comment at 009 S.panicFirst describes.
H.LOAD = {
  "misc_scripts/038_Own_Items.lua", -- "whose item is this?": every profile has these (test_runner.lua loads it too)
  "misc_scripts/002_System_Class_Functions.lua",
  "misc_scripts/005_Tower_Boons.lua",
  "ataxia/003_Queueing_Related.lua",
  "ataxia/008_Bash_Curing_Profile.lua",
  "basher/001_Bashing_Functions.lua",
  "basher/002_Class_Bashing.lua",
  "basher/003_Bash_Stats_Functions.lua",
  "basher/008_Denizen_State.lua",
  "basher/016_Numb_Debt.lua", -- ataxia_effHp/effHpp: what every safety reads as our life (2026-12-24)
  "basher/018_Hidden_Health.lua", -- the estimate while recklessness hides our health (2026-12-24)
  "basher/020_Denizen_Blows_Data.lua", -- what each kind deals (S._knownDeadly, S._roomRound), v4.7.848
  "basher/021_Denizen_Blows.lua",
  "basher/024_Rescues_Now.lua", -- what genrunning/004 asks before every hold (2026-12-24)
  "genrunning/002_search_targets.lua", -- its helpers (the stormhammer list); the pick itself stays the timeline's (promptLine)
  "genrunning/004_Autobashing_Functions.lua",
  "mnemosyne/005_Ripple_Map.lua",
  "mnemosyne/008_Explorer.lua",
  "mnemosyne/009_Swarm_Tactics.lua",
  "mnemosyne/017_Affix_Registry.lua",
  "mnemosyne/018_Magi_Kite.lua",
  "mnemosyne/030_Wait_Sip.lua",
  "mnemosyne/032_Priest_Mana.lua", -- the corrupted priest: our mana is our life beside him (v4.7.849)
  "mnemosyne/033_Basilisk_Gaze.lua", -- the shadowy basilisk (S._gazeStepFirst), 2026-12-24
  "mnemosyne/034_Sky_Rest.lua", -- a boss who follows: the rest in the air, who dragged us, the held landing (v4.7.854)
  "update_stuff/003_ataxia_RoomContents_Update.lua", -- the room's list (`items`): its own order and its claim by Room.Info
}

-- The real triggers a `line` event runs (src_new/triggers): the body of each file is run with `matches` and
-- `line` set, as Mudlet runs it. `lua` is the file's pattern in Lua syntax (the files use PCRE, type 1, or an exact
-- line, type 3); a test in test_death_replays.lua checks that each pattern is still in its file.
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
H.TRIGGERS = {
  { file = TRG .. "351_Health_Lost_By_Type.lua", pcre = [[^Health lost: (\d+) \(([^)]+)\)\.?$]],
    lua = { "^Health lost: (%d+) %(([^)]+)%)%.?$" } },
  { file = TRG .. "misc_alerts/004_We're_tumbling.lua", pcre = [[^You begin to tumble agilely to the (\w+).$]],
    lua = { "^You begin to tumble agilely to the (%w+).$" } },
  { file = TRG .. "misc_alerts/003_Tumble_Canceled.lua", pcre = "You cease your tumbling.",
    lua = { "^You cease your tumbling%.$" } },
  { file = TRG .. "mnemosyne/022_Flight_Lines.lua", pcre = [[^The ring of shining metal carries you up into the skies\.]],
    lua = { "^The ring of shining metal carries you up into the skies%.", "^You land easily, back on the ground again%." } },
  { file = TRG .. "mnemosyne/050_Dragged_From_Sky.lua", pcre = "^A tentacle shoots up from the ground, wraps itself around you",
    lua = { "^A tentacle shoots up from the ground, wraps itself around you, and drags you back to earth%.$" } },
  { file = TRG .. "mnemosyne/011_Ice_Slip.lua", pcre = "^You slip and fall on the ice",
    lua = { "^You slip and fall on the ice" } },
  { file = TRG .. "mnemosyne/114_Escape_Move_Answer.lua", pcre = "You must regain balance first.",
    lua = { "^You must regain balance first%.$", "^You must regain equilibrium first%.$",
            "^You are recovering equilibrium and cannot move yet%.$", "^%[System%]: Running queued %w+ command: LVMOVE",
            "^%[System%]: Added (.+) to your ([%w! ]+) queue%.", "^%[System%]: Prepended (.+) to your ([%w! ]+) queue%.",
            "^You are too stunned to be able to do anything%.$", "^You are no longer stunned%.$", "^Now now, don't be so hasty!$" } },
  { file = TRG .. "mnemosyne/143_Nightmare_Forms.lua", pcre = "^A twisted nightmare forms in the wake of fresh death",
    lua = { "^A twisted nightmare forms in the wake of fresh death",
            "^Pale vapour spills across the ground as a manifested nightmare drifts silently into view" } },
  { file = TRG .. "mnemosyne/144_Slain_Away.lua", pcre = [[^You have slain (.+)\.$]],
    lua = { "^You have slain (.+)%.$" } },
  -- 2026-12-15 (the Tenderised Flesh death): a salve's pain and a burning tick, read by mnemosyne/024_Tender_Salve when it is loaded.
  { file = TRG .. "mnemosyne/151_Tender_Salve_Pain.lua", pcre = "The pain of your burned skin meeting salve makes your head spin.",
    lua = { "^The pain of your burned skin meeting salve makes your head spin%.$" } },
  { file = TRG .. "mnemosyne/148_Burning_Tick.lua", pcre = "Flames lick around you - you are on fire!",
    lua = { "^Flames lick around you %- you are on fire!$" } },
  { file = TRG .. "mnemosyne/150_Burning_Salved.lua", pcre = "The fires consuming you diminish somewhat.",
    lua = { "^The fires consuming you diminish somewhat%.$", "^The raging fire about your skin goes out%.$" } },
  -- 2026-12-24 (the raw wade records): what a swing costs, a hit that waits, the end of a tumble, what heals while our health is hidden, the priest.
  { file = TRG .. "825_Balance_Used.lua", pcre = [[^Balance used: ([\d.]+)s\.$]], lua = { "^Balance used: ([%d.]+)s%.$" } },
  { file = TRG .. "001_QUEUE_COLOR_BALANCE.lua", pcre = [[^(.*) was added to your balance queue\.$]],
    lua = { "^(.*) was added to your balance queue%.$" } },
  { file = TRG .. "misc_alerts/005_Tumble_Complete.lua", pcre = [[^You tumble out of the room\.$]], lua = { "^You tumble out of the room%.$" } },
  { file = TRG .. "mnemosyne/162_Roll_Hide_Shed.lua", pcre = "^Your inelegant departure sends your pursuers",
    lua = { "^Your inelegant departure sends your pursuers" } },
  { file = TRG .. "balances/002_Sip_Used.lua", pcre = "The elixir heals and soothes you.",
    lua = { "^You take a drink from .+ vial%.$", "^The elixir heals and soothes you%.$", "^Your mind feels stronger and more alert%.$" } },
  { file = TRG .. "balances/004_Potash_Moss_Used.lua", pcre = "You feel your health and mana replenished.",
    lua = { "^You feel your health and mana replenished%.$" } },
  { file = TRG .. "mnemosyne/049_Ablaze_Burn.lua", pcre = [[^The roaring inferno engulfs you as you fight to find a way out\.$]],
    lua = { "^The roaring inferno engulfs you as you fight to find a way out%.$" } },
  { file = TRG .. "mnemosyne/176_Corrupted_Priest_Comes.lua", pcre = "^Blinding light flashes across your vision, the sacred flames",
    lua = { "^Blinding light flashes across your vision, the sacred flames" } },
  { file = TRG .. "mnemosyne/177_Corrupted_Priest_Kills.lua",
    pcre = [[^A terrible flash and an instant of soul searing agony herald the prayer's end\.]],
    lua = { "^A terrible flash and an instant of soul searing agony herald the prayer's end%." } },
}
-- { [boon name] = its global }, read from the shipped files: 004's table, and each trigger mnemosyne/NNN that sets one flag.
local boonFlags
function H.boonFlags()
  if boonFlags then return boonFlags end
  boonFlags = {}
  local fh = assert(io.open(H.SCR .. "mnemosyne/004_Parsers.lua", "r"))
  local src = fh:read("*a"):match("M%.BOON_FLAGS = {(.-)\n}")
  fh:close()
  for name, flag in src:gmatch('%["([^\n]-)"%]%s*=%s*"(%w+)"') do boonFlags[name] = flag end
  for name, spec in pairs({ ["Roll Hide"] = "021_Roll_Hide:mnemRollHide", ["Death Stare"] = "085_Death_Stare:mnemDeathStare",
                            ["Hammer and Anvil"] = "018_Hammer_And_Anvil:mnemHammerAnvil", ["Resourceful"] = "045_Resourceful:mnemResourceful",
                            ["Bloodscent"] = "027_Bloodscent:mnemBloodscent", ["Searing Light"] = "087_Searing_Light:mnemSearingLight",
                            ["Obligate Carnivore"] = "081_Obligate_Carnivore:mnemObligateCarnivore",
                            ["Berserker's Edge"] = "083_Berserkers_Edge:mnemBerserkersEdge", ["Borrowed Power"] = "058_Borrowed_Power:mnemBorrowedPower",
                            ["Songstep"] = "057_Songstep:mnemSongstep", ["Icy Heart"] = "055_Icy_Heart:mnemIcyHeart",
                            ["Falconer's Tactics"] = "046_Falconers_Tactics:mnemFalconersTactics" }) do
    local file, flag = spec:match("^(.-):(.+)$")
    local th = assert(io.open(TRG .. "mnemosyne/" .. file .. ".lua", "r"), "no trigger " .. file)
    local sets = th:read("*a"):find(flag .. " = true", 1, true)
    th:close()
    if not sets then error("the trigger " .. file .. " sets " .. flag .. " no more: correct H.boonFlags", 0) end
    boonFlags[name] = flag
  end
  return boonFlags
end
-- The shipped sip functions (Algedonic.sipMana, Algedonic.sipWanted and what they stand on), run as they are.
function H.sipDoor()
  local path = "src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua"
  local fh = assert(io.open(path, "r"), "no " .. path)
  local src = fh:read("*a"):gsub("\r\n", "\n")
  fh:close()
  local head = src:match("\n(local SIP_ANSWER.-)\n%-%- The order of a class rule")
  local want = src:match("\n(function Algedonic%.sipWanted.-\nend)")
  if not (head and want) then error("the sip functions moved in " .. path .. ": correct H.sipDoor", 0) end
  assert(loadstring(head .. "\n" .. want, "@sip door"))()
end
local function triggerBody(path)
  local fh = io.open(path, "r")
  if not fh then error("no trigger file " .. path, 0) end
  local src = fh:read("*a")
  fh:close()
  local body = src:match("%]%]%-%-\r?\n(.*)$")
  if not body then error("no body after the header in " .. path, 0) end
  local fn, err = loadstring(body, "@" .. path)
  if not fn then error("trigger " .. path .. " does not compile: " .. tostring(err), 0) end
  return fn, src
end
H.triggerBody = triggerBody

-- The epoch of 00:00:00 on the scenario's day. Any number works: the code compares differences.
local BASE = 1800000000

-- "HH:MM:SS.mmm" -> seconds since the scenario's midnight (a number passes through).
function H.secs(stamp)
  if type(stamp) == "number" then return stamp end
  local h, m, s = tostring(stamp):match("^(%d+):(%d+):([%d%.]+)$")
  if not h then error("bad time stamp: " .. tostring(stamp), 2) end
  return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s)
end
function H.stamp(epoch)
  local t = epoch - BASE
  local h = math.floor(t / 3600)
  local m = math.floor((t % 3600) / 60)
  return string.format("%02d:%02d:%06.3f", h, m, t % 60)
end

local LONG = { n = "north", s = "south", e = "east", w = "west", u = "up", d = "down",
               ne = "northeast", nw = "northwest", se = "southeast", sw = "southwest",
               ["in"] = "in", out = "out" }
local function longDir(d)
  if d == nil then return nil end
  d = tostring(d):lower()
  return LONG[d] or d
end
H.longDir = longDir

-- "You see exits leading north and south." from a list of directions (the line the game prints; 005
-- MAP.onExitsLine parses it).
local function exitsLine(dirs)
  local long = {}
  for _, d in ipairs(dirs) do long[#long + 1] = longDir(d) end
  if #long == 0 then return "There are no obvious exits." end
  if #long == 1 then return "You see a single exit leading " .. long[1] .. "." end
  local head = table.concat(long, ", ", 1, #long - 1)
  return "You see exits leading " .. head .. (#long > 2 and "," or "") .. " and " .. long[#long] .. "."
end
H.exitsLine = exitsLine

local function copyShallow(t)
  local o = {}
  for k, v in pairs(t or {}) do o[k] = v end
  return o
end

-- ---------------------------------------------------------------------------
-- The run
-- ---------------------------------------------------------------------------
-- The globals a replay starts with: Lua 5.1's own, the test runner's, and lupa's (tools/run_lua_tests.py).
local KEEP = {}
for _, k in ipairs({ "_G", "_VERSION", "assert", "collectgarbage", "coroutine", "debug", "dofile", "error", "gcinfo",
                     "getfenv", "getmetatable", "io", "ipairs", "load", "loadfile", "loadstring", "math", "module",
                     "newproxy", "next", "os", "package", "pairs", "pcall", "print", "rawequal", "rawget", "rawset",
                     "require", "select", "setfenv", "setmetatable", "string", "table", "tonumber", "tostring", "type",
                     "unpack", "xpcall", "bit", "jit", "arg", "python", "ONLY_TEST_FILE", "describe", "it", "expect" }) do
  KEEP[k] = true
end
function H.run(scn)
  -- Every global, and the library fields a loaded file may replace (test_escape_bound_2026_12_07.lua:
  -- table.contains), as they are now.
  local saved = {}
  for k, v in pairs(_G) do saved[k] = v end
  local savedLib = { table = copyShallow(table), string = copyShallow(string), math = copyShallow(math) }

  local rec = { id = scn.id, sends = {}, rows = {}, echoes = {}, errors = {}, pins = {}, checks = {}, events = 0,
                fired = 0 }
  -- A CLEAN STATE, BOTH WAYS. The loaded files keep what they find (`ataxiaBasher_incSamples = ataxiaBasher_incSamples
  -- or {}`): a table an earlier test file left would be filled by this replay and handed back to the files after it
  -- (restoring the reference restores the filled table), and a helper an earlier file defined (ataxia_effHp, ...) would
  -- change this replay's decisions by test order. So the replay starts with the Lua library, the test functions and a
  -- fresh copy of the Mudlet mock, and nothing else.
  for k in pairs(saved) do if not KEEP[k] then _G[k] = nil end end
  local okMock, errMock = pcall(dofile, "src_new/tests/mock_mudlet.lua")
  local okRun, errRun
  if okMock then
    okRun, errRun = pcall(H._run, scn, rec)
  else
    okRun, errRun = false, "the Mudlet mock did not load: " .. tostring(errMock)
  end

  for k in pairs(_G) do if saved[k] == nil then _G[k] = nil end end
  for k, v in pairs(saved) do _G[k] = v end
  for lib, fields in pairs(savedLib) do
    local t = _G[lib]
    for k in pairs(t) do if fields[k] == nil then t[k] = nil end end
    for k, v in pairs(fields) do t[k] = v end
  end
  if not okRun then
    rec.errors[#rec.errors + 1] = "the replay stopped: " .. tostring(errRun)
    rec.stopped = tostring(errRun)
  end
  return rec
end

function H._run(scn, rec)
  local clock = BASE + H.secs(scn.start or scn.timeline[1].at)
  local function now() return clock end
  rec.now = now
  local function note(kind, msg) rec.errors[#rec.errors + 1] = H.stamp(clock) .. " " .. kind .. ": " .. tostring(msg) end

  -- The clock, timers and events ---------------------------------------------------------------
  getEpoch = now
  local timers, timerId = {}, 0
  tempTimer = function(delay, fn)
    timerId = timerId + 1
    if type(fn) == "string" then fn = loadstring(fn) end
    timers[timerId] = { due = clock + (tonumber(delay) or 0), fn = fn, id = timerId }
    return timerId
  end
  killTimer = function(id)
    if id ~= nil and timers[id] then timers[id] = nil; return true end
    return false
  end
  local handlers, handlerId = {}, 0
  registerAnonymousEventHandler = function(ev, fn)
    handlerId = handlerId + 1
    handlers[ev] = handlers[ev] or {}
    table.insert(handlers[ev], { id = handlerId, fn = fn })
    return handlerId
  end
  registerNamedEventHandler = function(_, _, ev, fn) return registerAnonymousEventHandler(ev, fn) end
  killAnonymousEventHandler = function(id)
    for _, list in pairs(handlers) do
      for i = #list, 1, -1 do if list[i].id == id then table.remove(list, i); return true end end
    end
    return false
  end
  killNamedEventHandler = function() return true end
  raiseEvent = function(ev, ...)
    for _, h in ipairs(copyShallow(handlers[ev] or {})) do
      local fn = h.fn
      if type(fn) == "string" then fn = _G[fn] end
      if type(fn) == "function" then
        local ok, err = pcall(fn, ev, ...)
        if not ok then note("handler error (" .. ev .. ")", err) end
      end
    end
  end
  -- Fire every timer due at or before `to`, in due order, with the clock at its due time.
  local function advance(to)
    while true do
      local nextT
      for _, t in pairs(timers) do
        if t.due <= to and (not nextT or t.due < nextT.due or (t.due == nextT.due and t.id < nextT.id)) then nextT = t end
      end
      if not nextT then break end
      timers[nextT.id] = nil
      if nextT.due > clock then clock = nextT.due end
      rec.fired = rec.fired + 1
      if type(nextT.fn) == "function" then
        local ok, err = pcall(nextT.fn)
        if not ok then note("timer error", err) end
      end
    end
    if to > clock then clock = to end
  end

  -- What we send, and what we print ------------------------------------------------------------
  send = function(cmd)
    local alias = ataxiaTemp and ataxiaTemp.chainAlias and ataxiaTemp.chainAlias.lvmove
    local row = { t = clock, cmd = tostring(cmd), room = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.map
                  and ataxia.mnemosyne.map.current }
    if tostring(cmd):find("lvmove", 1, true) then row.move = alias and alias.text or nil end
    rec.sends[#rec.sends + 1] = row
    raiseEvent("sysDataSendRequest", tostring(cmd))
  end
  sendAll = function(...) for _, c in ipairs({ ... }) do send(c) end end
  sendGMCP = function() end
  local function say(t) rec.echoes[#rec.echoes + 1] = { t = clock, text = tostring(t) } end
  cecho, decho, hecho, echo, ataxiaEcho, debugc = say, say, say, say, say, function() end
  deleteFull, bashConsoleLine, leviHighlight = function() end, say, function() end
  leviEcho = function(tag, t) say((tag and ("[" .. tostring(tag) .. "] ") or "") .. tostring(t)) end
  -- The decision log: frame rows (the basher's round) and frame-free rows (ataxia_decision).
  local frames = {}
  local function fmt(why, ...)
    if select("#", ...) > 0 then
      local ok, s = pcall(string.format, tostring(why), ...)
      if ok then return s end
    end
    return tostring(why)
  end
  ataxia_decision = function(sys, act, why)
    rec.rows[#rec.rows + 1] = { t = clock, sys = tostring(sys), act = tostring(act), why = tostring(why) }
  end
  ataxiaWhy = setmetatable({
    on = function() return true end,
    live = function() return #frames > 0 end,
    open = function(sys) frames[#frames + 1] = { sys = sys, hold = nil, pick = nil, skips = {} } end,
    hold = function(why, ...) local f = frames[#frames]; if f and not f.hold then f.hold = fmt(why, ...) end end,
    pick = function(name, why, ...) local f = frames[#frames]; if f and not f.pick then f.pick = { name, fmt(why, ...) } end end,
    skip = function(name, why, ...) local f = frames[#frames]; if f then f.skips[#f.skips + 1] = { name, fmt(why, ...) } end end,
    close = function()
      local f = table.remove(frames)
      if not f then return end
      if f.pick then
        rec.rows[#rec.rows + 1] = { t = clock, sys = f.sys, act = tostring(f.pick[1]), why = f.pick[2], skips = f.skips }
      elseif f.hold then
        rec.rows[#rec.rows + 1] = { t = clock, sys = f.sys, act = "hold", why = f.hold, skips = f.skips }
      end
    end,
  }, { __index = function() return function() end end })

  -- The world before the first line ------------------------------------------------------------
  local init = scn.init or {}
  local maxhp = tonumber(init.maxhp) or 10000
  local maxmp = tonumber(init.maxmp) or 10000
  gmcp = {
    Room = { Info = { num = init.room, name = "", area = "the Mnemosyne", exits = {}, environment = init.env,
                      details = init.indoors and { "indoors" } or {} } },
    Char = { Status = { class = init.class or "Serpent", level = "99" },
             Vitals = { hp = maxhp, maxhp = maxhp, mp = maxmp, maxmp = maxmp, bal = "1", eq = "1" },
             Defences = {}, Afflictions = {} },
    IRE = { Target = { Info = {} } },
  }
  ataxia = { settings = { separator = ";", sipping = { manause = 30 }, defences = { current = "" } },
             vitals = { hp = maxhp, maxhp = maxhp, hpp = 100, mp = maxmp, maxmp = maxmp, mpp = 100, bal = true, eq = true,
                        rage = 0 },
             afflictions = {}, defences = {}, denizensHere = {} }
  ataxiaTemp = { class = init.class or "Serpent", denizenState = {} }
  ataxiaTables = {}
  -- The saved basher settings the round reads; `battlerage` is per class and empty here (no rage abilities).
  ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, fleeThresholdPct = 25, shieldThresholdPct = 40,
                   battlerage = {}, autoLearn = true, targetList = { [""] = {} } } -- the tower's hunting list learns each name it meets
  -- The Runewarden's round reads its slot with no guard (basher/002): no rage ability, its raze is an empty string.
  if init.class == "Runewarden" then ataxiaBasher.battlerage.Runewarden = { raze = "" } end
  for k, v in pairs(init.basher or {}) do ataxiaBasher[k] = v end
  bashStats = {}
  target, found_target = nil, false
  mmp = { paused = false, pause = function() end }
  ataxia_isMaintainer = function() return true end
  if init.flight then ataxia_artefact = function(power) return power == "flying" end end -- we own a ring of flying (S._flightKnown)
  ataxia_paused = function() return false end
  affed = function(what)
    local v = ataxia.afflictions[tostring(what):lower()]
    if v == nil or v == false then return false end
    if type(v) == "number" then return v > 0 end
    return true
  end
  table.contains = table.contains or function(t, v)
    if type(t) ~= "table" then return false end
    for _, x in pairs(t) do if x == v then return true end end
    return false
  end
  get_Battlerage = function() end
  getMudletHomeDir = function() return ".tmp/replay-home" end
  getProfilePath = getMudletHomeDir
  -- The boons and their globals (004 sets them from the boon screen): one global each, as named.
  for k, v in pairs(init.globals or {}) do _G[k] = v end

  for _, path in ipairs(scn.load or H.LOAD) do
    local ok, err = pcall(dofile, H.SCR .. path)
    if not ok then error("failed to load " .. path .. ": " .. tostring(err), 0) end
  end
  -- The one door for "mana first": the shipped functions themselves, cut out of algedonic_defense/001 (the rest of it is 2,500 lines of
  -- curing and is not loaded). Their one send is recorded; the game never answers it here.
  Algedonic = {}
  ataxia_sendCuringPriority = function(cmd) send(cmd) end
  H.sipDoor()
  -- The pick of a target is the timeline's (its live row), and the room's text window is not drawn.
  search_targets, ataxia_Update_RoomContents = function() end, function() end
  -- The deaths are the maintainer's: his items (misc_scripts/038), as the runner's test files say it.
  ataxia_isMaintainer = function() return true end
  local M = ataxia.mnemosyne
  local S, MAP = M.swarm, M.map
  rec.S, rec.M, rec.MAP = S, M, MAP
  local cfg = { enabled = false, swarm = copyShallow(init.swarm or { enabled = true, threshold = 3 }) }
  M._cfg = function() return cfg end
  -- M.echo lives in mnemosyne/001 (the HTTP client), which this load leaves out.
  M.echo = function(t) say("(MNEM): " .. tostring(t)) end
  M.run = M.run or {}
  M.run.ripple = init.ripple or 1
  M.run.active = true
  M.explore = M.explore or {}
  M.explore.on = init.explore ~= false
  M.explore.lavaRooms, M.explore.lavaEdges = M.explore.lavaRooms or {}, M.explore.lavaEdges or {}
  for k, v in pairs(init.globals or {}) do _G[k] = v end -- again: a loaded file may reset one at load
  ataxiaTemp = ataxiaTemp or {}
  for k, v in pairs(init.temp or {}) do ataxiaTemp[k] = v end -- a session belief that a game line before the window made
  -- The ripple's affixes (`init.affixes`, a list of names), as WADE STATUS gives them to the registry (017) before
  -- the first room. Not named: the code knows none, as after a restart of Mudlet.
  if init.affixes and M.onAffixesSeen then
    local list = {}
    for _, n in ipairs(init.affixes) do list[#list + 1] = { name = n, description = "" } end
    M.onAffixesSeen(list)
  end
  -- THE BOONS HELD (`init.boons`, a list of names from the wade log's "held" row): each sets the global that the shipped code
  -- gives it (004 M.BOON_FLAGS, or the trigger of its own that names it), and M._heldBoons (004, not loaded) answers with them.
  if init.boons then
    local flags, held = H.boonFlags(), {}
    for _, n in ipairs(init.boons) do
      held[n] = true
      if flags[n] then _G[flags[n]] = true end
    end
    M._heldBoons = function() return copyShallow(held) end
  end
  for k, v in pairs(init.run or {}) do M.run[k] = v end -- lives, boss: WADE STATUS gave them before the window
  if MAP and MAP.reset then MAP.reset() end
  MAP._wasInMnem = true
  -- The map the window starts with: the rooms walked before it, fed to the real map in order (005 MAP.onRoom and
  -- MAP.onExitsLine, as the gmcp.Room.Info handler and the exits trigger feed them). A room the log could not name
  -- (0) breaks the chain: the next room is recorded with no edge from the one before.
  for _, w in ipairs(scn.walked or {}) do
    local num, dir, exits = w[1], w[2], w[3]
    if num == 0 or num == nil then
      MAP.current = nil
    else
      MAP.onRoom(num, nil, {}, dir and longDir(dir) or nil)
      if exits then MAP.onExitsLine(exitsLine(exits)) end
    end
  end
  -- The rooms of this ripple with an open sky that we saw before the window (init.sky), through the real reader (034 S._noteSky).
  for _, num in ipairs(init.sky or {}) do
    local was = gmcp.Room.Info
    gmcp.Room.Info = { num = num, name = "", exits = {}, environment = "Urban", details = {} }
    S._noteSky()
    gmcp.Room.Info = was
  end
  -- Stubs the scenario names for a function this load does not have (a class helper, an artefact
  -- reader). Recorded, so a reader of the result sees each one.
  for name, v in pairs(scn.stubs or {}) do
    _G[name] = v
    rec.pins[#rec.pins + 1] = "stub " .. name
  end

  -- THE EXPLORER'S ROUTE IS THE LOG'S (init.walk = "log"). Which door the sweep takes next (008 M._nextExploreStep)
  -- reads the whole ripple's map, glances and failures, more than a log of one death holds; a different door than the
  -- live one sends the replay into rooms the timeline never visits, and every decision after it is about a fight that
  -- did not happen. So the route is the live one: the step is the door of the `walk` event (the live echo "room clear
  -- -> moving <dir>") from WALK_BEFORE s before now to WALK_AHEAD s after it; no walk there, and the sweep holds
  -- (nil: the tick's own "nothing to do" branch). Everything else of the tick (the swarm delegation, the holds, the
  -- move, its timeout) is the real code. Recorded as a stub.
  if init.walk == "log" then
    local walks = {}
    for _, e in ipairs(scn.timeline) do if e.walk then walks[#walks + 1] = { t = BASE + H.secs(e.at), dir = e.walk } end end
    table.sort(walks, function(a, b) return a.t < b.t end)
    local function logStep()
      local best
      for _, w in ipairs(walks) do
        if w.t >= clock - H.WALK_BEFORE and w.t <= clock + H.WALK_AHEAD then
          if not best or math.abs(w.t - clock) < math.abs(best.t - clock) then best = w end
        end
      end
      return best and best.dir or nil
    end
    M._nextExploreStep = logStep
    rec.pins[#rec.pins + 1] = "stub M._nextExploreStep: the route of the log (" .. #walks .. " walks)"
  end

  -- The game's lines -------------------------------------------------------------------------
  local lastHp = maxhp
  local function setVitals(v)
    if v.maxhp then maxhp = v.maxhp end
    local hp = tonumber(v.hp) or (v.hpp and math.floor(v.hpp * maxhp / 100)) or ataxia.vitals.hp
    ataxia.vitals.hp, ataxia.vitals.maxhp = hp, maxhp
    ataxia.vitals.hpp = math.floor(hp * 100 / maxhp)
    gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = tostring(hp), tostring(maxhp)
    if v.maxmp then maxmp = v.maxmp; ataxia.vitals.maxmp, gmcp.Char.Vitals.maxmp = maxmp, tostring(maxmp) end
    if v.mp then ataxia.vitals.mp, gmcp.Char.Vitals.mp = v.mp, tostring(v.mp) end
    ataxia.vitals.mpp = math.floor((tonumber(ataxia.vitals.mp) or maxmp) * 100 / maxmp)
    if v.bal ~= nil then
      ataxia.vitals.bal = v.bal == 1 or v.bal == true
      gmcp.Char.Vitals.bal = ataxia.vitals.bal and "1" or "0"
    end
    if v.eq ~= nil then
      ataxia.vitals.eq = v.eq == 1 or v.eq == true
      gmcp.Char.Vitals.eq = ataxia.vitals.eq and "1" or "0"
    end
    -- The net feed of the damage watchdog (basher/001 ataxiaBasher_recordDamage): the prompt's drop.
    if hp < lastHp and ataxiaBasher_recordDamage then pcall(ataxiaBasher_recordDamage, lastHp - hp) end
    lastHp = hp
  end

  local function arrive(e)
    local num = e.room
    if e.dir then MAP._lastMoveDir = longDir(e.dir) end
    gmcp.Room.Info = { num = num, name = "", area = "the Mnemosyne", exits = {}, environment = e.env,
                       details = e.indoors and { "indoors" } or {} }
    raiseEvent("gmcp.Room.Info")
    raiseEvent("gmcp.Room")
    if e.exits then
      local ok, err = pcall(MAP.onExitsLine, exitsLine(e.exits))
      if not ok then note("exits line", err) end
    end
    MAP._lastMoveDir = nil
  end

  local function denizens(list)
    local here = {}
    for id, name in pairs(list) do here[tostring(id)] = name end
    ataxia.denizensHere = here
    for _, name in pairs(here) do
      if not table.contains(ataxiaBasher.targetList[""], name) then table.insert(ataxiaBasher.targetList[""], name) end
    end
    ataxiaTemp.denizensRoom = gmcp.Room.Info.num
    ataxiaTemp.denizensRoomAt = clock
    raiseEvent("targets updated")
  end

  -- The room's list as the game sends it (gmcp Char.Items.List, Add, Remove of "room"), through the real handler
  -- (update_stuff/003): `items = { op = "List", list = { { id, name, attrib }, ... } }`, `{ op = "Add", id, name, attrib }`. On a
  -- move the List comes BEFORE its Room.Info: place it there, and the real claim gives it to the new room.
  local function items(e)
    local function item(i) return { id = tostring(i[1]), name = i[2], attrib = i[3] or "m" } end
    gmcp.Char.Items = gmcp.Char.Items or {}
    if e.op == "List" then
      local list = {}
      for _, i in ipairs(e.list or {}) do list[#list + 1] = item(i) end
      gmcp.Char.Items.List = { location = "room", items = list }
    else
      gmcp.Char.Items.List = gmcp.Char.Items.List or { location = "room", items = {} }
      gmcp.Char.Items[e.op] = { location = "room", item = item(e) }
    end
    local ev = "gmcp.Char.Items." .. e.op
    local ok, err = pcall(ataxia_RoomContents_Update, ev)
    if not ok then note("items", err) end
    raiseEvent(ev)
  end

  local function setTarget(t)
    if t == false then target, found_target = nil, false; return end
    target = tonumber(t.id) or t.id
    found_target = true
    if t.hp then
      gmcp.IRE.Target.Info = { id = tostring(t.id), hpperc = tostring(t.hp) .. "%" }
      ataxiaTemp.denizenState = ataxiaTemp.denizenState or {}
      local st = ataxiaTemp.denizenState[target] or { affs = {} }
      st.hpp, st.name = t.hp, t.name or st.name
      ataxiaTemp.denizenState[target] = st
      raiseEvent("gmcp.IRE.Target.Info")
    end
  end

  -- A trigger: the function a src_new/triggers script calls for that line, by its dotted name
  -- ("swarm.onTumbleStart" = ataxia.mnemosyne.swarm.onTumbleStart). Data, not code: the scenario
  -- names the function and its arguments, so a scenario file holds no logic of its own.
  local function trigger(spec)
    local name = spec[1]
    local fn
    if name:find("^swarm%.") then fn = S[name:sub(7)]
    elseif name:find("^explore%.") then fn = M[name:sub(9)]
    elseif name:find("^map%.") then fn = MAP[name:sub(5)]
    else fn = _G[name] end
    if type(fn) ~= "function" then note("trigger", "no function " .. name); return end
    local ok, err = pcall(fn, unpack(spec, 2))
    if not ok then note("trigger " .. name, err) end
  end

  -- A game line through the real triggers that match it (H.TRIGGERS), in their order.
  local compiled = {}
  for _, t in ipairs(H.TRIGGERS) do compiled[#compiled + 1] = { fn = (triggerBody(t.file)), lua = t.lua, file = t.file } end
  ataxia_boxEcho = function(t) say("[box] " .. tostring(t)) end
  local function gameLine(text)
    local hitAny = false
    for _, t in ipairs(compiled) do
      for _, pat in ipairs(t.lua) do
        local caps = { text:match(pat) }
        if caps[1] ~= nil then
          hitAny = true
          matches = { text, unpack(caps) }
          line = text
          local ok, err = pcall(t.fn)
          if not ok then note("trigger " .. t.file, err) end
          break
        end
      end
    end
    -- A line no replayed trigger matches is kept, not an error: a fix that adds a trigger for it adds the trigger to
    -- H.TRIGGERS, and the same scenario then feeds it.
    if not hitAny then rec.unmatched = rec.unmatched or {}; rec.unmatched[#rec.unmatched + 1] = H.stamp(clock) .. " " .. text end
  end

  local ctx = { S = S, M = M, MAP = MAP, rec = rec, now = now, H = H }
  -- The prompt LINE (ataxia/010 ataxia_promptRun, after the packet's line triggers): the basher block feeds the target's
  -- health into the denizen state and dispatches a round (genrunning/004 ataxiaBasher_patterns). search_targets is not
  -- run: the target is the timeline's (`target`), the one the live code picked.
  mmp.speedWalkCounter = 0
  local function promptLine()
    if not (ataxiaBasher and ataxiaBasher.enabled) then return end
    local info = gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
    if type(target) == "number" and ataxiaBasher_dsSetHp and info and info.hpperc and tonumber(info.id) == target then
      pcall(ataxiaBasher_dsSetHp, target, (tostring(info.hpperc):gsub("%%", "")))
    end
    -- With the room's own list (`items`) the prompt knows if the log's target stands here, as search_targets does.
    if gmcp.Char.Items and type(target) == "number" then
      found_target = ataxia.denizensHere[target] ~= nil or ataxia.denizensHere[tostring(target)] ~= nil
    end
    if ataxiaBasher_patterns then
      local ok, err = pcall(ataxiaBasher_patterns)
      if not ok then note("prompt round", err) end
    end
  end

  local function apply(e)
    rec.events = rec.events + 1
    if e.items then
      items(e.items)
      if type(target) == "number" then found_target = ataxia.denizensHere[target] ~= nil or ataxia.denizensHere[tostring(target)] ~= nil end
    end
    if e.room then arrive(e) end
    if e.den then denizens(e.den) end
    if e.target ~= nil then setTarget(e.target) end
    if e.aff then for k, v in pairs(e.aff) do ataxia.afflictions[k] = v or nil end end
    if e.def then for k, v in pairs(e.def) do ataxia.defences[k] = v or nil end end
    -- Our tracker's own word (004_Aff_gains_losses, not loaded): `curing predict recklessness` went out, so health is hidden from here.
    if e.predict == "recklessness" then ataxiaTemp.recklessPredictedAt = clock end
    if e.explore ~= nil then M.explore.on = e.explore end
    if e.basher then for k, v in pairs(e.basher) do ataxiaBasher[k] = v end end
    if e.hit then gameLine("Health lost: " .. tostring(e.hit[1]) .. " (" .. tostring(e.hit[2]) .. ").") end
    if e.line then gameLine(e.line) end
    if e.trig then trigger(e.trig) end
    -- THE TICK RAN HERE: a decision row of the live log that only the explorer's tick makes (the recovery's "land and
    -- resume", a re-entry) proves a tick at that time. The tick's clock is a timer chain whose phase the log does not
    -- carry, so a scenario may put the tick where the live one was: the pending tick timer is dropped and the real
    -- tick (008 M._exploreTick, which hands the recovery to 009 S.onTick) runs now. Recorded as a pin.
    -- A `walk` proves one too (only the tick says "room clear -> moving"): when ours has not taken that step yet, it runs now.
    local walkTick = e.walk and init.walk == "log" and M.explore.on and not M.explore.moving
    if e.tick or walkTick then
      rec.pins[#rec.pins + 1] = H.stamp(clock) .. " tick: " .. tostring(e.why or (walkTick and "the log's step " .. e.walk) or "the live log shows a tick here")
      if M._explTickT then killTimer(M._explTickT); M._explTickT = nil end
      local ok, err = pcall(M._exploreTick)
      if not ok then note("tick", err) end
      -- The tick that waits (for its own glance) does not step, and the log's room comes all the same: the move is armed as the live one was,
      -- or the replay does not know how it came in and refuses every way back.
      if walkTick and not M.explore.moving and M._tacticalArm then
        rec.pins[#rec.pins + 1] = H.stamp(clock) .. " step armed: the log went " .. e.walk .. ", our tick waited"
        M._tacticalArm(longDir(e.walk))
      end
    end
    if e.vit then setVitals(e.vit) end
    if e.pin then
      rec.pins[#rec.pins + 1] = H.stamp(clock) .. " " .. tostring(e.why or "a pin with no reason")
      local ok, err = pcall(e.pin, ctx)
      if not ok then note("pin", err) end
    end
    -- GMCP Char.Vitals: its handlers (the basher's dispatch, then the swarm's S.onVitals), at the packet's start.
    if e.vit then raiseEvent("gmcp.Char.Vitals") end
    -- The prompt line, at the packet's end.
    if e.prompt then promptLine() end
  end

  -- The properties with a time are judged DURING the replay, right after the last event at or before
  -- that time (and its timers), with the live state; the others after the last event.
  local timed = {}
  for i, p in ipairs(scn.properties or {}) do
    if p.at then timed[#timed + 1] = { t = BASE + H.secs(p.at), p = p, i = i } end
  end
  table.sort(timed, function(a, b) return a.t < b.t or (a.t == b.t and a.i < b.i) end)
  -- A check returns: pass, its REASON (one short sentence: why it passed or failed), and optionally a CONTEXT (rows and
  -- sends around it, for a reader). known_open.lua matches its phrase against the reason only: a context dumps log rows,
  -- and a phrase found in an old row would keep a property "reproducing" after it starts failing for a new reason.
  local function judge(p)
    local ok, pass, reason, context = pcall(p.check, rec, ctx)
    local c = { name = p.name, t = clock }
    if not ok then
      c.pass, c.reason = false, "the check raised: " .. tostring(pass)
    else
      c.pass, c.reason, c.context = pass and true or false, tostring(reason), context and tostring(context) or nil
    end
    c.detail = c.reason .. (c.context and (" | " .. c.context) or "")
    rec.checks[#rec.checks + 1] = c
  end

  local events = {}
  for i, e in ipairs(scn.timeline) do events[#events + 1] = { t = BASE + H.secs(e.at), e = e, i = i } end
  table.sort(events, function(a, b) return a.t < b.t or (a.t == b.t and a.i < b.i) end)
  local ti = 1
  for _, ev in ipairs(events) do
    while timed[ti] and timed[ti].t < ev.t do
      advance(timed[ti].t)
      judge(timed[ti].p)
      ti = ti + 1
    end
    advance(ev.t)
    apply(ev.e)
  end
  local last = (events[#events] and events[#events].t) or clock
  local tail = scn.stop and (BASE + H.secs(scn.stop)) or last
  while timed[ti] do
    advance(timed[ti].t)
    judge(timed[ti].p)
    ti = ti + 1
  end
  advance(tail)
  for _, p in ipairs(scn.properties or {}) do
    if not p.at then judge(p) end
  end
end

-- ---------------------------------------------------------------------------
-- Readers for properties
-- ---------------------------------------------------------------------------
-- The sends in [from, to] (stamps or epochs).
function H.between(rec, from, to)
  local a = type(from) == "string" and (BASE + H.secs(from)) or from or -math.huge
  local b = type(to) == "string" and (BASE + H.secs(to)) or to or math.huge
  local out = {}
  for _, s in ipairs(rec.sends) do if s.t >= a and s.t <= b then out[#out + 1] = s end end
  return out
end
-- The moves (the lvmove alias bodies: "stand/tumble n") queued in [from, to].
function H.moves(rec, from, to)
  local out = {}
  for _, s in ipairs(H.between(rec, from, to)) do
    if s.cmd:find("^setalias lvmove ") then out[#out + 1] = { t = s.t, body = s.cmd:sub(17) } end
  end
  return out
end
-- The decision rows in [from, to] whose system is `sys` (nil: any) and whose text holds `part`.
function H.rows(rec, from, to, sys, part)
  local a = type(from) == "string" and (BASE + H.secs(from)) or from or -math.huge
  local b = type(to) == "string" and (BASE + H.secs(to)) or to or math.huge
  local out = {}
  for _, r in ipairs(rec.rows) do
    if r.t >= a and r.t <= b and (sys == nil or r.sys == sys)
       and (part == nil or (r.act .. ": " .. r.why):find(part, 1, true)) then out[#out + 1] = r end
  end
  return out
end
-- Every send in [from, to], made while we stood in `room`, that would MOVE us through the door `dir` (short or long), in
-- any form: a plain step ("se", "southeast"), a verb ("tumble se", "leap se", "backflip se", "walk se"), a queued line
-- ("queue addclear free stand;tumble se") or the move alias ("setalias lvmove stand/tumble se"). A look ("glance se"),
-- a wall ("conjure lightwall se", "point bracers se") and an attack are no move.
local MOVE_VERBS = { [""] = true, tumble = true, leap = true, backflip = true, walk = true, go = true, run = true,
                     mountjump = true, somersault = true, jump = true }
function H.movesThrough(rec, from, to, room, dir)
  local long, short = longDir(dir), nil
  for s, l in pairs(LONG) do if l == long then short = s end end
  local out = {}
  for _, x in ipairs(H.between(rec, from, to)) do
    if room == nil or x.room == room then
      local body = x.cmd:gsub("^%s*setalias%s+%S+%s+", ""):gsub("^%s*queue%s+%a+%s+%a+%s+", "")
      for piece in body:gmatch("[^;/]+") do
        local verb, d = piece:match("^%s*(%a*)%s+(%a+)%s*$")
        if not verb then verb, d = "", piece:match("^%s*(%a+)%s*$") end
        if d and MOVE_VERBS[verb:lower()] and (d:lower() == long or d:lower() == short) then
          out[#out + 1] = { t = x.t, cmd = x.cmd }
          break
        end
      end
    end
  end
  return out
end

-- The verdict on a property listed in known_open.lua with `phrase`: "reproduces" (it fails and its REASON holds the
-- phrase), "fixed" (it passes), "other" (it fails for another reason), or "unjudged".
function H.openVerdict(check, phrase)
  if not check then return "unjudged" end
  if check.pass then return "fixed" end
  if tostring(check.reason or ""):find(phrase, 1, true) then return "reproduces" end
  return "other"
end

-- The echoes in [from, to] that hold `part`.
function H.echoes(rec, from, to, part)
  local a = type(from) == "string" and (BASE + H.secs(from)) or from or -math.huge
  local b = type(to) == "string" and (BASE + H.secs(to)) or to or math.huge
  local out = {}
  for _, e in ipairs(rec.echoes) do
    if e.t >= a and e.t <= b and (part == nil or e.text:find(part, 1, true)) then out[#out + 1] = e end
  end
  return out
end
function H.describe(list, field)
  local parts = {}
  for _, x in ipairs(list) do parts[#parts + 1] = H.stamp(x.t) .. " " .. tostring(x[field or "body"] or x.cmd or x.why) end
  return #parts > 0 and table.concat(parts, "; ") or "none"
end

-- A readable account of one run: every send, row and error (for a failing replay).
function H.dump(rec)
  local lines = {}
  for _, s in ipairs(rec.sends) do lines[#lines + 1] = { s.t, "SEND " .. s.cmd .. (s.move and (" <" .. s.move .. ">") or "") } end
  for _, r in ipairs(rec.rows) do lines[#lines + 1] = { r.t, "ROW  " .. r.sys .. " | " .. r.act .. ": " .. r.why } end
  for _, e in ipairs(rec.echoes) do lines[#lines + 1] = { e.t, "ECHO " .. e.text } end
  table.sort(lines, function(a, b) return a[1] < b[1] end)
  local out = {}
  for _, l in ipairs(lines) do out[#out + 1] = H.stamp(l[1]) .. " " .. l[2] end
  for _, e in ipairs(rec.errors) do out[#out + 1] = "ERROR " .. e end
  for _, p in ipairs(rec.pins) do out[#out + 1] = "PIN " .. p end
  return table.concat(out, "\n")
end

H.BASE = BASE
H.WALK_BEFORE = 1.0   -- s: a walk the live explorer took this long ago is still the step (the tick can come late)
H.WALK_AHEAD = 1.5    -- s: and one it takes this soon (our tick can come early: its timer phase is not in the log)
return H
