--[[mudlet
type: script
name: Affliction Management
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Affliction Management
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE CLOCK of a timed affliction (ataxia_TARGET_AFF_SECONDS, below). Every way in starts it: tarAffed and its
-- siblings call this, so no trigger can give one without its end. A repeat restarts it. It stops when the
-- affliction leaves (erAff) and when the tracker starts clean (resetStatesV3: a new target, a death, a reset):
-- a clock that went on erased the same affliction from the next fight with that person.
local function startClock(aff, seconds)
  seconds = seconds or (ataxia_TARGET_AFF_SECONDS and ataxia_TARGET_AFF_SECONDS[aff])
  if not seconds then return end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.tarAffTimers = ataxiaTemp.tarAffTimers or {}
  local timers = ataxiaTemp.tarAffTimers
  if timers[aff] then killTimer(timers[aff]) end
  local who = target
  -- Its deadline, so that a give taken back by a block line can give the old clock its remainder (ataxia_attackBlocked).
  ataxiaTemp.tarAffDeadline = ataxiaTemp.tarAffDeadline or {}
  ataxiaTemp.tarAffDeadline[aff] = (getEpoch and getEpoch() or os.time()) + seconds
  timers[aff] = tempTimer(seconds, function()
    timers[aff] = nil
    if ataxiaTemp.tarAffDeadline then ataxiaTemp.tarAffDeadline[aff] = nil end
    if target ~= who then return end
    -- A cure that V3 made certain by itself took it already: no second report of it. A remainder that V3
    -- still holds under 30% goes too.
    if haveAff(aff) or (tAffs and tAffs[aff]) then
      erAff(aff)
    elseif getAffProbabilityV3 and removeAffV3 and getAffProbabilityV3(aff) > 0 then
      removeAffV3(aff)
    end
  end)
end

local function stopClock(aff)
  local timers = ataxiaTemp and ataxiaTemp.tarAffTimers
  if timers and timers[aff] then
    killTimer(timers[aff])
    timers[aff] = nil
  end
  if ataxiaTemp and ataxiaTemp.tarAffDeadline then ataxiaTemp.tarAffDeadline[aff] = nil end
end

function ataxia_tarAffClocksStop()
  local timers = ataxiaTemp and ataxiaTemp.tarAffTimers
  if not timers then return end
  for aff, id in pairs(timers) do
    killTimer(id)
    timers[aff] = nil
  end
  ataxiaTemp.tarAffDeadline = {}
end

-- =====================================================================================================================
-- A BLOCKED ATTACK IS ITS OWN STATE (2026-12-18). The maintainer, 2026-12-17: "That needs a whole system fix to not
-- count shield or rebounding or barrier hits or reflections or parried." A Serpent venom that a shield or rebounding
-- stopped was counted as "cured", because the venom was not on the target at the next round. A blocked attack is
-- neither landed nor cured: it is BLOCKED, and the game's block line is the authority
-- (.claude/projects/affliction-tracking-v3/README.md, "A blocked attack"; kb/mechanics/foundations.md, "A blocked attack").
--
--   ataxia_attackBlocked(who, kind, how)   a block line of OUR attack on `who` (nil = target): stamp it and raise
--                                          "tar blocked" (who, kind, took, record id): ONE event per block line. A stamp
--                                          takes back only a give whose next line this is (the next-line link below).
--   ataxia_outcomeLine(who)                a MULTILINE trigger that read its outcome line (the line after its hit line)
--                                          calls this before it gives: this line's gives arm no link, and a block on
--                                          this line is stamped. Returns the kind, or nil.
--   ataxia_tarAffedNoLink(...)             tarAffed for a give that no hit line of ours carries (a timer, the prompt, a
--                                          party call, another player's attack): no link, no landing stamp.
--   ataxia_blockKindOf(text, who)          the kind and row of a block line, or nil (ataxia_BLOCK_LINES).
--   ataxia_blockedSince(who, since)        the kind and time of the latest block on `who` at or after `since`, or nil.
--   ataxia_attackOutcome(who, aff, sentAt) "landed" (a landing of aff on who since sentAt, not taken back), "blocked"
--                                          (a block on who since sentAt), or "none" (no line: unknown, NEVER a cure).
--   ataxia_landed(who, aff, sentAt)        ataxia_attackOutcome(...) == "landed".
-- No shipped counter asks the last three yet (the census, tools/blocked_hits_census.py, lists each counter and why): they
-- are for the next counter that would count an absence as a cure, a waste or a stall (the ov-serpent waste count first).
--
-- THE NEXT-LINE LINK, the only way a give is taken back. A give made on a ONE-line hit trigger arms ONE tempLineTrigger
-- on the next line. A block line there that FOLLOWS an attack line (rebounding, a reflection, a parry, a dodge) means
-- that hit never landed: the give is taken back. A line that REPLACES an attack line (`inplace`: a miss, the shield beam,
-- "You are prevented", a ward) is the NEXT attack's own line: it is stamped and takes nothing back, so a two-blade round
-- whose blade 2 misses keeps blade 1 (review HIGH 1 (b), 2026-12-17). A multiline trigger gives on its outcome line
-- after it read it, so the line after that can be the NEXT attack's block: its gives arm no link (ataxia_outcomeLine,
-- HIGH 1 (a)). A guess (ataxiaOpponent.tarAffedGuess), a give with ataxiaTemp.giveNoLink (paAff, ataxia_tarAffedNoLink)
-- and his own defences read from a block line (rebounding, shield, curseward) arm no link.
-- =====================================================================================================================
ataxia_BLOCK_LINK = 1.0   -- s: a give older than this is never taken back (one game block takes milliseconds; MODEL)
ataxia_BLOCK_KEEP = 20    -- block stamps kept per name
ataxia_BLOCK_NAMES = 20   -- names kept in the landing and block stamps (the oldest goes)

-- {T} = the name, {P} = a pronoun, {W} = any text (a weapon). `ours` = the wording names us. `inplace` = the line
-- REPLACES the attack line (no hit line before it). `src` = a captured instance (kb/raw); nil = no capture yet: the line
-- is still read (it is our triggers' own pattern) and a live check (docs/live-checks.md, rows 560-569) waits for its first
-- capture. tools/blocked_hits_census.py checks every row.
ataxia_BLOCK_LINES = {
  { kind = "rebounding", ours = true, text = "The attack rebounds back onto you!",
    src = "kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:505" },
  { kind = "shield", ours = true, inplace = true,
    text = "A dizzying beam of energy strikes you as your attack rebounds off of {T}'s shield.",
    src = "kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:8544" },
  { kind = "shield", ours = true, inplace = true, text = "You are prevented from doing that by the magical shield around {T}.",
    src = "kb/raw/logs/2026-12-16_tabethys_infernal-vs-sentinel_loss_0qM6svmi.txt:9730" },
  { kind = "shield", ours = true, inplace = true, text = "The magical shield surrounding {T} makes that impossible." }, -- misc_alerts/002; 560
  { kind = "reflection", ours = false, text = "A reflection of {T} blinks out of existence.",
    src = "kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:5718" },
  { kind = "reflection", ours = false, text = "The attack harmlessly passes through one of {T}'s reflections.",
    src = "kb/raw/logs/ours/2026-10-27_112717_Tabethys.log:5733" },
  { kind = "parry", ours = false, text = "{T} parries the attack with a deft manoeuvre.",
    src = "kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1378" },
  -- The three dodges of double_slash/007 and snb/001. As a line of its own none is captured (live check 561); the one
  -- capture of the words is another player's tarot in one line (ours/2026-11-03_081532_Tabethys.log:3893).
  { kind = "dodge", ours = false, text = "{T} dodges nimbly out of the way." },
  { kind = "dodge", ours = false, text = "{T} quickly jumps back, avoiding the attack." },
  { kind = "dodge", ours = false, text = "{T} twists {P} body out of harm's way." },
  { kind = "miss", ours = true, inplace = true, text = "You stab your dirk quickly at {T} but miss by a hair.",
    src = "kb/raw/logs/ours/2026-11-11_101431_Mizik.log:1319" },
  { kind = "miss", ours = true, inplace = true, text = "You lash out at {T} with {W}, but miss.",
    src = "kb/raw/logs/2026-11-01_claes_runewarden-vs-apostate_win_WO7tC3kL.txt:225" },
  -- EPITOMISE (kb/defences/epitomise.md): many attacks of a group on one target are avoided; the round took our balance.
  { kind = "epitomise", ours = true, inplace = true,
    text = "Even as you begin your attack {T} is in motion, confounding your attempt with preternatural grace.",
    src = "kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:7959" },
  -- The evade of a crowded fight (kb/mechanics/group-evade.md): every class's attack, both sides. It stands in for the hit line.
  -- OURS, 2026-12-22_175548_Minkai.log 17:56:11.269.
  { kind = "evade", ours = true, inplace = true, text = "{T} slips into the darkness, evading your attack." },
  { kind = "curseward", ours = true, inplace = true, text = "You try to curse {T}, but {P} is warded." },  -- live check 562
  { kind = "curseward", ours = true, inplace = true, text = "You stare at {T}, giving {P} the evil eye, but {P} is warded." },
}

local function blockNow() return getEpoch and getEpoch() or os.time() end
local function lpEsc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end

--- The kind of a block line on `who` (nil = target), and its row; nil when the line is none.
function ataxia_blockKindOf(text, who)
  if type(text) ~= "string" then return nil end
  who = (type(who) == "string" and who ~= "") and who or target
  local name = type(who) == "string" and who or nil
  for _, row in ipairs(ataxia_BLOCK_LINES) do
    local needsName = row.text:find("{T}", 1, true) ~= nil
    if not needsName or name then
      local pat = "^" .. lpEsc(row.text) .. "$"
      pat = pat:gsub("{T}", function() return lpEsc(name or "") end)
      pat = pat:gsub("{P}", "%%a+"):gsub("{W}", ".+")
      -- A name in a line is capitalised; our `target` may be lower case.
      if text:match(pat) or (name and text:lower():match(pat:lower())) then return row.kind, row end
    end
  end
  return nil
end

-- The game line the code runs on: the count of game lines (ataxiaTemp.gameLine, advanced once per game line by the FIRST
-- trigger of the package, triggers/.../game_line_counter/001) AND the line's text. Neither getLineNumber() (the user
-- cursor: 503, 517-525 and 550 move it up a line before they give; re-review N3) nor getLastLineNumber("main") (it
-- grows during the pass with each "\n" we echo and each echoed send: a lock echo between two gives of one line split
-- them; third review R3-1 to R3-3) stays put for a whole trigger pass. The text alone merged two identical lines.
local function lineKey()
  return tostring(ataxiaTemp and ataxiaTemp.gameLine or 0) .. "|" .. (type(line) == "string" and line or "")
end

-- A fingerprint of V3's belief: the branches (their afflictions and weights), the simple afflictions, the burning level
-- and the defences. A take-back restores V3's branches exactly only when this is what the give left (review MEDIUM 2: a
-- cure on the block line itself, 443's erAff of nausea on the parry line, was undone by the restore). Not a count of
-- syncs: 443 erases nausea on every parry, held or not, and each sync counted as a change (re-review N2).
local function v3Print()
  if type(afflictionStatesV3) ~= "table" then return "" end
  local parts = {}
  for _, st in ipairs(afflictionStatesV3) do
    local affs = {}
    for a, v in pairs(st.affs or {}) do if v then affs[#affs + 1] = a end end
    table.sort(affs)
    parts[#parts + 1] = table.concat(affs, ",") .. "=" .. string.format("%.9f", tonumber(st.prob) or 0)
  end
  table.sort(parts)
  local function keys(t)
    local out = {}
    for a, v in pairs(t or {}) do if v then out[#out + 1] = tostring(a) end end
    table.sort(out)
    return table.concat(out, ",")
  end
  return table.concat(parts, ";") .. "|" .. keys(simpleAffsV3) .. "|" .. tostring(targetBurningLevelV3) .. "|"
    .. keys(targetDefensesV3)
end

-- What a give changes, kept so that a block can take it back exactly.
local function v3Snapshot()
  if type(afflictionStatesV3) ~= "table" then return nil end
  local s = { states = {}, simple = {}, defs = {}, burning = targetBurningLevelV3 }
  for i, st in ipairs(afflictionStatesV3) do
    local c = {}
    for k, v in pairs(st) do c[k] = v end
    c.affs = {}
    for a, v in pairs(st.affs or {}) do c.affs[a] = v end
    s.states[i] = c
  end
  for k, v in pairs(simpleAffsV3 or {}) do s.simple[k] = v end
  for k, v in pairs(targetDefensesV3 or {}) do s.defs[k] = v end
  return s
end

local function v3Restore(s)
  afflictionStatesV3 = s.states
  simpleAffsV3 = s.simple
  targetDefensesV3 = s.defs
  targetBurningLevelV3 = s.burning
  if rebuildCacheV3 then rebuildCacheV3() end
  if syncToOldSystemV3 then syncToOldSystemV3() end
end

-- A table per name, kept for the last ataxia_BLOCK_NAMES names (review LOW: it grew for every name ever fought).
local function perName(field, who)
  ataxiaTemp[field] = ataxiaTemp[field] or {}
  local order = field .. "Order"
  ataxiaTemp[order] = ataxiaTemp[order] or {}
  local k = who:lower()
  if not ataxiaTemp[field][k] then
    ataxiaTemp[field][k] = {}
    local o = ataxiaTemp[order]
    o[#o + 1] = k
    while #o > ataxia_BLOCK_NAMES do
      ataxiaTemp[field][table.remove(o, 1)] = nil
    end
  end
  return ataxiaTemp[field][k]
end

-- The keys a give changes: "burns" gives burning; sensitivity takes deafness when he is deaf (review LOW).
local function keysOf(affs)
  local out = {}
  for _, a in ipairs(affs) do
    if type(a) == "string" then
      if a == "burns" or a == "burn" then a = "burning" end
      out[#out + 1] = a
      if a == "sensitivity" then out[#out + 1] = "deafness" end
    end
  end
  return out
end

-- His defences reach the tracker through tarAffed as well (the rebound line gives "rebounding", 274; the shield beam
-- "shield", 275; a ward "curseward", 402). They are read FROM a block line, so no block line takes them back, and a
-- record that is still waiting for its next line counts their change of V3 as its own (they are re-given after a restore).
local DEFENCE_GIVES = { rebounding = true, shield = true, curseward = true }

local function openGives()
  ataxiaTemp.openGives = ataxiaTemp.openGives or {}
  return ataxiaTemp.openGives
end

-- Start of a give of `affs` to the target. Returns the record (one per game line: two gives on one line share it), a
-- defence marker, or nil when the give is no landing of ours (a guess, a give with giveNoLink, no target).
local function giveBegin(affs)
  ataxiaTemp = ataxiaTemp or {}
  if type(target) ~= "string" then return nil end
  local keys = keysOf(affs)
  local any = false
  for _, a in ipairs(keys) do
    if not DEFENCE_GIVES[a] then any = true end
  end
  if not any then
    ataxiaTemp.giveRec = nil
    return { defence = true, keys = keys, fp = (#openGives() > 0) and v3Print() or nil }
  end
  if ataxiaTemp.opponentPredicting or ataxiaTemp.giveNoLink then
    ataxiaTemp.giveRec = nil   -- its "tar afflicted" carries no record's id (re-review N7)
    return nil
  end
  local t = blockNow()
  local key = lineKey()
  local rec = ataxiaTemp.giveRec
  if not (rec and not rec.done and not rec.closed and rec.key == key and rec.who == target and t - rec.at <= 0.05) then
    ataxiaTemp.giveSeq = (ataxiaTemp.giveSeq or 0) + 1   -- session state: a reset starts it again
    rec = { id = ataxiaTemp.giveSeq, who = target, at = t, key = key, affs = {}, before = {}, snap = v3Snapshot(),
      nolink = ataxiaTemp.outcomeKey == key, defences = {} }
  end
  local gave = perName("gaveAt", target)
  local deadlines = ataxiaTemp.tarAffDeadline or {}
  for _, a in ipairs(keys) do
    if rec.before[a] == nil then
      local p = getAffProbabilityV3 and getAffProbabilityV3(a) or 0
      rec.before[a] = { p = p, held = (p > 0) or (tAffs and tAffs[a] and true) or false, tAff = tAffs and tAffs[a],
        timer = affTimers and affTimers[a], conf = affLastConfirmedV3 and affLastConfirmedV3[a], gave = gave[a],
        deadline = deadlines[a] }
    end
  end
  return rec
end

local giveLinkLine
-- End of the give: what was added, stamped per name, and the next-line link armed once for the record.
local function giveEnd(rec, added)
  if not rec then return end
  if rec.defence then
    -- His defence given from a block line while a give waits for its next line (274 gives rebounding before the link
    -- runs): when nothing else changed V3 since that give, the restore gives the defence again.
    if rec.fp then
      local after = v3Print()
      for _, o in ipairs(openGives()) do
        if o.fpAfter == rec.fp then
          o.fpAfter = after
          for _, k in ipairs(rec.keys) do o.defences[k] = true end
        end
      end
    end
    return
  end
  local gave = perName("gaveAt", rec.who)
  local t = blockNow()
  for _, a in ipairs(added or {}) do
    if type(a) == "string" then
      rec.affs[#rec.affs + 1] = a
      gave[a] = t
    end
  end
  rec.fpAfter = v3Print()
  ataxiaTemp.giveRec = rec
  if not rec.listed then   -- the last few, for a line that names ONE affliction of a hit (ataxia_drivenOff)
    rec.listed = true
    local list = ataxiaTemp.recentGives or {}
    ataxiaTemp.recentGives = list
    list[#list + 1] = rec
    while #list > 6 do table.remove(list, 1) end
  end
  if not rec.nolink and not rec.linked and tempLineTrigger then
    rec.linked = true
    local o = openGives()
    o[#o + 1] = rec
    tempLineTrigger(1, 1, function() giveLinkLine(rec, line) end)
  end
end

local function restartClock(a, b)
  if b.deadline then
    startClock(a, math.max(b.deadline - blockNow(), 0.05))   -- the old clock's remainder (review MEDIUM 6)
  else
    stopClock(a)
  end
end

-- Take a give back: the block line says it never reached the target.
local function retract(rec)
  if not rec or rec.done then return {} end
  rec.done = true
  local here = type(target) == "string" and rec.who == target   -- a new target has a fresh tracker: nothing to undo
  if here then
    if rec.snap and v3Print() == rec.fpAfter then
      v3Restore(rec.snap)
      for d in pairs(rec.defences) do
        if applyAffV3 then applyAffV3(d) end
      end
    else
      -- V3 changed since (a cure on the block line): undo only what is exact. An affliction that no branch held is
      -- removed; one that was already held (wholly or in part) is left as it is now.
      for a, b in pairs(rec.before) do
        if b.p == 0 and removeAffV3 and getAffProbabilityV3 and getAffProbabilityV3(a) > 0 then removeAffV3(a) end
      end
    end
  end
  local gave = perName("gaveAt", rec.who)
  for a, b in pairs(rec.before) do
    gave[a] = b.gave
    if here then
      if tAffs then tAffs[a] = b.tAff end
      if affTimers then affTimers[a] = b.timer end
      if affLastConfirmedV3 then affLastConfirmedV3[a] = b.conf end
      restartClock(a, b)
    end
  end
  if here then
    if updateAffDisplayV3 then pcall(updateAffDisplayV3) end
    if checkTargetLocks then pcall(checkTargetLocks) end   -- the lock globals read the tracker (review LOW)
  end
  local out = {}
  for _, a in ipairs(rec.affs) do out[#out + 1] = a end
  return out
end

--- A block line of OUR attack on `who` (nil = target). `how` says who saw it: "line" (its own trigger), "link", "outcome
--- line", or a class trigger's name. Returns true when it stamped. It takes back only a give whose next line this is.
function ataxia_attackBlocked(who, kind, how, took, recId)
  ataxiaTemp = ataxiaTemp or {}
  who = (type(who) == "string" and who ~= "") and who or target
  if type(who) ~= "string" or type(kind) ~= "string" then return false end
  local t = blockNow()
  local key = lineKey()
  local list = perName("blocks", who)
  local last = list[#list]
  local new = not (last and last.kind == kind and last.key == key and t - last.at < 0.05)
  if new then
    list[#list + 1] = { kind = kind, at = t, how = how or "line", key = key }
    while #list > ataxia_BLOCK_KEEP do table.remove(list, 1) end
  end
  if took == nil then
    -- A trigger of the block line itself (274, 007, an outcome line). A give still waiting for its next line is due on
    -- THIS line (its link has not fired yet, and it was made on another line): do the link's work now, so that one block
    -- line raises one event (re-review N4: 274 before the link raised two, and the fight log wrote two !tar rows).
    local here, row = ataxia_blockKindOf(line, who)
    if here == kind and row then
      local o = openGives()
      for i = #o, 1, -1 do
        local r = o[i]
        if not r.done and not r.closed and type(r.who) == "string" and r.who:lower() == who:lower() and r.key ~= key then
          table.remove(o, i)
          r.closed = true
          if not row.inplace and t - r.at <= ataxia_BLOCK_LINK then took, recId = retract(r), r.id end
          break
        end
      end
    end
  end
  took = type(took) == "table" and took or {}
  if not new and #took == 0 then return true end
  raiseEvent("tar blocked", who, kind, took, recId)
  return true
end

-- METABOLISE (2026-12-21; kb/defences/metabolise.md): "Gritting his teeth, X drives off the attempt to afflict him with
-- paralysis." names no attacker: in a group it is mostly an ally's attempt. So it takes back only OUR newest give of that
-- affliction, under DRIVE_OFF_AGE s and DRIVE_OFF_LINES game lines old, made on a line of ours, and only when the line before
-- this one is ours too (an ally's attempt has the ally's line there: OURS, 2026-12-21_135420_Titonus.log 14:00:43.349, 52 ms
-- after our own smash). Not the next-line link: with two venoms the line follows the SECOND hit and can name the first. The
-- other afflictions of the hit stay, and so does one he already had (ours changed nothing there).
local DRIVE_OFF_AGE, DRIVE_OFF_LINES = 0.05, 4
local function ownLine(text)
  text = " " .. tostring(text):lower() .. " "
  return text:find("%Ayou%A") ~= nil or text:find("%Ayour%A") ~= nil
end
--- Returns true when our give was taken back, else false and the reason.
function ataxia_drivenOff(who, aff)
  ataxiaTemp = ataxiaTemp or {}
  if type(who) ~= "string" or type(target) ~= "string" or who:lower() ~= target:lower() then return false, "not our target" end
  if not ownLine(ataxiaTemp.prevLine) then return false, "the line before is not ours: an ally's attempt" end
  local list, here = ataxiaTemp.recentGives or {}, tonumber(ataxiaTemp.gameLine) or 0
  for i = #list, 1, -1 do
    local rec = list[i]
    local n, text = rec.key:match("^(%d+)|(.*)$")
    local b = rec.before[aff]
    if b and rec.who == target and not rec.done and not (rec.drove and rec.drove[aff])
      and blockNow() - rec.at <= DRIVE_OFF_AGE and here - (tonumber(n) or 0) <= DRIVE_OFF_LINES
      -- A multiline hit trigger gives on the line after its hit line, which can be this very line.
      and (rec.key == lineKey() or ownLine(text)) then
      rec.drove = rec.drove or {}
      rec.drove[aff] = true
      perName("gaveAt", rec.who)[aff] = b.gave
      if affTimers then affTimers[aff] = b.timer end
      if affLastConfirmedV3 then affLastConfirmedV3[aff] = b.conf end
      restartClock(aff, b)
      if b.held then return false, "he had it before our hit" end
      if removeAffV3 and getAffProbabilityV3 and getAffProbabilityV3(aff) > 0 then removeAffV3(aff) end
      if tAffs then tAffs[aff] = b.tAff end
      if updateAffDisplayV3 then pcall(updateAffDisplayV3) end
      if checkTargetLocks then pcall(checkTargetLocks) end
      if ataxia_partyAffsDrop then ataxia_partyAffsDrop(who, aff) end
      raiseEvent("tar blocked", rec.who, "metabolise", { aff }, rec.id)
      return true
    end
  end
  return false, "no fresh give of ours"
end

giveLinkLine = function(rec, text)
  local o = openGives()
  for i = #o, 1, -1 do
    if o[i] == rec then table.remove(o, i) end
  end
  if rec.done or rec.closed then return end
  rec.closed = true   -- one line: a block line later than the next one belongs to another attack
  if blockNow() - rec.at > ataxia_BLOCK_LINK then return end
  local kind, row = ataxia_blockKindOf(text, rec.who)
  if not kind then return end
  if row.inplace then
    -- The next attack's own line (it replaces that attack's hit line): this give stays.
    ataxia_attackBlocked(rec.who, kind, "link: the next attack's line, this give stays")
  else
    ataxia_attackBlocked(rec.who, kind, "link", retract(rec), rec.id)
  end
end

--- A multiline trigger read its outcome line (the line after its hit line) and gives on it: no link for this line's
--- gives, and a block on this line is stamped. Returns the kind, or nil.
function ataxia_outcomeLine(who, text)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.outcomeKey = lineKey()
  who = (type(who) == "string" and who ~= "") and who or target
  local kind, row = ataxia_blockKindOf(text or line, who)
  if kind then ataxia_attackBlocked(who, kind, "outcome line") end
  -- A line that replaces an attack line is the NEXT attack's: this trigger's own hit stands (re-review N5).
  if row and row.inplace then return nil end
  return kind
end

--- tarAffed for a give that no hit line of ours carries: no link, no landing stamp.
function ataxia_tarAffedNoLink(...)
  ataxiaTemp = ataxiaTemp or {}
  local was = ataxiaTemp.giveNoLink
  ataxiaTemp.giveNoLink = true
  local ok, err = pcall(tarAffed, ...)
  ataxiaTemp.giveNoLink = was
  if not ok then error(err, 0) end
end

--- The latest block on `who` (nil = target) at or after `since`: its kind and time, or nil.
function ataxia_blockedSince(who, since)
  who = (type(who) == "string" and who ~= "") and who or target
  local list = type(who) == "string" and ataxiaTemp and ataxiaTemp.blocks and ataxiaTemp.blocks[who:lower()]
  local b = list and list[#list]
  if b and b.at >= (since or 0) then return b.kind, b.at end
  return nil
end

--- "landed", "blocked" or "none" for `aff` sent to `who` (nil = target) at `sentAt`. "none" is NOT a cure: no line
--- told us anything (a refusal, a round still in the queue, a line we do not read).
function ataxia_attackOutcome(who, aff, sentAt)
  who = (type(who) == "string" and who ~= "") and who or target
  if type(who) ~= "string" then return "none" end
  local gave = ataxiaTemp and ataxiaTemp.gaveAt and ataxiaTemp.gaveAt[who:lower()]
  if aff and gave and (gave[aff] or -math.huge) >= (sentAt or 0) then return "landed" end
  if ataxia_blockedSince(who, sentAt or 0) then return "blocked" end
  return "none"
end

function ataxia_landed(who, aff, sentAt)
  return ataxia_attackOutcome(who, aff, sentAt) == "landed"
end

-- The give hooks of tarAffed and its siblings (below). Global names so that a test can see them; nothing else calls them.
ataxia_giveBegin, ataxia_giveEnd = giveBegin, giveEnd
ataxia_ownLine = ownLine   -- limb_hits_unorganised/002

-- The count of horror on the target, from our own Unnamable lines. `true` is a horror that a party call gave
-- (paAff): one stack. `false` is none. Both reached the arithmetic below as they were, and it threw.
local function horrorCount()
  return tonumber(tAffs.horror) or (tAffs.horror and 1) or 0
end

-- The count is in one place. V3 holds a horror as one affliction: its sync wrote `true` over the number, and
-- one lobelia took all stacks. So V3 lets go of it as soon as we count (and tarAffed gives it none then).
local function setHorror(n)
  if removeAffV3 and getAffProbabilityV3 and getAffProbabilityV3("horror") > 0 then removeAffV3("horror") end
  tAffs.horror = n
end

function unnamableHorrorSet()
  setHorror(math.max(horrorCount(), 1))
  
	local cstring = "<sienna>[<tomato>hor<NavajoWhite>"..tAffs.horror.."<sienna>] "
  cinsertText(cstring)
end

function unnamableHorrorRaise()
  setHorror(math.min(horrorCount() + 1, 5))
  
  local hlset = ataxia.settings.affhl	
	local cstring = "<sienna>[<tomato>hor<NavajoWhite>"..tAffs.horror.."<sienna>] "
  cinsertText(cstring)
end

function unnamableHorrorLower()
  local count = horrorCount()
  if count < 1 then return end -- we held none
  setHorror(count >= 3 and count - 2 or count - 1)
  if tAffs.horror < 1 then
    cecho("\n<red> -= horror cured completely =-")
    tAffs.horror = nil
  else
    cecho("\n<green> -= horror at "..tAffs.horror.." =-")
  end
end

-- pali_addPyre / pali_removePyre / pali_addBurns were DELETED in v4.7.276.
--
-- They maintained `ataxia.afflictions.pyre` / `.burning` -- our SELF counters -- but their
-- only reachable caller was tarAffed's target branch (above), so they were fed by our own
-- offence against an enemy: tarAffed("burns") fires from 492_Flamewhip and 493_Blisters,
-- both of which match OUR attack line. They also carried the only setter for
-- `ataxiaTemp.fightingPaladin` and the only call to checkDamnationThreat -- which is why
-- both were effectively dead, since no trigger in src_new applies pyre to US through
-- tarAffed.
--
-- GMCP now owns both counters (ataxia_stackAff -> setStackAff), and gotAff owns the Paladin
-- auto-detect and the Damnation alarm -- the SELF path, where a self affliction belongs.
-- See 004_Aff_gains_losses.lua.

function tarZealHit(aff)
	if not affs_to_colour then populate_aff_colours() end
	
	local cstring = "<maroon>["
	
	cstring = cstring.."<"..affs_to_colour[aff][1]..">"..affs_to_colour[aff][2]:upper()
	cstring = cstring.."<maroon>] <reset>"..target.." afflicted with "..aff.."."
	deleteLine()
	cecho("\n"..cstring)

	local give = giveBegin({ aff })
	tAffs[aff] = true
	if applyAffV3 then applyAffV3(aff) end
	startClock(aff)
	giveEnd(give, { aff })

	if ataxiaTemp.showingAffs then
		displayTargetAffs()
	end
end

function tarGained(event, affList )
	if not affs_to_colour then populate_aff_colours() end
  local hlset = ataxia.settings.affhl	
	local cstring = ""
	
	if event == "tar afflicted" then
		for num, aff in pairs(affList) do
			if affs_to_colour[aff] then
				cstring = cstring.."<"..affs_to_colour[aff][1]..">"..affs_to_colour[aff][2]:upper()
			else
				cstring = cstring.."<white>"..string.sub(aff, 1, 3):upper()
			end
			if num ~= #affList then cstring = cstring.."<maroon>|" end
		end
    
    if hlset == "default" then
      cstring = "<maroon>["..cstring.."<maroon>] "
    elseif hlset == "bar" then
      cstring = cstring.."| "
    else
      cstring = cstring..": "
    end
		-- While a Shikudo combo is being read, its [SK] line lists these instead (shikudo/012):
		-- the inline tag landed a row off (v4.7.456, the 2026-10-27 group log).
		if not (shikudoEcho and shikudoEcho.recording and shikudoEcho.recording()) then
			cinsertText(cstring)
		end
	end
	
	if ataxiaTemp.showingAffs then
		displayTargetAffs()
  elseif zgui then
    zgui.showTarAffs()
	end
end
registerAnonymousEventHandler("tar afflicted", "tarGained")

-- DSL party relay: each hit hands its afflictions to the one party line of the round (ataxia_partyAffs, ataxia/016;
-- v4.7.797). Until then hit 1 waited for hit 2, so a first hit with no second one was never called.
function dslPartyRelay(affStr)
  if not partyrelay or (ataxia.afflictions and ataxia.afflictions.aeon) then return end
  if ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, affStr) end
end








function erAff(what)
    -- Special numeric tracking
    if what == "haemophilia" then
        -- v4.7.420: this branch reset only the bleed counters, never the affliction, so
        -- erAff("haemophilia") left tAffs.haemophilia true (the V3 sync now clears it as well, but
        -- only where V3 held it).
        tAffs.haemophilia = false
        tAffs.bleed = 0
        tAffs.bleeding = 0
    elseif what == "crescendo" then
        tAffs.crescendo = 0
    else
        tAffs[what] = false
    end
    affTimers[what] = false
    stopClock(what)

    -- V3 core removal (handles branching state + sync)
    if removeAffV3 then removeAffV3(what) end

    -- Repeat offence
    if ataxiaTemp and ataxiaTemp.repeatOffence and not ataxiaTemp.doRepeat then
        enableTrigger("Repeat Offence")
    end

    -- GUI updates
    if ataxiaTemp and ataxiaTemp.showingAffs then
        displayTargetAffs()
    elseif zgui then
        zgui.showTarAffs()
    end

    -- Occultist aura tracking
    if ataxiaTemp and ataxiaTemp.class == "Occultist" and readAuraAffs and readAuraAffs.count then
        readAuraAffs.count = readAuraAffs.count - 1
    end
    raiseEvent("target cured aff", what)
end

-- TIMED AFFLICTIONS ON THE TARGET (v4.7.405).
--
-- Some afflictions wear off on their own after a fixed time (the game's own `Default time`,
-- AFFLICTION SHOW, kb/afflictions/afflictions.json). Each trigger used to run its own timer, and
-- several did not work: `tempTimer(10, [[tAffs.hamstring = nil]])` writes the OLD table only, and
-- V3 copies its own belief back over tAffs on the next sync, so hamstring/airfist/voidfist never
-- expired at all. Others had no timer (hellsight, dazzle, muddled, scalded via resonance).
--
--   ataxia_tarAffTimed(aff[, seconds])  -- give it, and expire it after the game's duration.
--                                          A repeat restarts the clock (the game refreshes it).
--   ataxia_tarAffFaded(aff)             -- a third-person expiry LINE saw it go: remove it now
--                                          and cancel the clock. A line is exact; the clock is
--                                          the backstop for a line we miss or have not captured.
--
-- Keys are the names OUR code uses (hamstring, airfist), which can differ from the game's
-- (hamstrung, airfisted). The timer only removes it if the target is still the one it was
-- given to; a target change resets V3 anyway.
-- dazzled goes by the game's name: the tree pool and the head salve list (008, 007) name it so,
-- and under the old key "dazzle" no tree or head mending could take it, so its share of each cure
-- went to the other afflictions. priest/003 passes "dazzled". ataxia_tarAffTimed still renames the
-- old key, though no shipped caller passes it now (test_target_timed_affs pins the rename).
ataxia_TARGET_AFF_SECONDS = {
  hamstring = 10,      -- game: hamstrung, 10 seconds
  airfist = 15,        -- game: airfisted, 15 (the old 18s timer never worked)
  voidfist = 15,       -- game: voidfisted, 15
  dazzled = 60,        -- 60 (also cured by mending to the head, and a random cure)
  hellsight = 120,     -- game: 120 (also cured by smoking valerian)
  muddled = 12,
  scalded = 20,
  ensorcelled = 20,    -- the old timer used 21
  vinewreathed = 20,
  waterbond = 30,      -- game: waterbonds, 30
  blistered = 15,      -- cured by time only; 15 s is ours, the game's record gives none (general/022)
  blackout = 4,        -- game: 4 seconds, cured by time (AFFLICTION SHOW); the old timers used 3.5
  -- Since 2026-10-23 the cure lines of 25 afflictions show only to somebody with the skill that gives them
  -- (classleads 178, Misc 232; kb/afflictions/class-cures.md has the table). Those that an eat, a smoke, a
  -- focus or a salve cures leave through V3 as any other. These are cured by time, or by something that we
  -- cannot tell apart, so without a clock a missed line kept them for the whole fight.
  constricted = 30, reeling = 20, snared = 20, -- game: the same
  enmesh = 6,          -- game: 6 (the post of 2026-10-23 says "enmeshed": TARGET_AFF_WORDS)
  disrupted = 10,      -- ours, a backstop: only the target's CONCENTRATE ends it (788), and the game gives no time
  -- Every tick starts it again (general/025). Ours: the one conflagration in our logs ticked 3.2 s after the
  -- cast and ended 3.8 s later with no second tick (kb/raw/logs/ours/2026-10-12_201153_Tabethys.log:236-276).
  conflagration = 20,
  hatred = 20,         -- the legend card gives it for 20 s (HELP LEGENDDECK); the game's record has no time
  inquisition = 20,    -- ours, the timer that priest/007 had: it ends when guilt, spiritburn and prone are gone
  -- The game gives no time, and no log holds one of them from start to end. 60 is a BACKSTOP of ours, long on
  -- purpose: the fade line stays the authority, and a Psion must not blast a mind that is still ravaged.
  petrified = 60, mindravaged = 60, coldfate = 60, degenerate = 60,
  kkractlebrand = 60, latched = 60, -- a health sip cures these two, and the sip line does not name the elixir
}

-- The game's word, or a person's, and the key of our tracker. A party call brings the word (paAff, ataxia/001):
-- as an entry of the table above it counts as known and comes to ataxia_tarAffTimed, which changes it into the key.
-- No shipped caller passes "dazzle" now (priest/003 gives dazzled).
local TARGET_AFF_WORDS = {
  dazzle = "dazzled", enmeshed = "enmesh", latch = "latched", hamstrung = "hamstring", airfisted = "airfist",
  voidfisted = "voidfist", waterbonds = "waterbond",
}
for word, key in pairs(TARGET_AFF_WORDS) do
  ataxia_TARGET_AFF_SECONDS[word] = ataxia_TARGET_AFF_SECONDS[key]
end

-- OUR hamstring lasts longer with the Blademaster eagle feather (power enhanced_shin, +5 s; the size
-- from docs/artefacts-reference.md, accepted by the user 2026-11-14: the game's power record states
-- none). Only our own strike gets it: another Blademaster's artefacts are not known, so their
-- hamstring keeps the game's 10 s (striking/002 tells the two lines apart).
function ataxia_ourHamstringSeconds()
  local base = ataxia_TARGET_AFF_SECONDS.hamstring
  local add = ataxia_artefactSize and ataxia_artefactSize("enhanced_shin", "add", 0) or 0
  return base + (tonumber(add) or 0)
end

function ataxia_tarAffTimed(aff, seconds)
  aff = TARGET_AFF_WORDS[aff] or aff
  tarAffed(aff)            -- starts the clock of the table
  startClock(aff, seconds) -- and this one takes its place, for a duration that the table does not know
end

function ataxia_tarAffFaded(aff)
  aff = TARGET_AFF_WORDS[aff] or aff   -- "Ada: enmeshed faded." (trigger 426)
  stopClock(aff)
  erAff(aff)
end

-- Is the target's head broken (level 2 or more)? Our limb counter knows our own hits, and `damagedhead` and
-- `mangledhead` what a line or a party call gave. Trigger 632 writes `damagedhead` only when no leg, arm or
-- torso is broken too, so the belief alone missed a head that broke second.
function ataxia_targetHeadBroken()
  local hits = lb and type(target) == "string" and lb[target] and lb[target].hits
  if hits and (tonumber(hits.head) or 0) >= 100 then return true end
  return (tAffs and (tAffs.damagedhead or tAffs.mangledhead)) and true or false
end

function haveAff(what)
    if haveAffV3 then return haveAffV3(what) end
    -- Ultra-fallback during load order (before V3 script loads)
    return tAffs and tAffs[what] and true or false
end

function tarAffed(...)
  local affs = arg
  local added = {}
  local give = giveBegin(affs)

  for _, aff in pairs(affs) do
    if type(aff) ~= "number" then
      if aff == "sensitivity" then
        if tAffs.deafness then
          tAffs.deafness = false
          if removeAffV3 then removeAffV3("deafness") end
          table.insert(added, "nodeaf")
        else
          tAffs.sensitivity = true
          if applyAffV3 then applyAffV3("sensitivity") end
          table.insert(added, "sensitivity")
          affTimers.sensitivity = getEpoch()
        end
      elseif aff == "burns" or aff == "burn" or aff == "pyre" then
        -- These used to call pali_addBurns/pali_addPyre, which write
        -- `ataxia.afflictions.burning` / `.pyre` -- OUR SELF-AFFLICTION TABLE -- from the
        -- TARGET path. Harmless while those keys were never real numbers; since v4.7.274
        -- they are the Damnation alarm's only input and the static burning4/burning5
        -- escalation reads them, so five flamewhips on an enemy would trip a kill-condition
        -- response for a burn we do not have. Routed through the normal target path now.
        local canonical = (aff == "pyre") and "pyre" or "burning"
        tAffs[canonical] = true
        if applyAffV3 then applyAffV3(canonical) end
        table.insert(added, canonical)
        affTimers[canonical] = getEpoch()
      else
        -- Core tracking: V1 cache + V3 branching state. A counted horror keeps its count (setHorror).
        if not (aff == "horror" and tonumber(tAffs.horror)) then
          tAffs[aff] = true
          if applyAffV3 then applyAffV3(aff) end
        end
        startClock(aff)
        table.insert(added, aff)
        affTimers[aff] = getEpoch()
      end
    end
  end
  giveEnd(give, added)
  if not table.contains(affs, "burn") and not table.contains(affs, "burns") then
    raiseEvent("tar afflicted", added)
    checkTargetLocks()
  end
end

function addAffList(affTable)
  if type(affTable) ~= "table" then return end
  local affs = affTable
  local added = {}
  local give = giveBegin(affs)

  for _, aff in pairs(affs) do
    if type(aff) ~= "number" then
      if aff == "sensitivity" then
        if tAffs.deafness then
          tAffs.deafness = false
          if removeAffV3 then removeAffV3("deafness") end
          table.insert(added, "nodeaf")
        else
          tAffs.sensitivity = true
          if applyAffV3 then applyAffV3("sensitivity") end
          table.insert(added, "sensitivity")
          affTimers.sensitivity = getEpoch()
        end
      elseif aff == "burns" or aff == "burn" then
        -- magi_addBurns() is not defined anywhere in src_new -- it survives only in a stale
        -- build artefact -- so this call THREW every time, aborting the rest of the handler.
        -- Routed through the normal target path, which is what it should always have been:
        -- applyAffV3("burning") is what maintains targetBurningLevelV3.
        tAffs.burning = true
        if applyAffV3 then applyAffV3("burning") end
      else
        tAffs[aff] = true
        if applyAffV3 then applyAffV3(aff) end
        startClock(aff)
        table.insert(added, aff)
        affTimers[aff] = getEpoch()
      end
    end
  end
  giveEnd(give, added)
  if not table.contains(affs, "burn") and not table.contains(affs, "burns") then
    raiseEvent("tar afflicted", added)
    checkTargetLocks()
  end
end

function tarSingleAff(what)
	local aff = what
	local give = giveBegin({ what })
	if what == "sensitivity" then
		if tAffs.deafness then
			aff = "nodeaf"
			tAffs.deafness = false
			if removeAffV3 then removeAffV3("deafness") end
		else
			tAffs.sensitivity = true
			if applyAffV3 then applyAffV3("sensitivity") end
		end
	elseif what == "burns" or what == "burn" then
		-- See above: magi_addBurns() has no definition in src_new and threw here too.
		tAffs.burning = true
		if applyAffV3 then applyAffV3("burning") end
	elseif not tAffs[what] then
		tAffs[what] = true
		if applyAffV3 then applyAffV3(what) end
	end
	startClock(what)
	giveEnd(give, { aff })

	if what ~= "burns" and what ~= "burn" then
		local affs = { aff }
		raiseEvent("tar afflicted", affs)
		checkTargetLocks()
	end
end

function tarDoubleAff(affone, afftwo)
	if not affs_to_colour then populate_aff_colours() end
	local give = giveBegin({ affone, afftwo })
	if affone == "sensitivity" then
		if tAffs.deafness then
			affone = "nodeaf"
			tAffs.deafness = false
			if removeAffV3 then removeAffV3("deafness") end
		else
			tAffs.sensitivity = true
			if applyAffV3 then applyAffV3("sensitivity") end
		end
	else
		tAffs[affone] = true
		if applyAffV3 then applyAffV3(affone) end
	end

	if afftwo == "sensitivity" then
		if tAffs.deafness then
			afftwo = "nodeaf"
			tAffs.deafness = false
			if removeAffV3 then removeAffV3("deafness") end
		else
			tAffs.sensitivity = true
			if applyAffV3 then applyAffV3("sensitivity") end
		end
	else
		tAffs[afftwo] = true
		if applyAffV3 then applyAffV3(afftwo) end
	end

	startClock(affone)
	startClock(afftwo)
	local affs = { affone, afftwo }
	giveEnd(give, affs)
	raiseEvent("tar afflicted", affs)
	checkTargetLocks()
end

function tarTripleAff(affone, afftwo, affthree)
	local give = giveBegin({ affone, afftwo, affthree })
	if not tAffs[affone] then
		tAffs[affone] = true
		if applyAffV3 then applyAffV3(affone) end
	end
	if not tAffs[afftwo] then
		tAffs[afftwo] = true
		if applyAffV3 then applyAffV3(afftwo) end
	end
	if not tAffs[affthree] then
		tAffs[affthree] = true
		if applyAffV3 then applyAffV3(affthree) end
	end

	startClock(affone)
	startClock(afftwo)
	startClock(affthree)
	local affs = { affone, afftwo, affthree }
	giveEnd(give, affs)
	raiseEvent("tar afflicted", affs)
	checkTargetLocks()
end

function tarBonusAff(aff)
	if not affs_to_colour then populate_aff_colours() end
	local give = giveBegin({ aff })
	tAffs[aff] = true
	if applyAffV3 then applyAffV3(aff) end
	giveEnd(give, { aff })
	cecho("<NavajoWhite> +<"..affs_to_colour[aff][1]..">"..affs_to_colour[aff][2]:upper().."<NavajoWhite>+")
end

function displayTargetAffs()
	ataxiagui.tarAffsConsole:clear()
	ataxiagui.tarAffsConsole:setFontSize(8)
	ataxiagui.tarAffsConsole:setWrap(36)

	local ignoreAffs = {"curseward", "blindness", "deafness", "rebounding", "shield"}
	local str = "<a_brown>[<NavajoWhite>"..tostring(target or "?"):title().."<a_brown>]: "
	for aff, boo in pairs(tAffs) do
		if boo ~= false and not table.contains(ignoreAffs, aff) then
			if affs_to_colour[aff] then
				str = str.."<"..affs_to_colour[aff][1]..">"..affs_to_colour[aff][2].." "
			else
				str = str.."<DimGrey>"..string.sub(aff, 1, 3).." "
			end
		end
	end

	ataxiagui.tarAffsConsole:cecho(str)
end