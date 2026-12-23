--[[mudlet
type: script
name: Magi Group Lock
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Mage
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE MAGI PIECE TABLE FOR THE GROUP TRUELOCK ENGINE (wave B1 of docs/plans/all-classes-adaptive.md; the engine is
-- ataxia/012_Group_Lock_Engine.lua, its doc .claude/projects/group-lock/README.md; the class page .claude/classes/magi.md,
-- "Group truelock"). PURE: no Mudlet call, no state. `sr` (004 magi.offense.selectGroupLock) builds the spec here from
-- the live resonance and V3 once a press; the group simulator (tools/sim/group/group_sim.py) loads this same file.
--
-- A Magi piece is not one command. It is a cast whose RESONANCE gives it as a plane grows into a level (record 272,
-- kb/raw/abadmin/elementalism_resonance_272.txt): air 0 -> 1 asthma, earth 1 -> 2 a stun and paralysis, water 2 -> 3
-- anorexia. Each cast raises every plane it channels by one (PLAYER: Tabethys's kill log, .claude/classes/magi.md
-- "Resonance Budgeting"). So the command that gives a piece depends on the levels, and one cast can give several:
-- MUDSLIDE at earth 1 and water 2 gives slickness (its own, record 3144), paralysis and anorexia at once (Tabethys's
-- "par, sli, ano, prone"). Each entry therefore names `covers`, the pieces this cast gives on THIS cast, and the engine
-- counts one pick for all of them (its "A command that gives several pieces").
--
-- Costs are BASE (kb/classes/abadmin.json): MUDSLIDE 2.30 (3144), FULMINATE 2.40 (720), BOMBARD 2.40 (3143), MAGMA 2.30
-- (3145), FREEZE 2.20 (710), DEHYDRATE 2.30 (2050), EMANATION 2.40 (3148). OVERLOAD (3289) has no cost in its record:
-- 2.50 is ANOTHER PLAYER (Tabethys's six overloads at 1.95 s, kb/CONFLICTS.md #39). OURS is BASE x ataxia_eqFactor
-- (0.85; the 0.779 read in PvP, .claude/classes/magi.md "Adaptive forks"). The engine compares costs; one factor for all.

magiGroupLock = magiGroupLock or {}
local M = magiGroupLock

M.CAST = { mudslide = 2.3, fulminate = 2.4, bombard = 2.4, magma = 2.3, freeze = 2.2, dehydrate = 2.3,
           emanation = 2.4, overload = 2.5 }
-- A step the engine cannot see the end of costs this much a cast (MODEL: the mean of the casts above).
M.STEP = 2.35
-- The planes each cast channels (record 272 lists them under AB ELEMENTALISM; .claude/classes/magi.md).
M.PLANES = { mudslide = { "earth", "water" }, fulminate = { "air", "fire" }, bombard = { "air", "earth" },
             magma = { "earth", "fire" }, freeze = { "air", "water" }, dehydrate = { "fire", "water" } }
-- "Requires arms: 1" (the records above); FREEZE and EMANATION need none, OVERLOAD none (3289).
M.ARMS = { mudslide = true, fulminate = true, bombard = true, magma = true, dehydrate = true }
-- The order a tie between two casts goes by (fixed, so a press is reproducible).
M.ORDER = { "mudslide", "bombard", "fulminate", "freeze", "dehydrate", "magma" }
-- What resonance gives as a plane GROWS into a level (272); only the truelock pieces are named.
M.GROW = { air = { [1] = "asthma" }, earth = { [2] = "paralysis" }, water = { [3] = "anorexia" } }
-- The pieces and blockers a Magi can give (impatience: none; no Magi record gives it, .claude/classes/magi.md).
M.PIECES = { "paralysis", "asthma", "slickness", "anorexia", "weariness", "stupidity" }
M.OVERLOADS = { paralysis = true, asthma = true, slickness = true, anorexia = true, stupidity = true }

local function lvl(s, p) return tonumber(s.r and s.r[p]) or 0 end
local function has(s, a) return s.has and s.has(a) and true or false end

local function castable(s, spell)
  if s.armsOut and M.ARMS[spell] then return false end
  return true
end

--- The pieces (and weariness) a cast gives on this cast, in a list. `cmd` is "mudslide", "emanation air",
--- "overload asthma", ... `s` = { r = { air, earth, fire, water } (0-3), has = function(aff) }.
function M.gives(cmd, s)
  local out = {}
  local word, arg = tostring(cmd):match("^(%a+)%s*(%a*)$")
  if word == "overload" then
    if M.OVERLOADS[arg] then out[1] = arg end
    return out
  end
  if word == "emanation" then
    -- 3148: air gives paralysis and dizziness, and asthma instead of the dizziness on a dizzy target.
    if arg == "air" and lvl(s, "air") >= 3 then
      out[#out + 1] = "paralysis"
      if has(s, "dizziness") then out[#out + 1] = "asthma" end
    end
    return out
  end
  for _, p in ipairs(M.PLANES[word] or {}) do
    local now = lvl(s, p)
    local piece = now < 3 and M.GROW[p] and M.GROW[p][now + 1]
    if piece then out[#out + 1] = piece end
  end
  if word == "mudslide" then out[#out + 1] = "slickness" end
  -- 720: fulminated, then epilepsy, then paralysis on a target with both.
  if word == "fulminate" and has(s, "fulminated") and has(s, "epilepsy") then out[#out + 1] = "paralysis" end
  -- 2050: nausea and weariness (a weary target gets a burn instead).
  if word == "dehydrate" and not has(s, "weariness") then out[#out + 1] = "weariness" end
  -- One name once (bombard at air 0 and fulminate's chain both can name a piece twice in theory).
  local seen, uniq = {}, {}
  for _, a in ipairs(out) do
    if not seen[a] then seen[a], uniq[#uniq + 1] = true, a end
  end
  return uniq
end

local function contains(list, a)
  for _, x in ipairs(list) do if x == a then return true end end
  return false
end

-- How many of the listed pieces are missing on the target.
local function missingIn(s, list)
  local n = 0
  for _, a in ipairs(list) do if not has(s, a) then n = n + 1 end end
  return n
end

-- The best cast among `spells` (each castable): the most missing pieces it gives now, then the cheaper, then M.ORDER.
local function best(s, spells)
  local pick, pickN, pickCost
  for _, sp in ipairs(M.ORDER) do
    if spells[sp] and castable(s, sp) then
      local n, c = missingIn(s, M.gives(sp, s)), M.CAST[sp]
      if not pick or n > pickN or (n == pickN and c < pickCost) then
        pick, pickN, pickCost = sp, n, c
      end
    end
  end
  return pick
end

-- The casts that raise a plane.
local function raising(plane)
  local out = {}
  for sp, planes in pairs(M.PLANES) do
    if contains(planes, plane) then out[sp] = true end
  end
  return out
end

-- The casts that give `aff` on this cast.
local function givingNow(s, aff)
  local out = {}
  for sp in pairs(M.PLANES) do
    if contains(M.gives(sp, s), aff) then out[sp] = true end
  end
  return out
end

local function entry(s, cmd, aff, cost, why, setup)
  local word = cmd:match("^(%a+)")
  return { cmd = cmd, clock = "eq", cost = cost, cast = M.CAST[word] or M.STEP, setup = setup or false,
           covers = M.gives(cmd, s), why = why, src = "BASE, kb/classes/abadmin.json; OVERLOAD ANOTHER PLAYER" }
end

-- A route that lands `aff` after `steps` more casts, beginning with the best cast that raises `plane`.
local function stepOn(s, plane, aff, steps, why)
  local sp = best(s, raising(plane))
  if not sp then return nil end
  return entry(s, sp, aff, M.CAST[sp] + steps * M.STEP, why, true)
end

local function cheaper(a, b)
  if not a then return b end
  if not b then return a end
  return (b.cost < a.cost) and b or a
end

-- The best route to `aff` from these levels: now (one cast that gives it), else the shortest chain of casts. nil when
-- none is open (a plane already past its level and no other way, both arms out, ...).
function M.route(s, aff)
  local now = best(s, givingNow(s, aff))
  if aff == "paralysis" and lvl(s, "air") >= 3 and not now then
    now = "emanation air"
  elseif aff == "asthma" and lvl(s, "air") >= 3 and has(s, "dizziness") and not now then
    now = "emanation air"
  end
  local r
  if now then r = entry(s, now, aff, M.CAST[now:match("^(%a+)")], "this cast gives it") end
  if not r then
    local air, earth, water = lvl(s, "air"), lvl(s, "earth"), lvl(s, "water")
    if aff == "paralysis" then
      if earth == 0 then r = cheaper(r, stepOn(s, "earth", aff, 1, "earth 0: one cast to earth 1, then earth 1 -> 2")) end
      -- 720's chain: fulminated, epilepsy, paralysis.
      if castable(s, "fulminate") then
        local need = (has(s, "fulminated") and 0 or 1) + (has(s, "epilepsy") and 0 or 1)
        if need > 0 then
          r = cheaper(r, entry(s, "fulminate", aff, M.CAST.fulminate + need * M.STEP,
            "the fulminate chain: " .. need .. " more before the paralysis", true))
        end
      end
      if air < 3 then r = cheaper(r, stepOn(s, "air", aff, 3 - air, "air to 3, then EMANATION air")) end
    elseif aff == "asthma" then
      -- Air past 0: to 3, EMANATION air (paralysis and dizziness, air back to 0), then a cast at air 0; on a dizzy
      -- target the emanation itself gives it.
      if air >= 3 then
        r = entry(s, "emanation air", aff, M.CAST.emanation + M.STEP, "EMANATION air, then a cast at air 0", true)
      elseif air >= 1 then
        r = stepOn(s, "air", aff, (3 - air - 1) + (has(s, "dizziness") and 1 or 2), "air to 3, then EMANATION air")
      end
    elseif aff == "anorexia" then
      if water < 2 then
        r = stepOn(s, "water", aff, 2 - water, "water to 2, then water 2 -> 3")
      elseif water >= 3 then
        r = entry(s, "emanation water", aff, M.CAST.emanation + 3 * M.STEP, "EMANATION water clears water, then three", true)
      end
    end
  end
  -- OVERLOAD: any of its five on demand, one spare vibration a cast (3289), when it is cheaper than the route.
  if M.OVERLOADS[aff] and s.overload then
    local vibe = s.overload(aff)
    if vibe then
      local o = entry(s, "overload " .. aff, aff, M.CAST.overload, "OVERLOAD with the " .. vibe .. " vibration")
      o.vibe = vibe
      if not r or o.cost < r.cost then r = o end
    end
  end
  -- A step that went out and moved nothing we see (004 counts it on the SENT round): no more of it at these levels.
  if r and r.setup and s.stalled and s.stalled(r.cmd) then return nil, "stalled: " .. r.cmd .. " moved no resonance" end
  return r
end

--- The engine spec for these levels and this target. s = { r, has = fn(aff), armsOut = bool, overload = fn(aff) ->
--- vibe or nil, stalled = fn(cmd) -> bool }. Weariness and stupidity are blockers only (FITNESS, SALT).
function M.spec(s)
  local spec = { class = "Magi", slots = 1, pieces = {}, universal = {}, handaxe = false, notes = {},
                 onDamage = "its finisher, then its damage round" }
  for _, aff in ipairs(M.PIECES) do
    local e, why = M.route(s, aff)
    if e then spec.pieces[aff] = e elseif why then spec.notes[aff] = why end
  end
  return spec
end

--- The command to send for an entry's cmd ("mudslide" -> "cast mudslide at T"; "emanation air" -> "cast emanation at T
--- air"; "overload asthma" with its vibe -> "vibe destabilise <vibe> T asthma").
function M.command(e, tgt)
  local word, arg = tostring(e.cmd):match("^(%a+)%s*(%a*)$")
  if word == "overload" then return "vibe destabilise " .. tostring(e.vibe) .. " " .. tgt .. " " .. arg end
  if word == "emanation" then return "cast emanation at " .. tgt .. " " .. arg end
  return "cast " .. word .. " at " .. tgt
end
