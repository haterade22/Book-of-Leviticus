--[[mudlet
type: script
name: LeviBard
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Bard
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
================================================================================
BARD OFFENSE SYSTEM
================================================================================

REQUIRED READING before modifying:
- .claude/classes/lock_types.md (lock definitions)
- .claude/classes/bard.md      (class mechanics)

Lock progression: Softlock -> Venomlock -> Hardlock -> Truelock (voyria)
See lock_types.md for affliction requirements and escape routes.

ATTACK STRUCTURE (per balance):
- BLADE <move> <target> <limb?> <refrain>  : Main blade attack (bladedance skill)
  Moves: highsun, jab, heelsnap, flick, punctuate, sunset, sunrise
- Refrain delivery is via blade moves (not a separate queue)

DISPATCH FUNCTIONS:
- bard.dispatchOne()  : Blade attack set 1 — sunrise kill route, sunset tempo
- bard.dispatchTwo()  : Blade attack set 2 — tempo-gated sunset, shorter chain

ALIASES (via tempAlias):
- bardstatus : Status display
- bardreset  : Reset all state and bare globals
- barddebug  : Toggle debug echo
- bardecho   : Toggle per-attack echo

BACKWARD-COMPAT GLOBALS:
- levibardone() / levibardtwo() — wrappers at bottom of file

BARE GLOBALS owned by triggers (do not move to bard.state):
- bardtempostance, bardsunset, bardsunrise, bladefinale, bardtemposequence
- bardtempo       (written by tempo triggers + login)
- rapierdamage    (read by 008_Sunrise.lua and 009_SunSet.lua for lb updates)
- envenomList     (read by external envenom queue system)
================================================================================
]]--

-- =============================================================================
-- SECTION 1: NAMESPACE & STATE
-- =============================================================================

bard = bard or {}
bard.state  = bard.state  or {}
bard.config = bard.config or {}

-- Dispatch-owned state (preserved across reloads via `or`)
bard.state.lastRefrain = bard.state.lastRefrain or nil
bard.state.lastAttack  = bard.state.lastAttack  or nil

-- Fallback init for trigger-written globals.
-- Triggers own these after first fire; this just ensures they exist on load.
bardtempostance   = bardtempostance   or "none"
bardsunset        = bardsunset        or false
bardsunrise       = bardsunrise       or false
-- The finale gate is per target: blade_dance/012 stores the NAME of the target whose crescendo is at hand. A reload
-- starts with none (the second review of the Bard phase 2: a finale at hand on A was sent at B).
bladefinale       = false
bardtemposequence = bardtemposequence or 0
bardtempo         = bardtempo         or false

-- =============================================================================
-- SECTION 2: CONFIG
-- =============================================================================

bard.config.debug = bard.config.debug or false
-- nil-guard (not `or`) because false is a valid value
bard.config.echoStrategy = (bard.config.echoStrategy == nil) and true or bard.config.echoStrategy

-- =============================================================================
-- SECTION 3: CONSTANTS
-- =============================================================================

-- Refrain priority table — first entry whose aff is missing on target wins. Each song's own record states what
-- it gives as a refrain (SOURCE, re-captured 2026-12-16: kb/raw/abadmin/composition_<song>_<id>@2026-12-16.txt,
-- "When refrained: gives ..."; kb/combat/bard-composition.md). Nomos gives none: it breaks shield, prismatic or
-- rebounding (the _refrainOverride below).
bard.REFRAIN_AFFS = {
  { aff = "paralysis",   song = "paean"     },
  { aff = "asthma",      song = "ode"       },
  { aff = "slickness",   song = "ghazal"    },
  { aff = "lethargy",    song = "elegy"     },
  -- Prosodion is not in the REFRAIN record (3172); its own record says "When refrained: gives sensitivity"
  -- (composition_prosodion_3186@2026-12-16.txt), seen in
  -- kb/raw/logs/2026-11-01_nikita_depthswalker-vs-bard_win_kAQnlFAW.txt:3143. With the hearer's deafness up it
  -- only strips deafness (2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt:763-764).
  { aff = "sensitivity", song = "prosodion" },
  { aff = "dizziness",   song = "bhajan"    },
  { aff = "addiction",   song = "gusheh"    },
}
bard.REFRAIN_FALLBACK = "paean"

-- THE SOLO ORDER OF THE LOCK REFRAINS (wave B3, 2026-12-18; simulated before it was built: tools/sim/bard/bard_sim.py
-- fork zz_b3o against zz_b2, .claude/classes/bard.md "Kill routes (all)"). The truelock pieces a refrain gives (asthma,
-- paralysis, slickness) go in the order the target cures them LATEST first: the piece he cures last stays, and the one
-- he cures first is given when the others already stand. Paralysis-first paid a paean on almost every move, so asthma
-- was refrained only in the moments paralysis stood. Without a confident opponent model the order is FIXED: the
-- package's default curing (ataxia/001 ataxia_defaultCuringPrios: asthma 7, paralysis 3, slickness 3; the opponent
-- model's own prior and DEFAULT order) cures asthma last, so asthma first. That is not an adaptation (a DEFAULT source
-- does not adapt). With a confident model (ataxiaOpponent.confident), his own learned order (ataxiaOpponent.rank).
-- `lua bard.config.soloOrder = "table"` gives zz and xx the order of bard.REFRAIN_AFFS back (paralysis first). The group
-- round (sr, bard/002) keeps bard.REFRAIN_AFFS: its piece order is the group lock engine's.
bard.SOLO_LOCK_ORDER = { "asthma", "paralysis", "slickness" }
bard.config.soloOrder = bard.config.soloOrder or "cure"

-- THE SPEC (board question ach-16, open on 2026-12-18: "As a Bard, do you fight as Sagas or Woe (or both)?"). The code
-- was built for Sagas (our Bard's SKILLS of 2026-12-16, .claude/classes/bard.md "Skills"). Woe's kill is RECITE SLITH
-- (kb/raw/abadmin/woe_slith_3228.txt: the same pre checks, not usable paralysed, bypasses shield, faster with more
-- crescendo, 16 s of voice); Sagas' is RECITE ENDBRINGER (sagas_endbringer_3201.txt, 25 s). The answer is this one
-- setting: `lua bard.setting("spec", "woe")` (saved; `lua bard.config.spec = "woe"` holds for the session only).
bard.KILLS = { sagas = { verb = "endbringer", voice = 25 }, woe = { verb = "slith", voice = 16 } }
bard.config.spec = bard.config.spec or "sagas"
function bard.killSpec()
  return bard.KILLS[bard.config.spec] or bard.KILLS.sagas
end

-- Affliction list used for bardflick decision
bard.FLICK_AFF_LIST = {
  "paralysis", "asthma", "weariness", "clumsiness", "impatience",
  "addiction", "nausea", "generosity", "heathleech", "confusion",
  "recklessness", "diminished", "haemophilia", "sensitivity",
}
bard.FLICK_AFF_THRESHOLD = 3

-- =============================================================================
-- SECTION 4: HELPERS
-- =============================================================================

function bard.hasAff(aff)
  return haveAff(aff)
end

--- V1 fallback for rebounding on TARGET.
--- GMCP timing gap: balance fires before text triggers in same data chunk,
--- so haveAff() may return false for a frame. V1 fallback prevents missed blocks.
function bard.hasRebounding()
  return haveAff("rebounding") or (tAffs and tAffs.rebounding)
end

--- V1 fallback for shield on TARGET (same GMCP timing gap)
function bard.hasShield()
  return haveAff("shield") or (tAffs and tAffs.shield)
end

function bard.echo(text)
  cecho("\n<medium_purple>[<plum>Bard<medium_purple>]<reset> " .. text)
end

function bard.decho(text)
  if bard.config.debug then bard.echo(text) end
end

-- =============================================================================
-- SECTION 5: PREP CALCULATION (extracted, deduplicated)
-- =============================================================================

--[[
  Calculate which limbs are "prepped" (one more rapier hit would break them).
  Sets bard._preppedHead/Torso/LeftArm/RightArm/LeftLeg/RightLeg.

  IMPORTANT: Also sets the bare global `rapierdamage` — triggers 008_Sunrise and
  009_SunSet read this global directly to update lb[target].hits on attack land.
  Do not remove the bare global assignment.
]]--
function bard.calcPreps()
  -- A target with no limb record yet (the first press of a fight) threw here, so the round sent nothing: the
  -- press gate found it when zz got its Bard branch (2026-12-16). Start the record as dwbRunie and rw2h do. With no
  -- measured rapier hit yet (limb/004 sets it), nothing counts as prepped (0).
  local rd = (ataxiaTables and ataxiaTables.limbData and ataxiaTables.limbData.bardRapier) or 0
  lb = lb or {}
  if not lb[target] then lb[target] = { hits = {} } end
  if not lb[target].hits then lb[target].hits = {} end
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    lb[target].hits[limb] = lb[target].hits[limb] or 0
  end
  local hits = lb[target].hits

  -- Keep bare global alive for trigger reads
  rapierdamage = rd

  bard._rapierdamage    = rd
  bard._preppedHead     = hits["head"]      + rd >= 100 and not tAffs.damagedhead
  bard._preppedTorso    = hits["torso"]     + rd >= 100 and not tAffs.mildtrauma
  bard._preppedLeftLeg  = hits["left leg"]  + rd >= 100 and not tAffs.damagedleftleg
  bard._preppedRightLeg = hits["right leg"] + rd >= 100 and not tAffs.damagedrightleg
  bard._preppedRightArm = hits["right arm"] + rd >= 100 and not tAffs.damagedrightarm
  bard._preppedLeftArm  = hits["left arm"]  + rd >= 100 and not tAffs.damagedleftarm
end

-- =============================================================================
-- SECTION 6: REFRAIN SELECTION (extracted, deduplicated)
-- =============================================================================

--[[
  Select the optimal refrain to deliver this attack.
  Returns the song name string. Iterates REFRAIN_AFFS in priority order,
  picking the first affliction the target does not have.
]]--
-- `skip` (optional): the affliction the blade move gives by itself (bard.bladeAff). The refrain never
-- repeats it: Salisa paired highsun-head-from-the-back (paralysis) with ode or ghazal, never paean, all four
-- times (kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md).
-- `order` (optional): the rows to try, in order (bard.soloOrder); bard.REFRAIN_AFFS by default.
function bard.selectRefrain(skip, order)
  order = order or bard.REFRAIN_AFFS
  for _, entry in ipairs(order) do
    if entry.aff ~= skip and not haveAff(entry.aff) then
      bard.state.lastRefrain = entry.song
      return entry.song
    end
  end
  -- Every refrain affliction is held. The fallback still re-gives one if it is cured while our attack is in
  -- flight, but never the one the move gives by itself: paean -> ode when the move gives paralysis.
  for _, entry in ipairs(order) do
    if entry.aff ~= skip and (entry.song == bard.REFRAIN_FALLBACK or skip == "paralysis") then
      bard.state.lastRefrain = entry.song
      return entry.song
    end
  end
  bard.state.lastRefrain = bard.REFRAIN_FALLBACK
  return bard.REFRAIN_FALLBACK
end

-- What a blade move gives by itself from our dance position. The game records: AB BLADEDANCE HIGHSUN
-- (kb/raw/abadmin/bladedance_highsun_3165.txt, "the first affliction that your foe does not have from"),
-- JAB (3150), HEELSNAP (3162). A front jab at an arm and a front heelsnap break the limb (no affliction).
-- Every one was seen landing as stated in the two Salisa logs (the write-up's table).
bard.BLADE_AFFS = {
  highsun = {
    head = { front = { "clumsiness", "weariness", "recklessness" }, side = { "addiction", "generosity", "confusion" },
             back = { "paralysis", "generosity", "diminished" } },
    arm  = { front = { "clumsiness", "weariness", "haemophilia" }, side = { "weariness", "clumsiness", "healthleech" },
             back = { "paralysis", "healthleech", "sensitivity" } },
  },
  jab = {
    torso = { front = { "nausea" }, side = { "asthma" }, back = { "anorexia" } },
    arm   = { side = { "clumsiness" }, back = { "weariness" } },
  },
  heelsnap = {
    left  = { side = { "healthleech" }, back = { "hamstrung" } },
    right = { side = { "sensitivity" }, back = { "hamstrung" } },
  },
}

-- Our position in the dance. The tempo triggers (triggers/.../tempo/001-004) write bardtempo; before the first
-- move it is unset, and the dance starts at the front (AB BLADEDANCE FOOTWORK).
function bard.position()
  if bardtempo == "side" or bardtempo == "back" then return bardtempo end
  return "front"
end

function bard.bladeAff(move, limb)
  local byLimb = bard.BLADE_AFFS[move]
  if not byLimb then return nil end
  local key = limb
  if limb == "left arm" or limb == "right arm" then key = "arm" end
  local list = byLimb[key] and byLimb[key][bard.position()]
  if not list then return nil end
  for _, aff in ipairs(list) do
    if not haveAff(aff) then return aff end
  end
  return nil
end

-- The refrain for this round's move. bard._refrainOverride (set by a dispatcher for one round) wins: nomos
-- when the target's rebounding is up and its shield is not.
function bard.refrainFor(move, limb)
  if bard._refrainOverride then
    bard.state.lastRefrain = bard._refrainOverride
    return bard._refrainOverride
  end
  local order, why = bard.soloOrder()
  bard.state.orderWhy = why
  return bard.selectRefrain(bard.bladeAff(move, limb), order)
end

-- The solo refrain rows in the order of the round (SOLO_LOCK_ORDER above), and why, for the decision log. Every call to
-- the opponent model is guarded: a fault there gives the fixed order, never an error in a round.
function bard.soloOrder()
  if bard.config.soloOrder == "table" then
    return bard.REFRAIN_AFFS, "order: the table, paralysis first (bard.config.soloOrder)"
  end
  local lock, why = bard.SOLO_LOCK_ORDER, nil
  local O = ataxiaOpponent
  local okc, ok, conf, reason = false, false, 0, "no opponent model"
  if O and O.confident and type(target) == "string" then okc, ok, conf, reason = pcall(O.confident, target) end
  if okc and ok and O.rank then
    local pos, rank, list = {}, {}, {}
    for i, aff in ipairs(bard.SOLO_LOCK_ORDER) do
      local okr, r = pcall(O.rank, target, aff)
      pos[aff], rank[aff], list[i] = i, (okr and tonumber(r)) or 0, aff
    end
    table.sort(list, function(x, y)
      if rank[x] ~= rank[y] then return rank[x] > rank[y] end
      return pos[x] < pos[y]
    end)
    lock = list
    local parts = {}
    for _, a in ipairs(list) do parts[#parts + 1] = a .. " " .. rank[a] end
    why = string.format("order source MODEL conf %.2f: he cures %s last (rank %s; higher = cured later)",
      tonumber(conf) or 0, list[1], table.concat(parts, ", "))
  else
    if okc and conf ~= nil then
      why = string.format("order DEFAULT (model not confident: %s): %s", tostring(reason), table.concat(lock, " > "))
    else
      why = "order DEFAULT (no opponent model): " .. table.concat(lock, " > ")
    end
  end
  local rows, inLock = {}, {}
  for _, aff in ipairs(lock) do inLock[aff] = true end
  for _, aff in ipairs(lock) do
    for _, e in ipairs(bard.REFRAIN_AFFS) do
      if e.aff == aff then rows[#rows + 1] = e end
    end
  end
  for _, e in ipairs(bard.REFRAIN_AFFS) do
    if not inLock[e.aff] then rows[#rows + 1] = e end
  end
  return rows, why
end

-- =============================================================================
-- SECTION 7: SHARED PRE-DISPATCH SETUP
-- =============================================================================

--[[
  Common preamble run at the start of both dispatch functions.
  Sets up analysis globals, runs limb prep calculation.
]]--
function bard.preDispatch()
  bard.onSettings()
  -- Bare global fallback guards (triggers own these; this just protects from nil)
  bardtempostance   = bardtempostance   or "none"
  bardsunset        = bardsunset        or false
  bardsunrise       = bardsunrise       or false
  bladefinale       = bladefinale       or false
  bardtemposequence = bardtemposequence or 0

  -- External analysis hooks
  getLockingAffliction()
  checkTargetLocks()

  -- Bardflick threshold check
  if checkAffList(bard.FLICK_AFF_LIST, bard.FLICK_AFF_THRESHOLD) then
    bardflick = true
  else
    bardflick = false
  end

  -- envenomList stays bare global — consumed by external envenom queue
  envenomList = {}

  -- Limb prep calculation (also refreshes rapierdamage bare global)
  bard.calcPreps()
end

-- =============================================================================
-- SECTION 8: COMBAT ECHO
-- =============================================================================

--[[
  Per-attack echo showing current decision. Gated by bard.config.echoStrategy.
]]--
function bard.combatEcho()
  local r   = bard.state.lastRefrain or "?"
  local atk = bard.state.lastAttack  or ""

  -- Extract readable command name from the attack string
  local cmd = atk:match("blade (%a+)") or (atk:find(";jab ") and "jab") or atk:match(";(%a+)") or "?"

  -- Tempo display
  local tempoStr = ""
  if bardtempo and bardtempo ~= false then
    tempoStr = " <dim_grey>tempo:<reset>" .. tostring(bardtempo)
    if bardtempostance and bardtempostance ~= "none" then
      tempoStr = tempoStr .. "/" .. bardtempostance .. "[" .. tostring(bardtemposequence or 0) .. "]"
    end
  end

  -- Crescendo / FINALE display
  local cStr = ""
  if tAffs and tAffs.crescendo and tAffs.crescendo ~= 0 and tAffs.crescendo ~= false then
    if bladefinale then
      cStr = " <red>[FINALE]"
    else
      cStr = " <orange>[CRES:" .. tostring(tAffs.crescendo) .. "]"
    end
  end

  -- Sunset / Sunrise flags
  local flagStr = ""
  if bardsunset  then flagStr = flagStr .. " <yellow>[SUNSET]"  end
  if bardsunrise then flagStr = flagStr .. " <cyan>[SUNRISE]" end

  local text = "\n<medium_purple>[<plum>Bard<medium_purple>]<reset> "
    .. "<white>" .. cmd .. "<reset> "
    .. "<dim_grey>refrain:<reset>" .. r
    .. tempoStr .. cStr .. flagStr
  -- Only a change is said (v4.7.702, the quieter PvP press; test_press_echo_gate): a held key repeats nothing.
  if ataxia_echoOnChange then ataxia_echoOnChange("bard:solo", text, function(t) cecho(t) end) else cecho(text) end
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

-- The inputs of the attack chain, as one line (read only while recording). The chain's own condition is
-- quoted beside it: ph/pt/pla/pra/pll/prl = the head, torso, left arm, right arm, left leg, right leg is
-- prepped (one more rapier hit breaks it).
local function bdFacts(refrain)
  -- The refrain's order names what it read from the opponent model (bard.soloOrder): "order source MODEL conf 0.70: ...".
  return string.format("prepped head %s torso %s left arm %s right arm %s left leg %s right leg %s | shield %s rebounding %s | finale %s sunset %s sunrise %s crescendo %s | tempo %s %s %s | refrain %s (%s)",
    tostring(bard._preppedHead), tostring(bard._preppedTorso), tostring(bard._preppedLeftArm), tostring(bard._preppedRightArm),
    tostring(bard._preppedLeftLeg), tostring(bard._preppedRightLeg), tostring(bard.hasShield()), tostring(bard.hasRebounding()),
    tostring(bladefinale), tostring(bardsunset), tostring(bardsunrise), tostring(tAffs and tAffs.crescendo),
    tostring(bardtempo), tostring(bardtempostance), tostring(bardtemposequence), tostring(refrain),
    tostring(bard.state.orderWhy or "order not read"))
end

-- =============================================================================
-- SECTION 8b: THE DECISION MODEL'S OWN ROUNDS (phase 2 of the adaptive offense, 2026-12-16)
-- The rungs and the simulation behind them: .claude/classes/bard.md, "Adaptive offense".
-- =============================================================================

-- The pickups combatQueue puts first ("g body", "g gold"; ataxia/003_Queueing_Related.lua combatQueue) are no
-- part of a Bard duel round: they made the alias longer and the round is ONE queue entry now (the round shim,
-- ataxia_roundDeliver, sends Bard rounds as one server alias). Everything else combatQueue adds (stand, parry,
-- the chase step) stays.
bard.PICKUPS = { ["g body"] = true, ["g gold"] = true }

function bard.roundPrefix()
  local pre = combatQueue() or ""
  local sep = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  local out = {}
  local esc = sep:gsub("%p", "%%%0")
  for piece in (pre .. sep):gmatch("(.-)" .. esc) do
    local p = piece:match("^%s*(.-)%s*$")
    if p ~= "" and not bard.PICKUPS[p:lower()] then out[#out + 1] = p end
  end
  if #out == 0 then return "" end
  return table.concat(out, sep) .. sep
end

-- The truelock: both SLITH recitals began in one (log A :771, log B :714 of
-- kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_*.txt: "IMP AST ... PAR SLCK ... ANO"). The gate is
-- the truelock until a log shows a weaker gate working (the blind challenge of 2026-12-16).
bard.SAGA_GATE = { "paralysis", "asthma", "anorexia", "slickness", "impatience" }
-- RECITE ENDBRINGER: "25.00 seconds of voice balance" (kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt:48).
bard.VOICE_SECS = 25
-- The dispatcher hold after the recital WENT OUT (the send wrapper counted it, ataxiaTemp.sendSerial). An attack round
-- would wipe the queued recital (queue addclearfull) or break the channel ("take all of your focus", ENDBRINGER). It
-- lasts while the recital waits in the queue (up to RECITE_QUEUED_MAX_SECS, below), then 3 s from the line that ran it
-- (ataxia_bardQueueRan), which also starts the voice clock. Our own recital lines are not captured (live check 258); a
-- recital line of ours, once captured, calls bard.reciteSeen() and extends the hold to the channel bound,
-- 15 s (one round plus the simulator's 12 s channel at one stack, ASSUMPTION, tools/sim/bard/params.json saga_t1).
-- The hold ends early on a new target, on a lost truelock, on `bardreset`; combatQueue's own responses (the
-- cheese shield, Deliverance) still run during it.
bard.RECITE_HOLD_SECS = 3
bard.RECITE_CHANNEL_SECS = 15
-- FINALE: five stacks (kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt:13). The round does not count them: the
-- game says so (blade_dance/012, "your crescendo is at hand", sets bladefinale). Kept for the status screen.
bard.FINALE_STACKS = 5
-- The song our performance plays. Login composes "paean sonata scherzo maqam prelude" (login/001_Login_Function.lua),
-- so paean unless the player sets another (`lua bard.config.song = "bhajan"`); no game line names it yet.
bard.config.song = bard.config.song or "paean"

local function now() return (getEpoch and getEpoch()) or os.time() end

function bard.crescendo()
  local c = tAffs and tAffs.crescendo
  if c == true then return 1 end -- an old true (herbs/006 reads it as one stack)
  return tonumber(c) or 0
end

-- One crescendo stack on our target. Two triggers can see one hit: our flick's own line (blade_dance/004_Flick) and
-- the game's build line on our target (blade_dance/011). When the OTHER source counted within 0.25 s, it is the same
-- hit and counts once. No cap at five (six stacks seen, log A :823). Below five no finale is at hand, so the gate
-- (bladefinale, set only by the game's line in blade_dance/012) is cleared.
bard.CRESCENDO_SAME_HIT_SECS = 0.25
function ataxia_bardCrescendoStep(source)
  tAffs = tAffs or {}
  ataxiaTemp = ataxiaTemp or {}
  local t = now()
  local last = ataxiaTemp.bardCresStep
  if last and last.source ~= source and t - last.at < bard.CRESCENDO_SAME_HIT_SECS then
    ataxiaTemp.bardCresStep = nil
    return false
  end
  tAffs.crescendo = (tonumber(tAffs.crescendo) or 0) + 1
  ataxiaTemp.bardCresStep = { source = source, at = t }
  -- Our flick's own line: bard.wantFlick waits FLICK_GAP_SECS from here (the game's line, not the press).
  if source == "flick" then ataxiaTemp.bardFlickAt = { target = target, at = t } end
  if tAffs.crescendo < bard.FINALE_STACKS then bladefinale = false end
  return true
end

-- The lock pieces the target lacks, for the gate and its record.
function bard.sagaMissing()
  local missing = {}
  for _, a in ipairs(bard.SAGA_GATE) do
    if not haveAff(a) then missing[#missing + 1] = a end
  end
  return missing
end

function bard.voiceLeft()
  local at = ataxiaTemp and ataxiaTemp.bardVoiceAt
  if not at then return 0 end
  -- The spec's own voice balance (bard.killSpec: Sagas 25 s = VOICE_SECS, Woe 16 s).
  return math.max(0, at + (bard.killSpec().voice or bard.VOICE_SECS) - now())
end

-- While the recital waits in the queue (prone, stunned), no round may wipe it, so the hold lasts until the game runs
-- it or this bound passes; then it was never recited, and no voice clock starts (the second review).
bard.RECITE_QUEUED_MAX_SECS = 6

local function reciteClear(T)
  T.bardReciteAt, T.bardReciteTarget, T.bardReciteUntil, T.bardRecitePending = nil, nil, nil, nil
end

-- The hold, or false with the reason it ended (each end clears it).
function bard.reciteHeld()
  local T = ataxiaTemp
  local at = T and T.bardReciteAt
  if not at then return false end
  local why
  if T.bardReciteTarget ~= target then
    why = "the target changed"
  elseif #bard.sagaMissing() > 0 then
    why = "the truelock was lost: " .. table.concat(bard.sagaMissing(), ", ")
  elseif T.bardRecitePending then
    if now() - at >= bard.RECITE_QUEUED_MAX_SECS then
      why = "the queued recital did not run in " .. bard.RECITE_QUEUED_MAX_SECS .. " s (no voice spent)"
    end
  elseif now() - at >= (T.bardReciteUntil or bard.RECITE_HOLD_SECS) then
    why = "its bound passed"
  end
  if why then
    reciteClear(T)
    return false, why
  end
  return true
end

-- The game ran a queued command (clean-up/001_Queue_Scanning.lua, "[System]: Running queued <type> command: <cmd>").
-- When it is our queued recital (the command itself, or the round alias that holds it), the recital started: the
-- voice clock (25 s) starts now, and the hold runs RECITE_HOLD_SECS more from here.
function ataxia_bardQueueRan(cmd)
  local T = ataxiaTemp
  if not (T and type(cmd) == "string") then return false end
  local low = cmd:lower():match("^%s*(.-)%s*$")
  -- What ran: the alias body when it names one of our round aliases, else the command itself.
  local al = T.roundSend and T.roundSend.aliases and T.roundSend.aliases[low]
  local text = (al and type(al.text) == "string") and al.text:lower() or low
  -- A Bard round ran: the game shows its run lines (CONFIG SHOWQUEUEALERTS), so a stamp may wait for them.
  if text:find("blade ", 1, true) or text:find("recite ", 1, true) then T.bardRunSeen = true end
  -- The prosodion strip ran: its bound (DEAF_STRIP_SECS) starts now, not at the send (a strip wiped before it ran
  -- spent nothing; the tier-1 review of 3c96cba22, F1).
  local SP = T.bardDeafStripPending
  if SP and text:find("torso prosodion", 1, true) then
    T.bardDeafStripPending = nil
    if SP.target == target and not (T.bardDeafStrip and T.bardDeafStrip.target == target) then
      T.bardDeafStrip = { target = target, at = now() }
    end
  end
  if not T.bardRecitePending then return false end
  local verb = "recite " .. bard.killSpec().verb -- endbringer (Sagas) or slith (Woe): bard.config.spec, board ach-16
  local ours = low:find(verb, 1, true) ~= nil -- anywhere: the queue may prefix freestand (review of 1805ee08)
  if not ours then
    local a = T.roundSend and T.roundSend.aliases and T.roundSend.aliases[low]
    ours = a ~= nil and type(a.text) == "string" and a.text:lower():find(verb, 1, true) ~= nil
  end
  if not ours then return false end
  T.bardRecitePending = nil
  T.bardVoiceAt, T.bardReciteAt = now(), now()
  return true
end

-- Clear the finale gate: a target change (016 targetresetafflictionslevi), our death (407), the target's death (401).
function ataxia_bardFinaleClear(why)
  bladefinale = false
  -- The stall clock belongs to one fight (bard.stallState; the review of 2e23a3895, MEDIUM).
  if ataxiaTemp then ataxiaTemp.bardStall = nil end
  bard.state.finaleClearedBy = why
end

-- Is the finale at hand on the CURRENT target (blade_dance/012 stored its name)?
function bard.finaleAtHand()
  return type(bladefinale) == "string" and type(target) == "string" and bladefinale:lower() == target:lower()
end

-- A recital line of ours (to be wired when live check 258 captures it): the channel runs, so hold to its bound.
function bard.reciteSeen()
  if ataxiaTemp and ataxiaTemp.bardReciteAt then ataxiaTemp.bardReciteUntil = bard.RECITE_CHANNEL_SECS end
end

-- Did the line leave Mudlet? The send wrapper (misc_scripts/031) counts each line it really sends in
-- ataxiaTemp.sendSerial; it drops some (the prone-shield hold, a slowed round's gap, a repeated round). With no
-- wrapper loaded, Mudlet's own send drops nothing.
function bard.sendCounted(cmd)
  ataxiaTemp = ataxiaTemp or {}
  local before = ataxiaTemp.sendSerial or 0
  send(cmd)
  if not ataxia_sendWrapped then return true end
  return (ataxiaTemp.sendSerial or 0) ~= before
end

-- The finale each song gives, and when the decision model wants it (the FINALE record, live AB of 2026-12-16).
-- Paean's reeling lost against the plain Sunset route in 9 of 13 simulated victims, and ode, ghazal, elegy and
-- prosodion give no duel lock piece, so their finale is never chosen here.
function bard.finaleWanted(song)
  if song == "bhajan" then
    -- Stupidity, epilepsy, and no focus balance with head trauma: it stands in for impatience.
    if tAffs.damagedhead and haveAff("paralysis") and haveAff("slickness") and not haveAff("impatience") then
      return true, "bhajan: head damaged, paralysis and slickness held, impatience gone (the focus knock replaces it)"
    end
    return false, "bhajan: needs a damaged head, paralysis and slickness, and impatience gone"
  elseif song == "nomos" then
    if tAffs.damagedleftleg or tAffs.damagedrightleg then return true, "nomos: mangles a level-two leg" end
    return false, "nomos: no leg at level two"
  elseif song == "gusheh" then
    if tAffs.damagedleftarm or tAffs.damagedrightarm then return true, "gusheh: mangles a level-two arm" end
    return false, "gusheh: no arm at level two"
  elseif song == "paean" then
    return false, "paean: reeling lost to the plain Sunset route in the model (bard.md, 'What the simulation says')"
  end
  return false, tostring(song) .. ": its finale gives no duel lock piece"
end

-- The prosodion strip of a deaf target (above), its own round: one queue entry, a blade jab at the torso carrying the
-- prosodion refrain. True when it took the round; "wait" under a shield or rebounding (the chain's nomos strips those
-- first, then the next round strips the deafness: the simulator's pre_saga); false when the recital may go.
function bard.deafStripRound(prefix, row)
  ataxiaTemp = ataxiaTemp or {}
  local D = ataxiaTemp.bardDeafStrip
  if D and D.target ~= target then D = nil; ataxiaTemp.bardDeafStrip = nil end
  if not bard.targetDeaf() then
    ataxiaTemp.bardDeafStrip, ataxiaTemp.bardDeafStripPending = nil, nil
    return false
  end
  if bard.hasShield() or bard.hasRebounding() then
    wSkip("prosodion strip", "the target reads as deaf, but its shield or aura goes first | %s", row)
    return "wait"
  end
  if D and now() - D.at >= bard.DEAF_STRIP_SECS then
    if not D.said then
      D.said = true
      local msg = string.format("[Bard] %s still reads as deaf %d s after our prosodion went out: reciting anyway.",
        tostring(target), bard.DEAF_STRIP_SECS)
      if ataxiaEcho then ataxiaEcho(msg) end
    end
    wSkip("prosodion strip", "still deaf after %d s: the recital goes anyway | %s", bard.DEAF_STRIP_SECS, row)
    return false
  end
  if wTop() then wPick("prosodion strip", "truelock held, the target reads as deaf (tAffs.deafness): prosodion first | %s", row) end
  local cmd = "blade jab " .. target .. " torso prosodion"
  bard.state.lastAttack, bard.state.lastRefrain = cmd, "prosodion"
  if bard.sendCounted("queue addclearfull freestand " .. prefix .. "wield left lyre;wield right rapier;" .. cmd) then
    if not ataxiaTemp.bardDeafStrip then
      if ataxiaTemp.bardRunSeen then
        -- The bound starts when the game RUNS the strip (ataxia_bardQueueRan).
        ataxiaTemp.bardDeafStripPending = { target = target, at = now() }
      else
        -- No run line of a Bard round seen this session (queue alerts off): the bound starts at the send, or it
        -- could never start.
        ataxiaTemp.bardDeafStrip = { target = target, at = now(), fromSend = true }
      end
    end
  end
  return true
end

-- R2 and R3 of the decision model. Sends ONE queue entry and returns true when it took the round. The
-- freestand queue fires only with balance and equilibrium up and us standing, not paralysed or bound (HELP 4.6.1):
-- FINALE pre-checks balance, equilibrium and prone (kb/raw/abadmin/composition_finale_3189.txt:43), and so does
-- ENDBRINGER (sagas_endbringer_3201.txt).
function bard.specialRound(prefix)
  prefix = prefix or ""
  local cls = ataxia_targetClass and ataxia_targetClass() or "unknown"
  local blockers = ataxia_activeCureBlockers and ataxia_activeCureBlockers() or {}
  local row = "target class " .. tostring(cls)
  for name, b in pairs(blockers) do
    if name:lower() == tostring(cls):lower() then row = row .. " (class cure blocked by " .. tostring(b[1]) .. ")" end
  end

  -- R2 the kill: RECITE ENDBRINGER (Sagas) or RECITE SLITH (Woe), bard.killSpec.
  ataxiaTemp = ataxiaTemp or {}
  local recite = "recite " .. bard.killSpec().verb
  local missing = bard.sagaMissing()
  if #missing == 0 then
    if affed and affed("paralysis") then
      wSkip(recite, "we are paralysed: no recital | %s", row)
    elseif bard.voiceLeft() > 0 then
      wSkip(recite, "voice balance back in %.1f s | %s", bard.voiceLeft(), row)
    else
      local strip = bard.deafStripRound(prefix, row)
      if strip == true then return true end
      if strip ~= "wait" then
        if wTop() then wPick(recite, "truelock held, crescendo %d, voice ready | %s", bard.crescendo(), row) end
        bard.state.lastAttack = recite .. " " .. target
        if bard.sendCounted("queue addclearfull freestand " .. prefix .. recite .. " " .. target) then
          -- The voice clock waits for the game to run it (ataxia_bardQueueRan); until then the hold keeps the queue.
          ataxiaTemp.bardReciteAt, ataxiaTemp.bardReciteTarget, ataxiaTemp.bardRecitePending = now(), target, true
          ataxiaTemp.bardReciteUntil = nil
        else
          wHold("%s: the send wrapper dropped the line, so no hold and no voice clock", recite)
        end
        return true
      end
    end
  else
    -- The strip's bound belongs to one truelock: a lost lock ends it (the tier-1 review of 3c96cba22, F1).
    ataxiaTemp.bardDeafStrip, ataxiaTemp.bardDeafStripPending = nil, nil
    if wTop() then wSkip(recite, "the truelock lacks %s | %s", table.concat(missing, ", "), row) end
  end

  -- R3 the finale, its own round. The gate is the GAME's line "your crescendo is at hand" (blade_dance/012 sets
  -- bladefinale); the finale's own line (performance_tracking/004) and the refusal (blade_dance/013) clear it and our
  -- count. Our count alone once sent `finale` on three presses in a row after it landed (the tier-1 review).
  if bard.finaleAtHand() then
    local want, why = bard.finaleWanted(bard.config.song)
    if want then
      if wTop() then wPick("finale", "crescendo %d, %s | %s", bard.crescendo(), why, row) end
      bard.state.lastAttack = "finale " .. target
      send("queue addclearfull freestand " .. prefix .. "finale " .. target)
      return true
    end
    wSkip("finale", "crescendo %d but %s", bard.crescendo(), why)
  end
  return false
end

-- =============================================================================
-- SECTION 8c: THE KILL ROUTES (R7 of docs/plans/all-classes-adaptive.md, wave B1, 2026-12-17)
-- Every route that ends in a certain kill, each with its kill condition, and the one whose condition is closest now.
-- The full list with sources and statuses: .claude/classes/bard.md, "Kill routes (all)". A distance is a MODEL count
-- of actions (one blade move with its refrain each), never a game time.
-- =============================================================================

-- The moves that give a truelock piece by our dance position (HIGHSUN 3165: back gives paralysis first; JAB 3150: the
-- torso from the side gives asthma, from the back anorexia; bard.BLADE_AFFS). In this order: anorexia first, because
-- nothing else of ours gives it (no refrain does: bard.REFRAIN_AFFS), then paralysis, then asthma.
bard.FILL_MOVES = {
  { aff = "anorexia",  move = "jab",     limb = "torso" },
  { aff = "paralysis", move = "highsun", limb = "head" },
  { aff = "paralysis", move = "highsun", limb = "left arm" },
  { aff = "paralysis", move = "highsun", limb = "right arm" },
  { aff = "asthma",    move = "jab",     limb = "torso" },
}
-- A HIGHSUN at a broken part is not used to give a piece (the simulator's rule, tools/sim/bard/bard_sim.py
-- prep_sunset). A torso jab stays usable with mild trauma (TONAL 3167: a torso hit then re-gives asthma).
bard.BROKEN_KEY = { head = "damagedhead", ["left arm"] = "damagedleftarm", ["right arm"] = "damagedrightarm" }

-- The positional move that gives a missing truelock piece now, or nil. Only while impatience is held: impatience is
-- the one piece no move or refrain of ours gives except the Sunset's head tonal, so without it the closest route is
-- the Sunset preps (bard.killRoutes).
function bard.fillMove()
  if not haveAff("impatience") then return nil end
  local missing = {}
  for _, a in ipairs(bard.sagaMissing()) do missing[a] = true end
  for _, row in ipairs(bard.FILL_MOVES) do
    local broken = bard.BROKEN_KEY[row.limb] and tAffs and tAffs[bard.BROKEN_KEY[row.limb]]
    if missing[row.aff] and not (row.move == "highsun" and broken) and bard.bladeAff(row.move, row.limb) == row.aff then
      return row
    end
  end
  return nil
end

-- Hits until a part is prepped (one more hit breaks it): calcPreps' own rule, hits + rapierdamage >= 100. nil when the
-- rapier's hit is not measured yet (limb/004) or the part is broken.
local function hitsToPrep(limb, brokenKey)
  local rd = tonumber(bard._rapierdamage) or 0
  if rd <= 0 or (brokenKey and tAffs and tAffs[brokenKey]) then return nil end
  local h = (lb and lb[target] and lb[target].hits and lb[target].hits[limb]) or 0
  local need = 100 - rd - h
  if need <= 0 then return 0 end
  return math.ceil(need / rd)
end

-- Every kill route of a Sagas Bard (the list's one home is bard.md, "Kill routes (all)"). Each row: name, kill,
-- status ("built" or why it is not), dist (actions to the kill condition, MODEL; nil = the route cannot close now) and
-- why. The pick is the built route with the smallest dist; a tie keeps the list's order.
function bard.killRoutes()
  local missing = bard.sagaMissing()
  local nMiss = #missing
  local impatient = haveAff("impatience")
  local routes = {}
  -- K1: ENDBRINGER with the lock filled by the refrains and the positional moves. Open once impatience is held.
  local fill = {
    name = "saga_fill", kill = "RECITE ENDBRINGER on a truelock", status = "built",
    why = impatient and (nMiss .. " lock piece(s) missing: " .. (nMiss > 0 and table.concat(missing, ", ") or "none"))
      or "impatience is not held (only the Sunset's head tonal gives it)",
  }
  if impatient then fill.dist = nMiss end
  routes[#routes + 1] = fill
  -- K2: ENDBRINGER after a Sunset (impatience, stupidity, slickness): the head and an adjacent arm prepped first.
  local sun = { name = "saga_sunset", kill = "RECITE ENDBRINGER on a truelock, impatience by the Sunset", status = "built" }
  if not impatient then
    local head = hitsToPrep("head", "damagedhead")
    local la, ra = hitsToPrep("left arm", "damagedleftarm"), hitsToPrep("right arm", "damagedrightarm")
    local arm = (la and ra) and math.min(la, ra) or la or ra
    if head and arm then
      sun.dist = head + arm + nMiss
      sun.why = string.format("head %d and arm %d hit(s) to the Sunset, %d piece(s) missing", head, arm, nMiss)
    else
      sun.why = (tonumber(bard._rapierdamage) or 0) <= 0 and "the rapier hit is not measured yet (limb/004)"
        or "the head or both arms are broken: no Sunset now"
    end
  else
    sun.why = "impatience is held: the fill route is closer"
  end
  routes[#routes + 1] = sun
  -- Not built (each with its reason; the doc has the live check of each).
  routes[#routes + 1] = { name = "darkshade", kill = "darkshade held 22 s with a lightwall, 60 s by day", status =
    "not built: no ability of ours gives darkshade (a weapon venom gap; the handaxe is live check 297)" }
  routes[#routes + 1] = { name = "voyria", kill = "voyria with the sip blocked", status =
    "not built: our gap (kb/classes/venom-gaps.md) and no sip blocker is known" }
  routes[#routes + 1] = { name = "damage", kill = "rapier damage", status =
    "not built: no rapier damage figure of ours (fork F8)" }
  local best
  for _, r in ipairs(routes) do
    if r.status == "built" and r.dist and (not best or r.dist < best.dist) then best = r end
  end
  return routes, best
end

-- THE SUNSET'S SLOT (the Sunset route's own rule, simulated before it was built: tools/sim/bard/bard_sim.py, fork zz_b1
-- against zz716, bard.md "Kill routes (all)"). Salisa's two Sunsets came at her last side slot, so the back slots that
-- follow give anorexia and paralysis while impatience is still up. With the head and an arm prepped, zz's Sunset waits
-- for the last side slot of the tempo (dispatchTwo's slot) or any back slot, at most SUNSET_WAIT_SECS (MODEL CHOICE:
-- about three rounds at 2.2 s BASE x0.905; swept 2-10 s as bard_sim sunset_wait). The wait is TIME from the first round
-- that saw both parts prepped (the tracker's state), never a count of key presses; it ends when they are no longer
-- prepped (the Sunset landed, a cure) or the target changes.
bard.SUNSET_WAIT_SECS = 6

function bard.sunsetSideLast()
  return bardtempo == "side" and ((bardtempostance == "Adagio" and bardtemposequence == 3)
    or (bardtempostance == "Moderato" and bardtemposequence == 1) or (bardtempostance == "Allegro" and bardtemposequence == 0))
end

-- Sunset now? Returns the answer and why.
function bard.sunsetNow()
  ataxiaTemp = ataxiaTemp or {}
  local t = now()
  local W = ataxiaTemp.bardSunsetWait
  if not (W and W.target == target) then
    W = { target = target, at = t }
    ataxiaTemp.bardSunsetWait = W
  end
  if bard.sunsetSideLast() then return true, "the last side slot" end
  if bard.position() == "back" then return true, "a back slot" end
  if t - W.at >= bard.SUNSET_WAIT_SECS then return true, "waited " .. bard.SUNSET_WAIT_SECS .. " s for the slot" end
  return false, string.format("waiting for the last side slot or a back slot (%.1f of %d s)", t - W.at, bard.SUNSET_WAIT_SECS)
end

-- THE FOLLOW-UP STEPS OF WAVE B1 (2026-12-17), each simulated before it was built (bard_sim zz flags; the step table in
-- .claude/classes/bard.md, "Kill routes (all)").

-- A flick at crescendo 0 (FLICK 3211: crescendo from the front or back, earworm from the side or back), at most once
-- per FLICK_GAP_SECS from our last flick LINE on this target (blade_dance/004 -> ataxia_bardCrescendoStep("flick"), the
-- game's line, never the press). The simulator's want_flick (6 s).
bard.FLICK_GAP_SECS = 6
function bard.wantFlick()
  if bard.crescendo() > 0 then return false, "crescendo " .. bard.crescendo() end
  local pos = bard.position()
  if pos == "side" then return false, "crescendo 0, but a flick from the side gives no crescendo" end
  local F = ataxiaTemp and ataxiaTemp.bardFlickAt
  if F and F.target == target and now() - F.at < bard.FLICK_GAP_SECS then
    return false, string.format("our flick landed %.1f s ago", now() - F.at)
  end
  return true, "crescendo 0, from the " .. pos
end

-- Even preps (the simulator's prep_sunset): while neither the head nor the left arm is prepped and neither is broken,
-- the left arm while its hits are not above the head's, else the head. Returns the limb word or nil, and why.
function bard.evenPrep(ph, pla)
  if ph or pla or (tAffs and (tAffs.damagedhead or tAffs.damagedleftarm)) then return nil end
  local hits = lb and lb[target] and lb[target].hits or {}
  local h, a = tonumber(hits.head) or 0, tonumber(hits["left arm"]) or 0
  if a <= h then return "left arm", string.format("left arm %d hits, head %d", a, h) end
  return "head", string.format("head %d hits, left arm %d", h, a)
end

-- After a Sunset, when no other Sunset can be built (the head broken, or both arms): the simulator's prep_sunset order
-- for that state. With the head whole and one arm left, the chain still readies that arm for the next Sunset.
-- Returns { move, limb, why } or nil.
function bard.postSunsetMove()
  local T = tAffs or {}
  local after = T.damagedhead or (T.damagedleftarm and T.damagedrightarm)
  if not after then return nil end
  local pos = bard.position()
  local function r(move, limb, why) return { move = move, limb = limb, why = why } end
  if pos == "back" and not haveAff("anorexia") then return r("jab", "torso", "from the back, anorexia missing") end
  if pos == "back" and not haveAff("paralysis") and not T.damagedhead then
    return r("highsun", "head", "from the back, paralysis missing")
  end
  if bard.wantFlick() then return r("flick", nil, "crescendo 0") end
  if pos == "side" and not haveAff("asthma") then return r("jab", "torso", "from the side, asthma missing") end
  if not T.damagedhead then return r("highsun", "head", "the head again") end
  if not T.damagedleftarm then return r("highsun", "left arm", "the left arm") end
  if not T.damagedrightarm then return r("highsun", "right arm", "the right arm") end
  return r("jab", "torso", "head and arms broken")
end

-- PROSODION BEFORE THE RECITAL (Salisa stripped deafness with prosodion before both SLITHs; with deafness up the refrain
-- only strips it: kb/combat/bard-composition.md). Whether deafness stops ENDBRINGER is live check 261. Our tracker
-- holds the target's deafness in tAffs.deafness: true on a new target (016 targetresetafflictionslevi, the RESET
-- aliases, login), false on our prosodion line (composition/001 -> tarAffed("sensitivity") strips it first, 017) and the
-- other strip lines (248, 427, 636), true again 2.5 s after he eats hawthorn or calamine (herbs/011).
-- Bounded: once a strip round went out on this target, the recital goes anyway after DEAF_STRIP_SECS, said once.
bard.DEAF_STRIP_SECS = 6
function bard.targetDeaf()
  return (tAffs and tAffs.deafness == true) or (haveAff and haveAff("deafness")) or false
end

-- While the Sunset waits for its slot: the side jabs the torso (asthma); elsewhere the other arm is prepped, unless it is
-- broken or already prepped (a hit would break it outside a Sunset: the tier-1 review of 3c96cba22, commands F2), then
-- the torso jab. The simulator's zz `slot` wait does the same.
function bard.sunsetWaitMove(side)
  local other = (side == "left") and "right arm" or "left arm"
  local otherPrepped
  if other == "right arm" then otherPrepped = bard._preppedRightArm else otherPrepped = bard._preppedLeftArm end
  if bard.position() == "side" or (tAffs and tAffs[bard.BROKEN_KEY[other]]) or otherPrepped then
    return "jab", "torso", "the torso jab meanwhile"
  end
  return "highsun", other, "the other arm meanwhile"
end

-- One text line of the routes, for the decision log and bardstatus.
function bard.routesLine(routes, best)
  local parts = {}
  for _, r in ipairs(routes) do
    if r.status == "built" then
      parts[#parts + 1] = r.name .. "=" .. (r.dist and tostring(r.dist) or "-")
    end
  end
  return "closest " .. (best and best.name or "none") .. " (" .. table.concat(parts, " ") .. ")"
end

-- The fill route's move for this round, or nil (with the routes line for the record).
local function fillPick()
  local routes, best = bard.killRoutes()
  local line = bard.routesLine(routes, best)
  if best and best.name == "saga_fill" then
    local row = bard.fillMove()
    if row then return row, line end
    return nil, line .. "; no move gives a missing piece from the " .. bard.position()
  end
  return nil, line
end

-- THE STALL DETECTOR (wave B3, 2026-12-18; the overnight brief's "a stall detector that switches route when the kill does
-- not progress"). The kill stalls when impatience is held on this target and no truelock stood for STALL_SECS since the
-- latest of: the first round that saw this impatience, the last round that saw the truelock stand (S.lastLock), and our
-- recital's run line (ataxia_bardQueueRan -> bardVoiceAt). The clock belongs to ONE impatience on ONE target in ONE fight:
-- it is cleared when the impatience is cured, on a new target, and on a death (ataxia_bardFinaleClear: the target's, ours,
-- the target reset); the review of 2e23a3895 (MEDIUM) found a clock that was set once and never reset. A clock of GAME
-- state, never of key presses: a held key moves nothing that time does not. Each stamp is made by the first round (or
-- bardstatus) that reads the state from the tracker, so it is never earlier than the game's line, at most one press later:
-- the stall can only come late, never early.
-- STALL_SECS is a MODEL CHOICE (tools/sim/bard/bard_sim.py STALL_SECS, swept 10-30 s).
bard.STALL_SECS = 15
-- The switch when it stalls: the blocker of a class cure he was SEEN using (ataxiaOpponent.habit(name, "unused:<Cure>")
-- = 0; the cures and their blockers from ataxiaOpponentData.classCures, class-cures.md), given by the move that gives it
-- from our position, on a part neither broken nor prepped (a hit there would break it outside a Sunset). OFF by default:
-- in the model it gained 1.8 points at x0.905 and lost 1.4 at x1.0 (fork zz_b3 against zz_b3o, 300 seeds; bard.md "Kill
-- routes (all)"), so it waits for our own fights. `lua bard.config.stallBlock = true` turns it on. The detector itself
-- always runs and writes its state into the decision log.
bard.config.stallBlock = (bard.config.stallBlock == true)

-- SAVED SETTINGS (review 2026-12-17, LOW: `lua bard.config.spec = "woe"` was lost at the next start of Mudlet). The
-- choices a player makes are kept in ataxia.settings.bard (saved with ataxia.settings) by `lua bard.setting("spec", "woe")`;
-- a direct assignment to bard.config still works for the session. Read once at load, and at the first round when ataxia's
-- settings were not there yet at load.
bard.SAVED = {
  spec = function(v) return v == "sagas" or v == "woe" end,
  soloOrder = function(v) return v == "cure" or v == "table" end,
  stallBlock = function(v) return v == true or v == false end,
  song = function(v) return type(v) == "string" and v:match("^%a+$") ~= nil end,
}
function bard.loadSettings()
  local saved = ataxia and ataxia.settings and ataxia.settings.bard
  if type(saved) ~= "table" then return false end
  for key, valid in pairs(bard.SAVED) do
    if saved[key] ~= nil and valid(saved[key]) then bard.config[key] = saved[key] end
  end
  return true
end
-- Set one saved choice: validated, applied, saved. Returns true, or false and why.
function bard.setting(key, value)
  local valid = bard.SAVED[key]
  if not valid then return false, "no such Bard setting: " .. tostring(key) end
  if not valid(value) then return false, "not a valid value for " .. key .. ": " .. tostring(value) end
  bard.config[key] = value
  if type(ataxia) == "table" then
    ataxia.settings = ataxia.settings or {}
    ataxia.settings.bard = ataxia.settings.bard or {}
    ataxia.settings.bard[key] = value
    if ataxia_saveSettings then pcall(ataxia_saveSettings, false, {keepNdb = true}) end
  end
  return true
end
bard._settingsPending = not bard.loadSettings()
-- The scripts run before the saved settings are read: load them then, so that `bardstatus` tells the truth before the first round.
function bard.onSettings()
  if bard._settingsPending and bard.loadSettings() then bard._settingsPending = false end
end
registerAnonymousEventHandler("ataxia system loaded", "bard.onSettings")
-- The moves that can give a class cure's blocker (HIGHSUN 3165, JAB 3150; bard.BLADE_AFFS: weariness is the side
-- highsun's first arm affliction and the back jab's; haemophilia the front highsun's third; confusion the side highsun's
-- third at the head, recklessness the front one's).
bard.BLOCK_MOVES = {
  weariness = { { "highsun", "left arm" }, { "highsun", "right arm" }, { "jab", "left arm" }, { "jab", "right arm" } },
  haemophilia = { { "highsun", "left arm" }, { "highsun", "right arm" } },
  confusion = { { "highsun", "head" } },
  recklessness = { { "highsun", "head" } },
}
bard.PREP_KEY = { head = "_preppedHead", ["left arm"] = "_preppedLeftArm", ["right arm"] = "_preppedRightArm" }

-- Stalled? -> bool, why. The state is ataxiaTemp.bardStall (session state, one target).
function bard.stallState()
  ataxiaTemp = ataxiaTemp or {}
  local S = ataxiaTemp.bardStall
  if not (S and S.target == target) then
    S = { target = target }
    ataxiaTemp.bardStall = S
  end
  if not haveAff("impatience") then
    S.since, S.lastLock = nil, nil -- cured, or never given: the next impatience starts a new clock
    return false, "no impatience held (only the Sunset's head tonal gives it)"
  end
  if not S.since then S.since = now() end
  local missing = bard.sagaMissing()
  if #missing == 0 then
    S.lastLock = now()
    return false, "the truelock stands"
  end
  local from = math.max(S.since, S.lastLock or 0, tonumber(ataxiaTemp.bardVoiceAt) or 0)
  local secs = now() - from
  if secs < bard.STALL_SECS then
    return false, string.format("%.0f of %d s without a truelock", secs, bard.STALL_SECS)
  end
  return true, string.format("stalled: %.0f s without a truelock (it lacks %s)", secs, table.concat(missing, ", "))
end

-- The blocker move when the kill stalls, or nil; and why (each read of the model is named).
function bard.stallBlockMove()
  local stalled, why = bard.stallState()
  if not stalled then return nil, why end
  local O, D = ataxiaOpponent, ataxiaOpponentData
  if not (O and O.habit and D and type(D.classCures) == "table") then return nil, why .. "; no opponent model" end
  local seen = {}
  for _, c in ipairs(D.classCures) do
    if c.kind == "active" and c.blockMode == "any" and type(c.blockers) == "table" and #c.blockers > 0 then
      local ok, unused = pcall(O.habit, target, "unused:" .. tostring(c.name))
      if ok and unused == 0 then
        seen[#seen + 1] = c.name
        local shut = false
        for _, b in ipairs(c.blockers) do if haveAff(b) then shut = true end end
        if not shut then
          for _, b in ipairs(c.blockers) do
            for _, m in ipairs(bard.BLOCK_MOVES[b] or {}) do
              local move, limb = m[1], m[2]
              local broken = tAffs and tAffs[bard.BROKEN_KEY[limb]]
              if not broken and not bard[bard.PREP_KEY[limb]] and bard.bladeAff(move, limb) == b then
                return { move = move, limb = limb, aff = b, cure = c.name }, string.format(
                  "%s; source MODEL: he was seen using %s (habit unused:%s = 0), so %s %s gives its blocker %s from the %s",
                  why, c.name, c.name, move, limb, b, bard.position())
              end
            end
          end
        end
      end
    end
  end
  if #seen == 0 then return nil, why .. "; no class cure of his seen (habit unused:<Cure> = 0)" end
  return nil, why .. "; seen " .. table.concat(seen, ", ") .. ", but it is shut or no move gives its blocker from the "
    .. bard.position()
end

-- =============================================================================
-- SECTION 9: DISPATCH ONE — Replaces levibardone
-- =============================================================================

--[[
  Primary blade dispatch. Kill route: sunrise (head+arm+torso+leg prepped) →
  sunset (head+arm+torso prepped, tempo-gated) → progressive limb prep.

  Rebound gate is already present from the original implementation.
]]--
function bard.dispatchOne()
  -- Rebound hold gate
  wOpen("bard.dispatchOne")
  if reboundHold and reboundHold.gate(bard.dispatchOne) then
    wHold("bard.dispatchOne: rebound hold (waiting for our rebounding to drop)")
    return
  end
  local atk = bard.roundPrefix()
  local prefix = atk
  -- A queued or running ENDBRINGER: an attack round now would wipe the queued recital or break the channel. After
  -- combatQueue, so its shield and Deliverance responses still go.
  local held, ended = bard.reciteHeld()
  if held then
    wHold("bard.dispatchOne: ENDBRINGER sent, holding (bard.RECITE_HOLD_SECS; bardreset ends it)")
    return
  elseif ended then
    wSkip("ENDBRINGER hold", "ended: %s", ended)
  end

  bard.preDispatch()
  -- The stall clock reads the state before the recital round can take this round (it stamps a standing truelock).
  bard.stallState()
  -- R2 the kill and R3 the finale (decision model): their own round, one queue entry. Both bypass a shield.
  if bard.specialRound(prefix) then
    if bard.config.echoStrategy then bard.combatEcho() end
    return
  end
  local shield, rebounding = bard.hasShield(), bard.hasRebounding()
  -- Rebounding alone: the nomos refrain breaks it before the blade lands (AB COMPOSITION REFRAIN, 3172:
  -- "If neither [shield nor lyre], breaks rebounding"; log B :671-676), so the chain's own attack goes.
  bard._refrainOverride = (rebounding and not shield) and "nomos" or nil
  local refrain = bard.refrainFor()

  -- Local aliases for readability
  local ph  = bard._preppedHead
  local pt  = bard._preppedTorso
  local pla = bard._preppedLeftArm
  local pra = bard._preppedRightArm
  local pll = bard._preppedLeftLeg
  local prl = bard._preppedRightLeg
  -- R7: the kill route whose condition is closest (SECTION 8c). Its move, when it is the fill route.
  local fill, routeLine = fillPick()
  -- The stall detector (wave B3): always read for the record; its blocker move only with bard.config.stallBlock.
  local blk, blkWhy = bard.stallBlockMove()
  local block = blk and bard.config.stallBlock
  -- The Sunset's wait belongs to one prepped pair: it ends when they are no longer prepped.
  if not (ph and (pla or pra)) and ataxiaTemp then ataxiaTemp.bardSunsetWait = nil end
  local post = bard.postSunsetMove()
  local flickNow, flickWhy = bard.wantFlick()
  local even, evenWhy = bard.evenPrep(ph, pla)

  -- One branch: its refrain (never the move's own affliction), the decision record, the attack.
  local function go(name, cond, move, limb)
    local r = bard.refrainFor(move, limb)
    if wTop() then wPick(name, "%s | %s", cond, bdFacts(r)) end
    atk = atk .. "blade " .. move .. " " .. target .. " " .. (limb and (limb .. " ") or "") .. r
  end

  -- -------------------------------------------------------------------------
  -- Attack selection chain (priority-ordered). Sunset and Sunrise follow their game records
  -- (2026-12-16, Salisa's two logs; the old conditions read a misspelling of the game's
  -- `mildtrauma`, so Sunset never fired on preps, and Sunrise wanted the head and an arm as well).
  -- -------------------------------------------------------------------------

  if shield then
    -- Nomos breaks the shield, then punctuate the aura: both go in one action (log B :13-16).
    bard.state.lastRefrain = "nomos"
    if wTop() then wPick("blade punctuate", "%s | %s", "bard.hasShield() (nomos breaks the shield, punctuate the aura)", bdFacts("nomos")) end
    atk = atk .. "blade punctuate " .. target .. " nomos"

  -- (Until wave B1 the 2.5 s after a Sunset sent `wield right fang;wipe rapier;envenom fang with slike;jab`: no refrain,
  -- no dance step. The simulator kills more without it, even with the fang's anorexia always landing (bard_sim zz
  -- fang=False): the fill route's back torso jab gives anorexia WITH a refrain.)

  -- The kill stalled and he was seen using a class cure that a move of ours can shut (bard.stallBlockMove; off by
  -- default, bard.config.stallBlock): its blocker first.
  elseif block then
    go("blade " .. blk.move, "route saga_block: " .. blkWhy, blk.move, blk.limb)

  -- R7: impatience is held, so the closest kill is the lock filled by position: the move that gives a missing piece
  -- from where we stand (anorexia by the back torso jab, paralysis by a back highsun, asthma by the side torso jab).
  elseif fill then
    go("blade " .. fill.move, "route saga_fill: " .. fill.move .. " " .. fill.limb .. " gives " .. fill.aff .. " from the "
      .. bard.position() .. " | " .. routeLine, fill.move, fill.limb)

  -- After a Sunset broke the head (or both arms): no Sunset can be built now, so the simulator's own order for that state
  -- (bard.postSunsetMove; bard_sim prep_sunset, flag post).
  elseif post then
    go("blade " .. post.move, "after the Sunset: " .. post.why, post.move, post.limb)

  -- AB BLADEDANCE SUNSET (3161): the head and the ADJACENT arm one hit from a break; both break, both tonals. It goes
  -- in its slot (bard.sunsetNow: the last side slot, a back slot, or after SUNSET_WAIT_SECS); until then the side jabs
  -- the torso (asthma) and elsewhere the other arm is prepped, so a second Sunset side is ready too.
  elseif ph and (pla or pra) then
    local side = pla and "left" or "right"
    local now_, why = bard.sunsetNow()
    if now_ then
      go("blade sunset", "ph and p" .. side:sub(1, 1) .. "a (AB 3161: head + adjacent arm); " .. why, "sunset", side)
    else
      local move, limb, how = bard.sunsetWaitMove(side)
      go("blade " .. move, "Sunset ready, " .. why .. ": " .. how, move, limb)
    end
  -- Kept from the original (no source): within 2.3 s of a landed Sunrise, a Sunset follows.
  elseif bardsunrise == true then
    go("blade sunset", "bardsunrise == true", "sunset", "left")

  -- AB BLADEDANCE SUNRISE (3160): the torso and the ADJACENT leg.
  elseif pt and pll then
    go("blade sunrise", "pt and pll (AB 3160: torso + adjacent leg)", "sunrise", "left")
  elseif pt and prl then
    go("blade sunrise", "pt and prl (AB 3160: torso + adjacent leg)", "sunrise", "right")

  -- A flick only at crescendo 0, from the front or the back, and not again within 6 s of our last flick line
  -- (bard.wantFlick). Until wave B1 every round at crescendo 0 flicked, also from the side, where a flick gives no
  -- crescendo (FLICK 3211).
  elseif flickNow then
    go("blade flick", "bard.wantFlick(): " .. flickWhy, "flick")

  -- Even preps of the head and the left arm (bard.evenPrep; the simulator's prep_sunset): the arm while its hits are
  -- not above the head's, else the head.
  elseif even then
    go("blade highsun", "even preps: " .. evenWhy, "highsun", even)

  -- The head is ready: bring an unbroken arm to it for the Sunset.
  elseif ph and not pla and not tAffs.damagedleftarm then
    go("blade highsun", "ph and not pla and not tAffs.damagedleftarm", "highsun", "left arm")
  elseif ph and not pra and not tAffs.damagedrightarm then
    go("blade highsun", "ph and not pra and not tAffs.damagedrightarm", "highsun", "right arm")

  elseif not ph and not tAffs.damagedhead then
    go("blade highsun", "not ph and not tAffs.damagedhead", "highsun", "head")
  elseif not pla and not tAffs.damagedleftarm then
    go("blade highsun", "not pla and not tAffs.damagedleftarm", "highsun", "left arm")
  elseif not pra and not tAffs.damagedrightarm then
    go("blade highsun", "not pra and not tAffs.damagedrightarm", "highsun", "right arm")
  elseif not pt and not tAffs.mildtrauma then
    go("blade jab", "not pt and not tAffs.mildtrauma", "jab", "torso")
  elseif not pll and not tAffs.damagedleftleg then
    go("blade heelsnap", "not pll and not tAffs.damagedleftleg", "heelsnap", "left")
  elseif not prl and not tAffs.damagedrightleg then
    go("blade heelsnap", "not prl and not tAffs.damagedrightleg", "heelsnap", "right")
  -- Every part is broken or prepped. The torso jab still pays: with mild trauma held, a torso hit re-gives
  -- asthma (ABADMIN TONAL 3167: "when hitting an adventurer who already has mild trauma"), and it adds the
  -- position's own affliction (JAB 3150). Before 2026-12-16 the misspelled mildtrauma test sent this jab here.
  else
    go("blade jab", "nothing else fits: torso jab (mildtrauma held: a torso hit re-gives asthma)", "jab", "torso")
  end
  bard._refrainOverride = nil

  if wTop() then
    if not shield then
      wSkip("blade punctuate", "needs the target shield up (shield %s, rebounding %s: nomos rides the attack)", tostring(shield), tostring(rebounding))
    end
    if not fill then wSkip("route saga_fill", "%s", routeLine) end
    if not block then
      wSkip("route saga_block", "%s%s", blkWhy, blk and " (off: bard.config.stallBlock)" or "")
    end
    if atk == prefix then wHold("bard.dispatchOne: no branch of the attack chain fits, only the prefix goes | %s", bdFacts(refrain)) end
  end

  bard.state.lastAttack = atk

  send("queue addclearfull freestand wield left lyre;wield right rapier;" .. atk)

  if bard.config.echoStrategy then bard.combatEcho() end
end

-- =============================================================================
-- SECTION 10: DISPATCH TWO — Replaces levibardtwo
-- =============================================================================

--[[
  Secondary blade dispatch. Tempo-aware sunset routing.
  Uses bardtempo/bardtempostance/bardtemposequence (written by tempo triggers).

  BUG FIX: Rebound gate was missing from original levibardtwo. Added here.
]]--
function bard.dispatchTwo()
  -- Rebound hold gate (was missing from original — now added)
  wOpen("bard.dispatchTwo")
  if reboundHold and reboundHold.gate(bard.dispatchTwo) then
    wHold("bard.dispatchTwo: rebound hold (waiting for our rebounding to drop)")
    return
  end
  local atk = bard.roundPrefix()
  local prefix = atk
  -- A queued or running ENDBRINGER: an attack round now would wipe the queued recital or break the channel. After
  -- combatQueue, so its shield and Deliverance responses still go.
  local held, ended = bard.reciteHeld()
  if held then
    wHold("bard.dispatchTwo: ENDBRINGER sent, holding (bard.RECITE_HOLD_SECS; bardreset ends it)")
    return
  elseif ended then
    wSkip("ENDBRINGER hold", "ended: %s", ended)
  end

  bard.preDispatch()
  -- The stall clock reads the state before the recital round can take this round (it stamps a standing truelock).
  bard.stallState()
  -- R2 the kill and R3 the finale (decision model): their own round, one queue entry. Both bypass a shield.
  if bard.specialRound(prefix) then
    if bard.config.echoStrategy then bard.combatEcho() end
    return
  end
  local shield, rebounding = bard.hasShield(), bard.hasRebounding()
  -- Rebounding alone: nomos rides the attack and breaks it (as dispatchOne; AB 3172, log B :671-676).
  bard._refrainOverride = (rebounding and not shield) and "nomos" or nil
  local refrain = bard.refrainFor()

  -- Local aliases for readability
  local ph  = bard._preppedHead
  local pt  = bard._preppedTorso
  local pla = bard._preppedLeftArm
  local pra = bard._preppedRightArm
  local fill, routeLine = fillPick()
  -- The stall detector as in dispatchOne (review 2026-12-17: `xx` never read it): its blocker move only with bard.config.stallBlock.
  local blk, blkWhy = bard.stallBlockMove()
  local block = blk and bard.config.stallBlock
  local flickNow, flickWhy = bard.wantFlick()
  local even, evenWhy = bard.evenPrep(ph, pla)

  -- The Sunset slot: the last side attack (or the first back one) of the tempo. Salisa's two Sunsets were
  -- both at her last side slot, so the back slots that follow give anorexia by torso jab (2026-12-16 logs).
  local function sunsetSlot()
    return (bardtempo == "back" and ((bardtempostance == "Adagio" and bardtemposequence <= 1) or (bardtempostance == "Moderato" and bardtemposequence == 0)))
      or (bardtempo == "side" and ((bardtempostance == "Adagio" and bardtemposequence == 3) or (bardtempostance == "Moderato" and bardtemposequence == 1) or (bardtempostance == "Allegro" and bardtemposequence == 0)))
  end

  -- -------------------------------------------------------------------------
  -- Attack selection chain
  -- -------------------------------------------------------------------------

  if shield then
    bard.state.lastRefrain = "nomos"
    if wTop() then wPick("blade punctuate", "%s | %s", "bard.hasShield() (nomos breaks the shield, punctuate the aura)", bdFacts("nomos")) end
    atk = atk .. "blade punctuate " .. target .. " nomos"

  -- The kill stalled and he was seen using a class cure that a move of ours can shut (as dispatchOne; off by default).
  elseif block then
    refrain = bard.refrainFor(blk.move, blk.limb)
    if wTop() then wPick("blade " .. blk.move, "route saga_block: %s | %s", blkWhy, bdFacts(refrain)) end
    atk = atk .. "blade " .. blk.move .. " " .. target .. " " .. (blk.limb and (blk.limb .. " ") or "") .. refrain

  elseif pt == true and bardsunset == true and bardtempo == "back" then
    refrain = bard.refrainFor("jab", "torso")
    if wTop() then wPick("blade jab", "%s | %s", "pt == true and bardsunset == true and bardtempo == \"back\"", bdFacts(refrain)) end
    atk = atk .. "blade jab " .. target .. " torso " .. refrain

  -- R7: the closest kill route (SECTION 8c), as in dispatchOne.
  elseif fill then
    refrain = bard.refrainFor(fill.move, fill.limb)
    if wTop() then wPick("blade " .. fill.move, "%s | %s", "route saga_fill: " .. fill.move .. " " .. fill.limb .. " gives "
      .. fill.aff .. " from the " .. bard.position() .. " | " .. routeLine, bdFacts(refrain)) end
    atk = atk .. "blade " .. fill.move .. " " .. target .. " " .. fill.limb .. " " .. refrain

  -- AB BLADEDANCE SUNSET (3161) needs the head and the adjacent arm only; the torso is not part of it
  -- (Salisa's torso was at one hit both times, and both Sunsets broke head and arm).
  elseif ph and pra and sunsetSlot() then
    refrain = bard.refrainFor("sunset", "right")
    if wTop() then wPick("blade sunset", "%s | %s", "ph and pra and sunsetSlot()", bdFacts(refrain)) end
    atk = atk .. "blade sunset " .. target .. " right " .. refrain
  elseif ph and pla and sunsetSlot() then
    refrain = bard.refrainFor("sunset", "left")
    if wTop() then wPick("blade sunset", "%s | %s", "ph and pla and sunsetSlot()", bdFacts(refrain)) end
    atk = atk .. "blade sunset " .. target .. " left " .. refrain

  -- Head and an arm ready, torso too, but not the Sunset slot: zz's waiting move (bard.sunsetWaitMove). Until the tier-1
  -- review of 3c96cba22 (commands F4) this flicked at any crescendo and from the side, where a flick gives no crescendo.
  elseif ph and (pra or pla) and pt then
    local wm, wl, how = bard.sunsetWaitMove(pla and "left" or "right")
    refrain = bard.refrainFor(wm, wl)
    if wTop() then wPick("blade " .. wm, "%s | %s", "ph and (pra or pla) and pt, not sunsetSlot(): " .. how, bdFacts(refrain)) end
    atk = atk .. "blade " .. wm .. " " .. target .. " " .. wl .. " " .. refrain


  elseif ph and pla and not pt then
    refrain = bard.refrainFor("jab", "torso")
    if wTop() then wPick("blade jab", "%s | %s", "ph and pla and not pt", bdFacts(refrain)) end
    atk = atk .. "blade jab " .. target .. " torso " .. refrain
  elseif ph and pra and not pt then
    refrain = bard.refrainFor("jab", "torso")
    if wTop() then wPick("blade jab", "%s | %s", "ph and pra and not pt", bdFacts(refrain)) end
    atk = atk .. "blade jab " .. target .. " torso " .. refrain

  elseif ph and not pla then
    refrain = bard.refrainFor("highsun", "left arm")
    if wTop() then wPick("blade highsun", "%s | %s", "ph and not pla", bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " left arm " .. refrain
  elseif ph and not pra then
    refrain = bard.refrainFor("highsun", "right arm")
    if wTop() then wPick("blade highsun", "%s | %s", "ph and not pra", bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " right arm " .. refrain

  elseif flickNow then
    refrain = bard.refrainFor("flick", nil)
    if wTop() then wPick("blade flick", "%s | %s", "bard.wantFlick(): " .. flickWhy, bdFacts(refrain)) end
    atk = atk .. "blade flick " .. target .. " " .. refrain

  elseif even then
    refrain = bard.refrainFor("highsun", even)
    if wTop() then wPick("blade highsun", "%s | %s", "even preps: " .. evenWhy, bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " " .. even .. " " .. refrain

  elseif not ph and not tAffs.damagedhead then
    refrain = bard.refrainFor("highsun", "head")
    if wTop() then wPick("blade highsun", "%s | %s", "not ph and not tAffs.damagedhead", bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " head " .. refrain
  elseif not pla and not tAffs.damagedleftarm then
    refrain = bard.refrainFor("highsun", "left arm")
    if wTop() then wPick("blade highsun", "%s | %s", "not pla and not tAffs.damagedleftarm", bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " left arm " .. refrain
  elseif not pra and not tAffs.damagedrightarm then
    refrain = bard.refrainFor("highsun", "right arm")
    if wTop() then wPick("blade highsun", "%s | %s", "not pra and not tAffs.damagedrightarm", bdFacts(refrain)) end
    atk = atk .. "blade highsun " .. target .. " right arm " .. refrain
  elseif not pt and not tAffs.mildtrauma then
    refrain = bard.refrainFor("jab", "torso")
    if wTop() then wPick("blade jab", "%s | %s", "not pt and not tAffs.mildtrauma", bdFacts(refrain)) end
    atk = atk .. "blade jab " .. target .. " torso " .. refrain
  -- Nothing else fits (head and arms broken, torso broken or prepped): never send only the wield prefix, which
  -- wipes the queue and attacks nothing. The torso jab pays as in dispatchOne: with mild trauma held a torso
  -- hit re-gives asthma (ABADMIN TONAL 3167). dispatchTwo has no leg branches, so no leg is prepared here.
  else
    refrain = bard.refrainFor("jab", "torso")
    if wTop() then wPick("blade jab", "%s | %s", "nothing else fits: torso jab (mildtrauma held: a torso hit re-gives asthma)", bdFacts(refrain)) end
    atk = atk .. "blade jab " .. target .. " torso " .. refrain
  end
  bard._refrainOverride = nil

  if wTop() then
    if not shield then
      wSkip("blade punctuate", "needs the target shield up (shield %s, rebounding %s: nomos rides the attack)", tostring(shield), tostring(rebounding))
    end
    if not fill then wSkip("route saga_fill", "%s", routeLine) end
    wSkip("route saga_block", "%s%s", blkWhy, blk and " (off: bard.config.stallBlock)" or "")
    if atk == prefix then wHold("bard.dispatchTwo: no branch of the attack chain fits, only the prefix goes | %s", bdFacts(refrain)) end
  end

  bard.state.lastAttack = atk

  send("queue addclearfull freestand wield left lyre;wield right rapier;" .. atk)

  if bard.config.echoStrategy then bard.combatEcho() end
end

-- =============================================================================
-- SECTION 11: STATUS DISPLAY
-- =============================================================================

function bard.status()
  bard.echo("<white>--- Bard Offense Status ---")
  bard.echo("Debug:      " .. (bard.config.debug and "<green>ON" or "<red>OFF") .. "<reset>")
  bard.echo("EchoStrat:  " .. (bard.config.echoStrategy and "<green>ON" or "<red>OFF") .. "<reset>")

  -- Crescendo / finale
  local cres = (tAffs and tAffs.crescendo) or 0
  bard.echo("Crescendo:  <white>" .. tostring(cres) .. (bladefinale and " <red>[FINALE READY]" or "") .. "<reset>")

  -- Tempo state (trigger-written globals)
  bard.echo("Tempo:      <white>" .. tostring(bardtempo or "none")
    .. " / stance: " .. tostring(bardtempostance or "none")
    .. " / seq: "    .. tostring(bardtemposequence or 0) .. "<reset>")

  -- Flags
  bard.echo("Sunset:     " .. (bardsunset  and "<green>YES" or "<dim_grey>no") .. "<reset>")
  bard.echo("Sunrise:    " .. (bardsunrise and "<green>YES" or "<dim_grey>no") .. "<reset>")

  -- Limb preps
  if target and lb and lb[target] then
    bard.calcPreps()
    bard.echo("Preps: "
      .. " Head:"  .. (bard._preppedHead     and "<green>Y" or "<red>N")
      .. " Torso:" .. (bard._preppedTorso    and "<green>Y" or "<red>N")
      .. " LA:"    .. (bard._preppedLeftArm  and "<green>Y" or "<red>N")
      .. " RA:"    .. (bard._preppedRightArm and "<green>Y" or "<red>N")
      .. " LL:"    .. (bard._preppedLeftLeg  and "<green>Y" or "<red>N")
      .. " RL:"    .. (bard._preppedRightLeg and "<green>Y" or "<red>N")
      .. "<reset>")
    bard.echo("Rapier dmg: <white>" .. tostring(bard._rapierdamage or "?") .. "<reset>")
    -- The kill routes (SECTION 8c): each built one's distance, MODEL actions.
    local routes, best = bard.killRoutes()
    bard.echo("Routes:     <white>" .. bard.routesLine(routes, best) .. "<reset>")
    -- Wave B3: what the refrain order read, and the stall detector (its switch is bard.config.stallBlock).
    local _, orderWhy = bard.soloOrder()
    bard.echo("Order:      <white>" .. tostring(orderWhy) .. "<reset>")
    local _, stallWhy = bard.stallBlockMove()
    bard.echo("Stall:      <white>" .. tostring(stallWhy) .. (bard.config.stallBlock and "" or " (switch off)")
      .. "<reset> | kill <white>recite " .. bard.killSpec().verb .. "<reset> (bard.config.spec)")
  else
    bard.echo("<dim_grey>No target -- limb preps unavailable.")
  end

  -- Refrain (read-only call, no side effects beyond state.lastRefrain)
  local refrain = bard.selectRefrain(nil, (bard.soloOrder())) -- the solo order of zz and xx (wave B3)
  bard.echo("Refrain:    <white>" .. refrain .. "<reset>")
  bard.echo("BardFlick:  " .. (bardflick and "<green>YES" or "<dim_grey>no") .. "<reset>")
end

-- =============================================================================
-- SECTION 12: RESET
-- =============================================================================

--[[
  Reset dispatch-owned state and bare globals to neutral values.
  This mirrors what the login function does on reconnect.
]]--
function bard.reset()
  bard.state.lastRefrain = nil
  bard.state.lastAttack  = nil
  if ataxiaTemp then
    reciteClear(ataxiaTemp)
    ataxiaTemp.bardGroupPending = nil -- the group round's uncharged pieces (bard/002)
    ataxiaTemp.bardSunsetWait = nil  -- the Sunset's wait for its slot
    ataxiaTemp.bardDeafStrip, ataxiaTemp.bardDeafStripPending = nil, nil -- the prosodion strip's bound
  end

  -- Reset trigger-written globals (bard.reset() is the canonical "clear all" entry point)
  bardtempostance   = "none"
  bardsunset        = false
  bardsunrise       = false
  bladefinale       = false
  bardtemposequence = 0
  bardtempo         = false
  bardflick         = false

  bard.echo("State reset.")
end

-- =============================================================================
-- SECTION 13: ALIAS REGISTRATION
-- =============================================================================

-- Cleanup before re-registration (prevents duplication on script reload)
if bard._aliases then
  for _, id in pairs(bard._aliases) do
    killAlias(id)
  end
end
bard._aliases = {}

bard._aliases.status = tempAlias("^bardstatus$", function() bard.status() end)
bard._aliases.reset  = tempAlias("^bardreset$",  function() bard.reset()  end)
bard._aliases.debug  = tempAlias("^barddebug$",  function()
  bard.config.debug = not bard.config.debug
  bard.echo("Debug: " .. (bard.config.debug and "<green>ON" or "<red>OFF"))
end)
bard._aliases.echo   = tempAlias("^bardecho$",   function()
  bard.config.echoStrategy = not bard.config.echoStrategy
  ataxia_keepSetting("bard.config.echoStrategy")
  bard.echo("EchoStrategy: " .. (bard.config.echoStrategy and "<green>ON" or "<red>OFF"))
end)

-- =============================================================================
-- SECTION 14: BACKWARD-COMPAT WRAPPERS
-- =============================================================================

-- These maintain compatibility with any alias or script calling the old names.
function levibardone() bard.dispatchOne() end
function levibardtwo() bard.dispatchTwo() end

cecho("\n<medium_purple>[<plum>Bard<medium_purple>]<reset> Offense system loaded. bardstatus | bardreset | barddebug | bardecho")
