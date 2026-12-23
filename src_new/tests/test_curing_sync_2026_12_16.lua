--- test_curing_sync_2026_12_16.lua -- one table for every curing set (ataxia/010_Curing_Sync.lua)
--
-- The maintainer, 2026-12-16: "We will need a way for you or the system to automatically update all of the curing
-- sets." A fake server holds one priority table per set and answers `curingset switch`, `curingset list`,
-- `curing priority list` and `curing priority a 1 b 2` with the game's own lines (kb/raw/live: the list of
-- 2026-10-10, the stacked name `burning(5)` of 2026-12-15, the spam line of trigger 787). The REAL triggers 716, 717,
-- 718, 719 and 787 run on those lines through their real patterns; the real 001, 002, 008, 009 and 010 do the work.
-- Replies wait in a queue until the bench pumps them. Every global this file changes is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local ioExists = io.exists
local RECORD = (os.getenv("TEMP") or os.getenv("TMP") or ".") .. "/levi_curing_sync_test_" .. os.time() .. ".tsv"

local LEVI = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local T716, T717, T718, T719, T787 = TRIG .. "716_Curing_Priority_List.lua", TRIG .. "717_Get_Line_of_Affs.lua",
  TRIG .. "718_Save_Priorities.lua", TRIG .. "719_Affliction_Set.lua", TRIG .. "787_Curing_Priority_Spam.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/211_Curing_Sync.lua"
local LOGIN = "src_new/scripts/levi_ataxia/levi/ataxia/login/001_Login_Function.lua"

local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local BODY = {}
local function body(p)
  BODY[p] = BODY[p] or assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), p))
  return BODY[p]
end

local CAPTURES = {
  [T716] = "^(Your affliction curing priorities for the priority set (%S+):)",
  [T717] = "^((%d+):%s+(.+))$",
  [T718] = "^(.+)$",
  [T719] = "^(You have set the '(.+)' affliction to the (%d+) priority.)$",
  [T787] = "^(.+)$",
}

-- ---------------------------------------------------------------------------
-- The bench
-- ---------------------------------------------------------------------------
local game, printed, clock, timers, temps, chain, nextId, echoes, rows, deleted
local events -- what went to the game and each save, in order: { what =, visiting =, set = the server's set at that moment }

local function advance(dt)
  clock = clock + dt
  local due = {}
  for id, t in pairs(timers) do
    if t.at <= clock then due[#due + 1] = { id = id, t = t } end
  end
  table.sort(due, function(a, b)
    if a.t.at ~= b.t.at then return a.t.at < b.t.at end
    return a.id < b.id
  end)
  for _, d in ipairs(due) do
    if timers[d.id] then
      timers[d.id] = nil
      if type(d.t.fn) == "string" then assert((loadstring or load)(d.t.fn))() else d.t.fn() end
    end
  end
end

local function fire(path, text)
  if not TL.anyMatches(TL.patterns(path), text) then return false end
  matches = { text:match(CAPTURES[path]) }
  body(path)()
  return true
end

local function deliver(text)
  deleted = false
  line = text
  local chainWasOpen = chain > 0
  if chainWasOpen then chain = chain - 1 end
  if fire(T716, text) then chain = 99 end
  if chainWasOpen then
    fire(T717, text)
    fire(T718, text)
  end
  fire(T719, text)
  fire(T787, text)
  local i = 1
  while temps[i] do
    local t = temps[i]
    if not t.dead and text:match(t.lua) then
      matches = { text, text }
      t.fn()
    end
    i = i + 1
  end
  if not deleted then printed[#printed + 1] = text end
end

local function pump()
  while #game.queue > 0 do deliver(table.remove(game.queue, 1)) end
end

-- Time passes in steps of 0.1 s, and every reply arrives within the step.
local function wait(seconds)
  pump()
  for _ = 1, math.floor(seconds * 10 + 0.5) do
    advance(0.1)
    pump()
  end
end

local function displayName(aff) return (aff:gsub("^(%a+)(%d+)$", "%1(%2)")) end

local function listLines(setName)
  local byValue = {}
  for aff, v in pairs(game.sets[setName] or {}) do
    byValue[v] = byValue[v] or {}
    table.insert(byValue[v], displayName(aff))
  end
  local out = { "Your affliction curing priorities for the priority set " .. setName .. ":" }
  for n = 1, 26 do
    if byValue[n] then
      table.sort(byValue[n])
      out[#out + 1] = n .. ":" .. (n < 10 and "  " or " ") .. table.concat(byValue[n], ", ")
    else
      out[#out + 1] = n .. ":"
    end
  end
  out[#out + 1] = "Affs with priority 26 are ignored."
  return out
end

local function queueLine(text) game.queue[#game.queue + 1] = text end

local function serverRun(cmd)
  game.commands[#game.commands + 1] = cmd
  events[#events + 1] = { what = cmd, set = game.current }
  local to = cmd:match("^curingset switch (%S+)$")
  if to then
    if game.sets[to] then
      game.current = to
      queueLine("You will now cure using the " .. to .. " set.")
    else
      queueLine("You have no curing set by that name.")
    end
  elseif cmd == "curingset list" then
    if game.noCsList then return end
    local names = {}
    for name in pairs(game.sets) do names[#names + 1] = name end
    table.sort(names)
    queueLine("Your current curing sets")
    queueLine(string.rep("-", 80))
    for _, name in ipairs(names) do queueLine(name .. (name == game.current and " (current)" or "")) end
    queueLine("You are using a total of " .. #names .. " of your allowed 22 curing sets.")
  elseif cmd == "curing priority list" then
    if game.noList and game.noList[game.current] then return end
    for _, l in ipairs(listLines(game.current)) do queueLine(l) end
  elseif cmd:match("^curing priority defence") then
    game.defence = (game.defence or 0) + 1
  else
    local rest = cmd:match("^curing priority (.+)$")
    if not rest then return end
    game.writes[#game.writes + 1] = { set = game.current, cmd = cmd }
    if game.spam then
      queueLine("You have exceeded the spam threshold for curing priority. Please see Announce #5450 for details.")
      return
    end
    for aff, n in rest:gmatch("(%a+%d*) (%d+)") do
      if game.unknownNames and game.unknownNames[aff] then
        queueLine("There is no such affliction.")
      elseif game.ignore and game.ignore[aff] then
        -- the write never landed: no change, no line
      else
        game.sets[game.current][aff] = tonumber(n)
        if not (game.silent or (game.dropLines and game.dropLines[aff])) then
          queueLine("You have set the '" .. displayName(aff) .. "' affliction to the " .. n .. " priority.")
        end
      end
    end
  end
end

local function copy(t)
  local out = {}
  for k, v in pairs(t or {}) do out[k] = v end
  return out
end

local function fresh(opts)
  opts = opts or {}
  mock.reset()
  game = { sets = opts.sets or {}, current = opts.current or "normal", queue = {}, commands = {}, writes = {} }
  printed, temps, timers, echoes, rows, events = {}, {}, {}, {}, {}, {}
  clock, chain, nextId, deleted = 1000, 0, 0, false

  send = function(cmd)
    if game.linkDown then return end
    for piece in cmd:gmatch("[^;]+") do serverRun(piece) end
  end
  getEpoch = function() return clock end
  getMudletHomeDir = function() return "/home" end
  io.exists = function() return false end
  deleteLine = function() deleted = true end
  setTriggerStayOpen = function(name, n) if name == "Curing Priority List" then chain = n end end
  tempTimer = function(delay, fn)
    nextId = nextId + 1
    timers[nextId] = { at = clock + delay, fn = fn }
    return nextId
  end
  killTimer = function(id) timers[id] = nil end
  local LUA = {
    ["^(.*)$"] = "^(.*)$",
    ["^You are using a total of \\d+ of your allowed \\d+ curing sets\\.$"] = "^You are using a total of %d+ of your allowed %d+ curing sets%.$",
    ["^There is no such affliction\\.$"] = "^There is no such affliction%.$",
  }
  tempRegexTrigger = function(pat, fn)
    assert(LUA[pat], "an unexpected temp pattern: " .. tostring(pat))
    nextId = nextId + 1
    temps[#temps + 1] = { id = nextId, fn = fn, lua = LUA[pat] }
    return nextId
  end
  killTrigger = function(id) for _, t in ipairs(temps) do if t.id == id then t.dead = true end end end
  local handlers = {}
  registerAnonymousEventHandler = function(event, fn) handlers[event] = fn; return #temps + 1000 end
  killAnonymousEventHandler = function() end
  cecho, echo = function(t) echoes[#echoes + 1] = tostring(t) end, function() end
  leviEcho = function(_, t) echoes[#echoes + 1] = tostring(t) end
  ataxiaEcho = function(t) echoes[#echoes + 1] = tostring(t) end
  ataxia_decision = function(system, action, why) rows[#rows + 1] = { system = system, action = action, why = why } end
  ataxia_saveSettings = function()
    local v = ataxia.settings.curingSync.visiting
    events[#events + 1] = { what = "SAVE", visiting = v and v.set, set = game.current, hash = copy(ataxia.settings.curingSync.hash), at = clock }
  end
  ataxia_reapplyDefencePriorities = function() game.reapplied = (game.reapplied or 0) + 1; return 0 end
  gmcp = opts.gmcp

  ataxia = { settings = { bashcuring = opts.bash or { installed = false } }, afflictions = {}, curingprio = {} }
  ataxiaTemp = {}
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  ataxiaDanger = nil
  ataxia_permanentAff = function(aff) return opts.permanent and opts.permanent[aff] or nil end
  classDetect = { state = { currentCuringset = "normal", hits = {} },
    curingsetMap = { Infernal = "infernal", Serpent = "serpent", Blademaster = "blademaster" },
    validCuringsets = opts.allowed }
  ataxiaPrioSets, ataxiaPrioSetsHandler, ataxiaPrioLinkHandler, ataxiaPrioGen = nil, nil, nil, nil
  ataxiaCuringSync = nil
  prioWaitfor, prioWaitrestore = nil, nil

  dofile(LEVI .. "001_Default_Curing_Prios.lua")
  dofile(LEVI .. "002_Prio_Management.lua")
  dofile(LEVI .. "008_Bash_Curing_Profile.lua")
  dofile(LEVI .. "009_Curingset_State.lua")
  dofile(LEVI .. "010_Curing_Sync.lua")
  dofile(LEVI .. "011_Curing_Class_Rows.lua")
  ataxiaCuringSync.recordPath = function() return RECORD end
  os.remove(RECORD)
  game.handlers = handlers
end

-- The player has not touched any set: BASE (what we last wrote) is what the server holds now. A changed table is
-- then a release change, and the three-way merge writes it.
local function untouched()
  local s = ataxia_curingSyncSettings()
  for set, t in pairs(game.sets) do s.base[set] = copy(t) end
end

-- A server table equal to what the package wants for `normal`, and one for the bash set.
local function defaults() return copy(ataxia_defaultCuringPrios()) end
local function bashTable()
  local t = defaults()
  for aff, v in pairs(ataxia_bashCuringPrios()) do t[aff] = v end
  return t
end

local function writesTo(set)
  local out = {}
  for _, w in ipairs(game.writes) do if w.set == set then out[#out + 1] = w.cmd end end
  return out
end

local function pairsWritten(set)
  local out = {}
  for _, cmd in ipairs(writesTo(set)) do
    for aff, n in cmd:gmatch("(%a+%d*) (%d+)") do out[aff] = tonumber(n) end
  end
  return out
end

local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end; return n end

local function switchedTo(set)
  for _, c in ipairs(game.commands) do if c == "curingset switch " .. set then return true end end
  return false
end

local function said(fragment)
  for _, e in ipairs(echoes) do if e:find(fragment, 1, true) then return true end end
  return false
end

local function hash(set) return ataxia.settings.curingSync and ataxia.settings.curingSync.hash[set] end

local INSTALLED = { installed = true, setname = "bash", clonedFrom = "normal", restoreTo = "normal", active = false }

local ok, err = pcall(function()
describe("the desired table", function()
  it("normal is the default table, every row with its source; no bash set before an install", function()
    fresh()
    local d = ataxia_curingDesired()
    expect(d.normal.rows.paralysis.value).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(d.normal.rows.paralysis.source).toBe("default (001)")
    expect(d.bash).toBeNil()
    expect(d.normal.problem).toBeNil()
  end)

  it("the bash set is the default plus the bash table when it was cloned from normal", function()
    fresh({ bash = copy(INSTALLED) })
    local d = ataxia_curingDesired()
    expect(d.bash.rows.paralysis.value).toBe(ataxia_bashCuringPrios().paralysis)
    expect(d.bash.rows.paralysis.source).toBe("bash table (008)")
    expect(d.bash.rows.aeon.source).toBe("default (001), cloned")
  end)

  it("cloned from a class set, the bash set holds only the bash table: the default is never written into it", function()
    local b = copy(INSTALLED); b.clonedFrom = "infernal"
    fresh({ bash = b })
    local d = ataxia_curingDesired()
    expect(d.bash.rows.aeon).toBeNil()
    expect(count(d.bash.rows)).toBe(count(ataxia_bashCuringPrios()))
  end)

  it("no class set is in the table without a class layer, and a layer that gives the default is refused", function()
    fresh({ allowed = { infernal = true } })
    ataxiaCuringSync.classLayers = {}
    local d = ataxia_curingDesired()
    expect(d.infernal).toBeNil()
    ataxiaCuringSync.classLayers = { { name = "threat row: Infernal", rows = function(set)
      if set == "infernal" then return { impatience = 20 } end end } }
    d = ataxia_curingDesired()
    expect(d.infernal.rows.impatience.value).toBe(20)
    expect(d.infernal.problem).toBeNil()
    expect(d.serpent).toBeNil()
    ataxiaCuringSync.classLayers = { { name = "default (001)", rows = function() return { impatience = 4 } end } }
    d = ataxia_curingDesired()
    expect(d.infernal.problem ~= nil).toBeTrue()
    -- A mapped set that is not on the allowed list never enters the table (the audit of 2026-12-16).
    ataxiaCuringSync.classLayers = { { name = "threat row", rows = function() return { impatience = 20 } end } }
    d = ataxia_curingDesired()
    expect(d.blademaster).toBeNil()
    ataxiaCuringSync.classLayers = {}
  end)

  it("the hash ignores order and changes with any value", function()
    fresh()
    local a = ataxia_curingSyncHash({ x = { value = 1 }, y = { value = 2 } })
    expect(a).toBe(ataxia_curingSyncHash({ y = { value = 2 }, x = { value = 1 } }))
    expect(a == ataxia_curingSyncHash({ x = { value = 1 }, y = { value = 3 } })).toBeFalse()
  end)

  it("a stack level with no row of its own follows its family's base (an old level row on the server)", function()
    fresh()
    local rows = ataxia_curingDesired().normal.rows
    local server = defaults()
    server.horror2 = 10
    local m = ataxia_curingSyncMerge(rows, server, copy(server))
    expect(#m.write).toBe(1)
    expect(m.write[1].aff).toBe("horror2")
    expect(m.write[1].want).toBe(rows.horror.value)
  end)
end)

describe("a sync writes only the differences, and only on the game's lines", function()
  it("three changed names and an old level row: one write of four pairs, confirmed, then the hash", function()
    local server = nil
    fresh({ sets = { normal = {} } })
    server = defaults()
    server.paralysis, server.asthma, server.aeon, server.horror2 = 9, 2, 5, 10
    game.sets.normal = server
    untouched()
    local okRun = ataxia_curingSync({ why = "test" })
    expect(okRun).toBeTrue()
    wait(6)
    local w = pairsWritten("normal")
    expect(count(w)).toBe(4)
    expect(w.paralysis).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(w.horror2).toBe(ataxia_defaultCuringPrios().horror)
    expect(#writesTo("normal")).toBe(1)
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
    expect(switchedTo("normal")).toBeFalse() -- it was already there: no switch
    -- Every write is a decision row of the system `curing`.
    local writeRows = 0
    for _, r in ipairs(rows) do if r.system == "curing" and r.action == "sync write" then writeRows = writeRows + 1 end end
    expect(writeRows).toBe(1)
    expect(said("SYNC DONE")).toBeTrue()
  end)

  it("a set equal to the table is read and stored with no write", function()
    fresh({ sets = { normal = {} } })
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(6)
    expect(#game.writes).toBe(0)
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
  end)

  it("the bash set: switch, read, write the delta, come back to normal, read it", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults() -- an install from before the bash table changed: every delta row is missing
    untouched()
    ataxia_curingSync({})
    wait(15)
    local differ, def = 0, defaults()
    for aff, v in pairs(ataxia_bashCuringPrios()) do if def[aff] ~= v then differ = differ + 1 end end
    expect(differ > 0).toBeTrue()
    expect(count(pairsWritten("bash"))).toBe(differ)
    for aff, v in pairs(ataxia_bashCuringPrios()) do expect(game.sets.bash[aff]).toBe(v) end
    expect(#writesTo("normal")).toBe(0)
    expect(game.current).toBe("normal")
    expect(hash("bash")).toBe(ataxia_curingDesired().bash.hash)
    expect(ataxia.settings.curingSync.visiting).toBeNil()
    expect(ataxiaPrioSets.unknown).toBeNil()
    expect(game.reapplied).toBe(2) -- each switch ends with our defence list (AGENTS.md, v4.7.520)
  end)

  it("the hash waits for the game's line of the last pair", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis, server.aeon = 9, 9
    game.sets.normal = server
    game.silent = true -- the bench holds the lines back; this test gives them one by one
    untouched()
    ataxia_curingSync({})
    wait(1)
    expect(#game.writes).toBe(1)
    expect(hash("normal")).toBeNil()
    deliver("You have set the 'aeon' affliction to the " .. ataxia_defaultCuringPrios().aeon .. " priority.")
    expect(hash("normal")).toBeNil()
    deliver("You have set the 'paralysis' affliction to the 7 priority.") -- not the value we wrote
    expect(hash("normal")).toBeNil()
    deliver("You have set the 'paralysis' affliction to the " .. ataxia_defaultCuringPrios().paralysis .. " priority.")
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
  end)
end)

describe("dry", function()
  it("reads and lists the differences, writes nothing and stores nothing", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    game.sets.bash = bashTable() -- already equal: a dry run stores no hash for it either
    ataxia_curingSyncCommand("dry")
    wait(15)
    expect(#game.writes).toBe(0)
    expect(hash("normal")).toBeNil()
    expect(hash("bash")).toBeNil()
    expect(said("SYNC DRY NORMAL")).toBeTrue()
    expect(game.current).toBe("normal")
  end)
end)

describe("a refusal stops the set, and says why", function()
  it("the spam threshold: no hash, the run goes back, the next automatic run waits", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.spam = true
    untouched()
    ataxia_curingSync({})
    wait(15)
    expect(hash("bash")).toBeNil()
    expect(said("REFUSED")).toBeTrue()
    expect(ataxiaTemp.curingSync.results.bash.why).toContain("spam threshold")
    expect(#writesTo("bash")).toBe(1) -- no second try into a refusal
    expect(game.current).toBe("normal")
    expect(ataxiaTemp.curingSync.notBefore > clock).toBeTrue()
    local okAuto = ataxia_curingSyncAuto("test")
    expect(okAuto).toBeFalse()
  end)

  it("'There is no such affliction.' stops that set", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9; server.aeon = 9
    game.sets.normal = server
    game.unknownNames = { aeon = true }
    untouched()
    ataxia_curingSync({})
    wait(10)
    expect(hash("normal")).toBeNil()
    expect(said("There is no such affliction")).toBeTrue()
  end)

  it("silence is not success: no line, one more try, then a stop with the names", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    game.silent = true
    untouched()
    ataxia_curingSync({})
    wait(15)
    expect(#writesTo("normal")).toBe(2)
    expect(hash("normal")).toBeNil()
    expect(ataxiaTemp.curingSync.results.normal.what).toBe("stop")
    expect(ataxiaTemp.curingSync.results.normal.why).toContain("paralysis")
  end)

  it("a set the game does not have is skipped, never created", function()
    fresh({ sets = { normal = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(10)
    expect(switchedTo("bash")).toBeFalse()
    expect(ataxiaTemp.curingSync.results.bash.what).toBe("skip")
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
  end)
end)

describe("never a set outside the table, never a live swap", function()
  it("a hand-made set and the class sets are never visited", function()
    fresh({ sets = { normal = {}, wundersys = { paralysis = 1 }, infernal = { impatience = 20 } } })
    game.sets.normal = defaults()
    ataxia_curingSync({ force = true })
    wait(10)
    expect(switchedTo("wundersys")).toBeFalse()
    expect(switchedTo("infernal")).toBeFalse()
    expect(game.sets.infernal.impatience).toBe(20)
  end)

  it("a name a live swap holds is not written, and the set is not stored", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 1; server.aeon = 9
    game.sets.normal = server
    ataxiaPrioSets.live.normal = { paralysis = true }
    untouched()
    ataxia_curingSync({})
    wait(10)
    local w = pairsWritten("normal")
    expect(w.paralysis).toBeNil()
    expect(w.aeon).toBe(ataxia_defaultCuringPrios().aeon)
    expect(hash("normal")).toBeNil()
  end)
end)

-- 2026-12-18 08:16:51 and 2026-12-20 07:31:50: "SYNC WAIT ... waiting: a fight: Blademaster attacks" with the login's own
-- target Penwize and nobody there. The real login function, the real class detect, a stored class for the name.
describe("the login's placeholder target is no fight", function()
  local ENGINE = "src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua"
  local LOGINTARGET = assert(read(LOGIN):match("\n(function ataxia_loginTarget%(%).-\nend)\r?\n"))
  local NAMES = { "target", "expandAlias", "ataxia_isMaintainer", "ataxiaNDB_getClass", "downloadFile", "ataxia_loginTarget",
    "raiseEvent", "ataxiaNDB", "ataxiaNDB_honoursClass", "yajl" }

  local function with(body)
    local saved = {}
    for _, n in ipairs(NAMES) do saved[n] = { _G[n] } end
    fresh({})
    classDetect = nil
    downloadFile, raiseEvent = function() end, function() end
    ataxiaNDB = { players = {} }
    ataxiaNDB_getClass = function() return "Blademaster" end
    dofile(ENGINE)
    ataxia_isMaintainer = function() return true end
    expandAlias = function(a) target = a:match("^t (%a+)$"); classDetect.onTargetChanged() end
    assert((loadstring or load)(LOGINTARGET))()
    local okB, errB = pcall(body)
    for _, n in ipairs(NAMES) do _G[n] = saved[n][1] end
    if not okB then error(errB, 0) end
  end

  it("the sync may run, and no set of his class is asked for", function()
    with(function()
      ataxia_loginTarget()
      expect(target).toBe("Penwize")
      expect(classDetect.state.attackerClass).toBeNil()
      expect(switchedTo("blademaster")).toBeFalse()
      expect(ataxia_curingSyncIdle()).toBeTrue()
      expect(ataxiaTemp.loginTargeting).toBeNil()
      -- The API answers late for the name: still no fight.
      classDetect.observeClass("Penwize", "Blademaster", "api")
      expect(classDetect.state.attackerClass).toBeNil()
      expect(ataxia_curingSyncIdle()).toBeTrue()
    end)
  end)

  it("a target set by hand with a stored class still holds the sync", function()
    with(function()
      ataxia_loginTarget()
      expandAlias("t Penwize")
      local okIdle, why = ataxia_curingSyncIdle()
      expect(okIdle).toBeFalse(); expect(why).toContain("Blademaster")
    end)
  end)

  -- The real `t` path (016): the name we hold, in our room, is "same", and "same" raises no "changed target".
  it("the player types the login's own target, who stands here: the placeholder ends at the first key", function()
    with(function()
      dofile("src_new/scripts/levi_ataxia/levi/ataxia/016_Targeting_Functions.lua")
      ataxia.settings.separator = ";"
      local events = 0
      raiseEvent = function(e) if e == "changed target" then events = events + 1; classDetect.onTargetChanged() end end
      ataxia_loginTarget()
      target, targetIshere = "Penwize", true
      expect(ataxiaTemp.placeholderTarget).toBe("penwize")
      matches = { "t penwize", "penwize" }
      expect(ataxia_typedTarget("Penwize")).toBe("same")
      switchTarget("Penwize", true)
      expect(events).toBe(0)
      expect(ataxiaTemp.placeholderTarget).toBeNil()
      expect(classDetect.state.attackerClass).toBe("Blademaster")
      -- The login's own key on a target we hold is still no fight.
      ataxiaTemp.placeholderTarget, classDetect.state.attackerClass = "penwize", nil
      ataxiaTemp.loginTargeting = true
      switchTarget("Penwize", true)
      ataxiaTemp.loginTargeting = nil
      expect(ataxiaTemp.placeholderTarget).toBe("penwize")
      expect(classDetect.state.attackerClass).toBeNil()
    end)
  end)

  it("an attacker from before the login target stays", function()
    with(function()
      classDetect.state.attackerClass, classDetect.state.attackerName = "Infernal", "Someone"
      ataxia_loginTarget()
      expect(classDetect.state.attackerClass).toBe("Infernal")
    end)
  end)
end)

describe("a fight, a wade or bashing defers it", function()
  it("an attacker: the automatic run waits, sends nothing, and runs when the fight is over", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    classDetect.state.attackerClass = "Infernal"
    untouched()
    local okAuto, why = ataxia_curingSyncAuto("login")
    expect(okAuto).toBeFalse()
    expect(why).toContain("Infernal")
    wait(5)
    expect(#game.commands).toBe(0)
    classDetect.state.attackerClass = nil
    wait(ataxiaCuringSync.IDLE_POLL + 8)
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
  end)

  it("the idle check names bashing, the wade and an affliction, and skips a boon's permanent one", function()
    fresh({ permanent = { stupidity = "a boon" } })
    ataxiaBasher.enabled = true
    local okIdle, why = ataxia_curingSyncIdle()
    expect(okIdle).toBeFalse(); expect(why).toBe("the basher runs")
    ataxiaBasher.enabled = false
    ataxiaBasher.inMnemosyne = true
    okIdle, why = ataxia_curingSyncIdle()
    expect(why).toBe("in a Mnemosyne wade")
    ataxiaBasher.inMnemosyne = false
    ataxia.afflictions.stupidity = true
    expect(ataxia_curingSyncIdle()).toBeTrue()
    ataxia.afflictions.asthma = true
    okIdle, why = ataxia_curingSyncIdle()
    expect(why).toBe("afflicted: asthma")
  end)

  -- ataxiaDanger.groupFight is a FUNCTION (misc_scripts/036 D.groupFight). Read as a value it is always true, so from
  -- v4.7.713 every automatic sync (and the nightly refresh, which asks the same check) waited on "a group fight"
  -- (live, 2026-12-17: 9 sets pending, "SYNC WAIT -- 9 curing set(s)").
  it("a group fight is the answer of ataxiaDanger.groupFight(), not the presence of the function", function()
    fresh({})
    local group = false
    ataxiaDanger = { groupFight = function() return group end }
    expect(ataxia_curingSyncIdle()).toBeTrue()
    group = true
    local okIdle, why = ataxia_curingSyncIdle()
    expect(okIdle).toBeFalse(); expect(why).toBe("a group fight")
    ataxiaDanger = nil
  end)

  -- Review of f994aa15e, MEDIUM 2: one attacker whose lines prove no class (trigger 032 "Someone Hit Us") sets no
  -- attackerClass and no combat timer, and groupFight needs two. The player-hit clock (deffing/008, stamped through
  -- 036 D.hit -> ataxia_pveAttacked) holds the sync for 60 s. The REAL bodies of both readers run here.
  it("one unclassed attacker 30 s ago holds the sync; 70 s ago it may run", function()
    fresh({})
    local function body(path, name)
      local src = assert(io.open(path)):read("*a")
      local fn = src:match("\n(function " .. name:gsub("%.", "%%.") .. "%(.-\nend)\n")
      assert(fn, "no " .. name .. " in " .. path)
      return assert((loadstring or load)(fn))
    end
    local savedRecent = ataxia_playerHitRecent
    body("src_new/scripts/levi_ataxia/levi/ataxia/deffing/008_PvE_Defences.lua", "ataxia_playerHitRecent")()
    body("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua", "classDetect.attackerRecent")()
    ataxiaTemp.playerHitAt = clock - 30
    local okIdle, why = ataxia_curingSyncIdle()
    expect(okIdle).toBeFalse()
    expect(why).toBe("a player hit us in the last 60 s")
    ataxiaTemp.playerHitAt = clock - 70
    expect(ataxia_curingSyncIdle()).toBeTrue()
    ataxia_playerHitRecent = savedRecent
  end)

  it("a fight that starts during the writes on the bash set: it goes back to normal and stores no hash", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.silent = true -- the writes stay unconfirmed, so the run is still writing when the fight starts
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    expect(game.current).toBe("bash")
    ataxia.afflictions.paralysis = true
    wait(5)
    expect(game.current).toBe("normal")
    expect(hash("bash")).toBeNil()
    expect(ataxiaTemp.curingSync.fails).toBe(0) -- a fight is not a fault of the sync
    -- The fight is over: it looks again by itself and finishes.
    ataxia.afflictions.paralysis = nil
    game.silent = false
    wait(ataxiaCuringSync.IDLE_POLL + 15)
    expect(hash("bash")).toBe(ataxia_curingDesired().bash.hash)
    expect(game.current).toBe("normal")
  end)

  it("a class switch during the run stops it with no more sends", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.silent = true
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    local n = #game.commands
    ataxiaPrioGen = (ataxiaPrioGen or 0) + 1 -- what 002 ataxia_switchCuringsetSend and 008 ataxia_bashProfileOn do
    wait(10)
    expect(#game.commands).toBe(n)
    expect(ataxiaTemp.curingSync.run).toBeNil()
  end)
end)

describe("a disconnect, and the next login", function()
  it("stops at once, keeps where it was, and the next login finishes and goes back", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.silent = true
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    expect(game.current).toBe("bash")
    game.linkDown = true
    _G[game.handlers.sysDisconnectionEvent]() -- 010's own handler
    ataxia_prioLinkDown()                 -- 002's
    expect(ataxiaTemp.curingSync.run).toBeNil() -- at once, not at its next step
    wait(10)
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect(ataxia.settings.curingSync.visiting.set).toBe("bash")
    expect(hash("bash")).toBeNil()
    -- The login: the link is back, the server is still on bash.
    game.linkDown, game.silent = false, false
    ataxiaTemp.curingSync.notBefore = nil
    ataxia_prioLoginStart()
    local okAuto = ataxia_curingSyncAuto("login")
    expect(okAuto).toBeTrue()
    wait(15)
    expect(game.current).toBe("normal")
    expect(hash("bash")).toBe(ataxia_curingDesired().bash.hash)
    expect(ataxia.settings.curingSync.visiting).toBeNil()
    for aff, v in pairs(ataxia_bashCuringPrios()) do expect(game.sets.bash[aff]).toBe(v) end
  end)

  it("a changed table reaches the server at the next run with no migration", function()
    fresh({ sets = { normal = {} } })
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(6)
    local stored = hash("normal")
    expect(stored ~= nil).toBeTrue()
    expect(#game.writes).toBe(0)
    local real = ataxia_defaultCuringPrios
    ataxia_defaultCuringPrios = function() local t = real(); t.paralysis = 7; return t end
    expect(#ataxia_curingSyncPending()).toBe(1)
    ataxia_curingSyncAuto("login")
    wait(6)
    expect(game.sets.normal.paralysis).toBe(7)
    expect(count(pairsWritten("normal"))).toBe(1)
    ataxia_defaultCuringPrios = real
  end)
end)


-- A save froze the client for 1.34 s while the server cured with the visited set (OURS, 2026-12-21 13:58).
describe("no save between a visited set and the way back; one save after the end", function()
  local function twoSets()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal, game.sets.bash = defaults(), defaults()
    untouched()
  end
  local function indexOf(what, from)
    for i = from or 1, #events do if events[i].what == what then return i end end
  end
  local function savesFrom(i)
    local n, last = 0, nil
    for k = i, #events do if events[k].what == "SAVE" then n = n + 1; last = events[k] end end
    return n, last
  end

  it("a run to its end: the save with `visiting` before the switch out, none on the visited set, one after the end", function()
    twoSets()
    ataxia_curingSync({})
    wait(20)
    local out, home = indexOf("curingset switch bash"), indexOf("curingset switch normal")
    expect(events[out - 1].what).toBe("SAVE")
    expect(events[out - 1].visiting).toBe("bash")
    for i = out, home do expect(events[i].what ~= "SAVE").toBeTrue() end
    local n, last = savesFrom(home)
    expect(n).toBe(1)
    expect(last.visiting).toBeNil()
    expect(last.set).toBe("normal")
    expect(last.hash.bash).toBe(ataxia_curingDesired().bash.hash)
    expect(last.hash.normal).toBe(ataxia_curingDesired().normal.hash)
    expect(ataxiaTemp.curingSync.saveTimer).toBeNil()
  end)

  it("the last save comes after SYNC DONE", function()
    twoSets()
    ataxia_curingSync({})
    local doneAt
    for _ = 1, 200 do
      wait(0.1)
      if not doneAt and said("SYNC DONE") then doneAt = clock end
    end
    local _, last = savesFrom(indexOf("curingset switch normal"))
    expect(last.at > doneAt).toBeTrue()
  end)

  it("a run that another part stops: one save, with the hash of the set that was finished", function()
    twoSets()
    ataxia_curingSync({})
    for _ = 1, 100 do
      wait(0.1)
      if hash("normal") then break end
    end
    expect(hash("normal") ~= nil).toBeTrue()
    ataxiaPrioGen = (ataxiaPrioGen or 0) + 1
    wait(8)
    expect(said("SYNC STOPPED")).toBeTrue()
    local n, last = savesFrom(indexOf("curingset switch bash"))
    expect(n).toBe(1)
    expect(last.hash.normal).toBe(ataxia_curingDesired().normal.hash)
    expect(last.visiting).toBe("bash")
  end)

  -- A save stops the client, so a run that a fight or a hunt ends saves after it (review of 2026-12-21).
  it("a player attacks on the visited set and class detect takes the set: no save until the fight is over", function()
    twoSets()
    ataxia_curingSync({})
    for _ = 1, 100 do
      wait(0.1)
      if switchedTo("bash") then break end
    end
    expect(game.current).toBe("bash")
    classDetect.state.attackerClass = "Infernal"
    ataxiaPrioGen = (ataxiaPrioGen or 0) + 1
    local from = #events + 1
    wait(70)
    expect(said("SYNC STOPPED")).toBeTrue()
    expect((savesFrom(from))).toBe(0)
    classDetect.state.attackerClass = nil
    ataxia_curingSyncSettings().auto = false -- no new run: the waiting save alone
    wait(31)
    local n, last = savesFrom(from)
    expect(n).toBe(1)
    expect(last.hash.normal).toBe(ataxia_curingDesired().normal.hash)
    expect(ataxiaTemp.curingSync.saveTimer).toBeNil()
  end)

  it("a fight sends the run home: no save until the fight is over", function()
    twoSets()
    ataxia_curingSync({})
    for _ = 1, 100 do
      wait(0.1)
      if switchedTo("bash") then break end
    end
    classDetect.state.attackerClass = "Infernal"
    local from = #events + 1
    wait(70)
    expect(game.current).toBe("normal")
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect((savesFrom(from))).toBe(0)
    classDetect.state.attackerClass = nil
    ataxia_curingSyncSettings().auto = false
    wait(31)
    expect((savesFrom(from))).toBe(1)
  end)

  it("a fault with no way back: one save after the end", function()
    twoSets()
    local real = ataxia_curingSyncMerge
    ataxia_curingSyncMerge = function() error("a test fault") end
    local readFor, reads = ataxia_prioReadFor, 0
    ataxia_prioReadFor = function(...)
      reads = reads + 1
      if reads > 1 then error("a second fault") end -- the way back fails too
      return readFor(...)
    end
    game.current = "bash"
    ataxia_curingSync({ force = true })
    for _ = 1, 50 do
      wait(0.1)
      if said("SYNC ERROR") then break end
    end
    expect(said("SYNC ERROR")).toBeTrue()
    local from = #events + 1
    wait(5)
    ataxia_curingSyncMerge, ataxia_prioReadFor = real, readFor
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect((savesFrom(from))).toBe(1)
  end)

  it("a new run in the second after the end: its own save takes the place of the waiting one", function()
    twoSets()
    ataxia_curingSync({ force = true })
    for _ = 1, 200 do
      wait(0.1)
      if said("SYNC DONE") then break end
    end
    -- The second run stands on the visited set for some seconds: its writes get no answer.
    game.sets.bash = defaults()
    untouched()
    game.silent = true
    local from = #events + 1
    expect((ataxia_curingSync({ force = true }))).toBeTrue()
    wait(20)
    local out, home = indexOf("curingset switch bash", from), indexOf("curingset switch normal", from)
    for i = out, home do expect(events[i].what ~= "SAVE").toBeTrue() end
    expect((savesFrom(home))).toBe(1)
  end)
end)

describe("the three-way merge: the player's tuning is his", function()
  it("first run: nothing is written, equal rows become the base, the rest is listed", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis, server.aeon = 9, 9
    game.sets.normal = server
    ataxia_curingSync({})
    wait(6)
    expect(#game.writes).toBe(0)
    local s = ataxia.settings.curingSync
    expect(s.report.normal.differs.paralysis.have).toBe(9)
    expect(s.report.normal.differs.paralysis.want).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(count(s.report.normal.differs)).toBe(2)
    expect(s.base.normal.asthma).toBe(ataxia_defaultCuringPrios().asthma)
    expect(s.base.normal.paralysis).toBeNil()
    expect(said("LEFT as they are")).toBeTrue()
    echoes = {}
    ataxia_curingSyncStatus()
    expect(said("differs from the package: paralysis yours ")).toBeTrue()
  end)

  -- The aff names that a dry run or a preview says `apply <set>` would write.
  local function previewed(set)
    local out, on = {}, false
    for _, e in ipairs(echoes) do
      if e:find("apply " .. set .. " would write", 1, true) then on = true
      elseif on and e:match("^\n    <grey>(%a+%d*)") then out[e:match("^\n    <grey>(%a+%d*)")] = true
      elseif on then on = false end
    end
    return out
  end

  it("apply alone is only a preview; apply <set> writes that set, and exactly what the preview showed", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    local server = defaults(); server.paralysis, server.aeon = 9, 9
    game.sets.normal = server
    local b = bashTable(); b.confusion = 3
    game.sets.bash = b
    ataxia_curingSync({})
    wait(10)
    echoes = {}
    ataxia_curingSyncCommand("apply")
    wait(12)
    expect(#game.writes).toBe(0)                       -- never one command for every set
    expect(said("SYNC APPLY PREVIEW")).toBeTrue()
    local shown = previewed("normal")
    expect(shown.paralysis and shown.aeon and true).toBeTrue()
    expect(said("levi curing sync apply normal")).toBeTrue()
    ataxia_curingSyncCommand("apply", "normal")
    wait(10)
    local w = pairsWritten("normal")
    expect(count(w)).toBe(count(shown))
    for aff in pairs(shown) do expect(w[aff] ~= nil).toBeTrue() end
    expect(#writesTo("bash")).toBe(0)                  -- the other set is not touched
    local s = ataxia.settings.curingSync
    expect(s.base.normal.paralysis).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(count(s.report.normal.differs)).toBe(0)
    expect(s.report.normal.applied.rows.paralysis.was).toBe(9)   -- his old value stays visible
    local fh = assert(io.open(RECORD, "r")); local text = fh:read("*a"); fh:close()
    expect(text).toContain("\tnormal\tparalysis\t9\tbefore apply\n")
    echoes = {}
    ataxia_curingSyncCommand("apply", "nosuchset")
    expect(said("SYNC HOLD")).toBeTrue()
  end)

  it("dry shows the same rows as the apply preview", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis, server.asthma = 9, 1
    game.sets.normal = server
    ataxia_curingSyncCommand("dry")
    wait(8)
    local fromDry = previewed("normal")
    echoes = {}
    ataxia_curingSyncCommand("apply")
    wait(8)
    local fromApply = previewed("normal")
    expect(count(fromDry)).toBe(2)
    for aff in pairs(fromDry) do expect(fromApply[aff]).toBeTrue() end
    expect(count(fromApply)).toBe(2)
  end)

  it("an apply whose lines never come leaves the report as it was", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    ataxia_curingSync({})
    wait(6)
    game.silent = true
    ataxia_curingSyncCommand("apply", "normal")
    wait(15)
    local rep = ataxia.settings.curingSync.report.normal
    expect(rep.differs.paralysis.have).toBe(9)
    expect(rep.applied).toBeNil()
  end)

  it("apply <set> <affliction> writes that one row", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis, server.aeon = 9, 9
    game.sets.normal = server
    ataxia_curingSync({})
    wait(6)
    ataxia_curingSyncCommand("apply", "normal", "aeon")
    wait(8)
    local w = pairsWritten("normal")
    expect(count(w)).toBe(1)
    expect(w.aeon).toBe(ataxia_defaultCuringPrios().aeon)
    local rep = ataxia.settings.curingSync.report.normal
    expect(rep.differs.aeon).toBeNil()
    expect(rep.differs.paralysis.have).toBe(9)          -- the other row is still listed
  end)

  it("keep pins his value: no write now, none when the package changes it, until apply <set> <affliction>", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    ataxia_curingSync({})
    wait(6)
    ataxia_curingSyncCommand("keep")
    expect(#game.writes).toBe(0)
    expect(ataxia.settings.curingSync.pinned.normal.paralysis ~= nil).toBeTrue()
    expect(ataxia.settings.curingSync.base.normal.paralysis).toBeNil()
    local real = ataxia_defaultCuringPrios
    ataxia_defaultCuringPrios = function() local t = real(); t.paralysis = 7; return t end
    ataxia_curingSyncAuto("login")
    wait(8)
    expect(game.sets.normal.paralysis).toBe(9)
    ataxia_curingSyncCommand("apply", "normal")          -- a whole-set apply leaves a kept row alone
    wait(8)
    expect(game.sets.normal.paralysis).toBe(9)
    echoes = {}
    ataxia_curingSyncStatus()
    expect(said("package changed, yours kept: paralysis yours ")).toBeTrue()
    ataxia_curingSyncCommand("apply", "normal", "paralysis")
    wait(8)
    expect(game.sets.normal.paralysis).toBe(7)
    expect(ataxia.settings.curingSync.pinned.normal.paralysis).toBeNil()
    ataxia_defaultCuringPrios = real
  end)

  it("a row the player tuned survives a release change of it, and the status says it is his", function()
    fresh({ sets = { normal = {} } })
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(6)                                  -- every row equal: all become the base
    game.sets.normal.paralysis = 1           -- the player's [+] (it changes nothing in the base)
    local real = ataxia_defaultCuringPrios
    ataxia_defaultCuringPrios = function() local t = real(); t.paralysis = 7; t.aeon = 5; return t end
    ataxia_curingSyncAuto("login")
    wait(8)
    expect(game.sets.normal.paralysis).toBe(1)
    expect(game.sets.normal.aeon).toBe(5)     -- the untouched row got the release change
    local w = pairsWritten("normal")
    expect(w.paralysis).toBeNil()
    expect(ataxia.settings.curingSync.report.normal.yours.paralysis.have).toBe(1)
    echoes = {}
    ataxia_curingSyncStatus()
    expect(said("yours (kept): paralysis yours ")).toBeTrue()
    ataxia_defaultCuringPrios = real
  end)
end)

describe("the review's MEDIUMs", function()
  it("no list on the way back: the server's set stays unknown, no swap goes out, until a list names it", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    expect(game.current).toBe("bash")
    game.noList = { normal = true }
    game.noCsList = true
    wait(30)
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect(ataxiaPrioSets.unknown).toBeTrue()
    local before = #game.commands
    ataxia_setAffPrio("paralysis", 1)
    expect(#game.commands).toBe(before)
    ataxia_curingSyncSettled("normal")
    expect(ataxiaPrioSets.unknown).toBeNil()
  end)

  it("a fault inside a step ends the run, goes back, and a new run can start", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    untouched()
    local real, calls = ataxia_curingSyncMerge, 0
    ataxia_curingSyncMerge = function(...)
      calls = calls + 1
      if calls == 2 then error("a test fault") end
      return real(...)
    end
    ataxia_curingSync({})
    wait(10)
    ataxia_curingSyncMerge = real
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect(game.current).toBe("normal")
    expect(said("SYNC ERROR")).toBeTrue()
    expect((ataxia_curingSync({ force = true }))).toBeTrue()
  end)

  it("a player's write during a run is refused with one line, and 719 keeps the visited set out of the mirror", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED) })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.silent = true
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    expect(game.current).toBe("bash")
    ataxia.curingprio = { paralysis = 3 }
    local before = #game.writes
    ataxia_raisePrio("paralysis", true)
    ataxia_sendDefaultPrios()
    expect(#game.writes).toBe(before)
    expect(said("Not now: the curing sync is running")).toBeTrue()
    deliver("You have set the 'paralysis' affliction to the 2 priority.")
    expect(ataxia.curingprio.paralysis).toBe(3)
  end)
end)

describe("the audit of 2026-12-16: only allowed sets that exist, and a record of what dry read", function()
  it("dry reads the allowed class sets the game has, never another, never creates one, and records them", function()
    fresh({ sets = { normal = {}, infernal = { impatience = 20, paralysis = 3 }, blademaster = { paralysis = 1 } },
      allowed = { normal = true, infernal = true, serpent = true } })
    game.sets.normal = defaults()
    ataxia_curingSyncCommand("dry")
    wait(15)
    expect(switchedTo("infernal")).toBeTrue()
    expect(switchedTo("blademaster")).toBeFalse()   -- mapped, on the server, not allowed
    expect(switchedTo("serpent")).toBeFalse()       -- allowed, not on the server
    for _, c in ipairs(game.commands) do expect(c:match("^curingset new") == nil).toBeTrue() end
    expect(#game.writes).toBe(0)
    expect(game.current).toBe("normal")
    expect(ataxia.settings.curingSync.report.serpent.missing).toBeTrue()
    local fh = assert(io.open(RECORD, "r"))
    local text = fh:read("*a"); fh:close()
    expect(text).toContain("time\tset\taffliction\tpriority")
    expect(text).toContain("\tinfernal\timpatience\t20\tread\n")
    expect(text).toContain("\tnormal\tparalysis\t")
    echoes = {}
    ataxia_curingSyncStatus()
    expect(said(RECORD)).toBeTrue()
    expect(said("MISSING")).toBeTrue()
  end)
end)


describe("the first class layer: the PvP audit of 2026-12-16", function()
  -- The real allowed list of class_detect/001.
  local function realAllowed()
    local src = read("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    local block = assert(src:match("classDetect%.validCuringsets = (%b{})"))
    return assert((loadstring or load)("return " .. block))()
  end

  it("rows for the seven existing allowed sets, each with its source; nothing for a set the server lacks", function()
    fresh({ allowed = realAllowed() })
    classDetect.curingsetMap = { Serpent = "serpent", Shikudo = "shikudo", Depthswalker = "depthswalker",
      Runewarden = "knights", Waterlord = "waterlord", Unnamable = "unnamable", Infernal = "infernal",
      Airlord = "airlord", Jester = "jester", Magi = "magi", Shaman = "shaman", Blademaster = "blademaster" }
    local d = ataxia_curingDesired()
    local n = 0
    for _, set in ipairs({ "depthswalker", "serpent", "shikudo", "knights", "waterlord", "unnamable", "infernal" }) do
      expect(d[set] ~= nil).toBeTrue()
      expect(d[set].kind).toBe("class")
      expect(d[set].problem).toBeNil()
      for _, row in pairs(d[set].rows) do
        n = n + 1
        local known = row.source:sub(1, 20) == "PvP audit 2026-12-16" or row.source:sub(1, 23) == "Fight review 2026-12-21"
        expect(known).toBeTrue()
      end
    end
    expect(n).toBe(30)                                   -- 28 of the audit, and paralysis on knights and waterlord
    expect(d.serpent.rows.asthma.value).toBe(2)
    expect(d.infernal.rows.damagedleftleg.value).toBe(4)
    for _, set in ipairs({ "airlord", "jester", "magi", "shaman", "blademaster" }) do expect(d[set]).toBeNil() end
  end)

  it("the first run writes nothing into a class set and lists every row for the player", function()
    fresh({ sets = { normal = {}, serpent = { asthma = 7, anorexia = 4, impatience = 4, haemophilia = 11, addiction = 9,
      nausea = 8, paralysis = 3 } }, allowed = { serpent = true } })
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(10)
    expect(switchedTo("serpent")).toBeTrue()
    expect(#writesTo("serpent")).toBe(0)
    local rep = ataxia.settings.curingSync.report.serpent
    expect(rep.differs.asthma.have).toBe(7)
    expect(rep.differs.asthma.want).toBe(2)
    expect(count(rep.differs)).toBe(6)
    expect(game.sets.serpent.paralysis).toBe(3)
    expect(game.current).toBe("normal")
    -- apply writes only the six rows of the layer, never the default table
    ataxia_curingSyncCommand("apply", "serpent")
    wait(15)
    local w = pairsWritten("serpent")
    expect(count(w)).toBe(6)
    expect(w.paralysis).toBeNil()
    expect(game.sets.serpent.asthma).toBe(2)
  end)

  -- 2026-12-21: a new row changes nothing until the player says so, so the client must tell him which row waits and the exact command.
  it("a waiting row is named with its two values and the command of that set", function()
    fresh({ sets = { normal = {}, knights = { paralysis = 3, asthma = 7, nausea = 3 } }, allowed = { knights = true } })
    classDetect.curingsetMap = { Runewarden = "knights" }
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(10)
    expect(#writesTo("knights")).toBe(0)
    expect(said("SYNC KNIGHTS -- 2 priorities differ from the package and were LEFT as they are: asthma 7 -> 3, paralysis 3 -> 2.")).toBeTrue()
    expect(said("levi curing sync apply knights")).toBeTrue()
    expect(said("levi curing sync keep knights")).toBeTrue()
    ataxia_curingSyncCommand("apply", "knights")
    wait(15)
    expect(game.sets.knights.paralysis).toBe(2)
    expect(game.sets.knights.asthma).toBe(3)
    expect(game.sets.knights.nausea).toBe(3)
  end)

  it("a session that reads no set says once which sets wait; apply or keep ends it", function()
    fresh({ sets = { normal = {}, knights = { paralysis = 3, asthma = 7 } }, allowed = { knights = true } })
    classDetect.curingsetMap = { Runewarden = "knights" }
    game.sets.normal = defaults()
    ataxia_curingSync({})
    wait(10)
    expect(#ataxia_curingSyncPending()).toBe(0)
    local function nextSession()
      ataxiaTemp.curingSync = nil                        -- a new start of Mudlet
      echoes = {}
      local n = #game.commands
      ataxia_curingSyncAuto("login")
      expect(#game.commands).toBe(n)                         -- it reads and writes nothing
    end
    nextSession()
    expect(said("priorities of the package wait for your word: knights 2.")).toBeTrue()
    echoes = {}
    ataxia_curingSyncAuto("again")
    expect(said("wait for your word")).toBeFalse()
    ataxia_curingSyncCommand("keep", "knights")
    nextSession()
    expect(said("wait for your word")).toBeFalse()
  end)

  it("a player who applied the audit's asthma 2 gets the new 3 by itself; his own value stays his", function()
    fresh({ sets = { normal = {}, knights = { paralysis = 3, asthma = 2 } }, allowed = { knights = true } })
    classDetect.curingsetMap = { Runewarden = "knights" }
    game.sets.normal = defaults()
    ataxia_curingSyncSettings().base.knights = { asthma = 2 }
    ataxia_curingSync({})
    wait(15)
    expect(game.sets.knights.asthma).toBe(3)
    expect(game.sets.knights.paralysis).toBe(3)          -- never applied: only listed
    expect(ataxia.settings.curingSync.report.knights.differs.paralysis.want).toBe(2)
  end)
end)


describe("the second review's LOWs", function()
  it("a reload during a run ends the old run; a new run starts, and the automatic one brings the server back", function()
    fresh({ sets = { normal = {}, bash = {} }, bash = copy(INSTALLED), gmcp = { Char = { Name = { name = "Someone" } } } })
    game.sets.normal = defaults()
    game.sets.bash = defaults()
    game.silent = true
    untouched()
    ataxia_curingSync({})
    wait(1.5)
    expect(game.current).toBe("bash")
    dofile(LEVI .. "010_Curing_Sync.lua")                 -- the reimport
    dofile(LEVI .. "011_Curing_Class_Rows.lua")
    ataxiaCuringSync.recordPath = function() return RECORD end
    expect(ataxiaTemp.curingSync.run).toBeNil()
    expect(#ataxiaCuringSync.classLayers).toBe(1)
    game.silent = false
    wait(ataxiaCuringSync.LOAD_DELAY + 20)
    expect(game.current).toBe("normal")
    expect(ataxia.settings.curingSync.visiting).toBeNil()
    expect(hash("bash")).toBe(ataxia_curingDesired().bash.hash)
  end)

  it("the record file keeps only the newest rows", function()
    fresh({ sets = { normal = {} } })
    game.sets.normal = defaults()
    ataxiaCuringSync.RECORD_MAX = 5
    ataxia_curingSyncCommand("dry")
    wait(8)
    ataxia_curingSyncCommand("dry")
    wait(8)
    local n, header = 0, nil
    for l in io.lines(RECORD) do
      if not header then header = l else n = n + 1 end
    end
    expect(header).toBe("time\tset\taffliction\tpriority\tkind")
    expect(n).toBe(5)
  end)

  it("a lost line: the write landed, so the next read adopts it and writes nothing", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis = 9
    game.sets.normal = server
    untouched()                                     -- a release change of paralysis on an untouched row
    game.dropLines = { paralysis = true }
    ataxia_curingSync({})
    wait(15)
    expect(game.sets.normal.paralysis).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(ataxia.settings.curingSync.base.normal.paralysis).toBe(9)   -- no line, no base
    expect(hash("normal")).toBeNil()
    game.dropLines, game.writes = nil, {}
    ataxiaTemp.curingSync.notBefore = nil
    ataxia_curingSyncAuto("login")
    wait(8)
    expect(#game.writes).toBe(0)
    expect(ataxia.settings.curingSync.base.normal.paralysis).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(hash("normal")).toBe(ataxia_curingDesired().normal.hash)
  end)

  it("a write that never landed is written again; a value changed meanwhile is his", function()
    fresh({ sets = { normal = {} } })
    local server = defaults(); server.paralysis, server.aeon = 9, 9
    game.sets.normal = server
    untouched()
    game.ignore = { paralysis = true, aeon = true }
    ataxia_curingSync({})
    wait(15)
    expect(game.sets.normal.paralysis).toBe(9)
    game.ignore, game.writes = nil, {}
    game.sets.normal.aeon = 1                        -- the player, between the two runs
    ataxiaTemp.curingSync.notBefore = nil
    ataxia_curingSyncAuto("login")
    wait(8)
    local w = pairsWritten("normal")
    expect(w.paralysis).toBe(ataxia_defaultCuringPrios().paralysis)
    expect(w.aeon).toBeNil()
    expect(ataxia.settings.curingSync.report.normal.yours.aeon.have).toBe(1)
  end)
end)

describe("the hooks", function()
  it("a reload while logged in arms the automatic run; a Mudlet start does not", function()
    fresh({ gmcp = { Char = { Name = { name = "Someone" } } } })
    expect(ataxiaTemp.curingSyncLoadT ~= nil).toBeTrue()
    fresh()
    expect(ataxiaTemp.curingSyncLoadT).toBeNil()
  end)

  it("the login calls the sync, with the old normal-only re-send as its fallback", function()
    local src = read(LOGIN)
    expect(src).toContain([[ataxia_curingSyncAuto("login") elseif ataxia_prioSyncCheck]])
  end)

  it("the alias takes the seven words, a set and an affliction, and the bare command", function()
    fresh()
    local pat = read(ALIAS):match("regex: '([^\n]+)'\n")
    expect(pat).toBe("^levi curing sync(?: (dry|force|apply|keep|status|auto on|auto off)(?: ([a-z]+)(?: ([a-z]+\\d*))?)?)?$")
    expect(read(ALIAS)).toContain("ataxia_curingSyncCommand(matches[2], matches[3], matches[4])")
    ataxia_curingSyncCommand("auto off")
    expect(ataxia.settings.curingSync.auto).toBeFalse()
    local okAuto, why = ataxia_curingSyncAuto("login")
    expect(okAuto).toBeFalse(); expect(why).toBe("automatic sync is off")
  end)
end)
end)

if not ok then
  describe("curing sync bench", function() it("loads", function() error(err) end) end)
end

-- Leave shared state clean: test files run in one interpreter.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
io.exists = ioExists
os.remove(RECORD)
mock.reset()
