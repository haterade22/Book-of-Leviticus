--[[mudlet
type: script
name: Bisect Threshold
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Class Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE BISECT SEND LINE: one place for every Runewarden BISECT site (dwb_runie, dwc_runie 004, the snb aliases; rwsnb and rw2h read the
-- line through ataxia_bisectThreshold and keep their own reading check, rw2h.healthKnown).
--
-- The record (kb/raw/abadmin/runelore_bisect_3107.txt): BISECT "deals first lightning damage then cutting damage"; an adventurer
-- "at 20% of their health or lower when the cutting damage would be applied" is slain. So the health to SEND at is
--   20 + the lightning hit's share of his maximum health.
-- Sensitivity "increases the damage of any painful attacks you receive" (kb/raw/live/affliction_show/sensitivity.txt), so with it the
-- lightning share is larger and the line is higher (the maintainer, 2026-12-17; the size is not known).
--
-- ataxia_bisectReady(tgt)      true when the last ASSESS (or party call) is of THIS target, at most MAX_AGE s old, and at or under the line (a sample: LAND_AGE, SETTLE_WINDOW, SLAY_WIN below).
--                              A target change resets php but not lastAssess (016), so a site that read lastAssess or php alone sent
--                              BISECT at a healthy new target (review 735, A1).
-- ataxia_bisectThreshold(tgt)  the line, and the reason with its parts.
--
-- Where each part comes from (docs/live-checks.md rows 600 and 601 close the open ones):
--   slay line 20          the game's record (SOURCE).
--   lightning share 14    MODEL. No game line states the lightning hit: ours show "Lightning follows the path of ..." and ASSESS bands.
--                         14 is what the old fixed line 34 implied; it sits inside the one bracket we hold (ANOTHER PLAYER, Miz,
--                         2026-12-17: failed at 39.8%, slew at about 21.5%: the share is between 1.5 and 19.8). No sensitivity: 34.
--   learned (this target, this session, ataxiaTemp.bisectLearn; `bisect reset` clears it). A sample starts on OUR fire line
--                         (highlighting/035: "Lightning follows the path of ... as you sweep it at <T>"), with the reading of T taken
--                         then (fresh, of T). The OUTCOME bounds the share (s = share x sensitivity factor f):
--                           slain (trigger 401, our kill, within SLAY_WIN s) at reading R:  share >= (R-20)/f   (a proven line)
--                           survived: a later reading R1 of T, over 20 and under R:         share <  (R-20)/f, so share <= (R-21)/f
--                         The drop R-R1 is lightning + cutting, so it is only an UPPER cap (median of 3 or more, +1), never under a proven slay.
--                         A lower bound over an upper one is conflicting evidence: it is ignored and the reason says so.
--   sensitivity factor    1.25 MODEL (a setting: ataxia.settings.bisect.sensitivity).
--   clamp                 never below 20, never above 45. No settings table: the old 34.
-- Settings (all unset by default; a value there was SET BY HAND and wins): ataxia.settings.bisect = { at, lightning, sensitivity }.
-- The old fixed line was never a saved key (dwbRunie.config is code); `samples` of the first build (never released) is ignored and
-- `bisect reset` deletes it.

local KILL_AT, LIGHTNING_MODEL, SENS_MODEL = 20, 14, 1.25
local MIN_AT, MAX_AT, FALLBACK = 20, 45, 34
local MAX_AGE, KEEP, MIN_DROPS = 8, 5, 3
-- A sample: the reading at the fire line at most LAND_AGE s old; the survive reading within SETTLE_WINDOW s after it; our kill within SLAY_WIN s.
-- (A longer wait lets a heal and a later fall pose as the swing's damage; another source can kill him in the gap.)
local LAND_AGE, SETTLE_WINDOW, SLAY_WIN = 2, 4, 1.5

local function clamp(x, lo, hi) if x < lo then return lo elseif x > hi then return hi end return x end

local function cfg()
  if not (ataxia and ataxia.settings) then return nil end
  ataxia.settings.bisect = ataxia.settings.bisect or {}
  return ataxia.settings.bisect
end

local function now() return (getEpoch and getEpoch()) or 0 end

local function sameName(a, b) return type(a) == "string" and type(b) == "string" and a:lower() == b:lower() end

-- Does the target we hold have sensitivity? Only the current target's afflictions are known.
local function targetSensitive(tgt)
  if tgt and type(target) == "string" and not sameName(tgt, target) then return false end
  if affConfigV3 and affConfigV3.enabled and haveAffV3 then return haveAffV3("sensitivity") and true or false end
  return (tAffs and tAffs.sensitivity) and true or false
end

local function median(t)
  local c = {}
  for i, v in ipairs(t) do c[i] = v end
  table.sort(c)
  local n = #c
  if n == 0 then return nil end
  if n % 2 == 1 then return c[(n + 1) / 2] end
  return (c[n / 2] + c[n / 2 + 1]) / 2
end

local function learnOf(who, make)
  if type(who) ~= "string" or not ataxiaTemp then return nil end
  local k = who:lower()
  if make then
    ataxiaTemp.bisectLearn = ataxiaTemp.bisectLearn or {}
    ataxiaTemp.bisectLearn[k] = ataxiaTemp.bisectLearn[k] or { drops = {}, n = 0 }
  end
  return ataxiaTemp.bisectLearn and ataxiaTemp.bisectLearn[k]
end

-- A pending sample becomes an outcome once the same target is read again AFTER the landing line.
local function settle()
  local p = ataxiaTemp and ataxiaTemp.bisectPending
  if not p then return end
  local t = ataxiaTemp.lastAssessAt
  if type(t) ~= "number" or t <= p.at or not sameName(ataxiaTemp.lastAssessWho, p.who) or t - p.at > SETTLE_WINDOW then
    if now() - p.at > SETTLE_WINDOW then ataxiaTemp.bisectPending = nil end
    return
  end
  ataxiaTemp.bisectPending = nil
  local p1 = ataxiaTemp.lastAssess
  -- Survived only on a reading that fell and is still over 20: a rise or no change is a heal or a swing that did nothing.
  if type(p1) ~= "number" or p1 <= KILL_AT or p1 >= p.p0 then return end
  local L = learnOf(p.who, true)
  local ceil = math.max(0, (p.p0 - KILL_AT - 1) / p.factor)
  L.ceil = L.ceil and math.min(L.ceil, ceil) or ceil
  L.drops[#L.drops + 1] = (p.p0 - p1) / p.factor
  while #L.drops > KEEP do table.remove(L.drops, 1) end
  L.n = L.n + 1
end

-- Returns the health % to send BISECT at, and the reason with its parts (for a decision log row).
function ataxia_bisectThreshold(tgt)
  local c = cfg()
  if not c then return FALLBACK, "BISECT line " .. FALLBACK .. "% (no settings: the old fixed line)" end
  settle()
  local at = tonumber(c.at)
  if at then
    local v = clamp(at, MIN_AT, MAX_AT)
    return v, "BISECT line " .. v .. "% (set by hand)"
  end
  local share, src = LIGHTNING_MODEL, "MODEL"
  local set = tonumber(c.lightning)
  if set then
    share, src = set, "set by hand"
  else
    local L = learnOf(tgt or target)
    if L then
      local lo, hi = L.lo, L.ceil
      if #L.drops >= MIN_DROPS then
        local cap = median(L.drops) + 1
        hi = hi and math.min(hi, math.max(cap, lo or 0)) or math.max(cap, lo or 0)
      end
      if lo and hi and lo > hi then
        src = "MODEL; what we learned of him conflicts: ignored"
      else
        local s = share
        if lo and s < lo then s = lo end
        if hi and s > hi then s = hi end
        if s ~= share then
          share, src = math.floor(s * 10 + 0.5) / 10, "learned from " .. (L.n + (L.slain or 0)) .. " BISECT outcome(s) of him"
        end
      end
    end
  end
  local factor, fsrc = 1, nil
  if targetSensitive(tgt) then
    factor = tonumber(c.sensitivity) or SENS_MODEL
    fsrc = (tonumber(c.sensitivity) and "set by hand" or "MODEL")
  end
  local v = clamp(math.floor((KILL_AT + share * factor) * 10 + 0.5) / 10, MIN_AT, MAX_AT)
  local why = string.format("BISECT line %s%% = %d slay + %s%% lightning (%s)", tostring(v), KILL_AT, tostring(share), src)
  if fsrc then why = why .. string.format(" x %s sensitivity (%s)", tostring(factor), fsrc) end
  return v, why
end

-- A health reading (%) of `tgt` that a finisher may trust: stamped with his name and at most MAX_AGE s old (the writers:
-- 698 ASSESS, 703 the hyena, 016 a party call). Else nil and the reason. A target change does not clear the reading, so a
-- finisher that reads ataxiaTemp.lastAssess alone fires on the OLD target's health (issue #179).
function ataxia_targetHealthRead(tgt)
  tgt = tgt or target
  local t = ataxiaTemp or {}
  if type(t.lastAssess) ~= "number" then return nil, "no health reading yet" end
  if not sameName(t.lastAssessWho, tgt) then
    return nil, "the last health reading is of " .. tostring(t.lastAssessWho) .. ", not " .. tostring(tgt)
  end
  if type(t.lastAssessAt) ~= "number" or now() - t.lastAssessAt > MAX_AGE then
    return nil, "the health reading of " .. tostring(tgt) .. " is older than " .. MAX_AGE .. " s"
  end
  return t.lastAssess
end

-- The send test of every site: a reading of THIS target, fresh, at or under the line. Returns true/false and the reason.
function ataxia_bisectReady(tgt)
  tgt = tgt or target
  local v, why = ataxia_bisectThreshold(tgt)
  local t = ataxiaTemp or {}
  local hp, no = ataxia_targetHealthRead(tgt)
  if not hp then return false, no .. "; " .. why end
  if t.lastAssess > v then return false, "health " .. t.lastAssess .. "% is over the line; " .. why end
  return true, "health " .. t.lastAssess .. "%; " .. why
end

-- OUR fire line (highlighting/035, "... as you sweep it at <T>, ..."): the sample starts here, with the reading of T taken now.
function ataxia_bisectLanded(name)
  local t = ataxiaTemp
  if not (t and cfg()) or type(name) ~= "string" then return end
  name = name:gsub("^The ", ""):gsub("^the ", "")
  settle() -- the sample before this swing ends here
  if type(t.lastAssess) ~= "number" or not sameName(t.lastAssessWho, name)
      or type(t.lastAssessAt) ~= "number" or now() - t.lastAssessAt > LAND_AGE then
    t.bisectPending = nil
    return
  end
  t.bisectPending = { who = name, p0 = t.lastAssess, at = now(), factor = targetSensitive(name) and (tonumber(cfg().sensitivity) or SENS_MODEL) or 1 }
end

-- The game's kill line (trigger 401), right after our BISECT. `mine` is true for the first-person "You have slain X."; else `killer` is the
-- name in "X has been slain by <killer>." and must be ours. No killer and not `mine` (the arrow line) is never credited.
function ataxia_bisectSlain(name, killer, mine)
  local p = ataxiaTemp and ataxiaTemp.bisectPending
  if not p or not sameName(p.who, name) or now() - p.at > SLAY_WIN then return end
  if not mine then
    if not killer then return end
    local me = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.name
    if type(me) ~= "string" or killer:lower():find(me:lower(), 1, true) == nil then return end
  end
  ataxiaTemp.bisectPending = nil
  local L = learnOf(p.who, true)
  local lo = (p.p0 - KILL_AT) / p.factor
  L.lo = L.lo and math.max(L.lo, lo) or lo
  L.slain = (L.slain or 0) + 1
end

-- `bisect reset`: forget what was learned (this session) and the saved samples of the first build.
function ataxia_bisectReset()
  if ataxiaTemp then ataxiaTemp.bisectLearn, ataxiaTemp.bisectPending = nil, nil end
  if ataxia and ataxia.settings and type(ataxia.settings.bisect) == "table" then ataxia.settings.bisect.samples = nil end
end
