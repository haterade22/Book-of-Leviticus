--[[mudlet
type: script
name: Alchemist Group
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

-- THE ALCHEMIST ROUND (`sr` since 2026-12-08, `zz` since wave B3). Since wave B3 (2026-12-17; the maintainer's R1: truelock
-- first, damage second) a press first asks class_things/007 alchemistLock.round on the group truelock engine (ataxia/012):
-- REAVE alone when the truelock holds, else a LOCK round (the engine's TRUEWRACK pair and a humour action). The DAMAGE
-- round below (2026-12-08: our group deaths were burst damage, kb/mechanics/foundations.md "Limits") runs when the engine
-- says damage or is not loaded. AURIFY goes before both. The round goes as ONE alias (ataxia/003 ROUND_DEFAULT_ALIAS);
-- its engine pieces are charged on the game's run line (alchemistGroup.groupRan).
-- The class dossier, with the sources of every cost and line: .claude/classes/alchemist.md, "Kill routes (all)" and
-- "Group round".
--
-- Three resources, so one press queues up to four commands, in this order, in ONE `free` queue (FIFO, so the
-- order holds; every entry is its own send: Mudlet splits `;`, .claude/AGENTS.md "chain is NOT one queue entry"):
--   1. EVALUATE <t>       only when no reading of this target is younger than evalEvery (health AND mana)
--   2. the humour action  INUNDATE <t> choleric at inundateAt tempers, else TEMPER <t> sanguine up to
--                         sanguineMin (paralysis needs two: AB PHYSIOLOGY TRUEWRACK), else TEMPER <t> choleric
--                         (humour balance, 1.70 s BASE; it spends neither balance nor equilibrium)
--   3. EDUCE COPPER <t>   when the target is shielded (equilibrium, 2.30 s BASE)
--   4. TRUEWRACK <t> a b  the first two afflictions of wrackOrder the target lacks (balance, 2.80 s BASE)
-- AURIFY <t> (equilibrium, 4.00 s BASE) goes alone when a reading of this target says health and mana are both
-- at or below aurifyAt. Our costs are BASE x ataxia_eqFactor; the queue waits for the real recovery.
--
-- THE HUMOUR COUNTS are tAffs.<humour>, which the existing triggers keep from the game's lines: 454 (our
-- TEMPER line, +1), 447 (our INUNDATE line, 0), 448 (the sanguine refusal, 0), herbs/014 (the target eats
-- ginger or antimony, the highest -1), 449 (our EVALUATE: "humours are all at normal levels", 0). They hold no
-- name, so ataxiaTemp.alchGroup.who says whose they are: a count of another person is 0 here.
-- Counts only of the target: a TEMPER or an EVALUATE of another person changes nothing here.
-- The INUNDATE line has no capture. The queue's run line of our INUNDATE marks it PENDING: the round reads that
-- humour as 0 at once, but tAffs keeps the count, because trigger 447 reads it (the phlegmatic afflictions) and
-- clears it. With no 447 line and no humour balance refusal (trigger 450) within PENDING_SETTLE seconds, the count
-- is cleared here, and the decision log calls it a GUESS.

ataxiaTemp = ataxiaTemp or {}

alchemistGroup = alchemistGroup or {}
alchemistGroup.config = alchemistGroup.config or {}
local DEFAULTS = {
  sanguineMin    = 2,        -- TRUEWRACK paralysis needs two sanguine tempers (ABADMIN 38)
  inundateHumour = "choleric",  -- health loss, more with more tempers (ABADMIN 40); halved for Sublimation (2780)
  inundateAt     = 3,        -- inundate at this many tempers
  aurifyAt       = 60,       -- AURIFY: health and mana both at or below 60% (ABADMIN 23)
  readingMaxAge  = 8,        -- seconds a health or mana reading of THIS target is trusted
  evalEvery      = 6,        -- seconds between our EVALUATEs
  wrackOrder     = { "paralysis", "asthma", "sensitivity", "slickness", "anorexia", "clumsiness" },
}
for k, v in pairs(DEFAULTS) do
  if alchemistGroup.config[k] == nil then alchemistGroup.config[k] = v end
end

-- The humour of each wrack affliction (ABADMIN 28). Paralysis is the one with a gate.
alchemistGroup.HUMOUR_OF = {
  nausea = "choleric", sensitivity = "choleric", slickness = "choleric",
  stupidity = "melancholic", anorexia = "melancholic", impatience = "melancholic",
  clumsiness = "phlegmatic", weariness = "phlegmatic", asthma = "phlegmatic",
  haemophilia = "sanguine", recklessness = "sanguine", paralysis = "sanguine",
}
local HUMOURS = { "sanguine", "choleric", "melancholic", "phlegmatic" }

local function now() return getEpoch() end
local function low(s) return type(s) == "string" and s:lower() or nil end

-- The session ledger: whose counts tAffs holds, our last EVALUATE reading, the last INUNDATE.
function alchemistGroup.ledger()
  local g = ataxiaTemp.alchGroup
  if type(g) ~= "table" then
    g = { who = nil, eval = nil, evalSentAt = nil, evalSentFor = nil, header = nil, inundate = nil }
    ataxiaTemp.alchGroup = g
  end
  return g
end

local function clearHumours()
  if type(tAffs) ~= "table" then return end
  for _, h in ipairs(HUMOURS) do tAffs[h] = nil end
end

local function isTarget(who) return who ~= nil and who == low(target) end

-- An INUNDATE that ran (queue_Scan) waits this long for its game line (447) or a refusal (450).
local PENDING_SETTLE = 1

-- An unanswered INUNDATE past PENDING_SETTLE: its humour is drained (the run line proves it ran; a refusal would
-- have come with it). `applied` marks the count a guess.
local function settle()
  local i = alchemistGroup.ledger().inundate
  if not i or i.confirmed or i.refused or i.applied then return end
  if now() - i.at < PENDING_SETTLE then return end
  i.applied = true
  if type(tAffs) == "table" and isTarget(i.who) and alchemistGroup.ledger().who == i.who then tAffs[i.humour] = nil end
end

alchemistGroup.settle = settle

-- The humour of an INUNDATE of our target that ran and waits for its line, or nil (settled first). curing/001_Herbs
-- taTempers skips it: the target's ginger cannot take a tempering from a humour that is already drained.
function alchemistGroup.pendingHumour()
  settle()
  local i = alchemistGroup.ledger().inundate
  if i and isTarget(i.who) and not (i.confirmed or i.refused or i.applied) then return i.humour end
  return nil
end

-- Is `name` (a line's capture, any case) our target? The triggers 447 and 448 act on our target only.
function alchemistGroup.isTargetName(name) return isTarget(low(name)) end

-- The tempers of `h` on the target, as the game's lines left them; 0 when they are another person's, and 0 for an
-- INUNDATE that ran and waits for its line.
function alchemistGroup.tempers(h)
  local g = alchemistGroup.ledger()
  if type(target) ~= "string" or g.who ~= target:lower() or type(tAffs) ~= "table" then return 0 end
  settle()
  local i = g.inundate
  if i and i.humour == h and isTarget(i.who) and not (i.confirmed or i.refused or i.applied) then return 0 end
  return tonumber(tAffs[h]) or 0
end

--------------------------------------------------------------------------------
-- The game's lines (called by the triggers)
--------------------------------------------------------------------------------

-- 454, before its +1: "You redirect <name>'s internal fluids, tempering his <humour> humour."
-- Returns false for a person who is not the target: 454 then does not count it (tAffs is the target's).
function alchemistGroup.onTemper(name, humour)
  local g = alchemistGroup.ledger()
  local who = low(name)
  if not isTarget(who) then return false end
  settle()
  if g.who ~= who then clearHumours() end
  g.who = who
  g.humourDownAt = now()
  return true
end

-- OUR HUMOUR BALANCE (wave B3 review, M2). TEMPER and INUNDATE spend it (1.70 s, ABADMIN 24, 40), REAVE 12 s (43). The game
-- says when it is back: "You may manipulate another's humours once more." (trigger 451; Elmer's log, kb/raw/logs/
-- 2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt:142, 209, 290, 362). A spend is stamped on our temper line
-- (454) or on the run line of our INUNDATE (queue_Scan), never on a press.
function alchemistGroup.onHumourBack()
  alchemistGroup.ledger().humourBackAt = now()
end

-- A spend with no balance line for this long counts as back (a missed line must not keep REAVE out for ever): longer
-- than REAVE's own 12 s.
alchemistGroup.HUMOUR_BACKSTOP = 13

--- Is our humour balance back? true when no spend is known, or the balance line came after the last spend, or the
--- backstop passed.
function alchemistGroup.humourReady()
  local g = alchemistGroup.ledger()
  if not g.humourDownAt then return true end
  if g.humourBackAt and g.humourBackAt >= g.humourDownAt then return true end
  return now() - g.humourDownAt >= alchemistGroup.HUMOUR_BACKSTOP
end

--- Our target died (trigger 401): a REAVE hold on it ends.
function alchemistGroup.forgetReave()
  local g = ataxiaTemp and ataxiaTemp.alchGroup
  if type(g) == "table" then g.reave = nil end
end

-- 447: "You inundate <name>'s <humour> humour..." (no capture of this line yet). 447 clears the count itself.
function alchemistGroup.onInundateLine(humour)
  local g = alchemistGroup.ledger()
  local i = g.inundate
  if i and i.humour == humour and now() - i.at < 3 then i.confirmed = true
  else g.inundate = { humour = humour, at = now(), confirmed = true, who = low(target) } end
end

-- queue_Scan: "[System]: Running queued free command: INUNDATE BOB CHOLERIC". Only our target's; the count stays
-- in tAffs for 447 (see settle()). Since wave B3 a round goes as ONE alias (ataxia/003), so queue_Scan hands us the
-- whole chain (`evaluate bob;inundate bob phlegmatic;truewrack ...`): each command of it is read.
function alchemistGroup.onInundateRan(cmd)
  for piece in tostring(cmd):lower():gmatch("[^;/]+") do
    local who, humour = piece:match("^%s*inundate%s+(%w+)%s+(%a+)")
    if humour and isTarget(who) then
      settle() -- a first pending drain that nobody has answered yet is settled before it is overwritten
      alchemistGroup.ledger().inundate = { humour = humour, at = now(), confirmed = false, who = who }
      alchemistGroup.ledger().humourDownAt = now()
      return
    end
  end
end

-- 450: "You are unable to manipulate another's humours at this time." (Elmer's log :270, after a TEMPER; that an
-- INUNDATE gets the same line is UNVERIFIED). A pending INUNDATE was refused: its humour keeps its count.
-- The refusal belongs to the LAST humour command we sent (dispatch records it): a later TEMPER's refusal says
-- nothing about an INUNDATE that ran before it.
function alchemistGroup.onHumourRefused()
  local g = alchemistGroup.ledger()
  -- A REAVE that was sent, or ran a moment ago, was refused: its hold ends now (the review, M2). REAVE spends humour
  -- balance (ABADMIN 43), so the refusal is this line.
  -- The game answers in order: a TEMPER or INUNDATE sent just before the REAVE gets its refusal first. That refusal
  -- (before the REAVE has run, or within 2 s of it) belongs to the earlier verb and leaves the REAVE hold alone (L4).
  local rv = g.reave
  local pv = g.prevHumour
  if rv and pv and pv.kind ~= "reave" and rv.sentAt and rv.sentAt - pv.at < 3 and rv.ranAt then
    g.prevHumour = nil
    if g.inundate and pv.kind == "inundate" and not (g.inundate.confirmed or g.inundate.applied) then g.inundate.refused = true end
    return
  end
  if rv and (not rv.ranAt or now() - rv.ranAt < 2) then
    g.reave = nil
    g.reaveRefusedAt = now()
    return
  end
  local i = g.inundate
  local last = g.lastHumour
  if last and last.kind ~= "inundate" then return end
  if i and not (i.confirmed or i.applied) and now() - i.at < 3 then i.refused = true end
end

-- 449, our EVALUATE. `kind`: "header" (name), "health" / "mana" (current, max), "normal".
-- The header names the person; the other lines say only His or Her, so they count for 3 s after it.
function alchemistGroup.onEvaluate(kind, a, b)
  local g = alchemistGroup.ledger()
  local t = now()
  if kind == "header" then
    g.header = { who = low(a), at = t }
    return
  end
  local h = g.header
  if not h or not h.who or t - h.at > 3 then return end
  if kind == "normal" then
    if not isTarget(h.who) then return end
    clearHumours()
    g.who = h.who
    g.inundate = nil
    return
  end
  local cur, max = tonumber(a), tonumber(b)
  if not cur or not max or max <= 0 then return end
  local e = g.eval
  if not e or e.who ~= h.who or e.headerAt ~= h.at then
    e = { who = h.who, headerAt = h.at }
    g.eval = e
  end
  e[kind] = math.floor(cur / max * 100)
  e[kind .. "At"] = t
end

--------------------------------------------------------------------------------
-- Readings
--------------------------------------------------------------------------------

-- The target's health %, its age and its source: our EVALUATE, our ASSESS or a party call (016), the newest.
function alchemistGroup.health()
  local c = alchemistGroup.config
  local t, tl = now(), low(target)
  local best, at, src
  local e = alchemistGroup.ledger().eval
  if e and e.who == tl and e.health and e.healthAt then best, at, src = e.health, e.healthAt, "evaluate" end
  local x = ataxiaTemp
  if type(x.lastAssess) == "number" and low(x.lastAssessWho) == tl and type(x.lastAssessAt) == "number"
    and (not at or x.lastAssessAt > at) then
    best, at, src = x.lastAssess, x.lastAssessAt, "assess"
  end
  if best and t - at <= c.readingMaxAge then return best, t - at, src, at end
  return nil, at and (t - at) or nil, src, nil
end

-- The target's mana %, from our EVALUATE only.
function alchemistGroup.mana()
  local e = alchemistGroup.ledger().eval
  if e and e.who == low(target) and e.mana and e.manaAt then
    local age = now() - e.manaAt
    if age <= alchemistGroup.config.readingMaxAge then return e.mana, age, e.manaAt end
    return nil, age
  end
  return nil, nil
end

local function shielded()
  return (haveAff and haveAff("shield")) or (type(tAffs) == "table" and tAffs.shield == true) or false
end

local function has(aff)
  if haveAff then return haveAff(aff) == true end
  return type(tAffs) == "table" and tAffs[aff] == true
end

--------------------------------------------------------------------------------
-- The decision (no sends; dispatch sends)
--------------------------------------------------------------------------------

-- The humour action of the round, and why.
function alchemistGroup.humourAction(t)
  local c = alchemistGroup.config
  local ih = c.inundateHumour
  local n = alchemistGroup.tempers(ih)
  if n >= c.inundateAt then return "inundate " .. t .. " " .. ih, "INUNDATE " .. ih .. " at " .. n, "inundate" end
  local s = alchemistGroup.tempers("sanguine")
  if ih ~= "sanguine" and s < c.sanguineMin then
    return "temper " .. t .. " sanguine", "temper sanguine (" .. s .. " of " .. c.sanguineMin .. " for paralysis)", "temper"
  end
  return "temper " .. t .. " " .. ih, "temper " .. ih .. " (" .. n .. " of " .. c.inundateAt .. ")", "temper"
end

-- The wrack of the round: TRUEWRACK the first two afflictions of wrackOrder the target lacks; one -> WRACK;
-- none lacking -> TRUEWRACK the first two allowed (the tracker can be wrong; a cure we missed).
function alchemistGroup.wrackAction(t)
  local c = alchemistGroup.config
  local allowed, lacking, notes = {}, {}, {}
  for _, aff in ipairs(c.wrackOrder) do
    if aff == "paralysis" and alchemistGroup.tempers("sanguine") < c.sanguineMin then
      notes[#notes + 1] = "paralysis needs " .. c.sanguineMin .. " sanguine tempers (" .. alchemistGroup.tempers("sanguine") .. ")"
    else
      allowed[#allowed + 1] = aff
      if not has(aff) then lacking[#lacking + 1] = aff end
    end
  end
  local pick = lacking
  if #lacking == 0 then
    pick = allowed
    notes[#notes + 1] = "refresh: the target has every affliction of the list, so the first two again"
  end
  -- TRUEWRACK wracks TWO HUMOURS (ABADMIN 38; class_things/007 alchemistLock.HUMOUR_OF): the second affliction is the
  -- first later one of another humour (wave B3: sensitivity + slickness, both choleric, was a pair here).
  local second
  for k = 2, #pick do
    if alchemistGroup.HUMOUR_OF[pick[k]] ~= alchemistGroup.HUMOUR_OF[pick[1]] then second = pick[k] break end
  end
  if pick[1] and second then return "truewrack " .. t .. " " .. pick[1] .. " " .. second, pick[1] .. " + " .. second, notes end
  if pick[1] then return "wrack " .. t .. " " .. pick[1], pick[1], notes end
  return nil, "no affliction allowed", notes
end

-- Our field of study: Sublimation changes what INUNDATE phlegmatic gives (ABADMIN 40). The charstats "Spec" (update_stuff/004,
-- ataxia.vitals.knight) is read; that an Alchemist's charstats name the field is UNVERIFIED (live check 427): unread
-- counts as Formulation.
function alchemistGroup.sublimation()
  return ataxia and ataxia.vitals and ataxia.vitals.knight == "Sublimation" or false
end

-- An empty roster: `zz` (the solo round) hands it to the engine, so its pick is the solo order whoever stands in the room.
local function soloRoster()
  return { allies = {}, count = 0, affliction = 0, damage = 0, mixed = 0, unknown = 0, onTarget = 0 }
end

-- THE LOCK (wave B3): class_things/007 alchemistLock.round on the engine's view of the target and our humour counts.
-- nil when the engine or 007 is not loaded (the damage round then decides, as before wave B3).
function alchemistGroup.lockRound(mode, shield)
  local G, L = ataxiaGroupLock, alchemistLock
  if not (type(G) == "table" and G.view and G.choose and type(L) == "table" and L.round) then return nil end
  local tempers = {}
  for _, h in ipairs(HUMOURS) do tempers[h] = alchemistGroup.tempers(h) end
  local spec = L.spec(tempers)
  local view = G.view(spec, mode == "solo" and { group = soloRoster() } or nil)
  local lr = L.round(view, tempers, { shield = shield, sublimation = alchemistGroup.sublimation(), target = target,
                                      humourReady = alchemistGroup.humourReady() })
  lr.view = view
  if lr.plan then
    if G.sayUnreachable then G.sayUnreachable(lr.plan) end
    if G.planLine then lr.plan.line = G.planLine(lr.plan, view) end
  end
  return lr
end

-- The whole round: r.parts (in queue order), r.reason, r.notes, r.evaluate (an EVALUATE is in the round), r.kind
-- ("aurify", "reave", "lock", "copper", "damage"), r.charges (the engine pieces the round gives: charged on its run line).
-- mode: "group" (`sr`, the roster) or "solo" (`zz`, no allies).
function alchemistGroup.decide(mode)
  local c = alchemistGroup.config
  local t = target
  local r = { parts = {}, notes = {} }
  local hp, hpAge, hpSrc, hpAt = alchemistGroup.health()
  local mp, mpAge, mpAt = alchemistGroup.mana()
  local shield = shielded()
  local g = alchemistGroup.ledger()
  -- One AURIFY per reading: the pair of reading times it was sent on. A new EVALUATE (or ASSESS) allows another.
  local readingKey = hp and mp and (low(t) .. "@" .. tostring(hpAt) .. "/" .. tostring(mpAt)) or nil
  local spent = readingKey ~= nil and g.aurifyOn == readingKey

  if not shield and hp and mp and hp <= c.aurifyAt and mp <= c.aurifyAt and not spent then
    r.aurifyKey = readingKey
    r.parts[1] = "aurify " .. t
    r.reason = string.format("AURIFY (health %d%% by %s, mana %d%%)", hp, tostring(hpSrc), mp)
    r.kind = "aurify"
    return r
  end
  if spent then
    r.notes[#r.notes + 1] = string.format("aurify went on this reading (%.1fs and %.1fs old): it waits for a new one",
      hpAge or 0, mpAge or 0)
  elseif shield then
    r.notes[#r.notes + 1] = "aurify waits: the target is shielded"
  elseif not (hp and mp) then
    r.notes[#r.notes + 1] = string.format("aurify needs health and mana of %s in the last %ds (health %s, mana %s)",
      tostring(t), c.readingMaxAge, tostring(hp), tostring(mp))
  else
    r.notes[#r.notes + 1] = string.format("aurify needs health and mana at %d%% or under (health %d%%, mana %d%%)", c.aurifyAt, hp, mp)
  end

  -- THE LOCK FIRST (wave B3; the maintainer's R1: truelock first, damage second). REAVE when its kill condition holds.
  local lr = alchemistGroup.lockRound(mode, shield)
  r.lock = lr
  if lr and lr.route == "reave" then
    r.parts = { "reave " .. t }
    r.kind = "reave"
    r.reaveSecs = lr.reave.seconds
    r.reason = lr.why
    return r
  end
  for _, n in ipairs(lr and lr.notes or {}) do r.notes[#r.notes + 1] = n end

  if not shield then
    local e = g.eval
    local fresh = e and e.who == low(t) and e.manaAt and now() - e.manaAt < c.evalEvery
    local sentRecently = g.evalSentFor == low(t) and g.evalSentAt and now() - g.evalSentAt < c.evalEvery
    if not fresh and not sentRecently then
      r.parts[#r.parts + 1] = "evaluate " .. t
      r.evaluate = true
    end
  end

  -- Into a shield: EDUCE COPPER and the wrack, NO humour action (classlead #497, a player's report, SINGLE: a TEMPER into a
  -- shield knocks our balance before the copper; its own workaround, the PM's ruling on the wave B3 review, M3, until live
  -- check 424). The wrack after the copper may go off equilibrium (ABADMIN 28).
  if shield then r.parts[#r.parts + 1] = "educe copper " .. t end

  if lr and lr.route == "lock" then
    local hum = lr.humour
    if hum then
      r.parts[#r.parts + 1] = hum.verb .. " " .. t .. " " .. hum.humour
      r.humourKind = hum.verb
    end
    local wr = alchemistLock.wrackCommand(t, lr.wrack[1], lr.wrack[2])
    if wr then r.parts[#r.parts + 1] = wr end
    r.charges = lr.charges
    r.inundate = lr.inundate
    -- The command whose run line charges the pieces: the wrack, or the inundate when it gives them alone.
    r.main = wr or (hum and (hum.verb .. " " .. t .. " " .. hum.humour))
    r.kind = "lock"
    r.reason = (shield and "EDUCE COPPER (shield), " or "") .. lr.why
    return r
  end
  if lr then r.notes[#r.notes + 1] = "the damage round: " .. tostring(lr.why) end

  -- No humour action into a shield (classlead #497's workaround, the PM's ruling M3: copper and the wrack until live check
  -- 424), nor while REAVE waits for our humour balance (M2).
  local hum, humWhy, humKind = alchemistGroup.humourAction(t)
  if shield or (lr and lr.reaveWait) then
    hum, humKind = nil, nil
    humWhy = shield and "no humour action into a shield" or "no humour action: REAVE waits for humour balance"
  end
  r.humourKind = humKind
  if hum then r.parts[#r.parts + 1] = hum end
  local wr, wrWhy, wrNotes = alchemistGroup.wrackAction(t)
  for _, n in ipairs(wrNotes) do r.notes[#r.notes + 1] = n end
  if wr then r.parts[#r.parts + 1] = wr end
  r.kind = shield and "copper" or "damage"
  r.reason = (shield and "EDUCE COPPER (shield), " or "") .. humWhy .. ", " .. wrWhy
  return r
end

--------------------------------------------------------------------------------
-- The engine's charge (build rule 1): the pieces of a lock round are charged when the GAME RUNS it (the queue's run
-- line, clean-up/001), never on the key press. A round replaced before it ran charges nothing.
--------------------------------------------------------------------------------
function alchemistGroup.pend(r)
  local g = alchemistGroup.ledger()
  if r.kind == "lock" and type(r.charges) == "table" and #r.charges > 0 and r.main then
    g.pending = { main = r.main:lower(), charges = r.charges, target = low(target), at = now(), inundate = r.inundate }
  else
    g.pending = nil
  end
end

-- The most queue entries a raw round may make, the prefix's commands counted (common brief rule 2: at most 7 of the game's
-- ten).
alchemistGroup.MAX_ENTRIES = 7

-- How long a REAVE that was sent but has not run holds the round (a refusal has no captured line): seconds.
alchemistGroup.REAVE_START_WAIT = 3

--- clean-up/001: "[System]: Running queued <q> command: <cmd>". Our alias name is read as its text (ataxia/003). A REAVE
--- that ran starts its channel; the pending lock round's pieces are charged when its command ran. Returns true on a charge.
function alchemistGroup.groupRan(cmd)
  if type(cmd) ~= "string" then return false end
  local g = ataxiaTemp and ataxiaTemp.alchGroup
  if type(g) ~= "table" then return false end
  local key = cmd:lower():match("^%s*(.-)%s*$")
  local rs = ataxiaTemp.roundSend
  local a = rs and rs.aliases and rs.aliases[key]
  local text = (a and type(a.text) == "string") and a.text:lower() or key
  local rv = g.reave
  if rv and not rv.ranAt and text:find("reave " .. rv.who, 1, true) then
    rv.ranAt = now()
    g.humourDownAt = rv.ranAt -- REAVE spends 12 s of humour balance (43)
  end
  local P = g.pending
  if not P or not text:find(P.main, 1, true) then return false end
  g.pending = nil
  if P.target ~= low(target) or not (ataxiaGroupLock and ataxiaGroupLock.charge) then return false end
  -- A refused INUNDATE (trigger 450 after its run line: onHumourRefused marks it) gave none of its pieces (the review, L3).
  local skip = {}
  local i = g.inundate
  if P.inundate and i and i.refused and i.humour == P.inundate.humour and (i.at or 0) >= (P.at or 0) then
    for _, a in ipairs(P.inundate.covers) do skip[a] = true end
  end
  for _, aff in ipairs(P.charges) do
    if not skip[aff] then ataxiaGroupLock.charge(aff) end
  end
  return true
end

--- Is a REAVE of ours on this target running (or sent and not yet run)? Returns the seconds left and why. Bounded: a
--- REAVE that never ran holds REAVE_START_WAIT s; one that ran holds its channel (ABADMIN 43) and 1 s more.
function alchemistGroup.reaveHolding()
  local g = alchemistGroup.ledger()
  local rv = g.reave
  if not rv or rv.who ~= low(target) then return nil end
  local t = now()
  local untilAt = rv.ranAt and (rv.ranAt + rv.secs + 1) or (rv.sentAt + alchemistGroup.REAVE_START_WAIT)
  if t >= untilAt then
    g.reave = nil
    return nil
  end
  return untilAt - t, rv.ranAt and "REAVE is channelling (no other action)" or "REAVE was sent and has not run yet"
end

--------------------------------------------------------------------------------
-- The decision log (misc_scripts/034; the same helpers as rw_2h/001). A record never changes a send.
--------------------------------------------------------------------------------
local wHead, wMine, wRoute, wCq = nil, nil, nil, nil

local function wTop()
  local W = ataxiaWhy
  if not (W and W.live and W.live()) then return nil end
  local ok, top = pcall(function() local w = W.state(); return w.stack[#w.stack] end)
  if ok and top == "pvp" then return W end
  return nil
end

local function wOpen(route)
  wHead, wMine, wRoute, wCq = route, nil, nil, nil
  local W = ataxiaWhy
  if not (W and W.on and W.live and W.open) then return end
  pcall(function()
    if W.on() and not W.live() then W.open("pvp", { press = "other" }) end
  end)
  if wTop() then
    pcall(function()
      local f = ataxiaWhy.state().frames.pvp
      if f and f.pick == route then
        wRoute = route
        if f.pickWhy then wHead = route .. ": " .. f.pickWhy end
      end
    end)
  end
end

local function wArgs(...)
  local n = select("#", ...)
  local args = { ... }
  for i = 1, n do args[i] = tostring(args[i]) end
  return args, n
end

local function wSkip(name, why, ...)
  local W = wTop()
  if not W then return end
  local args, n = wArgs(...)
  W.skip(name, why, unpack(args, 1, n))
end

local function wHold(why, ...)
  local W = wTop()
  if not W then return end
  local args, n = wArgs(...)
  W.hold(why, unpack(args, 1, n))
end

-- combatQueue() now runs BEFORE the round's pick. A choice it takes (parry, chase) becomes the frame's pick when the
-- frame has none (ataxia/003 queueWhy); the round must stay the pick, and that choice a `TAKEN:` skip. wMark reads the
-- frame's pick before the call, wNoteCq afterwards: a pick that is new or changed is combatQueue's.
local function wMark()
  local W = wTop()
  if not W then return nil end
  local ok, f = pcall(function() return W.state().frames.pvp end)
  if ok and type(f) == "table" then return { pick = f.pick, why = f.pickWhy } end
  return nil
end

local function wNoteCq(mark)
  local W = wTop()
  if not (W and mark) then return end
  pcall(function()
    local f = W.state().frames.pvp
    if f and f.pick and (f.pick ~= mark.pick or f.pickWhy ~= mark.why) then
      wCq = { name = f.pick, why = f.pickWhy }
    end
  end)
end

local function wPick(name, why, ...)
  local W = wTop()
  if not W then return end
  local args, n = wArgs(...)
  pcall(function()
    local text = tostring(wHead) .. " | " .. string.format(why, unpack(args, 1, n))
    local f = W.state().frames.pvp
    if wCq then
      -- combatQueue's choice of this call: the round takes the pick back, the choice is a TAKEN skip.
      wMine = name
      W.pick(name, "%s", text)
      W.skip(wCq.name, "TAKEN: %s", tostring(wCq.why))
      wCq = nil
    elseif f and f.pick and f.pick ~= wRoute and f.pick ~= wMine then
      W.skip(name, "TAKEN: %s", text)
    else
      wMine = name
      W.pick(name, "%s", text)
    end
  end)
end

--------------------------------------------------------------------------------
-- Dispatch
--------------------------------------------------------------------------------

function alchemistGroup.echo(text)
  if leviEcho then leviEcho("alch", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

-- The round's queue lines: the first part with ADDCLEARFULL, the rest with ADD (dispatch sends combatQueue's raw
-- commands before them, as their own send).
function alchemistGroup.sends(parts)
  local out = {}
  for i, p in ipairs(parts) do
    out[i] = (i == 1 and "queue addclearfull free " or "queue add free ") .. p
  end
  return out
end

-- mode: "group" (`sr`, the default) or "solo" (`zz`, wave B3: the same round with no allies known to the engine).
function alchemistGroup.dispatch(mode)
  mode = (mode == "solo") and "solo" or "group"
  wOpen("alchemistGroup.dispatch")
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if cls ~= "Alchemist" then wHold("alchemistGroup.dispatch: the class is %s, not Alchemist", cls) return end
  if not target or target == "" then
    wHold("alchemistGroup.dispatch: no target set")
    if ataxiaEcho then ataxiaEcho("No target set!") end
    return
  end
  local v = gmcp.Char.Vitals or {}
  if v.bal ~= "1" or v.eq ~= "1" then
    wHold("alchemistGroup.dispatch: balance %s, equilibrium %s (both must be 1)", v.bal, v.eq)
    return
  end
  if not (ataxia.playersHere and table.contains(ataxia.playersHere, target)) then
    wHold("alchemistGroup.dispatch: %s is not in ataxia.playersHere", target)
    return
  end
  if reboundHold and reboundHold.gate(alchemistGroup.dispatch) then
    wHold("alchemistGroup.dispatch: rebound hold (waiting for our rebounding to drop)")
    return
  end
  -- REAVE: "you can perform no other actions" (ABADMIN 43), so no round goes while it channels. Bounded (reaveHolding).
  local left, rwhy = alchemistGroup.reaveHolding()
  if left then
    wHold("alchemistGroup.dispatch: %s on %s, %.1f s left", rwhy, tostring(target), left)
    -- One stable line a hold (the review, L2): said when the hold starts, never again for this REAVE.
    local rv = alchemistGroup.ledger().reave
    if rv and not rv.said then
      rv.said = true
      alchemistGroup.echo("<grey>REAVE on " .. tostring(target) .. ": no round goes until it ends, it is refused, or "
        .. tostring(target) .. " dies (at most " .. alchemistGroup.REAVE_START_WAIT .. " s if it does not start, its "
        .. tostring(rv.secs) .. " s and 1 s more once it does).")
    end
    return
  end

  -- A prone-shield hold (ataxia/003) drops only the first `queue addclearfull` line; the `queue add` lines after it
  -- would still go, and the round would stamp its evaluate and aurify. So the whole round waits.
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    if ataxia_proneShieldHeldSay then ataxia_proneShieldHeldSay("the alchemist group round") end
    wHold("alchemistGroup.dispatch: prone-shield hold (a stand and a shield wait in the queue); nothing sent, nothing stamped")
    alchemistGroup.echo("<grey>prone-shield hold: the round waits")
    return
  end

  -- combatQueue() BEFORE the decision (as Shaman and Psion): on Deliverance it calls the party off, sends `cq all`
  -- and `nt`, so a round built before it would go out at the old target.
  local before = target
  local mark = wMark()
  local pre = combatQueue and combatQueue() or ""
  wNoteCq(mark)
  if tdeliverance == true or target ~= before then
    wHold("alchemistGroup.dispatch: Deliverance on %s (combatQueue called a new target: %s); no round this press",
      tostring(before), tostring(target))
    return
  end

  local r = alchemistGroup.decide(mode)
  local g = alchemistGroup.ledger()
  if wTop() then
    local i = g.inundate
    if i and i.applied then
      wSkip("inundate line", "GUESS: the INUNDATE %s of %.1fs ago is counted from the queue's run line only; the game's line is not captured",
        i.humour, now() - i.at)
    end
    if r.kind ~= "aurify" then for _, n in ipairs(r.notes) do wSkip(n:match("^(%a+)") or "note", "%s", n) end end
    wPick(r.reason, "sanguine %s, choleric %s (counts of %s) | shield %s | sends %s",
      alchemistGroup.tempers("sanguine"), alchemistGroup.tempers("choleric"), tostring(g.who),
      tostring(shielded()), table.concat(r.parts, " / "))
  end
  local lines = alchemistGroup.sends(r.parts)
  if #lines == 0 then wHold("alchemistGroup.dispatch: the round is empty") return end
  local sep = ataxia.settings and ataxia.settings.separator or ";"
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  if pre:sub(-#sep) == sep then pre = pre:sub(1, -#sep - 1) end
  -- ONE QUEUE ENTRY PER ROUND (wave B3; build rule 2). Alchemist is in ROUND_DEFAULT_ALIAS (ataxia/003): the round goes
  -- as one chain line that the round shim turns into one server alias, so the game runs it whole. The line starts with
  -- `queue`: the prone-shield filter (ataxia/003) and the shield stamp reset (misc_scripts/031) read the start of a line.
  -- Raw delivery (`aconfig rounds raw`, the basher on), or a round longer than an alias takes: the old layout, each part
  -- its own queue entry (Mudlet splits `;`, .claude/AGENTS.md "chain is NOT one queue entry").
  local alias = ataxia_roundMode and ataxia_roundMode() == "alias"
  if alias then
    local text = (pre ~= "" and (pre:gsub("%" .. sep:sub(1, 1), "/") .. "/") or "") .. table.concat(r.parts, "/")
    local max = ataxia_roundMaxText and ataxia_roundMaxText() or 138
    if #text > max then
      alias = false
      wSkip("one alias", "the round is %d characters, over the %d an alias takes: each part its own queue entry", #text, max)
    end
  end
  if alias then
    send("queue addclearfull free " .. (pre ~= "" and (pre .. sep) or "") .. table.concat(r.parts, sep))
  else
    -- THE GAME'S QUEUE LIMIT (common brief rule 2; HELP 4.6.1, kb/raw/help/4.6.1_queueing.txt:58: ten queued commands
    -- across all queues, and ADDCLEAR fails above it). The worst case counts the prefix's raw commands as if the game's
    -- auto-queue held each (combatQueue, ataxia/003: g body, g gold, stand, parry, a chase step: five) with the parts
    -- (EVALUATE, the humour action, the wrack: three; a shield round copper and the wrack). Above MAX_ENTRIES the rider
    -- EVALUATE goes: 5 + 2 = 7.
    local n = 0
    for piece in (pre .. sep):gmatch("[^" .. "%" .. sep:sub(1, 1) .. "]+") do
      if piece:match("%S") then n = n + 1 end
    end
    if n + #r.parts > alchemistGroup.MAX_ENTRIES and r.evaluate then
      for k = #r.parts, 1, -1 do
        if r.parts[k]:find("^evaluate ") then table.remove(r.parts, k) end
      end
      r.evaluate = false
      lines = alchemistGroup.sends(r.parts)
      wSkip("evaluate", "the queue limit: %d prefix commands and %d parts would pass %d", n, #r.parts + 1,
        alchemistGroup.MAX_ENTRIES)
    end
    if pre ~= "" then send(pre) end
    for i = 1, #lines do send(lines[i]) end
  end
  if r.humourKind then g.lastHumour = { kind = r.humourKind, at = now() } end
  if r.evaluate then g.evalSentAt, g.evalSentFor = now(), low(target) end
  if r.aurifyKey then g.aurifyOn = r.aurifyKey end
  if r.kind == "reave" then
    g.prevHumour = g.lastHumour
    g.reave = { who = low(target), secs = r.reaveSecs or 10, sentAt = now() }
    g.lastHumour = { kind = "reave", at = now() }
  end
  alchemistGroup.pend(r)
  -- Only a change is said (v4.7.702).
  local plan = r.lock and r.lock.plan
  local line = "<white>" .. r.reason .. "<grey> | sanguine " .. alchemistGroup.tempers("sanguine")
    .. ", phlegmatic " .. alchemistGroup.tempers("phlegmatic") .. ", choleric " .. alchemistGroup.tempers("choleric")
    .. (plan and plan.line and (" | " .. plan.line) or "")
  if ataxia_echoOnChange then
    ataxia_echoOnChange("alchgroup:round", line, function(t) alchemistGroup.echo(t) end)
  else
    alchemistGroup.echo(line)
  end
end
