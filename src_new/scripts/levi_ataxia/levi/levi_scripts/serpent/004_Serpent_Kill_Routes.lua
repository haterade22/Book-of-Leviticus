--[[mudlet
type: script
name: Serpent Kill Routes
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    SERPENT KILL ROUTES (wave B2, 2026-12-17; R7 of docs/plans/all-classes-adaptive.md)

    The maintainer, 2026-12-17: every class builds ALL its routes to a guaranteed kill, and each moment the decision
    model picks the route whose kill condition is closest ("the kill factor"). A Serpent has two solo routes that end
    in a certain kill (.claude/classes/serpent.md, "Kill routes (all)"):
      lock       the truelock, then EXECUTE on a prone target (the adder trips it): serpent/002's lock chain
      darkshade  darkshade to its kill, the darkshade clock (ataxia/023: 22 s with a lightwall, 60 s by day; locks.md)

    This file is PURE: every function reads a view table and returns a value; it sends nothing and writes no state.
    tools/sim/serpent/serpent_sim.py loads THIS file, so the simulator measures the code that ships. serpent/002 calls
    it each round (serpentRoutes.liveView, closest, secondSlot, darkshadeLead).

    view = { held = { aff = true }, outdoors = true | false | nil (nil: the room is not read), lightwall = bool,
             darkFor = seconds darkshade has been held (nil: not held), lockedFor = seconds of truelock (nil: none),
             eatClock = his median seconds between eats (the opponent model; nil: not known) }

    The distances are MODEL seconds, not a forecast: a missing venom piece is half a DSTAB (two venoms a DSTAB), the
    impatience is one IMPULSE round (its monkshood reaction needs weariness too), and the lock kills EXECUTE_AFTER s
    after the truelock. The simulation decided what the route choice may change (serpent.md, "The simulation"):
      1. Where darkshade kills within DARK_MODE_MAX s (darkshadeMode: a lightwall, 22 s) the round runs the darkshade mode,
         in `zz` too: darkshade first (apply_darkshade puts it back when cured), the truelock's finish before it. While
         the darkshade route is the closer one, darkshadeLead gives the DSTAB's first venom a ginseng buffer piece.
      2. Anywhere else the lock (by day with no wall 60 s; indoors with no wall none): `vv` builds it as `zz` does.
      3. secondSlot (darkshade in a second venom that gives nothing) was measured and gave no gain: it is kept for the
         status line only and changes no send.
]]--

serpentRoutes = serpentRoutes or {}
local R = serpentRoutes

-- Our DSTAB: 1.634 s of balance, OURS (kb/sim/rules.json attack.cost.own.dstab, the 2026-11-07 spar; BASE 2.80).
R.ROUND = 1.63
-- The seconds one missing lock round costs in the lock distance. R.ROUND counts our rounds only; the victim cures a
-- piece as we give it, so a lock takes longer than its rounds. The simulation measured this weight's effect on the
-- route choice (serpent.md, "The simulation"); it is a MODEL weight, not a clock.
R.LOCK_ROUND = 3.0
-- From the truelock to the EXECUTE: the adder trips the target, then the whip (serpent/002 PRIORITY 2). MODEL: no log
-- of ours has an EXECUTE; the group simulator's truelock_kill is the same 6 s (tools/sim/group/params.json).
R.EXECUTE_AFTER = 6.0
-- The darkshade mode runs only where darkshade kills within this many seconds (R.darkshadeMode, the end of this file:
-- the simulation of 2026-12-17 that chose it; the kill time is the darkshade clock's, ataxia/023). MODEL CHOICE.
R.DARK_MODE_MAX = 30
-- The ginseng buffer a dirk can carry, in order (addiction, nausea): one ginseng eat takes ONE held ginseng affliction
-- at random (kb/CONFLICTS.md #107), so each piece lowers the chance an eat takes darkshade. Notechis cannot envenom a
-- weapon (kb/raw/abadmin/venom_notechis_1299.txt); scytherus is the bomb's key, not a buffer we lead with.
R.BUFFER = { { aff = "addiction", venom = "vardrax" }, { aff = "nausea", venom = "euphorbia" } }

local VENOM_PIECES = { "paralysis", "asthma", "slickness", "anorexia" }
local TRUELOCK = { "paralysis", "asthma", "slickness", "anorexia", "impatience" }

local function held(view, aff)
  return view and view.held and view.held[aff] and true or false
end

-- The darkshade kill in the view's room (view nil: the room now): the Serpent setting first when one is set
-- (serpent.config.darkshadeKill, `srroutes darkshade <s>`; nil unless you typed one), else the darkshade clock (ataxia/023: 22 s
-- with a lightwall, 60 s by day, nil indoors with no wall). R.darkClock (the end of this file) also says why. The
-- simulator loads ataxia/023 and this file without serpent/002.
function R.darkKill(view)
  return (R.darkClock(view))
end



function R.truelock(view)
  for _, a in ipairs(TRUELOCK) do
    if not held(view, a) then return false end
  end
  return true
end

-- HIS EAT CLOCK (overnight 2026-12-17). The simulator's lock is a race of his eats against our DSTABs: with his cure
-- clocks x0.9 the indoor kill share fell from 85% to 22%, x0.8 to 2% (MODEL, tools/sim/serpent/serpent_sim.py --set
-- speed=F). So against a target whose eat clock (ataxiaOpponent.clock(name, "eat"), view.eatClock) is shorter than our
-- DSTAB (R.ROUND) each missing lock round counts FAST_CURER times. Outdoors that makes the darkshade route the closer one
-- sooner (its buffer lead). nil clock (below 3 samples): LOCK_ROUND, as before. The simulation chose the bar: our DSTAB
-- was equal or better than 1.45 s or 1.30 s (serpent.md, "The adaptive round").
R.FAST_CURER = 3.0
R.FAST_BELOW = nil   -- the eat clock under which the factor applies; nil: R.ROUND (a simulator knob, fast_below)
function R.lockRound(view)
  local ec = view and tonumber(view.eatClock)
  if ec and ec > 0 and ec < (R.FAST_BELOW or R.ROUND) then return R.LOCK_ROUND * R.FAST_CURER end
  return R.LOCK_ROUND
end

--- Seconds to the lock route's kill (MODEL).
function R.lockDistance(view)
  if R.truelock(view) then return math.max(0, R.EXECUTE_AFTER - (view.lockedFor or 0)) end
  local n = 0
  for _, a in ipairs(VENOM_PIECES) do
    if not held(view, a) then n = n + 1 end
  end
  local imp = not held(view, "impatience")
  if imp and not held(view, "weariness") then n = n + 1 end
  local rounds = math.ceil(n / 2) + (imp and 1 or 0)
  return rounds * R.lockRound(view) + R.EXECUTE_AFTER
end

--- Seconds to the darkshade route's kill, or nil and why (indoors with no lightwall, the room not read; ataxia/023).
function R.darkDistance(view)
  if view.lightwall ~= true and view.outdoors == nil then return nil, "the room is not read" end
  if view.lightwall ~= true and view.outdoors ~= true then return nil, "indoors" end
  local kill, why = R.darkClock(view) if not kill then return nil, why end
  if held(view, "darkshade") then return math.max(0, kill - (view.darkFor or 0)) end
  return R.ROUND + kill
end

--- The closest route: its name, the lock and darkshade distances, and a short line for the status and the decision log.
function R.closest(view)
  local lock = R.lockDistance(view)
  local dark, why = R.darkDistance(view)
  local route = "lock"
  if dark and dark < lock then route = "darkshade" end
  local line = string.format("closest %s (lock %.1f s, darkshade %s)", route, lock,
    dark and string.format("%.1f s", dark) or ("-: " .. tostring(why)))
  if R.lockRound(view) ~= R.LOCK_ROUND then
    line = line .. string.format("; his eat clock %.2f s is under our DSTAB %.2f s (opponent model): a lock round counts x%g",
      view.eatClock, R.ROUND, R.FAST_CURER)
  end
  return route, lock, dark, line
end

--- The DSTAB's second venom outdoors: darkshade in place of a venom whose affliction is already held (a slot that gives
--- nothing). affOf(venom) names a venom's affliction. Returns the venom, and the reason when it changed it.
function R.secondSlot(view, v1, v2, affOf)
  if not R.darkshadeMode(view) or held(view, "darkshade") then return v2 end
  if v1 == "darkshade" or v2 == "darkshade" then return v2 end
  local aff = affOf and affOf(v2)
  if aff and held(view, aff) then
    return "darkshade", "outdoors: the second venom (" .. tostring(v2) .. ") gives " .. aff .. ", already held; darkshade instead"
  end
  return v2
end

--- The first venom while the darkshade route is the closer one: the first missing ginseng buffer piece, else nil (the
--- lock order decides). Returns the venom and why. It is nil when darkshade is not held (the darkshade mode's own
--- strategy, apply_darkshade, puts it back; with darkshade off this route is never the closer one: ROUND + 22 s+ against
--- a lock distance of at most 4 * LOCK_ROUND + EXECUTE_AFTER = 18 s), and nil under anorexia: she cannot eat, so a
--- buffer against a ginseng eat protects nothing (the review of wave B2, F1 and F2).
function R.darkshadeLead(view)
  if not held(view, "darkshade") or held(view, "anorexia") then return nil end
  for _, b in ipairs(R.BUFFER) do
    if not held(view, b.aff) then
      return b.venom, "the darkshade route is closer: " .. b.aff .. " buffers it against a ginseng eat"
    end
  end
  return nil
end

-- THE ADAPTIVE CLASS VENOM (overnight build 2026-12-17; .claude/classes/serpent.md, "The adaptive round").
-- pickVenom (serpent/002) sends, once paralysis is held, the target class's lock venom (CLASS_LOCK_VENOM) before the
-- kelp pieces, every round it is missing. The simulator found the stall this makes: against an Alchemist the round sent
-- `dstab curare aconite` 22 times in a row (seed 2), each cured before our next round, and the kelp stack never began
-- (MODEL). Curare stays first (the maintainer, 2026-11-08: "we usually use curare because it is usually HIGHER on the
-- curing priority list"); only the class venom moves behind the kelp pieces, and only while one of these holds:
--   MODEL   the opponent model says he never used the class cure this venom blocks (ataxiaOpponent.habit
--           "unused:<Cure>" = 1: 30 s of chances, no use), so the blocker blocks nothing he uses;
--   STALL   we gave the venom in WASTE_ROUNDS DSTABs running and each time its affliction was gone at our next pick;
--           then it waits DEFER_SECONDS (a time limit, so it always comes back).
-- Both are MODEL CHOICES, measured in the simulator (serpent.md, "The adaptive round"), not tuned on a log.
R.WASTE_ROUNDS = 3
R.DEFER_SECONDS = 10

--- Is the class venom deferred this round? cv: the class venom; a = { now, wasted = { venom = n }, deferUntil (time or
--- nil), opp = { source = "MODEL" | "DEFAULT", conf, unusedBlock = function(aff) -> true, cureName } }, affOf(venom).
--- Returns deferred (bool), the reason, and a new deferUntil when a stall starts one (the caller keeps it).
function R.classVenomDeferred(cv, a, affOf)
  if not cv or type(a) ~= "table" then return false end
  local aff = affOf and affOf(cv) or cv
  local opp = a.opp
  if opp and opp.source == "MODEL" and type(opp.unusedBlock) == "function" then
    local unused, cure = opp.unusedBlock(aff)
    if unused then
      return true, string.format("source MODEL conf %.2f: he never used %s in 30 s of chances, so %s (%s) blocks nothing he uses: behind the kelp pieces",
        tonumber(opp.conf) or 0, tostring(cure or "his class cure"), cv, aff)
    end
  end
  local now = tonumber(a.now) or 0
  if a.deferUntil and now < a.deferUntil then
    return true, string.format("stall: %s (%s) was cured before our next round %d times running; it waits %.0f s more",
      cv, aff, R.WASTE_ROUNDS, a.deferUntil - now)
  end
  local n = a.wasted and a.wasted[cv] or 0
  if n >= R.WASTE_ROUNDS then
    return true, string.format("stall: %s (%s) was cured before our next round %d times running; it waits %.0f s",
      cv, aff, n, R.DEFER_SECONDS), now + R.DEFER_SECONDS
  end
  return false
end

-- CURARE FIRST OR NOT (the maintainer, 2026-12-17, "Yes for all classes": curare may leave the first slot when the
-- opponent model is confident about his order). Curare first stays the rule (his 2026-11-08 word) unless the model is
-- confident (source MODEL) and his learned order says otherwise. R.CURARE_RULE names the reading the simulator chose:
--   "last-first"  the piece he cures LAST goes first: kelp first when he cures paralysis before asthma;
--   "literal"     the question's own words: kelp first when he cures asthma (kelp) before paralysis (bloodroot).
R.CURARE_RULE = "last-first"

--- Kelp before curare this round? opp = { source, conf, rank = function(aff) -> position (1 = cured first) }.
--- Returns true and the reason, or false.
function R.kelpFirst(opp)
  if type(opp) ~= "table" or opp.source ~= "MODEL" or type(opp.rank) ~= "function" then return false end
  local rp, ra = tonumber(opp.rank("paralysis")), tonumber(opp.rank("asthma"))
  if not (rp and ra) or rp == ra then return false end
  local paraFirst = rp < ra
  local kelp
  if R.CURARE_RULE == "literal" then kelp = not paraFirst else kelp = paraFirst end
  if not kelp then return false end
  return true, string.format("source MODEL conf %.2f: he cures %s before %s -> kelp first", tonumber(opp.conf) or 0,
    paraFirst and "paralysis" or "asthma", paraFirst and "asthma" or "paralysis")
end

--- The venom order of a pick (the review of 2026-12-17, HIGH 5 and M1). cv: the class venom or nil (already known to be
--- allowed and missing); pieces: the kelp pieces in their order; o = { curareMissing = paralysis not held, kelpFirst =
--- the model says kelp before curare, deferred = this round's class venom is deferred }.
--- Normal: class venom, pieces. Kelp first with no paralysis: pieces, curare, THEN the class venom (the maintainer: curare
--- may yield to the kelp pieces, not to the class venom). Deferred: only the class SLOT goes to the end; a piece that is
--- the same venom (Druid and Sentinel: kalmia) stays where it is. A new list.
function R.venomOrder(cv, pieces, o)
  o = o or {}
  local out = {}
  local kelpLed = o.kelpFirst and o.curareMissing
  local front = cv and not o.deferred and not kelpLed
  if front then out[#out + 1] = cv end
  for _, v in ipairs(pieces or {}) do out[#out + 1] = v end
  if kelpLed then out[#out + 1] = "curare" end
  if cv and not front then out[#out + 1] = cv end
  return out
end

--- The waste count after a pick: for each venom of the LAST DSTAB that left (sent = { v1, v2 }): 0 when its affliction is
--- held now; +1 when it LANDED after that DSTAB left (landedFn(aff): the tracker's landing stamp) and is gone now (cured);
--- unchanged when it never landed (a shield, rebounding, a parry, a miss, a DSTAB still in the queue: no evidence either
--- way; the fix review of 2026-12-17, M1). landedFn nil: every venom landed (the simulator's forks raise no defence).
--- A venom not in that DSTAB keeps its count. Returns the new table (the caller keeps it).
function R.countWaste(wasted, sent, heldFn, affOf, landedFn)
  local out = {}
  for k, v in pairs(wasted or {}) do out[k] = v end
  for _, v in ipairs(sent or {}) do
    local aff = affOf and affOf(v) or v
    if aff then
      if heldFn(aff) then
        out[v] = 0
      elseif landedFn == nil or landedFn(aff) then
        out[v] = (out[v] or 0) + 1
      end
    end
  end
  return out
end

-- THE LIVE VIEW (Mudlet). A piece is held at the lock's own bar, V3 0.70 (serpent/002 haveAff_tactical); darkshade's
-- time from affTimers.darkshade (the gain line's stamp); outdoors from GMCP Room.Info.details (no "indoors" = outdoors;
-- an unread room is nil, so no darkshade route), as the group engine reads it (ataxia/012 outdoors()).
local function liveHeld(aff)
  if haveAffV3 then return haveAffV3(aff, 0.70) and true or false end
  if haveAff then return haveAff(aff) and true or false end
  return (tAffs and tAffs[aff]) and true or false
end

local function liveOutdoors()
  local det = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.details
  if type(det) ~= "table" then return nil end
  for _, d in ipairs(det) do
    if d == "indoors" then return false end
  end
  return true
end
R.liveOutdoors = liveOutdoors

-- His eat clock from the opponent model (ataxia/014 ataxiaOpponent.clock: the median seconds between his eats while he
-- had something to eat for; nil below 3 samples).
local function liveEatClock()
  if not (ataxiaOpponent and ataxiaOpponent.clock) or type(target) ~= "string" or target == "" then return nil end
  local ok, c = pcall(ataxiaOpponent.clock, target, "eat")
  if ok then return tonumber(c) end
  return nil
end

function R.liveView(nowT)
  local h = {}
  for _, a in ipairs({ "paralysis", "asthma", "slickness", "anorexia", "impatience", "weariness", "darkshade",
                       "addiction", "nausea" }) do
    h[a] = liveHeld(a)
  end
  local t = nowT or (getEpoch and getEpoch()) or 0
  local darkFor
  if h.darkshade and affTimers and tonumber(affTimers.darkshade) then darkFor = math.max(0, t - affTimers.darkshade) end
  -- No truelock clock is kept live: a truelock reads the whole EXECUTE_AFTER, so a darkshade nearer than that wins.
  -- The lightwall: the room flag ataxia.lightwall (update_stuff/003, misc_alerts/005), for the darkshade clock.
  return { held = h, outdoors = liveOutdoors(), lightwall = (type(ataxia) == "table" and ataxia.lightwall == true) or false,
           darkFor = darkFor, eatClock = liveEatClock() }
end

-- THE DARKSHADE CLOCK (2026-12-17; ataxia/023, kb/afflictions/locks.md, the Darkshade row). The kill here, and why: the
-- Serpent setting first (`srroutes darkshade <s>`), else the darkshade clock of the view's room (view nil: the room
-- now). nil seconds indoors with no lightwall, or with no clock loaded.
function R.darkClock(view)
  local cfg = serpent and serpent.config and tonumber(serpent.config.darkshadeKill)
  if cfg and cfg > 0 then return cfg, "srroutes darkshade " .. cfg end
  if not ataxia_darkshadeClock then return nil, "the darkshade clock is not loaded" end
  local cond
  if view then cond = { lightwall = view.lightwall == true, outdoors = view.outdoors } end
  local kill, _, _, why = ataxia_darkshadeClock(cond)
  return kill, why
end

--- Does the round run the darkshade mode here (darkshade first)? true where the darkshade kill is at most DARK_MODE_MAX
--- s (a lightwall in the room: 22 s, indoors too), false and why anywhere else (outdoors by day with no wall: 60 s, the
--- lock is the closer kill; indoors with no wall; the room not read). The simulation that chose DARK_MODE_MAX (MODEL,
--- UNCHECKED; serpent_sim.py --fork zzad --fork vvad --where out --set darkshade_kill=S, 200 seeds, mean kill share in
--- 60 s, the darkshade mode against the lock): 22 s 97% / 95%, 30 s 96 / 95, 35 s 95 / 95, 40 s 94 / 95, 60 s 90 / 95.
function R.darkshadeMode(view)
  if view.lightwall ~= true and view.outdoors ~= true then
    return false, (view.outdoors == nil) and "the room is not read" or "indoors: no darkshade kill"
  end
  local kill, why = R.darkClock(view)
  if not kill then return false, why end
  if kill > R.DARK_MODE_MAX then
    return false, string.format("darkshade kills after %g s here (%s): the lock is the closer kill", kill, why)
  end
  return true, string.format("darkshade kills after %g s here (%s)", kill, why)
end

-- WHEN IS A HINDERING AFFLICTION STUCK? (the maintainer, 2026-12-18: "we are wasting time hypnotising and suggesting ... in
-- the beginning of the fight when we have nothing stuck on him"; "IF we dont have something that hinders and not paralysis
-- (as they will be cured high priority), like clumsiness, then we are behind forever in the fight".) His model of sticking:
-- "It takes three balances to stick something. Curare/Kalmia, He cures both. Curare/Kalmia, He cures paralysis and trees or
-- another thing. Curare/Kalmia, He cures paralysis - Asthma stuck as tree is down and herb balance is down and stays down for
-- longer than our next balance." serpent/002 starts the hypnosis chain of zz and vv only once this says yes.
--
-- An affliction of R.HINDER that our tracker holds (at the lock's 0.70) is STUCK when one of these holds:
--   EATS   it was held through R.STUCK_EATS of his eats: twice he had the herb balance and spent it on something else;
--   TREE   it was held through one eat, and now his herb balance AND his tree are both down: nothing of his can take it
--          before our round lands, and that round's curare takes his next eat (his round three);
--   HOLD   it was held R.STUCK_HOLD s (two of our rounds): his herb balance came back at least twice and he did not take
--          it, or he could not eat (anorexia shuts eating, so the two rules above can never count).
-- Paralysis is never in the list: he cures it first. MODEL CHOICES, tested against our filed fights (.claude/classes/
-- serpent.md, "Hypnosis waits for a stuck hindrance").
R.HINDER = { "clumsiness", "asthma", "slickness", "anorexia", "impatience", "weariness" }
R.STUCK_EATS = 2
R.STUCK_HOLD = 2 * R.ROUND

--- Is a hindering affliction stuck? v = { now, affs = the candidates in order (nil: R.HINDER), since = { aff = the time
--- our tracker holds it since; nil = not held }, eats = { the times of his eats }, herbLeft = s his herb balance is still
--- down, treeLeft = s his tree is still down }. Returns the affliction and the reason, or nil and why none is.
function R.hinderStuck(v)
  local now, notes = tonumber(v.now) or 0, {}
  for _, aff in ipairs(v.affs or R.HINDER) do
    local since = v.since and tonumber(v.since[aff])
    if since and aff ~= "paralysis" then
      local n = 0
      for _, t in ipairs(v.eats or {}) do
        t = tonumber(t)
        if t and t > since and t <= now then n = n + 1 end
      end
      local herb, tree = tonumber(v.herbLeft) or 0, tonumber(v.treeLeft) or 0
      if n >= R.STUCK_EATS then
        return aff, string.format("%s stuck: held through %d of his eats", aff, n)
      end
      if n >= 1 and herb > 0 and tree > 0 then
        return aff, string.format("%s stuck: held through his eat, his herb balance down %.1f s more and his tree %.1f s",
          aff, herb, tree)
      end
      if now - since >= R.STUCK_HOLD then
        return aff, string.format("%s stuck: held %.1f s through %d of his eats", aff, now - since, n)
      end
      notes[#notes + 1] = string.format("%s held %.1f s through %d of his eats", aff, now - since, n)
    end
  end
  if #notes == 0 then return nil, "nothing that hinders is held (paralysis does not count: he cures it first)" end
  return nil, table.concat(notes, "; ") .. string.format(" (stuck needs %d eats, or 1 with his herb and tree down, or %.1f s)",
    R.STUCK_EATS, R.STUCK_HOLD)
end
