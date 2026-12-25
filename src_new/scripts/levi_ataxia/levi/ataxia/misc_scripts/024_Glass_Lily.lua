--[[mudlet
type: script
name: Glass Lily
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

-- CLOUDED GLASS LILY -- DROP LILY every hour (v4.7.367).
--
-- User: "We need to DROP LILY every hour." TALISMAN INFO LILY:
--
--   a clouded glass lily -- Purchasable in Delos for 300 bound credits. By dropping the lily ...
--   you will get a short-term boost or hindrance to critical hit severity. Getting a boost is more
--   likely than being hindered.
--
-- The drop, in the user's log (three lilies, dropped together):
--
--   You let a clouded glass lily fall to the ground, its fragile form crumbling into dust upon
--   impact.
--   A feeling of superiority washes over you.
--
-- Until now the lilies went down only when the BASHER was switched on (basher_engaged sent
-- `drop lily;drop lily;drop lily`), so a long session got one boost and then nothing. Now:
--
--   * DUE once an hour, counted from the game's own DROP LINE (trigger 785), not from when we
--     sent the command. A drop that never happened (off balance, no lilies, a busy moment) does not
--     start the hour; it is retried after LILY_RETRY. The same lesson as the Psion foresight: a
--     long cooldown is stamped by the confirmation, never by the attempt.
--   * CHECKED on every prompt (gmcp.Char.Vitals), so it happens whether or not we are bashing.
--   * SENT DIRECTLY, never queued by us: the basher's `queue addclearfull` would delete it.
--   * ONLY WITH BALANCE AND EQUILIBRIUM (T125, 2026-12-24): the game puts a drop sent without them into the
--     balance queue itself, and our next attack order deletes it there. The first prompt with both drops.
--   * AS MANY AS WE CARRY: `ataxia.settings.lilyCount`, default 3 -- the three the old engage line
--     sent and the three in the user's log. `drop lily` with none left is refused and harmless.
--   * The engage path now asks the same question ("due?") instead of dropping unconditionally.
--
-- FLYING (v4.7.697): the game refuses a drop in the air ("You should be on the ground before dropping that.",
-- three times for three lilies, live 2026-12-15). Flying is the player's choice and a defence, so we never land
-- for it: while the room name says "Flying above" the drop is skipped (one echo per flight, no stamp, so the first
-- prompt on the ground drops). If the refusal comes anyway (trigger 813), the attempt is taken back: it does not
-- count as a miss, and the next try is LILY_RETRY away.
--
-- THE SHATTERED STATUE (2026-12-21): nothing is dropped in the room of the statue. We stand there to wade, the wade is
-- a channel that any action ends, and a drop sent at the balance line ended one (09:46:34.907 our drop, .920 the wade's
-- start line, 09:46:35.015 "You cease wading"). The room, not the start line: the drop came first. No stamp, so the
-- first prompt in another room drops.
--
-- THE HOUR IS SAVED (2026-12-21): ataxia.settings.lilyDroppedAt, with the settings' next normal save, so a restart does
-- not forget it (13 attempts in an hour before, 15 refusals). A saved time in the future is ignored.
--
-- NO LILY (2026-12-21): "You hold no \"lily\"." (trigger 838) within LILY_ANSWER s of our send: the next try is
-- LILY_NONE_RETRY away.
--
-- NOT KNOWN YET: the hindrance line.
--
-- Commands: `lily` (status), `lily on|off`, `lily now`, `lily count <n>` -- aliases/configs/024.

ataxia = ataxia or {}
ataxiaTemp = ataxiaTemp or {}

local LILY_EVERY = 3600   -- seconds from one confirmed drop to the next
local LILY_RETRY = 300    -- an attempt with no drop line: try again after this long
local LILY_ANSWER = 5   -- seconds after our send in which a refusal line is the answer to it
local LILY_MISSES = 3     -- after this many attempts in a row with no drop line, try once an hour only
local LILY_NONE_RETRY = 900  -- the game said we hold no lily: try again after this long
local LILY_NEVER_RETRY = 86400 -- the same, for a player who never dropped one
local STATUE = 68155      -- "A shattered statue" (mnemosyne/019 G.ROOM_STATUE): the wade is channelled there

local function now() return (getEpoch and getEpoch()) or os.time() end

function ataxia_lilyEnabled()
  return not (ataxia.settings and ataxia.settings.lilyAuto == false)
end

function ataxia_lilyCount()
  local n = tonumber(ataxia.settings and ataxia.settings.lilyCount) or 3
  return math.max(1, math.floor(n))
end

-- Seconds until the next drop is due (0 = due now).
function ataxia_lilyWait(t)
  t = t or now()
  local dropped = tonumber(ataxiaTemp.lilyDroppedAt) or -1e9
  local saved = tonumber(ataxia.settings and ataxia.settings.lilyDroppedAt)
  if saved and saved <= t and saved > dropped then dropped = saved end
  local sinceDrop = t - dropped
  local sinceTry = t - (tonumber(ataxiaTemp.lilyTriedAt) or -1e9)
  -- Not for the maintainer, who owns them: after a restart the drop can fail until the hour of the last one
  -- is over, and then the next try must come soon.
  local none = (tonumber(ataxiaTemp.lilyMisses) or 0) >= LILY_MISSES and not ataxia_isMaintainer()
  local hold = (tonumber(ataxiaTemp.lilyHoldUntil) or t) - t
  return math.max(0, LILY_EVERY - sinceDrop, (none and LILY_EVERY or LILY_RETRY) - sinceTry, hold)
end

-- True while gmcp says we are in the air: the room name is "Flying above <room>" (032_Launch_Land uses the same test).
local function flying()
  local name = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.name
  return type(name) == "string" and name:find("^Flying above") ~= nil
end

local function atStatue()
  return tonumber(gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num) == STATUE
end

-- Drop every lily we carry if one is due. `force` (the `lily now` command) skips both the
-- switch and the clock. Returns true when it sent.
function ataxia_lilyDrop(reason, force)
  if not force then
    if not ataxia_lilyEnabled() then return false end
    if ataxia_lilyWait() > 0 then return false end
  end
  if flying() then
    if ataxiaEcho and (force or not ataxiaTemp.lilyFlyNoted) then
      ataxiaEcho("Glass lily: you are flying, so the drop waits. I try again at the first prompt on the ground.")
    end
    ataxiaTemp.lilyFlyNoted = true
    return false
  end
  ataxiaTemp.lilyFlyNoted = nil
  if not force and atStatue() then
    if ataxiaEcho and not ataxiaTemp.lilyStatueNoted then
      ataxiaEcho("Glass lily: you are at the shattered statue, where a drop can end a wade, so it waits. I try again in "
        .. "another room.")
    end
    ataxiaTemp.lilyStatueNoted = true
    return false
  end
  ataxiaTemp.lilyStatueNoted = nil
  -- PARALYSED (2026-12-17): "You are paralysed and are unable to drop anything.", three times, in a fight with
  -- Arcturus (kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:5890-5902). Nothing is stamped (this runs on every
  -- prompt): the first prompt free of it drops. One echo for each wait, like the flying one, so the guard says why.
  if not force and ataxia.afflictions and ataxia.afflictions.paralysis then
    if ataxiaEcho and not ataxiaTemp.lilyParaNoted then
      ataxiaEcho("Glass lily: you are paralysed, so the drop waits. I try again at the first prompt without it.")
    end
    ataxiaTemp.lilyParaNoted = true
    return false
  end
  ataxiaTemp.lilyParaNoted = nil
  -- No echo and no stamp: a wait of a round, and the next prompt asks again. Not for `lily now`: he asked for it now.
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if not force and v and (v.bal == "0" or v.eq == "0") then return false end
  ataxiaTemp.lilyTriedAt = now()
  -- Counted up here and cleared by the drop line. A player who owns no lilies got three refusals every
  -- five minutes, for ever (v4.7.568).
  ataxiaTemp.lilyMisses = (tonumber(ataxiaTemp.lilyMisses) or 0) + 1
  ataxiaTemp.lilyOpen = now()   -- when we sent; a refusal counts only within LILY_ANSWER s of it, the drop line closes it
  local sp = (ataxia.settings and ataxia.settings.separator) or ";"
  local cmds = {}
  for i = 1, ataxia_lilyCount() do cmds[i] = "drop lily" end
  send(table.concat(cmds, sp), false)
  if ataxiaEcho then
    ataxiaEcho("Glass lily: dropping <cyan>" .. #cmds .. "<reset>"
      .. (reason and (" (" .. reason .. ")") or "") .. ".")
    if ataxiaTemp.lilyMisses == LILY_MISSES and not ataxia_isMaintainer() then
      ataxiaEcho("No lily fell the last times. I now try once an hour. If you have none: <green>lily off<reset>.")
    end
  end
  return true
end

-- Trigger 785, on each "You let a clouded glass lily fall to the ground" line: the hour starts now.
-- Several lines arrive together for one batch; each re-stamps the same moment, which is harmless.
function ataxia_lilyDropped()
  ataxiaTemp.lilyDroppedAt = now()
  -- Kept for after a restart. It reaches the disk with the next normal save; no save from a trigger.
  if ataxia.settings then ataxia.settings.lilyDroppedAt = ataxiaTemp.lilyDroppedAt end
  ataxiaTemp.lilyTriedAt, ataxiaTemp.lilyMisses, ataxiaTemp.lilyOpen = nil, nil, nil
  ataxiaTemp.lilyHoldUntil = nil
end

-- Trigger 838, on 'You hold no "lily".' (one line per `drop lily` with none left). Only the answer to our own send counts.
function ataxia_lilyNone()
  local sentAt = tonumber(ataxiaTemp.lilyOpen)
  if not sentAt or now() - sentAt > LILY_ANSWER then return end
  ataxiaTemp.lilyOpen = nil
  -- A player who never dropped one does not own any (2026-12-24): the drop is on for everybody, so he got three refusals at the
  -- first login and more every hour. Today is enough; `lily on` and `lily now` end the wait.
  local never = not ataxiaTemp.lilyDroppedAt and not (ataxia.settings and ataxia.settings.lilyDroppedAt)
  if never and not ataxia_isMaintainer() then
    ataxiaTemp.lilyHoldUntil = now() + LILY_NEVER_RETRY
    ataxiaEcho("Glass lily: you hold none, so I stop for today. A lily gives a short critical boost when you drop it. "
      .. "When you have some: <green>lily on<reset>. Never: <green>lily off<reset>.")
    return
  end
  ataxiaTemp.lilyHoldUntil = now() + LILY_NONE_RETRY
  if ataxiaEcho then
    ataxiaEcho("Glass lily: you hold none. I try again in " .. math.floor(LILY_NONE_RETRY / 60) .. " minutes.")
  end
end

-- Trigger 813, on "You should be on the ground before dropping that." (one line per lily): the drop did not
-- happen. The attempt is taken back once (it was no miss of a player without lilies), and the next one waits
-- LILY_RETRY from now. The hour is untouched: it only ever starts at a drop line.
function ataxia_lilyRefused()
  local sentAt = tonumber(ataxiaTemp.lilyOpen)
  if not sentAt or now() - sentAt > LILY_ANSWER then return end
  ataxiaTemp.lilyOpen = nil
  ataxiaTemp.lilyMisses = math.max(0, (tonumber(ataxiaTemp.lilyMisses) or 1) - 1)
  ataxiaTemp.lilyTriedAt = now()
  if ataxiaEcho then
    ataxiaEcho("Glass lily: the game wants you on the ground to drop it. I try again in " .. math.floor(LILY_RETRY / 60) .. " minutes.")
  end
end

-- Every prompt. Cheap: two subtractions unless a drop is due.
function ataxia_lilyTick()
  ataxia_lilyDrop("hourly")
end

if ataxia_lilyHandler then killAnonymousEventHandler(ataxia_lilyHandler) end
ataxia_lilyHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", "ataxia_lilyTick")
