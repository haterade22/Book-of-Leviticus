--[[mudlet
type: script
name: Round Marks
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- ---------------------------------------------------------------------------------------------
-- A ONE-SHOT COUNTS WHEN IT RAN, NOT WHEN ITS ROUND WAS BUILT (2026-12-22). FLAMEFIST, FASHION DOLL, BATTLEFURY OVERWHELM and
-- its BRAIN, EMPOWER PRIORITY SET and ENGAGE were marked as done at the build or at the send. A second press before the
-- balance is back REPLACES the waiting round, and a lock break or an absent target sends nothing: the ability was then
-- marked and never went out. Now the sender hands the marks of its round to `sent`, and each ends in ONE of these ways:
--   confirmed  the game's run line (clean-up/001) carries the command, read through the alias body; or a raw round sent it
--              behind its first command (Mudlet splits the `;`: only the first command waits in the queue). Off balance the game
--              HOLDS about five of the rest and drops the others. `queue addclear` leaves a held command, so "X was added to your
--              ... queue." ends its mark (`held`); `addclearfull` deletes it, so it waits for its own run line
--              (kb/mechanics/balance-and-queueing.md). Or a line of the game's own (`confirm`: the doll).
--   lapsed     another round of ours left without it, or the target changed: nothing is marked, the next round has it again.
--   refused    we have no captured refusal line of these commands. A command that ran and was refused counts as done, so
--              no ability is sent for ever. ENGAGE alone waits for its own line (trigger 137) and is tried once in ENGAGE_RETRY s.
-- NO RUN LINE (CONFIG SHOWQUEUEALERTS OFF, no run line in QUIET_SECS): our balance going down while the mark waits says
-- that the round ran. With run lines on, two such drops with no run line of ANY command between them count, for a run line
-- that did not come. A run line of another command names what took that balance, so the count starts again. The last bound,
-- for a command that spends no balance: with no run lines, a mark sent twice counts HELD_SECS after its first send.
-- Callers: the Runewarden and Infernal senders (rw_2h/001, dwb_runie/001, dwc/001), the Blademaster (blademaster/005), the
-- Shaman (shaman/028) and the Serpent (serpent/002).
-- State: ataxiaTemp.roundMark = { target, bal, keeps, marks = { [command] = { ran, any, at, last, sends, drops } } }.
-- ---------------------------------------------------------------------------------------------
ataxiaRoundMark = ataxiaRoundMark or {}
ataxiaRoundMark.QUIET_SECS = 60   -- ASSUMED: this long with no run line at all: the game does not show them
ataxiaRoundMark.HELD_SECS = 6     -- a waiting command has run by now: recovery is generally 2-5 s (HELP 4.6; ataxia/003)
ataxiaRoundMark.FRESH_SECS = 15   -- ASSUMED: a mark last sent longer ago starts to count again
ataxiaRoundMark.ENGAGE_RETRY = 2  -- as rwsnb.engage (008): ENGAGE costs our Infernal 1.70 s of equilibrium

-- The commands of a round as sent or as run, in lower case.
local function markPieces(text)
  local sep = ataxia and ataxia.settings and ataxia.settings.separator
  text = text:lower()
  if type(sep) == "string" and sep ~= "" then text = text:gsub((sep:lower():gsub("%p", "%%%0")), ";") end
  local out = {}
  for piece in text:gsub("/", ";"):gmatch("[^;]+") do
    piece = piece:match("^%s*(.-)%s*$")
    if piece ~= "" then out[#out + 1] = piece end
  end
  return out
end

local function markNow() return (getEpoch and getEpoch()) or os.time() end
local function markBal()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  return v and tostring(v.bal) or nil
end
-- Does a command that goes at once run now? While a balance is down the game holds it.
local function markUp()
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals or {}
  return tostring(v.bal) ~= "0" and tostring(v.eq) ~= "0"
end
-- Does the game show no run lines? Never one seen, or none for QUIET_SECS.
local function markQuiet()
  local seen = ataxiaTemp and ataxiaTemp.roundRunSeen
  return not seen or markNow() - seen > ataxiaRoundMark.QUIET_SECS
end
-- A mark of a target that we left says nothing about the new one, except one with `any` (the rune priority is our weapon's).
local function markDone(P, mark)
  if mark.any or P.target == tostring(target):lower() then mark.ran() end
end

--- Before the send: what tells `sent` whether the line left.
function ataxiaRoundMark.before()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.roundSend then ataxiaTemp.roundSend.lastDelivered = nil end
  return tonumber(ataxiaTemp.sendSerial) or 0
end

--- After the send of a round. `line`: as given to send(). `marks`: { [command] = { ran = function, any = true|nil } }; only
--- a command that the DELIVERED round carries is marked (a slowed round keeps one command). ENGAGE's try is always one.
--- false: no line left (a hold, a repeated round), so what waited before still waits.
function ataxiaRoundMark.sent(serial, line, marks)
  local M, T = ataxiaRoundMark, ataxiaTemp
  if ataxia_sendWrapped and (tonumber(T.sendSerial) or 0) <= serial then return false end
  local delivered = T.roundSend and T.roundSend.lastDelivered
  local text = delivered or line
  -- Which command waits in the queue: the one behind `queue addclear <type>`. The Serpent puts raw commands in front of it too.
  local pieces, queued, verb = markPieces(text), nil, nil
  for i, piece in ipairs(pieces) do
    local v, payload = piece:match("^queue%s+(%a+)%s+[%w!]+%s+(.+)$")
    if payload then pieces[i], queued, verb = payload, i, v break end
  end
  local filled = not delivered and T.rawChain -- raw delivery put its filler in front (ataxia/003 rawFilled)
  local who, now = target, markNow()
  local old = T.roundMark
  if old and old.target ~= tostring(who):lower() then old = nil end
  local want = { ["engage " .. tostring(who)] = { ran = function() T.engageRan = { who = who, at = markNow() } end } }
  for command, mark in pairs(marks or {}) do want[command] = mark end
  local P = { target = tostring(who):lower(), bal = markBal(), keeps = verb ~= "addclearfull", marks = {} }
  T.roundMark = nil
  for command, mark in pairs(want) do
    command = command:lower()
    local at
    for i, piece in ipairs(pieces) do if piece == command then at = i break end end
    if at and queued and (at ~= queued or filled) and markUp() then
      mark.ran()
    elseif at then
      local was = old and old.marks[command]
      if was and now - was.last > M.FRESH_SECS then was = nil end
      local m = { ran = mark.ran, any = mark.any, at = was and was.at or now, last = now,
        sends = (was and was.sends or 0) + 1, drops = was and was.drops or 0 }
      if m.sends >= 2 and now - m.at >= M.HELD_SECS and markQuiet() then
        m.ran()
      else
        P.marks[command] = m
        T.roundMark = P
      end
    end
  end
  return true
end

--- The game ran a queued command (clean-up/001, each run line).
function ataxiaRoundMark.ran(cmd)
  if type(cmd) ~= "string" then return false end
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  T.roundRunSeen = markNow()
  local P = T.roundMark
  if not P then return false end
  local a = T.roundSend and T.roundSend.aliases and T.roundSend.aliases[cmd:lower():match("^%s*(.-)%s*$")]
  local hit = false
  for _, piece in ipairs(markPieces(a and type(a.text) == "string" and a.text or cmd)) do
    local mark = P.marks[piece]
    if mark then
      P.marks[piece] = nil
      hit = true
      markDone(P, mark)
    end
  end
  -- Another command that ran (a cure, a stand) leaves the round where it is, and the balance that it takes is not the round's.
  if not hit then for _, mark in pairs(P.marks) do mark.drops = 0 end end
  -- An alias is the whole round; raw commands that were held have a run line each, so the others still wait for theirs.
  if hit and T.roundMark == P and (a or not next(P.marks)) then T.roundMark = nil end
  return hit
end

--- A line of the game's own proves the command: its mark ends now, if it waits for this target.
function ataxiaRoundMark.confirm(command)
  local P = ataxiaTemp and ataxiaTemp.roundMark
  local mark = P and P.marks[tostring(command):lower()]
  if not mark then return false end
  P.marks[tostring(command):lower()] = nil
  markDone(P, mark)
  return true
end

--- "X was added to your equilibrium queue." (ataxia/003 ataxia_roundHeld): the game holds X and will run it, and our next
--- `queue addclear` leaves it there. A second one would run too, so it counts now.
function ataxiaRoundMark.held(text)
  local P = ataxiaTemp and ataxiaTemp.roundMark
  return P and P.keeps and ataxiaRoundMark.confirm(text) or false
end

--- gmcp.Char.Vitals: our balance went down while marks wait (see NO RUN LINE above).
function ataxiaRoundMark.onVitals()
  local P = ataxiaTemp and ataxiaTemp.roundMark
  if not P then return end
  local was, bal = P.bal, markBal()
  P.bal = bal
  if not (was == "1" and bal == "0") then return end
  local need = markQuiet() and 1 or 2
  for command, mark in pairs(P.marks) do
    mark.drops = mark.drops + 1
    if mark.drops >= need then
      P.marks[command] = nil
      markDone(P, mark)
    end
  end
  if not next(P.marks) then ataxiaTemp.roundMark = nil end
end

--- Does this round need its ENGAGE? Until the game's line (trigger 137), and not within ENGAGE_RETRY s of one that RAN: a
--- round that is replaced before it ran must carry it again at once.
function ataxiaRoundMark.engageDue()
  if engaged or type(target) ~= "string" then return false end -- a number is a denizen: ENGAGE is for players
  local e = ataxiaTemp and ataxiaTemp.engageRan
  local age = e and e.who == target and markNow() - e.at
  return not (age and age >= 0 and age < ataxiaRoundMark.ENGAGE_RETRY)
end

ataxiaTemp = ataxiaTemp or {}
if registerAnonymousEventHandler then
  if ataxiaTemp.roundMarkHandler and killAnonymousEventHandler then pcall(killAnonymousEventHandler, ataxiaTemp.roundMarkHandler) end
  ataxiaTemp.roundMarkHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function() ataxiaRoundMark.onVitals() end)
end
