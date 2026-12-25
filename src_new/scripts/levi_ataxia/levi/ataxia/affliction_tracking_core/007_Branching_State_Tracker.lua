--[[mudlet
type: script
name: Branching State Tracker
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Affliction Tracking Core
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Affliction Tracking V3 - Branching State Tracker
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Affliction Tracking V3
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    Affliction Tracking V3 - Branching State Tracker

    Probability-based affliction tracking using branching states.

    Mental Model:
    - States BRANCH when ambiguous cures happen (splits into possibilities)
    - States COLLAPSE when verification signals arrive (impossible branches eliminated)

    Like quantum superposition - the target's affliction state exists in multiple
    possible branches until "observed" via smoke/fumble/etc.

    Data Structure:
    afflictionStatesV3 = {
        {affs = {asthma=true, paralysis=true}, prob = 0.5},
        {affs = {paralysis=true}, prob = 0.5},
    }

    Toggle: affConfigV3.enabled = true/false
]]--

-- ============================================
-- DATA STRUCTURES
-- ============================================

-- Primary state table: list of possible world states with probabilities
afflictionStatesV3 = afflictionStatesV3 or {
    {affs = {}, prob = 1.0}  -- Start with empty state at 100%
}

-- Configuration
affConfigV3 = affConfigV3 or {
    enabled = true,
    minProbability = 0.01,  -- Prune branches below 1%
    debugEcho = true,       -- Show debug messages
}
-- Max branches to track. pruneStatesV3 cuts at this count with table.sort, which orders equal
-- branches arbitrarily, so a cut through branches that tie picks arbitrary survivors. At 50 that
-- reached boards a fight can build: ten afflictions after three cures (Dragonheal, or three trees)
-- is C(10,3) = 120 branches at 1/120, and the first 50 read anorexia 0.90, asthma 0.56, slickness
-- 0.98 where each is 0.70. Eight and nine afflictions (56 and 84) were skewed the same way, and a
-- fourth tree over ten took 0.60 readings to 1.00 and 0.17. 300 holds those boards whole, so they
-- read exact. At the cap a tree took about 10 ms in Lua 5.1; a passive trims to it between cures
-- (008). A board past 300 branches (a fourth cure over thirteen) is still cut this way.
-- Set outside the table: `X = X or {...}` keeps the old table when a package reload runs in a
-- session that is already up, so a default inside it would wait for a restart.
affConfigV3.maxStates = 300

-- Simple boolean tracking for non-branching affs (limbs, prone, stun, etc.)
simpleAffsV3 = simpleAffsV3 or {}

-- Cache for O(1) probability lookups
-- Updated whenever states change via rebuildCacheV3()
affCacheV3 = affCacheV3 or {}

-- What V3 held at its last sync into tAffs, aff -> probability (syncToOldSystemV3, v4.7.420). The
-- sync clears in tAffs what is in here and nowhere in V3 now, and what was at 30% or more here and is
-- under it now. Local, so a test load starts clean. Seeded the way getAllAffProbabilitiesV3 builds
-- it, from the two tables above, which a reload keeps: a reload mid-fight still knows what tAffs was
-- told.
local heldAtSyncV3 = {}
for aff, prob in pairs(affCacheV3) do heldAtSyncV3[aff] = prob end
for aff in pairs(simpleAffsV3) do heldAtSyncV3[aff] = 1.0 end

-- Afflictions that use simple tracking (don't contribute to state explosion)
simpleTrackAffsV3 = {
    -- Limb damage
    "brokenleftleg", "brokenrightleg", "brokenleftarm", "brokenrightarm",
    "damagedleftleg", "damagedrightleg", "damagedleftarm", "damagedrightarm",
    "mangledleftleg", "mangledrightleg", "mangledleftarm", "mangledrightarm",
    "mutilatedleftleg", "mutilatedrightleg", "mutilatedleftarm", "mutilatedrightarm",
    -- Status effects
    "prone", "stun", "unconscious", "sleeping",
    -- Defenses/states
    "blindness", "deafness", "rebounding", "shield",
}

-- Convert to lookup table for O(1) checks
local simpleTrackLookup = {}
for _, aff in ipairs(simpleTrackAffsV3) do
    simpleTrackLookup[aff] = true
end

-- Burning level tracking (1-5, 0 = not burning)
-- Mending body only cures burning at level 1; higher levels persist through body cure
targetBurningLevelV3 = targetBurningLevelV3 or 0

-- Venom expansion: compound venoms that apply multiple constituent afflictions
-- Note: epseth/epteth removed — they break a SINGLE limb (determined by game
-- output), so limb damage triggers handle them directly, not venom expansion.
-- v4.7.416: "sicken" is no longer here. It gave BOTH afflictions, but SICKEN gives one: manaleech, then
-- slickness once manaleech is up (an Apostate's own commands, Mystor's log 2026-10-11). applyAffV3
-- resolves it below, the way trigger 462 does.
local venomExpansionV3 = {
}

-- Affliction last-confirmed timestamps for staleness pruning
affLastConfirmedV3 = affLastConfirmedV3 or {}

-- Target defense tracking (caloric, rebounding, shield, insomnia, etc.)
targetDefensesV3 = targetDefensesV3 or {}

-- V3 cure tables (fallback if curingTable doesn't have an entry)
-- NOTE: getCurableAffs reads the global curingTable FIRST (curing/
-- 002_Wide_Groups.lua), so for every herb it lists, this row is never read;
-- only bloodroot is live here. Both are kept matching the game's WHATCURES
-- output (v4.7.371) so neither can mask the other.
curingTableV3 = {
    kelp = {"parasite", "weariness", "asthma", "healthleech", "clumsiness", "sensitivity", "rebbies"},
    ginseng = {"flushings", "lethargy", "haemophilia", "addiction", "nausea", "scytherus", "darkshade", "unweavingbody"},
    goldenseal = {"depression", "sandfever", "stupidity", "epilepsy", "dizziness", "dissonance", "shyness", "impatience", "fulminated", "unweavingmind", "shadowmadness", "mycalium"},
    ash = {"confusion", "hypersomnia", "hallucinations", "paranoia", "dementia", "crescendo"},
    lobelia = {"fratricide", "recklessness", "vertigo", "spiritburn", "tenderskin", "loneliness", "claustrophobia", "masochism", "agoraphobia", "guilt", "horror", "hypochondria", "whisperingmadness"},
    bellwort = {"timeloop", "justice", "retribution", "lovers", "peace", "pacified", "generosity", "indifference", "diminished", "pyre", "stridulating"},
    bloodroot = {"paralysis", "slickness", "pyramides"},
}

-- WHICH affliction one eat takes is RANDOM among the eaten herb's afflictions on the eater, not the
-- list order and not the curing priority (kb/afflictions/README.md, section 3; kb/CONFLICTS.md #107):
-- our own ferrum eats over lethargy + nausea cured nausea 17 and lethargy 14 (tools/cure_random_measure.py,
-- OURS), and the maintainer, 2026-12-16: "curing is RNG when you have more than one affliction in that
-- same category". The priority decides WHICH herb he eats, not what it cures. So onHerbCureV3 splits each
-- branch evenly over its candidates. Until then the candidates were weighted 4/2/1 by list position, and
-- fratricide was a "cure-last" entry (herbCureLastV3, from our own priority 25 as a guess at his); both
-- were the order the game does not use, and both are gone.

-- V3 smoke cure table. One table covers
-- both pipes: elm (aeon, dazed, deadening, earworm, tension, unweavingspirit)
-- and valerian (disloyalty, hellsight, manaleech, slickness) -- the smoke
-- trigger does not say which herb was smoked. dazed/earworm added v4.7.371.
-- One smoke takes one of them in TWO steps (onSmokeCureV3, smokeWeightsV3). Which PIPE he smokes is his
-- choice (his priority, which we do not know): the branch is split evenly over the pipes that hold a
-- candidate. Inside one pipe the cure is random, as in a herb: split evenly again. Not measured: in our own
-- records we never held two of one pipe's afflictions at a smoke (tools/cure_random_measure.py has the smoke
-- rows, n=0 on 2026-12-16), so the herb rule is applied inside a pipe. UNVERIFIED until the tool shows a row.
-- No "disfigurement": it is the OLD NAME of disloyalty (`affliction show disfigurement` answers
-- "Disloyalty", v4.7.399). v4.7.396 added it here as a separate affliction; the real fault was
-- the Serpent offense recording the old name, now fixed at the source (serpent/002).
smokeCureTableV3 = {"aeon", "deadening", "hellsight", "tension", "disloyalty", "manaleech", "slickness", "unweavingspirit", "dazed", "earworm"}
-- Which pipe cures each (kb/afflictions/afflictions.json, "smoke elm" / "smoke valerian"; cinnabar and realgar
-- are the minerals of the same pipes).
smokePipeOfV3 = {
    aeon = "elm", dazed = "elm", deadening = "elm", earworm = "elm", tension = "elm", unweavingspirit = "elm",
    disloyalty = "valerian", hellsight = "valerian", manaleech = "valerian", slickness = "valerian",
}

-- V3 salve cure tables (by body part)
-- Applying salve always proves slickness absent, then cures one affliction from the list
-- Slickness excluded since it's handled by collapse
-- What one salve application at each spot can cure (v4.7.404). The game's application line names
-- the SPOT but not the SALVE, so each list is every affliction the game says a salve at that spot
-- cures (live WHATCURES / AFFLICTION SHOW, kb/afflictions/afflictions.json), whatever the salve.
-- ORDER IS A WEIGHT (computeSalveWeightsV3 favours earlier entries), so each list is sorted by our
-- own curing priority -- the best guess at the target's. Unlike an eat, a salve is NOT random: in our
-- own records every application over two afflictions of one salve took the same one (mending to legs,
-- both broken: the left 76 of 76; arms: the left 50 of 50; epidermal to head: slashedthroat 22 of 22
-- beside blindness and deafness; OURS, tools/cure_random_measure.py, 2026-12-16). 
-- That is UNVERIFIED for V3's salve draws: the rows are limb mending (V3's limb list is empty; the limb triggers own it) and epidermal to the head beside blindness and deafness (left out of V3's head list), so no V3 multi-candidate salve draw was measured.
-- The order weights are kept. Rebuilt from the game's data; the old
-- lists cured frostbite and selarnia on the wrong spot, listed `scalded` (it wears off) and
-- `epidermal` (a salve), and counted `bloodfire` as a candidate when it is a PROOF: bloodfire
-- makes applying impossible, so any application proves it absent (the triggers erase it outright,
-- like slickness). Deliberately NOT listed, because the triggers own them with their own timing:
--   body: hypothermia, calcifiedtorso (393's delayed restoration)
--   head: damagedhead, mangledhead, crushedthroat (392); blindness, deafness (kept as defences)
--   limbs: broken/damaged/mangled limbs (395 -> target_appliedTo)
-- `torso` was never read by anything (393 does not call onSalveCureV3) and is gone.
salveCureTableV3 = {
    body = {"heartseed", "anorexia", "itching", "internalbleeding", "burning", "mildtrauma", "serioustrauma", "selarnia"},
    skin = {"frostbite", "frozen", "shivering", "nocaloric"},
    head = {"calcifiedskull", "dazzled", "concussion", "tonguetied", "stuttering", "laceratedthroat", "slashedthroat"},
    limbs = {},
}

-- The share of a branch that a probable salve bluff leaves alone. In all logs (2026-12-02) 16 rows
-- came inside a restoration and were bluffs, and none was real (kb/afflictions/cure-channels.md).
-- Only three people made them, and our picture of the target's limbs can be wrong, so not 1.
salveBluffShareV3 = 0.9

-- Helper to get curable afflictions for a herb
local function getCurableAffs(herb)
    -- Check main curingTable first
    if curingTable and curingTable[herb] then
        return curingTable[herb]
    end
    -- Fall back to V3 table
    if curingTableV3[herb] then
        return curingTableV3[herb]
    end
    -- Fall back to V2 cure lists
    local v2List = _G[herb .. "CurableAffsV2"]
    if v2List then
        return v2List
    end
    return nil
end

-- PAIR ACROSS HERBS (the maintainer, 2026-12-17, kb/mechanics/foundations.md "Pair across herbs"). One eat takes ONE
-- held affliction of the eaten herb at random (kb/CONFLICTS.md #107), so a round that gives two afflictions of one herb
-- leaves a coin toss over which one stays: "asthma and clumsiness, they eat kelp, 50/50 to move onto the next logic".
-- Two herbs: his next eat is known and the other piece certainly stays. ataxia_herbOf names the herb an EAT of the
-- affliction uses (curingTable first, then curingTableV3: both kept to the game's WHATCURES output); nil for an
-- affliction no herb cures (anorexia: salve or focus; a smoke-only one; voyria: a sip). ataxia_herbPairOk says whether
-- the second piece of a round may go beside the first. tools/check_herb_pairs.py is the gate for the static pairs.
function ataxia_herbOf(aff)
    if type(aff) ~= "string" then return nil end
    for _, tbl in ipairs({ curingTable or {}, curingTableV3 }) do
        for herb, list in pairs(tbl) do
            for _, a in ipairs(list) do
                if a == aff then return herb end
            end
        end
    end
    return nil
end

-- The lock pieces. A round may not hold a lock piece beside another affliction of its herb, in EITHER slot: after the
-- DSTAB he holds the same pair whichever slot carried which (`xentio kalmia` and `kalmia xentio` are the same coin toss;
-- the review of 2026-12-17, finding 1). And the maintainer of 2026-11-08: "Sending Asthma Weariness you now have to try and
-- figure out if they have asthma or weariness when they eat kelp". Two afflictions of one herb with NO lock piece are a
-- deliberate buffer (the kelp stack before asthma, xentio + vernalius; the ginseng stack before darkshade). Against a
-- FITNESS class asthma + weariness is the one sanctioned same-herb pair (o.fitness, "fitness"), and with o.wearinessLock
-- weariness is a lock piece there too (it shuts FITNESS, asthma's other cure).
-- o.paraHeld (THE STACK AROUND A LOCK PIECE, a variant the caller chooses): while paralysis is held, a lock piece may go
-- beside a NON-lock affliction of its herb (kalmia + vernalius, kalmia + xentio), either slot; never two lock pieces of one
-- herb, and never while paralysis is missing ("never in place of paralysis"). The Serpent simulator lost up to 22 points
-- of kill share without it against a victim who eats kelp first (MODEL, UNCHECKED; .claude/classes/serpent.md, "Pair across
-- herbs"). The PM decides with the maintainer which one ships: `srroutes pair strict` is the variant without it.
ataxia_PAIR_LOCK = { paralysis = true, asthma = true, slickness = true, impatience = true, anorexia = true }

local function pairLock(aff, o)
    return ataxia_PAIR_LOCK[aff] or (o and o.fitness and o.wearinessLock and aff == "weariness") or false
end

--- May `second` go in the same round as `first` (the first slot's piece)? Returns ok, and the kind: "cross" (other herbs,
--- or one has no herb), "paralysis" (the candidate is paralysis, which is never moved: "never in place of paralysis"),
--- "fitness" (o.fitness: asthma and weariness on a FITNESS class, in either order: the maintainer's "weariness before
--- asthma" of 2026-12-16), "buffer" (one herb, neither a lock piece), "stack" (o.paraHeld: a lock piece and a non-lock
--- piece of its herb while paralysis is held), or false and why (one herb, a lock piece in it).
function ataxia_herbPairOk(first, second, o)
    if not first or not second or first == second then return true, "cross" end
    if second == "paralysis" then return true, "paralysis" end
    if o and o.fitness and ((first == "weariness" and second == "asthma") or (first == "asthma" and second == "weariness")) then
        return true, "fitness"
    end
    local h1, h2 = ataxia_herbOf(first), ataxia_herbOf(second)
    if not h1 or not h2 or h1 ~= h2 then return true, "cross" end
    if not pairLock(first, o) and not pairLock(second, o) then return true, "buffer" end
    if o and o.paraHeld and not (pairLock(first, o) and pairLock(second, o)) then return true, "stack" end
    local lock = pairLock(second, o) and second or first
    return false, lock .. " is a lock piece, and " .. first .. " and " .. second .. " share the herb " .. h1
end

--- Does he cure `a` before `b`? His learned order while the opponent model is confident (ataxiaOpponent.rank, source
--- MODEL, for both), else our package's priorities (ataxia_defaultCuringPrios: the best guess, not his order). nil when
--- neither source ranks both.
function ataxia_curedBefore(a, b)
    if ataxiaOpponent and ataxiaOpponent.rank and type(target) == "string" and target ~= "" then
        local okA, ra, _, sa = pcall(ataxiaOpponent.rank, target, a)
        local okB, rb, _, sb = pcall(ataxiaOpponent.rank, target, b)
        if okA and okB and sa == "MODEL" and sb == "MODEL" and tonumber(ra) and tonumber(rb) then
            return tonumber(ra) < tonumber(rb)
        end
    end
    if ataxia_defaultCuringPrios then
        local ok, p = pcall(ataxia_defaultCuringPrios)
        if ok and type(p) == "table" and tonumber(p[a]) and tonumber(p[b]) then return tonumber(p[a]) < tonumber(p[b]) end
    end
    return nil
end

--- A REPLACEMENT second piece from an ordered list of candidates, for a pick the rule refused (each candidate a venom,
--- curse or affliction; affOf maps one to its affliction, nil = itself; before(a, b) = he cures a before b, default
--- ataxia_curedBefore; o = { fitness = a FITNESS class, useful = { aff = true } (his class venom's affliction, a blocker of
--- his class cure), smokeShut = asthma held or landing now, wearinessLock, paraHeld: ataxia_herbPairOk }). The passes:
---   1 "paralysis" or "fitness": paralysis anywhere in the list (never moved), else asthma + weariness on a FITNESS class;
---   2 "soak": a piece on ANOTHER herb that he eats BEFORE the first piece and that advances the lock (a lock piece, or
---     o.useful), so his next eat goes on it and the first piece certainly stays ("you KNOW they will eat paralysis").
---     A filler never soaks (the review, finding 3: xentio soaked every round against a kelp-first eater and the stack
---     never grew). Slickness soaks only while his smoke is shut (o.smokeShut): else he smokes it, no eat;
---   3 "buffer": an affliction of the first piece's herb, with no lock piece in the pair (the stack);
---   4 "cross": any other piece on another herb.
--- nil: every candidate is a coin toss. Returns the candidate and the kind.
function ataxia_pairPick(firstAff, cands, affOf, before, o)
    before = before or ataxia_curedBefore
    o = o or {}
    local function aff(c) return (affOf and affOf(c)) or c end
    local fit, soak, buffer, cross
    for _, c in ipairs(cands or {}) do
        local a = aff(c)
        if a and a ~= firstAff then
            local ok, kind = ataxia_herbPairOk(firstAff, a, o)
            if kind == "paralysis" then return c, "paralysis" end
            if kind == "fitness" then
                fit = fit or c
            elseif ok and kind == "cross" then
                local advances = pairLock(a, o) or (o.useful and o.useful[a])
                local eaten = ataxia_herbOf(a) and (a ~= "slickness" or o.smokeShut)
                if not soak and advances and eaten and firstAff and before(a, firstAff) == true then soak = c end
                cross = cross or c
            elseif ok and (kind == "buffer" or kind == "stack") then
                buffer = buffer or c
            end
        end
    end
    if fit then return fit, "fitness" end
    if soak then return soak, "soak" end
    if buffer then return buffer, "buffer" end
    if cross then return cross, "cross" end
    return nil
end

--- The second piece of a round: the caller's own pick (the first candidate that is not the first piece) while the rule
--- allows it, else ataxia_pairPick's replacement. The rule changes a round only where it is a coin toss, so the class
--- venom and the caller's order keep slot 2 otherwise. Returns the piece, its kind ("kept", or pairPick's), and when no
--- candidate is allowed the caller's pick with the kind "coin" (the caller says so in its decision log: no silence).
--- KNOWN GAP (the re-review of 2026-12-17, New 2): that "coin" fallback is the old pick, so it CAN be two lock pieces of one
--- herb, `curare gecko` (paralysis + slickness on bloodroot), when gecko is the only candidate and the caller has no last
--- resort (the Serpent's is curare itself; engineVenom and the old group chain pass none). It is logged, and it is what the
--- round sent before this rule; a non-herb filler in its place is not built.
function ataxia_pairSecond(firstAff, cands, affOf, before, o)
    local function aff(c) return (affOf and affOf(c)) or c end
    local default
    for _, c in ipairs(cands or {}) do
        if aff(c) ~= firstAff then default = c break end
    end
    if default and ataxia_herbPairOk(firstAff, aff(default), o) then return default, "kept" end
    local pick, kind = ataxia_pairPick(firstAff, cands, affOf, before, o)
    if pick then return pick, kind end
    if default then return default, "coin" end
    return nil
end

--- THE RULE FOR THE OTHER CLASSES (2026-12-18; which slots ask it, and which do not and why: kb/mechanics/foundations.md,
--- "Pair across herbs", the census). The Serpent and the Apostate build their own options; the Shaman, Pariah,
--- Depthswalker and Psion ask these two. ataxia_pairOpts: the options of ataxia_pairSecond beside `firstAff`, read from the live
--- target: V3, his class against ataxiaGroupLock.FITNESS (ataxia/012), his class blocker (getLockingAffliction). paraHeld asks paralysis at the lock's own
--- bar, 0.70, not haveAff's 0.30 (the re-review of 2026-12-17, New 1): at 0.5 the stack may not open.
ataxia_PAIR_PARA_HELD = 0.7
local function liveProb(aff)
    if getAffProbabilityV3 and affConfigV3 and affConfigV3.enabled then
        local ok, p = pcall(getAffProbabilityV3, aff)
        if ok and type(p) == "number" then return p end
    end
    if haveAff then return haveAff(aff) and 1 or 0 end
    return (tAffs and tAffs[aff]) and 1 or 0
end

function ataxia_pairOpts(firstAff)
    local prob, blocker = liveProb, nil
    local c = ataxia_targetClass and ataxia_targetClass()
    if (type(c) ~= "string" or c == "") and ataxiaNDB_getClass and type(target) == "string" then c = ataxiaNDB_getClass(target) end
    local F = ataxiaGroupLock and ataxiaGroupLock.FITNESS
    local fitness = F and type(c) == "string" and c ~= "" and F[c:sub(1, 1):upper() .. c:sub(2)]
    if getLockingAffliction then
        local ok, b = pcall(getLockingAffliction, "name")
        if ok and type(b) == "string" then blocker = b end
    end
    return { fitness = fitness and true or false, useful = blocker and { [blocker] = true } or {},
             smokeShut = firstAff == "asthma" or prob("asthma") >= 0.3,
             paraHeld = prob("paralysis") >= ataxia_PAIR_PARA_HELD }
end

--- The second piece of a round beside `firstAff`, from the caller's ordered candidates (affOf maps one to its affliction):
--- ataxia_pairSecond, with the change said in the decision log. Returns the pick, its kind, and the text of a change (nil when
--- the pick is the caller's own first candidate). Every other pick is said, a "kept" one too (the review of 2026-12-18): a first
--- candidate that gives `firstAff` itself (the Psion's vapours beside DEATHBLOW's asthma) is dropped ON PURPOSE, as the same
--- affliction twice is a waste, and the row says so. A round with no allowed piece keeps the old pick and says "coin toss": no
--- silence. `label` names the class round in the log. The record never changes the pick (a fault in the log is swallowed).
function ataxia_pairRound(label, firstAff, cands, affOf)
    local function aff(c) return (affOf and affOf(c)) or c end
    local pick, kind = ataxia_pairSecond(firstAff, cands, affOf, nil, ataxia_pairOpts(firstAff))
    if not pick or (kind ~= "coin" and pick == (cands or {})[1]) then return pick, kind, nil end
    local why
    if kind == "coin" then
        why = string.format("no piece the pair rule allows: %s beside %s stays one eat's coin toss", aff(pick), tostring(firstAff))
    elseif aff(cands[1]) == firstAff then
        why = string.format("%s beside %s, not %s: the same affliction twice is a waste", aff(pick), tostring(firstAff), tostring(cands[1]))
    else
        why = string.format("%s beside %s (%s), not %s: they share a herb", aff(pick), tostring(firstAff), kind, aff(cands[1]))
    end
    local W = ataxiaWhy
    if W and W.live and W.state and W.skip then
        pcall(function()
            local st = W.live() and W.state()
            if st and st.stack and st.stack[#st.stack] == "pvp" then W.skip("pair across herbs", "%s: %s", tostring(label), why) end
        end)
    end
    return pick, kind, why
end

-- ============================================
-- UTILITY FUNCTIONS
-- ============================================

-- Shallow copy a table (sufficient for flat affliction sets)
local function copyAffs(affs)
    local copy = {}
    for k, v in pairs(affs) do
        copy[k] = v
    end
    return copy
end

-- Create a unique hash for an affliction set (for deduplication)
function hashAffsV3(affs)
    local sorted = {}
    for aff in pairs(affs) do
        table.insert(sorted, aff)
    end
    table.sort(sorted)
    return table.concat(sorted, "|")
end

-- Echo helper
-- When resetStatesV3 last printed its line (getEpoch); this file's own, never a global (review of f994aa15e, LOW 6).
local resetEchoAt

local function v3Echo(msg)
    if affConfigV3.debugEcho and ataxiaEcho then
        ataxiaEcho("[V3] " .. msg)
    end
end

-- The weights of a SALVE's candidates, in salveCureTableV3's order (our priority, a guess at the
-- target's): 1st=4, 2nd=2, 3rd+=1, normalised. Only the salve uses them: a salve took the same affliction
-- each time in our records (UNVERIFIED for these lists: the note on salveCureTableV3), and the order is his, so not 1/0.
-- An eat and a smoke split evenly (evenWeightsV3): an eat takes one at random (kb/CONFLICTS.md #107).
local function computeSalveWeightsV3(numCandidates)
    local weights = {}
    local total = 0
    for i = 1, numCandidates do
        local w
        if i == 1 then w = 4
        elseif i == 2 then w = 2
        else w = 1
        end
        weights[i] = w
        total = total + w
    end
    -- Normalize
    for i = 1, numCandidates do
        weights[i] = weights[i] / total
    end
    return weights
end

-- Even weights: one eat (or smoke) takes one of its candidates at random.
local function evenWeightsV3(numCandidates)
    local weights = {}
    for i = 1, numCandidates do weights[i] = 1 / numCandidates end
    return weights
end

-- A smoke's weights: even over the pipes that hold a candidate (his choice of pipe, unknown), then even
-- inside the pipe (random, like a herb). elm x2 + valerian x1 gives 1/4, 1/4, 1/2.
function smokeWeightsV3(candidates)
    local per, pipes = {}, 0
    for _, aff in ipairs(candidates) do
        local pipe = smokePipeOfV3[aff] or aff
        if not per[pipe] then pipes = pipes + 1; per[pipe] = 0 end
        per[pipe] = per[pipe] + 1
    end
    local weights = {}
    for i, aff in ipairs(candidates) do
        weights[i] = 1 / (pipes * per[smokePipeOfV3[aff] or aff])
    end
    return weights
end

-- ============================================
-- CORE OPERATIONS
-- ============================================

-- Add affliction to ALL branches (we definitely inflicted it)
function applyAffV3(aff)
    if not aff then return end
    if aff == "sicken" then
        aff = (tAffs and tAffs.manaleech) and "slickness" or "manaleech"
    end

    -- Venom expansion: compound venoms apply all constituent afflictions
    local expansion = expandVenomV3(aff)
    if expansion then
        for _, constituentAff in ipairs(expansion) do
            applyAffV3(constituentAff)
        end
        return
    end

    -- Frozen/caloric/shivering interaction chain
    if aff == "frozen" then
        applyFrozenInteractionV3()
        return
    end

    -- Burning level tracking (increment on each application, cap at 5)
    if aff == "burning" then
        targetBurningLevelV3 = math.min(targetBurningLevelV3 + 1, 5)
    end

    -- Affliction-defense interactions
    if aff == "sensitivity" then setTargetDefenseV3("deafness", false) end
    if aff == "transfixation" then setTargetDefenseV3("blindness", false) end
    if aff == "sleep" then setTargetDefenseV3("insomnia", false) end

    -- Check if this is a simple-tracked affliction
    if simpleTrackLookup[aff] then
        simpleAffsV3[aff] = true
        syncToOldSystemV3()
        return
    end

    -- Add to all branches
    for _, state in ipairs(afflictionStatesV3) do
        state.affs[aff] = true
    end
    local cures = ataxiaTemp and ataxiaTemp.tarCuresV3
    if cures then cures[#cures].since[aff] = true end   -- it landed after his last cure (ataxia_lateCallV3, ataxia/001)

    -- Update last-confirmed timestamp
    affLastConfirmedV3[aff] = getEpoch()

    deduplicateStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()
end

-- Expand compound venoms to constituent afflictions
-- Returns expansion table or nil if not a compound venom
function expandVenomV3(venom)
    return venomExpansionV3[venom]
end

-- Frozen/caloric/shivering interaction chain
-- If target has caloric defense: frozen strips caloric (don't add frozen)
-- If target doesn't have caloric: add shivering first time, frozen second time
function applyFrozenInteractionV3()
    if hasTargetDefenseV3("caloric") then
        -- Frozen strips caloric defense, doesn't actually apply frozen
        setTargetDefenseV3("caloric", false)
        v3Echo("Frozen stripped caloric defense")
        return
    end

    -- No caloric: shivering first, then frozen
    local hasShivering = getAffProbabilityV3("shivering") >= 0.3
    if not hasShivering then
        -- First application without caloric: apply shivering
        for _, state in ipairs(afflictionStatesV3) do
            state.affs["shivering"] = true
        end
        affLastConfirmedV3["shivering"] = getEpoch()
        v3Echo("Applied shivering (no caloric)")
    else
        -- Already shivering: apply frozen
        for _, state in ipairs(afflictionStatesV3) do
            state.affs["frozen"] = true
        end
        affLastConfirmedV3["frozen"] = getEpoch()
        v3Echo("Applied frozen (already shivering)")
    end

    deduplicateStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()
end

-- Get current burning level (0-5)
function getBurningLevelV3()
    return targetBurningLevelV3
end

-- One stack of the target's fire went out (general/025, the "diminish somewhat" line). Nothing lowered the
-- level before, so from the second burn on it stood until the next target. Never to 0: the last one is cured
-- by the salve itself (onSalveCureV3 at level 1), or by an erase (removeAffV3).
function lowerBurningLevelV3()
    if targetBurningLevelV3 > 1 then targetBurningLevelV3 = targetBurningLevelV3 - 1 end
end

-- Reset burning level to 0
function resetBurningLevelV3()
    targetBurningLevelV3 = 0
end

-- Target defense tracking
function setTargetDefenseV3(defense, active)
    targetDefensesV3[defense] = active and true or nil
    -- Note: rebounding, shield, and curseward are independent defenses in Achaea.
    -- Stripping one does NOT strip the others.
end

function hasTargetDefenseV3(defense)
    return targetDefensesV3[defense] == true
end

function resetTargetDefensesV3()
    targetDefensesV3 = {}
end

-- Remove affliction from ALL branches (definite cure - we saw the message)
function removeAffV3(aff)
    if not aff then return end
    -- Check simple tracking
    if simpleTrackLookup[aff] then
        simpleAffsV3[aff] = nil
        syncToOldSystemV3()
        return
    end

    if aff == "burning" then resetBurningLevelV3() end

    -- Remove from all branches
    for _, state in ipairs(afflictionStatesV3) do
        state.affs[aff] = nil
    end
    deduplicateStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()
end

-- ============================================
-- BRANCHING (Ambiguous Cure Handler)
-- ============================================

-- HIS LAST EAT (2026-12-18): which herb our target ate, and when, stamped on his eat line before any branch changes.
-- The Apostate's LOCK/MENTAL loop reads it (apostate.route: his goldenseal eat ends the MENTAL route). The live cure
-- order is ataxiaOpponent's (ataxia/014); the older vote set that this place wrote until 2026-12-18
-- (ataxiaTemp.opponentVotes, ataxia_cureOrderObserve) is gone: it shared a vote inside one herb, where the game's draw
-- is random (kb/CONFLICTS.md #107), and its one reader (apostate.curedBefore) now reads the model.
-- ataxiaTemp.tarLastEat is the last one; ataxiaTemp.tarEats keeps the last TAR_EATS_KEEP with their times (review
-- 2026-12-17: one slot lost a goldenseal eat that another herb followed before the next dispatch read it).
local TAR_EATS_KEEP = 8
function ataxia_noteTargetEat(herb)
    if type(target) ~= "string" or type(herb) ~= "string" then return end
    ataxiaTemp = ataxiaTemp or {}
    local e = { herb = herb, at = getEpoch(), who = target:lower() }
    ataxiaTemp.tarLastEat = e
    local list = ataxiaTemp.tarEats
    if type(list) ~= "table" then list = {}; ataxiaTemp.tarEats = list end
    list[#list + 1] = e
    while #list > TAR_EATS_KEEP do table.remove(list, 1) end
end

-- Handle herb cure - this is where branching happens
function onHerbCureV3(herb)

    -- Get the list of afflictions this herb can cure
    local curableAffs = getCurableAffs(herb)
    if not curableAffs then
        v3Echo(herb .. " eaten - no cure table found")
        return
    end
    -- His last eat (above): stamped before the eat changes any branch; a fault in it never reaches the cure.
    pcall(ataxia_noteTargetEat, herb)
    if ataxia_noteCureV3 then ataxia_noteCureV3(curableAffs, "anorexia") end   -- for a late party call (ataxia/001)

    local newStates = {}
    local branchCount = 0
    local curedAffs = {}  -- Track unique afflictions that were definitely cured
    local branchedAffs = {}  -- Track unique afflictions that were candidates in branching

    for _, state in ipairs(afflictionStatesV3) do
        -- Find which curable afflictions exist in this branch
        local candidates = {}
        for _, aff in ipairs(curableAffs) do
            if state.affs[aff] then
                table.insert(candidates, aff)
            end
        end

        if #candidates == 0 then
            -- No curable affs in this branch - state unchanged
            table.insert(newStates, state)
        elseif #candidates == 1 then
            -- Only one candidate - definitely cured
            state.affs[candidates[1]] = nil
            table.insert(newStates, state)
            curedAffs[candidates[1]] = true  -- Track it, don't echo yet
        else
            -- Multiple candidates - BRANCH, evenly: the eat takes one of them at random
            local weights = evenWeightsV3(#candidates)
            for idx, aff in ipairs(candidates) do
                local branch = {affs = copyAffs(state.affs), prob = state.prob * weights[idx]}
                branch.affs[aff] = nil
                table.insert(newStates, branch)
                branchedAffs[aff] = true  -- Track branched candidates
            end
            branchCount = branchCount + #candidates - 1
        end
    end

    afflictionStatesV3 = newStates
    deduplicateStatesV3()
    pruneStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()

    -- Print consolidated summary
    local curedList = {}
    for aff, _ in pairs(curedAffs) do
        table.insert(curedList, aff)
    end

    local branchedList = {}
    for aff, _ in pairs(branchedAffs) do
        table.insert(branchedList, aff)
    end

    if branchCount > 0 then
        v3Echo(herb .. " eaten - branched into " .. #afflictionStatesV3 .. " states")
        v3Echo(herb .. " cured: " .. table.concat(branchedList, ", "))
        -- Start negative confirmation for ambiguous cure
        startNegativeConfirmV3("herb", branchedList)
    elseif #curedList > 0 then
        v3Echo(herb .. " cured: " .. table.concat(curedList, ", "))
        -- Definite cure during neg-confirm window = guess was reasonable
        onCureDuringNegativeConfirmV3()
    end

    -- Track target's herb cure balance
    startCureBalanceV3("herb")
end

-- Handle smoke cure - similar to herb cure but uses smoke cure table
-- Also proves asthma is absent (can't smoke with asthma)
function onSmokeCureV3()

    -- First, prove asthma is absent (can't smoke with asthma)
    collapseAffAbsentV3("asthma")

    -- Get the list of smoke-curable afflictions
    local curableAffs = smokeCureTableV3
    if not curableAffs then
        v3Echo("smoked - no smoke cure table found")
        return
    end
    if ataxia_noteCureV3 then ataxia_noteCureV3(curableAffs, "asthma", smokeWeightsV3) end

    local newStates = {}
    local branchCount = 0
    local curedAffs = {}  -- Track unique afflictions that were definitely cured
    local branchedAffs = {}  -- Track unique afflictions that were candidates in branching

    for _, state in ipairs(afflictionStatesV3) do
        -- Find which smoke-curable afflictions exist in this branch
        local candidates = {}
        for _, aff in ipairs(curableAffs) do
            if state.affs[aff] then
                table.insert(candidates, aff)
            end
        end

        if #candidates == 0 then
            -- No smoke-curable affs in this branch - state unchanged
            table.insert(newStates, state)
        elseif #candidates == 1 then
            -- Only one candidate - definitely cured
            state.affs[candidates[1]] = nil
            table.insert(newStates, state)
            curedAffs[candidates[1]] = true
        else
            -- Multiple candidates - BRANCH by pipe, then evenly inside it (see smokeCureTableV3)
            local weights = smokeWeightsV3(candidates)
            for i, aff in ipairs(candidates) do
                local branch = {affs = copyAffs(state.affs), prob = state.prob * weights[i]}
                branch.affs[aff] = nil
                table.insert(newStates, branch)
                branchedAffs[aff] = true
            end
            branchCount = branchCount + #candidates - 1
        end
    end

    afflictionStatesV3 = newStates
    deduplicateStatesV3()
    pruneStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()

    -- Print consolidated summary
    local curedList = {}
    for aff, _ in pairs(curedAffs) do
        table.insert(curedList, aff)
    end

    local branchedList = {}
    for aff, _ in pairs(branchedAffs) do
        table.insert(branchedList, aff)
    end

    if branchCount > 0 then
        v3Echo("smoked - branched into " .. #afflictionStatesV3 .. " states")
        startNegativeConfirmV3("smoke", branchedList)
    elseif #curedList > 0 then
        v3Echo("smoke cured: " .. table.concat(curedList, ", "))
        onCureDuringNegativeConfirmV3()
    end

    -- Track target's pipe smoke balance
    startCureBalanceV3("pipe")
end

-- Handle salve cure - proves slickness absent, then branches for salve-curable affs
-- salveType: "body", "skin", "head", "torso", "limbs"
function onSalveCureV3(salveType)

    -- Applying salve proves slickness is absent
    collapseAffAbsentV3("slickness")

    -- The application is a cure action, so it closes the guess an earlier eat, smoke or apply
    -- left pending, as onTargetApplySalveV3 (008) means to. That one never got to: 391, 392 and
    -- 395 match the line before 396 (Mudlet runs the Groups folder in order) and this function
    -- starts the salve clock, so 396's call read the same application as one on salve balance
    -- and returned. Before the branching below, so a guess this application opens survives.
    killNegativeConfirmV3()

    -- Get the cure list for this salve type
    local curableAffs = salveCureTableV3[salveType]
    if not curableAffs then
        v3Echo(salveType .. " salve applied - no cure table found")
        return
    end

    local newStates = {}
    local branchCount = 0
    local curedAffs = {}
    local branchedAffs = {}

    -- A row inside a restoration we believe in is a bluff that cured nothing (target_salveBluff,
    -- limb_management/007). Not a sure one: the limb damage that we believe in can be wrong. So most
    -- of each branch stays as it is, and only the rest is charged. A wrong "still there" ends at the
    -- target's next eat, smoke or apply, which proves it; a wrong "cured" had no such end.
    local bluff = target_salveBluff ~= nil and target_salveBluff()
    if bluff then
        v3Echo(salveType .. " salve inside a restoration - probably a bluff")
        for _, state in ipairs(afflictionStatesV3) do
            table.insert(newStates, {affs = copyAffs(state.affs), prob = state.prob * salveBluffShareV3})
            state.prob = state.prob * (1 - salveBluffShareV3)
        end
    end

    for _, state in ipairs(afflictionStatesV3) do
        -- Find which salve-curable afflictions exist in this branch
        local candidates = {}
        for _, aff in ipairs(curableAffs) do
            if state.affs[aff] then
                table.insert(candidates, aff)
            elseif simpleAffsV3[aff] then
                table.insert(candidates, aff)
            end
        end

        -- SSC anorexia priority: body mending cures anorexia (via epidermal) first
        -- before other mending-body afflictions like burning/itching/selarnia
        if salveType == "body" and #candidates > 1 then
            for _, aff in ipairs(candidates) do
                if aff == "anorexia" then
                    candidates = {"anorexia"}
                    break
                end
            end
        end

        -- Burning level interaction: mending body only cures burning at level 1
        -- At level 2+, burning persists through body cure (remove from candidates)
        if salveType == "body" and targetBurningLevelV3 > 1 then
            local filtered = {}
            for _, aff in ipairs(candidates) do
                if aff ~= "burning" then
                    table.insert(filtered, aff)
                end
            end
            candidates = filtered
        end

        if #candidates == 0 then
            -- No curable affs in this branch - state unchanged
            table.insert(newStates, state)
        elseif #candidates == 1 then
            -- Only one candidate - definitely cured
            if simpleTrackLookup[candidates[1]] then
                simpleAffsV3[candidates[1]] = nil
            else
                state.affs[candidates[1]] = nil
            end
            -- If burning was cured via body salve, reset burning level
            if candidates[1] == "burning" and salveType == "body" and not bluff then
                resetBurningLevelV3()
            end
            table.insert(newStates, state)
            curedAffs[candidates[1]] = true
        else
            -- Multiple candidates - BRANCH, weighted by the salve list's order (salveCureTableV3)
            local weights = computeSalveWeightsV3(#candidates)
            for idx, aff in ipairs(candidates) do
                local branch = {affs = copyAffs(state.affs), prob = state.prob * weights[idx]}
                if simpleTrackLookup[aff] then
                    -- Simple-tracked affs: remove from simpleAffsV3 in this branch
                    -- (conservative: treat as cured since SSC prioritizes it)
                    simpleAffsV3[aff] = nil
                else
                    branch.affs[aff] = nil
                end
                table.insert(newStates, branch)
                branchedAffs[aff] = true
            end
            branchCount = branchCount + #candidates - 1
        end
    end

    afflictionStatesV3 = newStates
    deduplicateStatesV3()
    pruneStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()

    -- Print consolidated summary
    local curedList = {}
    for aff, _ in pairs(curedAffs) do
        table.insert(curedList, aff)
    end

    local branchedList = {}
    for aff, _ in pairs(branchedAffs) do
        table.insert(branchedList, aff)
    end

    -- When this application was charged: 396 runs next on the same line, and onTargetApplySalveV3
    -- (008) must not read it as a second application on salve balance.
    salveChargedAtV3 = getEpoch()
    -- A bluff starts no salve clock and settles no guess.
    if bluff then return end

    -- Was there a cure of a short salve to make (epidermal, mending)? 393 asks on a body row.
    salveShortV3 = false
    for _, aff in ipairs({"anorexia", "itching", "burning", "selarnia"}) do
        if curedAffs[aff] or branchedAffs[aff] then salveShortV3 = true end
    end

    if branchCount > 0 then
        v3Echo(salveType .. " salve - branched into " .. #afflictionStatesV3 .. " states")
        startNegativeConfirmV3("salve", branchedList)
    elseif #curedList > 0 then
        v3Echo(salveType .. " salve cured: " .. table.concat(curedList, ", "))
        onCureDuringNegativeConfirmV3()
    end

    -- Track target's salve balance (scalded check happens inside)
    startCureBalanceV3("salve")
end

-- ============================================
-- COLLAPSING (Verification Signals)
-- ============================================

-- Collapse branches where affliction is PRESENT (e.g., smoke proves no asthma)
function collapseAffAbsentV3(aff)

    local surviving = {}
    local totalProb = 0
    local collapsed = 0

    for _, state in ipairs(afflictionStatesV3) do
        if not state.affs[aff] then
            table.insert(surviving, state)
            totalProb = totalProb + state.prob
        else
            collapsed = collapsed + 1
        end
    end

    -- Renormalize surviving branches
    if totalProb > 0 and #surviving > 0 then
        for _, state in ipairs(surviving) do
            state.prob = state.prob / totalProb
        end
        afflictionStatesV3 = surviving
        rebuildCacheV3()
        syncToOldSystemV3()
        updateAffDisplayV3()

        if collapsed > 0 then
            v3Echo("Collapsed " .. collapsed .. " branches (proved " .. aff .. " absent)")
        end
    elseif totalProb == 0 then
        -- Contradiction! All branches had the affliction, but signal proves it's absent.
        -- Either that belief was wrong (a cure we did not see) or the signal was (an illusion).
        -- Either way the signal says nothing about the rest, so only this one goes, from every
        -- branch. v4.7.420: this reset to an EMPTY state, so a smoke while asthma was certain
        -- also wiped the paralysis, slickness and anorexia, and the sync (which now clears what V3
        -- stops holding) wiped them from tAffs too.
        v3Echo("WARNING: Contradiction detected for " .. aff .. " - removing it from every branch")
        removeAffV3(aff)
    end
end

-- A line proved aff absent: an apply proves no slickness, a tree no paralysis. Call this BEFORE
-- erasing it. erAff strips aff from each branch, so a branch that held it, which the line has
-- ruled out, keeps its weight with aff taken out. Over asthma, paralysis and slickness, a magnesium
-- eat (paralysis cured 2/3, slickness cured 1/3) and then a tree read slickness and asthma at 1/3
-- each. The tree drops the "slickness cured" branch, so the truth is 1/2 each.
-- Where every branch holds aff, no branch is ruled out and it only comes off, with no WARNING: a
-- target curing an affliction we were sure of is ordinary.
-- cureType, when given, is the action's cure clock (canTargetCureV3): while it runs the tracker
-- calls the line an illusion, so the line proves nothing.
function proveAffAbsentV3(aff, cureType)
    if cureType and not canTargetCureV3(cureType) then return end
    if isAffCertainV3(aff) then
        removeAffV3(aff)
    else
        collapseAffAbsentV3(aff)
    end
end

-- Collapse branches where affliction is ABSENT (e.g., fumble proves clumsiness present)
function collapseAffPresentV3(aff)

    local surviving = {}
    local totalProb = 0
    local collapsed = 0

    for _, state in ipairs(afflictionStatesV3) do
        if state.affs[aff] then
            table.insert(surviving, state)
            totalProb = totalProb + state.prob
        else
            collapsed = collapsed + 1
        end
    end

    -- Renormalize surviving branches
    if totalProb > 0 and #surviving > 0 then
        for _, state in ipairs(surviving) do
            state.prob = state.prob / totalProb
        end
        afflictionStatesV3 = surviving
        rebuildCacheV3()
        syncToOldSystemV3()
        updateAffDisplayV3()

        if collapsed > 0 then
            v3Echo("Collapsed " .. collapsed .. " branches (proved " .. aff .. " present)")
        end
    elseif totalProb == 0 then
        -- Contradiction! No branches had the affliction, but signal proves it's present
        -- Add it to all surviving states (or create new state)
        v3Echo("WARNING: Contradiction detected for " .. aff .. " - adding to all branches")
        for _, state in ipairs(afflictionStatesV3) do
            state.affs[aff] = true
        end
        rebuildCacheV3()
        syncToOldSystemV3()
        updateAffDisplayV3()
    end
end

-- Soft evidence: a sign that makes aff MORE (ratio > 1) or LESS likely, but proves nothing. Each branch
-- that holds aff is weighted by ratio, then all are renormalised (Bayes, with ratio the likelihood ratio
-- P(sign | aff) / P(sign | no aff)). It never adds aff to a branch and never drops one, so a branch the
-- sign cannot settle stays. Where no branch, or every branch, holds aff, nothing changes. Returns true when
-- it changed the weights. First caller: the Apostate's "no smoke within 2.5 s" (apostate/015).
function weighAffV3(aff, ratio)
    if type(ratio) ~= "number" or ratio <= 0 or ratio == 1 then return false end
    local with, total = 0, 0
    for _, state in ipairs(afflictionStatesV3) do
        total = total + state.prob
        if state.affs[aff] then with = with + state.prob end
    end
    if with <= 0 or with >= total then return false end
    local norm = with * ratio + (total - with)
    for _, state in ipairs(afflictionStatesV3) do
        state.prob = (state.affs[aff] and state.prob * ratio or state.prob) / norm * total
    end
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()
    return true
end

-- ============================================
-- QUERIES
-- ============================================

-- Get the probability that target has a specific affliction (O(1) via cache)
function getAffProbabilityV3(aff)
    -- Check simple tracking first
    if simpleAffsV3[aff] then return 1.0 end

    -- O(1) cache lookup
    return affCacheV3[aff] or 0
end

-- Check if target has affliction (with probability threshold)
function haveAffV3(aff, threshold)
    threshold = threshold or 0.3  -- Default: 30% probability
    return getAffProbabilityV3(aff) >= threshold
end

-- True when every branch holds the affliction (or it is simple-tracked): the target certainly
-- has it. Ask this, not getAffProbabilityV3(aff) >= 1.0: the cache sums branch probabilities,
-- and renormalising leaves the sum a few ulps off 1. Over impatience, weariness, asthma,
-- clumsiness, sensitivity, healthleech, paralysis, slickness and parasite, kelp, bloodroot and
-- kelp left impatience in all 24 branches at 0.99999999999999978 (test_v3_core_fixes.lua).
function isAffCertainV3(aff)
    if simpleAffsV3[aff] then return true end
    if #afflictionStatesV3 == 0 then return false end
    for _, state in ipairs(afflictionStatesV3) do
        if not state.affs[aff] then return false end
    end
    return true
end

-- Get probability that target has ALL listed afflictions
function getStateProbabilityV3(affList)
    local prob = 0
    for _, state in ipairs(afflictionStatesV3) do
        local hasAll = true
        for _, aff in ipairs(affList) do
            if not state.affs[aff] and not simpleAffsV3[aff] then
                hasAll = false
                break
            end
        end
        if hasAll then
            prob = prob + state.prob
        end
    end
    return prob
end

-- Get the most likely state (highest probability branch)
function getMostLikelyStateV3()
    local best = nil
    local bestProb = 0
    for _, state in ipairs(afflictionStatesV3) do
        if state.prob > bestProb then
            best = state
            bestProb = state.prob
        end
    end
    return best, bestProb
end

-- Get list of all tracked afflictions with their probabilities
function getAllAffProbabilitiesV3()
    local result = {}

    -- Copy from cache (O(n) where n = unique afflictions, not branches)
    for aff, prob in pairs(affCacheV3) do
        result[aff] = prob
    end

    -- Add simple-tracked afflictions
    for aff in pairs(simpleAffsV3) do
        result[aff] = 1.0
    end

    return result
end

-- ============================================
-- HOUSEKEEPING
-- ============================================

-- Merge states with identical affliction sets
function deduplicateStatesV3()
    local map = {}
    local result = {}

    for _, state in ipairs(afflictionStatesV3) do
        local hash = hashAffsV3(state.affs)
        if map[hash] then
            -- Merge: add probabilities
            map[hash].prob = map[hash].prob + state.prob
        else
            map[hash] = state
            table.insert(result, state)
        end
    end

    afflictionStatesV3 = result
end

-- Remove low-probability states and redistribute probability
function pruneStatesV3()
    local kept = {}
    local prunedProb = 0

    for _, state in ipairs(afflictionStatesV3) do
        if state.prob >= affConfigV3.minProbability then
            table.insert(kept, state)
        else
            prunedProb = prunedProb + state.prob
        end
    end

    -- The floor only trims. With every branch under it, or over 10% of the weight, keep them all;
    -- the cap below takes over if there are too many. Dragonheal (005) over ten afflictions leaves
    -- 120 branches at 1/120, under 0.01, and dropping them all emptied V3 and tAffs, a certain
    -- pinshot too. An aurum eat next split them (4/2/1 until 2026-12-16, even since): 59% of the weight
    -- sat under the floor, and cutting it read asthma 0.00 where it was 0.38 (test_v3_core_fixes.lua).
    if (#kept == 0 or prunedProb > 0.10) and #afflictionStatesV3 > 0 then
        kept = afflictionStatesV3
        prunedProb = 0
    end

    -- Redistribute pruned probability proportionally
    if prunedProb > 0 and #kept > 0 then
        local scale = 1.0 / (1.0 - prunedProb)
        for _, state in ipairs(kept) do
            state.prob = state.prob * scale
        end
        v3Echo("Pruned " .. (#afflictionStatesV3 - #kept) .. " low-probability branches")
    end

    -- Enforce max states limit
    if #kept > affConfigV3.maxStates then
        table.sort(kept, function(a, b) return a.prob > b.prob end)
        local overflow = {}
        local overflowProb = 0
        for i = affConfigV3.maxStates + 1, #kept do
            overflowProb = overflowProb + kept[i].prob
            table.insert(overflow, kept[i])
        end

        kept = {unpack(kept, 1, affConfigV3.maxStates)}

        -- Redistribute overflow probability
        if overflowProb > 0 then
            local scale = 1.0 / (1.0 - overflowProb)
            for _, state in ipairs(kept) do
                state.prob = state.prob * scale
            end
        end
        v3Echo("Enforced max " .. affConfigV3.maxStates .. " states")
    end

    afflictionStatesV3 = kept

    -- Ensure we always have at least one state (only an empty list gets here now)
    if #afflictionStatesV3 == 0 then
        afflictionStatesV3 = {{affs = {}, prob = 1.0}}
    end
end

-- Reset to clean slate (e.g., target changed)
function resetStatesV3()
    afflictionStatesV3 = {{affs = {}, prob = 1.0}}
    simpleAffsV3 = {}
    affCacheV3 = {}
    resetBurningLevelV3()
    if ataxia_tarAffClocksStop then ataxia_tarAffClocksStop() end   -- 017: the clocks end with the beliefs
    resetAffTimestampsV3()
    resetTargetDefensesV3()
    resetPassiveCooldownsV3()
    if ataxiaTemp then ataxiaTemp.tarCuresV3, ataxiaTemp.lastRandomCure = nil, nil end   -- his last cures (ataxia/001)
    if resetCureBalancesV3 then resetCureBalancesV3() end
    if killNegativeConfirmV3 then killNegativeConfirmV3() end
    -- Forget what tAffs was told rather than clear it (v4.7.420). The callers write their own
    -- defaults into tAffs just before this: blindness and deafness true in the raffs and res
    -- aliases, 003_TargetOutOfRoom, login and 016's target reset, rebounding true in the aliases and
    -- 016. Clearing what V3 held would turn those false.
    heldAtSyncV3 = {}
    syncToOldSystemV3()
    -- One target change runs this three times (016 switchTarget, its targetresetafflictionslevi, the handler below), in
    -- one pass of Lua: one line, not three (the 2026-12-17 spar printed it four times).
    local t = getEpoch and getEpoch() or nil
    -- A denizen target (a number) is reset in silence: the line is about a player's afflictions, and hunting printed it
    -- at every new denizen. The stamp stays with the echoes, so a player picked in the same pass still prints.
    if type(target) == "number" then return end
    if not (t and resetEchoAt and t - resetEchoAt < 0.25) then v3Echo("States reset") end
    resetEchoAt = t
end

-- Rebuild the cache from current states
-- Called after any state-modifying operation for O(1) lookups
function rebuildCacheV3()
    affCacheV3 = {}

    -- Sum probabilities for each affliction across all states
    for _, state in ipairs(afflictionStatesV3) do
        for aff in pairs(state.affs) do
            affCacheV3[aff] = (affCacheV3[aff] or 0) + state.prob
        end
    end
end

-- ============================================
-- AFFLICTION DECAY / TIMEOUT
-- ============================================

-- Reset all affliction timestamps
function resetAffTimestampsV3()
    affLastConfirmedV3 = {}
end

-- Prune stale unconfirmed low-probability afflictions
-- Removes afflictions from branches if they haven't been confirmed in 60 seconds
-- AND their probability is below 0.3
-- NOTE: This should be called from a periodic timer (e.g., every 10-15s)
function pruneStaleAffsV3()
    local now = getEpoch()
    local staleThreshold = 60  -- seconds
    local probThreshold = 0.3
    local pruned = {}

    -- Find stale afflictions in the cache
    for aff, prob in pairs(affCacheV3) do
        if prob < probThreshold then
            local lastConfirmed = affLastConfirmedV3[aff]
            if not lastConfirmed or (now - lastConfirmed) > staleThreshold then
                pruned[aff] = true
            end
        end
    end

    if not next(pruned) then return end

    -- Remove stale afflictions from all branches
    for _, state in ipairs(afflictionStatesV3) do
        for aff in pairs(pruned) do
            state.affs[aff] = nil
        end
    end

    -- Clean up timestamps
    for aff in pairs(pruned) do
        affLastConfirmedV3[aff] = nil
    end

    deduplicateStatesV3()
    rebuildCacheV3()
    syncToOldSystemV3()
    updateAffDisplayV3()

    local prunedList = {}
    for aff in pairs(pruned) do
        table.insert(prunedList, aff)
    end
    v3Echo("Pruned stale affs: " .. table.concat(prunedList, ", "))
end

-- ============================================
-- BACKWARD COMPATIBILITY
-- ============================================

-- Sync V3 state to old tAffs system for backward compatibility
-- Only SET entries when confident (>= 30%), only CLEAR when essentially absent (< 1%)
-- or when it has just dropped under 30% (v4.7.420, below).
-- Otherwise intermediate probabilities (1-30%) leave tAffs unchanged
function syncToOldSystemV3()
    if not tAffs then return end

    local allProbs = getAllAffProbabilitiesV3()
    for aff, prob in pairs(allProbs) do
        if prob >= 0.3 then
            tAffs[aff] = true
        -- v4.7.420: at 30% or more last time, so tAffs was told it was there, and under it now, so
        -- haveAff says it is not: tAffs is told too, once. Dragonheal's three cures over four
        -- afflictions leave each at 1/4; tMultipleRandom's erase used to take three of them out of
        -- tAffs, and without it tAffs kept all four. A value written into tAffs while V3 holds it
        -- under 30% (390's kelp backtrack) is still left alone.
        elseif prob < 0.01 or (heldAtSyncV3[aff] or 0) >= 0.3 then
            tAffs[aff] = false
        end
    end

    -- v4.7.420: a cure V3 resolves to its only candidate removes it from EVERY branch, so the loop
    -- above never sees it again and tAffs kept it true while haveAff read 0 (a lone asthma eaten
    -- off with kelp; the old tree and passive erases had been hiding it). So whatever V3 held at the
    -- last sync and holds nowhere now is cleared, once. Only V3's own keys: tAffs also carries what
    -- V3 never tracks (bleed, horror, crescendo, and flags triggers write), which stays untouched.
    for aff in pairs(heldAtSyncV3) do
        if allProbs[aff] == nil then
            tAffs[aff] = false
        end
    end
    heldAtSyncV3 = allProbs   -- a fresh table per call, so keeping it costs no allocation

    -- V2 removed: tAffsV2 sync no longer needed (V3 is sole source of truth)
end

-- Update affliction display
function updateAffDisplayV3()
    if zgui and zgui.showTarAffs then
        zgui.showTarAffs()
    end
end

-- ============================================
-- DEBUG / DISPLAY
-- ============================================

-- Show current branches (debug)
function showBranchesV3()
    echo("\n=== Affliction Tracking V3 State ===\n")
    echo("Enabled: " .. tostring(affConfigV3.enabled) .. "\n")
    echo("Branches: " .. #afflictionStatesV3 .. "\n\n")

    for i, state in ipairs(afflictionStatesV3) do
        local affs = {}
        for aff in pairs(state.affs) do
            table.insert(affs, aff)
        end
        table.sort(affs)
        local affStr = #affs > 0 and table.concat(affs, ", ") or "(empty)"
        echo(string.format("  %d: {%s} @ %.1f%%\n", i, affStr, state.prob * 100))
    end

    if next(simpleAffsV3) then
        echo("\nSimple-tracked:\n")
        for aff in pairs(simpleAffsV3) do
            echo("  " .. aff .. "\n")
        end
    end
end

-- Show probability summary
function showAffProbsV3()
    echo("\n=== Affliction Probabilities ===\n")
    local probs = getAllAffProbabilitiesV3()
    local sorted = {}
    for aff, prob in pairs(probs) do
        table.insert(sorted, {aff = aff, prob = prob})
    end
    table.sort(sorted, function(a, b) return a.prob > b.prob end)

    for _, entry in ipairs(sorted) do
        echo(string.format("  %s: %.1f%%\n", entry.aff, entry.prob * 100))
    end

    if #sorted == 0 then
        echo("  (no afflictions tracked)\n")
    end
end

-- ============================================
-- CURE GROUP COUNTING API
-- ============================================

-- Predefined cure groups for querying across branches
cureGroupsV3 = {
    mending_body = {"anorexia", "itching", "burning", "bloodfire", "selarnia", "frostbite"},
    mending_skin = {"frozen", "shivering", "frostbite"},
    mending_head = {"crushedthroat", "stuttering"},
    mending_arm = {"brokenleftarm", "brokenrightarm"},
    mending_leg = {"brokenleftleg", "brokenrightleg"},
    mending_all = {
        "anorexia", "itching", "burning", "bloodfire", "selarnia", "frostbite",
        "frozen", "shivering",
        "crushedthroat", "stuttering",
        "brokenleftarm", "brokenrightarm", "brokenleftleg", "brokenrightleg",
    },
    herb_kelp = {"clumsiness", "healthleech", "weariness", "asthma", "sensitivity", "parasite"},
    herb_ginseng = {"nausea", "haemophilia", "addiction", "darkshade", "flushings", "lethargy", "scytherus"},
    herb_goldenseal = {"stupidity", "impatience", "depression", "sandfever", "epilepsy", "dizziness", "dissonance", "shyness"},
    -- fratricide: "Cure(s): Eat Lobelia / Eat Argentum" (kb/raw/live/affliction_show/fratricide.txt:6),
    -- as curingTableV3.lobelia above already has it.
    herb_lobelia = {"fratricide", "recklessness", "vertigo", "spiritburn", "tenderskin", "loneliness", "claustrophobia", "masochism", "agoraphobia", "hypochondria"},
    herb_ash = {"confusion", "hypersomnia", "hallucinations", "paranoia", "dementia", "crescendo"},
    herb_bellwort = {"timeloop", "justice", "retribution", "lovers", "peace", "pacified", "generosity", "indifference", "diminished"},
    herb_bloodroot = {"paralysis", "slickness"},
    smoke = {"aeon", "deadening", "hellsight", "tension", "disloyalty", "manaleech", "slickness", "unweavingspirit"},
}

-- Count what fraction of branches have >= minCount afflictions from a group
-- groupOrName: string (key into cureGroupsV3) or table of affliction names
-- minCount: minimum number of affs from group to count (default 1)
-- Returns: probability 0.0 to 1.0
function countGroupAffsV3(groupOrName, minCount)
    minCount = minCount or 1

    local affList = groupOrName
    if type(groupOrName) == "string" then
        affList = cureGroupsV3[groupOrName]
        if not affList then
            v3Echo("Unknown cure group: " .. groupOrName)
            return 0
        end
    end

    local totalProb = 0

    for _, state in ipairs(afflictionStatesV3) do
        local count = 0
        for _, aff in ipairs(affList) do
            if state.affs[aff] or simpleAffsV3[aff] then
                count = count + 1
            end
        end
        if count >= minCount then
            totalProb = totalProb + state.prob
        end
    end

    return totalProb
end

-- Get the count of affs from group in the most likely branch
function getMostLikelyGroupAffCountV3(groupOrName)
    local affList = groupOrName
    if type(groupOrName) == "string" then
        affList = cureGroupsV3[groupOrName]
        if not affList then return 0 end
    end

    local best = getMostLikelyStateV3()
    if not best then return 0 end

    local count = 0
    for _, aff in ipairs(affList) do
        if best.affs[aff] or simpleAffsV3[aff] then
            count = count + 1
        end
    end
    return count
end

-- ============================================
-- CURE BALANCE TIMERS
-- ============================================

-- Track when the target can next use each cure type
cureBalancesV3 = cureBalancesV3 or {
    herb = 0,
    pipe = 0,
    salve = 0,
    focus = 0,
    tree = 0,
    restoration = 0,
    writhe = 0,
}

-- Cure balance durations (seconds)
cureBalanceTimingsV3 = {
    herb = 1.3,
    pipe = 1.3,
    salve_normal = 0.8,
    salve_scalded = 1.3,
    focus = 2.2,
    tree = 13.0,
    restoration_normal = 3.8,
    restoration_scalded = 5.8,
    writhe = 1.8,
}

-- Active timers for cleanup
cureBalanceTimerIDsV3 = cureBalanceTimerIDsV3 or {}

-- Per-ability passive cure cooldowns (independent of cure balance timers)
passiveCooldownsV3 = passiveCooldownsV3 or {}

passiveCooldownTimingsV3 = {
    -- 12s cooldowns
    passive_airlord = 12.0,
    passive_healingrite = 12.0,
    passive_syphon = 12.0,
    passive_dagaz = 12.0,
    passive_leech = 12.0,
    passive_agony = 12.0,        -- ABADMIN 2844
    passive_accelerate = 12.0,
    passive_alleviate = 12.0,
    passive_bloodboil = 12.0,
    passive_dragonheal = 12.0,
    passive_expunge = 12.0,
    passive_fitness = 12.0,
    passive_might = 12.0,
    passive_purification = 12.0,
    passive_purify = 12.0,
    passive_rage = 12.0,
    passive_salt = 12.0,
    passive_shrugging = 12.0,
    passive_slough = 12.0,
    passive_eruption = 12.0,
    passive_continuation = 12.0,
    passive_root = 12.0,
    passive_priesthealing = 12.0,
    passive_harmony = 12.0,      -- Magi Crystalism (029). ~10s per the cure guide; 12s like the other passives
    -- 14s cooldowns
    passive_hallelujah = 14.0,
    -- 20s cooldowns
    passive_suntarot = 20.0,
    passive_panacea = 20.0,
    -- 35s cooldowns
    passive_fool = 35.0,         -- ABADMIN 606 (Tarot Fool): "* 35 second cooldown." Was 20 until 2026-11-13
}

function startPassiveCooldownV3(abilityKey)
    local duration = passiveCooldownTimingsV3[abilityKey]
    if not duration then return end
    passiveCooldownsV3[abilityKey] = getEpoch() + duration
end

function canTargetPassiveV3(abilityKey)
    return (passiveCooldownsV3[abilityKey] or 0) <= getEpoch()
end

function getPassiveCooldownTimeV3(abilityKey)
    local remaining = (passiveCooldownsV3[abilityKey] or 0) - getEpoch()
    return math.max(0, remaining)
end

function resetPassiveCooldownsV3()
    passiveCooldownsV3 = {}
end

-- Start a cure balance timer for a specific cure type
function startCureBalanceV3(cureType)
    local duration
    if cureType == "salve" then
        -- Scalded doubles salve balance from 0.8s to 1.3s
        if getAffProbabilityV3 and getAffProbabilityV3("scalded") >= 0.5 then
            duration = cureBalanceTimingsV3.salve_scalded
        else
            duration = cureBalanceTimingsV3.salve_normal
        end
    elseif cureType == "restoration" then
        if getAffProbabilityV3 and getAffProbabilityV3("scalded") >= 0.5 then
            duration = cureBalanceTimingsV3.restoration_scalded
        else
            duration = cureBalanceTimingsV3.restoration_normal
        end
    else
        duration = cureBalanceTimingsV3[cureType]
    end

    if not duration then return end

    cureBalancesV3[cureType] = getEpoch() + duration

    -- Kill old timer if exists
    if cureBalanceTimerIDsV3[cureType] then
        killTimer(cureBalanceTimerIDsV3[cureType])
    end

    cureBalanceTimerIDsV3[cureType] = tempTimer(duration, function()
        cureBalanceTimerIDsV3[cureType] = nil
    end)
end

-- Check if target can use a specific cure type NOW
function canTargetCureV3(cureType)
    return (cureBalancesV3[cureType] or 0) <= getEpoch()
end

-- Get remaining balance time (seconds until cure available)
function getCureBalanceTimeV3(cureType)
    local remaining = (cureBalancesV3[cureType] or 0) - getEpoch()
    return math.max(0, remaining)
end

-- Get all cure balance statuses
function getAllCureBalancesV3()
    return {
        herb = getCureBalanceTimeV3("herb"),
        pipe = getCureBalanceTimeV3("pipe"),
        salve = getCureBalanceTimeV3("salve"),
        focus = getCureBalanceTimeV3("focus"),
        tree = getCureBalanceTimeV3("tree"),
        restoration = getCureBalanceTimeV3("restoration"),
        writhe = getCureBalanceTimeV3("writhe"),
    }
end

-- Reset all cure balances (on target change, death, etc.)
function resetCureBalancesV3()
    for cureType in pairs(cureBalancesV3) do
        cureBalancesV3[cureType] = 0
    end
    for cureType, timerID in pairs(cureBalanceTimerIDsV3) do
        if timerID then killTimer(timerID) end
        cureBalanceTimerIDsV3[cureType] = nil
    end
end

-- ============================================
-- NEGATIVE CONFIRMATION (Backtracking)
-- ============================================

-- Pending guess storage for negative confirmation
-- (not preserved across reload — stale timers cleaned up below)
if lastGuessV3 then
    -- Script reloaded mid-combat: kill orphaned timers
    for _, timerID in pairs(negativeConfirmTimersV3 or {}) do
        if timerID then killTimer(timerID) end
    end
end
lastGuessV3 = nil

-- Active timers for negative confirmation windows
negativeConfirmTimersV3 = negativeConfirmTimersV3 or {}

-- Negative confirmation configuration
affConfigV3.negativeConfirm = affConfigV3.negativeConfirm or {
    enabled = true,
    herbWindow = 1.3,
    smokeWindow = 2.0,
    salveWindow = 2.5,
}

-- Start negative confirmation timer after an ambiguous cure branch
function startNegativeConfirmV3(cureType, candidates)
    if not affConfigV3.negativeConfirm.enabled then return end
    if not candidates or #candidates < 2 then return end

    -- Store guess for negative confirmation
    lastGuessV3 = {
        candidates = candidates,
        cureType = cureType,
        timestamp = getEpoch(),
    }

    -- Determine window based on cure type
    local window = affConfigV3.negativeConfirm.herbWindow
    if cureType == "smoke" then
        window = affConfigV3.negativeConfirm.smokeWindow
    elseif cureType == "salve" then
        window = affConfigV3.negativeConfirm.salveWindow
    end

    local timerKey = cureType .. "_negconf"

    -- Kill old timer if exists
    if negativeConfirmTimersV3[timerKey] then
        killTimer(negativeConfirmTimersV3[timerKey])
    end

    local savedGuess = lastGuessV3
    negativeConfirmTimersV3[timerKey] = tempTimer(window, function()
        onNegativeConfirmExpiredV3(savedGuess)
        negativeConfirmTimersV3[timerKey] = nil
        if lastGuessV3 == savedGuess then
            lastGuessV3 = nil
        end
    end)

    v3Echo("Neg-confirm started: " .. table.concat(candidates, ", ") .. " (" .. window .. "s)")
end

-- Called when target performs another cure during the confirmation window
-- This means our branching was reasonable — kill the timer
function onCureDuringNegativeConfirmV3()
    killNegativeConfirmV3()
end

-- Kill pending negative confirmation (iterates ALL pending timers)
function killNegativeConfirmV3()
    for _, timerID in pairs(negativeConfirmTimersV3) do
        if timerID then killTimer(timerID) end
    end
    negativeConfirmTimersV3 = {}
    lastGuessV3 = nil
end

-- Called when the negative confirmation window expires with no second cure action. It changes
-- nothing (2026-11-08). It used to UNFOLD the branch: in each branch the eat had split off, it put
-- the cured candidate back, so the eat had cured nothing at all. But the eat, smoke or apply line
-- is a fact: it cured one of the candidates, and the branch weights say which is likely. The
-- herb window (1.3 s) is also shorter than the target's next eat can come (1.506 s at the least
-- in the 2026-11-07 spar, kb/raw/logs/ours/2026-11-07_164635_Saibel.log, "FL"), so most branched
-- eats had nothing to close their window. Replayed through the package, that spar unfolded 11
-- times. After the magnesium eat at FL 1241 the unfold took paralysis from 0.15 back to 0.44.
-- After the aurum eat and the smoke at FL 2054-2057, which proved asthma absent, it put asthma
-- back: 0.20 at the next eat (FL 2063) where it is 0 now. With asthma, weariness, disloyalty and
-- slickness held, as in test_v3_core_fixes.lua, it read 0 after the smoke and 1.00 after the
-- unfold. Asthma counts toward targetLocked() (serpent/002), the gate of the no-recklessness
-- rule, for a target who could still smoke.
-- A later proof (a smoke, an apply, a fumble, a tree, a focus, DIAGNOSE) settles the branches
-- instead: it drops those it rules out (proveAffAbsentV3, collapseAffPresentV3).
function onNegativeConfirmExpiredV3(guess)
    if not guess or not guess.candidates then return end
    v3Echo("Neg-confirm timeout -- branch kept: " .. table.concat(guess.candidates, ", "))
end

-- ============================================
-- CLASS-SPECIFIC CURE PROCESSING (V3)
-- ============================================

-- Cure specific afflictions deterministically, then N random from pool
-- specificAffs: table of afflictions definitely cured (e.g., {"paralysis"})
-- numRandom: number of additional random afflictions cured (default 0)
function onClassCureV3(specificAffs, numRandom)
    if not specificAffs and not numRandom then return end
    if ataxiaTemp then ataxiaTemp.lastRandomCure = nil end   -- a line that names a cure can now mean this one (ataxia/001)

    -- Remove specific afflictions deterministically
    -- erAff() handles: tAffs table + removeAffV3() + events + display
    if specificAffs then
        for _, aff in ipairs(specificAffs) do
            erAff(aff)
        end
    end

    -- Handle random cures via existing passive cure handler
    numRandom = numRandom or 0
    if numRandom > 0 then
        if onPassiveCureV3 then
            onPassiveCureV3(numRandom)
        end
    end
end

-- ============================================
-- EVENT HANDLERS
-- ============================================

-- Reset on target change. The id is kept, so a reload of this script replaces the handler instead of adding a second.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.v3TargetHandler and killAnonymousEventHandler then
    pcall(killAnonymousEventHandler, ataxiaTemp.v3TargetHandler)
end
ataxiaTemp.v3TargetHandler = registerAnonymousEventHandler("changed target", function()
    resetStatesV3()
    resetCureBalancesV3()
    killNegativeConfirmV3()
end)

-- V1→V3 sync listener removed: tarAffed() now calls applyAffV3() directly
