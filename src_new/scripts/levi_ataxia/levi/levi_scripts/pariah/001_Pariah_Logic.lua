--[[mudlet
type: script
name: Pariah Logic
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Pariah
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
  OFFENSIVE SYSTEM - Pariah (adaptive). Phase 2 of 2026-12-16; phase 3 of 2026-12-17: voyria-led builders (BURROW first,
  the plague the victim cures last, LATENCY for every class), SCOURGE-led traces, and voyria incurable from the second
  ACCELERATE (the maintainer's word).

  REQUIRED READING before modifying:
  - .claude/classes/pariah.md: "Kill routes", "The decision model (ADAPT)", "Our code against the records"
  - kb/combat/pariah.md: the game facts and their grades

  The ladder is the simulator's decision model, ported: tools/sim/pariah.lua F.adapt (its equilibrium ladder is
  F.adaptv.eq, its traces F.adaptFinish.want; same order and names, so the two can be diffed; tools/pariah_sim.py runs
  it). Each press is ONE moment: an equilibrium command first (free when the
  target is exposed), then one trace, each its own server-queue entry (a `;` chain queues only its first command:
  .claude/AGENTS.md, "A `;` chain is NOT one queue entry").

  Session state is ataxiaTemp.pariah (pariah.session), written only by the game's first-person lines through the
  pariah.stamp* functions below (the triggers in triggers/.../misc and plague_swarm_related). None of those first-person
  lines is captured in kb/raw yet: the state is UNVERIFIED until live check 265 (docs/live-checks.md).
]]--

pariah = pariah or {}

-- From the records (sources in .claude/classes/pariah.md and tools/sim/sources.json, ids pariah.*).
local SCORPION_LINKS = 3     -- AB 2872: an epitaph of at least four, SCORPION the fourth
local CHAIN_TIMEOUT = 6      -- classlead 2024 (old_classleads_2024.txt:32)
local LATENCY_PLAGUES = 3    -- AB 2891
local LATENCY_BLOCK = 13     -- AB 2891: no immunity for thirteen seconds
local SCOURGE_BLEED = 200    -- AB 2894
-- MAINTAINER'S WORD (2026-12-17): "Once they accelerate twice it turns into an incurable voyria." UNVERIFIED in
-- the game (live check): the record says only "advance to a very late stage" (AB 2873).
local VOYRIA_INCURABLE = 2
-- No record gives these: model choices, UNVERIFIED (live checks 256 and 265).
local EXPOSE_WINDOW = 6      -- AB 2858 says "for a short time"; the chain's 6 s is the stand-in
local SAND_TRIES = 2         -- ETERNITY at most twice in one room ...
local SAND_TRY_WINDOW = 60   -- ... in 60 s; then the round goes on without sand and says so
local SAND_ASSUMED = 60      -- sand we sent but never saw counts this long (AB 2914 gives no duration)
local SAND_CONFIRM = 10      -- no sand line this long after a send: a second try is allowed
local ARISE_WAIT = 4         -- no sight of the target this long after ARISE: walk after him
local SAND_CONFIRMED = 180   -- sand we saw counts this long: "ETERNITY has had its duration increased to 3 minutes, 4
                             -- with the artefact" (classleads 79, 2021: kb/raw/announcements/old_classleads_2021.txt:435)
local QUEUE_WAIT = 4         -- a queued ENSORCELL or ETERNITY whose "Running queued" line has not come: wait this long
local MOMENT_STALE = 6       -- a queued moment older than this no longer holds a press
local PLAGUES = { "pyramides", "flushings", "rebbies", "sandfever", "mycalium" }

-- Which logograph may follow which (007_Pariah_things.lua:128-137, classlead 2025, 65 logged edges); SERPENT after
-- SCORPION gives voyria (4 of 4 logged, kb/CONFLICTS.md #112).
local GRAPH = {
  serpent = { "nest", "scales", "skein" }, bear = { "jackal", "scarab" }, sun = { "serpent" },
  nest = { "bear", "skein" }, scales = { "bear" }, skein = { "scarab", "sun" }, scarab = { "jackal" },
  jackal = { "serpent" }, scorpion = { "serpent" },
}
local LOOP = { bear = "jackal", jackal = "serpent", serpent = "scales", scales = "bear", nest = "bear", skein = "sun",
               sun = "serpent", scarab = "jackal", scorpion = "serpent" }

-- The class rows the ladder reads, from kb/classes/threat-matrix.json `own_cures` (kind "passive", and FITNESS):
-- tools/test_pariah_sim.py checks these two lists against the matrix. Phase 1b sent no LATENCY against a passive-cure
-- class; phase 3 does (voyria is incurable after two ACCELERATEs, so a passive has two moments to take it, not 13 s):
-- the decision row says so for a passive class.
pariah.PASSIVE_CLASSES = { apostate = true, bard = true, magi = true, infernal = true, druid = true, sylvan = true,
                           jester = true, occultist = true, pariah = true, priest = true, paladin = true,
                           runewarden = true, airlord = true }
pariah.FITNESS_CLASSES = { infernal = true, paladin = true, runewarden = true, monk = true, blademaster = true,
                           druid = true, sentinel = true, unnamable = true }

-- Sand: lay it before the first trace until live check 263 settles which trace exposes off sand (kb/CONFLICTS.md #113).
pariah.config = pariah.config or {}
if pariah.config.sand == nil then pariah.config.sand = true end
-- Phase 4 (2026-12-18): sting the plague whose HERB he eats last (pariah.pickPlague). A new key, so an old save gets it on.
if pariah.config.herbPick == nil then pariah.config.herbPick = true end

--------------------------------------------------------------------------------
-- Session state (ataxiaTemp.pariah), stamped from the game's first-person lines
--------------------------------------------------------------------------------

local function now() return getEpoch() end

local function roomNum()
  local info = gmcp and gmcp.Room and gmcp.Room.Info
  return info and info.num or nil
end

--- The state of this fight, with its full shape (a reload must not crash the live path). A new target starts clean,
--- but the sand stays: it belongs to the room, not to the target.
function pariah.session()
  ataxiaTemp = ataxiaTemp or {}
  local S = ataxiaTemp.pariah
  if type(S) ~= "table" or S.target ~= target then
    local old = type(S) == "table" and S or {}
    S = { target = target, last = nil, lastAt = -math.huge, links = 0, exposed = false, exposedAt = -math.huge,
          burrowed = false, latencyUntil = -math.huge, moment = nil, accels = 0,
          ensorcell = nil, chase = nil, arise = nil,
          -- The room's own state, kept across a target change.
          room = old.room, sand = old.sand, sandTries = old.sandTries or {}, sandSends = old.sandSends or {},
          sandPending = old.sandPending }
    ataxiaTemp.pariah = S
  end
  return S
end

-- Each stamp is called by a trigger on OUR first-person line (UNVERIFIED lines, live check 265), never at a send.
-- "Your knife moves in perfect harmony with your mind as you trace the image of X before Y" (misc/010).
function pariah.stampTrace(logo)
  local S = pariah.session()
  local t = now()
  local alive = S.last ~= nil and t - S.lastAt <= CHAIN_TIMEOUT
  S.links = alive and (S.links + 1) or 1
  S.last, S.lastAt = logo, t
  S.moment = nil  -- the trace of the queued moment has run
end
-- "Your epitaph now consists of N logographs." (misc/011), or GMCP epitaph_length: the game's own count wins.
function pariah.stampEpitaph(n)
  if type(n) == "number" then pariah.session().links = n end
end
-- "You sense the weakness in X." (misc/012) sets it; misc/008 and plague/009 lines clear it.
function pariah.stampExpose(on)
  local S = pariah.session()
  S.exposed = on and true or false
  if on then
    S.exposedAt = now()
    S.moment = nil  -- a new exposure means the queued moment's trace has run
  end
end
-- "You direct your swarm to burrow into X." (misc/006); misc/007 and plague/006 clear it.
function pariah.stampBurrow(on) pariah.session().burrowed = on and true or false end
-- LATENCY's line on the target (misc/005): no immunity for 13 s.
function pariah.stampLatency() pariah.session().latencyUntil = now() + LATENCY_BLOCK end
-- "You raise your right hand, directing the arcane flows to speed the beating of X's heart." (misc/013; UNVERIFIED,
-- live check 265): an ACCELERATE on our target counts toward the incurable voyria only while voyria is up.
function pariah.stampAccelerate(who)
  if type(who) ~= "string" or not target or who:lower() ~= tostring(target):lower() then return end
  local S = pariah.session()
  -- With no voyria held the count starts again: an ACCELERATE without voyria advances nothing (AB 2873).
  if haveAff and haveAff("voyria") then S.accels = (S.accels or 0) + 1 else S.accels = 0 end
end
--- Voyria is gone from our target (its sip line, 394_Sipped_Something; or his death, 401_Target_Has_Died): the
--- ACCELERATE count starts again, so a new voyria is never read as incurable.
function pariah.stampVoyriaGone() pariah.session().accels = 0 end
--- Voyria is incurable now: two ACCELERATEs landed on it (the maintainer's word, VOYRIA_INCURABLE).
function pariah.voyriaIncurable()
  local S = pariah.session()
  if not haveAff("voyria") then
    S.accels = 0
    return false
  end
  return (S.accels or 0) >= VOYRIA_INCURABLE
end
-- "Sand swirls into existence, scattering outward." (misc/014; the room line is CAPTURED from a victim's seat:
-- kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt:8). Sand belongs to the room.
-- Sand is kept only with a room number: with none, nothing can tell this room from the next.
-- S.sand = { room, state = "confirmed" (a sand line, or ARISE that worked) | "assumed" (we sent ETERNITY), at }.
function pariah.stampSand()
  local r = roomNum()
  if r then pariah.session().sand = { room = r, state = "confirmed", at = now() } end
end
-- "[System]: Running queued free command: <COMMAND>" (clean-up/001; CAPTURED: kb/raw/logs/ours/
-- 2026-10-27_112717_Tabethys.log:28). A queued ETERNITY that ran makes the sand ASSUMED and counts its try; a queued
-- ENSORCELL that ran ends the opener.
function pariah.queueRan(cmd)
  if type(cmd) ~= "string" then return end
  local c = cmd:lower():gsub("^%s+", ""):gsub("%s+$", "")
  local S = pariah.session()
  local t = now()
  if c == "accursed eternity" then
    local r = roomNum()
    S.sandPending = nil
    if r then
      S.sandTries[r] = S.sandTries[r] or {}
      table.insert(S.sandTries[r], t)
      if not (S.sand and S.sand.room == r and S.sand.state == "confirmed") then
        S.sand = { room = r, state = "assumed", at = t }
      end
    end
  elseif c:find("^crux ensorcell") and S.ensorcell then
    S.ensorcell.ran = true
  end
end
-- A refusal of ENSORCELL (its line is not captured: live check 265) lets the opener go again.
function pariah.stampEnsorcellRefused() pariah.session().ensorcell = nil end
-- A refusal of ETERNITY (its line is not captured: live check 265) takes back the sand the round assumed.
function pariah.stampSandRefused()
  local S = pariah.session()
  if S.sand and S.sand.room == roomNum() then S.sand = nil end
end

--------------------------------------------------------------------------------
-- The board
--------------------------------------------------------------------------------

local function has(aff) return haveAff(aff) and true or false end
local function bleed() return (tAffs and tonumber(tAffs.bleed)) or 0 end

local function chainAlive(S, t) return S.last ~= nil and t - S.lastAt <= CHAIN_TIMEOUT end

--- Sand in this room now: confirmed (younger than SAND_CONFIRMED), or assumed (its ETERNITY ran, its line never came)
--- and younger than SAND_ASSUMED.
local function sandHere(S, t)
  local r, sd = roomNum(), S.sand
  if not (r and sd and sd.room == r) then return false end
  local age = (t or now()) - sd.at
  return (sd.state == "confirmed" and age < SAND_CONFIRMED) or (sd.state == "assumed" and age < SAND_ASSUMED)
end

local function exposedNow(S, t) return S.exposed and t - (S.exposedAt or -math.huge) <= EXPOSE_WINDOW end

-- Times in this room within the window (older ones pruned): S.sandTries (the ETERNITY ran) or S.sandSends (sent).
local function inWindow(list, r, t)
  if not r then return 0 end
  local keep = {}
  for _, at in ipairs(list[r] or {}) do if t - at < SAND_TRY_WINDOW then keep[#keep + 1] = at end end
  list[r] = (#keep > 0) and keep or nil
  return #keep
end
local function sandTries(S, t) return inWindow(S.sandTries, roomNum(), t) end
local function sandSends(S, t) return inWindow(S.sandSends, roomNum(), t) end

--- Sand wanted now: on; no shield (it blocks ETERNITY, AB 2914); a room number to keep it by; no confirmed sand here;
--- no sand sent here in the last SAND_CONFIRM s (its line may still come); fewer than SAND_TRIES tries in this room.
local function sandWanted(S, t, why)
  if not pariah.config.sand or has("shield") then return false end
  if not roomNum() then
    why[#why + 1] = "no sand: no room number (gmcp Room.Info), so sand could not be kept by room"
    return false
  end
  if S.walking then
    why[#why + 1] = "no sand this press: the round walks after the target, so the sand goes in his room next press"
    return false
  end
  local sd = S.sand
  if sd and sd.room == roomNum() then
    if sd.state == "confirmed" and t - sd.at < SAND_CONFIRMED then return false end
    if sd.state == "assumed" and t - sd.at < SAND_CONFIRM then return false end
  end
  -- Sent, and its "Running queued" line not come yet: wait QUEUE_WAIT s for it.
  local pend = S.sandPending
  if pend and pend.room == roomNum() and t - pend.at < QUEUE_WAIT then return false end
  -- Two sends in a room in 60 s, ran or not: a send whose line never comes cannot loop.
  if sandSends(S, t) >= SAND_TRIES then
    why[#why + 1] = "no sand: " .. SAND_TRIES .. " ETERNITY in this room in " .. SAND_TRY_WINDOW
      .. " s and no sand line: going on without it"
    return false
  end
  return true
end

local function plagueCount()
  local n = 0
  for _, p in ipairs(PLAGUES) do if has(p) then n = n + 1 end end
  return n
end

local function canFollow(S, t, logo)
  if logo == "scorpion" then
    return chainAlive(S, t) and S.links >= SCORPION_LINKS and S.last ~= "scorpion"
  end
  if not chainAlive(S, t) then return true end
  for _, n in ipairs(GRAPH[S.last] or {}) do if n == logo then return true end end
  return false
end

--- The first step toward the first wanted logograph within two links, else the logged loop.
function pariah.route(S, t, want)
  for _, w in ipairs(want) do
    if canFollow(S, t, w) then return w end
    if chainAlive(S, t) and w ~= "scorpion" then
      for _, n in ipairs(GRAPH[S.last] or {}) do
        for _, two in ipairs(GRAPH[n] or {}) do if two == w then return n end end
      end
    end
  end
  if chainAlive(S, t) then return LOOP[S.last] or "bear" end
  return "bear"
end

--- The victim's cure order: the live opponent model's learned order when one is there
--- (ataxiaTemp.opponentOrder[target], affliction -> rank, higher = cured later; the live opponent model ataxia/014
--- writes it while it is confident), else our package's priorities (ataxia_defaultCuringPrios). Returns the table, its
--- name (the learned one with the model's confidence) and true when it is his learned order.
function pariah.cureOrder()
  local learned = ataxiaTemp and ataxiaTemp.opponentOrder and ataxiaTemp.opponentOrder[target]
  if type(learned) == "table" then
    local conf
    if ataxiaOpponent and ataxiaOpponent.confident then
      local ok, _, c = pcall(ataxiaOpponent.confident, target)
      if ok and type(c) == "number" then conf = c end
    end
    return learned, conf and string.format("learned order (MODEL conf %.2f)", conf) or "learned order", true
  end
  if ataxia_defaultCuringPrios then return ataxia_defaultCuringPrios(), "package priorities, not his order", false end
  return {}, "no order", false
end

-- The herbs of the five plagues (kb/afflictions/catalog.md:100-126: all five are EATEN, so the eat clock is one channel
-- for all of them and says nothing about which to sting). What else each herb cures: ataxiaOpponentData.eat
-- (ataxia/013, generated from the game's AFFLICTION SHOW records).
local PLAGUE_HERBS = { "bloodroot", "ginseng", "goldenseal", "kelp" }
local function herbOf(p)
  local D = ataxiaOpponentData and ataxiaOpponentData.eat
  if type(D) ~= "table" then return nil end
  for _, h in ipairs(PLAGUE_HERBS) do
    for _, a in ipairs(D[h] or {}) do if a == p then return h, D[h] end end
  end
  return nil
end

--- The plague to sting: the missing plague the victim cures LAST (phase 3: the simulator's F.adaptv), with pyramides
--- first while paralysis is up, because bloodroot cures it only after paralysis (AB 2880).
--- PHASE 4 (2026-12-18, pariah.config.herbPick): by its HERB. One eat of a herb takes one of the herb's held afflictions
--- at random (kb/CONFLICTS.md #107), so a plague goes as soon as the SOONEST held affliction of its herb: flushings
--- goes with the ginseng he eats for haemophilia or thinned blood. Its key is the lowest rank among the held
--- afflictions of its herb (the simulator's herbKey, tools/sim/pariah.lua; pariah_sim.py --model).
function pariah.pickPlague(not_)
  -- not_: a plague (or a set of plagues) the caller has taken already; pyramides-first stands only while pyramides is free.
  local function skipped(p) if type(not_) == "table" then return not_[p] end return not_ == p end
  if not skipped("pyramides") and not has("pyramides") and has("paralysis") then
    return "pyramides", "pyramides while paralysed: bloodroot cures it only after paralysis (AB 2880)"
  end
  local order, name, isLearned = pariah.cureOrder()
  -- A plague the order does not name: 99 in the package's table (never cured by priority), -1 in a learned one (not
  -- seen, so not known to last).
  local missing = isLearned and -1 or 99
  local byHerb = pariah.config.herbPick ~= false
  local best, key, via, plain, plainKey
  for _, p in ipairs(PLAGUES) do
    if not has(p) and not skipped(p) then
      local own = tonumber(order[p]) or missing
      local k, by = own, nil
      local herb, mates = nil, nil
      if byHerb then herb, mates = herbOf(p) end
      for _, a in ipairs(mates or {}) do
        -- Only a ranked mate counts: an affliction the order does not name tells nothing of when its herb goes.
        local r = a ~= p and has(a) and tonumber(order[a])
        if r and r < k then k, by = r, a .. " (" .. herb .. ")" end
      end
      if not best or k > key or (k == key and p < best) then best, key, via = p, k, by end
      if not plain or own > plainKey or (own == plainKey and p < plain) then plain, plainKey = p, own end
    end
  end
  if not best then return nil, "every plague is up" end
  local why = "cured last by the " .. name
  if byHerb and plain ~= best then
    why = why .. ", by herb: not " .. plain .. ", whose herb he eats sooner"
  elseif via then
    why = why .. ", by herb (its herb goes at " .. via .. ")"
  end
  return best, why
end

--- PAIR ACROSS HERBS (2026-12-18, .claude/classes/pariah.md): the trace's affliction is the moment's first piece, the stung plague
--- its second. JACKAL's asthma and REBBIES are both kelp, so while paralysis is missing the next plague is stung
--- (affliction_tracking_core/007 ataxia_pairRound). Not asked beside SERPENT: bloodroot cures pyramides only after paralysis
--- (AB 2880), so that pair is the deliberate buffer. pariah.config.pairHerbs = false gives the old plague.
--- Returns the plague and the reason of a change (nil: kept).
--- The trace's affliction counts as held only at the rule's own bar (0.70, ataxia_PAIR_PARA_HELD), not haveAff's 0.30: at 0.50
--- the trace may still land it, and rebbies beside it is the pair the rule refuses. All the plagues he lacks are candidates, in the
--- order pickPlague gives them (mycalium and sandfever are both goldenseal: one alternative may be refused too).
--- The solo route (`want` in decide, and pariah.route's loop) never returns SKEIN: the row for it is a function of the table, no solo round reaches it.
local TRACE_AFF = { jackal = "asthma", nest = "weariness", skein = "impatience", scales = "clumsiness", bear = "haemophilia" }
local function heldAtBar(aff)
  if getAffProbabilityV3 and affConfigV3 and affConfigV3.enabled then
    local ok, v = pcall(getAffProbabilityV3, aff)
    if ok and type(v) == "number" then return v >= (ataxia_PAIR_PARA_HELD or 0.7) end
  end
  return has(aff)
end
function pariah.pairPlague(p, logo)
  local first = TRACE_AFF[logo]
  if not (p and first and ataxia_pairRound) or heldAtBar(first) or pariah.config.pairHerbs == false then return p end
  local cands, taken = { p }, { [p] = true }
  for _ = 1, #PLAGUES do
    local other = pariah.pickPlague(taken)
    if not other then break end
    cands[#cands + 1], taken[other] = other, true
  end
  local pick, _, why = ataxia_pairRound("Pariah sting", first, cands)
  return pick or p, why
end

--- What the opponent model says of the SCOURGE route: does he cure haemophilia AND thinned blood before pyramides
--- (the simulator's P.ginsengFirst)? Only from his learned order (source MODEL); the package's order says nothing of him.
--- Returns true/false and a text for the decision row. The kill factor adds KF_GINSENG_FIRST to SCOURGE for it; the
--- route itself does not switch on it (pariah_sim.py --model, fork ADAPTR: no gain, .claude/classes/pariah.md).
local KF_GINSENG_FIRST = 2
function pariah.modelGinsengFirst()
  local O = ataxiaOpponent
  if not (O and O.rank and target) then return false, "no opponent model" end
  local ok, rh, conf, src = pcall(O.rank, target, "haemophilia")
  if not ok or src ~= "MODEL" then return false, "source DEFAULT: his order is not learned" end
  local _, rs = pcall(O.rank, target, "scytherus")
  local _, rp = pcall(O.rank, target, "pyramides")
  local yes = type(rh) == "number" and type(rs) == "number" and type(rp) == "number" and rh < rp and rs < rp
  return yes, string.format("source MODEL conf %.2f: haemophilia %s, thinned blood %s, pyramides %s (1 = cured first)%s",
    tonumber(conf) or 0, tostring(rh), tostring(rs), tostring(rp), yes and ": he eats ginseng first" or "")
end

--- NEST (weariness) against FITNESS: by his class row (pariah.FITNESS_CLASSES), or by what the opponent model saw him do
--- (habit "unused:Fitness": 1 = 30 s of chances and never used, 0 = used). Returns the bool and a reason or nil.
function pariah.fitnessWanted(cls)
  local row = pariah.FITNESS_CLASSES[cls] and true or false
  local O = ataxiaOpponent
  if not (O and O.habit and target) then return row, nil end
  local ok, u = pcall(O.habit, target, "unused:Fitness")
  if not ok then return row, nil end
  if row and u == 1 then
    return false, "no NEST: he had 30 s of chances and never used FITNESS (source MODEL habit unused:Fitness)"
  end
  if not row and u == 0 then
    return true, "NEST: he used FITNESS (source MODEL habit), though the row of " .. tostring(cls) .. " has none"
  end
  return row, nil
end

local function scourgeLast()
  return not has("scytherus") and has("haemophilia") and has("pyramides") and bleed() >= SCOURGE_BLEED
    and not has("shield")
end

--- THE KILL FACTOR (phase 3): the moments from the board to each kill condition, as the simulator counts them
--- (tools/sim/pariah.lua P.killFactor): one moment gives one equilibrium command and one trace, so a route's distance
--- is the larger of its equilibrium pieces and its trace pieces; voyria adds its ACCELERATEs and its death (10 s at the
--- logged 1.73 s a trace). A MODEL of the board, written in the decision row; the ladder below is the sim's choice.
function pariah.killFactor(S, t)
  local alive = chainAlive(S, t)
  local short = math.max(0, SCORPION_LINKS - (alive and S.links or 0))
  local bears = has("haemophilia") and ((bleed() >= SCOURGE_BLEED) and 0 or 1) or 2
  local trS = has("scytherus") and bears or (math.max(bears, short) + 1)
  local scourge = math.max(has("pyramides") and 0 or 1, trS)
  local gf, gfWhy = pariah.modelGinsengFirst()
  if gf then scourge = scourge + KF_GINSENG_FIRST end
  local voy
  if has("voyria") then
    voy = math.max(0, VOYRIA_INCURABLE - (S.accels or 0))
  else
    local lat = t < S.latencyUntil
    local eqV = (S.burrowed and 0 or 1) + math.max(0, LATENCY_PLAGUES - plagueCount()) + (lat and 0 or 1)
    local trV = (lat and S.last == "scorpion" and alive) and 1 or (short + 2)
    voy = math.max(eqV, trV) + VOYRIA_INCURABLE + 6
  end
  return { scourge = scourge, voyria = voy, model = gfWhy }
end

function pariah.scourgeReady()
  return has("scytherus") and has("haemophilia") and has("pyramides") and bleed() >= SCOURGE_BLEED and not has("shield")
end

local function latencyBase(S, t)
  return S.burrowed and plagueCount() >= LATENCY_PLAGUES and t >= S.latencyUntil and not has("shield")
end

-- The board as the group round (pariah/002) reads it: the same session state and the same rules as this round.
function pariah.boardChainAlive(S, t) return chainAlive(S, t) end
function pariah.boardExposed(S, t) return exposedNow(S, t) end
function pariah.boardPlagues() return plagueCount() end
--- LATENCY can go now, with SCORPION in this moment: burrow, three plagues, a chain of 3+ not ending in SCORPION, no
--- LATENCY running, no shield.
function pariah.boardLatencyReady(S, t)
  return latencyBase(S, t) and chainAlive(S, t) and S.links >= SCORPION_LINKS and S.last ~= "scorpion"
end

--------------------------------------------------------------------------------
-- The decision (one moment). Returns { rung, reason, eq = command or nil, trace = command or nil }.
--------------------------------------------------------------------------------

function pariah.decide()
  local S = pariah.session()
  local t = now()
  local cls = ataxia_targetClass and ataxia_targetClass() or ""
  cls = cls:gsub("%s+", ""):gsub("elemental", ""):gsub("lady$", "lord")
  local passive = pariah.PASSIVE_CLASSES[cls]
  local d = { why = {} }
  local fitness, fitWhy = pariah.fitnessWanted(cls)
  if fitWhy then d.why[#d.why + 1] = fitWhy end
  local function eq(cmd, rung, why) d.eq, d.rung, d.reason = cmd, rung, why end
  local exposed = exposedNow(S, t)

  -- The opener: ENSORCELL bloodies the knife and wipes the epitaph (classlead 2021), so only with no chain alive, and
  -- ONCE per target: the line that sets bladePrepared (misc/001, misc/003) is not captured, so the opener counts as
  -- done when the queue says it ran, or QUEUE_WAIT s after the send. Again only after a refusal or a new target.
  local ens = S.ensorcell
  if ens and not ens.ran and t - ens.at < QUEUE_WAIT then
    d.hold = string.format("ENSORCELL queued %.1f s ago: waiting for it to run", t - ens.at)
    return d
  end
  if not ens and not pariah.state.bladePrepared and not chainAlive(S, t) then
    d.trace, d.rung, d.reason = "crux ensorcell " .. target, "ensorcell", "the knife holds no blood and no chain is alive"
    if sandWanted(S, t, d.why) then d.eq = "accursed eternity" end
    return d
  end
  if has("shield") then
    d.rung, d.reason = "fissure", "the target is shielded: FISSURE takes it down and keeps the chain"
    d.trace = "trace fissure " .. target
    if exposed then
      local p = pariah.pickPlague()
      if p then d.eq = "swarm sting " .. p .. " " .. target end
    end
    return d
  end
  if pariah.scourgeReady() then
    eq("swarm scourge pyramides " .. target, "scourge", "thinned blood, haemophilia, pyramides and bleeding "
      .. bleed() .. ": SCOURGE")
    return d
  elseif has("voyria") then
    local n = S.accels or 0
    eq("blood accelerate " .. target, "accelerate", n >= VOYRIA_INCURABLE
      and ("voyria is incurable (" .. n .. " ACCELERATEs): ACCELERATE every moment, as logged (5 of 5)")
      or ("voyria is up, " .. n .. " ACCELERATE so far: incurable from the second (the maintainer, 2026-12-17)"))
  elseif sandWanted(S, t, d.why) then
    -- Sand first (ETERNITY, paid: 2.50 s of equilibrium; the trace waits for it in the queue).
    eq("accursed eternity", "sand", "no sand here: lay it before the trace (kb/CONFLICTS.md #113, live check 263)")
  elseif latencyBase(S, t) and chainAlive(S, t) and S.links >= SCORPION_LINKS
      and S.last ~= "scorpion" then
    eq("swarm latency pyramides", "latency", "burrowed, " .. plagueCount() .. " plagues, chain of " .. S.links
      .. ": LATENCY rides this moment, SCORPION now, SERPENT next")
  elseif exposed then
    local p, why = pariah.pickPlague()
    if not S.burrowed then
      eq("swarm burrow pyramides " .. target, "burrow", "no swarm burrowed: LATENCY needs one")
    elseif p then
      d.plague = p
      eq("swarm sting " .. p .. " " .. target, "sting", why)
    end
  else
    d.why[#d.why + 1] = "no builder: the target is not exposed (a builder would hold the trace)"
  end
  if not has("voyria") then S.accels = 0 end
  if passive then
    d.why[#d.why + 1] = "LATENCY also against " .. cls .. " (passive cure): voyria is incurable after two ACCELERATEs"
  end
  local kf = pariah.killFactor(S, t)
  d.kf = string.format("kill factor: SCOURGE %d, voyria %d moments (%s)", kf.scourge, kf.voyria, tostring(kf.model))

  -- The trace (pressure ladder of F.adaptFinish.want).
  local want, latOn = {}, t < S.latencyUntil
  if scourgeLast() and canFollow(S, t, "scorpion") then want[#want + 1] = "scorpion" end
  if has("haemophilia") and has("pyramides") and bleed() < SCOURGE_BLEED then want[#want + 1] = "bear" end
  if d.rung == "latency" then
    want = { "scorpion" }
  elseif latOn and S.last == "scorpion" and chainAlive(S, t) then
    want = { "serpent" }
  elseif latOn and not has("voyria") then
    want = { "scorpion", "serpent" }
  else
    if not has("haemophilia") then want[#want + 1] = "bear" end
    if has("pyramides") and not has("paralysis") then want[#want + 1] = "serpent" end
    if fitness and not has("weariness") then want[#want + 1] = "nest" end
    if not has("asthma") then want[#want + 1] = "jackal" end
    if not has("paralysis") then want[#want + 1] = "serpent" end
  end
  local logo = pariah.route(S, t, want)
  d.trace = "trace " .. logo .. " " .. target
  if d.rung == "sting" and d.plague then
    local p, why = pariah.pairPlague(d.plague, logo)
    if p ~= d.plague then
      d.plague = p
      eq("swarm sting " .. p .. " " .. target, "sting", "pair across herbs: " .. tostring(why))
    end
  end
  if not d.rung then d.rung, d.reason = "trace", "pressure: " .. logo end
  d.logo = logo
  return d
end

--------------------------------------------------------------------------------
-- Echo and the decision log
--------------------------------------------------------------------------------

--- With both arms out and no VIRULENCE to send, say why the key did nothing: at most once in 3 s,
--- because a held key sends a round on every press. A window on getEpoch(), never `==` (CLAUDE.md, v4.7.469).
local ARMS_ECHO_GAP = 3
function pariah.armsOutEcho()
  local t = getEpoch()
  local last = ataxiaTemp and ataxiaTemp.pariahArmsEchoAt
  if last and t - last < ARMS_ECHO_GAP then return end
  if ataxiaTemp then ataxiaTemp.pariahArmsEchoAt = t end
  local why = pariah.state.virulenceTimer and "virulence is on its 10 s delay"
    or "virulence needs 3 of rebbies, sandfever, flushings, pyramides"
  pariah.echo("Both arms out: no attack sent (" .. why .. ").")
end

-- THE DECISION LOG (misc_scripts/034; docs/plans/decision-log.md, Stage 4b). The pvp frame the key alias
-- opened (a round no key started: a prompt, a timer: opens its own here, as combatQueue does) gets this
-- dispatcher's choice and the options it refused. All of it is a no-op with the log off or no pvp frame on
-- top. THE INVARIANT: a record call never changes a return value, a send or a state.
local wHead, wMine, wRoute = nil, nil, nil

local function wTop()
  local W = ataxiaWhy
  if not (W and W.live and W.live()) then return nil end
  local ok, top = pcall(function() local w = W.state(); return w.stack[#w.stack] end)
  if ok and top == "pvp" then return W end
  return nil
end

local function wOpen(route)
  wHead, wMine, wRoute = type(route) == "table" and route[1] or route, nil, nil
  local W = ataxiaWhy
  if not (W and W.on and W.live and W.open) then return end
  pcall(function()
    if W.on() and not W.live() then W.open("pvp", { press = "other" }) end
  end)
  if wTop() then
    pcall(function()
      local f = ataxiaWhy.state().frames.pvp
      local names = type(route) == "table" and route or { route }
      for _, nm in ipairs(names) do
        if f and f.pick == nm then
          wRoute = nm
          if f.pickWhy then wHead = nm .. ": " .. f.pickWhy end
          break
        end
      end
    end)
  end
end

local function wSkip(name, why, ...)
  local W = wTop()
  if not W then return end
  local n = select("#", ...)
  local args = { ... }
  for i = 1, n do args[i] = tostring(args[i]) end
  W.skip(name, why, unpack(args, 1, n))
end

local function wHold(why, ...)
  local W = wTop()
  if not W then return end
  local n = select("#", ...)
  local args = { ... }
  for i = 1, n do args[i] = tostring(args[i]) end
  W.hold(why, unpack(args, 1, n))
end

-- The pick. A pick another system already made in this frame (combatQueue's) stays; ours then becomes a
-- TAKEN skip, as combatQueue does it.
local function wPick(name, why, ...)
  local W = wTop()
  if not W then return end
  local n = select("#", ...)
  local args = { ... }
  for i = 1, n do args[i] = tostring(args[i]) end
  pcall(function()
    local text = tostring(wHead) .. " | " .. string.format(why, unpack(args, 1, n))
    local f = W.state().frames.pvp
    if f and f.pick and f.pick ~= wRoute and f.pick ~= wMine then
      W.skip(name, "TAKEN: %s", text)
    else
      wMine = name
      W.pick(name, "%s", text)
    end
  end)
end

--------------------------------------------------------------------------------
-- Sending: every command its own server-queue entry
--------------------------------------------------------------------------------

--- combatQueue's prefix ("g body;g gold;stand;..."), split on the separator, with empty pieces dropped.
function pariah.splitPrefix(pre)
  local sep = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  local out = {}
  local s = tostring(pre or "")
  local i = 1
  while i <= #s do
    local j = s:find(sep, i, true)
    local piece = j and s:sub(i, j - 1) or s:sub(i)
    piece = piece:gsub("^%s+", ""):gsub("%s+$", "")
    if piece ~= "" then out[#out + 1] = piece end
    if not j then break end
    i = j + #sep
  end
  return out
end

--- Send a list of commands: the first clears the queue, each other is added. No entry holds a separator.
function pariah.queueAll(cmds)
  for i, cmd in ipairs(cmds) do
    send((i == 1 and "queue addclearfull free " or "queue add free ") .. cmd)
  end
end

--- The bookkeeping after a pariah.decide() moment was SENT, for every round that sends one (this dispatch and the
--- `finish` rung of the group round, pariah/002): the moment that holds the next press, the one ENSORCELL per target,
--- and the ETERNITY send that counts toward the sand cap. A send is not a landing: only these send-side marks.
function pariah.afterSend(d, S, t)
  S = S or pariah.session()
  t = t or now()
  S.moment = { at = t, what = d.rung }
  if d.rung == "ensorcell" then S.ensorcell = { at = t } end
  -- ETERNITY sent: pending until its "Running queued" line (pariah.queueRan) makes the sand ASSUMED and counts the
  -- try. The send itself counts toward the cap, so a line that never comes cannot loop.
  if d.eq == "accursed eternity" then
    local room = roomNum()
    if room then
      S.sandSends[room] = S.sandSends[room] or {}
      table.insert(S.sandSends[room], t)
      S.sandPending = { room = room, at = t }
    end
  end
end

--------------------------------------------------------------------------------
-- Main dispatch (adaptive, no mode argument)
--------------------------------------------------------------------------------

function pariah.dispatch()
  wOpen("pariah.dispatch")
  if reboundHold and reboundHold.gate(pariah.dispatch) then
    wHold("pariah.dispatch: rebound hold (waiting for our rebounding to drop)")
    return
  end
  local pre = pariah.splitPrefix(combatQueue())

  -- Both of OUR arms out (2026-11-13): every Memorium record and the swarm commands need an arm; VIRULENCE states
  -- `Requires arms: 0` (record 2883) and bypasses a shield: it is the one attack left, and it goes alone.
  if ataxia_selfArmsOut and ataxia_selfArmsOut() then
    if pariah.canVirulence() and not pariah.state.virulenceTimer then
      wPick("virulence", "both our arms are out: every other command needs an arm, virulence needs none")
      pre[#pre + 1] = "virulence " .. target
      pariah.queueAll(pre)
    else
      wHold("pariah.dispatch: both our arms are out and virulence is not ready (%s)",
        pariah.state.virulenceTimer and "its 10 s delay is running" or "it needs 3 of rebbies, sandfever, flushings, pyramides")
      pariah.armsOutEcho()
    end
    return
  end

  local S = pariah.session()
  local t = now()
  -- A moment already queued holds its trace behind a spent balance or equilibrium. Another press would send
  -- `queue addclearfull` and wipe it: hold until the trace or a new exposure line clears the moment, or both
  -- balance and equilibrium are back (then nothing is held), or it is stale.
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals or {}
  local down = v.bal == "0" or v.eq == "0"
  if S.moment and down and t - S.moment.at < MOMENT_STALE then
    wHold("pariah.dispatch: the last moment (%s) is still in the queue; a press now would wipe its trace", S.moment.what)
    return
  end
  -- A room change: an ARISE that worked (we left the room it was sent from and see the target) confirms the sand we
  -- projected here; any room change ends a pending ARISE and a pending ETERNITY, and the old room's sand is left behind.
  local r = roomNum()
  if r and S.room and r ~= S.room then
    if S.arise and S.arise.from == S.room and targetIshere ~= false then
      S.sand = { room = r, state = "confirmed", at = t }
    elseif S.sand and S.sand.room ~= r then
      S.sand = nil
    end
    S.arise, S.sandPending = nil, nil
  end
  S.room = r or S.room
  -- The chase (the target left: 637_Target_Left sets dir_left, and combatQueue's prefix walks it). On our sand, project
  -- the sand after him and ARISE to him (AB 2914, 2899) in place of the walk: once per departure, and only on confirmed
  -- sand or assumed sand younger than SAND_ASSUMED. No sight of him ARISE_WAIT s after: walk, and the sand here is no
  -- longer counted (it was never seen, or ARISE did not take).
  if targetIshere == false and dir_left and dir_left ~= "fly" and dir_left ~= "ether" and r then
    local key = tostring(r) .. ":" .. dir_left
    local tried = S.chase and S.chase.key == key
    if tried and t - S.chase.at < ARISE_WAIT then
      wHold("pariah.dispatch: ARISE after %s was sent %.1f s ago; waiting up to %d s before walking", target,
        t - S.chase.at, ARISE_WAIT)
      return
    end
    if tried then
      if S.sand and S.sand.room == r then S.sand.state = "unconfirmed" end
      S.arise = nil  -- the walk brings us to the next room: that room's sand is not ours
      wSkip("arise", "ARISE after %s did not bring us to him in %d s: walking %s", target, ARISE_WAIT, dir_left)
    elseif sandHere(S, t) then
      local keep = {}
      for _, c in ipairs(pre) do if c ~= dir_left then keep[#keep + 1] = c end end
      keep[#keep + 1] = "accursed eternity " .. dir_left
      keep[#keep + 1] = "accursed arise " .. target
      wPick("arise", "the target left %s and we stand on %s sand: ETERNITY %s, then ARISE (once)", dir_left,
        S.sand.state, dir_left)
      pariah.queueAll(keep)
      S.chase = { key = key, at = t }
      S.arise = { from = r, at = t }
      S.moment = { at = t, what = "arise" }
      return
    else
      wSkip("arise", "the target left %s and we stand on no counted sand: combatQueue walks after him", dir_left)
    end
  end

  -- combatQueue's prefix walks after him this press: an ETERNITY queued behind the walk would land in the next room
  -- while we counted it here, so the sand rung waits for the next press.
  S.walking = (targetIshere == false and dir_left) and true or nil
  if S.walking then S.arise = nil end  -- we walk: the next room's sand is not ours
  local d = pariah.decide()
  S.walking = nil
  if d.hold then
    wHold("pariah.dispatch: %s", d.hold)
    return
  end
  for _, w in ipairs(d.why) do wSkip("builder", "%s", w) end
  local cmds = pre
  cmds[#cmds + 1] = "wield left knife"
  cmds[#cmds + 1] = "unwield right"
  if d.eq then cmds[#cmds + 1] = d.eq end
  if d.trace then cmds[#cmds + 1] = d.trace end
  wPick(d.rung, "%s | eq %s, trace %s | chain %s x%s, exposed %s, sand %s, burrowed %s, bleed %s | %s",
    d.reason, tostring(d.eq), tostring(d.trace), tostring(S.last), tostring(S.links), tostring(S.exposed),
    tostring(sandHere(S, t)), tostring(S.burrowed), tostring(bleed()), tostring(d.kf))
  pariah.queueAll(cmds)
  pariah.afterSend(d, S, t)
end

--- `pariah sand on|off`, and `pariah sand` alone for the status line.
function pariah.sandCommand(arg)
  if arg == "on" then pariah.config.sand = true elseif arg == "off" then pariah.config.sand = false end
  if arg == "on" or arg == "off" then ataxia_keepSetting("pariah.config.sand") end
  local S = pariah.session()
  local t = now()
  pariah.echo(string.format("Sand (ETERNITY before the trace): %s. Here: %s. Tries in this room in %d s: %d of %d.",
    pariah.config.sand and "on" or "off", sandHere(S, t) and ("sand (" .. S.sand.state .. ")") or "no sand",
    SAND_TRY_WINDOW, sandTries(S, t),
    SAND_TRIES))
end

-- Backward-compat wrappers (both call the same adaptive dispatch)
function levipariahlatencytest() pariah.dispatch() end
function levipariahscourgetest() pariah.dispatch() end
