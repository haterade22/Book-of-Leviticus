--- planner.lua -- a FORK of the Psion solo simulator (tools/sim/psion/psion_sim.py): a kill-route planner for the mind
-- mode, NOT in the package. Wave B3 (2026-12-17) built it as psion/003 for R7 of docs/plans/all-classes-adaptive.md (the
-- route whose kill is closest) and simulated it before release (R5); it did not beat the shipped order robustly, so it
-- stays here (.claude/classes/psion.md, "Kill routes (all)", the table of runs). Run it:
--     C:/Python314/python.exe -B tools/sim/psion/psion_sim.py --planner
-- Loaded after psion/001, it replaces psion.selectPrepare and psion.selectWeave with R.plan (the end of this file).
--
-- The two kills, both in their records:
--   DECONSTRUCT  two of mind, body and spirit unravelled at least three times (kb/raw/abadmin/weaving_deconstruct_2705.txt)
--   EXCISE       the target below 30% of mana (kb/raw/abadmin/psionics_excise_2725.txt)
-- An unweaving rises a level while it is held (weaving_unweave_2370: "the longer the unweaving process persists"); at
-- level 3 our Sensitivity line names it critical (trigger 527, criticalmind/body/spirit). The rate, one level every
-- TICK seconds, is a player's figure (.claude/classes/psion.md, MODEL; live check 401).
--
-- What the runs taught (MODEL): a server-side curer parks an unweaving until it is critical; an affliction of ITS herb
-- makes him eat that herb sooner and one eat takes a random affliction of the herb (kb/CONFLICTS.md #107), so goldenseal
-- pieces endanger the unweaving mind and ginseng pieces the body. The first version fed those "buffers" and killed in 1%.

psionRoutes = psionRoutes or {}
local R = psionRoutes

R.TICK = 4          -- MODEL: seconds a held unweaving needs to rise one level (a player's figure; live check 401)
R.CRIT = 3          -- BASE: weaving_deconstruct_2705 ("at least three times each")
R.EXCISE_AT = 30    -- BASE: psionics_excise_2725 ("below 30% of mana"), strictly below
R.ROUND = 2.3       -- BASE: an unweave, 2.30 s of balance (weaving_unweave_2370)
-- MODEL: the bleeding EXSANGUINATE ("bleeding significantly", weaving_exsanguinate_2703) and COMBUSTION ("bleeding
-- sufficiently", psionics_combustion_2724) need; no record names it, and tAffs.bleed is our own estimate (psion_bleedAdd,
-- ataxia/001). Live check 405.
R.BLEED_ENOUGH = 100
-- Weariness first against a class whose class cure it stops (FITNESS cures asthma: kb/afflictions/class-cures.md) and
-- against the passive curers of the old selectWeave (Priest, Occultist, Pariah).
R.WEARY_FIRST = { Monk = true, Runewarden = true, Infernal = true, Paladin = true, Blademaster = true, Druid = true,
                  Sentinel = true, Priest = true, Occultist = true, Pariah = true }
R.KINDS = { "spirit", "body", "mind" }
-- The preparation (weaving_prepare_2365) whose affliction keeps each kind on.
R.PREPARE_FOR = { spirit = "vapours", body = "laceration", mind = "rattle" }
R.PREPARE_AFF = { disruption = "paralysis", laceration = "haemophilia", dazzle = "clumsiness", rattle = "epilepsy",
                  vapours = "asthma" }
-- The buffer of each kind: the afflictions that share its cure (kb/sim/rules.json herb rows; the unweaving records).
R.BUFFER = {
  spirit = { "asthma" },
  body = { "haemophilia", "nausea", "addiction", "lethargy", "flushings", "scytherus", "darkshade" },
  mind = { "impatience", "stupidity", "dizziness", "epilepsy" },
}

local function held(s, a) return s.has and s.has[a] == true end

--- The level of one unweaving now: 3 when our Sensitivity line said critical; else 1 + one a TICK since it landed (our
--- stamp at the landing line, trigger 521), at most 2 (only the line proves 3); 0 when not held.
function R.level(s, kind)
  if held(s, "critical" .. kind) then return R.CRIT end
  if not held(s, "unweaving" .. kind) then return 0 end
  local at = s.uwAt and s.uwAt[kind]
  if type(at) ~= "number" or type(s.now) ~= "number" then return 1 end
  return math.min(R.CRIT - 1, 1 + math.floor(math.max(0, s.now - at) / R.TICK))
end

--- Seconds until this kind is critical, if nothing cures it: 0 when critical; held: the levels missing times TICK;
--- not held: one round to lay it, then two levels.
function R.eta(s, kind)
  local lv = R.level(s, kind)
  if lv >= R.CRIT then return 0 end
  if lv > 0 then return (R.CRIT - lv) * R.TICK end
  return R.ROUND + (R.CRIT - 1) * R.TICK
end

--- Is this kind safe from its cure now (spirit under asthma; body and mind under anorexia)?
function R.stuck(s, kind)
  if kind == "spirit" then return held(s, "asthma") end
  return held(s, "anorexia")
end

--- The buffer pieces held for one kind (how many other afflictions share its cure).
function R.buffered(s, kind)
  local n = 0
  for _, a in ipairs(R.BUFFER[kind]) do
    if held(s, a) then n = n + 1 end
  end
  return n
end

-- The order of the kinds on an equal time: a stuck kind first, then the one with more buffer, then spirit, body, mind.
local function better(s, a, b)
  local ea, eb = R.eta(s, a), R.eta(s, b)
  if ea ~= eb then return ea < eb end
  local sa, sb = R.stuck(s, a), R.stuck(s, b)
  if sa ~= sb then return sa end
  local ba, bb = R.buffered(s, a), R.buffered(s, b)
  if ba ~= bb then return ba > bb end
  local rank = { spirit = 1, body = 2, mind = 3 }
  return rank[a] < rank[b]
end

--- The pair of kinds whose deconstruct is closest, and its time (the slower of the two).
function R.pair(s)
  local ks = { "spirit", "body", "mind" }
  table.sort(ks, function(a, b) return better(s, a, b) end)
  local eta = math.max(R.eta(s, ks[1]), R.eta(s, ks[2]))
  -- Two kinds still to lay: they go one round after the other.
  if R.level(s, ks[1]) == 0 and R.level(s, ks[2]) == 0 then eta = eta + R.ROUND end
  return ks[1], ks[2], eta
end

--- The excise route: 0 when a FRESH reading is below the line; nil (no route now) without a fresh reading. The time of a
--- mana drain is not known (no record gives it): a reading above the line is a route only while the mind is ravaged.
function R.exciseEta(s)
  if type(s.mana) ~= "number" then return nil, "no fresh mana reading of the target" end
  if s.mana < R.EXCISE_AT then return 0, string.format("mana %.1f%% is below %d", s.mana, R.EXCISE_AT) end
  return nil, string.format("mana %.1f%% is not below %d", s.mana, R.EXCISE_AT)
end

--- The round for the solo mind mode. Returns a plan: { route, weave = "<attack>" or "unweave <kind>", prepare = word
--- or nil (keep what is prepared), psionic = word or nil (only at full transcendence: the free action), why, eta }.
--- s = { has = { aff = true }, uwAt = { kind = epoch }, now, mana (fresh % or nil), trans, bleed, reflects }.
---
--- THE PRESSURE (wave B3, simulated before it was built: .claude/classes/psion.md, "Kill routes (all)"). A server-side
--- curer parks an unweaving at a low priority until it is critical (our own defaults: 25, then 2 at level 3; the victim of
--- the simulator uses them), and eats the higher ones first. So an unweaving of body or mind rises while the eat stays
--- busy with afflictions he values more, or is shut (ANOREXIA). The round therefore: lays body and mind back to back (so
--- they reach 3 close together: he eats a critical one at once), keeps paralysis on (DISRUPTION: the eat is busy, the
--- tree and the stand are shut), and builds the eat block: bleeding (DEATHBLOW, more on a prone target), then
--- EXSANGUINATE for anorexia (2703: "If they're already bleeding significantly"), with COMBUSTION's bloodfire at full
--- transcendence against the salve that would cure the anorexia (2724). Spirit (smoke) is laid only while asthma
--- and anorexia both hold (the kelp is shut, so the asthma that stops the smoke stays).
function R.plan(s)
  local p = { notes = {} }
  local full = (tonumber(s.trans) or 0) >= 100
  local bleed = tonumber(s.bleed) or 0
  -- 1. A kill on the board.
  local crit = 0
  for _, k in ipairs(R.KINDS) do if R.level(s, k) >= R.CRIT then crit = crit + 1 end end
  if crit >= 2 then
    p.route, p.weave, p.eta, p.why = "deconstruct", "deconstruct", 0, "two unweavings are critical: DECONSTRUCT (2705)"
    return p
  end
  local xeta, xwhy = R.exciseEta(s)
  if xeta == 0 then
    p.route, p.eta, p.why = "excise", 0, "EXCISE: " .. xwhy .. " (2725)"
    if full then p.psionic = "excise" else p.paidPsionic = "excise" end
    return p
  end
  local a, b, deta = R.pair(s)
  p.pairA, p.pairB, p.pairEta = a, b, deta
  p.route, p.eta = "deconstruct", deta
  local eatShut = held(s, "anorexia")
  local spiritStays = held(s, "asthma")
  -- 2. Lay the unweavings: body and mind back to back; spirit only when it stays (or as the third while one is critical).
  local lay
  for _, k in ipairs({ "body", "mind" }) do
    if R.level(s, k) == 0 then lay = k break end
  end
  if not lay and spiritStays and R.level(s, "spirit") == 0 then lay = "spirit" end
  if lay then
    p.weave = "unweave " .. lay
    p.why = string.format("deconstruct in about %.0f s (pair %s+%s): lay %s", deta, a, b, lay)
  else
    -- 3. Both laid: keep the eat busy with afflictions of OTHER herbs. A parked unweaving is eaten only when it is
    -- critical; an affliction of its own herb makes him eat that herb sooner, and one eat takes a random affliction of the
    -- herb (kb/CONFLICTS.md #107), so a goldenseal piece (impatience, stupidity, dizziness, epilepsy) can take the
    -- unweaving mind and a ginseng piece (haemophilia, nausea) the body. The simulator found that the first version of
    -- this module (overhand and backhand: goldenseal pieces) killed in 1% of fights, the old order in 69% (MODEL).
    -- Kelp pieces: asthma (deathblow, which also bleeds and lets spirit be laid), clumsiness (sever), weariness
    -- (puncture); weariness first against a class whose FITNESS would take the asthma (R.WEARY_FIRST). EXSANGUINATE's
    -- anorexia is not here: it gives nausea, a ginseng piece, and in the simulator it never fired before the body was
    -- laid (the fork with it and without it gave the same cells).
    local fillers = s.wearyFirst and { { "weariness", "puncture" }, { "clumsiness", "sever" } }
      or { { "clumsiness", "sever" }, { "weariness", "puncture" } }
    -- (A fork with puncture before the deathblow against a FITNESS class took Monk from 88% to 25%, MODEL.)
    if not held(s, "asthma") then
      p.weave = "deathblow"
    else
      for _, row in ipairs(fillers) do
        if not held(s, row[1]) then p.weave = row[2] break end
      end
      p.weave = p.weave or "deathblow"
    end
    p.why = string.format("deconstruct in about %.0f s (pair %s+%s laid): keep the eat busy off their herbs by %s", deta,
      a, b, p.weave)
  end
  -- The preparation: insubstantial under reflections; else the first piece missing of paralysis (bloodroot: the eat busy,
  -- the tree and the stand shut), asthma (kelp; not under a deathblow, which gives it), then the herb pieces only when
  -- their unweaving is not laid: haemophilia (ginseng) and epilepsy (goldenseal).
  if s.reflects then
    p.prepare = "insubstantial"
  else
    local laidMind, laidBody = R.level(s, "mind") > 0, R.level(s, "body") > 0
    for _, row in ipairs({ { "paralysis", "disruption" }, { "asthma", "vapours" },
                           { "haemophilia", "laceration", laidBody }, { "epilepsy", "rattle", laidMind } }) do
      if not row[3] and not held(s, row[1]) and not (row[1] == "asthma" and p.weave == "deathblow") then
        p.prepare = row[2]
        break
      end
    end
    p.prepare = p.prepare or "disruption"
  end

  -- The free psionic at full transcendence: COMBUSTION while anorexia holds and he bleeds enough (bloodfire stops the
  -- salve that cures anorexia); BLAST when it can ravage; MUDDLE; SHATTER.
  if full then
    local n = 0
    for _, x in ipairs({ "impatience", "stupidity", "blackout", "dizziness", "epilepsy", "unweavingmind" }) do
      if held(s, x) then n = n + 1 end
    end
    if eatShut and not held(s, "bloodfire") and bleed >= R.BLEED_ENOUGH then p.psionic = "combustion"
    elseif n >= 3 and not held(s, "mindravaged") then p.psionic = "blast"
    elseif not held(s, "muddled") then p.psionic = "muddle"
    else p.psionic = "shatter" end
  end
  return p
end

--- The live state for R.plan (psion/001 calls it each round).
function R.state()
  local s = { has = {}, now = getEpoch and getEpoch() or os.time(), uwAt = {} }
  local names = { "asthma", "anorexia", "paralysis", "impatience", "stupidity", "dizziness", "epilepsy", "blackout",
    "haemophilia", "nausea", "addiction", "lethargy", "flushings", "scytherus", "darkshade", "prone", "mindravaged",
    "muddled", "bloodfire", "unweavingmind", "unweavingbody", "unweavingspirit", "criticalmind", "criticalbody",
    "criticalspirit" }
  for _, a in ipairs(names) do
    if haveAff and haveAff(a) then s.has[a] = true end
  end
  local stamps = ataxiaTemp and ataxiaTemp.psionUnweaveAt
  local mine = type(stamps) == "table" and type(target) == "string" and stamps[target:lower()]
  if type(mine) == "table" then
    for k, v in pairs(mine) do s.uwAt[k] = v end
  end
  if psionGroup and psionGroup.mana then s.mana = psionGroup.mana() end
  s.trans = ataxiaTemp and tonumber(ataxiaTemp.transcendence) or 0
  s.bleed = tAffs and tonumber(tAffs.bleed) or 0
  s.reflects = psion and psion.targetReflects and psion.targetReflects() or false
  local cls = ataxiaNDB_getClass and type(target) == "string" and ataxiaNDB_getClass(target) or nil
  s.wearyFirst = cls and R.WEARY_FIRST[cls] or false
  return s
end

-- The fork: the shipped psion.buildAttack asks these two in the mind mode (the harness writes the state they read; the
-- harness's psionUnweaveAt holds the true landing times, which the live code would need a stamp in trigger 521 for).
if psion then
  local last
  function psion.selectPrepare()
    last = R.plan(R.state())
    return last.prepare or "disruption"
  end
  function psion.selectWeave()
    local p = last or R.plan(R.state())
    last = nil
    return p.weave or "deathblow"
  end
end
