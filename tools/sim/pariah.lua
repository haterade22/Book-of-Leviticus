--- pariah.lua -- a Pariah attacker for the whole-fight engine (tools/sim/fight.lua): one policy per kill route (fork)
-- and the adaptive picker that switches between them. Pure Lua 5.1: no Mudlet calls, no files, no globals.
-- tools/pariah_sim.py loads it after the four engine files and wires it with P.wire(victim).
--
-- Each constant below has its row in tools/sim/sources.json (gate sim-sources): its kb source, or the reason it is a
-- model choice. The forks and the decision model are written out in .claude/classes/pariah.md ("Kill routes"); the game
-- facts with their grades are in kb/combat/pariah.md.
--
-- THE MOMENT. A logged Pariah acts once per trace: first a swarm or blood command ("snaps his fingers"), then the trace,
-- in one prompt (kb/combat/pariah.md, "One moment"). The trace needs balance and equilibrium and spends balance
-- (kb/raw/abadmin/memorium_*_28xx.txt). A trace that EXPOSES the blood's owner makes the next higher-sorcery command
-- cost no equilibrium (kb/raw/abadmin/memorium_expose_2858.txt). So the policy wakes when balance is back: an
-- equilibrium command first (free when exposed), then the trace. Without exposure that command spends equilibrium, and
-- the trace waits for it, because a trace needs equilibrium.
--
-- WHICH TRACE EXPOSES (phase 1b, 2026-12-16; kb/combat/pariah.md, "Exposure"). On sand (ACCURSED ETERNITY) a chain
-- exposes from its first trace, elsewhere from its second ("at one instead of two traces while in sandy locations",
-- old_classleads_2024.txt:141). SCORPION never exposes (old_changes_2024.txt:91). opts.exposeRule "chain" (the default,
-- what Reyl's off-sand log shows: every trace from the second link on) or "alternate" (every second trace off sand).

local P = {}
local V

-- The time from one trace to the next of the same Pariah: the logged Pariahs Reyl and Talo, 79 gaps under the chain
-- timeout (ANOTHER PLAYER: their artefacts are not known; kb/combat/pariah.md, "Clocks").
P.TRACE_GAP = { median = 1.732, p10 = 1.541, p90 = 2.782, min = 0.69, max = 5.76, sd = 0.35 }
-- The base equilibrium of a swarm command (STING, BURROW, LATENCY, VIRULENCE, SCOURGE: AB 3.00 s) and of ACCELERATE
-- (AB 2.50 s). Ours is the base times our factor (the Aldar Diadem, x0.85 on every equilibrium cost).
P.SWARM_EQ = 3.0
P.ACCEL_EQ = 2.5
P.EQ_FACTOR = 0.85
-- An epitaph chain breaks after this long without a trace (classlead #124: "increased from five seconds to six").
P.CHAIN_TIMEOUT = 6.0
-- SCORPION needs an epitaph of at least four (AB): three links before it.
P.SCORPION_LINKS = 3
-- Voyria kills this long after it lands, with an ACCELERATE in its first moments (two logged kills: 9.8 s and 10.0 s
-- from the voyria line to the last prompt; a lower bound).
P.VOYRIA_TTK = 10.0
-- MAINTAINER'S WORD (2026-12-17): "Once they accelerate twice it turns into an incurable voyria." After this many
-- ACCELERATEs on a voyria target no cure takes voyria (immunity, tree, passives, SHRUGGING); death follows at the logged
-- pace (P.VOYRIA_TTK). The record says only "advance to a very late stage" (AB 2873); changes 52 #28 (2021): ACCELERATE
-- can no longer reset voyria's progress. opts.incurable (default on in tools/pariah_sim.py) switches the rule.
P.VOYRIA_INCURABLE_ACCELS = 2
-- DARKSHADE (the maintainer's ginseng route, 2026-12-17). The game's record: "Stay outside too long and you will surely
-- die" (kb/raw/live/affliction_show/darkshade.txt), so only outdoors (opts.outdoors, default off). How long: the
-- darkshade clock (src_new/.../ataxia/023_Darkshade_Clock.lua, kb/afflictions/locks.md): about 60 s outdoors by day
-- with no lightwall (ANOTHER PLAYER, three arena players, 2026-12-17; it was the maintainer's "I think 26 seconds",
-- which they place with a lightwall, 22 s). A Pariah raises no lightwall, so the daylight figure; opts.darkshadeKill
-- moves it (knob dark=22: a Serpent ally's wall).
P.DARKSHADE_KILL = 60.0
-- LATENCY: three of the five plagues and a burrowed swarm; no immunity for 13 s (AB 2891).
P.LATENCY_PLAGUES = 3
P.LATENCY_BLOCK = 13.0
-- VIRULENCE waits "some delay" (AB 2883 gives none). Our trigger's 10 s: a MODEL CHOICE.
P.VIRULENCE_DELAY = 10.0
-- SCOURGE: thinned blood, haemophilia, pyramides and 200 bleeding (AB 2894).
P.SCOURGE_BLEED = 200
-- BEAR's bleeding: 50 on a victim with no haemophilia; on a haemophiliac the bleeding read 205, 215 and 262 at once.
P.BEAR_BLEED = 50
P.BEAR_HAEMO_BLEED = 205
-- How fast a victim's bleeding falls while he can clot: 205 to 125 in about 20 s (one logged victim, Claes).
P.BLEED_CLOT = 4.0
-- From voyria landing to the victim's SIP IMMUNITY when nothing blocks it: 0.57 and 0.29 s (Claes, two readings).
P.SIP_REACT = 0.43
-- ACCURSED ETERNITY lays sand: 2.50 s of equilibrium (AB 2914), blocked by a shield. How long sand lasts is not in the
-- record: opts.sandDuration (a MODEL CHOICE; the default is the whole fight).
P.ETERNITY_EQ = 2.5
-- Sensitivity only (opts.damage): the poison damage of a sting or burrow (Claes's logs: 463 to 774, 43 hits), the
-- victim's health (Claes: 5775) and healing (a health sip of about 600 every 4.47 s of sip balance).
P.STING_DAMAGE_MIN = 463
P.STING_DAMAGE_MAX = 774
P.VICTIM_HP = 5775
P.HEAL_SIP = 600
P.HEAL_BAL = 4.47
-- Sensitivity only (opts.leaveP): a victim who is not paralysed leaves with chance leaveP at each of our moments; our
-- ENSORCELL makes half the tries fail (AB 2876 "a chance to fail"; the half is a MODEL CHOICE), and the chase costs
-- LEAVE_CHASE seconds (a MODEL CHOICE): the chain breaks and the sand stays behind.
P.ENSORCELL_HOLD = 0.5
P.LEAVE_CHASE = 4.0

P.PLAGUES = { "pyramides", "flushings", "rebbies", "sandfever", "mycalium" }
-- What a groupmate gives in the opts.mates sensitivity: the truelock pieces (kb/sim label rule) and weariness.
P.MATE_AFFS = { "asthma", "slickness", "anorexia", "impatience", "paralysis", "weariness" }

-- Which logograph may follow which: our code's table (007_Pariah_things.lua:127-151), which the classlead of 2025
-- (#142) and the three logged fights agree with. SCORPION follows any link once the chain is long enough; SERPENT
-- after SCORPION gives voyria (four of four in the logs).
P.GRAPH = {
  serpent = { "nest", "scales", "skein" },
  bear = { "jackal", "scarab" },
  sun = { "serpent" },
  nest = { "bear", "skein" },
  scales = { "bear" },
  skein = { "scarab", "sun" },
  scarab = { "jackal" },
  jackal = { "serpent" },
  scorpion = { "serpent" },
}

-- What each logograph gives (AB records 2861-2872).
P.GIVES = {
  serpent = { "paralysis" }, bear = { "haemophilia" }, jackal = { "asthma" }, scales = { "clumsiness" },
  nest = { "weariness" }, skein = { "impatience" }, scarab = { "addiction" }, sun = { "epilepsy" },
  scorpion = { "scytherus" },
}

-- VIRULENCE: each pair of plagues present gives its affliction (AB 2883; "these conditionals do stack").
P.VIRULENCE = {
  { pair = { "pyramides", "flushings" }, gives = "healthleech" },
  { pair = { "pyramides", "rebbies" }, gives = "slickness" },
  { pair = { "flushings", "rebbies" }, gives = "darkshade" },
  { pair = { "flushings", "sandfever" }, gives = "anorexia" },
}

function P.wire(victim)
  V = victim
  return P
end

-- ---------------------------------------------------------------------------------------------
-- Board helpers
-- ---------------------------------------------------------------------------------------------

local function has(s, aff) return s.affs[aff] and true or false end

local function plagueCount(s)
  local n = 0
  for i = 1, #P.PLAGUES do
    if s.affs[P.PLAGUES[i]] then n = n + 1 end
  end
  return n
end

local function chainAlive(att, t)
  return att.last ~= nil and t - att.lastAt <= P.CHAIN_TIMEOUT
end

local function canFollow(att, t, logo)
  -- SCORPION ends an epitaph (AB 2872): never after itself (phase 1b: a fork that wanted thinned blood traced it again
  -- and again, each with no exposure).
  if logo == "scorpion" then
    return chainAlive(att, t) and att.links >= P.SCORPION_LINKS and att.last ~= "scorpion"
  end
  if not chainAlive(att, t) then return logo ~= "scorpion" end
  local nxt = P.GRAPH[att.last] or {}
  for i = 1, #nxt do
    if nxt[i] == logo then return true end
  end
  return false
end

--- The first step toward the first wanted logograph that the chain can reach in two links, else the first step of the
--- default loop (bear, jackal, serpent, scales: the loop the logged Pariahs ran, kb/combat/pariah.md). Returns a
--- logograph.
local LOOP = { bear = "jackal", jackal = "serpent", serpent = "scales", scales = "bear", nest = "bear", skein = "sun",
               sun = "serpent", scarab = "jackal", scorpion = "serpent" }
function P.route(att, t, want)
  for i = 1, #want do
    local w = want[i]
    if canFollow(att, t, w) then return w end
    if chainAlive(att, t) and w ~= "scorpion" then
      local nxt = P.GRAPH[att.last] or {}
      for k = 1, #nxt do
        for _, two in ipairs(P.GRAPH[nxt[k]] or {}) do
          if two == w then return nxt[k] end
        end
      end
    end
  end
  if chainAlive(att, t) then return LOOP[att.last] or "bear" end
  return "bear"
end

-- ---------------------------------------------------------------------------------------------
-- The actions: each changes the board and returns the afflictions that landed
-- ---------------------------------------------------------------------------------------------

local function land(s, aff, landed)
  if not s.affs[aff] then
    s.affs[aff] = true
    landed[#landed + 1] = aff
  end
end

local function note(att, t, what)
  att.log[#att.log + 1] = string.format("%.2f %s", t, what)
  att.counts[what] = (att.counts[what] or 0) + 1
end

--- A trace. A shield blocks every logograph but FISSURE, which takes the shield down (AB 2863, kb/classes/shield.md).
local function trace(att, s, t, logo, landed, env, st)
  att.bal = t + V.clock(P.TRACE_GAP, env, st.attacker)
  if logo == "fissure" then
    s.defs.shield = false
    note(att, t, "trace fissure")
    return
  end
  if s.defs.shield then
    note(att, t, "trace " .. logo .. " (shield)")
    return
  end
  local alive = chainAlive(att, t)
  local afterScorpion = alive and att.last == "scorpion"
  if logo == "bear" then
    local haemo = has(s, "haemophilia")
    att.bleed = haemo and math.max(att.bleed + P.BEAR_BLEED, P.BEAR_HAEMO_BLEED) or (att.bleed + P.BEAR_BLEED)
    att.bleedAt = t
  end
  for _, aff in ipairs(P.GIVES[logo] or {}) do land(s, aff, landed) end
  if logo == "serpent" and afterScorpion and not has(s, "voyria") then
    land(s, "voyria", landed)
    att.voyriaAt = t
    att.accelerated = false
    att.accels, att.incurable = 0, false
    att.sipAt = t + P.SIP_REACT
  end
  att.links = alive and (att.links + 1) or 1
  att.last, att.lastAt = logo, t
  att.traces = (att.traces or 0) + 1  -- the stall detector counts traces that landed (live: pariah.stampTrace)
  -- Which trace exposes: see the head of this file. An exposure not yet used stays until the next command uses it.
  local exposes
  if logo == "scorpion" then
    exposes = false
  elseif att.opts.exposeRule == "alternate" then
    exposes = att.sand or (att.links % 2 == 0)
  else
    exposes = att.sand or att.links >= 2
  end
  if exposes then att.exposed = true end
  note(att, t, "trace " .. logo .. (exposes and "" or " (no exposure)"))
end

--- The cost of an equilibrium command: nothing when the victim is exposed (the exposure goes), else base x our factor.
local function spendEq(att, t, base)
  if att.exposed then
    att.exposed = false
    return
  end
  att.eq = t + base * P.EQ_FACTOR
end

-- The victim's health, when opts.damage is on: a sting or a burrow hurts, the victim heals between our moments.
local function hurt(att, t, st)
  if not att.opts.damage then return end
  att.hp = att.hp - (P.STING_DAMAGE_MIN + st.attacker() * (P.STING_DAMAGE_MAX - P.STING_DAMAGE_MIN))
  if att.hp <= 0 and not att.deadAt then att.deadAt, att.killBy = t, "damage" end
end

local function sting(att, s, t, plague, landed, st)
  spendEq(att, t, P.SWARM_EQ)
  land(s, plague, landed)
  hurt(att, t, st)
  note(att, t, "sting " .. plague)
end

local function burrow(att, s, t, st)
  spendEq(att, t, P.SWARM_EQ)
  att.burrowed = true
  hurt(att, t, st)
  note(att, t, "burrow")
end

local function eternity(att, s, t)
  spendEq(att, t, P.ETERNITY_EQ)
  att.sand = true
  att.sandUntil = t + (att.opts.sandDuration or math.huge)
  note(att, t, "eternity")
end

local function latency(att, s, t)
  spendEq(att, t, P.SWARM_EQ)
  att.latencyUntil = t + P.LATENCY_BLOCK
  -- Whether LATENCY keeps voyria from a passive or tree cure is UNVERIFIED (kb/CONFLICTS.md #110): opts.latencyHides.
  if att.opts.latencyHides then s.hidden = { voyria = true } end
  note(att, t, "latency")
end

-- VIRULENCE costs 3.00 s of equilibrium (AB 2883) and rides no exposure ("a standalone cast", old_classleads_2021.txt:714);
-- that it also spends balance is UNVERIFIED, so the model spends equilibrium only. A trace needs equilibrium, so none goes
-- with it.
local function virulence(att, s, t, landed)
  att.eq = t + P.SWARM_EQ * P.EQ_FACTOR
  att.virulenceAt = t + P.VIRULENCE_DELAY
  for _, r in ipairs(P.VIRULENCE) do
    if has(s, r.pair[1]) and has(s, r.pair[2]) then
      if r.gives == "darkshade" and not has(s, "darkshade") then att.darkAt = t end
      land(s, r.gives, landed)
    end
  end
  if has(s, "mycalium") and has(s, "sandfever") then
    if not has(s, "dizziness") then land(s, "dizziness", landed)
    elseif not has(s, "stupidity") then land(s, "stupidity", landed)
    else land(s, "blackout", landed) end
    if has(s, "rebbies") then land(s, "peace", landed) end
  end
  note(att, t, "virulence")
end

local function accelerate(att, s, t)
  spendEq(att, t, P.ACCEL_EQ)
  if s.defs.shield then
    note(att, t, "accelerate (shield)")
    return
  end
  if has(s, "voyria") then
    att.accelerated = true
    att.accels = (att.accels or 0) + 1
    -- The maintainer's rule (P.VOYRIA_INCURABLE_ACCELS): from the second ACCELERATE no cure takes voyria.
    if att.opts.incurable and att.accels >= P.VOYRIA_INCURABLE_ACCELS and not att.incurable then
      att.incurable = true
      s.hidden = s.hidden or {}
      s.hidden.voyria = true
      note(att, t, "accelerate (voyria incurable)")
      return
    end
  end
  note(att, t, "accelerate")
end

-- ---------------------------------------------------------------------------------------------
-- Conditions the forks read
-- ---------------------------------------------------------------------------------------------

local function latencyOn(att, t) return t < att.latencyUntil end

-- SCOURGE's last piece is thinned blood: haemophilia, pyramides and 200 bleeding stand, no shield.
function P.scourgeLast(att, s)
  return not has(s, "scytherus") and has(s, "haemophilia") and has(s, "pyramides") and att.bleed >= P.SCOURGE_BLEED
    and not s.defs.shield
end

function P.scourgeReady(att, s)
  return has(s, "scytherus") and has(s, "haemophilia") and has(s, "pyramides") and att.bleed >= P.SCOURGE_BLEED
    and not s.defs.shield
end

-- LATENCY's own conditions (AB 2891): a burrowed swarm and three plagues, and not running (it "no longer can refresh
-- itself", classlead 2024). A shield does not stop it, but it stops the SERPENT that must follow, so the policy waits.
function P.latencyBase(att, s, t)
  return att.burrowed and plagueCount(s) >= P.LATENCY_PLAGUES and not latencyOn(att, t) and not s.defs.shield
end

-- LATENCY now, by ctx.latencyOrder:
--   "scorpion"  the logged order: LATENCY, then SCORPION in the same moment, then SERPENT (voyria) one trace later, so
--               voyria has 13 s less one trace (2.0 and 2.4 s in the logs) to kill in its 10 s.
--   "serpent"   ours: SCORPION first, then LATENCY in the moment of the SERPENT, so voyria lands as LATENCY starts and
--               has the full 13 s. A MODEL CHOICE that no log shows; the sim compares the two.
--   "none"      no LATENCY at all (pariah/001 against a passive-cure class since v4.7.717).
function P.latencyReady(att, s, t, ctx)
  if (ctx and ctx.latencyOrder) == "none" then return false end
  if not P.latencyBase(att, s, t) or not chainAlive(att, t) then return false end
  if (ctx and ctx.latencyOrder) == "scorpion" then
    return att.links >= P.SCORPION_LINKS and att.last ~= "scorpion"
  end
  return att.last == "scorpion"
end

-- The voyria finisher's traces: SCORPION when LATENCY will follow, SERPENT after it.
local function voyriaWant(att, s, t, ctx, w)
  local order = ctx.latencyOrder
  if order == "none" then return false end
  if order == "scorpion" then
    if latencyOn(att, t) and att.last == "scorpion" and chainAlive(att, t) then w[#w + 1] = "serpent"; return true end
    if latencyOn(att, t) and not has(s, "voyria") then w[#w + 1] = "scorpion"; w[#w + 1] = "serpent"; return true end
    return false
  end
  if latencyOn(att, t) and has(s, "voyria") then return false end
  if att.last == "scorpion" and chainAlive(att, t) and latencyOn(att, t) then w[#w + 1] = "serpent"; return true end
  if P.latencyBase(att, s, t) and att.links >= P.SCORPION_LINKS and att.last ~= "scorpion" then
    w[#w + 1] = "scorpion"
    return true
  end
  return false
end

--- The plague to sting: of the missing ones, the one the victim cures LAST by his cure order (ctx.prio: the victim
--- model's priorities; live, the opponent model's learned order), so three can stand together. Pyramides comes first
--- while paralysis is up: bloodroot cures it only after paralysis (AB 2880). `first` puts one plague first.
--- ctx.herbAware (ADAPT, phase 4): a plague is cured as soon as the SOONEST held affliction of its herb, because the
--- herb is eaten at that one's rank and each eat takes one of the herb's afflictions at random (kb/CONFLICTS.md #107).
--- A victim who eats ginseng first (haemophilia, thinned blood) strips flushings with it: sting another plague.
local function herbKey(s, ctx, p, key)
  local herb = ctx.herb and ctx.herb[p]
  if not herb then return key end
  local prio = ctx.prio or {}
  for a in pairs(s.affs) do
    if a ~= p and ctx.herb[a] == herb and (prio[a] or 99) < key then key = prio[a] or 99 end
  end
  return key
end
local function missingPlague(s, ctx, first)
  local prio = ctx.prio or {}
  local best, bestKey
  for i = 1, #P.PLAGUES do
    local p = P.PLAGUES[i]
    if not s.affs[p] and p ~= ctx.notPlague then
      local key = prio[p] or 99
      if ctx.herbAware then key = herbKey(s, ctx, p, key) end
      if p == "pyramides" and s.affs.paralysis then key = key + 100 end
      if p == first then key = key + 1000 end
      if not best or key > bestKey or (key == bestKey and p < best) then best, bestKey = p, key end
    end
  end
  return best
end

local function virulencePair(att, s, t)
  if t < att.virulenceAt then return false end
  for _, r in ipairs(P.VIRULENCE) do
    if has(s, r.pair[1]) and has(s, r.pair[2]) and not has(s, r.gives) then return true end
  end
  return false
end

-- ---------------------------------------------------------------------------------------------
-- The forks. Each has eq(att, s, t, ctx) -> a command name and its argument, or nil, and want(att, s, t, ctx) -> the
-- logographs it wants, best first. ctx: { fitness = the victim has FITNESS, finishing = the fork has switched }.
-- ---------------------------------------------------------------------------------------------

local F = {}

-- VOYRIA: plagues, a burrowed swarm, LATENCY, then SCORPION, SERPENT (voyria) and ACCELERATE (the two logged kills).
F.voyria = {
  eq = function(att, s, t, ctx)
    if has(s, "voyria") then return "accelerate" end  -- every moment while voyria is up, as logged (5 of 5 moments, Vr and WKu)
    if P.latencyReady(att, s, t, ctx) then return "latency" end
    if not att.burrowed then return "burrow" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    local w = {}
    if voyriaWant(att, s, t, ctx, w) then return w end
    if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
    if ctx.fitness and not has(s, "weariness") then w[#w + 1] = "nest" end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    if not has(s, "paralysis") then w[#w + 1] = "serpent" end
    return w
  end,
}

-- SCOURGE: haemophilia and 200 bleeding from BEAR, thinned blood from SCORPION, pyramides from a sting, then SCOURGE
-- (the logged kill of 2026-11-01). The ginseng stack (flushings, addiction) shields haemophilia and thinned blood from
-- a ginseng that cures one of its herb's afflictions at random.
F.scourge = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    local p = missingPlague(s, ctx, "pyramides")
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    local w = {}
    -- Thinned blood last: the victim eats it early (our order puts it at 3), so SCORPION goes when the other three
    -- pieces stand, and SCOURGE follows at the next moment (phase 1b; the logged kill had it the same way, 4c:2867-3004).
    if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
    if has(s, "haemophilia") and att.bleed < P.SCOURGE_BLEED then w[#w + 1] = "bear" end
    if not has(s, "haemophilia") then w[#w + 1] = "bear" end
    if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
    if not has(s, "addiction") then w[#w + 1] = "scarab" end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    return w
  end,
}

-- LOCK: asthma (JACKAL), slickness and anorexia (VIRULENCE of pyramides+rebbies and flushings+sandfever), impatience
-- (SKEIN) or sandfever, paralysis (SERPENT), and the class's blocker where a logograph gives it (weariness: NEST). Once
-- the engine's TRUE label is on, it finishes as the decision model (F.adapt) does.
F.lock = {
  eq = function(att, s, t, ctx)
    if s.tru then return F.adapt.eq(att, s, t, ctx) end
    if virulencePair(att, s, t) and (not has(s, "slickness") or not has(s, "anorexia")) then return "virulence" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    if not att.burrowed then return "burrow" end
    return nil
  end,
  want = function(att, s, t, ctx)
    if s.tru then return F.adapt.want(att, s, t, ctx) end
    local w = {}
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    if ctx.fitness and not has(s, "weariness") then w[#w + 1] = "nest" end
    if not has(s, "impatience") and not has(s, "sandfever") then w[#w + 1] = "skein" end
    if not has(s, "paralysis") then w[#w + 1] = "serpent" end
    return w
  end,
}

-- The phase 1b decision model (SCOURGE-led; --fork adapt1b). Its traces are also the traces of phase 3's F.adapt (below).
-- One ladder from the first moment, so that both kills stay one or two moments away and the board picks the fork:
--   SCOURGE when its four conditions hold; ACCELERATE while voyria is up; LATENCY when ready; pyramides; BURROW; then
--   sting the plague the victim cures last. Traces: SCORPION as SCOURGE's last piece; BEAR to 200 bleeding on a
--   haemophiliac with pyramides; the voyria finisher's SCORPION and SERPENT; BEAR for haemophilia; SERPENT over
--   pyramides; NEST against FITNESS; JACKAL.
F.adaptFinish = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if has(s, "voyria") then return "accelerate" end  -- every moment while voyria is up, as logged (5 of 5 moments, Vr and WKu)
    if P.latencyReady(att, s, t, ctx) then return "latency" end
    if not has(s, "pyramides") then return "sting", "pyramides" end
    if not att.burrowed then return "burrow" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    local w = {}
    if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
    if has(s, "haemophilia") and has(s, "pyramides") and att.bleed < P.SCOURGE_BLEED then w[#w + 1] = "bear" end
    if voyriaWant(att, s, t, ctx, w) then return w end
    if not has(s, "haemophilia") then w[#w + 1] = "bear" end
    if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
    if ctx.fitness and not has(s, "weariness") then w[#w + 1] = "nest" end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    if not has(s, "paralysis") then w[#w + 1] = "serpent" end
    return w
  end,
}

-- The phase 1 decision model, voyria-led, kept for comparison (pariah_sim.py --fork adaptv).
F.adaptv = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if has(s, "voyria") then return "accelerate" end  -- every moment while voyria is up, as logged (5 of 5 moments, Vr and WKu)
    if P.latencyReady(att, s, t, ctx) then return "latency" end
    if not att.burrowed then return "burrow" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    local w = {}
    if has(s, "haemophilia") and has(s, "pyramides") and has(s, "scytherus") and att.bleed < P.SCOURGE_BLEED then
      w[#w + 1] = "bear"
    end
    if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") and not P.latencyBase(att, s, t) then
      w[#w + 1] = "scorpion"
    end
    if voyriaWant(att, s, t, ctx, w) then return w end
    if has(s, "scytherus") and has(s, "pyramides") and not has(s, "haemophilia") then w[#w + 1] = "bear" end
    if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
    if ctx.fitness and not has(s, "weariness") then w[#w + 1] = "nest" end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    if not has(s, "paralysis") then w[#w + 1] = "serpent" end
    return w
  end,
}

-- The phase 1b decision model (SCOURGE-led: pyramides first, SCOURGE's traces first), kept as --fork adapt1b.
F.adapt1b = F.adaptFinish

-- ADAPT, phase 3 (2026-12-17): the voyria-led builders of ADAPTV (BURROW first, then the plague the victim cures last,
-- LATENCY for every class) with the SCOURGE-led traces of phase 1b. Chosen because it is near the best under both
-- readings of kb/CONFLICTS.md #111 (SCOURGE in the trace's moment, or a balance later): .claude/classes/pariah.md,
-- "The simulation (phase 3)".
F.adapt3 = { eq = F.adaptv.eq, want = F.adaptFinish.want }

-- ADAPT, phase 4 (2026-12-18, the opponent model; what pariah/001 ships): ADAPT3, with the plague picked by HERB
-- (ctx.herbAware, missingPlague): the plague whose herb he eats last, by the order the attacker knows.
-- The maintainer's rule of 2026-12-17 ("Yes for all classes"): a piece fixed by an earlier rule may move when the
-- order is known (ctx.known; live: ataxiaOpponent.confident). ctx.reorder: the PRESSURE traces (after the kill pieces:
-- SCOURGE's last SCORPION, BEAR to 200, the voyria finisher) go by his order, the one he cures LAST first, so it stands
-- while the next goes on. A MODEL CHOICE (pariah_sim.py --knob reorder=true; .claude/classes/pariah.md, "Phase 4").
P.PRESSURE_AFF = { bear = "haemophilia", serpent = "paralysis", nest = "weariness", jackal = "asthma" }
local function pressureByOrder(w, from, ctx)
  local prio = ctx.prio or {}
  local tail = {}
  for i = from, #w do tail[#tail + 1] = { logo = w[i], i = i, k = prio[P.PRESSURE_AFF[w[i]] or ""] or 99 } end
  table.sort(tail, function(a, b) if a.k ~= b.k then return a.k > b.k end return a.i < b.i end)
  for j, x in ipairs(tail) do w[from + j - 1] = x.logo end
  return w
end
F.adapt = { eq = F.adaptv.eq, want = function(att, s, t, ctx)
  local w = F.adaptFinish.want(att, s, t, ctx)
  if not (ctx.reorder and ctx.known) then return w end
  -- The kill pieces keep their place: SCOURGE's SCORPION and BEAR to 200 lead; a voyria finisher list is all kill pieces.
  local probe = {}
  if voyriaWant(att, s, t, ctx, probe) then return w end
  local from = 1
  if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") then from = from + 1 end
  if has(s, "haemophilia") and has(s, "pyramides") and att.bleed < P.SCOURGE_BLEED then from = from + 1 end
  return pressureByOrder(w, from, ctx)
end }

-- ADAPTR (2026-12-18, research, NOT shipped: pariah_sim.py --model showed no gain): ADAPT, and the traces of the ROUTE:
--   "scourge"  ADAPT3's traces (SCOURGE-led: BEAR to haemophilia and 200 bleeding, SCORPION last)
--   "voyria"   voyria-led traces: SCOURGE's SCORPION only when its other three pieces stand, no BEAR pressure; the
--              voyria finisher (SCORPION, SERPENT inside LATENCY), then SERPENT over pyramides, NEST, JACKAL, SERPENT
-- The route is "voyria" when the order we KNOW says he cures haemophilia and thinned blood before pyramides
-- (P.ginsengFirst), else "scourge". THE STALL DETECTOR: the route's kill factor (P.killFactor) has not reached a new
-- low in ctx.stall traces that LANDED (att.traces; live, the trace line): switch to the other route; its own low starts
-- again. ctx.stall 0 = no detector. Both are MODEL CHOICES (pariah_sim.py --model --fork adaptr compares them).
P.STALL_TRACES = 8
local function otherRoute(r) return r == "voyria" and "scourge" or "voyria" end
function P.adaptRoute(att, s, t, ctx)
  local base = P.ginsengFirst(ctx) and "voyria" or "scourge"
  if att.routeBase ~= base then att.routeBase, att.flipped, att.kfBest, att.kfBestN = base, false, nil, nil end
  local route = att.flipped and otherRoute(base) or base
  local stall = ctx.stall or P.STALL_TRACES
  if stall > 0 then
    local kf = P.killFactor(att, s, t, ctx)[route]
    local n = att.traces or 0
    if not att.kfBest or kf < att.kfBest then
      att.kfBest, att.kfBestN = kf, n
    elseif n - att.kfBestN >= stall then
      att.flipped = not att.flipped
      route = otherRoute(route)
      att.kfBest, att.kfBestN = P.killFactor(att, s, t, ctx)[route], n
      note(att, t, "stall: route " .. route)
    end
  end
  att.route = route
  return route
end
local function voyriaLedWant(att, s, t, ctx)
  local w = {}
  if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
  if voyriaWant(att, s, t, ctx, w) then return w end
  if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
  if ctx.fitness and not has(s, "weariness") then w[#w + 1] = "nest" end
  if not has(s, "asthma") then w[#w + 1] = "jackal" end
  if not has(s, "paralysis") then w[#w + 1] = "serpent" end
  return w
end
F.adaptr = {
  eq = F.adaptv.eq,
  want = function(att, s, t, ctx)
    if P.adaptRoute(att, s, t, ctx) == "voyria" then return voyriaLedWant(att, s, t, ctx) end
    return F.adaptFinish.want(att, s, t, ctx)
  end,
}

-- THE KILL FACTOR (phase 3): the moments from the board to each kill condition. One moment gives one equilibrium
-- command and one trace, so a route's distance is the larger of its equilibrium pieces and its trace pieces. Voyria
-- adds the moments its death takes (P.VOYRIA_TTK over the logged median trace gap) and the ACCELERATEs that make it
-- incurable. A victim who eats haemophilia and thinned blood before the plagues (ctx.prio) adds KF_GINSENG_FIRST
-- moments to SCOURGE. Each count is a MODEL CHOICE (a piece is one moment), not a game fact.
P.KF_GINSENG_FIRST = 2
--- The victim cures haemophilia AND thinned blood before pyramides, by the order the ATTACKER knows (ctx.prio): only
--- while ctx.known (the learned order, live: ataxiaOpponent while confident). Blind (ctx.known false) is never true:
--- the package's own order says nothing about him (pariah/001 pariah.modelGinsengFirst).
function P.ginsengFirst(ctx)
  if not (ctx and ctx.known) then return false end
  local prio = ctx.prio or {}
  local pyr = prio.pyramides or 99
  return (prio.haemophilia or 99) < pyr and (prio.scytherus or 99) < pyr
end
local function linksShort(att, t)
  local have = chainAlive(att, t) and att.links or 0
  return math.max(0, P.SCORPION_LINKS - have)
end

function P.killFactor(att, s, t, ctx)
  local shield = s.defs.shield and 1 or 0
  -- SCOURGE: pyramides (a sting), haemophilia and 200 bleeding (one or two BEARs), thinned blood (SCORPION, 4th link).
  local bears = has(s, "haemophilia") and ((att.bleed >= P.SCOURGE_BLEED) and 0 or 1) or 2
  local trS = bears
  if not has(s, "scytherus") then trS = math.max(bears, linksShort(att, t)) + 1 end
  local scourge = math.max(has(s, "pyramides") and 0 or 1, trS) + shield
  if P.ginsengFirst(ctx) then scourge = scourge + P.KF_GINSENG_FIRST end
  -- VOYRIA: a burrow, three plagues and LATENCY (equilibrium); a chain of three, SCORPION and SERPENT (traces); then
  -- the ACCELERATEs and its death.
  local voy
  local ttk = P.VOYRIA_TTK / P.TRACE_GAP.median
  if has(s, "voyria") then
    voy = att.incurable and 0 or (P.VOYRIA_INCURABLE_ACCELS - (att.accels or 0))
  else
    local lat = latencyOn(att, t)
    local eqV = (att.burrowed and 0 or 1) + math.max(0, P.LATENCY_PLAGUES - plagueCount(s)) + (lat and 0 or 1)
    local trV = (lat and att.last == "scorpion" and chainAlive(att, t)) and 1 or (linksShort(att, t) + 2)
    voy = math.max(eqV, trV) + P.VOYRIA_INCURABLE_ACCELS + ttk + shield
    if (ctx and ctx.latencyOrder) == "none" then voy = math.huge end
  end
  -- DARKSHADE, outdoors only: flushings and rebbies (equilibrium), VIRULENCE, then the moments it must stay.
  local dark = math.huge
  if att.opts.outdoors then
    local hold = (att.opts.darkshadeKill or P.DARKSHADE_KILL) / P.TRACE_GAP.median
    if has(s, "darkshade") and att.darkAt then
      dark = math.max(0, att.darkAt + hold * P.TRACE_GAP.median - t) / P.TRACE_GAP.median
    else
      dark = (has(s, "flushings") and 0 or 1) + (has(s, "rebbies") and 0 or 1) + 1 + hold
    end
  end
  return { scourge = scourge, voyria = voy, darkshade = dark }
end

-- KF: each moment, the route whose kill condition is closest by P.killFactor leads (a tie goes to SCOURGE, the instant
-- kill); its pieces come first, the other route's after them.
F.kf = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if has(s, "voyria") then return "accelerate" end
    local kf = P.killFactor(att, s, t, ctx)
    att.route = (kf.voyria < kf.scourge) and "voyria" or "scourge"
    if kf.darkshade < math.min(kf.voyria, kf.scourge) then att.route = "darkshade" end
    if att.route == "darkshade" then return F.darkshade.eq(att, s, t, ctx) end
    if att.route == "scourge" and not has(s, "pyramides") then return "sting", "pyramides" end
    if P.latencyReady(att, s, t, ctx) then return "latency" end
    if not att.burrowed then return "burrow" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    if att.route == "darkshade" then return F.darkshade.want(att, s, t, ctx) end
    if att.route == "voyria" then
      local w = {}
      if voyriaWant(att, s, t, ctx, w) then return w end
    end
    return F.adaptFinish.want(att, s, t, ctx)
  end,
}

-- GINSENG (the maintainer's hint, 2026-12-17): SCOURGE behind a ginseng buffer. Haemophilia (BEAR) and thinned blood
-- (SCORPION) are ginseng cures, and so are addiction (SCARAB) and flushings (a sting); one ginseng eat takes one of the
-- herb's held afflictions at random (kb/CONFLICTS.md #107), so the buffer makes each eat seldom take haemophilia.
-- Flushings also makes every ginseng eat bleed (AB 2882: no amount given, so NOT modelled). SCORPION waits for the buffer.
F.ginseng = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if not has(s, "pyramides") then return "sting", "pyramides" end
    if not has(s, "flushings") then return "sting", "flushings" end
    local p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    local w = {}
    local buffer = has(s, "addiction") or has(s, "flushings")
    if P.scourgeLast(att, s) and buffer and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
    if has(s, "haemophilia") and has(s, "pyramides") and att.bleed < P.SCOURGE_BLEED then w[#w + 1] = "bear" end
    if not has(s, "haemophilia") then w[#w + 1] = "bear" end
    if not has(s, "addiction") then w[#w + 1] = "scarab" end
    if has(s, "pyramides") and not has(s, "paralysis") then w[#w + 1] = "serpent" end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    return w
  end,
}

-- DARKSHADE, the ginseng stack (the maintainer's route, 2026-12-17): flushings and rebbies, then VIRULENCE for darkshade
-- (AB 2883), kept on behind the other ginseng afflictions: thinned blood (SCORPION), haemophilia (BEAR), addiction
-- (SCARAB) and flushings itself, so each ginseng eat seldom takes the darkshade (kb/CONFLICTS.md #107). It kills only
-- outdoors (P.DARKSHADE_KILL); indoors it is pressure on the ginseng herb that SCOURGE's pieces share. SCOURGE and
-- voyria stay live (the ladder of F.adapt) for when they come first.
F.darkshade = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if has(s, "voyria") then return "accelerate" end
    if not has(s, "darkshade") and has(s, "flushings") and has(s, "rebbies") and t >= att.virulenceAt then
      return "virulence"
    end
    if not has(s, "flushings") then return "sting", "flushings" end
    if not has(s, "rebbies") then return "sting", "rebbies" end
    return F.adapt.eq(att, s, t, ctx)
  end,
  want = function(att, s, t, ctx)
    local w = {}
    if P.scourgeLast(att, s) and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
    if not has(s, "scytherus") and canFollow(att, t, "scorpion") then w[#w + 1] = "scorpion" end
    if not has(s, "haemophilia") then w[#w + 1] = "bear" end
    if not has(s, "addiction") then w[#w + 1] = "scarab" end
    for _, x in ipairs(F.adapt.want(att, s, t, ctx)) do w[#w + 1] = x end
    return w
  end,
}

-- GROUP (pariah/002 since phase 3; the maintainer's standing rule A, 2026-12-17: in a group a truelock comes first,
-- damage second). Each moment: a ready SCOURGE; ACCELERATE on voyria; the decision model (F.adapt) once the engine's
-- TRUE label is on; the voyria finisher when LATENCY is ready (it kills in about 12 s with no more lock pieces);
-- else the truelock piece the target is missing: VIRULENCE for slickness (pyramides + rebbies) or anorexia (flushings
-- + sandfever), a sting toward those pairs, JACKAL (asthma), the class blocker we can trace (weariness: NEST, paralysis:
-- SERPENT, haemophilia: BEAR), SKEIN (impatience, unless sandfever stands in for it), SERPENT (paralysis). ctx.blocker is
-- the class's label blocker. With every piece we can give held, the decision model's pressure.
P.BLOCKER_TRACE = { weariness = "nest", paralysis = "serpent", haemophilia = "bear" }
local function lockPairWanted(s)
  if not has(s, "slickness") then
    if not has(s, "pyramides") then return "pyramides" end
    if not has(s, "rebbies") then return "rebbies" end
  end
  if not has(s, "anorexia") then
    if not has(s, "flushings") then return "flushings" end
    if not has(s, "sandfever") then return "sandfever" end
  end
  return nil
end
F.group = {
  eq = function(att, s, t, ctx)
    if P.scourgeReady(att, s) then return "scourge" end
    if has(s, "voyria") then return "accelerate" end
    if s.tru then return F.adapt.eq(att, s, t, ctx) end
    if P.latencyReady(att, s, t, ctx) then return "latency" end
    if virulencePair(att, s, t) and (not has(s, "slickness") or not has(s, "anorexia")) then return "virulence" end
    local p = lockPairWanted(s)
    if p then return "sting", p end
    if not att.burrowed then return "burrow" end
    p = missingPlague(s, ctx)
    if p then return "sting", p end
    return nil
  end,
  want = function(att, s, t, ctx)
    if s.tru then return F.adapt.want(att, s, t, ctx) end
    local w = {}
    if voyriaWant(att, s, t, ctx, w) then return w end
    if not has(s, "asthma") then w[#w + 1] = "jackal" end
    local b = ctx.blocker and P.BLOCKER_TRACE[ctx.blocker]
    if b and not has(s, ctx.blocker) then w[#w + 1] = b end
    if not has(s, "impatience") and not has(s, "sandfever") then w[#w + 1] = "skein" end
    if not has(s, "paralysis") then w[#w + 1] = "serpent" end
    -- ctx.reorder with a known order: the lock pieces by his order, the one he cures LAST first (the maintainer's rule
    -- of 2026-12-17; pariah/002 pariah.groupLock).
    if ctx.groupReorder and ctx.known then
      local prio, aff = ctx.prio or {}, { jackal = "asthma", skein = "impatience", serpent = "paralysis",
                                          nest = "weariness", bear = "haemophilia" }
      local tail = {}
      for i, x in ipairs(w) do tail[i] = { logo = x, i = i, k = prio[aff[x] or ""] or 99 } end
      table.sort(tail, function(a, b) if a.k ~= b.k then return a.k > b.k end return a.i < b.i end)
      for i, x in ipairs(tail) do w[i] = x.logo end
    end
    for _, x in ipairs(F.adapt.want(att, s, t, ctx)) do w[#w + 1] = x end
    return w
  end,
}

-- The forks that end with SCOURGE (pure VOYRIA never sends it).
for _, name in ipairs({ "scourge", "lock", "adaptFinish", "adaptv", "adapt", "adapt3", "adaptr", "kf", "ginseng", "darkshade", "group" }) do F[name].scourge = true end

P.FORKS = F

-- ---------------------------------------------------------------------------------------------
-- The clock of the board: bleeding, the victim's sip, voyria's end, LATENCY's end
-- ---------------------------------------------------------------------------------------------

local function advance(att, s, t)
  if att.sand and t >= att.sandUntil then att.sand = false end
  -- Darkshade held P.DARKSHADE_KILL s outdoors kills (the maintainer's word). A cure in between resets it.
  if has(s, "darkshade") then
    att.darkAt = att.darkAt or t
    local dies = att.darkAt + (att.opts.darkshadeKill or P.DARKSHADE_KILL)
    if att.opts.outdoors and t >= dies and not att.deadAt then
      att.deadAt, att.killBy = dies, "darkshade"
      return
    end
  else
    att.darkAt = nil
  end
  if att.opts.damage and att.hp < P.VICTIM_HP then
    att.hp = math.min(P.VICTIM_HP, att.hp + (P.HEAL_SIP / P.HEAL_BAL) * (t - att.hpAt))
  end
  att.hpAt = t
  -- Bleeding falls while the victim can clot (no haemophilia).
  if not has(s, "haemophilia") and att.bleed > 0 then
    att.bleed = math.max(0, att.bleed - P.BLEED_CLOT * (t - att.bleedAt))
  end
  att.bleedAt = t
  -- LATENCY's end ends what it hid; an incurable voyria stays hidden from every random cure.
  if att.latencyUntil > -math.huge and t >= att.latencyUntil and s.hidden then
    s.hidden = (att.incurable and has(s, "voyria")) and { voyria = true } or nil
  end
  if not has(s, "voyria") then
    att.voyriaAt = nil
    att.accels, att.incurable = 0, false
    return
  end
  if not att.voyriaAt then att.voyriaAt = t end
  -- The victim sips immunity unless LATENCY stops it; after LATENCY he sips one reaction later. An incurable voyria
  -- (the maintainer's rule) is never sipped away.
  local sipAt = att.sipAt or (att.voyriaAt + P.SIP_REACT)
  if latencyOn(att, sipAt) then sipAt = att.latencyUntil + P.SIP_REACT end
  if att.incurable then sipAt = math.huge end
  att.sipAt = sipAt
  local deathAt = att.accelerated and (att.voyriaAt + P.VOYRIA_TTK) or math.huge
  if t >= sipAt and sipAt <= deathAt then
    s.affs.voyria = nil
    att.voyriaAt, att.sipAt = nil, nil
    note(att, sipAt, "voyria sipped")
    return
  end
  if t >= deathAt then
    att.deadAt, att.killBy = deathAt, "voyria"
  end
end

-- The next moment the board itself changes: the sip, voyria's end, LATENCY's end.
local function nextBoard(att, s, t)
  local best = math.huge
  local function consider(x) if x and x > t and x < best then best = x end end
  if has(s, "voyria") and att.voyriaAt then
    consider(att.sipAt)
    if att.accelerated then consider(att.voyriaAt + P.VOYRIA_TTK) end
  end
  if att.latencyUntil > t then consider(att.latencyUntil) end
  if att.opts.outdoors and att.darkAt and has(s, "darkshade") then
    consider(att.darkAt + (att.opts.darkshadeKill or P.DARKSHADE_KILL))
  end
  return best
end

-- ---------------------------------------------------------------------------------------------
-- The policy
-- ---------------------------------------------------------------------------------------------

local function newAttacker(t, fork, opts)
  return { fork = fork, bal = t, eq = t, last = nil, lastAt = -math.huge, links = 0, exposed = false,
           burrowed = false, latencyUntil = -math.huge, virulenceAt = t, voyriaAt = nil, accelerated = false,
           sipAt = nil, accels = 0, incurable = false, bleed = 0, bleedAt = t, deadAt = nil, killBy = nil, lockAt = nil, log = {}, counts = {},
           fitness = opts.fitness and true or false, forkAt = {}, opts = opts, sand = false, sandUntil = -math.huge,
           hp = P.VICTIM_HP, hpAt = t }
end

--- The script for fight.lua: { policy = function }. fork is "voyria", "scourge", "lock" or "adapt". opts.fitness: the
--- victim has FITNESS (weariness matters). opts.scourgeAfterTrace: SCOURGE may follow the trace in one moment (the
--- logged kill did, 4c:2998-3005; AB says it needs balance: false follows AB).
function P.script(fork, opts)
  opts = opts or {}
  local spec = F[fork]
  if not spec then error("pariah.lua: no fork '" .. tostring(fork) .. "'") end
  local ctx = { fitness = opts.fitness, latencyOrder = opts.latencyOrder or "scorpion", stall = opts.stall,
                herbAware = (fork == "adapt" or fork == "adaptr") and opts.herbAware ~= false,
                reorder = opts.reorder and true or false }
  if fork == "group" then ctx.groupReorder = ctx.reorder; ctx.reorder = false end
  -- opts.sand "on": lay sand before the first trace and again when it is gone; "off": never. opts.paid "never": a
  -- builder waits for an exposure; "mixed": pay for the sting or burrow that completes LATENCY or SCOURGE; "always".
  local wantSand = opts.sand == "on"
  local paid = opts.paid or "never"
  local function keyBuilder(att, s, cmd, arg)
    if cmd == "burrow" then return plagueCount(s) >= P.LATENCY_PLAGUES end
    if cmd ~= "sting" then return false end
    if att.burrowed and plagueCount(s) == P.LATENCY_PLAGUES - 1 then return true end
    return arg == "pyramides" and has(s, "scytherus") and has(s, "haemophilia")
  end
  local function policy(s, t, model, env, st)
    local att = s.attacker
    -- What the ATTACKER knows of the victim's cure order (the victim always cures by model.prio): opts.blind = never
    -- (the package's order, opts.defaultPrio), else from opts.learnAt s on (0 = from the start: the upper bound).
    ctx.known = not opts.blind and t >= (opts.learnAt or 0)
    ctx.prio = (ctx.known or not opts.defaultPrio) and model.prio or opts.defaultPrio
    ctx.herb = model.herb  -- which herb cures what: a game fact, known to the attacker
    if not att then
      att = newAttacker(t, fork, opts)
      s.attacker = att
    end
    advance(att, s, t)
    if att.deadAt then return nil end
    -- Groupmates (sensitivity, opts.mates > 0): one truelock affliction the target lacks every opts.mates seconds, landed
    -- at our next moment (a MODEL CHOICE; the victim's cures between our moments do not see it early).
    local mateLanded = {}
    if (opts.mates or 0) > 0 then
      att.mateNext = att.mateNext or (t + opts.mates)
      while t >= att.mateNext do
        local miss = {}
        for _, a in ipairs(P.MATE_AFFS) do if not has(s, a) then miss[#miss + 1] = a end end
        if #miss > 0 then land(s, miss[math.floor(st.attacker() * #miss) + 1], mateLanded) end
        att.mateNext = att.mateNext + opts.mates
      end
    end
    if t >= (env.pariahHorizon or math.huge) then return nil end
    local landed = mateLanded
    local did = {}
    -- The victim leaves (sensitivity, opts.leaveP): not while paralysed; our ENSORCELL holds some tries.
    if (opts.leaveP or 0) > 0 and t >= att.bal and t >= att.eq and not has(s, "paralysis") then
      if st.attacker() < opts.leaveP * (1 - P.ENSORCELL_HOLD) then
        att.bal, att.eq, att.sand = t + P.LEAVE_CHASE, t + P.LEAVE_CHASE, false
        att.exposed = false
        note(att, t, "victim left: chase")
        return { kind = "wait", seconds = P.LEAVE_CHASE, text = "chase" }
      end
    end
    if t >= att.bal and t >= att.eq then
      -- The equilibrium command first (free when the last trace exposed).
      local cmd, arg = spec.eq(att, s, t, ctx)
      -- Pair across herbs (opts.pairHerbs, 2026-12-18): no rebbies (kelp) beside a JACKAL's asthma while paralysis is missing:
      -- the next plague instead. PYRAMIDES beside SERPENT stays: bloodroot cures it only after paralysis (AB 2880).
      if opts.pairHerbs and cmd == "sting" and arg == "rebbies" and att.exposed and not has(s, "paralysis")
        and P.route(att, t, spec.want(att, s, t, ctx)) == "jackal" then
        ctx.notPlague = "rebbies"
        local p = missingPlague(s, ctx)
        ctx.notPlague = nil
        if p then arg = p end
      end
      if wantSand and not att.sand and not s.defs.shield and cmd ~= "scourge" and cmd ~= "accelerate" then
        cmd, arg = "eternity", nil
      end
      -- Without exposure a builder (sting, burrow) would spend the equilibrium the trace needs: by opts.paid, trace
      -- first and let the trace's exposure pay for the builder next moment, or pay now.
      if not att.exposed and (cmd == "sting" or cmd == "burrow") then
        -- A paid builder holds the trace for its equilibrium, so the moment after one paid builder always traces
        -- (otherwise "always" would sting and never trace).
        local pay = paid == "always" or (paid == "mixed" and keyBuilder(att, s, cmd, arg))
        if not pay or att.paidLast then cmd = nil end
        att.paidLast = pay and cmd ~= nil
      end
      if cmd == "scourge" then
        att.deadAt, att.killBy, att.lockAt = t, "scourge", att.lockAt or t
        note(att, t, "scourge")
        did[#did + 1] = "scourge"
      elseif cmd == "sting" then sting(att, s, t, arg, landed, st); did[#did + 1] = "sting " .. arg
      elseif cmd == "burrow" then burrow(att, s, t, st); did[#did + 1] = "burrow"
      elseif cmd == "eternity" then eternity(att, s, t); did[#did + 1] = "eternity"
      elseif cmd == "latency" then latency(att, s, t); did[#did + 1] = "latency"
      elseif cmd == "virulence" then virulence(att, s, t, landed); did[#did + 1] = "virulence"
      elseif cmd == "accelerate" then
        accelerate(att, s, t); did[#did + 1] = "accelerate"
        -- opts.accel2 "double": the second ACCELERATE in the same moment, paid (2.50 s x our factor), so voyria is
        -- incurable one moment sooner; the trace then waits for equilibrium. "moment" (the logged way): one a moment.
        if opts.accel2 == "double" and att.accels == 1 and has(s, "voyria") and not s.defs.shield and t >= att.eq then
          accelerate(att, s, t); did[#did + 1] = "accelerate"
        end
      end
      -- Then the trace, when balance and equilibrium are still up (a trace needs both).
      if not att.deadAt and t >= att.eq and t >= att.bal then
        local logo
        if s.defs.shield then
          logo = "fissure"
        else
          logo = P.route(att, t, spec.want(att, s, t, ctx))
        end
        trace(att, s, t, logo, landed, env, st)
        did[#did + 1] = "trace " .. logo
        if logo == "serpent" and has(s, "voyria") and latencyOn(att, t) and not att.lockAt then att.lockAt = t end
        if spec.scourge and opts.scourgeAfterTrace ~= false and P.scourgeReady(att, s) and t >= att.eq then
          att.deadAt, att.killBy, att.lockAt = t, "scourge", att.lockAt or t
          note(att, t, "scourge")
          did[#did + 1] = "scourge"
        end
      end
    end
    local nxt = math.min(math.max(att.bal, att.eq), nextBoard(att, s, t))
    if nxt <= t then nxt = t + 0.01 end
    if #did == 0 then
      return { kind = "wait", seconds = nxt - t, text = "wait" }
    end
    local text = table.concat(did, "; ")
    return { kind = "pariah", text = text, venoms = {}, nextAt = nxt,
             apply = function() return "hit", landed, false, nil end }
  end
  return { policy = policy }
end

return P
