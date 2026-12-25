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
local T815, T844 = TRIG .. "815_Curing_Set_Switched.lua", TRIG .. "844_Curing_Set_Refused.lua"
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
  [T815] = "^(You will now cure using the (%S+) set%.)$",
  [T844] = "^(.+)$",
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
  fire(T815, text)
  fire(T844, text)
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
      queueLine("You have no such set.") -- kb/raw/live/2026-12-16_curing-and-diagnose-answers.txt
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
    local all = listLines(game.current)
    if not game.page then for _, l in ipairs(all) do queueLine(l) end return end
    game.rest = all; game.nextPage()
  elseif cmd == "more" then
    if not game.rest or game.noMore then return end
    local function page()
      if game.eat and #game.rest <= game.page then for _ = 1, game.eat do table.remove(game.rest, 1) end -- a blackout over the start of the last page
      else queueLine("[File continued via MORE]") end
      game.nextPage()
    end
    if game.pageLag then tempTimer(game.pageLag, page) else page() end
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
  -- CONFIG PAGELENGTH (game.page): a page, the MORE row, and what the game prints before our MORE arrives: a prompt and a line of the fight.
  game.nextPage = function()
    for _ = 1, game.page do
      local l = table.remove(game.rest, 1)
      if not l then game.rest = nil return end
      queueLine(l)
    end
    if #game.rest == 0 then game.rest = nil return end
    queueLine("[Type MORE if you wish to continue reading. (50% shown)]")
    if game.between then for _, l in ipairs(game.between) do queueLine(l) end end
  end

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
    local cs = ataxia.settings.curingSync or {}
    events[#events + 1] = { what = "SAVE", visiting = cs.visiting and cs.visiting.set, set = game.current, hash = copy(cs.hash), at = clock }
  end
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
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/001_Defence_API.lua") -- whose switch a line of 815 is
  ataxia_reapplyDefencePriorities = function() game.reapplied = (game.reapplied or 0) + 1; return 0 end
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

-- 2026-12-24, the second reader of the public pages: the sync says that the player's values were LEFT as they are, and then one
-- cure of clumsiness wrote impatience and slickness, one of paralysis and of asthma their own, with no swap up: 002 answered every
-- restore on `normal` from the package's table. Now `normal` follows the rule of the class sets: the list that was read in this
-- session holds its own values. The real swap code (Algedonic.RestoreSwaps) runs on the bench's server.
describe("the player's own values on normal", function()
  local OWN = { paralysis = 9, asthma = 13, impatience = 12, slickness = 14 }
  local SWAPS = "src_new/scripts/levi_ataxia/levi/ataxia/swaps/002_Priority_Management.lua"
  local ANTI = "src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua"
  local function player(values, more)
    local sets = { normal = {}, infernal = {}, bash = {} }
    fresh({ sets = sets, allowed = { infernal = true }, bash = more })
    for set in pairs(sets) do sets[set] = defaults() end
    for aff, v in pairs(values or OWN) do sets.normal[aff] = v end
    affed = function(aff) return ataxia.afflictions[aff] == true end
    ataxia_facingClass, target, ataxia_Echo, ataxia_boxEcho = function() return nil end, "Bob", ataxiaEcho, ataxiaEcho
    Algedonic = {}
    dofile(SWAPS); dofile(ANTI)
    ataxia_resetSwaps()
  end
  local function login() ataxia_prioLoginStart(); ataxia_prioLoginRead(); wait(3) end
  local function cured(...) for _, aff in ipairs({ ... }) do Algedonic.RestoreSwaps(aff); wait(3) end end
  local function swap(aff, n) ataxia_setAffPrio(aff, n); wait(2) end
  local function back(aff) ataxia_restorePrio(aff); wait(2) end
  local function hold(values, set)
    for aff, v in pairs(values) do expect(aff .. " " .. tostring(game.sets[set or "normal"][aff])).toBe(aff .. " " .. v) end
  end
  local function hand(cmd) serverRun(cmd); wait(1) end -- the player types it: no send of ours
  local function lists() local n = 0; for _, c in ipairs(game.commands) do if c == "curing priority list" then n = n + 1 end end return n end
  local function listPrinted() return table.concat(printed, "\n"):find("curing priorities", 1, true) ~= nil end
  local function ours(aff) return ataxia_defaultCuringPrios()[aff] end

  it("the login reads them, hidden, and a cure writes nothing over them; the sync leaves them too", function()
    player(); login()
    expect(lists()).toBe(1); expect(listPrinted()).toBeFalse()
    cured("clumsiness", "paralysis", "asthma", "impatience", "slickness", "hypochondria")
    hold(OWN); expect(#game.writes).toBe(0)
    ataxia_curingSync({}); wait(8)
    expect(said("4 priorities differ from the package and were LEFT")).toBeTrue()
    cured("clumsiness", "paralysis", "asthma"); hold(OWN); expect(#game.writes).toBe(0)
  end)
  it("a swap of ours goes back to the player's value, and a row that is the package's to the package's", function()
    player(); login()
    swap("impatience", 1); swap("anorexia", 1); hold({ impatience = 1, anorexia = 1 })
    back("impatience"); back("anorexia"); hold(OWN); hold({ anorexia = ours("anorexia") })
    expect(ataxiaPrioSets.live.normal.impatience).toBeNil()
  end)
  it("no list yet (the package came in the middle of a session): one hidden read, no write; then swaps go and come back right", function()
    player()
    cured("clumsiness", "paralysis"); expect(#game.writes).toBe(0)
    ataxia_setAffPrio("impatience", 1); ataxia_setAffPrio("asthma", 1)
    expect(#game.writes).toBe(0); expect(lists()).toBe(1)
    wait(2); expect(#printed).toBe(0)
    swap("impatience", 1); hold({ impatience = 1 }); back("impatience"); hold(OWN)
  end)
  it("a short CONFIG PAGELENGTH: the list is read over its pages, also with a prompt and a fight between them", function()
    for _, page in ipairs({ 10, 20, 27, 28 }) do
      player(); game.page, game.between = page, { "5000h, 4000m, 100% ex-", "Bob slashes at you." }
      login(); expect(lists()).toBe(1); expect(listPrinted()).toBeFalse()
      expect(table.concat(printed, "\n"):find("MORE", 1, true)).toBeNil()
      swap("slickness", 1); swap("paralysis", 1); hold({ slickness = 1, paralysis = 1 })
      back("slickness"); back("paralysis"); hold(OWN)
    end
    player(); game.page, game.pageLag = 10, 2 -- two pages at 2 s each: longer than one wait, and each inside its own
    login(); wait(5); swap("slickness", 1); hold({ slickness = 1 }); expect(lists()).toBe(1)
    player(); game.page, game.noMore = 10, true -- the next page never comes: the read ends, and the lists stop after three
    for _ = 1, 20 do ataxia_setAffPrio("impatience", 1); wait(1); serverRun("say hello"); game.queue[#game.queue + 1] = "You say hello."; pump() end
    expect(lists() >= 2 and lists() <= 4).toBe(true); expect(#game.writes).toBe(0)
  end)
  it("between two pages of a list: a swap of ours is put back later, and a number that the player types stays", function()
    player(); login(); game.page, game.pageLag = 20, 0.5
    ataxia_prioReadNow(); wait(0.2); ataxia_setAffPrio("slickness", 25); wait(5)
    hold({ slickness = 25 }); back("slickness"); hold(OWN)
    ataxia_prioReadNow(); wait(0.2); hand("curing priority paralysis 6"); wait(5)
    swap("paralysis", 1); back("paralysis"); hold({ paralysis = 6 })
    player(); game.page, game.pageLag = 20, 0.5; ataxia_prioLoginStart(); ataxia_prioLoginRead(); wait(0.3) -- the first list of all
    hand("curing priority paralysis 6"); wait(5); swap("paralysis", 1); back("paralysis"); hold({ paralysis = 6 })
  end)
  it("a blackout over the start of the last page: that list is not taken, and the next one is", function()
    player(); game.page, game.pageLag, game.eat = 20, 0.5, 2
    login(); expect(ataxiaPrioSets.baseline.normal).toBeNil()
    game.eat = nil; wait(8); expect(ataxiaPrioSets.baseline.normal ~= nil).toBe(true)
    swap("slickness", 1); back("slickness"); hold(OWN)
  end)
  it("an import while we are connected reads the list, so the first swaps of a fight go out", function()
    player(); gmcp = { Char = { Vitals = {} } }
    expect(ataxia_prioImportRead()).toBeTrue(); wait(1)
    expect(lists()).toBe(1); expect(listPrinted()).toBeFalse()
    ataxia_setAffPrio("slickness", 1); ataxia_setAffPrio("paralysis", 1); wait(1); hold({ slickness = 1, paralysis = 1 })
    expect(ataxia_prioImportRead()).toBeFalse()
    player(); expect(ataxia_prioImportRead()).toBeFalse(); expect(lists()).toBe(0) -- not connected
  end)
  it("a burst of swaps in a full second asks once, when there is room; lost lists stop the asking for 30 s, not for good", function()
    player(); ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock, 5
    for _, aff in ipairs({ "impatience", "asthma", "paralysis", "slickness" }) do ataxia_setAffPrio(aff, 1) end
    expect(lists()).toBe(0); wait(2); expect(lists()).toBe(1)
    swap("impatience", 1); hold({ impatience = 1 })
    player(); ataxia_setAffPrio("impatience", 1); player()      -- five full seconds in a row: nothing was asked, so none counts as a try
    for _ = 1, 50 do ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock + 0.2, 5; ataxia_setAffPrio("impatience", 1); wait(0.1) end
    expect(lists()).toBe(0); wait(3); expect(lists()).toBe(1)
    -- The login's read must come although a swap's ask for the same set waits already.
    game.sets.normal.asthma = 5; ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock, 5
    local keep = ataxiaPrioSets.baseline.normal; ataxiaPrioSets.baseline.normal = nil; ataxia_setAffPrio("aeon", 1)
    ataxiaPrioSets.baseline.normal = keep; ataxia_prioLoginStart(); ataxia_prioLoginRead(); wait(3)
    expect(ataxia_defaultPrioAff("asthma")).toBe(5)
    player(); game.noList = { normal = true }
    for _ = 1, 20 do ataxia_setAffPrio("impatience", 1); wait(1) end
    expect(lists()).toBe(3); expect(#game.writes).toBe(0)
    game.noList = nil; wait(20); ataxia_setAffPrio("impatience", 1); wait(1)
    swap("impatience", 1); hold({ impatience = 1 })
  end)
  it("a typed value is the player's from then on, also right after the sync's last line", function()
    player({}); login()
    hand("curing priority paralysis 6"); cured("paralysis"); hold({ paralysis = 6 })
    swap("paralysis", 1); back("paralysis"); hold({ paralysis = 6 })
    ataxia_curingSync({}); for _ = 1, 80 do if said("SYNC DONE") then break end wait(0.1) end
    expect(said("SYNC DONE")).toBeTrue()
    hand("curing priority paralysis 8"); cured("paralysis"); hold({ paralysis = 8 })
  end)
  it("`apply normal` makes them the package's, each row as the game confirms it, also when a fight stops it", function()
    player(); login(); ataxia_curingSync({}); wait(8)
    ataxia_curingSyncCommand("apply", "normal"); wait(12)
    hold({ paralysis = ours("paralysis"), asthma = ours("asthma"), impatience = ours("impatience") })
    swap("impatience", 1); back("impatience"); hold({ impatience = ours("impatience") })
    local all = {}; for aff, v in pairs(defaults()) do all[aff] = v == 20 and 21 or 20 end
    player(all); login()
    ataxia_curingSyncCommand("apply", "normal")
    for _ = 1, 100 do if #game.writes == 1 then break end wait(0.1) end
    pump(); classDetect.state.attackerClass = "Infernal"; wait(20)
    expect(#game.writes).toBe(1); expect(ataxiaTemp.curingSync.run).toBeNil()
    local done, left = 0, 0
    for aff, v in pairs(all) do
      if game.sets.normal[aff] == ours(aff) then done = done + 1 else left = left + 1 end
      expect(aff .. " " .. ataxia_defaultPrioAff(aff)).toBe(aff .. " " .. game.sets.normal[aff])
    end
    expect(done).toBe(20); expect(left > 20).toBeTrue()
  end)
  it("`apply normal <affliction>`: that row is the package's, the others stay the player's", function()
    player(); login(); ataxia_curingSyncCommand("apply", "normal", "paralysis"); wait(10)
    cured("clumsiness", "paralysis", "asthma")
    hold({ paralysis = ours("paralysis"), asthma = 13, impatience = 12, slickness = 14 })
  end)
  it("what an older version stored in the save answers for nothing: the list of this session does", function()
    player({})
    ataxia_curingSyncSettings().report.normal = { yours = {}, pinned = {}, at = 900,
      differs = { paralysis = { have = 9, want = 3 }, asthma = { have = 13, want = 7 } } }
    login(); cured("clumsiness", "paralysis", "asthma")
    expect(#game.writes).toBe(0); hold({ paralysis = ours("paralysis"), asthma = ours("asthma") })
  end)
  it("a value that changed outside of LEVI counts from the next list on", function()
    player(); login()
    game.sets.normal.paralysis = 6; login() -- another client, then a new login here
    cured("paralysis"); hold({ paralysis = 6 }); swap("paralysis", 1); back("paralysis"); hold({ paralysis = 6 })
  end)
  it("a swap that is up while a list is read is not taken for the player's value, nor on `normal` with nothing known", function()
    player(); login(); swap("impatience", 1)
    login(); expect(ataxia_defaultPrioAff("impatience")).toBe(12); back("impatience"); hold(OWN)
    swap("impatience", 1); ataxia_curingSync({}); wait(8); back("impatience"); hold(OWN)
    -- An older package put the swap up with no list read; then this one was loaded.
    player(); game.sets.normal.impatience = 1; ataxiaPrioSets.live.normal = { impatience = true }
    expect(ataxia_defaultPrioAff("impatience")).toBe(ours("impatience")); expect(ataxia_defaultPrioAff("paralysis")).toBeNil()
    login(); back("impatience"); hold({ impatience = ours("impatience"), paralysis = 9 })
    -- The older package had read the list while its own swap was up; a load of this one asks again, a second load keeps the list.
    player(); ataxiaPrioSets.baseline.normal, ataxiaPrioSets.normalOwn = { impatience = 1 }, nil
    dofile(LEVI .. "002_Prio_Management.lua"); expect(ataxiaPrioSets.baseline.normal).toBeNil()
    login(); dofile(LEVI .. "002_Prio_Management.lua"); expect(ataxiaPrioSets.baseline.normal.impatience).toBe(12)
  end)
  it("a swap to the value that the row has anyway leaves no mark: a number typed later is the player's", function()
    player({}); login()
    swap("impatience", ours("impatience")); expect(ataxiaPrioSets.live.normal.impatience).toBeNil()
    hand("curing priority impatience 9"); cured("clumsiness"); hold({ impatience = 9 })
    -- Two lines of one name: the first is the row's own value, and the second swap is still up.
    ataxia_sendPrioSwap("curing priority asthma " .. ours("asthma")); ataxia_sendPrioSwap("curing priority asthma 1"); wait(2)
    expect(ataxiaPrioSets.live.normal.asthma).toBeTrue(); back("asthma"); hold({ asthma = ours("asthma") })
  end)
  it("a second line of a swap that is up does not make its value the player's", function()
    player(); login(); swap("impatience", 1)
    queueLine("You have set the 'impatience' affliction to the 1 priority."); pump()
    expect(ataxia_defaultPrioAff("impatience")).toBe(12); back("impatience"); hold(OWN)
  end)
  it("a stack level with no row of its own goes back to the player's value of its base", function()
    player({ burning = 17 }); login(); game.sets.normal.burning3 = nil; login()
    swap("burning3", 2); hold({ burning3 = 2 }); back("burning3"); hold({ burning3 = 17 })
  end)
  it("`reset prios` with a swap up: the swap goes back to the package's value, as the player asked", function()
    player(); login(); swap("impatience", 1); ataxia_sendDefaultPrios(); wait(15)
    hold({ impatience = ours("impatience"), paralysis = ours("paralysis") })
    swap("impatience", 1); back("impatience"); hold({ impatience = ours("impatience") })
  end)

  -- A `curingset switch` typed by hand: classDetect's state stays, the priorities follow the game's line (trigger 815).
  it("a typed switch: a number typed there belongs to that set, and `normal` keeps its own", function()
    player(); game.sets.infernal.impatience = 18; login()
    hand("curingset switch infernal"); wait(2)
    expect(classDetect.state.currentCuringset).toBe("normal"); expect(ataxiaPrioSets.typed).toBe("infernal")
    hand("curing priority impatience 20"); expect(ataxia_defaultPrioAff("impatience")).toBe(20)
    swap("impatience", 1); hold({ impatience = 1 }, "infernal"); back("impatience"); hold({ impatience = 20 }, "infernal")
    hand("curingset switch normal"); wait(2)
    expect(ataxiaPrioSets.typed).toBeNil(); expect(ataxia_defaultPrioAff("impatience")).toBe(12)
    expect(ataxia_getPrio("impatience")).toBe(12)                -- the mirror holds this set again, not the infernal one
    cured("clumsiness", "paralysis"); hold(OWN); hold({ impatience = 20 }, "infernal"); expect(listPrinted()).toBeFalse()
  end)
  it("a typed switch: no swap before that set's list, and our own switch puts the swaps back where they are up", function()
    player(); game.sets.infernal.asthma = 18; game.sets.serpent = defaults(); login()
    serverRun("curingset switch infernal"); pump()
    ataxia_setAffPrio("asthma", 1); expect(#game.writes).toBe(0); wait(3)
    swap("asthma", 1); hold({ asthma = 1 }, "infernal")
    classDetect.state.currentCuringset = "serpent"; ataxia_switchCuringsetSend("serpent", "normal")
    expect(ataxiaPrioSets.typed).toBeNil(); wait(2)
    hold({ asthma = 18 }, "infernal"); hold(OWN); expect(game.current).toBe("serpent"); expect(ataxiaPrioSets.typed).toBeNil()
  end)
  it("the typed set ends with a login, with the sync's answer and with a line of our own switch; the bash profile keeps its own rule", function()
    local function there() player(); login(); hand("curingset switch infernal"); wait(2); expect(ataxiaPrioSets.typed).toBe("infernal") end
    there(); ataxia_prioLoginStart(); expect(ataxiaPrioSets.typed).toBeNil()
    there(); ataxia_prioSetKnown(); expect(ataxiaPrioSets.typed).toBeNil()
    there(); ataxia_curingSyncSettled("infernal"); expect(ataxiaPrioSets.typed).toBeNil()
    there(); ataxia_prioSwitchSeen("normal", true); expect(ataxiaPrioSets.typed).toBeNil()
    there(); ataxia_curingSync({}); wait(10); expect(ataxiaPrioSets.typed).toBeNil(); expect(game.current).toBe("infernal")
    expect(classDetect.state.currentCuringset).toBe("infernal")
    player(nil, copy(INSTALLED)); login(); ataxia.settings.bashcuring.active = true
    hand("curingset switch infernal"); expect(ataxiaPrioSets.typed).toBeNil()
  end)
  -- 2026-12-25, the second review: the answers come in the order of the commands, and a command can go out between two answers.
  -- `upTo` delivers the queue only as far as the first line with that text.
  local function upTo(text)
    while #game.queue > 0 do
      local l = table.remove(game.queue, 1)
      deliver(l)
      if l:find(text, 1, true) then return end
    end
    error("no line with: " .. text)
  end
  local function own(to) local from = classDetect.state.currentCuringset; classDetect.state.currentCuringset = to; ataxia_switchCuringsetSend(to, from) end
  local function both(infernal) -- on normal, with both sets read
    player(); for aff, v in pairs(infernal) do game.sets.infernal[aff] = v end
    login(); own("infernal"); wait(2); own("normal"); wait(2); game.writes = {}
  end

  it("two switches of ours inside one round trip: the first line is ours, and a swap between the lines belongs to the last set", function()
    both({ impatience = 18, asthma = 17 }); own("infernal"); wait(2)
    own("normal"); own("infernal"); upTo("the normal set.")
    expect(ataxiaPrioSets.typed).toBeNil()
    cured("clumsiness"); expect(#game.writes).toBe(0)
    own("normal"); own("infernal"); upTo("the normal set.")
    ataxia_setAffPrio("impatience", 1); wait(3)
    hold({ impatience = 1 }, "infernal"); expect(ataxiaPrioSets.live.infernal.impatience).toBeTrue()
    expect((ataxiaPrioSets.live.normal or {}).impatience).toBeNil()
    back("impatience"); hold({ impatience = 18, asthma = 17 }, "infernal"); hold(OWN); expect(listPrinted()).toBeFalse()
  end)
  it("while the list of a set is on its way, a cure writes nothing", function()
    both({ impatience = 18 }); own("infernal"); upTo("the infernal set.")
    local function all() for _, aff in ipairs({ "clumsiness", "paralysis", "asthma", "impatience" }) do Algedonic.RestoreSwaps(aff) end end
    all(); expect(#game.writes).toBe(0)
    wait(2); own("normal"); wait(2); serverRun("curingset switch infernal"); pump(); all(); expect(#game.writes).toBe(0)
    -- But a swap of ours that is still up there goes back at once.
    wait(2); own("normal"); wait(2); game.sets.infernal.impatience, ataxiaPrioSets.live.infernal = 1, { impatience = true }
    own("infernal"); upTo("the infernal set."); ataxia_restorePrio("impatience"); expect(#game.writes).toBe(1); hold({ impatience = 18 }, "infernal")
  end)
  it("a swap that waits for a list ends with a switch of ours: it was for the set before", function()
    player(); local _, why = ataxia_sendPrioSwap("curing priority burning 26", false, true); expect(why).toBe("held")
    own("infernal"); wait(3); expect(#game.writes).toBe(0)
    player(); expect(select("#", ataxia_sendPrioSwap("curing priority burning 26"))).toBe(1); wait(3); expect(#game.writes).toBe(0)
  end)
  it("a swap sent before the line of a typed switch stands in the new set: never that set's own value", function()
    both({ impatience = 18 })
    serverRun("curingset switch infernal"); ataxia_setAffPrio("impatience", 1); wait(3)
    hold({ impatience = 1 }, "infernal"); expect(ataxia_defaultPrioAff("impatience")).toBe(18)
    back("impatience"); hold({ impatience = 18 }, "infernal"); hold(OWN)
    -- A set that was never read: its own value is lost, LEVI says so once, and the number typed then counts.
    player(); login(); serverRun("curingset switch infernal"); ataxia_setAffPrio("impatience", 1); wait(3)
    expect(ataxia_defaultPrioAff("impatience")).toBeNil(); expect(said("your own value is not known: impatience 1")).toBeTrue()
    echoes = {}; hand("curingset switch normal"); wait(2); hand("curingset switch infernal"); wait(2); expect(said("not known")).toBeFalse()
    hand("curing priority impatience 16"); swap("impatience", 1); back("impatience"); hold({ impatience = 16 }, "infernal")
  end)
  it("a restore sent before that line: it goes out of the new set again, and the swap in the old one stays known", function()
    both({ impatience = 18 }); swap("impatience", 1); wait(4)
    serverRun("curingset switch infernal"); ataxia_restorePrio("impatience"); wait(3)
    hold({ impatience = 12 }, "infernal"); hold({ impatience = 1 }); expect(ataxiaPrioSets.restoring.normal.impatience).toBeNil()
    expect(ataxia_defaultPrioAff("impatience")).toBe(18); back("impatience"); hold({ impatience = 18 }, "infernal")
    hand("curingset switch normal"); wait(2); back("impatience"); hold(OWN)
  end)
  it("a typed switch, and ours right behind it: ours decides, and the restores that landed in the typed set go out again", function()
    both({ impatience = 18 }); game.sets.serpent = defaults(); swap("impatience", 1)
    serverRun("curingset switch infernal"); own("serpent"); upTo("the infernal set.")
    expect(ataxiaPrioSets.typed).toBeNil(); wait(4)
    hold({ impatience = 12 }, "infernal"); hold({ impatience = 1 }); expect(game.current).toBe("serpent")
    own("infernal"); wait(2); back("impatience"); hold({ impatience = 18 }, "infernal")
    own("normal"); wait(2); back("impatience"); hold(OWN)
  end)
  it("a queued swap that a typed switch drops leaves nothing behind", function()
    both({ impatience = 18 }); ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock, 4
    ataxia_setAffPrio("impatience", 1); expect(#game.writes).toBe(0)
    hand("curingset switch infernal"); wait(2)
    expect((ataxiaPrioSets.live.infernal or {}).impatience).toBeNil(); expect(ataxiaPrioSets.echoes.impatience).toBeNil()
    hold({ impatience = 18 }, "infernal")
  end)
  it("a class set that does not exist: the list names the set we are on, one read, hidden, and the swaps go on", function()
    player(); login(); local n = lists()
    own("druid"); wait(1); expect(game.current).toBe("normal"); expect(ataxiaPrioSets.typed).toBe("normal")
    for _ = 1, 6 do swap("impatience", 1); back("impatience") end
    expect(lists()).toBe(n + 1); expect(listPrinted()).toBeFalse(); hold(OWN)
    own("normal"); wait(2); expect(ataxiaPrioSets.typed).toBeNil(); hold(OWN)
    -- Without the refusal line (it is not known to come each time) the next read says it.
    player(); login(); own("druid"); table.remove(game.queue, 1); wait(5); expect(ataxiaPrioSets.typed).toBe("normal")
    expect(#ataxiaTemp.switchExpect).toBe(0)
  end)
  it("a refused switch with a later one of ours on its way: the later one decides", function()
    both({ impatience = 18 }); own("druid"); own("infernal"); upTo("Affs with priority 26")
    expect(ataxiaPrioSets.typed).toBeNil(); ataxia_setAffPrio("asthma", 1); wait(3)
    hold({ asthma = 1 }, "infernal"); expect(ataxiaPrioSets.live.infernal.asthma).toBeTrue(); hold(OWN)
  end)
  it("the server was moved before this package listened: the first list names the set, hidden, and no other set's value is used", function()
    player(); game.sets.infernal.impatience = 18; game.current = "infernal"
    ataxia_setAffPrio("impatience", 1); wait(3); expect(ataxiaPrioSets.typed).toBe("infernal"); expect(listPrinted()).toBeFalse()
    swap("impatience", 1); back("impatience"); hold({ impatience = 18 }, "infernal"); hold(OWN); expect(lists()).toBe(1)
  end)
  it("a typed switch in the middle of `reset prios` stops it: the set keeps its values, and the rows that did not go keep the player's", function()
    local all = {}; for aff, v in pairs(defaults()) do all[aff] = v == 20 and 21 or 20 end
    player(all); game.sets.infernal = copy(all); login(); ataxia_sendDefaultPrios(); wait(2)
    serverRun("curingset switch infernal"); wait(20)
    hold(all, "infernal")
    hand("curingset switch normal"); wait(2); local done, left = 0, 0
    for aff in pairs(all) do
      if game.sets.normal[aff] == ours(aff) then done = done + 1 else left = left + 1 end
      expect(aff .. " " .. ataxia_defaultPrioAff(aff)).toBe(aff .. " " .. game.sets.normal[aff])
    end
    expect(done >= 40).toBeTrue(); expect(left > 20).toBeTrue()
  end)
  it("a swap that `reset prios` or the player's own number ends is over: the next number typed counts", function()
    player(); login(); swap("impatience", 1); ataxia_sendDefaultPrios(); wait(15)
    expect(ataxiaPrioSets.live.normal.impatience).toBeNil()
    hand("curing priority impatience 9"); cured("clumsiness"); hold({ impatience = 9 })
    swap("impatience", 1); hand("curing priority impatience 9"); hand("curing priority impatience 8"); cured("clumsiness"); hold({ impatience = 8 })
  end)
  it("`reset prios` on another set than normal: that set's rows, and normal keeps the player's", function()
    both({ impatience = 18 }); own("infernal"); wait(2); ataxia_sendDefaultPrios(); wait(15)
    expect(ataxia_defaultPrioAff("impatience")).toBe(ours("impatience")); expect(ataxiaPrioSets.baseline.normal.impatience).toBe(12)
    own("normal"); wait(2)
    expect(ataxia_defaultPrioAff("impatience")).toBe(12); hold(OWN)
  end)
  it("a switch line names a set, so it exists: made by hand after the list was read", function()
    player(); login(); expect(ataxia_curingsetHas("serpent")).toBeFalse()
    game.sets.serpent = defaults(); hand("curingset switch serpent"); expect(ataxia_curingsetHas("serpent")).toBeTrue()
  end)
  it("a typed switch to the bash set with the profile off: nothing of ours goes in; the sync's own visits are no typed switch", function()
    player(nil, copy(INSTALLED)); login()
    hand("curingset switch bash"); wait(2); game.writes = {}
    swap("impatience", 1); cured("clumsiness", "paralysis"); expect(#game.writes).toBe(0)
    hand("curingset switch normal"); wait(2); swap("impatience", 1); hold({ impatience = 1 }); back("impatience"); hold(OWN)
    -- The server stood on it before this package listened: the list says so, and a cure writes nothing into it.
    player(nil, copy(INSTALLED)); game.current = "bash"; game.sets.bash.impatience, game.sets.bash.paralysis = 19, 18
    ataxia_setAffPrio("aeon", 1); wait(3); expect(ataxiaPrioSets.typed).toBe("bash")
    cured("clumsiness", "paralysis", "impatience"); expect(#game.writes).toBe(0); hand("curingset switch normal"); wait(2)
    ataxia_curingSync({ force = true })
    for _ = 1, 100 do wait(0.1); expect(ataxiaPrioSets.typed).toBeNil() end
    expect(switchedTo("bash")).toBeTrue(); expect(game.current).toBe("normal"); cured("clumsiness"); hold(OWN)
  end)
  -- The third review, 2026-12-25.
  it("a typed switch to the same set right before ours, with a swap up: each set keeps its own values", function()
    both({ impatience = 18 }); swap("impatience", 1); wait(4)
    serverRun("curingset switch infernal"); own("infernal"); wait(5)
    expect(ataxiaPrioSets.live.infernal.impatience).toBeTrue() -- the restore of normal's 12 was carried out here
    expect(ataxiaPrioSets.live.normal.impatience).toBeTrue()   -- and normal's swap is still up
    cured("impatience"); hold({ impatience = 18 }, "infernal")
    own("normal"); wait(5); cured("impatience"); hold(OWN)
    expect(ataxiaPrioSets.baseline.normal.impatience).toBe(12); expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18)
    -- The way home, the same.
    both({ paralysis = 17 }); own("infernal"); wait(3); swap("paralysis", 1); wait(4)
    serverRun("curingset switch normal"); own("normal"); wait(5); cured("paralysis"); hold(OWN)
    own("infernal"); wait(4); cured("paralysis"); hold({ paralysis = 17 }, "infernal")
    -- A restore sent before the typed switch and one after it have the same number: the first line is the first one's.
    both({ paralysis = 17 }); game.sets.serpent = defaults(); ataxia_setAffPrio("paralysis", 1); ataxia_restorePrio("paralysis")
    serverRun("curingset switch infernal"); own("serpent"); wait(6)
    own("infernal"); wait(4); cured("paralysis"); hold({ paralysis = 17 }, "infernal"); hold(OWN)
  end)
  it("the restores that left with our switch are refused (787): the switch line is ours all the same", function()
    both({ impatience = 18 }); swap("impatience", 1); wait(4); game.reapplied = 0
    game.ignore = { impatience = true }; queueLine("You have exceeded the spam threshold for curing priority. Please see Announce #5450 for details.")
    ataxia_switchCuringsetSend("infernal", "normal"); classDetect.state.currentCuringset = "infernal"; pump()
    expect(game.reapplied).toBe(0); expect((ataxiaPrioSets.live.infernal or {}).impatience).toBeNil()
    -- One of two restores gets no line: the other one's answer is enough.
    both({ impatience = 18 }); swap("impatience", 1); swap("asthma", 1); wait(4); game.reapplied = 0
    game.ignore = { impatience = true }; own("infernal"); pump()
    expect(game.reapplied).toBe(0); expect((ataxiaPrioSets.live.infernal or {}).impatience).toBeNil()
  end)
  -- The re-check of the third review: an expected line that never came took the answer of the batch.
  it("a refused restore, and then our switch to a set that was not read yet: that set keeps the player's value", function()
    for _, again in ipairs({ "restore refused", "and a new swap after it", "lost with no line" }) do
      player(); game.current = "infernal"; game.sets.infernal.impatience = 18; login(); swap("impatience", 1)
      if again == "lost with no line" then game.ignore = { impatience = true } else game.spam = true end
      ataxia_restorePrio("impatience"); wait(2); game.spam, game.ignore = nil, nil
      if again == "and a new swap after it" then swap("impatience", 2) end
      if again == "lost with no line" then wait(10) end
      game.reapplied = 0; own("normal"); wait(5); expect(again .. game.reapplied).toBe(again .. 0)
      expect(ataxiaPrioSets.baseline.normal.impatience).toBe(12); expect((ataxiaPrioSets.live.normal or {}).impatience).toBeNil()
      cured("clumsiness", "impatience"); hold(OWN); hold({ impatience = 18 }, "infernal")
    end
    -- A refused swap just before a typed switch to a set that was not read: the value there is none that we wrote.
    player(); game.sets.infernal.impatience = 18; login(); game.spam = true; swap("impatience", 1); game.spam = nil
    hand("curingset switch infernal"); wait(4); expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18)
    expect(said("your own value is not known")).toBeFalse()
  end)
  it("a list that the player types stands for ours while a swap is on its way: the swap is not the set's own value", function()
    both({ impatience = 18 }); hand("curingset switch infernal"); wait(1); ataxiaPrioSets.pending = {}
    serverRun("curing priority list"); ataxia_setAffPrio("impatience", 1); ataxia_prioReadNow(); wait(5)
    expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18); cured("impatience"); hold({ impatience = 18 }, "infernal")
  end)
  it("a mark with no swap behind it ends at the next list, so a typed number stays", function()
    player({}); login(); ataxiaPrioSets.live.normal = { impatience = true }; login() -- an older package left it
    hand("curing priority impatience 12"); cured("clumsiness"); hold({ impatience = 12 })
    player(); login(); game.spam = true; swap("impatience", 1); game.spam = nil; login() -- the game refused the swap
    hand("curing priority impatience 11"); cured("clumsiness"); hold({ impatience = 11 })
    both({ impatience = 18 }); ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock, 4
    ataxia_setAffPrio("impatience", 1); hand("curingset switch infernal") -- it was still in our queue
    expect((ataxiaPrioSets.live.normal or {}).impatience).toBeNil()
  end)
  it("a swap that is up, or on its way, keeps its mark at a list; a new link ends the lines of the old one", function()
    player(); login(); swap("impatience", 1); login(); expect(ataxiaPrioSets.live.normal.impatience).toBeTrue()
    back("impatience"); hold(OWN)
    ataxia_prioReadNow(); ataxia_setAffPrio("impatience", 1); upTo("Your affliction curing priorities") -- the list still shows 12
    expect(#ataxiaPrioSets.echoes.impatience).toBe(1); ataxiaPrioSets.sentAt.impatience = 0 -- its line is due, however old
    upTo("Affs with priority 26"); expect(ataxiaPrioSets.live.normal.impatience).toBeTrue()
    wait(2); expect(ataxiaPrioSets.live.normal.impatience).toBeTrue(); back("impatience"); hold(OWN)
    game.linkDown = true; ataxia_setAffPrio("impatience", 1); game.linkDown = nil
    ataxia_prioSetsReset(); expect(#ataxiaPrioSets.echoes.impatience).toBe(1) -- a new package on the same link: the line can come
    ataxia_prioSetsReset("sysConnectionEvent"); expect(ataxiaPrioSets.echoes.impatience).toBeNil()
  end)
  it("our swap in a set whose own value we never saw keeps its mark when we leave that set", function()
    player(); game.sets.infernal.impatience = 18; login()
    serverRun("curingset switch infernal"); ataxia_setAffPrio("impatience", 1); wait(4)
    own("normal"); wait(5); own("infernal"); wait(5)
    expect(ataxiaPrioSets.live.infernal.impatience).toBeTrue(); expect(ataxiaPrioSets.baseline.infernal.impatience).toBeNil()
  end)
  it("a number typed while the sync writes other rows of normal is the player's", function()
    player({}); for set in pairs(game.sets) do if set ~= "normal" then game.sets[set] = nil end end
    login(); untouched()
    for aff in pairs(defaults()) do if aff ~= "impatience" then game.sets.normal[aff] = 24; ataxia_curingSyncSettings().base.normal[aff] = 24 end end
    classDetect.validCuringsets = { normal = true }
    ataxia_curingSync({ mode = "apply", set = "normal" }); for _ = 1, 60 do if #game.writes > 0 then break end advance(0.1); if #game.writes == 0 then pump() end end
    expect(#game.writes).toBe(1); serverRun("curing priority impatience 9"); wait(20); expect(said("SYNC DONE")).toBeTrue()
    expect(#game.writes > 2).toBeTrue(); cured("clumsiness"); hold({ impatience = 9 })
  end)
  it("a switch typed while the sync writes another set ends the run, and we follow it", function()
    player(nil, copy(INSTALLED)); game.sets.infernal.impatience = 18; login()
    for aff in pairs(ataxia_bashCuringPrios()) do game.sets.bash[aff] = 20 end; untouched()
    local was = copy(game.sets.infernal)
    ataxia_curingSync({}); for _ = 1, 200 do if game.current == "bash" and #writesTo("bash") > 0 then break end wait(0.1) end
    expect(game.current).toBe("bash"); hand("curingset switch infernal"); wait(10)
    local n = 0; for aff, v in pairs(was) do if game.sets.infernal[aff] ~= v then n = n + 1 end end
    expect(n).toBe(0); expect(game.current).toBe("infernal"); expect(ataxiaPrioSets.typed).toBe("infernal")
    expect(ataxiaPrioSets.unknown).toBeNil(); expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18)
    expect(said("you switched the curing set to infernal meanwhile")).toBeTrue(); expect(ataxia_curingSyncBusy()).toBeFalse()
    -- The set that the run stands on, typed; and a line that comes while a switch of the run is on its way.
    player(nil, copy(INSTALLED)); login(); for aff in pairs(ataxia_bashCuringPrios()) do game.sets.bash[aff] = 20 end; untouched()
    ataxia_curingSync({}); for _ = 1, 200 do if #writesTo("bash") > 0 then break end wait(0.1) end
    hand("curingset switch bash"); expect(ataxia_curingSyncBusy()).toBeTrue()
    ataxia_expectSwitch("normal"); ataxia_prioSwitchSeen("infernal", false); expect(ataxia_curingSyncBusy()).toBeTrue()
    ataxiaTemp.switchExpect = nil; wait(25); expect(said("SYNC DONE")).toBeTrue(); expect(game.current).toBe("normal")
    local aff = next(ataxia_bashCuringPrios()); expect(ataxiaPrioSets.baseline.bash[aff]).toBe(game.sets.bash[aff]) -- what it wrote there, not what it read
  end)
  it("a switch typed during a hunt: the bash set's values do not go into that set, and come back at the next hunt", function()
    local MINE = { burning = 17, burning4 = 16, burning5 = 15 }
    player(MINE, copy(INSTALLED)); login(); ataxia.settings.bashcuring.enabled = true
    ataxia_curingsetRefresh(function() end); wait(2); ataxia_bashProfileOn(); wait(3)
    expect(ataxia.settings.bashcuring.away).toBeNil() -- our own switch is no typed one
    ataxia_bashProfileOff(); wait(5); serverRun("curingset switch infernal"); ataxia_bashProfileOn(); upTo("using the infernal set")
    expect(ataxia.settings.bashcuring.away).toBeNil(); pump(); expect(game.current).toBe("bash"); wait(3) -- typed just before ours
    local bash = game.sets.bash.burning
    ataxia_bashSetSwap({ "burning", "burning4", "burning5" }, 26); wait(2); expect(game.sets.bash.burning).toBe(26)
    hand("curingset switch normal"); wait(3); ataxia_bashProfileOff(); wait(5); hold(MINE)
    ataxia_bashProfileOn(); wait(5); expect(game.sets.bash.burning).toBe(bash)
    -- The same, and then a switch of classDetect during the hunt.
    ataxia_bashSetSwap({ "burning", "burning4", "burning5" }, 26); wait(2); game.sets.infernal.burning = 11
    hand("curingset switch infernal"); wait(3); own("normal"); wait(3)
    hold({ burning = 11 }, "infernal"); hold(MINE); expect((ataxia.settings.bashcuring.swaps or {}).burning ~= nil).toBeTrue()
  end)
  it("only the restore is on its way when the player's switch is carried out, long after the swap: it stands in the new set", function()
    both({ impatience = 18 }); swap("impatience", 1); wait(12)
    serverRun("curingset switch infernal"); ataxia_restorePrio("impatience"); wait(5)
    expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18); cured("impatience"); hold({ impatience = 18 }, "infernal")
    own("normal"); wait(5); cured("impatience"); hold(OWN)
  end)
  it("lag of 4 s: a swap behind a typed switch is not that set's own value", function()
    both({ impatience = 18 }); serverRun("curingset switch infernal"); ataxia_setAffPrio("impatience", 1)
    for _ = 1, 40 do advance(0.1) end; wait(4)
    expect(ataxiaPrioSets.baseline.infernal.impatience).toBe(18); cured("impatience"); hold({ impatience = 18 }, "infernal"); hold(OWN)
  end)
  it("the line of a restore that was carried out in another set does not end the mark of a swap", function()
    both({ impatience = 18 }); game.sets.serpent = defaults(); swap("impatience", 1)
    serverRun("curingset switch infernal"); own("serpent"); own("normal"); wait(6)
    expect(ataxiaPrioSets.baseline.normal.impatience).toBe(12)
    if game.sets.normal.impatience ~= 12 then expect(ataxiaPrioSets.live.normal.impatience).toBeTrue() end
    ataxiaPrioSets.live.normal = { impatience = true }; ataxiaPrioSets.echoes.impatience = { { value = 12, landed = true } }
    ataxia_prioTuned("impatience", 12); expect(ataxiaPrioSets.live.normal.impatience).toBeTrue()
  end)
  it("a restore that comes while the swap is still on its way goes out", function()
    player(); login(); ataxia_setAffPrio("paralysis", 25); expect(ataxia_getPrio("paralysis")).toBe(9)
    ataxia_restorePrio("paralysis"); wait(3); hold(OWN); expect(#game.writes).toBe(2)
    cured("paralysis"); expect(#game.writes).toBe(2)
    player(); login(); ataxia_setAffPrio("paralysis", 25); ataxia_restorePrio("paralysis"); advance(1.2) -- no answer yet
    ataxia_restorePrio("paralysis"); expect(#game.writes).toBe(2); wait(3); hold(OWN)
  end)
  it("a held swap is not lost when the list names another set", function()
    player(); game.current = "infernal"; game.sets.infernal.burning = 17
    ataxia_sendPrioSwap("curing priority burning 26", false, true); wait(4)
    hold({ burning = 26 }, "infernal"); expect(ataxiaPrioSets.typed).toBe("infernal"); expect(ataxia_defaultPrioAff("burning")).toBe(17)
  end)
  it("a set made by hand: the list is asked for again, once, hidden; without a list nothing is asked", function()
    player(); login(); expect(ataxia_curingsetHas("serpent")).toBeFalse()
    game.sets.serpent = defaults(); ataxia_defenceSent("curingset new serpent"); wait(2); ataxia_defenceSent("curingset new druid"); wait(6)
    expect(ataxia_curingsetHas("serpent")).toBeTrue(); expect(ataxia_curingsetHas("druid")).toBeFalse() -- the game did not make that one
    local n = 0; for _, c in ipairs(game.commands) do if c == "curingset list" then n = n + 1 end end
    expect(n).toBe(2); expect(table.concat(printed, " "):find("allowed 22", 1, true)).toBeNil()
    game.commands = {}; ataxia_defenceSent("curingset new monk"); advance(2.9); local got; ataxia_curingsetRefresh(function(cs) got = cs or "nothing" end)
    advance(0.2); pump(); advance(0.1); expect(type(got)).toBe("table"); expect(got.set.serpent).toBe(1); expect(#game.commands).toBe(1) -- it joins a list on its way
    player(); ataxia.curingsets.at = nil; game.commands = {}; ataxia_defenceSent("curingset new x"); wait(5); expect(#game.commands).toBe(0)
  end)
  it("our switch to a set that does not exist, and then a hunt: the way back leads to the set that we were on", function()
    player(nil, copy(INSTALLED)); login(); ataxia.settings.bashcuring.enabled = true
    own("druid"); wait(3); expect(ataxiaPrioSets.typed).toBe("normal"); classDetect.state.attackerClass = nil
    ataxia_bashProfileOn(); wait(3); expect(ataxia.settings.bashcuring.restoreTo).toBe("normal")
    ataxia_bashProfileOff(); wait(12); expect(game.current).toBe("normal"); expect(ataxiaPrioSets.unknown).toBeNil()
  end)
  it("the bash profile holds the server: the table answers, a line there changes nothing on normal", function()
    player(nil, copy(INSTALLED)); login()
    ataxia.settings.bashcuring.active, game.current = true, "bash"
    expect(ataxia_defaultPrioAff("impatience")).toBe(ours("impatience"))
    hand("curing priority impatience 19")
    ataxia.settings.bashcuring.active, game.current = false, "normal"
    expect(ataxia_defaultPrioAff("impatience")).toBe(12)
  end)
  it("`syl` parks both damaged legs as a swap, and `syll` puts the player's values back", function()
    player({ damagedleftleg = 11, damagedrightleg = 10 })
    local alias = assert((loadstring or load)(read("src_new/aliases/levi_ataxia/for_levi/levi_062424/defence/001_Sylvan.lua"):match("%]%]%-%-\r?\n(.*)$")))
    local function typed(word) matches = { word, word:sub(3) }; alias(); wait(2) end
    matches = { "syl", "l" }; alias(); expect(#game.writes).toBe(0); expect(said("parked as soon as they are")).toBeTrue()
    wait(2); hold({ damagedleftleg = 26, damagedrightleg = 26 })
    expect(ataxia_defaultPrioAff("damagedleftleg")).toBe(11)
    typed("syll"); hold({ damagedleftleg = 11, damagedrightleg = 10 })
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
