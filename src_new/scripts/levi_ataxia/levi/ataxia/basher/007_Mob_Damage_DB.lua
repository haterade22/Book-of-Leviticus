--[[mudlet
type: script
name: Mob Damage DB
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-------------------------------------------------
--           Mob Damage Database                --
--  Tracks non-crit damage per class/stat/mob   --
-------------------------------------------------

ataxia = ataxia or {}
ataxia.data = ataxia.data or {}
ataxia.data.db = ataxia.data.db or {}

-------------------------------------------------
--  The store                                   --
-------------------------------------------------
-- Opened at load; a flush, the list and a delete try again when that failed.
ataxia.data.db.mobdmgdb = nil
local function openDb()
  if ataxia.data.db.mobdmgdb then return ataxia.data.db.mobdmgdb end
  local ok, err = pcall(function()
    db:create("mob_damage_db",
      {
        hits = {
          "class",
          "stat",
          "mob",
          "area",
          "min_damage",
          "max_damage",
          "hit_count",
          "when",
        },
      })
    ataxia.data.db.mobdmgdb = db:get_database("mob_damage_db")
  end)
  if not ok then return nil, tostring(err) end
  return ataxia.data.db.mobdmgdb
end
openDb()

-- Class to primary stat mapping
ataxia.data.classPrimaryStat = {
  ["alchemist"] = "int",
  ["apostate"] = "int",
  ["bard"] = "str",
  ["blademaster"] = "str",
  ["depthswalker"] = "str",
  ["druid"] = "str",
  ["infernal"] = "str",
  -- GALLOWSHUMOUR (AB 2680) "deals damage based on whichever stat is higher between your
  -- intelligence or strength", so Jester has no single primary stat -- the answer depends on
  -- the character. A list means "whichever of these is currently higher" (v4.7.259); keying
  -- every Jester hit under `str` made the per-stat comparison meaningless for an int-built one.
  ["jester"] = { "int", "str" },
  ["magi"] = "int",
  ["monk"] = "str",
  ["occultist"] = "int",
  ["paladin"] = "str",
  ["pariah"] = "int",
  ["priest"] = "int",
  ["psion"] = "int",
  ["runewarden"] = "str",
  ["sentinel"] = "str",
  ["serpent"] = "dex",
  ["shaman"] = "int",
  ["sylvan"] = "int",
  ["unnamable"] = "str",
  ["red dragon"] = "str",
  ["blue dragon"] = "str",
  ["gold dragon"] = "str",
  ["silver dragon"] = "str",
  ["green dragon"] = "str",
  ["black dragon"] = "str",
}

-- Get the primary stat name and value for current class
function ataxia.data.db.getPrimaryStat()
  local class = string.lower(gmcp.Char.Status.class or "")
  local statName = ataxia.data.classPrimaryStat[class] or "str"
  -- A LIST means the class scales off whichever of those stats is higher (Jester's
  -- gallowshumour: "the better of your intellect or strength"). Resolve it against the live
  -- character rather than picking a fixed one, or the DB records the stat that did not matter.
  if type(statName) == "table" then
    local best, bestVal = statName[1], -1
    for _, nm in ipairs(statName) do
      local v = tonumber(ataxia.data.char and ataxia.data.char[nm]) or -1
      if v > bestVal then best, bestVal = nm, v end
    end
    statName = best
  end
  local statValue = "0"
  if statName == "str" then
    statValue = ataxia.data.char.str or "0"
  elseif statName == "dex" then
    statValue = ataxia.data.char.dex or "0"
  elseif statName == "int" then
    statValue = ataxia.data.char.int or "0"
  elseif statName == "con" then
    statValue = ataxia.data.char.con or "0"
  end
  return statName, statValue
end

-------------------------------------------------
--  Hits wait in memory, one flush writes them  --
-------------------------------------------------
-- WHY (v4.7.810). Each non-crit hit was a SELECT over the whole table and an UPDATE with its own commit to the
-- disk, inside the line trigger, with Mudlet stopped for that time: median 6 ms, up to 225 ms, in an area hit once
-- for each denizen. The commit is most of it, so the hits are joined here and written in ONE transaction.
--
-- ataxiaTemp.mobDmg = { hits = { [key] = one line for each class, stat and mob }, timer = id, failSaid = true|nil }
--   hits:     on ataxiaTemp, so a reload or an import keeps them. They end in a flush that worked, or in a reset.
--   timer:    set by the first hit that waits, not moved by later ones. Every flush ends it.
--   failSaid: a flush failed and said so. The next flush that works ends it. After a failure no timer runs until the
--             next hit, so a broken database is not asked for ever.
-- No _row_id is kept: a delete, or another writer, would leave it pointing at a row that is gone.
local FLUSH_EVERY = 30 -- seconds

local function waiting()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.mobDmg
  if type(s) ~= "table" then s = {}; ataxiaTemp.mobDmg = s end
  if type(s.hits) ~= "table" then s.hits = {} end
  return s
end

local function stopTimer(s)
  if s.timer then killTimer(s.timer) end
  s.timer = nil
end

local function startTimer(s)
  if s.timer then return end
  s.timer = tempTimer(FLUSH_EVERY, function()
    waiting().timer = nil
    ataxia.data.db.flushMobDamage()
  end)
end

-- Mudlet's DB.lua: _begin holds the commits back, _commit writes, _rollback takes back.
local function hasTransaction()
  local T = db and db.Database
  return T and T._begin and T._commit and T._rollback and T._end and true or false
end

-- Runs body in one transaction: all of it, or nothing. _end always runs, or no later write of this session would be
-- committed. The commit is the connection's own: _commit of 4.19 drops its answer, and a second question gets the answer of a
-- transaction that is already gone. With no transaction functions, each write commits itself, as it did before.
local function inOneCommit(store, body)
  if not hasTransaction() then return pcall(body) end
  local conn = db.__conn and db.__conn[store._db_name]
  local ok, err = pcall(function()
    local began, why = store:_begin()
    if began == false then error(why, 0) end
    body()
    local done, whyNot
    if conn then
      done, whyNot = conn:commit() -- true, or nil and the reason
      done = done or false
    else
      done, whyNot = store:_commit()
    end
    -- SQLite ended the transaction itself after an earlier fault: each write saved itself, and a retry would count twice.
    if done == false and tostring(whyNot):find("no transaction is active", 1, true) then
      if conn then pcall(conn.setautocommit, conn, false) end -- opens one again
      done = true
    end
    if done == false then error(whyNot or "the commit was refused", 0) end
  end)
  if not ok then
    local okBack, back = pcall(conn and conn.rollback or store._rollback, conn or store)
    -- Refused: the fault ended the transaction. Open one again, or each later write saves itself.
    if conn and not (okBack and back) then pcall(conn.setautocommit, conn, false) end
  end
  pcall(store._end, store)
  return ok, err
end

-- Adds the hits that wait for one class, stat and mob to its row, or makes the row.
local function writeHits(sheet, h)
  local rows = db:fetch(sheet, db:AND(
    db:eq(sheet.class, h.class),
    db:eq(sheet.stat, h.stat),
    db:eq(sheet.mob, h.mob)
  ))
  -- nil is "could not read", not "no row": an add here would make a second row
  if not rows then error("the rows could not be read", 0) end
  local row = rows[1]
  if row then
    db:update(sheet, {
      _row_id = row._row_id,
      min_damage = math.min(tonumber(row.min_damage) or h.min, h.min),
      max_damage = math.max(tonumber(row.max_damage) or h.max, h.max),
      hit_count = (tonumber(row.hit_count) or 0) + h.n,
      area = h.area,
      when = h.when,
    })
  else
    local added, why = db:add(sheet, {
      class = h.class,
      stat = h.stat,
      mob = h.mob,
      area = h.area,
      min_damage = h.min,
      max_damage = h.max,
      hit_count = h.n,
      when = h.when,
    })
    if not added then error(why or "the row was not added", 0) end
  end
end

-- Writes the hits that wait. Answers true, or false and the reason; then the hits are kept. `tell == true` (the
-- player asked) says a failure each time; else once until it works. An event handler gives the event name as `tell`.
function ataxia.data.db.flushMobDamage(tell)
  local s = waiting()
  stopTimer(s)
  if next(s.hits) == nil then return true end
  local store, why = openDb()
  local ok = false
  if store then
    local each = not hasTransaction() -- then a written line is on the disk at once, and must not be written again
    ok, why = inOneCommit(store, function()
      for key, h in pairs(s.hits) do
        writeHits(store.hits, h)
        if each then s.hits[key] = nil end
      end
    end)
  end
  if ok then
    s.hits, s.failSaid = {}, nil
    return true
  end
  if tell == true or not s.failSaid then
    s.failSaid = true
    local n = 0
    for _, h in pairs(s.hits) do n = n + h.n end
    ataxiaEcho("Mob damage: " .. n .. " hits are not saved yet (" .. tostring(why) .. "). They are kept and tried again with the next hits.")
  end
  return false, why
end

-- The end of a hunt, a lost link, the end of Mudlet. By NAME: a reload then finds the same handler again.
for _, event in ipairs({ "basher disabled", "sysDisconnectionEvent", "sysExitEvent" }) do
  registerAnonymousEventHandler(event, "ataxia.data.db.flushMobDamage")
end
-- A reload with hits that wait: their timer starts again.
do
  local s = waiting()
  stopTimer(s)
  if next(s.hits) ~= nil then startTimer(s) end
end

-------------------------------------------------
--  Record a non-crit hit against current mob   --
-------------------------------------------------
function ataxia.data.db.recordMobDamage(amount)
  amount = tonumber(amount)
  if not amount then return end
  if not ataxiaBasher or not ataxiaBasher.enabled then return end
  if not secondTarget or secondTarget == "" then return end

  local class = gmcp.Char.Status.class or "Unknown"
  local statName, statValue = ataxia.data.db.getPrimaryStat()
  local stat = statName .. " " .. statValue
  local mob = secondTarget
  -- areaKey(), not gmcp's area: under the Mnemosyne "Creville's Legacy" boon (incurable
  -- dementia) gmcp names a hallucinated real area, so tower hits would be recorded against a
  -- genuine area and be indistinguishable from real data. Note `or "Unknown"` never fired for
  -- the tower anyway -- "" is truthy in Lua -- so label the empty key properly here.
  local area = ataxiaBasher_areaKey and ataxiaBasher_areaKey() or (gmcp.Room.Info.area or "Unknown")
  if area == "" then area = ataxiaBasher.inMnemosyne and "the Mnemosyne" or "Unknown" end

  -- In memory only: this runs in the line trigger of every hit. The class, the stat and the area are those of the
  -- hit, not of the flush.
  local s = waiting()
  local key = class .. "\1" .. stat .. "\1" .. mob
  local h = s.hits[key]
  if not h then
    h = { class = class, stat = stat, mob = mob, min = amount, max = amount, n = 0 }
    s.hits[key] = h
  end
  h.min = math.min(h.min, amount)
  h.max = math.max(h.max, amount)
  h.n = h.n + 1
  h.area = area
  h.when = getEpoch()
  startTimer(s)
end

-------------------------------------------------
--  Display mob damage data                     --
-------------------------------------------------
function ataxia.data.db.showMobDamage(filter)
  ataxia.data.db.flushMobDamage(true) -- the hits that wait belong in the list; a failure says how many are missing
  local store, why = openDb()
  if not store then
    ataxiaEcho("Mob damage: the database is not open (" .. tostring(why) .. ").")
    return
  end
  local rows
  if filter and filter ~= "" then
    -- Check if filter matches a class name
    local lowerFilter = string.lower(filter)
    -- Still a plain presence test: a LIST value (a multi-stat class) is non-nil like any
    -- other, so recognising a filter as a class name is unaffected by the change above.
    local isClass = ataxia.data.classPrimaryStat[lowerFilter] ~= nil
    if isClass then
      rows = db:fetch(ataxia.data.db.mobdmgdb.hits,
        db:like(ataxia.data.db.mobdmgdb.hits.class, "%" .. filter .. "%"))
    else
      -- Search mob name or area
      rows = db:fetch(ataxia.data.db.mobdmgdb.hits,
        db:OR(
          db:like(ataxia.data.db.mobdmgdb.hits.mob, "%" .. filter .. "%"),
          db:like(ataxia.data.db.mobdmgdb.hits.area, "%" .. filter .. "%")
        ))
    end
  else
    rows = db:fetch(ataxia.data.db.mobdmgdb.hits)
  end

  if not rows or #rows == 0 then
    ataxiaEcho("No mob damage data found" .. (filter and (" for: " .. filter) or "") .. ".")
    return
  end

  -- Sort by max_damage descending
  table.sort(rows, function(a, b) return tonumber(a.max_damage) > tonumber(b.max_damage) end)

  local header = string.format("\n  %-14s %-8s %-10s %-10s %-6s  %s",
    "Class", "Stat", "Max Dmg", "Min Dmg", "Hits", "Mob")
  cecho("\n<gold>" .. string.rep("-", 80))
  cecho("\n<gold>                        Mob Damage Records")
  cecho("\n<gold>" .. string.rep("-", 80))
  cecho("\n<purple>" .. header)
  cecho("\n<gold>" .. string.rep("-", 80))

  local maxShow = 50
  for i, row in ipairs(rows) do
    if i > maxShow then
      cecho("\n<purple>  ... and " .. (#rows - maxShow) .. " more rows. Use a filter to narrow results.")
      break
    end
    cecho(string.format("\n  <magenta>%-14s <cyan>%-8s <green>%-10s <yellow>%-10s <purple>%-6s  <magenta>%s",
      string.sub(row.class, 1, 13),
      string.sub(row.stat, 1, 7),
      tostring(row.max_damage),
      tostring(row.min_damage),
      tostring(row.hit_count),
      row.mob))
  end
  cecho("\n<gold>" .. string.rep("-", 80))
  cecho("\n<purple>  Total records: <gold>" .. #rows)
  cecho("\n<gold>" .. string.rep("-", 80) .. "\n")
end

-------------------------------------------------
--  Delete mob damage records                   --
-------------------------------------------------
function ataxia.data.db.deleteMobDamage(filter)
  if not filter or filter == "" then
    ataxiaEcho("Usage: levidmg delete <mob name or class>")
    return
  end
  -- The hits that wait go first: written after the delete, they would bring a deleted record back.
  local flushed = ataxia.data.db.flushMobDamage(true)
  local store, why = openDb()
  if not flushed or not store then
    ataxiaEcho("Nothing deleted: the mob damage database " .. (store and "did not take the waiting hits." or ("is not open (" .. tostring(why) .. ").")))
    return
  end
  local lowerFilter = string.lower(filter)
  local isClass = ataxia.data.classPrimaryStat[lowerFilter] ~= nil
  local rows
  if isClass then
    rows = db:fetch(store.hits, db:like(store.hits.class, "%" .. filter .. "%"))
  else
    rows = db:fetch(store.hits, db:like(store.hits.mob, "%" .. filter .. "%"))
  end
  if rows then
    local ok, err = inOneCommit(store, function()
      for _, row in ipairs(rows) do
        db:delete(store.hits, row._row_id)
      end
    end)
    if not ok then
      ataxiaEcho("Mob damage records not deleted: " .. tostring(err))
      return
    end
    ataxiaEcho("Deleted " .. #rows .. " mob damage records matching: " .. filter)
  else
    ataxiaEcho("No records found matching: " .. filter)
  end
end

-------------------------------------------------
--  Reset all mob damage data                   --
-------------------------------------------------
function ataxia.data.db.resetMobDamage()
  local store, why = openDb()
  local ok = false
  -- One statement: a delete for each of 10,796 rows was a commit for each.
  if store then ok, why = inOneCommit(store, function() db:delete(store.hits, true) end) end
  if not ok then
    ataxiaEcho("Mob damage records not cleared: " .. tostring(why))
    return
  end
  -- The hits that wait belong to what was cleared.
  local s = waiting()
  stopTimer(s)
  s.hits, s.failSaid = {}, nil
  ataxiaEcho("All mob damage records have been cleared.")
end
