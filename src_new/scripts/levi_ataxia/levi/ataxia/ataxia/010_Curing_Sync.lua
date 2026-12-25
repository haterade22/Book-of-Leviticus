--[[mudlet
type: script
name: Curing Sync
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
- Priority-related
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE CURING SYNC (2026-12-16). The maintainer: "We will need a way for you or the system to automatically update
-- all of the curing sets."
--
-- The game keeps one priority list per curing set, and a `curing priority` write lands in the ACTIVE set. Our
-- values live in Lua (001 the default, 008 the bash delta), so a release that changes one reached a player only
-- through a hand-made one-shot migration, or never (.claude/AGENTS.md, "one-shot migration").
--   1. ataxia_curingDesired() builds the table at call time: per set, every name with its value and its source,
--      and a hash per set.
--   2. A set whose stored hash differs is read from the game (switch + CURING PRIORITY LIST, hidden, 002) and
--      merged THREE WAYS per row (the coordinator's decision of 2026-12-16; never a blind overwrite):
--        BASE   = the value we last wrote or adopted for that set and name (ataxia.settings.curingSync.base);
--        OURS   = the table's value now;  THEIRS = what the server holds now.
--        THEIRS == OURS                      -> nothing to write; BASE = OURS.
--        THEIRS == BASE, OURS ~= BASE        -> a release change: write OURS.
--        THEIRS ~= BASE                      -> the player (or another tool) tuned it: keep it, "yours".
--        no BASE                             -> write nothing; "differs".
--        PINNED (`keep`)                     -> never written by itself; when the package changes it, the status
--                                               says "package changed, yours kept".
--      Only the player writes over his values: `levi curing sync apply` alone is a PREVIEW; `apply <set>` writes that
--      set's differing rows (not the pinned ones), `apply <set> <affliction>` one row (and unpins it). Never inferred.
--      A write counts only on the game's own line (trigger 719), and then BASE = OURS.
--   3. Automatic at login and after a reload of the package, never in a fight, a wade or while bashing: it waits
--      for an idle moment, and a step that finds the moment over goes back to the set it started on.
--
-- What it never does:
--   * create a curing set (the account is at 22 of 22), or visit a set that the game does not list;
--   * visit a class set that is not on classDetect's allowed list (class_detect/001, validCuringsets);
--   * write the global default into a class set (a class set holds that class's priorities; the user, 2026-11-08):
--     a class set is in the table only through a class layer (CS.classLayers, empty today; step 2 of the
--     class threat matrix plan is the planned one), and a default row there stops the set;
--   * write a name that a live swap holds (002 ataxiaPrioSets.live): the swap's own restore owns it;
--   * call silence a success: a set is CURRENT only on the game's lines; no answer is a stop with its reason.
-- `levi curing sync dry` also reads every allowed class set and appends what it read to a file in the profile
-- (CS.recordPath()), for an audit. The design: .claude/projects/curing/README.md, "The curing sync".

ataxia = ataxia or {}
ataxiaCuringSync = ataxiaCuringSync or {}
local CS = ataxiaCuringSync

CS.FORMAT = "sync2"     -- part of every hash: a change of what the sync does makes every set read again
CS.READ_WAIT = 5        -- s for a read's answer (the switch and the list go in one send)
CS.CONFIRM_WAIT = 3     -- s after the last write of a set for its lines
CS.STEP = 1.1           -- s between two writes: past the throttle's one-second window (Announce #5450)
CS.IDLE_POLL = 30       -- s between two looks for an idle moment
CS.FAIL_PAUSE = 300     -- s after a failed run before the next automatic one
CS.MAX_FAILS = 3        -- failed automatic runs in one session; then only `levi curing sync` starts one
CS.SAVE_DELAY = 1       -- s from the end of a run to its save (later while something fights)
CS.LOAD_DELAY = 30      -- s after a reload of the package, before the automatic run looks
CS.RECORD_FILE = "curing_sets_read.tsv" -- in the profile folder, never in git
CS.RECORD_MAX = 2000    -- rows the record file keeps (the newest)
-- A class layer: { name = "<source>", rows = function(set) return { aff = value | {value =, source =} } or nil end }.
-- The source names the rule ("threat row: Infernal"), never "default". The first one: 011_Curing_Class_Rows.
CS.classLayers = CS.classLayers or {}

ataxiaTemp = ataxiaTemp or {}

local function session()
  ataxiaTemp.curingSync = ataxiaTemp.curingSync or { fails = 0, results = {} }
  return ataxiaTemp.curingSync
end

function ataxia_curingSyncSettings()
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.curingSync = ataxia.settings.curingSync or {}
  local s = ataxia.settings.curingSync
  if s.auto == nil then s.auto = true end
  s.hash = s.hash or {}
  s.base = s.base or {}       -- set -> { aff = the value we last wrote or adopted }
  s.report = s.report or {}   -- set -> { yours =, differs =, pinned = {aff = {have, want, changed}}, applied =, missing =, at = }
  s.pinned = s.pinned or {}   -- set -> { aff = { want = the package's value when he kept his, at = } }: the player owns it
  return s
end

local function say(text)
  if leviEcho then leviEcho("cure", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

local function decide(action, why)
  if ataxia_decision then pcall(ataxia_decision, "curing", action, why) end
end

-- A SAVE STOPS THE CLIENT for 0.2 s and more (1.34 s on 2026-12-21, OURS), so none runs between the read of a visited set and the
-- way back: until then the server cures with that set. One runs before each switch out (settings.visiting: a crash on the wrong
-- set is repaired at the next login), and one after the end of a run, however it ended.
local function dropSaveTimer()
  local ss = session()
  if ss.saveTimer then pcall(killTimer, ss.saveTimer); ss.saveTimer = nil end
end

local function save()
  dropSaveTimer() -- this save has what the waiting one would write
  if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
end

-- After the end: SYNC DONE and the prompt come first. A run also ends because a fight or a hunt starts, so the save waits until
-- nothing fights (looked at every CS.IDLE_POLL). A crash before it costs one more read of the sets, nothing else.
local function saveSoon(delay)
  dropSaveTimer()
  session().saveTimer = tempTimer(delay or CS.SAVE_DELAY, function()
    session().saveTimer = nil
    if ataxia_curingSyncIdle() then save() else saveSoon(CS.IDLE_POLL) end
  end)
end

local function now() return getEpoch() end

function CS.recordPath()
  return getMudletHomeDir() .. "/" .. CS.RECORD_FILE
end

-- ---------------------------------------------------------------------------
-- 1. THE DESIRED TABLE
-- ---------------------------------------------------------------------------

-- Every set classDetect's map names, lower case (the idle check: the state on one of them is a fight).
local function mapSets()
  local out = {}
  for _, set in pairs((classDetect and classDetect.curingsetMap) or {}) do
    if type(set) == "string" then out[set:lower()] = true end
  end
  return out
end

-- The class sets the sync may visit: in classDetect's map AND on its allowed list (class_detect/001,
-- validCuringsets; the audit of 2026-12-16 found 11 mapped sets that the game does not have, and `blademaster`,
-- which it has and classDetect never uses). With no allowed list, none.
function ataxia_curingSyncClassSets()
  local out = {}
  local allowed = classDetect and classDetect.validCuringsets
  if type(allowed) ~= "table" then return out end
  for set in pairs(mapSets()) do
    if allowed[set] and set ~= "normal" then out[set] = true end
  end
  return out
end

-- Order-independent: equal rows give an equal hash.
function ataxia_curingSyncHash(rows)
  local parts = {}
  for aff, row in pairs(rows) do parts[#parts + 1] = aff .. "=" .. tostring(row.value) end
  table.sort(parts)
  return CS.FORMAT .. "|" .. table.concat(parts, ",")
end

-- { [set] = { rows = { [aff] = { value =, source = } }, hash =, kind = "normal"|"bash"|"class", problem = } }.
-- Built at each call from the live tables, so a release's new value is in it with no migration.
function ataxia_curingDesired()
  local out = {}
  local def = (ataxia_defaultCuringPrios and ataxia_defaultCuringPrios()) or {}
  local classSets = ataxia_curingSyncClassSets()

  local normal = {}
  for aff, v in pairs(def) do normal[aff] = { value = v, source = "default (001)" } end
  out.normal = { rows = normal, kind = "normal" }

  -- The bash set: a clone of the set it was installed from, plus the delta (008). Cloned from normal (or from
  -- before 008 recorded it), its other rows are the default table. Cloned from a class set, they are that set's
  -- own, which no table here holds: only the delta is ours then.
  local b = ataxia.settings and ataxia.settings.bashcuring
  if b and b.installed and type(b.setname) == "string" and b.setname ~= "" and ataxia_bashCuringPrios then
    local name = b.setname:lower()
    local rows = {}
    local from = type(b.clonedFrom) == "string" and b.clonedFrom:lower() or "normal"
    if from == "normal" then
      for aff, v in pairs(def) do rows[aff] = { value = v, source = "default (001), cloned" } end
    end
    for aff, v in pairs(ataxia_bashCuringPrios()) do rows[aff] = { value = v, source = "bash table (008)" } end
    local entry = { rows = rows, kind = "bash" }
    if name == "normal" or mapSets()[name] then
      entry.problem = "the bash set's name '" .. name .. "' is also the normal or a class set"
    end
    out[name] = entry
  end

  -- Class sets: only what a class layer gives, and only for an allowed set. None today.
  for _, layer in ipairs(CS.classLayers) do
    if type(layer) == "table" and type(layer.rows) == "function" then
      for set in pairs(classSets) do
        local ok, rows = pcall(layer.rows, set)
        if ok and type(rows) == "table" and next(rows) ~= nil then
          out[set] = out[set] or { rows = {}, kind = "class" }
          for aff, v in pairs(rows) do
            -- A row is a number, or { value =, source = } when each row names its own source.
            if type(v) == "table" then
              out[set].rows[aff] = { value = v.value, source = tostring(v.source or layer.name or "class layer") }
            else
              out[set].rows[aff] = { value = v, source = tostring(layer.name or "class layer") }
            end
          end
        end
      end
    end
  end

  for set, entry in pairs(out) do
    entry.problem = entry.problem or ataxia_curingSyncCheck(set, entry)
    entry.hash = ataxia_curingSyncHash(entry.rows)
    local n = 0
    for _ in pairs(entry.rows) do n = n + 1 end
    entry.count = n
  end
  return out
end

-- Why a set's rows must not be written, or nil. Pure.
function ataxia_curingSyncCheck(set, entry)
  for aff, row in pairs(entry.rows) do
    local v = row.value
    if type(v) ~= "number" or v ~= math.floor(v) or v < 1 or v > 26 then
      return aff .. " has the value " .. tostring(v) .. " (1 to 26)"
    end
    if entry.kind == "class" and tostring(row.source):match("^default") then
      return "the default table would be written into the class set " .. set .. " (" .. aff .. ")"
    end
    if not aff:match("^%a+%d*$") then return "'" .. aff .. "' is not an affliction name" end
  end
  return nil
end

-- The desired value of a name the server lists. A stack level with no row of its own takes its family's base, the
-- value SSC itself uses at that count; so an old level row on the server (horror(2) at 10) follows the base.
function ataxia_curingSyncWant(rows, aff)
  local row = rows[aff]
  if row then return row.value, row.source end
  local base = aff:match("^(%a+)%d+$")
  if base and rows[base] then return rows[base].value, "the base of " .. base end
  return nil
end

-- THE THREE-WAY MERGE of one set. Pure. rows = OURS, server = THEIRS, base = BASE (aff -> value), live = names a
-- live swap holds, mode = nil | "apply" (the player's own word: write ours on every row that differs and is not
-- pinned), pinned = { aff = { want = } } (rows the player kept), only = one name (`apply <set> <aff>`: that row alone,
-- pinned or not). Returns
--   write   = { {aff, have, want, source}, ... } sorted (a family's base before its levels): to write now;
--   adopt   = { aff = value }: BASE to store with no write (THEIRS equals OURS);
--   yours   = { aff = {have =, want =} }: tuned by the player, kept;
--   differs = { aff = {have =, want =} }: no BASE, waits for the player;
--   pinned  = { aff = {have =, want =, changed =} }: kept by the player; `changed` = the package moved since;
--   held    = { aff, ... } sorted: a live swap holds it.
function ataxia_curingSyncMerge(rows, server, base, live, mode, pinned, only)
  base, live, pinned = base or {}, live or {}, pinned or {}
  local out = { write = {}, adopt = {}, yours = {}, differs = {}, pinned = {}, held = {} }
  local seen = {}
  local function consider(aff)
    if seen[aff] then return end
    seen[aff] = true
    if only and aff ~= only then return end
    local want, source = ataxia_curingSyncWant(rows, aff)
    if not want then return end
    local have, b = server[aff], base[aff]
    if have == want then
      if b ~= want then out.adopt[aff] = want end
    elseif live[aff] then
      out.held[#out.held + 1] = aff
    elseif mode == "apply" and (only or not pinned[aff]) then
      out.write[#out.write + 1] = { aff = aff, have = have, want = want, source = source }
    elseif pinned[aff] then
      out.pinned[aff] = { have = have, want = want, changed = pinned[aff].want ~= want }
    elseif b == nil then
      out.differs[aff] = { have = have, want = want }
    elseif have == b then
      out.write[#out.write + 1] = { aff = aff, have = have, want = want, source = source }
    else
      out.yours[aff] = { have = have, want = want }
    end
  end
  for aff in pairs(rows) do consider(aff) end
  for aff in pairs(server) do consider(aff) end
  table.sort(out.write, function(a, b) return a.aff < b.aff end)
  table.sort(out.held)
  return out
end

-- The sets whose stored hash differs from the table's, sorted.
function ataxia_curingSyncPending(desired)
  desired = desired or ataxia_curingDesired()
  local hash = ataxia_curingSyncSettings().hash
  local out = {}
  for set, entry in pairs(desired) do
    if hash[set] ~= entry.hash then out[#out + 1] = set end
  end
  table.sort(out)
  return out
end

-- A set read again at the next run (a refusal of the game may have dropped one of its writes).
function ataxia_curingSyncForget(set)
  if type(set) ~= "string" then return end
  ataxia_curingSyncSettings().hash[set:lower()] = nil
  save()
end

-- ---------------------------------------------------------------------------
-- 2. WHEN IT MAY RUN
-- ---------------------------------------------------------------------------

local IGNORED = { blindness = true, deafness = true, insomnia = true }

-- True, or false and the reason. A sync switches the set of the server, so it runs only when nothing fights.
function ataxia_curingSyncIdle()
  local P = ataxiaPrioSets
  if P and P.offline then return false, "the link is down" end
  if ataxia_bashProfileActive and ataxia_bashProfileActive() then return false, "the bash curing set is active (bashing)" end
  if ataxiaBasher and ataxiaBasher.inMnemosyne then return false, "in a Mnemosyne wade" end
  if ataxiaBasher and ataxiaBasher.enabled then return false, "the basher runs" end
  local st = classDetect and classDetect.state
  if st then
    if st.attackerClass then return false, "a fight: " .. tostring(st.attackerClass) .. " attacks" end
    if st.combatTimeout then return false, "a fight: the combat timer of class detect runs" end
    local cur = st.currentCuringset
    if type(cur) == "string" and cur ~= "" and mapSets()[cur:lower()] then
      return false, "on the class set " .. cur .. " (a fight)"
    end
  end
  -- groupFight is a function (misc_scripts/036). Read as a value it was always true: from v4.7.713 no automatic sync
  -- and no nightly refresh ever ran (live 2026-12-17: "SYNC WAIT -- 9 curing set(s)", waiting on "a group fight").
  local groupFight = ataxiaDanger and ataxiaDanger.groupFight
  if groupFight == true or (type(groupFight) == "function" and groupFight()) then return false, "a group fight" end
  -- One attacker whose lines prove no class (trigger 032 "Someone Hit Us") sets neither attackerClass nor the combat timer,
  -- and groupFight needs two: the player-hit clock (deffing/008, stamped by every player hit through 036 D.hit) holds the
  -- sync for 60 s. It also counts the login, so the login sync waits one more poll. Review of f994aa15e, MEDIUM 2.
  if classDetect and classDetect.attackerRecent and classDetect.attackerRecent(60) then
    local at, login = tonumber(ataxiaTemp and ataxiaTemp.playerHitAt), tonumber(ataxiaTemp and ataxiaTemp.pveLoginAt)
    if login and (not at or at < login) then return false, "the first 60 s after a login" end
    return false, "a player hit us in the last 60 s"
  end
  for aff, v in pairs((ataxia and ataxia.afflictions) or {}) do
    if v and v ~= 0 and not IGNORED[aff] and not (ataxia_permanentAff and ataxia_permanentAff(aff)) then
      return false, "afflicted: " .. tostring(aff)
    end
  end
  local T = ataxia and ataxia.prioThrottle
  if T and type(T.commands) == "table" and #T.commands > 0 then return false, "priority writes are queued" end
  if P and ((P.pending and #P.pending > 0) or P.read) then return false, "a priority list read is on its way" end
  return true
end

-- One second's room in the priority throttle (002) for `n` commands; the sync never queues.
local function budget(n)
  local t = ataxia.prioThrottle
  if not t then return true end
  local at = now()
  if at - (t.windowStart or 0) >= 1.0 then t.sentThisSecond, t.windowStart = 0, at end
  if type(t.commands) == "table" and #t.commands > 0 then return false end
  if (t.sentThisSecond or 0) + n > (t.MAX_PER_SECOND or 4) then return false end
  t.sentThisSecond = (t.sentThisSecond or 0) + n
  return true
end

-- A run is on (002 refuses a player's [+]/[-] then, and 001 a `reset prios`).
function ataxia_curingSyncBusy()
  local run = session().run
  return run ~= nil and not run.over
end

-- The run stands on a set that is not the one it started on: 719 must not take its lines into the mirror of the
-- active set (ataxia.curingprio).
function ataxia_curingSyncVisiting()
  local run = session().run
  return run ~= nil and not run.over and run.at ~= nil and run.at ~= run.origin
end

-- ---------------------------------------------------------------------------
-- 3. THE RUN
-- ---------------------------------------------------------------------------

local nextSet, goHome, finish, fail

-- The automatic run looks again after `delay` (it is idle-gated, so a fight only makes it wait longer).
local function again(delay)
  local ss = session()
  if ataxia_curingSyncSettings().auto == false or (ss.fails or 0) >= CS.MAX_FAILS then return end
  if ss.waitTimer then pcall(killTimer, ss.waitTimer) end
  ss.waitTimer = tempTimer(math.max(delay, 1), function() ss.waitTimer = nil; ataxia_curingSyncAuto("again") end)
end

local function killTimers(run)
  for _, k in ipairs({ "readTimer", "confirmTimer", "stepTimer" }) do
    if run[k] then pcall(killTimer, run[k]); run[k] = nil end
  end
  if run.noSuchTrigger then pcall(killTrigger, run.noSuchTrigger); run.noSuchTrigger = nil end
end

local function result(run, set, what, why)
  run.results[#run.results + 1] = { set = set, what = what, why = why }
  session().results[set] = { at = now(), what = what, why = why }
  decide("sync " .. what, set .. ": " .. tostring(why))
end

-- The server's set is not known (no answer on the way back, or a fault). Every swap stays off (002 `unknown`) until
-- a hidden CURINGSET LIST names it, or a line of the game does (ataxia_curingSyncSettled).
function ataxia_curingSyncSettled(set)
  local P = ataxiaPrioSets
  if not (P and type(set) == "string" and set ~= "") then return end
  set = set:lower()
  local bash = ataxia.settings and ataxia.settings.bashcuring
  if bash and type(bash.setname) == "string" and bash.setname:lower() == set and not bash.active then return end
  P.unknown, P.typed = nil, nil
  if classDetect and classDetect.state then classDetect.state.currentCuringset = set end
  session().unsettled = nil
end

local function unsettle()
  if ataxiaPrioSets then ataxiaPrioSets.unknown = true end
  session().unsettled = true
  if not ataxia_curingsetRefresh then return end
  local gen = ataxiaPrioGen or 0
  ataxia_curingsetRefresh(function(cs)
    if not session().unsettled or (ataxiaPrioGen or 0) ~= gen then return end
    if cs and cs.current then ataxia_curingSyncSettled(cs.current) end
  end, true)
end

-- "ok", or "abort" (another owner moved the server, or no link: send nothing), or "home" (a fight starts: go back).
local function check(run)
  if session().run ~= run or run.over then return "abort", "the run is over" end
  if ataxiaPrioSets and ataxiaPrioSets.offline then return "abort", "the link dropped" end
  if (ataxiaPrioGen or 0) ~= run.gen then return "abort", "another part of the package switched the curing set" end
  local ok, why = ataxia_curingSyncIdle()
  if not ok and why ~= "a priority list read is on its way" and why ~= "priority writes are queued" then
    return "home", why
  end
  return "ok"
end

local function abort(run, why)
  killTimers(run)
  run.over = true
  if session().run == run then session().run = nil end
  saveSoon() -- the sets that were finished keep their hashes
  -- No send: the server's set belongs to whoever moved it (002 cleared the hold at its switch), or the link is down
  -- and the next login comes back here (settings.visiting).
  result(run, run.current or "?", "abort", why)
  say("SYNC STOPPED -- " .. why .. ". The next run goes on where this one stopped.")
  -- A switch by another part (a fight, the bash profile) is not a fault of the sync: it looks again when idle. With no
  -- link, the next login starts it.
  if not (ataxiaPrioSets and ataxiaPrioSets.offline) then again(CS.IDLE_POLL) end
end

-- Any error inside a step ends the run: back to the set it started on when it can, else the run is cleared and
-- the server's set is unknown until a list names it. Never a run that stays "already running".
fail = function(run, err)
  if run.over then return end
  run.failed = true
  killTimers(run)
  result(run, run.current or "?", "error", tostring(err))
  say("SYNC ERROR -- " .. tostring(err) .. ". The run stops.")
  if run.origin and run.at then
    local ok = pcall(goHome, run)
    if ok and (run.over or session().run == run) then return end
  end
  run.over = true
  if session().run == run then session().run = nil end
  saveSoon()
  unsettle()
end

-- Every step: the run is still ours and idle, and a fault in it ends the run (MEDIUM 3 of the review).
local function guarded(run, fn)
  return function(...)
    local what, why = check(run)
    if what == "abort" then
      if not run.over then abort(run, why) end
      return
    elseif what == "home" then
      killTimers(run)
      run.failed, run.interrupted = true, true
      result(run, run.current or "?", "stop", "no longer idle: " .. why)
      local ok, err = pcall(goHome, run)
      if not ok then fail(run, err) end
      return
    end
    local ok, err = pcall(fn, ...)
    if not ok then fail(run, err) end
  end
end

-- The same fault rule for a callback that runs before the run knows where it is.
local function protected(run, fn)
  return function(...)
    if run.over then return end
    local ok, err = pcall(fn, ...)
    if not ok then fail(run, err) end
  end
end

local function stopSet(run, set, why)
  killTimers(run)
  run.writing = nil
  run.failed = true
  result(run, set, "stop", why)
  say("SYNC " .. set:upper() .. " REFUSED -- " .. why .. ". Its hash is not stored; the next run tries again.")
end

local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end

-- The set's read is complete and its writes are confirmed: the hash and the report (never in a dry run).
local function setDone(run, set)
  killTimers(run)
  run.writing = nil
  if run.dry or run.desired[set].kind == "record" then return end
  local s = ataxia_curingSyncSettings()
  local m = run.merge or { write = {}, yours = {}, differs = {}, pinned = {}, held = {} }
  local applied = nil
  if run.mode == "apply" and #m.write > 0 then
    applied = { at = now(), rows = {} }
    for _, d in ipairs(m.write) do applied.rows[d.aff] = { was = d.have, now = d.want } end
  end
  if run.only then
    if s.pinned[set] then s.pinned[set][run.only] = nil end
    -- One row: the rest of the report stays as the last full read left it.
    local rep = s.report[set] or {}
    for _, k in ipairs({ "yours", "differs", "pinned" }) do if rep[k] then rep[k][run.only] = nil end end
    rep.applied = applied or rep.applied
    s.report[set] = rep
  else
    s.report[set] = { yours = m.yours, differs = m.differs, pinned = m.pinned, at = now(),
      applied = applied or (s.report[set] and s.report[set].applied) }
    if #m.held == 0 then s.hash[set] = run.desired[set].hash end
  end
end

-- The rows that wait for the player's word, as text: "asthma 7 -> 3, paralysis 3 -> 2" (at most six, then a count).
local function waitingRows(rows)
  local affs, out = {}, {}
  for aff in pairs(rows or {}) do affs[#affs + 1] = aff end
  table.sort(affs)
  for i = 1, math.min(#affs, 6) do
    out[i] = affs[i] .. " " .. tostring(rows[affs[i]].have) .. " -> " .. tostring(rows[affs[i]].want)
  end
  if #affs > 6 then out[#out + 1] = "and " .. (#affs - 6) .. " more" end
  return table.concat(out, ", ")
end

local function setResult(run, set, written)
  local m = run.merge
  local parts = {}
  if written > 0 then parts[#parts + 1] = written .. " written, each confirmed by the game" end
  if count(m.yours) > 0 then parts[#parts + 1] = count(m.yours) .. " yours, kept" end
  if count(m.differs) > 0 then parts[#parts + 1] = count(m.differs) .. " differ from the package, left (apply or keep)" end
  local changed = 0
  for _, p in pairs(m.pinned or {}) do if p.changed then changed = changed + 1 end end
  if changed > 0 then parts[#parts + 1] = changed .. " package changed, yours kept" end
  if #m.held > 0 then parts[#parts + 1] = #m.held .. " held by a live swap (" .. table.concat(m.held, ", ") .. ")" end
  if #parts == 0 then parts[1] = "the game's list equals the table (" .. tostring(run.desired[set].count) .. " rows)" end
  local what = written > 0 and "written" or (#m.held > 0 and "held" or "current")
  result(run, set, what, table.concat(parts, "; "))
  if count(m.differs) > 0 then
    say("SYNC " .. set:upper() .. " -- " .. count(m.differs) .. " priorities differ from the package and were LEFT as they are: "
      .. waitingRows(m.differs) .. ". <cyan>levi curing sync apply " .. set .. "<reset> writes the package's values; "
      .. "<cyan>levi curing sync keep " .. set .. "<reset> keeps yours.")
  end
end

local function sendWrites(run, set, pairsLeft)
  local cmds = ataxia_prioMassCommands(pairsLeft)
  local i = 0
  local step
  step = guarded(run, function()
    run.stepTimer = nil
    i = i + 1
    local cmd = cmds[i]
    if not cmd then
      run.confirmTimer = tempTimer(CS.CONFIRM_WAIT, guarded(run, function()
        run.confirmTimer = nil
        local missing = {}
        for aff, want in pairs(run.expect) do
          if not run.got[aff] then missing[aff] = want end
        end
        if next(missing) == nil then return end
        local names = {}
        for aff in pairs(missing) do names[#names + 1] = aff end
        table.sort(names)
        if run.retried then
          stopSet(run, set, "no answer for " .. #names .. " of the writes: " .. table.concat(names, ", ", 1, math.min(#names, 8)))
          return nextSet(run)
        end
        run.retried = true
        decide("sync write", set .. ": again, no answer for " .. table.concat(names, " "))
        sendWrites(run, set, missing)
      end))
      return
    end
    if not budget(1) then
      i = i - 1
      run.stepTimer = tempTimer(CS.STEP, step)
      return
    end
    decide("sync write", set .. ": " .. cmd)
    send(cmd, false)
    run.stepTimer = tempTimer(CS.STEP, step)
  end)
  step()
end

local function printDry(set, m, a)
  local changed = 0
  for _, p in pairs(m.pinned) do if p.changed then changed = changed + 1 end end
  say("SYNC DRY " .. set:upper() .. " -- " .. #m.write .. " release changes, " .. count(m.yours) .. " yours, "
    .. count(m.differs) .. " differ (no base), " .. changed .. " package changed, yours kept; nothing was written:")
  local function list(label, t)
    local names = {}
    for aff in pairs(t) do names[#names + 1] = aff end
    table.sort(names)
    for _, aff in ipairs(names) do
      cecho("\n  <grey>" .. label .. aff .. string.rep(" ", math.max(1, 22 - #aff)) .. "yours <white>" .. tostring(t[aff].have)
        .. "<grey>, package <white>" .. tostring(t[aff].want) .. "<reset>")
    end
  end
  list("yours  ", m.yours)
  list("differ ", m.differs)
  local kept = {}
  for aff, p in pairs(m.pinned) do if p.changed then kept[aff] = p end end
  list("package changed, yours kept: ", kept)
  -- `apply <set>` writes exactly these (the same merge in apply mode; pinned rows stay).
  if #a.write == 0 then
    cecho("\n  <grey>apply " .. set .. " would write nothing.<reset>")
  else
    cecho("\n  <grey>apply " .. set .. " would write " .. #a.write .. " rows (yours -> package):<reset>")
    for _, d in ipairs(a.write) do
      cecho("\n    <grey>" .. d.aff .. string.rep(" ", math.max(1, 22 - #d.aff)) .. "<white>" .. tostring(d.have or "none")
        .. " <grey>-> <white>" .. d.want .. "  <grey>(" .. tostring(d.source) .. ")<reset>")
    end
    cecho("\n  <grey>to write them: <cyan>levi curing sync apply " .. set .. "<grey>; one row: <cyan>levi curing sync apply "
      .. set .. " <affliction><reset>")
  end
end

local function onRows(run, set)
  return guarded(run, function(server, listed)
    if run.current ~= set or listed ~= set then return end
    if run.readTimer then pcall(killTimer, run.readTimer); run.readTimer = nil end
    local entry = run.desired[set]
    local s = ataxia_curingSyncSettings()
    if s.report[set] and s.report[set].missing then s.report[set] = nil end
    if run.dry then run.record[#run.record + 1] = { set = set, rows = server, at = now() } end
    if entry.kind == "record" then
      result(run, set, "read", count(server) .. " rows read for the record")
      return nextSet(run)
    end
    s.base[set] = s.base[set] or {}
    local live = ataxiaPrioSets and ataxiaPrioSets.live and ataxiaPrioSets.live[set] or nil
    local pins = s.pinned[set] or {}
    local m = ataxia_curingSyncMerge(entry.rows, server, s.base[set], live, run.mode, pins, run.only)
    run.merge = m
    if run.dry then
      local a = ataxia_curingSyncMerge(entry.rows, server, s.base[set], live, "apply", pins)
      printDry(set, m, a)
      result(run, set, "dry", #m.write .. " release changes; apply " .. set .. " would write " .. #a.write)
      return nextSet(run)
    end
    if run.mode == "apply" and #m.write > 0 then
      -- The values he had go to the record before anything is written over them.
      local before = {}
      for _, d in ipairs(m.write) do before[d.aff] = d.have end
      CS.appendRecord({ { set = set, rows = before, at = now(), kind = "before apply" } })
    end
    for aff, v in pairs(m.adopt) do s.base[set][aff] = v end
    if #m.write == 0 then
      setDone(run, set)
      setResult(run, set, 0)
      return nextSet(run)
    end
    run.expect, run.got, run.retried, run.writing = {}, {}, false, set
    run.reread = set == run.origin -- a priority that you type meanwhile is seen by a new list only
    local pairsLeft = {}
    for _, d in ipairs(m.write) do run.expect[d.aff] = d.want; pairsLeft[d.aff] = d.want end
    -- UNVERIFIED that the game answers a bad name with this line: it is what AFFLICTION SHOW answers
    -- (kb/raw/live/affliction_show/bleeding.txt). Armed only while this set's writes are out.
    run.noSuchTrigger = tempRegexTrigger("^There is no such affliction\\.$", protected(run, function()
      if run.writing == set then
        stopSet(run, set, "the game answered 'There is no such affliction.' to a write")
        nextSet(run)
      end
    end))
    sendWrites(run, set, pairsLeft)
  end)
end

-- Trigger 719: the game's own line for one pair. Only now is the value BASE.
function ataxia_curingSyncLine(aff, num)
  local run = session().run
  if not (run and run.writing and run.expect) then return end
  if run.expect[aff] ~= num then return end
  local ok, err = pcall(function()
    local set = run.writing
    run.got[aff] = true
    local s = ataxia_curingSyncSettings()
    s.base[set] = s.base[set] or {}
    s.base[set][aff] = num
    if ataxia_prioOwnWritten then ataxia_prioOwnWritten(set, aff, num) end -- each row at once: a run can stop between two
    if run.only == aff and s.pinned[set] then s.pinned[set][aff] = nil end
    for name in pairs(run.expect) do
      if not run.got[name] then return end
    end
    setDone(run, set)
    setResult(run, set, #run.merge.write)
    nextSet(run)
  end)
  if not ok then fail(run, err) end
end

-- Trigger 787 (the spam threshold): the game dropped a write. The whole run stops and goes home.
function ataxia_curingSyncRefused(kind)
  local run = session().run
  if not (run and run.writing) then return end
  local ok, err = pcall(function()
    stopSet(run, run.writing, "the game refused a write (" .. tostring(kind) .. ", Announce #5450)")
    goHome(run)
  end)
  if not ok then fail(run, err) end
end

-- Trigger 815 names a set, and no switch of ours is on its way: the player typed it during the run (2026-12-25). Each command
-- after it would write this set's rows into that one, so the run ends here and sends nothing; 002 then follows the switch.
function ataxia_curingSyncForeign(name)
  local run = session().run
  if not run or run.over or run.at == nil or run.at == name then return false end
  local ok, err = pcall(function()
    stopSet(run, run.current or run.at, "you switched the curing set to " .. tostring(name) .. " meanwhile")
    run.interrupted, run.reread = true, name == run.origin
    finish(run, true)
  end)
  if not ok then fail(run, err) end
  return ok
end

local function readSet(run, set, retry)
  run.current = set
  local switch = run.at ~= set
  if not budget(1) then
    run.stepTimer = tempTimer(CS.STEP, guarded(run, function() run.stepTimer = nil; readSet(run, set, retry) end))
    return
  end
  ataxia_prioReadFor(set, onRows(run, set))
  if switch then
    ataxiaPrioGen = (ataxiaPrioGen or 0) + 1
    run.gen = ataxiaPrioGen
    local s = ataxia_curingSyncSettings()
    if set ~= run.origin then s.visiting = { set = set, origin = run.origin } end
    save()
    if ataxia_expectSwitch then ataxia_expectSwitch(set) end -- ours: trigger 815 must not write the defence list once more
    send("curingset switch " .. set .. ";curing priority list", false)
    run.at = set
    -- Every switch ends with our defence list (AGENTS.md, "A curingset switch brings back that set's own defence list").
    if ataxia_reapplyDefencePriorities then
      local bash = ataxia.settings and ataxia.settings.bashcuring
      pcall(ataxia_reapplyDefencePriorities, bash and bash.setname and bash.setname:lower() == set or false)
    end
  else
    send("curing priority list", false)
  end
  run.readTimer = tempTimer(CS.READ_WAIT, guarded(run, function()
    run.readTimer = nil
    if not retry then return readSet(run, set, true) end
    run.failed = true
    result(run, set, "stop", "no priority list came back for " .. set .. (switch and " (the switch may have been refused)" or ""))
    say("SYNC " .. set:upper() .. " -- no list came back; nothing was written.")
    goHome(run)
  end))
end

nextSet = function(run)
  if run.over then return end
  local set = table.remove(run.queue, 1)
  if not set then return goHome(run) end
  local entry = run.desired[set]
  if entry.problem then
    run.failed = true
    result(run, set, "stop", entry.problem)
    say("SYNC " .. set:upper() .. " REFUSED -- " .. entry.problem .. ".")
    return nextSet(run)
  end
  readSet(run, set)
end

goHome = function(run)
  if run.over then return end
  killTimers(run)
  run.writing = nil
  if run.at == run.origin then return finish(run, true) end
  if ataxiaPrioSets and ataxiaPrioSets.offline then return abort(run, "the link dropped") end
  run.current, run.reread = run.origin, nil -- the way home reads the list
  local home = run.origin
  ataxia_prioReadFor(home, protected(run, function(_, listed)
    if session().run ~= run or run.over or listed ~= home then return end
    finish(run, true)
  end))
  ataxiaPrioGen = (ataxiaPrioGen or 0) + 1
  run.gen = ataxiaPrioGen
  budget(1)
  if ataxia_expectSwitch then ataxia_expectSwitch(home) end
  send("curingset switch " .. home .. ";curing priority list", false)
  run.at = home
  if ataxia_reapplyDefencePriorities then pcall(ataxia_reapplyDefencePriorities, false) end
  run.readTimer = tempTimer(CS.READ_WAIT, function()
    run.readTimer = nil
    if session().run == run and not run.over then finish(run, false) end
  end)
end

-- Appends rows to the record file in the profile: time, set, affliction, priority, kind ("read" by a dry run, or
-- "before apply": the player's values just before an apply wrote over them). Only the newest CS.RECORD_MAX rows stay.
local HEADER = "time\tset\taffliction\tpriority\tkind"
function CS.appendRecord(blocks)
  if not blocks or #blocks == 0 then return end
  local ok, err = pcall(function()
    local path = CS.recordPath()
    local lines = {}
    local fh = io.open(path, "r")
    if fh then
      for l in fh:lines() do if l ~= "" and l ~= HEADER and not l:match("^time\t") then lines[#lines + 1] = l end end
      fh:close()
    end
    local added = 0
    for _, r in ipairs(blocks) do
      local stamp = os.date("!%Y-%m-%dT%H:%M:%SZ", math.floor(r.at))
      local names = {}
      for aff in pairs(r.rows) do names[#names + 1] = aff end
      table.sort(names)
      for _, aff in ipairs(names) do
        lines[#lines + 1] = stamp .. "\t" .. r.set .. "\t" .. aff .. "\t" .. tostring(r.rows[aff]) .. "\t" .. (r.kind or "read")
        added = added + 1
      end
    end
    local first = math.max(1, #lines - CS.RECORD_MAX + 1)
    local out = assert(io.open(path, "w"))
    out:write(HEADER .. "\n")
    for i = first, #lines do out:write(lines[i] .. "\n") end
    out:close()
    local s = ataxia_curingSyncSettings()
    s.recordFile, s.recordAt, s.recordRows = path, now(), added
  end)
  if not ok then say("SYNC RECORD FAILED -- " .. tostring(err) .. ".") end
end

local function writeRecord(run)
  if #run.record > 0 then CS.appendRecord(run.record) end
end

finish = function(run, home)
  killTimers(run)
  run.over = true
  if session().run == run then session().run = nil end
  local s = ataxia_curingSyncSettings()
  if home then s.visiting = nil end
  local P = ataxiaPrioSets
  if P and (ataxiaPrioGen or 0) == run.gen then
    -- The list on the way back is the last answer, so no line of another set comes after it. With no such list one can.
    if not home then P.quietUntil = math.max(tonumber(P.quietUntil) or 0, now() + 3) end
    if home then
      -- The game's header named the set: the server's set is known now.
      local bash = ataxia.settings and ataxia.settings.bashcuring
      local onBash = bash and type(bash.setname) == "string" and bash.setname:lower() == run.origin
      if onBash then P.unknown = run.prevUnknown else ataxia_curingSyncSettled(run.origin) end
      if run.reread and ataxia_prioReadNow then ataxia_prioReadNow() end
    elseif run.at == nil then
      P.unknown = run.prevUnknown -- it never moved the server
    else
      -- No list on the way back (MEDIUM 2): where the server is, is not known. Swaps stay off until a list says.
      unsettle()
    end
  end
  if run.dry then writeRecord(run) end
  saveSoon()
  if not home then
    run.failed = true
    result(run, run.origin or "?", "stop", "the way back to " .. tostring(run.origin) .. " was not confirmed by the game")
  end
  local parts = {}
  for _, r in ipairs(run.results) do parts[#parts + 1] = r.set .. " " .. r.what end
  local text = #parts > 0 and table.concat(parts, ", ") or "nothing to do"
  if run.failed and run.interrupted then
    again(CS.IDLE_POLL)
  elseif run.failed then
    session().fails = (session().fails or 0) + 1
    session().notBefore = now() + CS.FAIL_PAUSE
    again(CS.FAIL_PAUSE)
  end
  if run.failed then
    say("SYNC FAILED -- " .. text .. ". <cyan>levi curing sync status<reset> for the reasons.")
  elseif run.dry then
    say("SYNC DRY DONE -- " .. text .. ". Nothing was written. What it read: " .. tostring(s.recordFile))
  else
    say("SYNC DONE -- " .. text .. ".")
  end
  session().last = { at = now(), text = text, failed = run.failed, dry = run.dry }
end

-- Start a run. opts: dry (read and print, write nothing, record what was read), force (every set of the table,
-- whatever its hash), mode "apply" with set (and only = one affliction), why (who asked). Returns true, or false and why.
function ataxia_curingSync(opts)
  opts = opts or {}
  local ss = session()
  if ss.run then return false, "a sync is already running" end
  if not (ataxia_prioReadFor and ataxia_curingsetRefresh and ataxia_prioMassCommands) then
    return false, "the priority read (002) or the curing set list (009) is not loaded"
  end
  local ok, why = ataxia_curingSyncIdle()
  if not ok then return false, why end
  local desired = ataxia_curingDesired()
  local s = ataxia_curingSyncSettings()
  local all = opts.force or opts.dry
  if opts.mode == "apply" then
    -- Never one command for every set (the review of 2026-12-16): one set, or one row of it.
    if type(opts.set) ~= "string" or not desired[opts.set] then
      return false, "apply needs a set of the table: levi curing sync apply <set> [affliction]"
    end
    if opts.only and not ataxia_curingSyncWant(desired[opts.set].rows, opts.only) then
      return false, "the package has no value for " .. opts.only .. " in " .. opts.set
    end
  end
  local plan = all and {} or ataxia_curingSyncPending(desired)
  if opts.mode == "apply" then
    plan = { opts.set }
  elseif all then
    for set in pairs(desired) do plan[#plan + 1] = set end
  end
  -- A dry run also reads every allowed class set that the table does not hold, only to record it.
  if opts.dry then
    for set in pairs(ataxia_curingSyncClassSets()) do
      if not desired[set] then
        desired[set] = { rows = {}, kind = "record", count = 0 }
        plan[#plan + 1] = set
      end
    end
  end
  table.sort(plan)
  if #plan == 0 and not s.visiting then
    ss.last = { at = now(), text = "every set is current" }
    return true, "every set is current"
  end
  local run = { dry = opts.dry == true, mode = opts.mode, only = opts.only, why = opts.why or "manual", desired = desired, plan = plan,
    results = {}, record = {}, queue = {}, gen = ataxiaPrioGen or 0,
    prevUnknown = ataxiaPrioSets and ataxiaPrioSets.unknown }
  ss.run = run
  -- While the sync stands on a set that is not the one the state names, no swap, restore or adoption may run
  -- (002 reads `unknown` for exactly that: the server's set is not the state's).
  if ataxiaPrioSets then ataxiaPrioSets.unknown = true end
  decide("sync start", run.why .. ": " .. table.concat(plan, ", ") .. (run.dry and " (dry)" or "")
    .. (run.mode and (" (" .. run.mode .. ")") or ""))
  ataxia_curingsetRefresh(protected(run, function(cs)
    if ss.run ~= run or run.over then return end
    local what, why2 = check(run)
    if what == "abort" then return abort(run, why2) end
    if not cs or not cs.current then
      run.failed = true
      result(run, "?", "stop", "could not read CURINGSET LIST")
      run.origin, run.at = nil, nil
      return finish(run, false)
    end
    -- Where to come back to: the set the server was on, unless that is a set a broken run left us on.
    local origin = cs.current
    local bash = ataxia.settings and ataxia.settings.bashcuring
    if s.visiting and s.visiting.set == cs.current and type(s.visiting.origin) == "string" then
      origin = s.visiting.origin
    elseif bash and type(bash.setname) == "string" and bash.setname:lower() == cs.current and not bash.active then
      origin = (type(bash.restoreTo) == "string" and bash.restoreTo ~= bash.setname and bash.restoreTo) or "normal"
    end
    run.origin, run.at = origin:lower(), cs.current
    local first, rest = {}, {}
    for _, set in ipairs(plan) do
      local n = (cs.set and cs.set[set]) or 0
      if n == 0 then
        -- Never created (22 of 22 sets are used): one line in the status, and nothing else.
        s.report[set] = { missing = true, at = now() }
        result(run, set, "skip", "the game has no set '" .. set .. "'" ..
          (desired[set].kind == "bash" and " (aconfig bashcuring install)" or ""))
      elseif n > 1 then
        run.failed = true
        result(run, set, "stop", "the game lists '" .. set .. "' " .. n .. " times")
      elseif set == run.at then
        first[#first + 1] = set
      else
        rest[#rest + 1] = set
      end
    end
    for _, set in ipairs(rest) do first[#first + 1] = set end
    run.queue = first
    nextSet(run)
  end), true)
  return true
end

-- ---------------------------------------------------------------------------
-- 4. THE AUTOMATIC RUN
-- ---------------------------------------------------------------------------

-- A row that differs was named once, in the run that read its set; after that run the set counts as current. So a session in
-- which no set has to be read says once which sets still wait for `apply` or `keep`. It sends nothing.
local function remindWaiting()
  local ss, s = session(), ataxia_curingSyncSettings()
  if ss.reminded then return end
  ss.reminded = true
  local desired, sets = ataxia_curingDesired(), {}
  for set, rep in pairs(s.report) do
    local n = desired[set] and type(rep) == "table" and count(rep.differs) or 0
    if n > 0 then sets[#sets + 1] = set .. " " .. n end
  end
  if #sets == 0 then return end
  table.sort(sets)
  say("SYNC -- priorities of the package wait for your word: " .. table.concat(sets, ", ") .. ". <cyan>levi curing sync status<reset> "
    .. "lists them; <cyan>levi curing sync apply <set><reset> takes them, <cyan>levi curing sync keep <set><reset> keeps yours.")
end

function ataxia_curingSyncAuto(why)
  local ss = session()
  local s = ataxia_curingSyncSettings()
  if ss.waitTimer then pcall(killTimer, ss.waitTimer); ss.waitTimer = nil end
  if s.auto == false then return false, "automatic sync is off" end
  if ss.run then return false, "a sync is already running" end
  if (ss.fails or 0) >= CS.MAX_FAILS then return false, ss.fails .. " runs failed this session" end
  local pending = ataxia_curingSyncPending()
  if #pending == 0 and not s.visiting then
    if ss.reloaded then
      ss.reloaded = nil
      unsettle()
    end
    ss.last = ss.last or { at = now(), text = "every set is current" }
    remindWaiting()
    return true, "every set is current"
  end
  local function later(reason, delay)
    ss.waitWhy = reason
    ss.waitTimer = tempTimer(delay, function() ss.waitTimer = nil; ataxia_curingSyncAuto(why) end)
    if ss.saidWait ~= reason then
      ss.saidWait = reason
      say("SYNC WAIT -- " .. #pending .. " curing set(s) to bring up to date; waiting: " .. reason .. ".")
      decide("sync wait", reason)
    end
    return false, reason
  end
  if ss.notBefore and now() < ss.notBefore then return later("a pause after a failed run", ss.notBefore - now()) end
  local ok, reason = ataxia_curingSyncIdle()
  if not ok then return later(reason, CS.IDLE_POLL) end
  ss.waitWhy, ss.saidWait = nil, nil
  return ataxia_curingSync({ why = why or "auto" })
end

-- The link dropped: a run stops at once (002 has set `offline`, so nothing more is sent).
function ataxia_curingSyncLinkDown()
  local run = session().run
  if run and not run.over then abort(run, "the link dropped") end
  local ss = session()
  if ss.waitTimer then pcall(killTimer, ss.waitTimer); ss.waitTimer = nil end
end

-- ---------------------------------------------------------------------------
-- 5. THE COMMAND: levi curing sync [dry|force|apply|keep|status|auto on|auto off]
-- ---------------------------------------------------------------------------

function ataxia_curingSyncStatus()
  local s, ss = ataxia_curingSyncSettings(), session()
  local desired = ataxia_curingDesired()
  local names = {}
  for set in pairs(desired) do names[#names + 1] = set end
  for set, r in pairs(s.report) do if r.missing and not desired[set] then names[#names + 1] = set end end
  table.sort(names)
  say("SYNC STATUS -- one table for every curing set")
  cecho("\n<grey>" .. string.rep("-", 60) .. "<reset>")
  cecho("\n  <grey>automatic       " .. (s.auto ~= false and "<green>ON" or "<grey>OFF") .. "<reset>")
  if ss.run then cecho("\n  <grey>running         <goldenrod>WAIT<grey> (" .. tostring(ss.run.current or "starting") .. ")<reset>") end
  if ss.waitWhy then cecho("\n  <grey>waiting         <goldenrod>WAIT<grey> " .. ss.waitWhy .. "<reset>") end
  if ss.unsettled then cecho("\n  <grey>server's set    <goldenrod>?<grey> not known; swaps stay off until a list names it<reset>") end
  if s.visiting then cecho("\n  <grey>left on         <indian_red>" .. tostring(s.visiting.set) .. "<grey> (goes back to " .. tostring(s.visiting.origin) .. ")<reset>") end
  for _, set in ipairs(names) do
    local e = desired[set]
    local rep = s.report[set] or {}
    if rep.missing then
      cecho("\n  <grey>" .. set .. string.rep(" ", math.max(1, 16 - #set)) .. "<indian_red>MISSING<grey> the game has no such set; never created<reset>")
    elseif e then
      local state = e.problem and "<indian_red>REFUSED" or (s.hash[set] == e.hash and "<green>DONE" or "<goldenrod>WAIT")
      local r = ss.results[set]
      cecho("\n  <grey>" .. set .. string.rep(" ", math.max(1, 16 - #set)) .. state .. " <white>" .. e.count .. "<grey> rows (" .. e.kind .. ")"
        .. (r and (", last: " .. r.what .. " -- " .. tostring(r.why)) or "") .. "<reset>")
      local function list(t, label)
        local affs = {}
        for aff in pairs(t or {}) do affs[#affs + 1] = aff end
        table.sort(affs)
        for _, aff in ipairs(affs) do
          cecho("\n    <grey>" .. label .. ": " .. aff .. " yours <white>" .. tostring(t[aff].have) .. "<grey>, package <white>"
            .. tostring(t[aff].want) .. "<reset>")
        end
      end
      list(rep.yours, "yours (kept)")
      list(rep.differs, "differs from the package")
      local changed, kept = {}, {}
      for aff, p in pairs(rep.pinned or {}) do if p.changed then changed[aff] = p else kept[aff] = p end end
      list(changed, "package changed, yours kept")
      list(kept, "kept by you (pinned)")
      if rep.applied and rep.applied.rows then
        local affs = {}
        for aff in pairs(rep.applied.rows) do affs[#affs + 1] = aff end
        table.sort(affs)
        for _, aff in ipairs(affs) do
          local a = rep.applied.rows[aff]
          cecho("\n    <grey>applied: " .. aff .. " yours was <white>" .. tostring(a.was) .. "<grey>, now the package's <white>"
            .. tostring(a.now) .. "<reset>")
        end
      end
    end
  end
  if s.recordFile then
    cecho("\n  <grey>record file     <white>" .. tostring(s.recordRows) .. "<grey> rows last added to <white>" .. s.recordFile
      .. "<grey> (the newest " .. CS.RECORD_MAX .. " are kept)<reset>")
  end
  if ss.last then cecho("\n  <grey>last run        <white>" .. tostring(ss.last.text) .. "<reset>") end
  cecho("\n")
end

-- KEEP: the player's value of each row that differs (by the last read, `levi curing sync status`) is PINNED: never
-- written by itself, whatever the package does later; only `apply <set> <affliction>` takes the package's value again.
-- It sends nothing. Returns the number of rows pinned.
function ataxia_curingSyncKeep(set, aff)
  local s = ataxia_curingSyncSettings()
  local n = 0
  for name, rep in pairs(s.report) do
    if (not set or name == set) and type(rep) == "table" then
      for _, k in ipairs({ "yours", "differs" }) do
        for a, row in pairs(rep[k] or {}) do
          if not aff or a == aff then
            s.pinned[name] = s.pinned[name] or {}
            s.pinned[name][a] = { want = row.want, have = row.have, at = now() }
            rep.pinned = rep.pinned or {}
            rep.pinned[a] = { have = row.have, want = row.want, changed = false }
            rep[k][a] = nil
            n = n + 1
          end
        end
      end
    end
  end
  save()
  return n
end

function ataxia_curingSyncCommand(arg, set, aff)
  arg = (arg or ""):lower()
  set = set and set:lower() or nil
  aff = aff and aff:lower() or nil
  local s = ataxia_curingSyncSettings()
  if arg == "status" then return ataxia_curingSyncStatus() end
  if arg == "auto on" or arg == "auto off" then
    s.auto = (arg == "auto on")
    save()
    return say("Automatic curing sync " .. (s.auto and "<green>ON" or "<grey>OFF") .. "<reset>.")
  end
  if arg == "keep" then
    local n = ataxia_curingSyncKeep(set, aff)
    if n == 0 then
      return say("SYNC KEEP -- nothing to keep" .. (set and (" in " .. set) or "") .. ". <cyan>levi curing sync status<reset> lists "
        .. "the rows that differ (after a run or <cyan>levi curing sync dry<reset>).")
    end
    return say("SYNC KEEP -- " .. n .. " rows are yours now and will never be written by the sync, even when the package "
      .. "changes them. <cyan>levi curing sync apply <set> <affliction><reset> takes the package's value again.")
  end
  -- `apply` alone, and `dry`, read and show; they write nothing. `apply <set>` writes that set's rows.
  local preview = (arg == "apply" and not set)
  local mode = (arg == "apply" and set) and "apply" or nil
  local ok, why = ataxia_curingSync({ dry = arg == "dry" or preview, force = arg == "force", mode = mode, set = set,
    only = mode and aff or nil, why = "levi curing sync " .. arg .. (set and (" " .. set) or "") .. (aff and (" " .. aff) or "") })
  if not ok then
    say("SYNC HOLD -- " .. tostring(why) .. ".")
  elseif why then
    say("SYNC DONE -- " .. why .. ".")
  elseif preview then
    say("SYNC APPLY PREVIEW -- reading the curing sets; nothing will be written. Then: <cyan>levi curing sync apply "
      .. "<set><reset> for one set, or <cyan>levi curing sync apply <set> <affliction><reset> for one row.")
  else
    say("SYNC -- reading the curing sets" .. (arg == "dry" and " (dry: nothing will be written)" or "") .. "...")
  end
end

-- ---------------------------------------------------------------------------
-- 6. HOOKS: the link, and a reload of the package while logged in
-- ---------------------------------------------------------------------------
if ataxiaTemp.curingSyncDownH then pcall(killAnonymousEventHandler, ataxiaTemp.curingSyncDownH) end
ataxiaTemp.curingSyncDownH = registerAnonymousEventHandler("sysDisconnectionEvent", "ataxia_curingSyncLinkDown")

-- A reimport runs this file again; login (levilogin) does not follow it. A Mudlet start has no character yet: its
-- login calls ataxia_curingSyncAuto itself.
if ataxiaTemp.curingSyncLoadT then pcall(killTimer, ataxiaTemp.curingSyncLoadT); ataxiaTemp.curingSyncLoadT = nil end
-- A run of the old code (a reload while it ran) would answer every new run "already running" for ever. It ends here,
-- sends nothing, and the automatic run below takes over (settings.visiting brings the server back).
do
  local ss = ataxiaTemp.curingSync
  local old = ss and ss.run
  if old then
    for _, k in ipairs({ "readTimer", "confirmTimer", "stepTimer" }) do
      if old[k] then pcall(killTimer, old[k]) end
    end
    if old.noSuchTrigger then pcall(killTrigger, old.noSuchTrigger) end
    old.over = true
    ss.run = nil
    ss.reloaded = true
  end
end
if gmcp and gmcp.Char and gmcp.Char.Name then
  ataxiaTemp.curingSyncLoadT = tempTimer(CS.LOAD_DELAY, function()
    ataxiaTemp.curingSyncLoadT = nil
    ataxia_curingSyncAuto("reload")
  end)
end
