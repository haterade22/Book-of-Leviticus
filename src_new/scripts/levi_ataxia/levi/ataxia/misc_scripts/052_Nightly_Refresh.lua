--[[mudlet
type: script
name: Nightly Refresh
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- NIGHTLY REFRESH -- once a day, ask the game again for what the knowledge base is built from.
--
-- The maintainer, 2026-12-17: "We shouldve updated that graph with live data since you had the mcp ... You
-- shouldve search for any changes to the class you were working on, immediately fixes immediately and keep
-- ongoing". A class job starts with live data (tools/class_fresh.py), and the records it reads must not be old.
-- At a set hour of the local day this script runs `kbcapture` (misc_scripts/025):
--   * EVERY day: `classlead list` and `classlead show <n>` for every report (about 5 minutes), the open ones first: THE ORDER below;
--   * ONE weekday a week (default Sunday): also the whole ABADMIN sweep (`ABADMIN SHOW 1-4000`, about 45 minutes).
-- tools/class_fresh.py calls ABADMIN STALE after 8 days and the classleads after 2 (the maintainer, 2026-12-17).
-- The answers go to <profile>/kb_capture.txt; the PM session imports them (kb/README.md, "The nightly refresh").
--
-- WHO GETS IT. ON for the maintainer's own character only (`ataxia_isMaintainer()`, misc_scripts/038: the
-- own-items pattern), OFF for every other player until that player types `levi refresh nightly on`. A saved
-- on or off beats that default. The default is read at each look, never written into the saved setting.
--
-- IT STARTS ONLY WHEN ALL OF THESE HOLD (a refused look names its reason: `levi refresh nightly status`):
--   * the switch is on and there is a run due today (classleads each day; the sweep on its weekday, or one more
--     than 7 days overdue, or a sweep that was stopped);
--   * the local hour is the set hour (default 5) or later;
--   * we are logged in (GMCP has a character) and the link is not marked down;
--   * the last send that is not a known automatic one is 20 minutes old or older (see "Player or automatic" below);
--   * `ataxia_curingSyncIdle()` (ataxia/010: the same test that lets the curing sets sync: no bashing, no wade, no
--     basher, no attacker, no combat timer, no class set, no group fight, no affliction, no queued priority writes);
--   * no fight of our own either: a fight recording, damage dealt, or damage TAKEN (bashStats.lastIncomingAt)
--     or a paladin's attack within two minutes;
--   * no wade (`ataxiaBasher.inMnemosyne`, the signal that the curing profile, the boons and the flee rules ride;
--     `run.active` is NOT read: it is false while reporting is off and can stay true after a guessed exit),
--     no leave-on-a-guess window, no wade recording;
--     (the basher is one of its reasons) and no other capture runs.
--
-- WHILE IT RUNS it looks again at each answer and each minute, and STOPS (after the current answer) on: a fight, a wade,
-- the basher on, the curing idle check failing, the link marked down, a disconnect, a reconnect or a login, GMCP gone, two answers
-- in a row that timed out (the link is gone; a `classlead show` that times out is a missing report, not a link loss), `levi refresh
-- nightly off`, or ANY send that is not the capture's own. A stopped run GOES ON WHERE IT STOPPED after the next N.IDLE seconds of idle time,
-- at most N.STARTS starts a day (v4.7.847; `kbcapture stop` and a start that fails end it for the day). What is left is in the saved setting
-- (`left`), so the next day's sweep goes on at its next ABADMIN id too. The sweep is marked at its START and cleared only when it ends done, so
-- a crash also leaves it due the next day (`left` is written at a stop, so a crash goes back to the last stop). The main window shows
-- two lines a start, the start and the end (the capture is quiet: ataxiaKB.start opts.quiet); the game's answers are hidden as in any kbcapture.
--
-- THE ORDER (v4.7.847). OURS, 2026-12-22: 105 answers in 71 s, 1 to 104 in rising order, then a stop; not one of the reports that are still
-- open was reached. So: the reports whose decision is still to come and the numbers above the top, newest first; then the approved ones
-- (their status changes once more, when the change is live); then the rest, newest first. The game's list names no status, so each answer's
-- status is remembered in the saved setting (`status`, "499" -> "Submitted"), and N.OPEN_START is the list until a report was answered here.
--
-- PLAYER OR AUTOMATIC. Mudlet does not send the typed text when an alias matches: the alias script calls `send`, so an alias, a key and a
-- mapper speedwalk all arrive as script sends (Host.cpp: `if (!mAliasUnit.processDataStream(command)) mTelnet.sendData(...)`), and the
-- depth of a send says nothing about who started it. So this is the safe way round: ANY send counts as the player's, and resets the idle
-- clock and stops a run, EXCEPT a send that carries a mark, `ataxiaTemp.sendMark`, set around the call by its owner:
--   "kbcapture"                   the capture's own `send` and `more` (025 ataxiaKB.ownSend): ignored;
--   AUTOMATIC (below), the known automatic senders, each marked the same way: ignored, so they neither stop a run nor reset the idle clock:
--     "bard compose timer"        timers/.../my_timers/004_Bard_Performance.lua (ataxiaBasher_bardCompose every 15 minutes);
--     "battlefury perceive timer" timers/.../my_timers/001_Battlefury_Perceive.lua (a one-second timer in a fight);
--     "ndb honours"               ataxia_ndb/006_ataxiaNDB_Success.lua (the `honours` the NDB sends by itself: a mindnet lookup starts it);
--     "horn of plenty"            misc_scripts/022_Horn_Of_Plenty.lua (GET and EAT from the horn, and the Obligate Carnivore's corpse EAT: a hunger line);
--     "gold pickup"               leviticus/009_GET_GOLD.lua and misc_scripts/038 ataxia_queueGold (the gold of a corpse; it stopped the run of 2026-12-22).
-- ACCEPTED, not marked (found by grep for a sender driven by a timer or an event that can run while the player idles; each stops the run, the
-- safe side): the auto-follow (update_stuff/001), the room updates (update_stuff/002 form bubble; 003 beckon, wsalute, get), the defence
-- re-ups (deffing/002, 007), the Glass Lily (misc_scripts/024), the weapon scan (misc_scripts/023), the login timers (login/001), the
-- parry and guard sends of the prompt (010_Prompt_Running), the mnemosyne and basher senders (a wade or a fight, which the gate refuses
-- anyway) and every curing write (an affliction, which the curing idle check refuses).
-- An unknown send always counts as the player. A new automatic sender that runs while nobody plays is added here with its file.
-- UNVERIFIED in the live game: that `sysDataSendRequest` is raised inside `send()` (so the mark is still set when the handler runs); if it is not,
-- the Bard timer reads as the player (the idle clock resets; nothing floods).
--
-- `levi refresh nightly on|off|default|status|hour <0-23>|weekday <sun..sat>` (aliases/.../213). The date of each last run is
-- on ataxiaTemp.nightly (this session) and in the saved setting ataxia.settings.nightlyRefresh.

ataxia = ataxia or {}
ataxiaTemp = ataxiaTemp or {}
ataxiaNightly = ataxiaNightly or {}
local N = ataxiaNightly

N.IDLE = 20 * 60        -- seconds without a human command
N.TICK = 60             -- seconds between two looks
N.FIGHT_FOR = 120       -- seconds after damage dealt or taken, or a paladin's attack, that count as a fight
N.HOUR = 5              -- default local hour
N.WEEKDAY = 1           -- default sweep day: os.date("*t").wday, 1 = Sunday
N.OVERDUE = 7           -- a sweep older than this many days is due on any day
N.STARTS = 3            -- starts a day: the first one, and two that go on after a stop
N.TIMEOUTS = 2          -- answers in a row that timed out: the link is gone
N.CLASSLEAD_TOP = 500   -- default highest classlead report number we know (2026-12-17: the highest is 500; kb/raw/classleads/reports)
N.CLASSLEAD_AHEAD = 20  -- numbers asked above the highest answered one, for new reports
-- The rank of a report's status (tools/kb_classleads.py STAGES): 1 = the decision is still to come, 2 = approved, not live yet; any other = 3.
N.STATUS_RANK = { Submitted = 1, Unsubmitted = 1, Approved = 2, ["Approved in Principle"] = 2 }
-- The 52 reports with the status Submitted in kb/raw/classleads/reports (2026-12-24, 457 reports).
N.OPEN_START = { 132, 199, 204, 350, 352, 353, 358, 362, 365, 367, 371, 372, 379, 383, 385, 391, 396, 397, 405, 409, 410, 411, 412, 413,
  418, 420, 434, 435, 437, 439, 441, 442, 445, 449, 453, 454, 460, 469, 470, 471, 472, 473, 474, 475, 477, 482, 487, 489, 490, 494, 497, 499 }
N.DAYS = { sun = 1, mon = 2, tue = 3, wed = 4, thu = 5, fri = 6, sat = 7 }
-- the known automatic senders: the mark each sets around its send (ataxiaTemp.sendMark) -> its file (see PLAYER OR AUTOMATIC)
N.AUTOMATIC = { ["bard compose timer"] = "my_timers/004_Bard_Performance.lua", ["battlefury perceive timer"] = "my_timers/001_Battlefury_Perceive.lua",
  ["ndb honours"] = "ataxia_ndb/006_ataxiaNDB_Success.lua", ["horn of plenty"] = "misc_scripts/022_Horn_Of_Plenty.lua",
  ["gold pickup"] = "leviticus/009_GET_GOLD.lua, misc_scripts/038_Own_Items.lua" }
N.OWN_MARK = "kbcapture"

local function say(text)
  if leviEcho then leviEcho("kb", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

local function cfg()
  ataxia.settings = ataxia.settings or {}
  if type(ataxia.settings.nightlyRefresh) ~= "table" then
    local bad = ataxia.settings.nightlyRefresh
    ataxia.settings.nightlyRefresh = {}
    if bad ~= nil and not ataxiaTemp.nightlyCfgSaid then
      ataxiaTemp.nightlyCfgSaid = true
      say("<goldenrod>REFRESH<reset> -- the saved nightly setting was not a table (" .. type(bad) .. "); the defaults are back.")
    end
  end
  local c = ataxia.settings.nightlyRefresh
  if type(c.hour) ~= "number" or c.hour < 0 or c.hour > 23 then c.hour = N.HOUR end
  if type(c.weekday) ~= "number" or c.weekday < 1 or c.weekday > 7 then c.weekday = N.WEEKDAY end
  if type(c.classleadTop) ~= "number" then c.classleadTop = N.CLASSLEAD_TOP end
  if type(c.status) ~= "table" then c.status = {} end          -- string keys: a table with holes and number keys is no list in a JSON backup
  if type(c.left) ~= "table" then c.left = nil end
  return c
end
N.cfg = cfg

-- Session state is on ataxiaTemp, never under the saved `ataxia`.
local function tmp()
  ataxiaTemp.nightly = ataxiaTemp.nightly or {}
  return ataxiaTemp.nightly
end

local function save()
  if type(ataxia_saveSettings) == "function" then pcall(ataxia_saveSettings) end
end

function N.now() return getEpoch() end
function N.dateFn() return os.date("*t") end

local function today(t) return string.format("%04d-%02d-%02d", t.year, t.month, t.day) end

local function dayNumber(str)
  local y, m, d = tostring(str or ""):match("^(%d+)-(%d+)-(%d+)$")
  if not y then return nil end
  return math.floor(os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }) / 86400)
end

-- The switch: a saved on or off, else ON for the maintainer's own character only.
function N.enabled()
  local c = cfg()
  if c.enabled ~= nil then return c.enabled == true, "set by the player" end
  if type(ataxia_isMaintainer) == "function" and ataxia_isMaintainer() then return true, "the default for this character" end
  return false, "the default for other players"
end

-- ---------------------------------------------------------------------------------------------
-- Human or automatic
-- ---------------------------------------------------------------------------------------------
function N.stop(why)
  local s = tmp()
  if not s.running or s.stopWhy then return end
  s.stopWhy = why
  if ataxiaKB and ataxiaKB.stop then ataxiaKB.stop() end
end

-- A send of a known automatic sender, marked around the call (the owner file calls this; the mark is cleared also when the send fails).
function ataxia_sendMarked(mark, ...)
  ataxiaTemp.sendMark = mark
  local ok, err = pcall(send, ...)
  ataxiaTemp.sendMark = nil
  if not ok then error(err, 0) end
  return err
end

-- Every command that leaves the client (an alias, a key and a speedwalk arrive here too).
function N.onSend(_, command)
  local s = tmp()
  local mark = ataxiaTemp.sendMark
  if mark == N.OWN_MARK or (mark ~= nil and N.AUTOMATIC[mark]) then return end   -- the capture's own, or a known automatic sender
  s.foreign = tostring(command or "")
  s.lastSend = N.now()
  if s.running then N.stop("a send that is not the capture's (" .. s.foreign .. ")") end
end

-- ---------------------------------------------------------------------------------------------
-- The gate
-- ---------------------------------------------------------------------------------------------
function N.connected()
  local ok = type(gmcp) == "table" and type(gmcp.Char) == "table" and (gmcp.Char.Name ~= nil or gmcp.Char.Status ~= nil)
  if not ok then return false end
  if ataxiaPrioSets and ataxiaPrioSets.offline then return false end
  return true
end

function N.inWade()
  if ataxiaBasher and ataxiaBasher.inMnemosyne == true then return true end
  if ataxiaTemp.mnemLeaveGuess then return true end     -- left on a guess: SURVEY is asked again, we may still be inside
  if ataxiaTemp.wadeRec then return true end
  return false
end

function N.inFight()
  local now = N.now()
  if ataxiaTemp.fightlog then return true end
  local b = type(bashStats) == "table" and bashStats or {}
  for _, at in ipairs({ tonumber(b.lastDamageAt) or -1e9, tonumber(b.lastIncomingAt) or -1e9, tonumber(ataxiaTemp.fightingPaladinAt) or -1e9 }) do
    if now - at <= N.FIGHT_FOR then return true end
  end
  return false
end

-- The starts of today.
local function starts(c, d) return c.startsDate == d and tonumber(c.starts) or 0 end

-- Which run is due today: "full" (classleads and the ABADMIN sweep), "classleads", or nil, and the reason. A run that was stopped today is due.
function N.due()
  local c, t = cfg(), N.dateFn()
  local d = today(t)
  if starts(c, d) >= N.STARTS then return nil, "no more starts today (" .. d .. ")" end
  if c.left and c.left.date == d then return c.left.kind end
  local sweep = false
  if c.lastSweepDate ~= d then
    local age = dayNumber(c.lastSweepDate) and (dayNumber(d) - dayNumber(c.lastSweepDate)) or nil
    sweep = t.wday == c.weekday or c.sweepRetry == true or age == nil or age > N.OVERDUE
  end
  if sweep then return "full" end
  if c.lastDate ~= d then return "classleads" end
  return nil, "today's run is done (" .. d .. ")"
end

function N.gate()
  local c, s, t = cfg(), tmp(), N.dateFn()
  local on, why = N.enabled()
  if not on then return "the switch is off (" .. why .. "; levi refresh nightly on)" end
  local kind, done = N.due()
  if not kind then return done end
  if t.hour < c.hour then return "before the set hour (" .. c.hour .. ":00 local)" end
  if s.running or (ataxiaTemp.kbcap and ataxiaTemp.kbcap.running) then return "a capture is running" end
  if not N.connected() then return "not connected and logged in" end
  if s.stoppedAt and N.now() - s.stoppedAt < N.IDLE then
    return string.format("the run was stopped %d min ago, it goes on after %d", math.floor((N.now() - s.stoppedAt) / 60), N.IDLE / 60)
  end
  local idle = N.now() - (s.lastSend or N.now())
  if idle < N.IDLE then return string.format("not idle: the last command of yours was %d min ago, %d needed", math.floor(idle / 60), N.IDLE / 60) end
  if type(ataxia_curingSyncIdle) ~= "function" then return "the curing idle check (ataxia/010) is not loaded" end
  local idleOk, idleWhy = ataxia_curingSyncIdle()
  if not idleOk then return "not idle for curing: " .. tostring(idleWhy) end   -- also the basher, a wade, an attacker, an affliction
  if N.inWade() then return "a wade is running" end
  if N.inFight() then return "a fight is on" end
  if not (ataxiaKB and ataxiaKB.start) then return "the capture script (025) is not loaded" end
  return nil, kind
end

-- ---------------------------------------------------------------------------------------------
-- The run
-- ---------------------------------------------------------------------------------------------
-- The report numbers in the order of asking (THE ORDER, at the top).
function N.classleadOrder()
  local c, first = cfg(), {}
  for _, n in ipairs(N.OPEN_START) do first[n] = true end
  local groups = { {}, {}, {} }
  for n = c.classleadTop + N.CLASSLEAD_AHEAD, 1, -1 do
    local st = c.status[tostring(n)]
    local rank = (n > c.classleadTop and 1) or (st and (N.STATUS_RANK[st] or 3)) or (first[n] and 1) or 3
    table.insert(groups[rank], n)
  end
  local out = {}
  for _, g in ipairs(groups) do for _, n in ipairs(g) do out[#out + 1] = n end end
  return out
end

-- The commands of a run. After a stop: only what is left (today: of the whole run; on a later day: of the sweep, and the classleads anew).
function N.commands(kind)
  local c, cmds = cfg(), {}
  local left = c.left
  if left and left.date == today(N.dateFn()) then
    if left.list then cmds[1] = "classlead list" end
    for n in tostring(left.shows or ""):gmatch("%d+") do cmds[#cmds + 1] = "classlead show " .. n end
  else
    cmds[1] = "classlead list"
    for _, n in ipairs(N.classleadOrder()) do cmds[#cmds + 1] = "classlead show " .. n end
  end
  if kind == "full" then
    for _, a in ipairs(ataxiaKB.abilityCommands(N.sweepFrom())) do cmds[#cmds + 1] = a end
  end
  return cmds
end

-- The first ABADMIN id to ask, and the date of the first part of this sweep: after a stop the next id, unless that part is too old.
function N.sweepFrom()
  local left, d = cfg().left, today(N.dateFn())
  local from, began = left and tonumber(left.abadmin), left and dayNumber(left.began)
  if from and began and dayNumber(d) - began >= 0 and dayNumber(d) - began <= N.OVERDUE then return from, left.began end
  return 1, d
end

-- What a stopped run did not ask, as plain values. An answer that timed out just before the stop is asked again: the link may have been gone.
local function whatIsLeft(s)
  local left = { date = s.date, kind = s.kind, began = s.began }
  local shows = {}
  for i = (s.good or 0) + 1, #s.cmds do
    local cmd = s.cmds[i]
    local n, id = cmd:match("^classlead show (%d+)$"), cmd:match("^abadmin show (%d+)$")
    if n then shows[#shows + 1] = n
    elseif id then left.abadmin = tonumber(id); break          -- they stand last, in rising order
    else left.list = true end
  end
  left.shows = table.concat(shows, ",")
  if not (left.list or left.abadmin or #shows > 0) then return nil end
  return left
end

-- While it runs: the reasons to stop.
function N.recheck()
  local s = tmp()
  if not s.running or s.stopWhy then return end
  if N.inFight() then return N.stop("a fight began") end
  if N.inWade() then return N.stop("a wade began") end
  if ataxiaBasher and ataxiaBasher.enabled then return N.stop("the basher was turned on") end
  if ataxiaPrioSets and ataxiaPrioSets.offline then return N.stop("the link is down") end
  if not N.connected() then return N.stop("the character is gone (not logged in)") end
  if type(ataxia_curingSyncIdle) == "function" then
    local idleOk, idleWhy = ataxia_curingSyncIdle()                  -- an attacker, an affliction (a curse with no damage line), a group fight
    if not idleOk then return N.stop("not idle for curing: " .. tostring(idleWhy)) end
  end
end

function N.onLink(event)
  if tmp().running then N.stop("the link changed (" .. tostring(event) .. ")") end
end

function N.onAnswer(cmd, lines, timedOut)
  local s = tmp()
  s.asked = (s.asked or 0) + 1
  if not timedOut then s.good = s.asked end                -- whatIsLeft
  -- A `classlead show` of a number that does not exist may be answered with the refusal line only, or not at all (tools/kb_classleads.py:66
  -- holds the one refusal text, SINGLE): it is a miss, never a sign of a lost link, and does not touch the count. Only the commands that always
  -- answer (`classlead list`, `abadmin show`) count.
  if not tostring(cmd or ""):match("^classlead show ") then
    s.timeouts = timedOut and ((s.timeouts or 0) + 1) or 0
  end
  if (s.timeouts or 0) >= N.TIMEOUTS then N.stop(N.TIMEOUTS .. " answers in a row timed out: the link is gone") end
  N.recheck()
  if not tostring(cmd or ""):match("^classlead show (%d+)$") then return end
  local id
  for _, l in ipairs(lines or {}) do
    if not id then
      id = l:match("^Report #(%d+)")
      if id then
        local c = cfg()
        if tonumber(id) > c.classleadTop then c.classleadTop = tonumber(id) end
      end
    else
      -- "Submitted by: Anonymous      Status      : Finalised                Archived" (kb/raw/classleads/reports/1.txt)
      local st = l:match("^Submitted by:.-%sStatus%s*:%s*(%S.*)$")
      if st then cfg().status[id] = st:gsub("%s%s.*$", ""):gsub("%s+$", ""); return end
    end
  end
end

function N.onDone(stopped, st)
  local s, c = tmp(), cfg()
  s.running = false
  local n = tostring(st and st.done or 0)
  if stopped then
    s.lastResult = "stopped"
    s.stoppedAt = N.now()
    if s.kind == "full" then c.sweepRetry = true end
    if s.cmds then c.left = whatIsLeft(s) end
    if not s.stopWhy then c.starts = N.STARTS end             -- `kbcapture stop`: the player's word, for today
    local used = starts(c, s.date)
    say("<goldenrod>REFRESH STOPPED<reset> -- " .. tostring(s.stopWhy or "kbcapture stop") .. "; " .. n
      .. " answer(s) kept in the capture file. " .. ((c.left and used < N.STARTS and N.enabled())
        and string.format("It goes on here after %d idle minutes (start %d of %d today is done).", N.IDLE / 60, used, N.STARTS)
        or "Not tried again today."))
  else
    s.lastResult = "done"
    c.left = nil
    if s.kind == "full" then c.sweepRetry = false end         -- marked at the start; cleared only by a run that ended done
    say("<green>REFRESH DONE<reset> -- " .. n .. " answer(s) written to " .. ataxiaKB.path()
      .. ". The PM session imports them (kb/README.md, the nightly refresh)."
      .. ((s.kind == "full" and s.began and s.began ~= s.date) and (" The first part of this sweep is of " .. s.began .. ".") or ""))
  end
  s.stopWhy, s.foreign, s.timeouts, s.cmds = nil, nil, 0, nil
  save()
end

-- Start the run that is due, if the gate allows. Returns true, or false and the reason.
-- A look that starts nothing: `status` shows the reason, and the decision log gets one row when it CHANGES. Until 2026-12-21 it was only
-- on ataxiaTemp, so four days with no run (OURS, 2026-12-17 to 2026-12-21) could not be explained from any log. Two reasons that
-- differ only in a number (the idle minutes) are one; at most N.HOLD_ROWS rows a day.
N.HOLD_ROWS = 20

local function held(why)
  local s, d = tmp(), today(N.dateFn())
  s.lastReason = why
  if s.holdDay ~= d then s.holdDay, s.holdRows, s.holdKey = d, 0, nil end
  local key = why:gsub("%d+", "#")
  if key ~= s.holdKey and s.holdRows < N.HOLD_ROWS then
    s.holdKey, s.holdRows = key, s.holdRows + 1
    if ataxia_decision then
      pcall(ataxia_decision, "refresh", "hold", why .. (s.holdRows == N.HOLD_ROWS and " (the last row of today)" or ""))
    end
  end
  return false, why
end

function N.run()
  local why, kind = N.gate()
  if why then return held(why) end
  local c, s, t = cfg(), tmp(), N.dateFn()
  local ok, cmds = pcall(N.commands, kind)
  if not ok or type(cmds) ~= "table" or #cmds == 0 then
    return held("no command list: " .. tostring(cmds))
  end
  local d = today(t)
  local goesOn = c.left ~= nil and c.left.date == d
  s.running, s.stopWhy, s.foreign, s.timeouts, s.kind, s.holdKey = true, nil, nil, 0, kind, nil
  s.cmds, s.asked, s.good, s.date, s.stoppedAt = cmds, 0, 0, d, nil
  s.began = kind == "full" and select(2, N.sweepFrom()) or d
  c.starts = starts(c, d) + 1                                -- before the start: a run that fails counts
  c.startsDate = d
  c.lastDate = d
  if kind == "full" then c.lastSweepDate, c.sweepRetry = today(t), true end   -- retry stays set until a run ends done (a crash leaves it)
  save()
  say("<dark_turquoise>REFRESH<reset> -- the " .. (goesOn and ((kind == "full" and "weekly" or "nightly") .. " capture goes on where it stopped ("
      .. #cmds .. " questions left, start " .. c.starts .. " of " .. N.STARTS .. " today")
    or kind == "full" and "weekly capture starts (the classlead reports, then the ABADMIN records; about 50 minutes"
    or "nightly capture starts (the classlead reports; about 5 minutes") .. ", output hidden). Any send that is not its own stops it: an alias, a key, a speedwalk.")
  local okStart, started = pcall(ataxiaKB.start, cmds, { abilityRun = kind == "full", quiet = true, onAnswer = N.onAnswer, onDone = N.onDone })
  if not okStart or not started then
    s.running, s.cmds, c.starts = false, nil, N.STARTS
    save()
    s.lastReason = okStart and "kbcapture refused to start" or ("kbcapture failed to start: " .. tostring(started))
    if not okStart and ataxiaTemp.kbcap and ataxiaTemp.kbcap.running and ataxiaKB.stop then ataxiaKB.stop() end   -- no capture runs on after REFRESH FAILED
    say("<indian_red>REFRESH FAILED<reset> -- " .. s.lastReason .. ". Not tried again today.")
    return false, s.lastReason
  end
  s.lastReason = "started (" .. kind .. ")"
  return true
end

-- One look every N.TICK seconds. The next look is armed BEFORE the work, so an error in the work cannot stop the clock.
function N.tick()
  local s = tmp()
  if tempTimer then s.timer = tempTimer(N.TICK, N.tick) end
  local ok, err
  if s.running then ok, err = pcall(N.recheck) else ok, err = pcall(N.run) end
  if not ok then held("error: " .. tostring(err)) end
end

function N.status()
  local c, s = cfg(), tmp()
  local on, why = N.enabled()
  local idle = s.lastSend and math.floor((N.now() - s.lastSend) / 60) or 0
  local days = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
  say("<dark_turquoise>REFRESH<reset> -- nightly " .. (on and "<green>ON<reset>" or "<indian_red>OFF<reset>") .. " (" .. why .. ") at "
    .. c.hour .. ":00 local, sweep on " .. days[c.weekday] .. ". Last classleads: " .. tostring(c.lastDate or "never") .. ", last sweep: "
    .. tostring(c.lastSweepDate or "never") .. ", starts today: " .. starts(c, today(N.dateFn())) .. " of " .. N.STARTS .. " (" .. tostring(s.lastResult or "not this session") .. "). Idle " .. idle
    .. " min. Last answer of the gate: " .. tostring(s.lastReason or "not asked yet") .. ".")
end

function N.command(arg)
  local c = cfg()
  arg = tostring(arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "on" then
    c.enabled = true; save(); say("<green>REFRESH ON<reset> -- the capture runs from " .. c.hour .. ":00 local, when you are idle.")
  elseif arg == "off" then
    c.enabled = false; save(); say("<indian_red>REFRESH OFF<reset> -- no nightly capture. `levi refresh nightly on` turns it back on.")
    N.stop("you turned it off")
  elseif arg == "default" then
    c.enabled = nil; save()
    local on, why = N.enabled()
    if not on then N.stop("you went back to the default, which is off for this character") end
    say("<dark_turquoise>REFRESH<reset> -- back to the default for this character: " .. (on and "ON" or "OFF") .. " (" .. why .. ").")
  elseif arg:match("^hour%s+%d+$") then
    local h = tonumber(arg:match("(%d+)"))
    if h > 23 then say("<indian_red>REFRESH<reset> -- the hour is 0 to 23."); return end
    c.hour = h; save(); say("<dark_turquoise>REFRESH<reset> -- the capture runs from " .. h .. ":00 local.")
  elseif arg:match("^weekday%s+%a+$") then
    local d = N.DAYS[arg:match("weekday%s+(%a%a%a)")]
    if not d then say("<indian_red>REFRESH<reset> -- weekday sun, mon, tue, wed, thu, fri or sat."); return end
    c.weekday = d; save(); say("<dark_turquoise>REFRESH<reset> -- the full sweep runs on " .. arg:match("weekday%s+(%a+)") .. ".")
  elseif arg == "" or arg == "status" then
    N.status()
  else
    say("<goldenrod>REFRESH<reset> -- levi refresh nightly on | off | default | status | hour <0-23> | weekday <sun..sat>")
  end
end

-- ---------------------------------------------------------------------------------------------
-- Load: the handlers, the stamp and the timer (a reload kills the old ones first)
-- ---------------------------------------------------------------------------------------------
local function arm()
  local s = tmp()
  s.lastSend = N.now()    -- a load is not idle
  for _, k in ipairs({ "sendHandler", "connHandler", "discHandler", "loginHandler" }) do
    if s[k] and killAnonymousEventHandler then pcall(killAnonymousEventHandler, s[k]) end
  end
  if registerAnonymousEventHandler then
    s.sendHandler = registerAnonymousEventHandler("sysDataSendRequest", N.onSend)
    s.connHandler = registerAnonymousEventHandler("sysConnectionEvent", N.onLink)
    s.discHandler = registerAnonymousEventHandler("sysDisconnectionEvent", N.onLink)
    s.loginHandler = registerAnonymousEventHandler("logged in", N.onLink)
  end
  if s.timer and killTimer then pcall(killTimer, s.timer) end
  if tempTimer then s.timer = tempTimer(N.TICK, N.tick) end
  cfg()
end
N.arm = arm
arm()
