--- test_prompt_cost_2026_12_22.lua -- work that stood in the line path, moved out of it (v4.7.810):
---   * basher/007: the non-crit hits wait in memory and one transaction writes them;
---   * windows/001: several requests to draw the Limb Counter in one packet make one draw;
---   * mnemosyne/021: the cape's save leaves the name database out;
---   * rift/002-004 and trigger clean-up/005: one OUTR is counted once, whichever source comes first.
--- Real scripts and real triggers run here. The database is a stand-in with the rules of Mudlet's DB.lua (read in
--- 4.19.1 and 5.1.2): a write commits itself unless _begin holds it back, and only a commit reaches `disk`.
--- Every global that this file changes is put back at the end.

local before = {}
for k, v in pairs(_G) do before[k] = v end

local A = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local MOB = A .. "basher/007_Mob_Damage_DB.lua"
local EVENTS = "src_new/tests/mudlet_events.lua"

local ok, err = pcall(function()

local clock, timers, said, E

local function copy(rows)
  local out = {}
  for i, r in ipairs(rows) do
    local c = {}
    for k, v in pairs(r) do c[k] = v end
    out[i] = c
  end
  return out
end

-- The stand-in. opts: old = true (4.19.1: _begin, _commit and _end answer nothing), noTx = true (no such functions).
local function fakeDb(rows, opts)
  opts = opts or {}
  local F = { disk = copy(rows or {}), work = copy(rows or {}), auto = true, fetches = 0, writes = 0, commits = 0 }
  local FIELDS = { class = true, stat = true, mob = true, area = true, min_damage = true, max_damage = true,
    hit_count = true, when = true }
  local sheet = setmetatable({}, { __index = function(_, k)
    assert(FIELDS[k], "no field " .. tostring(k))
    return k
  end })
  local function commit() F.commits = F.commits + 1; F.disk = copy(F.work) end
  local function wrote() F.writes = F.writes + 1; if F.auto or F.noTransaction then commit() end end
  local function failing() return F.failAt and F.writes + 1 == F.failAt end
  local T = {}
  local answer = not opts.old and true or nil
  if not opts.noTx then
    function T:_begin() F.auto = false; return answer end
    function T:_commit()
      local ok, why = db.__conn.store:commit()
      if opts.old then return nil end -- 4.19 drops the answer
      return ok or false, why
    end
    function T:_rollback() F.work = copy(F.disk); return answer end
    function T:_end() F.auto = true; return answer end
  end
  T._db_name = "store"
  -- LuaSQL's connection: each call answers true, or nil and the reason
  db = { Database = T, __conn = { store = {
    commit = function()
      if F.noTransaction then return nil, "cannot commit - no transaction is active" end
      if F.lostCommit then -- a disk fault: SQLite takes everything back and the transaction is gone
        F.lostCommit, F.noTransaction, F.work = nil, true, copy(F.disk)
        return nil, "disk I/O error"
      end
      if F.refuseCommit then return nil, "database is locked" end
      commit()
      return true
    end,
    rollback = function()
      if F.noTransaction then return nil, "cannot rollback - no transaction is active" end
      F.work = copy(F.disk)
      return true
    end,
    setautocommit = function(_, on) if on == false then F.noTransaction, F.reopened = nil, true end return true end,
  } } }
  function db:create() if F.closed then error("could not open the database file", 0) end end
  function db:get_database()
    return setmetatable({ hits = sheet }, { __index = function(_, k)
      return assert(T[k], "Attempt to access sheet '" .. k .. "'")
    end })
  end
  function db:eq(f, v) return function(r) return r[f] == tostring(v) end end
  function db:like(f, v)
    v = v:gsub("%%", ""):lower()
    return function(r) return r[f]:lower():find(v, 1, true) ~= nil end
  end
  function db:AND(...)
    local all = { ... }
    return function(r) for _, f in ipairs(all) do if not f(r) then return false end end return true end
  end
  function db:OR(a, b) return function(r) return a(r) or b(r) end end
  function db:fetch(_, q)
    F.fetches = F.fetches + 1
    if F.unreadable then return nil end
    local out = {}
    for _, r in ipairs(F.work) do if not q or q(r) then out[#out + 1] = r end end
    return copy(out)
  end
  function db:update(_, t)
    if failing() then error("disk I/O error", 0) end
    for _, r in ipairs(F.work) do
      if r._row_id == t._row_id then for k, v in pairs(t) do r[k] = k == "_row_id" and v or tostring(v) end end
    end
    wrote()
  end
  function db:add(_, t)
    if failing() then return nil, "disk I/O error" end
    local r, top = {}, 0
    for k, v in pairs(t) do r[k] = tostring(v) end
    for _, x in ipairs(F.work) do top = math.max(top, x._row_id) end
    r._row_id = top + 1
    F.work[#F.work + 1] = r
    wrote()
    return true
  end
  function db:delete(_, q)
    if F.failDelete then error("disk I/O error", 0) end
    local keep = {}
    for _, r in ipairs(F.work) do if q ~= true and r._row_id ~= q then keep[#keep + 1] = r end end
    F.work = keep
    wrote()
  end
  return F
end

local function row(id, class, stat, mob, min, max, n)
  return { _row_id = id, class = class, stat = stat, mob = mob, area = "Old", min_damage = tostring(min),
    max_damage = tostring(max), hit_count = tostring(n), when = "1" }
end
local function onDisk(F, mob, stat)
  local found = {}
  for _, r in ipairs(F.disk) do if r.mob == mob and (not stat or r.stat == stat) then found[#found + 1] = r end end
  return found[1], #found
end

local function world()
  clock, timers, said = 1000, {}, {}
  E = dofile(EVENTS).new()
  registerAnonymousEventHandler, killAnonymousEventHandler, raiseEvent = E.register, E.kill, E.raise
  showHandlerError = function(ev, e) error(ev .. ": " .. tostring(e), 0) end
  getEpoch = function() return clock end
  local lastId = 0
  tempTimer = function(d, f) lastId = lastId + 1; timers[lastId] = { d = d, f = f }; return lastId end
  killTimer = function(id) local had = timers[id] ~= nil; timers[id] = nil; return had end
  ataxiaEcho = function(t) said[#said + 1] = t end
  cecho = function(t) said[#said + 1] = t end
  ataxiaTemp = {}
  ataxia = { data = { char = { str = "18", int = "12" } }, settings = {}, afflictions = {}, vitals = {} }
  ataxiaBasher = { enabled = true }
  ataxiaBasher_areaKey = function() return gmcp.Room.Info.area end
  gmcp = { Char = { Status = { class = "Runewarden" }, Items = {} }, Room = { Info = { area = "Annwyn" } } }
  secondTarget = "a rat"
end
local function fire()
  local now = timers
  timers = {}
  for _, t in pairs(now) do if type(t.f) == "string" then loadstring(t.f)() else t.f() end end
end
local function count(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
local function hit(amount, mob) if mob then secondTarget = mob end; ataxia.data.db.recordMobDamage(amount) end

describe("mob damage: the hits wait in memory", function()
  it("a hit in the line trigger asks nothing of the database, and one timer of 30 s runs", function()
    world(); local F = fakeDb(); dofile(MOB)
    bashStats = { lastHitWasCrit = false }
    ataxiaWades, ataxiaAttackDps, ataxiaTargetPrio, ataxiaBasher_magiSurgeHit = nil, nil, nil, nil
    bashStats_recordDamage, ataxiaBasher_rageProbeHit, ataxiaBasher_bardBackHit = nil, nil, nil
    for i = 1, 40 do
      secondTarget = "rat " .. (i % 4)
      matches = { "", tostring(100 + i), "cutting" }
      dofile(TRIG .. "350_Damage_Dealt.lua")
    end
    bashStats.lastHitWasCrit = true -- a crit is not recorded
    matches = { "", "9999", "cutting" }
    dofile(TRIG .. "350_Damage_Dealt.lua")
    expect(F.fetches + F.writes + F.commits).toBe(0)
    expect(count(timers)).toBe(1)
    for _, t in pairs(timers) do expect(t.d).toBe(30) end
    fire()
    expect(F.commits).toBe(1)
    expect(#F.disk).toBe(4)
    local r = onDisk(F, "rat 1")
    expect(r.min_damage).toBe("101"); expect(r.max_damage).toBe("137"); expect(r.hit_count).toBe("10")
    expect(count(timers)).toBe(0)
    expect(F.auto).toBeTrue()
  end)

  it("the hits join the row that is there, and the other rows stay as they were", function()
    world()
    local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 50, 90, 7), row(2, "Magi", "int 12", "a rat", 1, 2, 3) })
    dofile(MOB); hit(40); hit(95); clock = 1010; hit(60)
    ataxia.data.db.flushMobDamage()
    expect(#F.disk).toBe(2)
    expect(F.disk[1].min_damage).toBe("40"); expect(F.disk[1].max_damage).toBe("95")
    expect(F.disk[1].hit_count).toBe("10"); expect(F.disk[1].when).toBe("1010"); expect(F.disk[1].area).toBe("Annwyn")
    expect(F.disk[2].hit_count).toBe("3"); expect(F.disk[2].area).toBe("Old")
  end)

  it("the area, the class and the stat are those of the hit, not of the flush", function()
    world(); local F = fakeDb(); dofile(MOB); hit(10)
    gmcp.Room.Info.area, gmcp.Char.Status.class, ataxia.data.char.str = "Moghedu", "Magi", "20"
    fire()
    expect(F.disk[1].area).toBe("Annwyn"); expect(F.disk[1].class).toBe("Runewarden"); expect(F.disk[1].stat).toBe("str 18")
  end)

  for _, event in ipairs({ "basher disabled", "sysDisconnectionEvent", "sysExitEvent" }) do
    it(event .. " writes them and ends the timer", function()
      world(); local F = fakeDb(); dofile(MOB); hit(10); hit(12)
      raiseEvent(event)
      expect(onDisk(F, "a rat").hit_count).toBe("2")
      expect(count(timers)).toBe(0)
      raiseEvent(event) -- nothing waits: the database is not asked
      expect(F.commits).toBe(1); expect(F.fetches).toBe(1)
    end)
  end

  it("a reload keeps the hits, counts them once and leaves one timer and one handler", function()
    world(); local F = fakeDb(); dofile(MOB); hit(10)
    dofile(MOB); dofile(MOB); hit(11)
    expect(count(timers)).toBe(1)
    raiseEvent("basher disabled")
    expect(onDisk(F, "a rat").hit_count).toBe("2")
    fire()
    expect(onDisk(F, "a rat").hit_count).toBe("2")
    expect(F.fetches).toBe(1)
  end)

  it("a reload after the timer was lost starts it again", function()
    world(); local F = fakeDb(); dofile(MOB); hit(10)
    timers = {}
    dofile(MOB)
    expect(count(timers)).toBe(1)
    fire()
    expect(onDisk(F, "a rat").hit_count).toBe("1")
  end)
end)

describe("mob damage: a flush that fails loses nothing and counts nothing twice", function()
  for _, old in ipairs({ true, false }) do
    it("an error at the second row takes the first back (" .. (old and "4.19" or "5.1") .. ")", function()
      world()
      local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 50, 90, 7) }, { old = old })
      dofile(MOB); hit(60, "a rat"); hit(70, "a crow"); hit(80, "a crow")
      F.failAt = 2
      ataxia.data.db.flushMobDamage()
      expect(F.auto).toBeTrue() -- else no later write of the session is committed
      expect(#F.disk).toBe(1); expect(F.disk[1].hit_count).toBe("7")
      expect(#said).toBe(1); expect(said[1]).toContain("3 hits are not saved yet (disk I/O error)")
      expect(count(timers)).toBe(0) -- no timer asks a broken database again and again
      ataxia.data.db.flushMobDamage()
      F.failAt = nil
      hit(75, "a crow")
      expect(count(timers)).toBe(1)
      fire()
      expect(onDisk(F, "a rat").hit_count).toBe("8")
      expect(onDisk(F, "a crow").hit_count).toBe("3")
      expect(#F.disk).toBe(2)
    end)
  end

  it("it is said once until a flush works", function()
    world(); local F = fakeDb(); dofile(MOB); hit(60)
    F.refuseCommit = true
    ataxia.data.db.flushMobDamage(); raiseEvent("basher disabled"); ataxia.data.db.flushMobDamage()
    expect(#said).toBe(1)
    F.refuseCommit = nil
    ataxia.data.db.flushMobDamage()
    expect(onDisk(F, "a rat").hit_count).toBe("1")
    F.refuseCommit = true
    hit(1); ataxia.data.db.flushMobDamage()
    expect(#said).toBe(2)
  end)

  -- Mudlet 4.19's _commit answers nothing, refused or not. Break-back: the question to the connection removed (basher/007).
  for _, old in ipairs({ false, true }) do
    local where = old and " (4.19)" or ""
    it("a commit that the database refuses keeps the hits" .. where, function()
      world(); local F = fakeDb(nil, { old = old }); dofile(MOB); hit(60)
      F.refuseCommit = true
      ataxia.data.db.flushMobDamage()
      expect(#F.disk).toBe(0); expect(#F.work).toBe(0); expect(F.auto).toBeTrue()
      expect(said[#said]).toContain("database is locked")
      F.refuseCommit = nil
      ataxia.data.db.flushMobDamage()
      expect(#F.disk).toBe(1); expect(F.disk[1].hit_count).toBe("1")
    end)
    -- Break-back: the "no transaction is active" branch removed: the hits stay and are added again.
    it("no transaction is open any more: the writes saved themselves and count once" .. where, function()
      world(); local F = fakeDb(nil, { old = old }); dofile(MOB); hit(60)
      F.noTransaction = true
      ataxia.data.db.flushMobDamage()
      expect(F.reopened).toBeTrue()
      ataxia.data.db.flushMobDamage()
      expect(#F.disk).toBe(1); expect(F.disk[1].hit_count).toBe("1")
    end)
    -- Break-back: `store:_commit()` before the connection's commit: "no transaction" is then read as saved.
    it("a disk fault at the commit takes the rows back: the hits stay, and a transaction is open again" .. where, function()
      world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 5, 9, 7) }, { old = old }); dofile(MOB); hit(60)
      F.lostCommit = true
      local n = #said
      ataxia.data.db.flushMobDamage()
      expect(#said).toBe(n + 1); expect(said[#said]).toContain("disk I/O error")
      expect(F.disk[1].hit_count).toBe("7")
      expect(F.reopened).toBeTrue()
      ataxia.data.db.flushMobDamage()
      expect(F.disk[1].hit_count).toBe("8")
    end)
    it("a delete and a reset whose commit is refused change nothing and say so" .. where, function()
      world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 5, 9, 7) }, { old = old }); dofile(MOB)
      F.refuseCommit = true
      local n = #said
      ataxia.data.db.deleteMobDamage("rat")
      expect(#F.disk).toBe(1); expect(#F.work).toBe(1); expect(#said > n).toBeTrue()
      expect(said[#said]).toContain("database is locked")
      ataxia.data.db.resetMobDamage()
      expect(#F.disk).toBe(1); expect(#F.work).toBe(1)
      expect(said[#said]).toContain("not cleared: database is locked")
    end)
  end

  it("rows that cannot be read are no reason for a second row", function()
    world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 50, 90, 7) }); dofile(MOB); hit(60)
    F.unreadable = true
    ataxia.data.db.flushMobDamage()
    F.unreadable = nil
    ataxia.data.db.flushMobDamage()
    expect(#F.disk).toBe(1); expect(F.disk[1].hit_count).toBe("8")
  end)

  it("with no transaction functions each row commits itself, and a written one is not written again", function()
    world(); local F = fakeDb({}, { noTx = true }); dofile(MOB)
    hit(60, "a rat"); hit(70, "a crow")
    F.failAt = 2
    ataxia.data.db.flushMobDamage()
    expect(#F.disk).toBe(1)
    F.failAt = nil
    ataxia.data.db.flushMobDamage()
    expect(#F.disk).toBe(2)
    expect(F.disk[1].hit_count).toBe("1"); expect(F.disk[2].hit_count).toBe("1")
  end)

  it("a database that does not open at load keeps the hits, and the flush tries again", function()
    world(); local F = fakeDb(); F.closed = true; dofile(MOB); hit(60)
    ataxia.data.db.flushMobDamage()
    expect(said[1]).toContain("could not open the database file")
    ataxia.data.db.showMobDamage()
    expect(said[#said]).toContain("the database is not open")
    F.closed = nil
    ataxia.data.db.flushMobDamage()
    expect(#F.disk).toBe(1)
  end)
end)

describe("mob damage: the list, a delete and a reset", function()
  it("the list shows the hits that wait", function()
    world(); fakeDb(); dofile(MOB); hit(4321)
    ataxia.data.db.showMobDamage("rat")
    expect(table.concat(said)).toContain("4321")
  end)

  it("a deleted record does not come back from the hits that wait", function()
    world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a crow", 5, 9, 7) }); dofile(MOB); hit(60, "a rat")
    ataxia.data.db.deleteMobDamage("rat")
    raiseEvent("basher disabled")
    expect(#F.disk).toBe(1); expect(F.disk[1].mob).toBe("a crow")
    expect(said[#said]).toBe("Deleted 1 mob damage records matching: rat")
  end)

  it("a hit after the delete starts a new record", function()
    world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 5, 9, 7) }); dofile(MOB); hit(60)
    ataxia.data.db.deleteMobDamage("rat"); hit(61)
    raiseEvent("basher disabled")
    expect(#F.disk).toBe(1); expect(F.disk[1].hit_count).toBe("1"); expect(F.disk[1].max_damage).toBe("61")
  end)

  it("a delete with hits that cannot be saved deletes nothing and says so", function()
    world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 5, 9, 7) }); dofile(MOB); hit(60)
    F.refuseCommit = true
    ataxia.data.db.deleteMobDamage("rat")
    expect(#F.disk).toBe(1); expect(#F.work).toBe(1)
    expect(said[#said]).toContain("Nothing deleted")
  end)

  it("a reset clears the rows in one commit and the hits that wait", function()
    world(); local F = fakeDb({ row(1, "Magi", "int 1", "a", 5, 9, 7), row(2, "Magi", "int 1", "b", 5, 9, 7) })
    dofile(MOB); hit(60)
    ataxia.data.db.resetMobDamage()
    expect(#F.disk).toBe(0); expect(F.commits).toBe(1); expect(count(timers)).toBe(0)
    raiseEvent("basher disabled")
    expect(#F.disk).toBe(0)
  end)

  it("a reset that fails keeps the rows and the hits, and says so", function()
    world(); local F = fakeDb({ row(1, "Runewarden", "str 18", "a rat", 5, 9, 7) }); dofile(MOB); hit(60)
    F.failDelete = true
    ataxia.data.db.resetMobDamage()
    expect(said[#said]).toContain("not cleared: disk I/O error")
    ataxia.data.db.flushMobDamage()
    expect(F.disk[1].hit_count).toBe("8")
  end)
end)

describe("the cape's save leaves the name database out", function()
  it("each capepick word that saves passes keepNdb", function()
    world()
    local got = {}
    ataxia_saveSettings = function(disp, o) got[#got + 1] = { disp, o } end
    ataxia_decision, leviEcho, ataxiaCape = nil, nil, nil
    registerNamedEventHandler = nil
    dofile(A .. "mnemosyne/021_Death_Cape.lua")
    ataxiaCape.plan = function() end
    for _, word in ipairs({ "off", "at 30", "reset 170", "forget" }) do ataxiaCape.command(word) end
    expect(#got).toBe(4)
    for _, g in ipairs(got) do
      expect(g[1]).toBe(false)
      expect(type(g[2]) == "table" and g[2].keepNdb).toBe(true)
    end
  end)
end)

describe("what we carry: one OUTR counts once", function()
  local sent
  local function rift(keep)
    world()
    sent = {}
    send = function(c) sent[#sent + 1] = c end
    canOutrift = function() return true end
    deleteLine, deleteFull = function() end, function() end
    gmcp.Char.Name = { name = "Tester" }
    target, riftMsgList = "Bob", {}
    ataxia.settings.precache = { plumbum = keep }
    dofile(A .. "rift/002_Precaching_functions.lua")
    dofile(A .. "rift/003_Outrifting_Functions.lua")
    dofile(A .. "rift/004_Gmcp_Rift_Events.lua")
    populate_keepOut()
    ataxiaTemp.outrifted.plumbum = keep
  end
  local function item(kind, name, id)
    gmcp.Char.Items[kind] = { location = "inv", item = { id = tostring(id), name = name } }
    raiseEvent("gmcp.Char.Items." .. kind)
  end
  local function line(n)
    matches = { "", tostring(n), "plumbum", "500" }
    dofile(TRIG .. "clean-up/005_Outrift.lua")
  end
  local function carried() return ataxiaTemp.outrifted.plumbum end
  local ONE = "a plumbum flake"

  -- the server's own OUTR and EAT: one item in, the same item out
  local orders = {
    ["item, line, eaten"] = function(id) item("Add", ONE, id); line(1); item("Remove", ONE, id) end,
    ["line, item, eaten"] = function(id) line(1); item("Add", ONE, id); item("Remove", ONE, id) end,
    ["item, eaten, line"] = function(id) item("Add", ONE, id); item("Remove", ONE, id); line(1) end,
  }
  for name, pair in pairs(orders) do
    it("OUTR and EAT leave the count as it was: " .. name, function()
      rift(3)
      for i = 1, 5 do
        pair(100 + i)
        expect(carried()).toBe(3)
        clock = clock + (i % 2 == 0 and 0.5 or 3); fire(); ataxia_precacheQueue()
      end
      expect(#sent).toBe(0)
    end)
  end

  it("an import while connected keeps the count; a login starts at 0", function()
    rift(3)
    dofile(A .. "rift/003_Outrifting_Functions.lua")
    expect(carried()).toBe(3)
    ataxia_precacheQueue()
    expect(#sent).toBe(0)
    ataxia_resetOutrifted(); fire()
    ataxia_precacheQueue()
    expect(sent[1]).toBe("outr 3 plumbum")
  end)

  it("three plumbum are set once, for the maintainer only, after the load, and his own number stays", function()
    local who, saves, maintainer, save = false, 0, ataxia_isMaintainer, ataxia_saveSettings
    ataxia_isMaintainer = function() return who end
    ataxia_saveSettings = function() saves = saves + 1 end
    local ok, err = pcall(function()
      rift(nil)
      ataxia.loaded, ataxia.settings.precacheOnce = true, nil
      ataxia_precacheOnce()
      expect(ataxia.settings.precache.plumbum).toBeNil()   -- another player
      who, ataxia.loaded = true, nil
      ataxia_precacheOnce()
      expect(ataxia.settings.precache.plumbum).toBeNil()   -- before the load
      ataxia.loaded = true
      ataxia_precacheOnce()
      expect(ataxia.settings.precache.plumbum).toBe(3)
      expect(ataxiaTemp.keepout.plumbum).toBe(3)
      expect(saves).toBe(1)
      ataxia.settings.precache.plumbum = nil               -- `pconfig plumbum 0`
      ataxia_precacheOnce()
      expect(ataxia.settings.precache.plumbum).toBeNil()
      expect(saves).toBe(1)
      ataxia.settings.precacheOnce, ataxia.settings.precache.plumbum = nil, 5
      ataxia_precacheOnce()
      expect(ataxia.settings.precache.plumbum).toBe(5)
    end)
    ataxia_isMaintainer, ataxia_saveSettings = maintainer, save
    if not ok then error(err, 0) end
  end)

  it("an import adds a herb that the old count does not know", function()
    rift(2)
    ataxiaTemp.outrifted.stannum = nil
    dofile(A .. "rift/003_Outrifting_Functions.lua")
    expect(ataxiaTemp.outrifted.stannum).toBe(0)
    expect(carried()).toBe(2)
  end)

  it("an empty rift is asked once in five minutes, and again when some is stored or after an INR ALL", function()
    rift(3)
    ataxiaTemp.outrifted.plumbum = 0
    local function none()
      matches = { "", "plumbum" }
      dofile(TRIG .. "clean-up/017_Rift_Empty.lua")
    end
    local function asks(seconds) -- how many OUTR in this time, with the refusal after each
      local n = #sent
      for _ = 1, seconds / 3 do
        local had = #sent
        clock = clock + 3; fire(); ataxia_precacheQueue()
        if #sent > had then none() end
      end
      return #sent - n
    end
    expect(asks(270)).toBe(1)
    expect(asks(60)).toBe(1)
    matches = { "", "50", "plumbum", "50" }
    dofile(TRIG .. "clean-up/006_Inrift.lua")
    expect(asks(30)).toBe(1)
    ataxia_resetOutrifted()
    expect(asks(30)).toBe(1)
  end)

  it("an item counts by its whole word: a spear is no pear, a sash no ash (v4.7.811)", function()
    rift(3)
    for text, herb in pairs({ ["a plumbum flake"] = "plumbum", ["3 prickly pears"] = "pear", ["some potash"] = "potash",
      ["Some Prickly Ash bark"] = "ash", ["a sileris berry"] = "sileris", ["a goldenseal root"] = "goldenseal",
      ["a barbed spear"] = false, ["a silken sash"] = false, ["a gingerbread man"] = false }) do
      expect(returnHerbName(text)).toBe(herb)
    end
    expect(returnHerbName(nil)).toBe(false)
  end)

  for _, first in ipairs({ "item", "line" }) do
    it("an OUTR of three counts three, with the " .. first .. " first", function()
      rift(3); ataxiaTemp.outrifted.plumbum = 0
      if first == "item" then item("Add", "a group of 3 plumbum flakes", 7); line(3)
      else line(3); item("Add", "a group of 3 plumbum flakes", 7) end
      expect(carried()).toBe(3)
      item("Remove", "a group of 3 plumbum flakes", 7)
      expect(carried()).toBe(0)
    end)

    it("three single items for one line count three, with the " .. first .. " first", function()
      rift(3); ataxiaTemp.outrifted.plumbum = 0
      if first == "line" then line(3) end
      for id = 1, 3 do item("Add", ONE, id) end
      if first == "item" then line(3) end
      expect(carried()).toBe(3)
    end)
  end

  it("two OUTRs in one second count two in each order", function()
    rift(3); ataxiaTemp.outrifted.plumbum = 0
    line(1); line(1); item("Add", ONE, 1); item("Add", ONE, 2)
    expect(carried()).toBe(2)
    item("Add", ONE, 3); item("Add", ONE, 4); line(1); line(1)
    expect(carried()).toBe(4)
  end)

  it("a line with no item, and an item with no line, count; an old note does not swallow the next", function()
    rift(3); ataxiaTemp.outrifted.plumbum = 0
    line(1); expect(carried()).toBe(1)
    clock = clock + 3
    item("Add", ONE, 1); expect(carried()).toBe(2) -- given to us: no line belongs to it
    clock = clock + 3
    line(1); expect(carried()).toBe(3)
  end)

  it("an item that is eaten is asked for again, one of it", function()
    rift(3)
    item("Remove", ONE, 50)
    expect(carried()).toBe(2)
    expect(table.concat(sent, "|")).toBe("outr 1 plumbum")
  end)

  it("INR ALL empties the count and the notes", function()
    rift(3)
    line(1)
    dofile(TRIG .. "clean-up/009_Inr_All.lua")
    expect(carried()).toBe(0)
    item("Add", ONE, 1)
    expect(carried()).toBe(1)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
