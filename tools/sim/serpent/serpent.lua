--- serpent.lua -- a SOLO Serpent attacker for the whole-fight engine (tools/sim/fight.lua): one policy per fork.
-- Pure Lua 5.1: no Mudlet calls, no files. tools/sim/serpent/serpent_sim.py loads it after the four engine files and
-- the REAL route module (src_new/.../serpent/004_Serpent_Kill_Routes.lua, serpentRoutes), and wires it with
-- S.wire(victim, attackers, routes).
--
-- THE PORT. Each fork is the round of serpent/002_Serpent_Offense.lua as it ships (v4.7.724), read for the parts a
-- solo fight with no defences uses:
--   strategy   lock mode (serp_ekanelia_offense, `zz`): truelock -> lock_reinforce (voyria impulse once) -> finish;
--              hardlock in the relapse phase -> lock_reinforce; the relapse phase (impatience was delivered) ->
--              relapse_lock; else the lock order (selectVenoms' default: pickVenom, pickVenom(v1)).
--              darkshade mode (`vv`): ginseng_pressure while she eats ginseng and the ginseng stack is under 3, else
--              apply_darkshade when darkshade is missing, then as lock mode.
--   impulses   PRIORITY 3 (the kalmia reaction: clumsiness + weariness, no asthma), PRIORITY 4 (impatience with a
--              third condition, 2.5 s apart), PRIORITY 7 (lock_reinforce: the scytherus burst, the voyria impulse once
--              at truelock; relapse: the monkshood pair, else the stupidity impulse once; normal: the monkshood pair).
--              An impulse needs our equilibrium (fight.lua keeps s.attEq).
--   venoms     pickVenom (curare, the class venom, xentio for a class clumsiness affects, kalmia, vernalius, gecko after
--              asthma, slike behind slikeGateMet), pickVenomRelapse, and the strategies' own picks.
-- LEFT OUT (the same for every fork, so a comparison stands): the hypnosis chain that rides `zz`/`vv` (hypochondria),
-- the adder (fratricide; the prone the EXECUTE needs is the EXECUTE_AFTER delay), shields, rebounding and the sileris
-- coating (the victims start bare and raise none), the focus push (needs fratricide), the bite payload mode.
-- THE TRACKER: the forks read the TRUE board (a perfect tracker, MODEL). serpent_sim.py --blind is not built.
--
-- THE FORKS
--   zz      lock mode as shipped
--   vv      darkshade mode as shipped (darkshade first, indoors too)
--   zzfree  zz + serpentRoutes.secondSlot: OUTDOORS a second venom whose affliction is held carries darkshade
--   kf      zzfree + serpentRoutes.closest: when the darkshade route is the closer one, serpentRoutes.darkshadeLead
--           takes the first venom (a ginseng buffer piece; never in finish, lock_reinforce or relapse_lock)
--   vvin    vv, but not outdoors it is zz (darkshade kills only outdoors)
--   vvkf    THE BUILD (serpent/002 after the wave B2 review): vv outdoors with the truelock first, the ginseng pressure
--           only after a ginseng eat in the last 6 s with no anorexia, and the buffer lead of kf (no secondSlot);
--           not outdoors it is zz
--   zzad    zz + the adaptive class venom (overnight 2026-12-17): serpentRoutes.classVenomDeferred moves the class
--           venom behind the kelp pieces on a STALL (WASTE_ROUNDS DSTABs running whose venom was gone at our next pick)
--           or when the opponent model says his class cure is unused (opts.oppUnused); serpentRoutes.countWaste keeps
--           the count from the DSTABs that left
--   vvad    vvkf + the same (THE BUILD of the overnight job); since 2026-12-17 (the darkshade clock) its darkshade mode
--           runs only where serpentRoutes.darkshadeMode says so (a lightwall: 22 s; not outdoors by day with no wall)
-- THE KILLS: the truelock held opts.executeAfter s (the route module's EXECUTE_AFTER), or darkshade held
-- opts.darkshadeKill s while opts.outdoors or opts.lightwall (a lightwall runs the clock indoors too: ataxia/023).

local S = {}
local V, A, R

function S.wire(victim, attackers, routes)
  V, A, R = victim, attackers, routes
  return S
end

-- serpent/002 VENOM_TO_AFF (the ones the forks send).
local VENOM_TO_AFF = { kalmia = "asthma", vernalius = "weariness", xentio = "clumsiness", curare = "paralysis",
  gecko = "slickness", slike = "anorexia", euphorbia = "nausea", vardrax = "addiction", eurypteria = "recklessness",
  aconite = "stupidity", monkshood = "disloyalty", scytherus = "scytherus", darkshade = "darkshade",
  voyria = "voyria", notechis = "haemophilia" }
-- The affliction of a class venom that blocks one of that class's active cures: the `blockers` of the rows of
-- ataxia/013_Opponent_Data.lua classCures (Salt: stupidity; Accelerate: recklessness; Fitness: weariness; Bloodboil:
-- haemophilia). A class lock venom whose affliction is not here blocks no cure the model knows.
local CLASS_CURE_BLOCKED = { alchemist = { stupidity = true }, depthswalker = { recklessness = true },
  monk = { weariness = true }, magi = { haemophilia = true } }
-- serpent/002 CLASS_LOCK_VENOM (lower-case class).
local CLASS_LOCK_VENOM = { apostate = "voyria", pariah = "voyria", monk = "vernalius", magi = "notechis",
  sylvan = "notechis", infernal = "xentio", paladin = "xentio", runewarden = "xentio", unnamable = "xentio",
  alchemist = "aconite", depthswalker = "eurypteria", druid = "kalmia", sentinel = "kalmia" }
-- ataxia/007 CLUMSINESS_IMMUNE.
local CLUMSY_IMMUNE = { monk = true, tekura = true, sylvan = true, magi = true, blademaster = true }
-- serpent/002 IMPULSE_PRIORITY.
local IMPULSE_PRIORITY = { "confusion", "stupidity", "masochism", "recklessness", "vertigo", "epilepsy", "dementia",
  "deadening", "hallucinations", "paranoia", "loneliness" }
local GINSENG = { "addiction", "darkshade", "haemophilia", "lethargy", "scytherus", "nausea" }
local KELP = { "asthma", "clumsiness", "sensitivity", "weariness", "healthleech", "parasite" }
local TRUELOCK = { "paralysis", "asthma", "slickness", "anorexia", "impatience" }

local FORKS = { zz = true, vv = true, zzfree = true, kf = true, vvin = true, vvkf = true, zzad = true, vvad = true }
S.FORKS = FORKS

local function has(s, a) return s.affs[a] and true or false end

local function count(s, list)
  local n = 0
  for _, a in ipairs(list) do if has(s, a) then n = n + 1 end end
  return n
end

local function truelock(s)
  for _, a in ipairs(TRUELOCK) do if not has(s, a) then return false end end
  return true
end

-- serp_ekanelia_offense's lock flags (the tactical bar is the true board here).
local function locks(s)
  local soft = (count(s, { "anorexia", "asthma", "slickness" }) >= 3)
  local hard = soft and has(s, "impatience")
  return soft, hard, hard and has(s, "paralysis")
end

local function recklessnessAllowed(s)
  return has(s, "anorexia") and has(s, "asthma") and has(s, "slickness")
end

local function venomAllowed(s, v)
  return VENOM_TO_AFF[v] ~= "recklessness" or recklessnessAllowed(s)
end

-- slikeGateMet: anorexia missing, and impatience held, or her focus is down with asthma.
local function slikeGate(s, t)
  if has(s, "anorexia") then return false end
  if has(s, "impatience") then return true end
  return (s.ready.focus or 0) > t and has(s, "asthma")
end

-- PAIR ACROSS HERBS (serpent/002 pickVenom, pickVenomRelapse; the rule is affliction_tracking_core/007 ataxia_herbPairOk,
-- ataxia_pairPick and ataxia_pairSecond, ported here: this file loads no Mudlet script). ctx.pair:
--   0 off (the old pick);
--   1 the first build (commit c4c9736d2: one-way, any piece he eats first soaks, always replaced; for the record);
--   2 STRICT (`srroutes pair strict`, the review of 2026-12-17): two-way, weariness a lock piece on a FITNESS class with
--     asthma + weariness sanctioned there, a soak only for a lock piece or the class venom (slickness only with his smoke
--     shut), the caller's pick kept while allowed, darkshade outdoors, curare on a held paralysis in place of a coin toss;
--   3 the first draft (any other herb first, no soak: kept to show why it was dropped);
--   4 as 2, but on a FITNESS class weariness counts as a lock piece only beside asthma (xentio + vernalius stays a stack);
--   5 THE DEFAULT THAT SHIPS (`srroutes pair on`): as 4, and while paralysis is held a lock piece may go beside a NON-lock
--     piece of its herb (the stack around asthma: kalmia + vernalius, kalmia + xentio), either slot; never in place of
--     paralysis. The PM decides with the maintainer between 2 and 5 (2026-12-17).
-- The herb is the victim model's (model.herb); "he cures a before b" reads ctx.rank (the victim's true priorities for the
-- adaptive forks, a confident model; the rules' own for the others, as ataxia_curedBefore falls back to our priorities).
local PAIR_LOCK = { paralysis = true, asthma = true, slickness = true, impatience = true, anorexia = true }
local TWO = { [2] = true, [4] = true, [5] = true }
local function lockOf(ctx, a)
  return PAIR_LOCK[a] or (ctx.pair == 2 and ctx.fitness and a == "weariness") or false
end
local function pairOk(ctx, a1, a2)
  if not a1 or not a2 or a1 == a2 then return true, "cross" end
  if a2 == "paralysis" then return true, "paralysis" end
  if ctx.fitness and ((a1 == "weariness" and a2 == "asthma") or (TWO[ctx.pair] and a1 == "asthma" and a2 == "weariness")) then
    return true, "fitness"
  end
  local h1, h2 = ctx.herb[a1], ctx.herb[a2]
  if not h1 or not h2 or h1 ~= h2 then return true, "cross" end
  if TWO[ctx.pair] then
    if not lockOf(ctx, a1) and not lockOf(ctx, a2) then return true, "buffer" end
    if ctx.pair == 5 and ctx.paraHeld and not (lockOf(ctx, a1) and lockOf(ctx, a2)) then return true, "buffer" end
    return false
  end
  if not PAIR_LOCK[a2] then return true, "buffer" end
  return false
end
local function before(ctx, a, b)
  local ra, rb = ctx.rank and ctx.rank[a], ctx.rank and ctx.rank[b]
  if ra and rb then return ra < rb end
  return nil
end
-- o: { useful = { aff = true }, smokeShut = bool } (pair 2 only).
local function pairPick(ctx, a1, cands, o)
  o = o or {}
  local fit, soak, buffer, cross
  for _, v in ipairs(cands) do
    local a = VENOM_TO_AFF[v]
    if a and a ~= a1 then
      local ok, kind = pairOk(ctx, a1, a)
      if ctx.pair == 3 then
        if ok and kind ~= "buffer" then return v end
        if ok and not buffer then buffer = v end
      elseif ctx.pair == 1 then
        if kind == "paralysis" or kind == "fitness" then return v end
        if ok and kind == "cross" then
          if ctx.herb[a] and a1 and before(ctx, a, a1) == true then return v end
          cross = cross or v
        elseif ok and kind == "buffer" then
          buffer = buffer or v
        end
      else
        -- pair 2, 4, 5
        if kind == "paralysis" then return v end
        if kind == "fitness" then
          fit = fit or v
        elseif ok and kind == "cross" then
          local adv = lockOf(ctx, a) or (o.useful and o.useful[a])
          local eaten = ctx.herb[a] and (a ~= "slickness" or o.smokeShut)
          if not soak and adv and eaten and a1 and before(ctx, a, a1) == true then soak = v end
          cross = cross or v
        elseif ok and kind == "buffer" then
          buffer = buffer or v
        end
      end
    end
  end
  return fit or soak or buffer or cross
end
-- The second piece (pair 2: ataxia_pairSecond with serpent/002's last resort; pair 1 and 3: the replacement always).
local function pairSecond(ctx, s, exclude, cands, lastResort)
  local a1 = VENOM_TO_AFF[exclude]
  local o
  if TWO[ctx.pair] then
    ctx.paraHeld = has(s, "paralysis")
    local cv = CLASS_LOCK_VENOM[ctx.cls]
    o = { useful = cv and { [VENOM_TO_AFF[cv] or ""] = true } or {}, smokeShut = has(s, "asthma") or exclude == "kalmia" }
    local default
    for _, v in ipairs(cands) do if VENOM_TO_AFF[v] ~= a1 then default = v break end end
    if default and pairOk(ctx, a1, VENOM_TO_AFF[default]) then return default end
    local pick = pairPick(ctx, a1, cands, o)
    if pick then return pick end
    if lastResort and lastResort ~= exclude then return lastResort end
    return default
  end
  return pairPick(ctx, a1, cands)
end

local function pickVenom(s, t, ctx, exclude)
  -- serpent/002 since the fix round: curare first unless serpentRoutes.kelpFirst (ctx.kelpFirst); then it goes after the
  -- kelp pieces.
  if not has(s, "paralysis") and exclude ~= "curare" and not ctx.kelpFirst then return "curare" end
  -- serpent/002 pickVenom since the overnight build: the class venom and the kelp pieces as one ordered list, and the
  -- REAL serpentRoutes.venomOrder (the review fix of 2026-12-17) puts the class venom behind curare when curare yields
  -- to the kelp pieces and a deferred class venom (ctx.deferred, set once a round) at the end of the list.
  local order = {}
  local cv = CLASS_LOCK_VENOM[ctx.cls]
  if cv and venomAllowed(s, cv) then
    local ca = VENOM_TO_AFF[cv]
    if not (ca and not has(s, ca)) then cv = nil end
  else
    cv = nil
  end
  if not CLUMSY_IMMUNE[ctx.cls] then
    if not has(s, "clumsiness") then order[#order + 1] = "xentio" end
  end
  if not has(s, "asthma") then order[#order + 1] = "kalmia" end
  if not has(s, "weariness") then order[#order + 1] = "vernalius" end
  order = R.venomOrder(cv, order, { curareMissing = not has(s, "paralysis"), kelpFirst = ctx.kelpFirst,
    deferred = ctx.deferred and true or false })
  local cands = {}
  for _, v in ipairs(order) do cands[#cands + 1] = v end
  if not has(s, "slickness") and has(s, "asthma") then cands[#cands + 1] = "gecko" end
  if slikeGate(s, t) then cands[#cands + 1] = "slike" end
  if exclude and (ctx.pair or 0) > 0 then
    local pc = {}
    if not has(s, "paralysis") and exclude ~= "curare" then pc[1] = "curare" end
    for _, v in ipairs(cands) do pc[#pc + 1] = v end
    if ctx.pair >= 1 and ctx.pair ~= 3 and ctx.outdoors and not has(s, "darkshade") then pc[#pc + 1] = "darkshade" end
    local pick = pairSecond(ctx, s, exclude, pc, "curare")
    if pick then return pick end
  end
  for _, v in ipairs(cands) do
    if v ~= exclude then return v end
  end
  if exclude ~= "curare" then return "curare" end
  return "vernalius"
end

local function pickVenomRelapse(s, exclude, ctx)
  local cands = {}
  if not has(s, "paralysis") then cands[#cands + 1] = "curare" end
  if not has(s, "asthma") then cands[#cands + 1] = "kalmia" end
  if not has(s, "weariness") then cands[#cands + 1] = "vernalius" end
  if not has(s, "slickness") and has(s, "asthma") then cands[#cands + 1] = "gecko" end
  if not has(s, "anorexia") then cands[#cands + 1] = "slike" end
  if exclude and ctx and (ctx.pair or 0) > 0 then
    local pick = pairSecond(ctx, s, exclude, cands, "curare")
    if pick then return pick end
  end
  for _, v in ipairs(cands) do
    if v ~= exclude then return v end
  end
  if exclude ~= "curare" then return "curare" end
  return "vernalius"
end

local function selectImpulse(s, exclude)
  local noReck = not recklessnessAllowed(s)
  for _, a in ipairs(IMPULSE_PRIORITY) do
    if a ~= exclude and not (noReck and a == "recklessness") and not has(s, a) then return a end
  end
  if exclude ~= "masochism" then return "masochism" end
  return "confusion"
end

-- The venoms of one DSTAB for a strategy (serpent/002 selectVenoms).
local function venoms(s, t, ctx, att, strat)
  if strat == "finish" then
    local v1 = ctx.fitness and not has(s, "weariness") and "vernalius" or "voyria"
    return v1, pickVenom(s, t, ctx, v1)
  elseif strat == "relapse_lock" then
    if has(s, "asthma") and has(s, "weariness") and not has(s, "slickness") and not has(s, "anorexia") then
      return "gecko", "slike"
    end
    local v1 = pickVenomRelapse(s, nil, ctx)
    return v1, pickVenomRelapse(s, v1, ctx)
  elseif strat == "lock_reinforce" then
    if not has(s, "paralysis") then
      local cv = CLASS_LOCK_VENOM[ctx.cls]
      local ca = cv and VENOM_TO_AFF[cv]
      if cv and cv ~= "curare" and not has(s, ca) and venomAllowed(s, cv) then return "curare", cv end
      if not has(s, "voyria") then return "curare", "voyria" end
      return "curare", pickVenom(s, t, ctx, "curare")
    end
    if not has(s, "voyria") then
      return "voyria", (not has(s, "recklessness") and recklessnessAllowed(s)) and "eurypteria" or "curare"
    end
    if not has(s, "addiction") then return "vardrax", not has(s, "nausea") and "euphorbia" or "curare" end
    if not has(s, "nausea") then return "euphorbia", "curare" end
    return "curare", (not has(s, "recklessness") and recklessnessAllowed(s)) and "eurypteria" or "vardrax"
  elseif strat == "apply_darkshade" then
    return "darkshade", (ctx.mode == "darkshade" and not has(s, "paralysis")) and "curare" or pickVenom(s, t, ctx, "darkshade")
  elseif strat == "ginseng_pressure" then
    local order = { "vardrax", "euphorbia", "notechis", "scytherus", "darkshade" }
    local v1 = "curare"
    for _, v in ipairs(order) do if not has(s, VENOM_TO_AFF[v]) then v1 = v break end end
    -- notechis cannot envenom a weapon: the engine has it as a venom, the game refuses it (a model of the code).
    if ctx.mode == "darkshade" and not has(s, "paralysis") and v1 ~= "curare" then return v1, "curare" end
    local v2 = "curare"
    for _, v in ipairs(order) do if v ~= v1 and not has(s, VENOM_TO_AFF[v]) then v2 = v break end end
    return v1, v2
  end
  local v1 = pickVenom(s, t, ctx, nil)
  return v1, pickVenom(s, t, ctx, v1)
end

-- The strategy of a mode (serp_ekanelia_offense).
local function strategy(s, att, ctx)
  local _, hard, tl = locks(s)
  local relapse = att.impatienceDelivered
  -- ctx.b2: the fixes of the wave B2 review in the built forks (kf, vvkf), as serpent/002 ships them: the truelock's
  -- finish before the darkshade mode's own steps (F3), and the ginseng pressure only after a counted ginseng eat in the
  -- last 6 s with no anorexia (serpent.ginsengEatenRecently). ctx.reapply (a sensitivity, F2): darkshade goes back on
  -- after the camus too.
  if ctx.b2 and tl then return att.voyriaSent and "finish" or "lock_reinforce" end
  if ctx.mode == "darkshade" then
    local eaten = att.ginsengCures > 0
    if ctx.b2 then eaten = eaten and (att.now - att.lastGinseng) <= 6 and not has(s, "anorexia") end
    local camus = att.camus and not ctx.reapply
    if eaten and count(s, GINSENG) < 3 and not camus then return "ginseng_pressure" end
    if not has(s, "darkshade") and not camus then return "apply_darkshade" end
  end
  if tl then return att.voyriaSent and "finish" or "lock_reinforce" end
  if hard and relapse then return "lock_reinforce" end
  if relapse then return "relapse_lock" end
  return "lock"
end

local function view(s, att, t, opts)
  local held = {}
  for a in pairs(s.affs) do held[a] = true end
  return { held = held, outdoors = opts.outdoors and true or false, lightwall = opts.lightwall and true or false,
           eatClock = opts.eatClock,
           darkFor = att.darkAt and (t - att.darkAt) or nil, lockedFor = att.lockAt and (t - att.lockAt) or nil }
end

local function affOf(v) return VENOM_TO_AFF[v] end

-- The impulse of the attack ladder, or nil (PRIORITY 3, 4, 7).
local function impulse(s, t, ctx, att, strat)
  if (s.attEq or -math.huge) > t then return nil end
  if has(s, "clumsiness") and has(s, "weariness") and not has(s, "asthma") then
    return selectImpulse(s, nil), "kalmia"
  end
  local third = has(s, "fratricide") or has(s, "hypochondria") or has(s, "scytherus") or has(s, "slickness")
    or (has(s, "anorexia") and (s.ready.focus or 0) > t)
  local relaxed = (strat == "relapse_lock")
  if not has(s, "impatience") and has(s, "asthma") and has(s, "weariness") and (third or relaxed)
     and t - att.lastImp >= 2.5 then
    return "masochism", "monkshood"
  end
  if strat == "lock_reinforce" then
    if has(s, "addiction") and has(s, "nausea") and not has(s, "scytherus") then return selectImpulse(s, nil), "scytherus" end
    if truelock(s) and not att.voyriaSent and has(s, "anorexia") and has(s, "impatience") then
      att.voyriaSent = true
      return not has(s, "vertigo") and "vertigo" or selectImpulse(s, nil), "voyria"
    end
    return nil
  end
  if strat == "relapse_lock" then
    if has(s, "slickness") and has(s, "anorexia") and not has(s, "impatience") and has(s, "asthma") and has(s, "weariness") then
      return "masochism", "monkshood"
    end
    if not att.stupiditySent and not has(s, "stupidity") then
      att.stupiditySent = true
      local v = (not has(s, "paralysis") and "curare") or (not has(s, "weariness") and "vernalius")
        or (not has(s, "asthma") and "kalmia") or (not has(s, "slickness") and "gecko") or "curare"
      return "stupidity", v
    end
    return nil
  end
  -- PRIORITY 7, normal: the monkshood pair when asthma and weariness are up (its one trivial conditional, masochism,
  -- rides as the suggestion).
  if not has(s, "impatience") and has(s, "asthma") and has(s, "weariness") then return "masochism", "monkshood" end
  return nil
end

-- The board's own clock: darkshade outdoors, and the truelock to the EXECUTE.
local function advance(att, s, t, opts)
  -- A darkshade or a truelock that is new now came from our last action (only our actions give pieces here; the
  -- hypochondria chain of the engine is the one exception, and the forks send no hypnosis): it starts at that action.
  if has(s, "darkshade") then
    att.darkAt = att.darkAt or att.lastActAt or t
    if (opts.outdoors or opts.lightwall) and t >= att.darkAt + opts.darkshadeKill and not att.deadAt then
      att.deadAt, att.killBy = att.darkAt + opts.darkshadeKill, "darkshade"
      return
    end
  else
    att.darkAt = nil
  end
  if truelock(s) then
    att.lockAt = att.lockAt or att.lastActAt or t
    att.firstLock = att.firstLock or att.lockAt
    if t >= att.lockAt + opts.executeAfter and not att.deadAt then
      att.deadAt, att.killBy = att.lockAt + opts.executeAfter, "execute"
    end
  else
    att.lockAt = nil
  end
  -- Ginseng cures the code's tracker counts (serpent.trackCure: only with a kelp affliction held).
  if att.prev then
    for _, a in ipairs(GINSENG) do
      if att.prev[a] and not has(s, a) and count(s, KELP) > 0 then
        att.ginsengCures = att.ginsengCures + 1
        att.lastGinseng = t
      end
    end
  end
end

local function nextBoard(att, s, t, opts)
  local best = math.huge
  if (opts.outdoors or opts.lightwall) and att.darkAt then best = math.min(best, att.darkAt + opts.darkshadeKill) end
  if att.lockAt then best = math.min(best, att.lockAt + opts.executeAfter) end
  if best <= t then return math.huge end
  return best
end

-- serpent/002 LEAD_SKIPS: the strategies whose venoms the lead never replaces.
local LEAD_SKIPS = { finish = true, lock_reinforce = true, relapse_lock = true }
local function snapshot(s)
  local out = {}
  for a in pairs(s.affs) do out[a] = true end
  return out
end

--- The script for fight.lua. opts: cls (lower-case victim class), fitness, outdoors, darkshadeKill, executeAfter,
--- dstab and bite (balance clocks, OURS), horizon.
function S.script(fork, opts)
  if not FORKS[fork] then error("serpent.lua: no fork '" .. tostring(fork) .. "'") end
  local ctx = { cls = opts.cls, fitness = opts.fitness,
                mode = (fork == "vv" or ((fork == "vvin" or fork == "vvkf") and opts.outdoors)) and "darkshade" or "lock" }
  -- vvkf is the build: serpent/002 does not send secondSlot (004 keeps it for the status), so the fork does not either.
  local free = (fork == "zzfree" or fork == "kf")
  local killFactor = (fork == "kf" or fork == "vvkf" or fork == "vvad")
  ctx.adapt = (fork == "zzad" or fork == "vvad")
  -- The learned order as a confident model reads it (the victim's TRUE priorities, opts.prio; lower = cured first).
  if ctx.adapt and opts.curareRule and opts.prio then
    R.CURARE_RULE = opts.curareRule
    local P = opts.prio
    local pos = function(a) return P[a] end
    ctx.kelpFirst = R.kelpFirst({ source = "MODEL", conf = 0.8, rank = pos }) and true or false
  end
  if fork == "vvad" then
    ctx.mode = R.darkshadeMode({ held = {}, outdoors = opts.outdoors and true or false,
                                 lightwall = opts.lightwall and true or false }) and "darkshade" or "lock"
  end
  ctx.b2 = killFactor
  -- Pair across herbs (opts.pair: 0 off, 1 on, 2 on with darkshade outdoors); the herbs are set from the model below.
  ctx.pair = tonumber(opts.pair) or 0
  ctx.outdoors = opts.outdoors and true or false
  ctx.reapply = opts.reapplyAfterCamus and true or false
  local function policy(s, t, model, env, st)
    local att = s.attacker
    ctx.herb = ctx.herb or model.herb or {}
    ctx.rank = ctx.rank or ((ctx.adapt and model.prio) or opts.basePrio or model.prio)
    if not att then
      att = { bal = t, lastImp = -math.huge, ginsengCures = 0, lastGinseng = -math.huge, now = t, impatienceDelivered = false, voyriaSent = false,
              stupiditySent = false, camus = false, deadAt = nil, killBy = nil, lockAt = nil, darkAt = nil,
              counts = {}, log = {}, routes = {} }
      s.attacker = att
    end
    att.now = t
    advance(att, s, t, opts)
    att.prev = snapshot(s)
    if att.deadAt then return nil end
    if t >= (opts.horizon or math.huge) then return nil end
    if has(s, "impatience") then att.impatienceDelivered = true end
    if t < att.bal then
      local nxt = math.min(att.bal, nextBoard(att, s, t, opts))
      return { kind = "wait", seconds = math.max(A.MIN_WAIT, nxt - t), text = "wait" }
    end
    -- The adaptive class venom: the waste count from the last DSTAB that left, then the deferral (once a round).
    ctx.deferred = nil
    if ctx.adapt then
      att.wasted = R.countWaste(att.wasted, att.lastSent, function(a) return has(s, a) end, affOf)
      att.lastSent = nil
      local cv = CLASS_LOCK_VENOM[ctx.cls]
      -- A victim that never uses its class cure (opts.oppUnused). The model only defers a venom whose affliction blocks
      -- one of his class cures (live: ataxiaOpponentData.classCures `blockers`, ataxia/013 rows Salt, Accelerate,
      -- Fitness, Bloodboil; review 2026-12-17: this stub said "unused" for every venom, Apostate's voyria included).
      local opp = opts.oppUnused and { source = "MODEL", conf = 0.8,
        unusedBlock = function(aff)
          local b = CLASS_CURE_BLOCKED[ctx.cls]
          if b and b[aff] then return true, "his class cure" end
          return nil
        end } or nil
      local def, _, untilT = R.classVenomDeferred(cv, { now = t, wasted = att.wasted, deferUntil = att.deferUntil, opp = opp }, affOf)
      if untilT then
        att.deferUntil = untilT
        att.wasted[cv] = 0
      end
      if def then
        ctx.deferred = cv
        att.counts.deferred = (att.counts.deferred or 0) + 1
      end
    end
    local strat = strategy(s, att, ctx)
    local text, cost
    local route = "lock"
    local sug, iv = impulse(s, t, ctx, att, strat)
    local v1, v2
    if killFactor then
      local r = R.closest(view(s, att, t, opts))
      route = r
      if r == "darkshade" then
        -- The lead is a buffer piece (serpentRoutes.darkshadeLead: nil with darkshade off or under anorexia), only in the
        -- lock-building strategies and when no impulse goes (serpent.applyRouteLead; review F1).
        local lead = R.darkshadeLead(view(s, att, t, opts))
        if lead and not sug and not LEAD_SKIPS[strat] then
          v1 = lead
          v2 = pickVenom(s, t, ctx, v1)
          sug = nil
        end
      end
    end
    att.routes[route] = (att.routes[route] or 0) + 1
    if sug then
      text = "impulse " .. sug .. " " .. iv
      cost = V.clock(opts.bite, env, st.attacker)
      if iv == "monkshood" then att.lastImp = t end
      if iv == "scytherus" then att.camus = true end
    else
      if not v1 then v1, v2 = venoms(s, t, ctx, att, strat) end
      if free then v2 = R.secondSlot(view(s, att, t, opts), v1, v2, affOf) end
      text = "dstab " .. v1 .. " " .. v2
      cost = V.clock(opts.dstab, env, st.attacker)
      att.lastSent = { v1, v2 }
    end
    local act, why = A.parse(text, model)
    if not act then error("serpent.lua: " .. tostring(why)) end
    att.counts[act.kind] = (att.counts[act.kind] or 0) + 1
    att.bal = t + cost
    att.lastActAt = t
    act.nextAt = math.min(att.bal, nextBoard(att, s, t, opts))
    if #att.log < 400 then att.log[#att.log + 1] = string.format("%6.2f %-9s %-16s %s", t, route, strat, text) end
    return act
  end
  return { policy = policy }
end

return S
