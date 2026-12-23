--[[mudlet
type: script
name: Caravan Pillage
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

-- `pillage`: the maintainer presses once and the caravan is pillaged until he stops it or it is empty (2026-12-16).
-- Docs: .claude/projects/caravans/README.md. Game lines: kb/mechanics/caravans.md, "Pillage".
-- One cycle: `queue add bal caravan pillage` (the game holds it until balance; NEVER addclearfull, it wipes the queue),
-- "You begin rifling ..." (the cycle runs), about 20 s later "You make off with ..." (a take), then the next cycle.
-- All state is on ataxiaTemp.caravan (session only). Every stop gives one echo with its reason.
ataxiaTemp = ataxiaTemp or {}

local WATCH_SECONDS = 30   -- no begin or take line this long after a send: something unknown happened
local BURST_PERCENT = 15   -- the backstop: health lost this share of max or more ...
local BURST_SECONDS = 10   -- ... within this many seconds (peak of the window minus now; GMCP vitals)
local PENDING_SECONDS = 25 -- a stop before the begin line leaves a pillage in the game's queue: no second one for this long

local function st() return ataxiaTemp.caravan end

local function say(text) leviEcho("caravan", text) end

local function totalsText(s)
  local parts = {}
  for _, name in ipairs(s.order or {}) do parts[#parts + 1] = s.totals[name] .. " " .. name end
  if #parts == 0 then return "nothing taken" end
  return table.concat(parts, ", ")
end

local function killWatch(s)
  if s.watch then killTimer(s.watch); s.watch = nil end
end

local function armWatch(s)
  killWatch(s)
  s.watch = tempTimer(WATCH_SECONDS, function() leviCaravan_watchdog() end)
end

-- Stop, always the same way: timer, handlers, one echo with the reason. Returns false when not running (says so).
function leviCaravan_stop(why)
  local s = st()
  if not (s and s.active) then
    if why == "pillage stop" then say("Pillage is not running.") end
    return false
  end
  s.active = false
  killWatch(s)
  if s.roomHandler then killAnonymousEventHandler(s.roomHandler); s.roomHandler = nil end
  if s.vitalsHandler then killAnonymousEventHandler(s.vitalsHandler); s.vitalsHandler = nil end
  if s.attackHandler then killAnonymousEventHandler(s.attackHandler); s.attackHandler = nil end
  local pending = s.sent and not s.began
  if pending then s.pendingSince = getEpoch() end
  s.sent, s.began = false, false
  s.stopReason = why
  say("Pillage stopped: " .. why .. ". " .. s.takes .. " takes: " .. totalsText(s) .. ".")
  if pending then
    say("A CARAVAN PILLAGE may still wait in the balance queue and run once (QUEUE LIST shows it).")
  end
  return true
end

local function cycle(s)
  s.sent, s.began = true, false
  armWatch(s)
  send("queue add bal caravan pillage")
end

function leviCaravan_start()
  ataxiaTemp.caravan = ataxiaTemp.caravan or { fightGuard = true }
  local s = st()
  if s.active then say("Pillage is already running (pillage stop ends it).") return false end
  local room = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  s.active, s.takes, s.totals, s.order, s.stopReason = true, 0, {}, {}, nil
  s.room = room   -- nil when no room is known: the first Room.Info only sets it, it never stops the loop
  s.hpWindow = {}
  local v0 = gmcp and gmcp.Char and gmcp.Char.Vitals   -- the health now is the first reading of the window
  if tonumber(v0 and v0.hp) then s.hpWindow[1] = { t = getEpoch(), hp = tonumber(v0.hp) } end
  s.attackHandler = registerAnonymousEventHandler("attacker class detected", "leviCaravan_onAttacker")
  s.roomHandler = registerAnonymousEventHandler("gmcp.Room.Info", "leviCaravan_onRoom")
  s.vitalsHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", "leviCaravan_onVitals")
  say("Pillage started" .. (s.fightGuard and "" or " (fight guard OFF)") .. ". It stops on an empty caravan, a room change, a player attack, a fast health loss, or pillage stop.")
  if s.pendingSince and getEpoch() - s.pendingSince < PENDING_SECONDS then
    -- the last run was stopped after a send and before its begin line: that pillage may still run, so send no second one
    s.sent, s.began = true, false
    armWatch(s)
    say("A pillage from the last run may still be queued: not sending another until it runs (its begin line) or " .. PENDING_SECONDS .. " s pass.")
  else
    cycle(s)
  end
  return true
end

function leviCaravan_status()
  local s = st()
  if not s then say("Pillage has not run this session.") return end
  say((s.active and "Pillage is RUNNING" or ("Pillage is stopped" .. (s.stopReason and (" (" .. s.stopReason .. ")") or "")))
    .. ". Takes: " .. (s.takes or 0) .. " (" .. totalsText(s) .. "). Fight guard " .. (s.fightGuard and "ON" or "OFF") .. ".")
end

local function addTake(s, items)
  s.takes = s.takes + 1
  if not items then return end
  for piece in (items:gsub(", and ", ","):gsub(" and ", ","):gsub(", ", ",") .. ","):gmatch("([^,]+),") do
    local n, name = piece:match("^%s*(%d+) (.+)$")
    if n then
      if not s.totals[name] then s.totals[name] = 0; s.order[#s.order + 1] = name end
      s.totals[name] = s.totals[name] + tonumber(n)
    end
  end
end

-- One game line, from the trigger. The caller's pattern is an early phrase (the wrap rule); the rest is read here.
function leviCaravan_onLine(text)
  local s = st()
  if s and s.pendingSince and text:find("^You begin rifling through the caravan's cargo") then s.pendingSince = nil end
  if not (s and s.active) then return end
  if text:find("^You begin rifling through the caravan's cargo") then
    s.began = true
    armWatch(s)   -- the take comes about 20 s after this line
  elseif text:find("^You make off with .- from the caravan's cargo") then
    killWatch(s)
    local items = text:match("^You make off with (.-) from the caravan's cargo")
    addTake(s, items)
    say("Take " .. s.takes .. ": " .. items .. ".")
    cycle(s)
  elseif text:find("strips the caravan of the last of its cargo") or text:find("^You strip the caravan of the last of its cargo") then
    leviCaravan_stop("the caravan is an empty husk")
  end
end

function leviCaravan_watchdog()
  local s = st()
  if not (s and s.active) then return end
  s.watch = nil
  leviCaravan_stop("no begin or take line within " .. WATCH_SECONDS .. " s of the send (no caravan here, a refusal, or an unknown event)")
end

function leviCaravan_onRoom()
  local s = st()
  if not (s and s.active) then return end
  local num = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  if s.room == nil then s.room = num return end
  if num ~= nil and num ~= s.room then leviCaravan_stop("we left the room") end
end

-- The fight guard has two parts, both off with `pillage fight off`. PRIMARY: the signal our fight log starts on, the event
-- "attacker class detected" (class_detect engine: a player attacked us). BACKSTOP: a cumulative health loss of 15% of max or
-- more inside 10 s (split hits, curses and afflictions the primary may miss).
function leviCaravan_onAttacker(_, who, class)
  local s = st()
  if not (s and s.active and s.fightGuard) then return end
  leviCaravan_stop("a player attacked us (" .. tostring(who) .. ", " .. tostring(class or "?") .. "; the attacker-detected signal of the fight log)")
end

-- The health backstop, shared with `levi restock` (mnemosyne/026): add the reading `hp` at `now` to the window `w`, keep
-- BURST_SECONDS of it, and return the new window and the loss (peak minus now) when it is BURST_PERCENT of `max` or more.
function leviHealthBurst(w, hp, max, now)
  w = w or {}
  w[#w + 1] = { t = now, hp = hp }
  local keep, peak = {}, hp
  for _, r in ipairs(w) do
    if now - r.t <= BURST_SECONDS then keep[#keep + 1] = r; if r.hp > peak then peak = r.hp end end
  end
  if (peak - hp) * 100 >= BURST_PERCENT * max then return keep, peak - hp end
  return keep, nil
end

function leviCaravan_onVitals()
  local s = st()
  if not (s and s.active and s.fightGuard) then return end
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local hp, max = tonumber(v and v.hp), tonumber(v and v.maxhp)
  if not (hp and max and max > 0) then return end
  local lost
  s.hpWindow, lost = leviHealthBurst(s.hpWindow, hp, max, getEpoch())
  if lost then
    leviCaravan_stop("health fell " .. lost .. " of " .. max .. " (" .. BURST_PERCENT .. "% or more) within " .. BURST_SECONDS
      .. " s (the health backstop; pillage fight off turns the guard off)")
  end
end

-- The alias: pillage | pillage stop | pillage status | pillage fight on|off
function leviCaravan_command(arg)
  arg = arg or ""
  if arg == "stop" then return leviCaravan_stop("pillage stop") end
  if arg == "status" then return leviCaravan_status() end
  if arg == "fight on" or arg == "fight off" then
    ataxiaTemp.caravan = ataxiaTemp.caravan or {}
    ataxiaTemp.caravan.fightGuard = (arg == "fight on")
    say("Pillage fight guard " .. (ataxiaTemp.caravan.fightGuard and "ON" or "OFF") .. " (this session).")
    return true
  end
  return leviCaravan_start()
end

-- A reload while a loop runs: end it (timer and handlers die with the old script's ids).
if ataxiaTemp.caravan and ataxiaTemp.caravan.active then leviCaravan_stop("the scripts were reloaded") end
