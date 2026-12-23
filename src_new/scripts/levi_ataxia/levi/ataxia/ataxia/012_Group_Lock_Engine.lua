--[[mudlet
type: script
name: Group Lock Engine
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- THE GROUP TRUELOCK ENGINE (plan step A1, docs/plans/all-classes-adaptive.md; the system doc is
-- .claude/projects/group-lock/README.md). The maintainer, 2026-12-17: in a group "we usually try and true lock people as you
-- can do that almost instantly with the right number of people. Damage is the second option." Our job in a group is the
-- truelock piece the target still lacks, and that the group is not already landing.
--
-- One engine for every class. A class hands it a PIECE TABLE (what it can give, with what, on which clock, at what cost)
-- and gets back an ordered list of picks. The class keeps its own command building, its finisher and its damage.
--
--   ataxiaGroupLock.pick(spec, opts)   the live path: reads V3 (haveAff / getAffProbabilityV3), the class blocker
--                                      (getLockingAffliction), the group (ataxiaGroupLock.roster) and the room; returns a plan.
--   ataxiaGroupLock.choose(spec, view) the pure core: no Mudlet call. The simulator (tools/sim/group/group_sim.py) and the
--                                      tests call it with a view they build.
--   ataxiaGroupLock.observe(caller, aff, tgt)  a party call: `caller` says `tgt` has `aff` (triggers 426, 428, 436).
--
-- A spec: { class = "Serpent", slots = 2,
--           pieces = { paralysis = { cmd = "curare", clock = "bal", cost = 2.8, src = "BASE ..." }, ... },
--           universal = { darkshade = {...}, addiction = {...} }   -- optional: what it gives for a universal route
--           handaxe = false,                                       -- the class can throw an envenomed handaxe
--           cannot = { slickness = "why" } }                       -- a piece of our CLASS_GIVES row we cannot give now
-- Each piece entry may have `needHeld = { aff, ... }` (afflictions that must be on the target first) and
-- `needs = function(view) return ok, why end` (any other precondition: a trace, plagues). A shield or rebounding is the class's own business: the engine never picks through one.
-- `watch = { aff, ... }`: other afflictions G.view reads into view.held for a `needs` (Blademaster: hypochondria).
-- `covers = { aff, ... }`: the pieces the command gives on this cast (Magi's MUDSLIDE gives three); `setup = true`: the
-- command is a first step toward its piece, and `cost` is the whole chain (G.choose, "A COMMAND THAT GIVES SEVERAL PIECES").
-- A pick carries `covers`, the missing pieces its command gives now: the class charges each of them after a sent round.
--
-- THE PICK ORDER (a model; the simulation is in the doc): (1) a missing truelock piece this class gives, in the order
-- G.PIECES (impatience, paralysis, asthma, slickness, anorexia), cheaper first on a tie of nothing; (2) a universal route
-- that is live (darkshade outdoors on a ginseng stack); (3) the class blocker (weariness against FITNESS, ...); (4) the
-- class's finisher; (5) damage. The engine returns (1) to (3); the class does (4) and (5) when `plan.picks` is empty or
-- `plan.prefer` is "damage".
--
-- NO SILENT HOLD, NO ENDLESS REPEAT: the engine never holds a round. A piece SENT REPEAT_LIMIT times in a row (G.charge,
-- called by the class after its send) with no line of the tracker showing it land rests for REST seconds on that target
-- (said each time), so a piece that does not land (a refusal, a line we do not read) cannot take every round. Missing
-- data never freezes the round: with no allies known the pick is
-- the solo order, said once a target.

ataxiaGroupLock = ataxiaGroupLock or {}
local G = ataxiaGroupLock

-- The truelock pieces, in the tie-break order: paralysis shuts the tree, asthma the pipe, slickness the salve, impatience
-- focus, anorexia the eat (kb/afflictions/locks.md, Truelock; .claude/classes/lock_types.md:58-88).
-- The order is the simulation's choice (the doc, "The simulation"): impatience first beat paralysis first and the old
-- paralysis, asthma, slickness, impatience, anorexia in most groups.
G.PIECES = { "impatience", "paralysis", "asthma", "slickness", "anorexia" }
G.IS_PIECE = { paralysis = true, asthma = true, slickness = true, impatience = true, anorexia = true }

-- Which channel cures each affliction the engine reasons about, and which affliction shuts each channel
-- (kb/afflictions/locks.md; kb/afflictions/cure-channels.md; curingTable, curing/002). "class" is FITNESS: it cures
-- asthma and weariness shuts it (kb/afflictions/class-cures.md, Fitness). The tree cures one random affliction and
-- paralysis shuts it; it counts for every piece but paralysis.
G.CURES = {
  paralysis = { "eat" }, asthma = { "eat", "fitness" }, slickness = { "eat", "smoke" }, impatience = { "eat" },
  anorexia = { "salve", "focus" }, weariness = { "eat" },
}
G.SHUT_BY = { eat = "anorexia", smoke = "asthma", salve = "slickness", focus = "impatience", tree = "paralysis",
              fitness = "weariness" }

-- A piece counts as on the target at this V3 probability: the lock's own bar, haveAff_tactical (serpent/002:104, 0.70).
G.HELD = 0.7
-- STAND-INS (wave B3, 2026-12-17): bloodfire (Psion COMBUSTION) makes it "impossible to apply salves"
-- (kb/raw/live/affliction_show/bloodfire.txt), the channel slickness shuts, so G.view holds slickness at the higher of
-- the two. Our own lock tests read it the same way (can(x)/003_Lock_breakers.lua, "slickness or bloodfire"). It is cured
-- "once all bleeding is clotted away" (psionics_combustion_2724), and a clot is a channel no truelock piece shuts: only
-- haemophilia keeps it (the review of wave B3, F2). So a stand-in counts only up to min(p(bloodfire), p(haemophilia)).
G.STANDS_IN = { slickness = { { aff = "bloodfire", with = "haemophilia" } } }
-- A party call about our target is "landing now" for this long (MODEL CHOICE: about two balances of an ally).
G.SEEN_FOR = 6
-- The same piece sent this many times in a row with no line showing it land: it rests (MODEL CHOICE).
G.REPEAT_LIMIT = 4
-- "order": the tie-break order alone (the simulation's choice, the doc's "The simulation"). "stick": a piece whose cure
-- channels are shut goes first; it was slower in the simulation (Shaman alone with one ally: 14.0 s against 9.8 s).
-- Kept as a constant so the simulator can run both.
G.ORDER_BY = "order"
-- The group model's three rules, each a constant so the simulator can switch it off (the doc, "The simulation"):
-- LANDING_LAST: a piece an ally called on our target in the last SEEN_FOR s goes after the others; USE_COVER: a piece
-- the allies' classes can give goes after one they cannot; PREFER_DAMAGE: "damage" when every missing piece we give
-- is being landed, or the group is damage-heavy and we give fewer than three pieces.
-- All three are OFF: in the simulation none of them made the truelock faster, and together they made it slower in
-- mixed groups (Apostate with Infernal + Psion: 4.4 s to 7.4 s). The group model still reads who is there and what
-- each calls (G.roster, G.observe, the status line). Turn one on only with a new simulation or a log behind it.
G.LANDING_LAST = false
G.USE_COVER = false
G.PREFER_DAMAGE = false
-- UNREACHABLE_DAMAGE (wave B1, the PM's decision of 2026-12-17; its own switch, not PREFER_DAMAGE): with allies known, a
-- truelock piece that is missing and has NO known giver (not our spec, no ally whose class gives it by CLASS_GIVES, no
-- ally seen landing it) makes the truelock unreachable: "damage", said once a target with the piece named. It ends by
-- itself when a giver is known again (an ally arrives, or the piece lands). With no ally known it does nothing: the
-- solo order stays. The simulation that keeps it on: the doc, "Unreachable truelock".
G.UNREACHABLE_DAMAGE = true
G.REST = 8

-- ---------------------------------------------------------------------------------------------
-- UNIVERSAL KILL ROUTES (the maintainer, 2026-12-17: "Darkshade functions like that normally."). A route follows from an
-- affliction, not from a class. Each entry: the key affliction, the buffer that keeps it from its cure, a condition,
-- the kill, and its sources with grades. A class offers a route when it can give the key (itself, or by an envenomed
-- handaxe when it cannot) and at least one buffer piece. Every UNVERIFIED condition is a row of docs/live-checks.md.
-- ---------------------------------------------------------------------------------------------
G.UNIVERSAL = {
  darkshade = {
    key = "darkshade",
    -- The ginseng row of curingTable (curing/002:34): one eat of ginseng takes ONE held ginseng affliction at random
    -- (kb/CONFLICTS.md #107), so each buffer piece lowers the chance an eat takes darkshade. Anorexia stops the eat.
    buffer = { "haemophilia", "addiction", "nausea", "scytherus", "lethargy", "flushings" },
    venom = "darkshade",   -- Venom 1284 (kb/raw/abadmin/venom_darkshade_1284.txt): not on the no-weapon list
    needs = "outdoors",    -- the record: "Stay outside too long and you will surely die"; a lightwall runs it indoors too
                           -- (routePiece). How long: ataxia/023 ataxia_darkshadeClock (22 s with a wall, 60 s by day)
    grade = "SOURCE (cure, outdoors); the kill times ANOTHER PLAYER; night and the kill itself are live checks",
  },
  voyria = {
    key = "voyria",
    -- Only SIP IMMUNITY cures it (kb/raw/live/affliction_show/voyria.txt); a passive class cure takes it first
    -- (kb/afflictions/locks.md, Passive cures). No herb buffer helps: the route needs the sip held, which no
    -- truelock piece does. So it is offered, never picked, until a sip blocker is known (pariah phase 3: two ACCELERATEs).
    buffer = {},
    venom = "voyria",      -- Venom 1297: not on the no-weapon list
    needs = "sipblock",
    killSeconds = 10,      -- ANOTHER PLAYER: two logged Pariah voyria kills, 9.8 and 10.0 s (tools/sim/pariah.lua VOYRIA_TTK)
    grade = "SOURCE (cure); the kill time is ANOTHER PLAYER; the sip block is MAINTAINER, a live check",
  },
}
-- The venoms that cannot go on a weapon (kb/raw/abadmin/venom_camus_1292, venom_notechis_1299, venom_sumac_1278).
G.NO_WEAPON = { camus = true, notechis = true, sumac = true }

-- ---------------------------------------------------------------------------------------------
-- WHAT EACH CLASS CAN GIVE: the group model's table of allies. pieces: the truelock pieces (and weariness) the class can
-- give by its own abilities; period: BASE seconds of the action that gives them; per: pieces per action. role:
-- "affliction" (three or more pieces), "mixed" (two), "damage" (none or one). The sources are in the system doc,
-- section "The group model". An unknown class claims nothing.
-- ---------------------------------------------------------------------------------------------
G.CLASS_GIVES = {
  Apostate     = { pieces = { "paralysis", "asthma", "slickness", "impatience", "anorexia", "weariness" }, period = 2.3, per = 2 },
  -- Shaman slickness: no curse gives it, Aspar's COAGULATION does, on a target that bleeds ("infect open wounds",
  -- kb/raw/abadmin/spiritlore_aspar_1934.txt; another Shaman carried it on a curse five times in
  -- kb/combat/fights/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.md). Our own Shaman spec says when it cannot
  -- (spec.cannot: aspar not bound, or no bleeding: shaman/028 groupSpec).
  Shaman       = { pieces = { "paralysis", "asthma", "impatience", "anorexia", "weariness", "slickness" }, period = 2.2, per = 1 },
  Serpent      = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "weariness", "impatience" }, period = 2.8, per = 2 },
  Infernal     = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "weariness" }, period = 2.8, per = 2 },
  -- Runewarden (wave B2): the class row is spec-blind. Dual Cutting gives two venoms a DSL, Sword and Shield the shield
  -- attack and one venom, Two Handed one venom a hit and no curare, Dual Blunt no venom (ENVENOM needs an edged weapon,
  -- weaponmastery_envenom_539); weariness by vernalius (venom-gaps.md). Our own spec tables: dwc_runie/009.
  Runewarden   = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "weariness" }, period = 2.8, per = 2 },
  Pariah       = { pieces = { "paralysis", "asthma", "impatience", "weariness", "slickness", "anorexia" }, period = 1.73, per = 1 },
  -- Alchemist (wave B3): WRACK's pools (record 28) give impatience (melancholic) and weariness (phlegmatic) too; the row said
  -- four pieces until then. TRUEWRACK (38) gives two, from two humours, 2.80 s; paralysis after two sanguine tempers.
  Alchemist    = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "impatience", "weariness" }, period = 2.8, per = 2 },
  -- Wave B3 (2026-12-17): the reap's venoms (curare, kalmia, gecko, slike, vernalius; Envenom 2479), and impatience only
  -- through the depression ladder's hypochondria (record 2388; classlead #154), about 9.3 s after that rung and curable on
  -- the way: `slow`, as the Blademaster's CHEST. Our own piece table: depthswalker/016 depthswalkerGroup.SPEC.
  Depthswalker = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "weariness", "impatience" }, period = 2.8, per = 1,
                   slow = { impatience = "hypochondria (the depression ladder's third rung) gives it about 9.3 s later" } },
  Magi         = { pieces = { "paralysis", "asthma", "slickness", "anorexia" }, period = 2.4, per = 1 },
  Bard         = { pieces = { "paralysis", "asthma", "slickness" }, period = 2.5, per = 1 },
  -- Psion (wave B3, 2026-12-17; the row said paralysis and asthma only): a weave and its preparation each round (record
  -- weaving_prepare_2365: DISRUPTION paralysis, VAPOURS asthma), OVERHAND impatience on a prone or stupid target (2361),
  -- PUNCTURE weariness (2367), EXSANGUINATE anorexia when the target bleeds enough (2703), COMBUSTION bloodfire, which
  -- stops every salve as slickness does (2724; G.STANDS_IN), at full transcendence on a bleeding target. `slow` names the
  -- two that need bleeding, so the simulator's ally does not land them at once.
  Psion        = { pieces = { "paralysis", "asthma", "impatience", "weariness", "anorexia", "slickness" }, period = 2.3, per = 2,
                   slow = { anorexia = "EXSANGUINATE gives it only on a target that bleeds enough",
                            slickness = "bloodfire (COMBUSTION) needs bleeding and full transcendence" } },
  -- Monk: MIND IMPATIENCE (920) and MIND PARALYSE (927), which both specs give. Shikudo's staff strikes give the other
  -- pieces, but the player database holds no specialisation, so an ally monk is not credited with them (the PM's ruling
  -- of the wave B3 review, 2026-12-17: a Tekura ally gives no asthma); a Shikudo ally's pieces count through its party
  -- calls. Our own Shikudo spec names them in `gives` (monk/005).
  Monk         = { pieces = { "paralysis", "impatience" }, period = 2.5, per = 1 },
  -- Wave B2 (2026-12-17): the Striking records give a piece a strike (NECK 266 paralysis, THROAT 280 asthma, UNDERARM 282
  -- slickness, STOMACH 281 anorexia, SHOULDER 259 weariness; our own strike lines, triggers striking/003-014), carried by
  -- POMMELSTRIKE (243, 1.50 s BASE; another player's log printed 1.1 s, KtdftABt). Impatience only through hypochondria
  -- (CHEST 279), about 9.3 s later and curable on the way (kb/mechanics/foundations.md, Timed effects): `slow` names it, so
  -- the simulator's ally does not land it at once. The row said paralysis only until then.
  Blademaster  = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "weariness", "impatience" }, period = 1.5, per = 1,
                   slow = { impatience = "hypochondria (STRIKE CHEST) gives it about 9.3 s later" } },
  -- Wave B3 (2026-12-17): a REND carries one venom (record 1557, 2.50 s BASE) and the delayed DRAGONCURSE one of
  -- paralysis, impatience, asthma, weariness, ... (record 1573, no equilibrium); another player's Dragon sent both each
  -- round (kb/raw/logs/ours/2026-10-27_135412_Tabethys.log rows 7744-7746). ataxiaNDB_getClass names every colour "Dragon".
  Dragon       = { pieces = { "paralysis", "asthma", "slickness", "anorexia", "impatience", "weariness" }, period = 2.5, per = 2 },
}

function G.roleOf(cls)
  local row = G.CLASS_GIVES[cls]
  if not row then return "unknown", 0 end
  local n = 0
  for _, aff in ipairs(row.pieces) do
    if G.IS_PIECE[aff] then n = n + 1 end
  end
  if n >= 3 then return "affliction", n end
  if n == 2 then return "mixed", n end
  return "damage", n
end

-- ---------------------------------------------------------------------------------------------
-- Session state (ataxiaTemp: never saved). observed[name] = { [aff] = time }, for the target named in `tgt`.
-- ---------------------------------------------------------------------------------------------
local function temp()
  ataxiaTemp = ataxiaTemp or {}
  local st = ataxiaTemp.groupLock
  if not st then
    st = { observed = {}, said = {}, streaks = {}, resting = {}, landedAt = {} }
    ataxiaTemp.groupLock = st
  end
  -- A table from an older load of this script (it had `streak`, not `streaks`) gets every table the code indexes.
  st.observed = st.observed or {}
  st.said = st.said or {}
  st.streaks = st.streaks or {}
  st.resting = st.resting or {}
  st.landedAt = st.landedAt or {}
  st.landedPrev = st.landedPrev or {}
  return st
end

local function now()
  return (getEpoch and getEpoch()) or os.time()
end

local function say(key, text)
  local st = temp()
  local tkey = tostring(target) .. "|" .. key
  if st.said[tkey] then return end
  st.said[tkey] = true
  if ataxiaEcho then ataxiaEcho("Group lock: " .. text) end
end

-- A venom word in a call is its affliction (paAff's table, ataxia/001 ataxia_venomToAff).
local function callAff(word)
  if type(word) ~= "string" then return nil end
  if ataxia_venomToAff then return ataxia_venomToAff(word) end
  return word:lower()
end

--- A party call: `caller` says that `tgt` has `aff` (a venom word is turned into its affliction). kind "landed" (the
--- default: "T hit with X.", "Afflicted T: X.", the colon list) says the caller landed it now; kind "report" (the bracket
--- list "T - [a] [b] - 42%HP.", kb/raw/live/party-calls-bracket_2026-11-19.txt) is the caller's tracker view of the
--- target's state, so it is kept apart and never counts as landing. The trigger has checked isTargeted already; tgt is
--- kept so a switch of target forgets the old calls.
function G.observe(caller, aff, tgt, kind)
  if type(caller) ~= "string" or caller == "" or caller:lower() == "you" then return end
  local a = callAff(aff)
  if not a then return end
  local st = temp()
  local key = caller:lower()
  local row = st.observed[key]
  if not row or row.tgt ~= tostring(tgt or target):lower() then
    row = { tgt = tostring(tgt or target):lower(), affs = {}, reports = {} }
    st.observed[key] = row
  end
  if kind == "report" then
    row.reports[a] = now()
  else
    row.affs[a] = now()
  end
  row.at = now()
end

-- ---------------------------------------------------------------------------------------------
-- THE GROUP MODEL. Who is with us, what each is, what each does, and what each gives now. Inputs and their confidence
-- (the doc, "The group model"): the room (ataxia.playersHere, GMCP Room.Players: an observation), a friend
-- (ataxia_isFriend: spoke in our party or joined our group in the last 30 min, or on the ally list: an observation),
-- the city (ataxiaNDB_getCitizenship against our `ct` channel caption: a STORED GUESS), the class (ataxiaNDB_getClass:
-- a STORED GUESS), and the party calls about our target (G.observe: an OBSERVATION of what lands now).
-- ---------------------------------------------------------------------------------------------
local function ourCity()
  local ch = ataxia and ataxia.channels
  local ct = type(ch) == "table" and ch.ct
  return type(ct) == "string" and ct ~= "" and ct or nil
end

function G.roster(tgt)
  local out = { allies = {}, count = 0, affliction = 0, damage = 0, mixed = 0, unknown = 0, onTarget = 0 }
  local here = ataxia and ataxia.playersHere
  if type(here) ~= "table" then return out end
  local city = ourCity()
  local st = temp()
  local t = now()
  local low = type(tgt) == "string" and tgt:lower() or ""
  for _, name in ipairs(here) do
    if type(name) == "string" and name:lower() ~= low then
      local friend = ataxia_isFriend and ataxia_isFriend(name) or false
      local cityOf = ataxiaNDB_getCitizenship and ataxiaNDB_getCitizenship(name) or "Unknown"
      local sameCity = city ~= nil and cityOf == city
      if friend or sameCity then
        local cls = ataxiaNDB_getClass and ataxiaNDB_getClass(name) or "Unknown"
        local role = G.roleOf(cls)
        local obs = st.observed[name:lower()]
        local giving, reported, gave = {}, {}, {}
        local seen = false
        if obs and obs.tgt == low then
          for aff, at in pairs(obs.affs) do
            -- `gave`: this ally landed it on this target at some time (kept until the target changes, the review's
            -- state F4): a giver for UNREACHABLE_DAMAGE, which must not flap on the SEEN_FOR window.
            gave[aff] = true
            if t - at <= G.SEEN_FOR then
              giving[aff] = true
              seen = true
            end
          end
          -- A bracket report: what the caller's tracker holds, not what he landed.
          for aff, at in pairs(obs.reports or {}) do
            if t - at <= G.SEEN_FOR then reported[aff] = true end
          end
        end
        local ally = { name = name, class = cls, classFrom = "ndb", city = cityOf, friend = friend, gave = gave,
                       role = role, giving = giving, reported = reported, onTarget = seen }
        out.allies[#out.allies + 1] = ally
        out.count = out.count + 1
        out[role] = (out[role] or 0) + 1
        if seen then out.onTarget = out.onTarget + 1 end
      end
    end
  end
  return out
end

-- The group's cover of each piece: 1 when an ally called it on our target in the last SEEN_FOR seconds (it is landing
-- now), else a capacity share from the classes present (0.5 for an ally seen on our target, 0.25 for one only present).
function G.cover(group)
  local cover, landing = {}, {}
  for _, ally in ipairs(group and group.allies or {}) do
    for aff in pairs(ally.giving or {}) do
      landing[aff] = true
      cover[aff] = 1
    end
    local row = G.CLASS_GIVES[ally.class]
    if row then
      local w = ally.onTarget and 0.5 or 0.25
      for _, aff in ipairs(row.pieces) do
        cover[aff] = math.min(1, (cover[aff] or 0) + w)
      end
    end
  end
  return cover, landing
end

--- Who could give `aff` to our target: "ours" (our spec has it), "seen" (an ally called it landing in the last SEEN_FOR
--- s), "class <Name>" (an ally whose class gives it by CLASS_GIVES: the player database's class, a STORED GUESS), or nil.
function G.giverOf(spec, group, aff)
  if spec and spec.pieces and spec.pieces[aff] then return "ours" end
  -- What our class gives outside the spec (the review's state F1: Serpent's impatience is its IMPULSE, no venom): the
  -- spec's `gives` list, and our class's own row of CLASS_GIVES.
  for _, a in ipairs(spec and spec.gives or {}) do
    if a == aff then return "ours" end
  end
  -- `spec.cannot[aff]` (a reason): our class row lists it, but we cannot give it now (Shaman slickness without aspar or
  -- without bleeding on the target, wave B2): the row does not count it as ours then.
  local own = spec and spec.class and G.CLASS_GIVES[spec.class]
  local cannot = spec and type(spec.cannot) == "table" and spec.cannot or {}
  for _, a in ipairs(own and own.pieces or {}) do
    if a == aff and not cannot[aff] then return "ours" end
  end
  for _, ally in ipairs(group and group.allies or {}) do
    if (ally.giving and ally.giving[aff]) or (ally.gave and ally.gave[aff]) then return "seen" end
  end
  -- An ally's class row counts a piece only if it gives it directly. A `slow` piece (Depthswalker impatience through the
  -- depression ladder, Blademaster CHEST, Psion anorexia/slickness) is not a giver for this test: with such an ally our
  -- seat stayed on the lock and the kill came much later (wave B3, MODEL: Magi median 22.6 s -> 85.4 s, Bard kill share
  -- 100% -> 41% beside one Depthswalker; tools/sim/group/group_sim.py --group dw1 --dw-row old|new). The PM's ruling.
  for _, ally in ipairs(group and group.allies or {}) do
    local row = G.CLASS_GIVES[ally.class]
    if row then
      local slow = type(row.slow) == "table" and row.slow or {}
      for _, a in ipairs(row.pieces) do
        if a == aff and not slow[aff] then return "class " .. tostring(ally.class) end
      end
    end
  end
  return nil
end

-- What kind of group: "none" (no ally known), else the role most allies have ("affliction", "damage" or "mixed").
function G.kind(group)
  if not group or (group.count or 0) == 0 then return "none" end
  local best, n = "mixed", -1
  for _, role in ipairs({ "affliction", "mixed", "damage", "unknown" }) do
    if (group[role] or 0) > n then best, n = role, group[role] or 0 end
  end
  return best
end

-- ---------------------------------------------------------------------------------------------
-- THE CORE (pure). view = { held = { aff = probability }, blocker = aff or nil, fitness = bool, outdoors = bool or nil, lightwall = bool,
-- daynight = the game's day or night word or nil, group = roster or nil, exclude = { aff = true }, resting = { aff = true },
-- target = name (for a command that names it) }.
-- ---------------------------------------------------------------------------------------------
local function isHeld(view, aff)
  return ((view.held or {})[aff] or 0) >= G.HELD
end

--- How many of the piece's cure channels are still open on this board (0 = it sticks). The tree counts for every
--- piece but paralysis; FITNESS counts for asthma when the victim has it.
function G.openChannels(view, aff)
  local n = 0
  for _, ch in ipairs(G.CURES[aff] or { "eat" }) do
    if ch ~= "fitness" or view.fitness then
      if not isHeld(view, G.SHUT_BY[ch]) then n = n + 1 end
    end
  end
  if aff ~= "paralysis" and not isHeld(view, "paralysis") then n = n + 1 end
  return n
end

local function lockLevel(view)
  local soft = isHeld(view, "asthma") and isHeld(view, "slickness") and isHeld(view, "anorexia")
  local hard = soft and isHeld(view, "impatience") and isHeld(view, "paralysis")
  local tru = hard and (not view.blocker or isHeld(view, view.blocker))
  return (tru and "truelock") or (hard and "hardlock") or (soft and "softlock") or "none"
end
G.lockLevel = lockLevel

-- Can the class give `aff` now? Returns the entry, or nil and why.
local function entryFor(spec, view, aff)
  local e = spec.pieces and spec.pieces[aff]
  if not e then return nil, "the class gives no " .. aff end
  if (view.exclude or {})[aff] then return nil, "already in this round" end
  if (view.resting or {})[aff] then return nil, "resting: sent " .. G.REPEAT_LIMIT .. " times and no line showed it land" end
  -- needHeld: afflictions that must be on the target first (Apostate SICKEN gives slickness only over paralysis and
  -- manaleech, kb/classes/apostate.md:78).
  for _, a in ipairs(e.needHeld or {}) do
    if not isHeld(view, a) then return nil, "needs " .. a .. " first" end
  end
  if e.needs then
    local ok, why = e.needs(view)
    if not ok then return nil, why or "a precondition is not met" end
  end
  return e
end

-- The universal routes this class can offer: the key by its own ability, or by a handaxe when it has a gap.
function G.routes(spec, view)
  local out = {}
  for name, r in pairs(G.UNIVERSAL) do
    local own = (spec.pieces and spec.pieces[r.key]) or (spec.universal and spec.universal[r.key])
    local axe = not own and spec.handaxe and r.venom and not G.NO_WEAPON[r.venom]
    if own or axe then
      local buffers = {}
      for _, b in ipairs(r.buffer) do
        if (spec.universal and spec.universal[b]) or (spec.pieces and spec.pieces[b]) then buffers[#buffers + 1] = b end
      end
      out[#out + 1] = { name = name, route = r, own = own and true or false, handaxe = axe and true or false,
                        buffers = buffers }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- The next piece of a LIVE universal route, or nil and why. Darkshade is live outdoors, when the key is held or the
-- group already holds two ginseng buffer pieces on the target (allies stacking ginseng): then we add the key or the
-- buffer piece that is missing. Voyria is offered, never live, until a sip blocker is known.
local function routePiece(spec, view, ro)
  local r = ro.route
  if r.needs == "outdoors" and view.outdoors ~= true and view.lightwall ~= true then
    return nil, r.key .. ": not outdoors and no lightwall (or the room is not read)"
  end
  if r.needs == "sipblock" then return nil, r.key .. ": no sip blocker known" end
  local stack = 0
  for _, b in ipairs(r.buffer) do
    if isHeld(view, b) then stack = stack + 1 end
  end
  local keyHeld = isHeld(view, r.key)
  if not keyHeld and stack < 2 then return nil, r.key .. ": not live (" .. stack .. " buffer pieces held, no " .. r.key .. ")" end
  if not keyHeld and not (view.exclude or {})[r.key] then
    local e = (spec.pieces and spec.pieces[r.key]) or (spec.universal and spec.universal[r.key])
    if e then return { aff = r.key, entry = e, kind = "route", route = ro.name } end
    if ro.handaxe then
      -- THROW HANDAXE AT <target> (Skirmishing record 1180); the venom is on the axe first (ENVENOM). Which classes
      -- can throw one is live check 297; no class sets spec.handaxe yet.
      return { aff = r.key, entry = { cmd = "throw handaxe at " .. tostring(view.target or target), venom = r.venom,
                                      clock = "bal", handaxe = true }, kind = "route", route = ro.name }
    end
  end
  for _, b in ipairs(r.buffer) do
    if not isHeld(view, b) and not (view.exclude or {})[b] then
      local e = (spec.universal and spec.universal[b]) or (spec.pieces and spec.pieces[b])
      if e then return { aff = b, entry = e, kind = "route", route = ro.name } end
    end
  end
  return nil, r.key .. ": every buffer piece we give is held"
end

--- The pure pick. Returns a plan:
---   picks   ordered { aff, entry, kind = "piece" | "route" | "blocker", why }; the class takes the first (or the first
---           `spec.slots`)
---   prefer  "lock" or "damage": damage when every missing piece we give is being landed by the group, or the group
---           is damage-heavy and this class gives fewer than three pieces
---   level, missing (the pieces missing), covered (missing pieces the group is landing now), kind (the group kind),
---   skipped { aff = why }, routes (the universal routes on offer)
function G.choose(spec, view)
  view = view or {}
  local plan = { picks = {}, missing = {}, covered = {}, skipped = {}, prefer = "lock" }
  plan.level = lockLevel(view)
  plan.kind = G.kind(view.group)
  local cover, landing = G.cover(view.group)
  plan.cover = cover
  local mine, nMine = {}, 0
  for _, aff in ipairs(G.PIECES) do
    if spec.pieces and spec.pieces[aff] then nMine = nMine + 1 end
    if not isHeld(view, aff) then
      plan.missing[#plan.missing + 1] = aff
      if landing[aff] then plan.covered[#plan.covered + 1] = aff end
      local e, why = entryFor(spec, view, aff)
      if e then
        mine[#mine + 1] = { aff = aff, entry = e, open = G.openChannels(view, aff), cover = cover[aff] or 0,
                            landing = landing[aff] or false, order = #mine + 1 }
      else
        plan.skipped[aff] = why
      end
    end
  end
  -- A COMMAND THAT GIVES SEVERAL PIECES (Magi, wave B1: MUDSLIDE at earth 1 and water 2 gives slickness, paralysis
  -- and anorexia at once). An entry may name `covers`, the pieces and blockers this command gives on this cast. Its
  -- cost is then shared by the missing ones it gives (cost / n: three pieces for one 2.30 s cast cost 0.77 s each), so it
  -- sorts before a one-piece cast; and a later pick whose piece an earlier pick already gives is dropped, so the plan
  -- names that cast once, with `covers` = every missing piece it gives. An entry with no `covers` gives its own piece
  -- only (n = 1): the order of Serpent and Shaman is unchanged. A `setup` entry is a first step toward its piece
  -- (its cost is the whole chain); its `covers` are what that first step gives now.
  for _, m in ipairs(mine) do
    local list, own = {}, false
    if type(m.entry.covers) == "table" then
      local seen = {}
      for _, a in ipairs(m.entry.covers) do
        if not seen[a] and (G.IS_PIECE[a] or a == view.blocker) and not isHeld(view, a)
          and not (view.exclude or {})[a] and not (view.resting or {})[a] then
          seen[a] = true
          list[#list + 1] = a
          if a == m.aff then own = true end
        end
      end
    end
    if not own and not m.entry.setup then table.insert(list, 1, m.aff) end
    m.covers = list
    m.unit = (tonumber(m.entry.cost) or 9) / ((not m.entry.setup and #list > 0) and #list or 1)
  end
  -- The group's rules first when they are on (a piece landing now last, then the one the group covers least), then
  -- stick-first when ORDER_BY is "stick", then the cheaper a piece, then the order of G.PIECES.
  local order = {}
  for i, aff in ipairs(G.PIECES) do order[aff] = i end
  table.sort(mine, function(a, b)
    if G.LANDING_LAST and a.landing ~= b.landing then return not a.landing end
    if G.ORDER_BY == "stick" and a.open ~= b.open then return a.open < b.open end
    if G.USE_COVER and a.cover ~= b.cover then return a.cover < b.cover end
    if a.unit ~= b.unit then return a.unit < b.unit end
    return order[a.aff] < order[b.aff]
  end)
  local fresh = 0
  local given = {}
  for _, m in ipairs(mine) do
    if given[m.aff] then
      plan.skipped[m.aff] = "given by the same cast as " .. given[m.aff]
    else
      if not (G.LANDING_LAST and m.landing) then fresh = fresh + 1 end
      local why = string.format("missing; %d cure channel(s) open; group cover %.2f%s", m.open, m.cover,
        m.landing and "; the group is landing it now" or "")
      if #m.covers > 1 then why = why .. "; this cast gives " .. table.concat(m.covers, ", ") end
      if m.entry.setup then why = why .. "; a first step toward it" .. (m.entry.why and (": " .. m.entry.why) or "") end
      plan.picks[#plan.picks + 1] = { aff = m.aff, entry = m.entry, kind = "piece", why = why, landing = m.landing,
                                      covers = m.covers }
      for _, a in ipairs(m.covers) do
        if a ~= m.aff then given[a] = given[a] or m.aff end
      end
    end
  end
  -- Universal routes: a live one comes after the uncovered truelock pieces.
  plan.routes = G.routes(spec, view)
  local routeNote = {}
  for _, ro in ipairs(plan.routes) do
    local p, why = routePiece(spec, view, ro)
    if p then
      -- Day or night is recorded with the pick (ataxia.time, IRE.Time): whether darkshade hurts at night is live check 296.
      -- The darkshade clock of the room says how long (ataxia/023).
      local kill, clockWhy
      if ro.route.needs == "outdoors" and ataxia_darkshadeClock then
        kill, _, _, clockWhy = ataxia_darkshadeClock({ lightwall = view.lightwall == true, outdoors = view.outdoors })
      end
      p.why = "universal route " .. ro.name .. (ro.handaxe and " (handaxe: the class has no " .. ro.route.key .. ")" or "")
        .. (ro.route.needs == "outdoors" and ("; " .. (view.lightwall == true and "lightwall" or "outdoors") .. ", "
          .. tostring(view.daynight or "day or night not read")
          .. (kill and ("; kills after " .. kill .. " s (" .. tostring(clockWhy) .. ")") or "")) or "")
      table.insert(plan.picks, fresh + 1, p)
      fresh = fresh + 1
    else
      routeNote[#routeNote + 1] = why
    end
  end
  plan.routeNote = routeNote
  -- The class blocker after the pieces (weariness against FITNESS, voyria against a passive, ...).
  local b = view.blocker
  if b and not G.IS_PIECE[b] and not isHeld(view, b) and given[b] then
    plan.skipped[b] = "given by the same cast as " .. given[b]
  elseif b and not G.IS_PIECE[b] and not isHeld(view, b) then
    local e, why = entryFor(spec, view, b)
    if e then
      -- Before any piece the group is landing now.
      table.insert(plan.picks, fresh + 1, { aff = b, entry = e, kind = "blocker", why = "the class blocker of the target",
                                            covers = { b } })
      fresh = fresh + 1
    else
      plan.skipped[b] = why
    end
  end
  -- Damage or lock. Every missing piece we can give is being landed by the group: our round is better spent on damage.
  -- A damage-heavy group with a class that gives fewer than three pieces: our pieces alone will not lock him.
  -- UNREACHABLE: allies known, and a missing truelock piece nobody we know can give (G.UNREACHABLE_DAMAGE).
  if G.UNREACHABLE_DAMAGE and view.group and (view.group.count or 0) > 0 then
    local none = {}
    for _, aff in ipairs(plan.missing) do
      if not G.giverOf(spec, view.group, aff) then none[#none + 1] = aff end
    end
    if #none > 0 then plan.unreachable = none end
  end
  if #plan.picks == 0 then
    plan.prefer = "damage"
    plan.preferWhy = "no piece left that this class gives"
  elseif plan.unreachable then
    plan.onDamage = spec.onDamage
    plan.prefer = "damage"
    plan.preferWhy = "the truelock is unreachable: no giver known for " .. table.concat(plan.unreachable, ", ")
      .. " (not this class, no ally's class, none seen landing it)"
  elseif not G.PREFER_DAMAGE then
    plan.prefer = "lock"
  elseif fresh == 0 then
    plan.prefer = "damage"
    plan.preferWhy = "every missing piece we give is being landed by the group"
  elseif plan.kind == "damage" and nMine < 3 then
    plan.prefer = "damage"
    plan.preferWhy = "a damage-heavy group, and this class gives " .. nMine .. " truelock piece(s)"
  end
  return plan
end

-- ---------------------------------------------------------------------------------------------
-- THE LIVE PATH
-- ---------------------------------------------------------------------------------------------
local function prob(aff)
  if getAffProbabilityV3 and affConfigV3 and affConfigV3.enabled ~= false then
    local ok, p = pcall(getAffProbabilityV3, aff)
    if ok and type(p) == "number" then return p end
  end
  if haveAff then return haveAff(aff) and 1 or 0 end
  return (tAffs and tAffs[aff]) and 1 or 0
end

local function outdoors()
  local det = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.details
  if type(det) ~= "table" then return nil end
  for _, d in ipairs(det) do
    if d == "indoors" then return false end
  end
  return true
end

-- The class blockers getLockingAffliction("name") can name (scripts/_groups.yaml, "Offensive Things"). Any other
-- answer (a curse word such as "paralyse") is no affliction key and is ignored: it would never be
-- held, so lockLevel could never say truelock.
G.BLOCKERS = { weariness = true, voyria = true, stupidity = true, recklessness = true, paralysis = true,
               haemophilia = true, confusion = true }

-- The classes that have FITNESS (kb/afflictions/class-cures.md: knights, Monk, Blademaster, Druid, Sentinel; Shikudo and Tekura
-- are the Monk specs ataxia_targetClass names, as ataxia/014 folds them: the pair rule's review of 2026-12-17, finding 2).
G.FITNESS = { Monk = true, Shikudo = true, Tekura = true, Runewarden = true, Infernal = true, Paladin = true, Blademaster = true,
              Druid = true, Sentinel = true }

--- The view of the live target: every piece, the blocker, the universal routes' afflictions.
function G.view(spec, opts)
  opts = opts or {}
  local view = { held = {}, exclude = {}, resting = {} }
  local names = {}
  for _, aff in ipairs(G.PIECES) do names[#names + 1] = aff end
  local b = getLockingAffliction and getLockingAffliction("name") or nil
  if type(b) == "string" and G.BLOCKERS[b] then
    view.blocker = b
    names[#names + 1] = b
  end
  for _, r in pairs(G.UNIVERSAL) do
    names[#names + 1] = r.key
    for _, x in ipairs(r.buffer) do names[#names + 1] = x end
  end
  -- `spec.watch`: other afflictions a piece's `needs` reads from the view (Blademaster: hypochondria, the step before its
  -- impatience; wave B2).
  for _, aff in ipairs(type(spec) == "table" and type(spec.watch) == "table" and spec.watch or {}) do
    names[#names + 1] = aff
  end
  for _, aff in ipairs(names) do view.held[aff] = prob(aff) end
  -- A stand-in (wave B3): an affliction that shuts a piece's cure channel as the piece does counts as that piece.
  for piece, list in pairs(G.STANDS_IN) do
    for _, x in ipairs(list) do
      local p = prob(x.aff)
      view.held[x.aff] = p
      if x.with then
        local w = prob(x.with)
        view.held[x.with] = w
        if w < p then p = w end
      end
      if p > (view.held[piece] or 0) then view.held[piece] = p end
    end
  end
  local cls = ataxiaNDB_getClass and type(target) == "string" and ataxiaNDB_getClass(target) or nil
  view.fitness = cls and G.FITNESS[cls] or false
  view.outdoors = outdoors()
  view.lightwall = (type(ataxia) == "table" and ataxia.lightwall == true) or false
  view.daynight = ataxia and type(ataxia.time) == "table" and ataxia.time.daynight or nil
  view.target = target
  for _, aff in ipairs(opts.exclude or {}) do view.exclude[aff] = true end
  local st = temp()
  local t = now()
  for aff, r in pairs(st.resting) do
    -- A rest belongs to its target: a target change ends it.
    if type(r) == "table" and t < r.untilAt and r.target == target then view.resting[aff] = true else st.resting[aff] = nil end
  end
  view.group = opts.group or G.roster(target)
  return view
end

-- THE CHARGE (review HIGH 1, 2026-12-17): a piece counts only when a SENT round carried it, never when a round was
-- built. The class calls G.charge(aff) after its send, or G.chargeIfSent(serial, aff) with the send serial it read
-- before the send (misc_scripts/031 counts each line that really leaves in ataxiaTemp.sendSerial; a round dropped by
-- the repeat rule or a hold does not count). A piece charged again with no "tar afflicted" line adding it since its
-- last charge did not land: a refusal, a line we do not read, or a command that does not give it. After REPEAT_LIMIT
-- such charges it rests REST seconds on this target, and each rest is said. A piece that lands and is cured again
-- (paralysis eaten off at once) never rests. A streak older than STREAK_GAP seconds starts again (MODEL CHOICE).
G.STREAK_GAP = 15
-- `land` (wave B3, F4): the afflictions whose landing counts for this key, when the key is no affliction (a first step
-- charged under its own key, "setup:impatience", lands as the afflictions of that step: prone and stupidity).
function G.charge(aff, land)
  if type(aff) ~= "string" then return false end
  local st = temp()
  local t = now()
  local s = st.streaks[aff]
  local landed = false
  if s then
    for _, a in ipairs(s.land or { aff }) do
      if (st.landedAt[a] or -math.huge) >= (s.at or 0) then landed = true end
    end
  end
  if s and s.target == target and t - (s.at or 0) <= G.STREAK_GAP and not landed then
    s.n = s.n + 1
  else
    s = { n = 1, target = target, land = type(land) == "table" and land or nil }
    st.streaks[aff] = s
  end
  s.at = t
  s.serial = ataxiaTemp and ataxiaTemp.sendSerial or 0   -- the round this charge belongs to (G.onBlocked)
  if s.n >= G.REPEAT_LIMIT then
    st.resting[aff] = { untilAt = t + G.REST, target = target, chargedAt = t, serial = s.serial, land = s.land }
    st.streaks[aff] = nil
    if ataxiaEcho then
      ataxiaEcho(string.format("Group lock: %s went out %d times and no line showed it land: it rests %d s on %s.",
        aff, G.REPEAT_LIMIT, G.REST, tostring(target)))
    end
    return true
  end
  return false
end

--- Charge `aff` when a line left since `serial` (ataxiaTemp.sendSerial read before the send).
function G.chargeIfSent(serial, aff)
  local now_ = ataxiaTemp and ataxiaTemp.sendSerial or 0
  if now_ > (serial or 0) then return G.charge(aff) end
  return false
end

--- The send serial now (read it before a send).
function G.serial()
  return ataxiaTemp and ataxiaTemp.sendSerial or 0
end

-- "tar afflicted" (tarAffed, ataxia/017): what the tracker added, and when.
function G.onAfflicted(_, added)
  if type(added) ~= "table" then return end
  local st = temp()
  local t = now()
  local rec = ataxiaTemp and ataxiaTemp.giveRec and ataxiaTemp.giveRec.id or false
  for _, a in ipairs(added) do
    if type(a) == "string" then
      -- A block on the next line takes this landing back (G.onBlocked), and only this one: the record id of 017's give.
      st.landedPrev[a] = { v = st.landedAt[a] or false, rec = rec }
      st.landedAt[a] = t
      -- A stand-in that lands is its piece landing (wave B3, F6): bloodfire is the slickness of a Psion's round.
      for piece, list in pairs(G.STANDS_IN) do
        for _, x in ipairs(list) do
          if x.aff == a then st.landedPrev[piece] = { v = st.landedAt[piece] or false, rec = rec }; st.landedAt[piece] = t end
        end
      end
    end
  end
end

-- "tar blocked" (ataxia_attackBlocked, ataxia/017; 2026-12-18): a shield, rebounding, a reflection, a parry, a dodge,
-- a miss or a curseward stopped our attack on `who`. A blocked piece is neither landed nor refused:
--   1. a landing that the block took back (`took`, of 017's give record `recId`) is none again;
--   2. the latest round charged on that target (one send serial and time: the round the block line answers) does not
--      count toward REPEAT_LIMIT for the pieces the block stopped: the ones it took back, or, when it took nothing back
--      (the shield beam, a miss: the whole attack stopped), the ones that have not landed since their charge. A parry
--      of one piece leaves the other pieces of the round counted (review MEDIUM 4). Once per charge. A rest that the
--      blocked send started is lifted and said.
function G.onBlocked(_, who, kind, took, recId)
  if type(who) ~= "string" then return end
  local st = temp()
  local t = now()
  took = type(took) == "table" and took or {}
  local gone = {}
  local function back(x)
    local p = st.landedPrev[x]
    if type(p) == "table" and p.rec == recId and recId ~= nil then
      st.landedAt[x] = p.v or nil
      st.landedPrev[x] = nil
    end
  end
  for _, a in ipairs(took) do
    gone[a] = true
    back(a)
    for piece, list in pairs(G.STANDS_IN) do
      for _, x in ipairs(list) do
        if x.aff == a then back(piece); gone[piece] = true end
      end
    end
  end
  local key = who:lower()
  local function mine(x) return type(x) == "table" and type(x.target) == "string" and x.target:lower() == key end
  -- The latest round on this target: the newest charge time, then the highest send serial.
  local la, ls
  local function consider(at, serial)
    if at and t - at <= G.STREAK_GAP and (la == nil or at > la or (at == la and (serial or 0) > (ls or 0))) then
      la, ls = at, serial or 0
    end
  end
  for _, s in pairs(st.streaks) do if mine(s) then consider(s.at, s.serial) end end
  for _, r in pairs(st.resting) do if mine(r) and r.chargedAt then consider(r.chargedAt, r.serial) end end
  if not la then return end
  local function stopped(aff, landList, at)
    if #took > 0 then
      if gone[aff] then return true end
      for _, x in ipairs(landList or {}) do if gone[x] then return true end end
      return false
    end
    for _, x in ipairs(landList or { aff }) do
      if (st.landedAt[x] or -math.huge) >= at then return false end
    end
    return true
  end
  for aff, r in pairs(st.resting) do
    if mine(r) and r.chargedAt == la and (r.serial or 0) == ls and stopped(aff, r.land, la) then
      st.resting[aff] = nil
      st.streaks[aff] = { n = G.REPEAT_LIMIT - 1, target = r.target, at = la, serial = ls, land = r.land,
        blockedAt = la, blocked = 1 }
      if ataxiaEcho then
        ataxiaEcho(string.format("Group lock: %s does not rest: the last send was blocked (%s), not refused.",
          aff, tostring(kind)))
      end
    end
  end
  for aff, s in pairs(st.streaks) do
    if mine(s) and s.at == la and (s.serial or 0) == ls and s.blockedAt ~= la and stopped(aff, s.land, la) then
      s.blockedAt = la
      s.blocked = (s.blocked or 0) + 1
      s.n = s.n - 1
      if s.n <= 0 then st.streaks[aff] = nil end
    end
  end
end

if registerAnonymousEventHandler then
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.groupLockHandler and killAnonymousEventHandler then killAnonymousEventHandler(ataxiaTemp.groupLockHandler) end
  ataxiaTemp.groupLockHandler = registerAnonymousEventHandler("tar afflicted", function(...) return G.onAfflicted(...) end)
  if ataxiaTemp.groupLockBlockHandler and killAnonymousEventHandler then killAnonymousEventHandler(ataxiaTemp.groupLockBlockHandler) end
  ataxiaTemp.groupLockBlockHandler = registerAnonymousEventHandler("tar blocked", function(...) return G.onBlocked(...) end)
  -- A new target is a new fight: every "said once" line may be said again (the review's state F6).
  if ataxiaTemp.groupLockTargetHandler and killAnonymousEventHandler then killAnonymousEventHandler(ataxiaTemp.groupLockTargetHandler) end
  ataxiaTemp.groupLockTargetHandler = registerAnonymousEventHandler("changed target", function() return G.forgetSaid() end)
end

--- The live pick. opts = { exclude = { aff, ... }, group = roster (tests) }. Returns the plan (G.choose's), with
--- plan.line, one text line of the choice. Never nil.
function G.pick(spec, opts)
  local view = G.view(spec, opts)
  local plan = G.choose(spec, view)
  plan.view = view
  if plan.kind == "none" then
    say("solo", "no ally known in the room (party, friend or same city): the solo order.")
  end
  G.sayUnreachable(plan)
  plan.line = G.planLine(plan, view)
  return plan
end

--- The unreachable truelock, said once a target for each set of missing pieces with no giver (G.pick; Magi's `sr`).
function G.sayUnreachable(plan)
  if type(plan) == "table" and plan.unreachable and plan.preferWhy then
    -- What the class really does then (the review's state F5): Shaman its own curse order, Serpent its old chain.
    say("unreachable:" .. table.concat(plan.unreachable, ","), plan.preferWhy .. ": " .. tostring(plan.onDamage or "damage")
      .. " until a giver is known.")
  end
end

--- A new fight (a target change, our target's death: trigger 401): the "said once" lines may be said again.
function G.forgetSaid()
  temp().said = {}
end

--- The plan's one text line (pure: a class that builds its plan with G.view and G.choose, Magi's `sr`, uses it too).
function G.planLine(plan, view)
  local first = plan.picks[1]
  local resting = {}
  for aff in pairs(view.resting) do resting[#resting + 1] = aff end
  table.sort(resting)
  return string.format("%s | group %s (%d allies, %d on target) | missing %s%s%s | %s",
    plan.level, plan.kind, view.group.count or 0, view.group.onTarget or 0,
    (#plan.missing > 0) and table.concat(plan.missing, ", ") or "none",
    (#plan.covered > 0) and (" (landing: " .. table.concat(plan.covered, ", ") .. ")") or "",
    (#resting > 0) and (" (resting: " .. table.concat(resting, ", ") .. ")") or "",
    first and (plan.prefer == "damage" and ("damage: " .. tostring(plan.preferWhy)) or ("gives " .. ((first.covers and #first.covers > 1) and table.concat(first.covers, "+") or first.aff) .. ": " .. first.why))
      or "nothing to give: the class's finisher or damage")
end

--- The state, on demand: `lua ataxiaGroupLock.status(spec)` (a class may pass its spec).
function G.status(spec)
  -- The view and the pure pick: a status never charges a piece and never says the solo line.
  local view = G.view(spec or { pieces = {} })
  local plan = G.choose(spec or { pieces = {} }, view)
  plan.view = view
  plan.line = plan.line or string.format("%s | group %s (%d allies, %d on target) | missing %s", plan.level, plan.kind,
    view.group.count or 0, view.group.onTarget or 0, (#plan.missing > 0) and table.concat(plan.missing, ", ") or "none")
  if ataxiaEcho then
    ataxiaEcho("Group lock: " .. plan.line)
    for _, ally in ipairs(plan.view.group.allies or {}) do
      local g = {}
      for aff in pairs(ally.giving) do g[#g + 1] = aff end
      table.sort(g)
      local r = {}
      for aff in pairs(ally.reported or {}) do r[#r + 1] = aff end
      table.sort(r)
      ataxiaEcho(string.format("  %s: %s (%s, from the player database), %s%s%s", ally.name, tostring(ally.class),
        tostring(ally.role), ally.friend and "party/friend" or "same city",
        (#g > 0) and ("; calling " .. table.concat(g, ", ")) or "",
        (#r > 0) and ("; reports the target has " .. table.concat(r, ", ")) or ""))
    end
  end
  return plan
end
