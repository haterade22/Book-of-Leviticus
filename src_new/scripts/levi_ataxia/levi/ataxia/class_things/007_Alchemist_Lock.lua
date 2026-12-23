--[[mudlet
type: script
name: Alchemist Lock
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

-- THE ALCHEMIST LOCK ROUND (wave B3 of docs/plans/all-classes-adaptive.md, 2026-12-17). PURE: no Mudlet call, no state.
-- `sr` and `zz` (class_things/006 alchemistGroup.dispatch) build the round here once a press from the target's V3 state
-- and our humour counts; the group simulator (tools/sim/group/group_sim.py, the Alchemist seat) loads this same file, so
-- the simulation measures what ships. The class page: .claude/classes/alchemist.md, "Kill routes (all)".
--
-- THE FACTS (ABADMIN, kb/raw/abadmin/; SOURCE unless a line says otherwise):
--   WRACK (28): one affliction from one humour's pool, 2.00 s of balance. An UNTEMPERED humour is wracked "at a balance
--     penalty" (size not in the record; classlead #272 may remove it). Pools: choleric nausea, sensitivity, slickness;
--     melancholic stupidity, anorexia, impatience; phlegmatic clumsiness, weariness, asthma; sanguine haemophilia,
--     recklessness, paralysis.
--   TRUEWRACK (38): "Wrack two humours simultaneously", 2.80 s of balance. Paralysis only once sanguine is tempered twice.
--     The two afflictions come from TWO humours: the record's words, our own wrack line (trigger 445: "wracking his
--     melancholic and phlegmatic humours"), and every pair of the guide's routes (.claude/classes/alchemist.md) cross
--     humours. CORROBORATED; what the game does with a same-humour pair is live check 421.
--   INUNDATE (40): drains one tempered humour, 1.70 s of HUMOUR balance (not balance). Phlegmatic afflicts lethargy,
--     anorexia, slickness and weariness, "more ... at 2, 4, 6, and 8 tempers"; Sublimation: lethargy, anorexia, slickness
--     "at 2, 6, and 8 tempers, respectively". Which affliction comes at which step for Formulation is read from the
--     Sublimation sentence's form (lethargy 2, anorexia 4, slickness 6, weariness 8): live check 422.
--   TEMPER (24): +1 a humour (max 8), 1.70 s of humour balance. Ginger or antimony takes tempers off.
--   REAVE (43): "If at least one of your target's humours is tempered ... instant death"; about 10 s with one tempered
--     humour, 2 s less for each more, at least 4 s; 12.00 s of humour balance; "you can perform no other actions".
--     (The wiki says two humours: the record wins.)
--
-- THE ROUND (the maintainer's R1, 2026-12-17: truelock first, damage second; R7: the closest kill each moment):
--   1. REAVE when the target is truelocked (G.lockLevel), anorexia holds (no ginger) and a humour is tempered: the kill
--      condition is met. Alone in the round, nothing after it.
--   2. Otherwise the LOCK: the engine's picks (ataxiaGroupLock.choose with this spec) give the wrack, two afflictions from
--      two humours; the humour action builds what the wrack needs (sanguine to two for paralysis) or inundates phlegmatic
--      when that gives a missing piece at once.
--   3. With no piece left to give, or the truelock unreachable (no giver known for a piece), the class's damage round
--      (006: choleric inundate, then AURIFY). AURIFY itself goes first whenever its reading allows (006).

alchemistLock = alchemistLock or {}
local L = alchemistLock

L.HUMOURS = { "sanguine", "choleric", "melancholic", "phlegmatic" }
-- The pools of WRACK (28).
L.POOL = {
  choleric = { "nausea", "sensitivity", "slickness" },
  melancholic = { "stupidity", "anorexia", "impatience" },
  phlegmatic = { "clumsiness", "weariness", "asthma" },
  sanguine = { "haemophilia", "recklessness", "paralysis" },
}
L.HUMOUR_OF = {}
for h, affs in pairs(L.POOL) do
  for _, a in ipairs(affs) do L.HUMOUR_OF[a] = h end
end

L.TRUEWRACK = 2.8   -- BASE (38)
L.WRACK = 2.0       -- BASE (28)
L.SANGUINE_FOR_PARALYSIS = 2   -- (38)
L.MAX_TEMPERS = 8   -- (24)
L.REAVE_BASE, L.REAVE_STEP, L.REAVE_MIN = 10, 2, 4   -- (43)

-- The settings (a session table, as 006's config: a start of Mudlet puts the defaults back).
L.config = L.config or {}
local DEFAULTS = {
  -- INUNDATE phlegmatic in a lock round at this many tempers or more, when it gives a missing piece. 99 = never.
  -- The simulation's choice (MODEL, UNCHECKED; .claude/classes/alchemist.md, "Kill routes (all)", the B3 table): at 8 the
  -- solo truelock share went from 0% (never) to 58%, at 6 26%, at 2 or 4 16%; every group cell was the same at each value.
  phlegmaticAt = 8,
  -- REAVE as the finisher of a truelock (the kill condition: truelocked, anorexia, a humour tempered).
  reave = true,
}
for k, v in pairs(DEFAULTS) do
  if L.config[k] == nil then L.config[k] = v end
end

local function n(t, h) return tonumber(t and t[h]) or 0 end

--- What INUNDATE phlegmatic gives at `count` tempers (40). Sublimation: lethargy 2, anorexia 6, slickness 8.
function L.phlegmaticGives(count, sublimation)
  local steps = sublimation and { { 2, "lethargy" }, { 6, "anorexia" }, { 8, "slickness" } }
    or { { 2, "lethargy" }, { 4, "anorexia" }, { 6, "slickness" }, { 8, "weariness" } }
  local out = {}
  for _, s in ipairs(steps) do
    if count >= s[1] then out[#out + 1] = s[2] end
  end
  return out
end

--- How long REAVE takes with these tempers (43), or nil with no humour tempered.
function L.reaveSeconds(tempers)
  local k = 0
  for _, h in ipairs(L.HUMOURS) do
    if n(tempers, h) > 0 then k = k + 1 end
  end
  if k == 0 then return nil end
  return math.max(L.REAVE_MIN, L.REAVE_BASE - L.REAVE_STEP * (k - 1)), k
end

--- The engine spec (012): every truelock piece and every blocker a wrack gives, one wrack each. Paralysis waits for two
--- sanguine tempers. `onDamage` names what the class does when the engine says damage.
function L.spec(tempers)
  local pieces = {}
  local san = n(tempers, "sanguine")
  local function wrack(aff)
    local e = { cmd = aff, clock = "bal", cost = L.TRUEWRACK, humour = L.HUMOUR_OF[aff],
                src = "BASE: TRUEWRACK 2.80 s (ABADMIN 38), two humours a cast" }
    if aff == "paralysis" then
      e.needs = function()
        if san >= L.SANGUINE_FOR_PARALYSIS then return true end
        return false, "paralysis needs " .. L.SANGUINE_FOR_PARALYSIS .. " sanguine tempers (" .. san .. ")"
      end
    end
    return e
  end
  for _, aff in ipairs({ "impatience", "paralysis", "asthma", "slickness", "anorexia",
                         "weariness", "stupidity", "recklessness", "haemophilia" }) do
    pieces[aff] = wrack(aff)
  end
  return {
    class = "Alchemist", slots = 2, pieces = pieces,
    -- Darkshade's ginseng buffer pieces we wrack. No darkshade: no Alchemist record gives it, and no class throws a
    -- handaxe yet (live check 297), so the engine offers no darkshade route (G.routes needs the key).
    universal = { haemophilia = wrack("haemophilia"), nausea = wrack("nausea") },
    handaxe = false,
    onDamage = "its damage round (choleric inundate, then AURIFY)",
  }
end

-- A view's affliction is held at the engine's bar.
local function held(view, aff)
  local G = ataxiaGroupLock
  local bar = (G and G.HELD) or 0.7
  return ((view.held or {})[aff] or 0) >= bar
end

--- The humour action of a LOCK round: { cmd word, humour, why, covers = the missing pieces an inundate gives }.
--- opts = { sublimation, target }. Pure.
function L.humourAction(view, tempers, opts)
  opts = opts or {}
  local cfg = L.config
  local blocker = view.blocker
  -- 1. INUNDATE phlegmatic when it gives a missing truelock piece or the missing blocker now.
  local ph = n(tempers, "phlegmatic")
  if ph >= (cfg.phlegmaticAt or 99) then
    local covers = {}
    for _, a in ipairs(L.phlegmaticGives(ph, opts.sublimation)) do
      local G = ataxiaGroupLock
      local isPiece = G and G.IS_PIECE and G.IS_PIECE[a]
      if (isPiece or a == blocker) and not held(view, a) then covers[#covers + 1] = a end
    end
    if #covers > 0 then
      return { verb = "inundate", humour = "phlegmatic", covers = covers,
               why = "INUNDATE phlegmatic at " .. ph .. ": gives " .. table.concat(covers, ", ") }
    end
  end
  -- 2. Sanguine to two while paralysis is missing: TRUEWRACK paralysis needs it (38).
  local san = n(tempers, "sanguine")
  if not held(view, "paralysis") and san < L.SANGUINE_FOR_PARALYSIS then
    return { verb = "temper", humour = "sanguine", covers = {},
             why = "temper sanguine (" .. san .. " of " .. L.SANGUINE_FOR_PARALYSIS .. " for paralysis)" }
  end
  -- 3. Phlegmatic toward its inundate (and asthma's and weariness's humour), then sanguine (a tempered humour more makes
  --    REAVE 2 s shorter), then melancholic (impatience and anorexia), up to eight each.
  for _, h in ipairs({ "phlegmatic", "sanguine", "melancholic", "choleric" }) do
    if n(tempers, h) < L.MAX_TEMPERS then
      return { verb = "temper", humour = h, covers = {}, why = "temper " .. h .. " (" .. n(tempers, h) .. ")" }
    end
  end
  return nil
end

--- The two afflictions of the wrack from the engine's picks: the first pick, then the first later pick of ANOTHER humour.
--- Returns { a, b } (b may be nil), and the note of a pick skipped for its humour.
function L.wrackPair(picks)
  local first, second, note
  for _, p in ipairs(picks or {}) do
    local h = L.HUMOUR_OF[p.aff]
    if h then
      if not first then
        first = p
      elseif L.HUMOUR_OF[first.aff] ~= h then
        second = p
        break
      elseif not note then
        note = p.aff .. " waits: the same humour (" .. h .. ") as " .. first.aff .. ", and TRUEWRACK takes two humours"
      end
    end
  end
  return first, second, note
end

--- The command of a wrack: TRUEWRACK with two, WRACK with one.
function L.wrackCommand(t, a, b)
  if a and b then return "truewrack " .. t .. " " .. a .. " " .. b end
  if a then return "wrack " .. t .. " " .. a end
  return nil
end

--- THE ROUND (pure). view: the engine's view (G.view, or the simulator's); tempers: our counts on the target;
--- opts = { sublimation, shield, target, humourReady (false: our humour balance is not back) }. Returns r:
---   r.route  "reave" | "lock" | "damage"
---   r.reave  (route reave) { seconds, humours }
---   r.humour the humour action (route lock), r.wrack { a, b }, r.charges (every piece the round gives: charged on its run
---            line), r.plan (the engine's plan), r.why, r.notes
function L.round(view, tempers, opts)
  opts = opts or {}
  local G = ataxiaGroupLock
  local r = { notes = {} }
  local spec = L.spec(tempers)
  r.spec = spec
  local level = (G and G.lockLevel) and G.lockLevel(view) or "none"
  r.level = level
  -- 1. REAVE: the kill condition is met. It spends 12 s of HUMOUR balance (43), so it goes only when the humour balance
  --    line came after our last TEMPER or INUNDATE (opts.humourReady; 006 alchemistGroup.humourReady). Until then the
  --    round sends no humour action (r.reaveWait), or a temper each round would keep REAVE out for ever (the review, M2).
  if L.config.reave and level == "truelock" then
    local secs, k = L.reaveSeconds(tempers)
    if opts.shield then
      r.notes[#r.notes + 1] = "reave waits: the target is shielded"
    elseif not secs then
      r.notes[#r.notes + 1] = "reave needs a tempered humour"
    elseif not held(view, "anorexia") then
      r.notes[#r.notes + 1] = "reave needs anorexia (the target could eat ginger)"
    elseif opts.humourReady == false then
      r.reaveWait = true
      r.notes[#r.notes + 1] = "reave waits for our humour balance (no humour action this round)"
    else
      r.route = "reave"
      r.reave = { seconds = secs, humours = k }
      r.why = string.format("REAVE: truelocked, anorexia held, %d humour(s) tempered: about %d s", k, secs)
      return r
    end
  end
  if not (G and G.choose) then
    r.route = "damage"
    r.why = "no group lock engine loaded"
    return r
  end
  -- 2. The humour action first: an inundate's pieces leave the wrack (view.exclude). None into a SHIELD: classlead #497's
  --    own workaround is copper and the wrack only (the PM's ruling on the review, M3, until live check 424 proves the
  --    order); none while REAVE waits for humour balance.
  local hum = nil
  if not opts.shield and not r.reaveWait then hum = L.humourAction(view, tempers, opts) end
  view.exclude = view.exclude or {}
  for _, a in ipairs(hum and hum.covers or {}) do view.exclude[a] = true end
  local plan = G.choose(spec, view)
  r.plan = plan
  r.humour = hum
  if plan.prefer == "damage" and not (hum and #hum.covers > 0) then
    r.route = "damage"
    r.why = "damage: " .. tostring(plan.preferWhy)
    return r
  end
  local first, second, note = L.wrackPair(plan.picks)
  if note then r.notes[#r.notes + 1] = note end
  r.route = "lock"
  r.wrack = { first and first.aff or nil, second and second.aff or nil }
  r.charges = {}
  for _, a in ipairs(hum and hum.covers or {}) do r.charges[#r.charges + 1] = a end
  -- The inundate's own pieces, apart: a refused INUNDATE charges none of them (006 groupRan; the review, L3).
  if hum and hum.verb == "inundate" and #hum.covers > 0 then r.inundate = { humour = hum.humour, covers = hum.covers } end
  if first then r.charges[#r.charges + 1] = first.aff end
  if second then r.charges[#r.charges + 1] = second.aff end
  local wr = (first and second) and (first.aff .. " + " .. second.aff) or (first and first.aff) or "no wrack piece"
  r.why = "LOCK (" .. level .. "): " .. (hum and hum.why or "no humour action") .. ", " .. wr
  if #r.charges == 0 then
    r.route = "damage"
    r.why = "damage: no piece this round can give"
  end
  return r
end
