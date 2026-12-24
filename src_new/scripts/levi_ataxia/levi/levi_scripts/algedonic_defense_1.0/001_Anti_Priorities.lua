--[[mudlet
type: script
name: Anti Priorities
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Algedonic Defense 1.0
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- unnamed > For Levi > Levi_062424 > leviticus > LeviAtaxia > Levi  Scripts > Algedonic Defense 1.0 > Anti Priorities

-- ============================================================================
-- CORE FUNCTIONS (moved from _groups.yaml inline script)
-- ============================================================================

-- mystack is bootstrapped in _groups.yaml with SEVEN herbs while whatcures lists EIGHT --
-- ["pear"] = {"pressure"} has no counter. That divergence was invisible while the suffixed
-- name (`pressure3`) matched nothing; passing BASE names made it a crash. Sync the two here
-- rather than in the YAML so any future herb added to one is picked up automatically.
function Algedonic.SyncStackKeys()
  Algedonic.mystack = Algedonic.mystack or {}
  for herb in pairs(Algedonic.whatcures or {}) do
    Algedonic.mystack[herb] = Algedonic.mystack[herb] or 0
  end
end

-- How many afflictions currently contend for this herb? NINE call sites compared
-- `Algedonic.mystack["<herb>"]` against a number with no nil guard, and mystack is
-- bootstrapped only by the inline init in _groups.yaml -- so a herb present in whatcures but
-- not in that literal (["pear"] was exactly that) threw on comparison rather than reading 0.
function Algedonic.stackOf(herb)
  return (Algedonic.mystack and Algedonic.mystack[herb]) or 0
end

function Algedonic.Stack_My_Affs(adding, aff)
  Algedonic.SyncStackKeys()
  local stack = "default"
  for i, j in pairs(Algedonic.whatcures or {}) do
    if table.contains(j, aff) then
      stack = i
      break
    end
  end
  if stack == "default" then return end
  -- `or 0`: whatcures carries a ["pear"] = {"pressure"} entry that mystack has no key for,
  -- so this threw on every pressure gain the moment v4.7.274 started passing BASE names
  -- (the old suffixed `pressure3` matched nothing and returned above). Any future herb
  -- added to one table and not the other now self-heals instead of erroring.
  --
  -- Floored at 0: these are DERIVED counts. A cure with no matching gain -- an affliction
  -- applied before the system loaded, or anything the full Char.Afflictions.List rebuild
  -- did not see -- would otherwise walk them negative, which silently satisfies every
  -- `mystack[x] <= 1` test that reads them.
  if adding == true then
    Algedonic.mystack[stack] = (Algedonic.mystack[stack] or 0) + 1
  else
    Algedonic.mystack[stack] = math.max(0, (Algedonic.mystack[stack] or 0) - 1)
  end
end

function Algedonic.Echo(thing)
  cecho("\n<light_cyan>[Levi]: <white>"..thing)
end

function Algedonic.Count_My_Affs()
  local count = 0
  for _, v in pairs(ataxia.afflictions) do
    if v then
      count = count + 1
    end
  end
  return count
end

-- ============================================================================
-- PARALYSIS FIRST: the one door for every `curing prioaff` in this file (v4.7.559)
-- ============================================================================
--
-- HELP CURING: "CURING PRIOAFF <affliction> - Temporarily prioritise an affliction until said
-- affliction is cured." The game holds ONE such affliction and the newest command replaces it (our
-- recordings: `Now prioritising the timeloop affliction.` while anorexia was held, and anorexia never
-- got its `No longer prioritising` line). While it is held, the eating balance goes to it before
-- paralysis, whatever the curingset says.
--
-- Two group fights on 2026-12-02 show the cost (kb/raw/logs/ours/2026-12-02_*.log):
--   10:49:49.61 asthma, then paralysis, from one hit. The handler saw the asthma first (GMCP sends
--               one event for each) and sent prioaff asthma. 10:49:51.13 we ate aurum, still
--               paralysed. 10:49:51.89 Grounde impaled us ("your helpless body").
--   11:04:29.77 prioaff sensitivity (the kelp dig). 11:04:30.22 paralysis. 11:04:31.41 the balance
--               came back and we ate aurum. 11:04:31.71 Ada impaled us. 11:04:33.95 we died.
-- Paralysis stops the attack, the tree, the shield, EPITOMISE and every move, and it is enough for an
-- impale. So:
--   * `yields = true` is for a reaction that its handler sends only while we are NOT paralysed. It is
--     not sent while we are, and a paralysis that comes later takes the slot back.
--   * With two or more attackers (ataxiaDanger.groupFight) every reaction on the eating balance
--     yields, guarded by its handler or not.
--   * Alone against one person, a handler that chose another cure over paralysis on purpose keeps
--     its choice.
--   * In the tower the prompt heartbeat ORDERS paralysis when its own choice is eaten (`order`, below).
--   * While we must LEAVE, every asthma and slickness order gives way, whoever sends it (ataxia_leaveYields, below).
--   * Never under aeon (asthma there opens the smoke that cures it), and never for a cure that is
--     not eaten (a salve cure does not use the balance that paralysis needs).

-- Is the AFFLICTION aeon on us, from the game's own event? A Magi's vibration of retardation slows us too, and
-- retardationOn() then puts the same `ataxia.afflictions.aeon` up; but no elm cures that, so no rule waits for it
-- (v4.7.562). The flag is set and cleared in ataxia/004.
function Algedonic.aeonUp()
  return (ataxia.afflictions.aeon and ataxiaTemp and ataxiaTemp.aeonGiven) and true or false
end

local function prioEaten(aff)
  local base = tostring(aff):gsub("%d+$", "")
  for _, list in pairs(Algedonic.whatcures or {}) do
    if table.contains(list, base) then return true end
  end
  return false
end

local function prioGroupFight()
  return (ataxiaDanger and ataxiaDanger.groupFight and ataxiaDanger.groupFight()) and true or false
end

-- A stack that is one step from its finisher keeps the slot also while we are paralysed: FINALE needs five crescendos
-- (record 3189), and DECONSTRUCT kills with two unweavings at three each (record 2705). They are eaten cures, and
-- Algedonic.whatcures names them since v4.7.560; before that they kept the slot because the table missed them.
local FINISHER_STACKS = { crescendo = 4, unweavingmind = 2, unweavingbody = 2 }
local function prioNearFinisher(aff)
  local at = FINISHER_STACKS[aff]
  return at ~= nil and (tonumber(ataxia.afflictions[aff]) or 0) >= at
end

-- Does paralysis go before this reaction, now?
local function prioParalysisWins(aff, yields)
  local a = ataxia.afflictions
  if aff == "paralysis" or not a.paralysis or Algedonic.aeonUp() or prioNearFinisher(aff) then return false end
  return (yields or prioGroupFight()) and prioEaten(aff)
end

local function prioSend(aff, yields, quiet)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.prioSlot = { aff = aff, yields = yields and true or false, ours = true, pendingUntil = getEpoch() + 0.5 }
  ataxiaTemp.prioSent = ataxiaTemp.prioSent or {}
  ataxiaTemp.prioSent[aff] = { at = getEpoch(), yields = yields and true or false }
  if quiet then send("curing prioaff " .. aff, false) else send("curing prioaff " .. aff) end
end

-- Does the prompt heartbeat (ataxia_preLockEscalate) ask for anorexia now? We cannot eat then, and a second of the three
-- lock afflictions is up. A handler that sends its own choice here takes the slot, the heartbeat takes it back on the
-- next prompt, and the two change it for as long as the fight lasts (v4.7.560).
local function heartbeatHolds()
  local a = ataxia.afflictions
  return (a.anorexia and (a.asthma or a.slickness or a.bloodfire) and ataxia_needLockBreak and not ataxia_needLockBreak()) and true or false
end

-- Two of the three lock afflictions are up: the prompt heartbeat owns the slot. A class handler that sends its own choice on
-- each event takes it, and the heartbeat takes it back on the next prompt. The heartbeat is silent while our class cure must
-- break a lock (also whispering madness or slime with asthma); without anorexia a herb still goes down then, so the handler speaks.
function Algedonic.lockGrows()
  if not ataxia_lockComponents or #ataxia_lockComponents() < 2 then return false end
  return affed("anorexia") or not (ataxia_needLockBreak and ataxia_needLockBreak())
end

-- The affliction that holds the slot, or nil.
function ataxia_prioSlot()
  local s = ataxiaTemp and ataxiaTemp.prioSlot
  return s and s.aff or nil
end

-- Aeon with free lungs: the elm goes first, whatever a handler or the heartbeat asks for. Several handlers take the slot on
-- each event without a look at aeon (Depthswalker, Shaman, Pariah, Waterlord).
-- `order` (the pre-lock heartbeat in the tower): when paralysis wins, send its order also when no reaction of ours holds
-- the slot. Death 2026-12-09 15:12: paralysed for 11 s with the slot free, the server ate aurum for sensitivity at 44.541,
-- though the bash set ranks paralysis 2 and sensitivity 6. To yield alone would have left that choice to the server.
-- `opts` (optional): quiet = send without the echo; defer = when paralysis wins, remember the order and send it
-- when paralysis is cured (ataxia_prioDeferredCured), if the affliction is still on. A yield is a delay, never a drop
-- (review 2026-12-16, M2). Returns sent-something, and "deferred" when the order waits behind paralysis.
local DEFER_MAX = 30 -- s: an order older than this is not sent after the cure
function ataxia_prioAff(aff, yields, order, opts)
  opts = opts or {}
  if aff ~= "aeon" and Algedonic.aeonUp() and not affed("asthma") then
    if ataxia_prioSlot() ~= "aeon" then prioSend("aeon", false) end
    return false
  end
  -- WE MUST LEAVE (below): the handlers of the Occultist, the Apostate and the Alchemist order asthma over paralysis on each
  -- event, and the heartbeat asks here too. The order for paralysis goes out also when an older asthma order holds the slot.
  local leave = ataxia_leaveYields(aff)
  order = order or leave
  if prioParalysisWins(aff, yields or leave) then
    if opts.defer then
      ataxiaTemp = ataxiaTemp or {}
      ataxiaTemp.prioDeferred = ataxiaTemp.prioDeferred or {}
      ataxiaTemp.prioDeferred[aff] = { yields = yields and true or false, quiet = opts.quiet and true or false, at = getEpoch() }
      return ataxia_paralysisFirst(order), "deferred"
    end
    return ataxia_paralysisFirst(order)
  end
  prioSend(aff, yields, opts.quiet)
  return true
end

-- Called with the base name of each cured affliction (ataxia/004 lostAff). Paralysis cured: send the orders that waited, if their
-- affliction is still on and the wait was short. Their own affliction cured: forget the order.
function ataxia_prioDeferredCured(cured)
  local d = ataxiaTemp and ataxiaTemp.prioDeferred
  if not d then return end
  if cured ~= "paralysis" then d[cured] = nil return end
  ataxiaTemp.prioDeferred = nil
  local names = {}
  for aff in pairs(d) do names[#names + 1] = aff end
  table.sort(names)
  for _, aff in ipairs(names) do
    local r = d[aff]
    -- At SEND time (ataxia_pveListOn again), not at the time of the order: the fight may have left PvE, and the class rules (Algedonic.Prioritize,
    -- which the caller has run first) may have taken the slot. Paralysis's own order is no holder: it is over.
    local slot = ataxia_prioSlot()
    local held = slot and slot ~= aff and slot ~= "paralysis" and affed(slot)
    if affed(aff) and getEpoch() - r.at < DEFER_MAX and ataxia_pveListOn and ataxia_pveListOn() and not held then
      ataxia_prioAff(aff, r.yields, nil, { quiet = r.quiet })
      if aff == "recklessness" then ataxiaTemp.recklessPrioAt = getEpoch() end -- the throttle of ataxia_prioRecklessness
    end
  end
end

-- Death, login and reload end the waiting orders: they belong to a fight that is over. The marker of the Psion's haemophilia
-- order (AntiPsion) too: the server's slot ends with the cure, and a stale marker would keep its echo silent in the next fight.
function ataxia_prioDeferredClear()
  if ataxiaTemp then ataxiaTemp.prioDeferred = nil; ataxiaTemp.psionHaemOrder = nil end
end
ataxia_prioDeferredClear() -- a reload of this file

-- Forget a waiting order (its affliction became permanent, or the fight ended).
function ataxia_prioDeferredDrop(aff)
  local d = ataxiaTemp and ataxiaTemp.prioDeferred
  if d then d[aff] = nil end
end

-- A deliberate choice of a handler (impatience against a Serpent, confusion with disrupted, darkshade) KEEPS its choice over
-- paralysis in a fight against a player (the door's rule above: a handler that chose another cure on purpose). Only while
-- in PvE (ataxia_pveListOn, the ONE rule of v4.7.708: the bash set is active, not away, known to exist), where no denizen builds a
-- lock on purpose and paralysis holds us in the room, does it yield, and
-- then it is deferred, not dropped. Outside that, the old bare send. Returns sent-something, and "deferred" when it waits.
function ataxia_prioAffChosen(aff, quiet)
  if ataxia_pveListOn and ataxia_pveListOn() then
    return ataxia_prioAff(aff, true, nil, { quiet = quiet, defer = true })
  end
  if quiet then send("curing prioaff " .. aff, false) else send("curing prioaff " .. aff) end
  return true
end

-- Give the slot back: the danger that it was for is over, but the affliction is still up, and the server would go on
-- with it first. HELP CURING: "CURING PRIOAFF NONE - Remove a temporarily prioritised affliction". An order that the player
-- typed is not ours to take back.
-- `always`: send the release also when the affliction is not in our table (a PREDICTED recklessness: `curing predict` puts no
-- flag, yet the order went out; the Bravado line must still take it back).
function ataxia_prioRelease(aff, always)
  local s = ataxiaTemp and ataxiaTemp.prioSlot
  if not s or s.aff ~= aff or not s.ours then return false end
  ataxiaTemp.prioSlot = nil
  ataxiaTemp.prioReleased = { aff = aff, at = getEpoch() }
  if always or affed(aff) then send("curing prioaff none") end
  return true
end

-- May a STANDING FALLBACK order (the Alchemist's tempers, the Psion's haemophilia: 2026-12-18) take the slot now? Only a
-- free slot, a slot for paralysis, a slot whose affliction is gone, or one of the handler's own orders (`own`; `own.tempered`
-- = any tempered humour). Such an order stands while its affliction is held, and Prioritize runs on every gain and loss: without
-- this it took the slot back from every other order on the next event, the PvP confusion-with-disrupted order
-- (curing/004_Confusion_Disrupted) first of all, and loyalFirst, the deferred orders and the limb pre-orders never got it
-- (review of 51f566571, M2). Returns true, or false and the holder.
function Algedonic.slotFreeFor(own)
  local slot = ataxia_prioSlot()
  if not slot or slot == "paralysis" or not affed(slot) then return true end
  if own[slot] or (own.tempered and slot:find("^tempered")) then return true end
  return false, slot
end

-- The door for a rule on a LEVEL ("pressure at three"). On: one order, not one on each event, and none under aeon, whose
-- cure goes first. Off: the slot goes back while some of the affliction is left. At 0 a stack changes (the game takes
-- the old level away and then gives the new one), so nothing happens then.
function Algedonic.prioWhile(aff, on, yields)
  if not on then return affed(aff) and ataxia_prioRelease(aff) or false end
  if Algedonic.aeonUp() then return false end
  if ataxia_prioSlot() == aff then
    ataxiaTemp.prioSlot.yields = yields and true or false -- a paralysis that comes now asks this (ataxia_paralysisFirst)
    return false
  end
  return ataxia_prioAff(aff, yields)
end

-- Called on every affliction gained (ataxia/004 gotAff), after the class handler ran. Sends the
-- paralysis priority when another eaten reaction holds the slot, and always in a group fight.
function ataxia_paralysisFirst(order)
  local a = ataxia and ataxia.afflictions
  if not (a and a.paralysis) or Algedonic.aeonUp() then return false end
  local s = ataxiaTemp and ataxiaTemp.prioSlot
  if s and s.aff == "paralysis" then return false end
  -- A cure that is not eaten (prone, the head, anorexia) keeps the slot while we have it: it uses another
  -- balance, and the set itself eats for paralysis then.
  if s and affed(s.aff) and (not prioEaten(s.aff) or prioNearFinisher(s.aff)) then return false end
  local group = prioGroupFight()
  local yields = s and (s.yields or (s.ours and ataxia_leaveYields(s.aff)))
  if not group and not order and not (yields and prioEaten(s.aff)) then return false end
  prioSend("paralysis", false)
  return true
end

-- WE MUST LEAVE (2026-12-21): the advisor says LEAVE (misc_scripts/054) or `pvpleave` waits (055). Paralysis stops every
-- move, so then every asthma and slickness order of ours gives way to it: the heartbeat's and a class handler's, at the one
-- door (ataxia_prioAff) and in the slot (ataxia_paralysisFirst). The rule ends with the LEAVE: no order is marked. Death 2026-12-18 13:40:34: asthma ordered at 26.104,
-- LEAVE at 26.337, the aurum of 27.772 took sensitivity, seven moves were refused as paralysed (27.459 to 28.816),
-- and paralysis was cured at 32.295.
-- In no other duel does this choice yield (the maintainer's open question: docs/reviews/review-740-fights-2026-12-17.md, B-5).
function ataxia_mustLeave()
  local F = ataxiaTemp and ataxiaTemp.fightState
  if type(F) == "table" and F.state == "LEAVE" then return true end
  return ataxia_leaving ~= nil and ataxia_leaving() == true
end

-- Does an order for this affliction give way to paralysis because we must leave? Only asthma and slickness. Not the asthma against a
-- Psion whose unweaving spirit is at two or more: only a smoke stops her FLURRY (AntiPsion, WHY ASTHMA STANDS OVER PARALYSIS).
function ataxia_leaveYields(aff)
  if not (aff == "asthma" or aff == "slickness") or not ataxia_mustLeave() then return false end
  local spirit = ataxia.afflictions.unweavingspirit
  spirit = type(spirit) == "number" and spirit or (spirit and 1 or 0)
  return not (aff == "asthma" and spirit >= Algedonic.PSION_FLURRY_ASTHMA and ataxia_facingClass and ataxia_facingClass() == "Psion")
end

-- The moment the state becomes LEAVE (054 F.check), and each press of `pvpleave` (055 L.press): the heartbeat waits up to 1.5 s, and the herb balance may come back first.
-- Only an asthma or a slickness order of ours in the slot gives way. Another choice of a class handler over paralysis stays
-- (impatience for a Bard, weariness for a Sentinel). An order that the player typed is not ours to take back.
-- Not paralysed yet: nothing is sent, and a paralysis that comes takes the slot (ataxia_paralysisFirst, from gotAff).
-- With anorexia up too: the server eats in the moment it is cured, before any prompt of ours, so the order must stand by then.
function ataxia_leaveParalysisFirst()
  local a = ataxia and ataxia.afflictions or {}
  local s = ataxiaTemp and ataxiaTemp.prioSlot
  if not a.paralysis or not s or not s.ours or not affed(s.aff) or not ataxia_leaveYields(s.aff) then return false end
  local was = s.aff
  local sent = ataxia_paralysisFirst()
  if sent and ataxia_decision then
    pcall(ataxia_decision, "curing", "paralysis first", "LEAVE: paralysis stops every move; the slot held " .. was)
  end
  return sent
end

-- The game's own lines (curing_bals/ trigger Prioaff Slot): `Now prioritising the X affliction.` and
-- `[Curing]: No longer prioritising the X affliction.` A line outranks what we sent. The `Now` line
-- of a prioaff that another script or the player sent has no `yields`, so it is kept as it is.
function ataxia_onPrioSlot(aff, on)
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.prioSlot
  if on then
    if not (s and s.aff == aff) then
      -- The answer to an order that we took back in the meantime (ataxia_prioRelease).
      local r = ataxiaTemp.prioReleased
      if not s and r and r.aff == aff and getEpoch() - r.at < 0.5 then return end
      -- Two sends in one packet: the first answer must not undo the second send.
      if s and s.pendingUntil and getEpoch() < s.pendingUntil then return end
      -- A late answer, or the answers to A, B, A: an order that we sent a moment ago stays ours.
      local o = ataxiaTemp.prioSent and ataxiaTemp.prioSent[aff]
      local ours = o and getEpoch() - o.at < 3
      ataxiaTemp.prioSlot = { aff = aff, yields = ours and o.yields or false, ours = ours or nil }
    else
      s.pendingUntil = nil -- the answer to our send: a later row is a later command
    end
  elseif s and s.aff == aff then
    -- GMCP comes before the text. An affliction that was cured and came back in one packet is on us again when this row
    -- tells of the cure. Our order for the new one is on its way then (it reaches the game later), or the handler saw the
    -- slot still on it and sent nothing: then it must look again.
    if affed(aff) and s.pendingUntil and getEpoch() < s.pendingUntil then return end
    ataxiaTemp.prioSlot = nil
    local at = affed(aff) and ataxiaTemp.gainedAt and ataxiaTemp.gainedAt[aff]
    if at and getEpoch() - at < 0.5 then Algedonic.Prioritize() end
  end
end

-- ============================================================================
-- MANA FIRST FOR A WHILE: the one door for a sip order that is ours (v4.7.560)
-- ============================================================================
--
-- `ataxia.settings.priohealth` is the PLAYER's choice (the toggle alias), and it is saved. The game answers every order
-- with "Curing will now prioritise mana over health.", and trigger 720 writes that into the setting. So our own order for
-- a fight would become the player's saved choice, and nothing would put health back. Here:
--   * each reason (an angel's sap, mindravaged) turns on and off by itself, and an order goes out only when the first one
--     starts and the last one ends;
--   * the answer to our own order does not touch the setting (Algedonic.sipAnswer, called by trigger 720);
--   * a player who sips mana first by choice gets no order;
--   * `sipOurs` = the server has mana first because of us. It is saved on purpose: the server keeps the order over a
--     restart of Mudlet, and ataxiaTemp does not;
--   * `hh` while it is ours means "give me health back" (Algedonic.sipToggle): no order of ours for 60 s after it;
--   * an order without an answer goes out again (Algedonic.sipCheck): the link can drop with the order on its way.
local SIP_ANSWER, SIP_TRIES, SIP_REFUSED = 10, 3, 60

local function sipState()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.sip = ataxiaTemp.sip or { reasons = {}, asked = {} }
  return ataxiaTemp.sip
end

local function sipOrder(first, again)
  local s = sipState()
  if not again then
    if not s.open and s.askedAt and getEpoch() - s.askedAt > SIP_ANSWER then s.asked = {} end
    s.open, s.tries = first, 0
  end
  s.tries = s.tries + 1
  s.asked[first], s.askedAt = (s.asked[first] or 0) + 1, getEpoch()
  if not again then s.need = s.asked[first] end -- so many rows until this order is answered; one sent again adds none
  ataxia_sendCuringPriority("curing priority " .. first, false)
end

-- Returns true and what goes first now when an order went out. The end of one reason can send "mana": another one still wants it.
function Algedonic.sipMana(reason, on)
  local s = sipState()
  s.reasons[reason] = on and true or nil
  local set = ataxia.settings
  if not set then return false end
  if next(s.reasons) ~= nil then
    -- `sipOurs` says whether the order is out, not the reasons: one that was refused (`hh`, or his own mana first) must not keep
    -- the next one from its order. Who still wants mana asks again (Algedonic.sipWanted).
    if set.sipOurs or set.priohealth == false or getEpoch() < (s.refusedUntil or 0) then return false end
    set.sipOurs = true
    sipOrder("mana")
    return true, "mana"
  end
  if not set.sipOurs then return false end
  set.sipOurs = nil
  if set.priohealth == false then return false end
  sipOrder("health")
  return true, "health"
end

-- The order of a class rule, with its line on the screen. `what` = why, for the mana line.
local function sipForClass(class, want, what)
  local sent, first = Algedonic.sipMana(class:lower(), want)
  if not sent then return end
  if first == "health" then
    Algedonic.Echo("<cyan>" .. class:upper() .. " - HEALTH FIRST again<white>")
  elseif want then
    Algedonic.Echo("<cyan>" .. class:upper() .. " - MANA FIRST<white> (" .. what .. " mana)")
  else
    local who = {}
    for reason in pairs(sipState().reasons) do who[#who + 1] = reason end
    table.sort(who)
    Algedonic.Echo("<cyan>MANA FIRST<white> (" .. table.concat(who, ", ") .. ")")
  end
end

-- Does a rule that wants mana have to ask (again)? Yes when it starts, and while no order of ours is out: the 60 s after `hh` are over,
-- or the player sips health first again.
function Algedonic.sipWanted(want, was)
  return want ~= (was or false) or (want and ataxia.settings ~= nil and not ataxia.settings.sipOurs)
end

-- The player's own switch (alias `hh`). It goes through the same queue as our orders, so that it cannot pass one.
function Algedonic.sipToggle()
  local set, s = ataxia.settings, sipState()
  if set.sipOurs then
    set.sipOurs, set.priohealth = nil, true
    s.refusedUntil = getEpoch() + SIP_REFUSED
    sipOrder("health")
    return "health"
  end
  set.priohealth = not set.priohealth
  local first = set.priohealth and "health" or "mana"
  if set.priohealth then s.refusedUntil = getEpoch() + SIP_REFUSED end -- he just said health
  sipOrder(first)
  return first
end

-- The game did not answer our last order: send it again, three times in all. An order that still waits in the queue of
-- ataxia_sendCuringPriority was not sent yet, so its 10 s start when it leaves the queue.
function Algedonic.sipCheck()
  local s = ataxiaTemp and ataxiaTemp.sip
  if not s or not s.open then return false end
  for _, e in ipairs(ataxia and ataxia.prioThrottle and ataxia.prioThrottle.commands or {}) do
    if e.cmd == "curing priority " .. s.open then
      s.askedAt = getEpoch()
      return false
    end
  end
  if getEpoch() - s.askedAt <= SIP_ANSWER then return false end
  if s.tries >= SIP_TRIES then
    s.open = nil
    return false
  end
  sipOrder(s.open, true)
  return true
end

-- Is this row of the game the answer to an order of ours? Then it is not the player's choice. An order can wait long in
-- the queue, so the rows stay ours while one is open (sipCheck ends that), and 10 s more.
function Algedonic.sipAnswer(first)
  local s = ataxiaTemp and ataxiaTemp.sip
  if not s or (s.asked[first] or 0) < 1 then return false end
  if not s.open and getEpoch() - s.askedAt > SIP_ANSWER then return false end
  s.asked[first] = s.asked[first] - 1
  if s.open == first then
    s.need = s.need - 1
    if s.need <= 0 then s.open = nil end
  end
  return true
end

-- After a restart in a fight: our order is still on the server, and no reason is left that will end it.
function Algedonic.sipPutBack()
  local set = ataxia and ataxia.settings
  if not set or not set.sipOurs or (ataxiaTemp and ataxiaTemp.sip) then return false end
  set.sipOurs = nil
  if set.priohealth == false then return false end
  sipOrder("health")
  return true
end

-- ============================================================================
-- DISPATCHER — table-driven, calls class-specific Anti* handler
-- ============================================================================

Algedonic._handlers = {
  Apostate = "AntiApostate",
  Alchemist = "AntiAlchemist",
  Bard = "AntiBard",
  Blademaster = "Blademaster",
  Serpent = "AntiSerpent",
  Shaman = "AntiShaman",
  Magi = "AntiMagi",
  Sylvan = "AntiSylvan",
  Unnamable = "AntiUnnamable",
  Psion = "AntiPsion",
  Priest = "AntiPriest",
  Sentinel = "AntiSentinel",
  Pariah = "AntiPariah",
  Occultist = "AntiOccultist",
  Druid = "AntiDruid",
  Jester = "AntiJester",
  Monk = "AntiShikudo",
  Shikudo = "AntiShikudo",
  Depthswalker = "AntiDepthswalker",
  Airlord = "AntiAirlord",
  Waterlord = "AntiWaterlord",
  Firelord = "AntiFirelord",
  Earthlord = "AntiEarthlord",
  Paladin = "AntiPaladin",
  Infernal = "AntiInfernal",
}

function Algedonic.Prioritize()
  local facing = ataxia_facingClass()
  -- A Bard's impatience order (AntiBard, Algedonic.bardFirst) is taken back once we no longer face a Bard: it was for
  -- the Bard's Sunset, and another class has its own order (the review of 2e23a3895, LOW). Only our own slot is released.
  if facing ~= "Bard" and ataxiaTemp and ataxiaTemp.bardImpatienceOrder then
    ataxiaTemp.bardImpatienceOrder = nil
    Algedonic.prioWhile("impatience", false)
  end
  -- The same for the Tekura leg slot (AntiTekura, 003): it is for a Monk, and a Monk handler only runs while we face one.
  if facing ~= "Monk" and facing ~= "Shikudo" and Algedonic.releaseTekuraLegs then Algedonic.releaseTekuraLegs() end
  -- The FLURRY asthma order (AntiPsion) stands over paralysis only against a Psion (review 740, B-4).
  if facing ~= "Psion" and ataxiaTemp and ataxiaTemp.psionAsthmaOrder then
    ataxiaTemp.psionAsthmaOrder = nil
    Algedonic.prioWhile("asthma", false)
  end
  -- The Alchemist's temper order (Algedonic.alchemistTempers) is for his INUNDATE and REAVE.
  if facing ~= "Alchemist" and ataxiaTemp and ataxiaTemp.alchemistTemperOrder then
    ataxiaTemp.alchemistTemperOrder = nil
    local slot = ataxia_prioSlot()
    if slot and slot:find("^tempered") then Algedonic.prioWhile(slot, false) end
  end
  -- The same for its haemophilia order (AntiPsion, psionHaemophilia): it was for her bloodfire lock.
  if facing ~= "Psion" and ataxiaTemp and ataxiaTemp.psionHaemOrder then
    ataxiaTemp.psionHaemOrder = nil
    Algedonic.prioWhile("haemophilia", false)
  end
  local handlerName = facing and Algedonic._handlers[facing]
  if handlerName and Algedonic[handlerName] then
    Algedonic[handlerName]()
  end
  Algedonic.loyalFirst()
  if Algedonic.skullGuard then Algedonic.skullGuard() end
end

-- OUR LOYALS (v4.7.563). Disloyalty takes the homunculus of an Alchemist and the daemon of an Apostate out of the fight,
-- and the developer keeps it so: "disloyalty is rough on classes that have powerful class loyals" (classlead #257). Its cure
-- is smoked (valerian), so asthma holds it. This rule takes only a slot that nobody holds: it cannot fight a class handler.
local function loyalSeat()
  return not (ataxiaBasher and ataxiaBasher.enabled) and ataxia_isClass and (ataxia_isClass("alchemist") or ataxia_isClass("apostate"))
    and ataxia_facingClass() and true or false
end

function Algedonic.loyalFirst()
  local a = ataxia.afflictions
  if not (a.disloyalty and a.asthma) or ataxia_prioSlot() or not loyalSeat() or Algedonic.lockGrows() then return false end
  return Algedonic.prioWhile("asthma", true, true)
end

-- ============================================================================
-- GENERIC SWAPS — unified from Priority Swaps (003) + Class Specific (001)
-- All gated by ataxia.prioritySwaps toggles (aconfig prios)
-- ============================================================================

-- True in the Serpent's monkshood state: asthma and weariness up. Puts impatience back if it reads 1.
-- Trigger 719 calls this too. A raise and the weariness can arrive in one packet, and the weariness
-- pass then reads the value from before the raise.
function Algedonic.AstImpPutBack()
  local ps = ataxia.prioritySwaps
  if not (ps and ps.astImp and ps.astImp.active) then return false end
  local tc = ataxia_facingClass()
  if tc ~= "Serpent" or not (affed("asthma") and affed("weariness")) then return false end
  if ataxia_getPrio("impatience") == 1 then ataxia_restorePrio("impatience") end
  return true
end

-- THE PARIAH DEFENCE (2026-12-18). The maintainer's answer to board question ach-17 ("Should our curing get a
-- Pariah-specific priority set?"), 2026-12-17: "Yes but most pariah go straight for accelerate kill instead". So the
-- set is weighted toward the ACCELERATE kill: voyria inside LATENCY, BLOOD ACCELERATE every moment, incurable from the
-- second ACCELERATE (.claude/classes/pariah.md, "Our defence against a Pariah"). Each part DELAYS; none stops the kill.
-- `aconfig prios` toggles the whole set (pariahDefence).
--   1. voyria: SIP IMMUNITY first (voyria to 1; immunity is sipped, so it competes with no herb and not with paralysis).
--      LATENCY blocks immunity for 13 s (AB 2891): Algedonic.pariahVoyriaWindow adds the tree and a shield for the
--      window between his SERPENT and his second ACCELERATE.
--   2. Deny LATENCY: it needs three plagues (AB 2891). With two held, every held plague goes to PARIAH_PRIO, so the
--      third finds the first two cured. AntiPariah's prioaff slot at three stays the last resort.
--   3. SCOURGE (secondary): haemophilia and thinned blood to PARIAH_PRIO while held: SCOURGE needs both with pyramides
--      (AB 2894); a victim who eats ginseng first is SCOURGE's slowest in the simulator (MODEL).
-- PARIAH_PRIO is 4: BEHIND paralysis (3), which must stay off so the tree works (the maintainer, 2026-12-17).
Algedonic.PARIAH_PRIO = 4
Algedonic.PARIAH_VOYRIA_PRIO = 1
Algedonic.PARIAH_PLAGUES = { "pyramides", "flushings", "rebbies", "sandfever", "mycalium" }
Algedonic.PARIAH_BLOOD = { "haemophilia", "scytherus" }
-- The names WE raised, in ataxiaTemp.pariahRaised: RestoreSwaps puts back only these. A cure of one of the six names
-- against any other class must not overwrite the player's own value in the normal set (review MEDIUM, 2026-12-17).
local function raiseTo(x, n)
  if not (ataxia_getPrio and ataxia_setAffPrio) then return end
  local cur = tonumber(ataxia_getPrio(x))
  if affed(x) and cur and cur > n then
    ataxiaTemp = ataxiaTemp or {}
    ataxiaTemp.pariahRaised = ataxiaTemp.pariahRaised or {}
    ataxiaTemp.pariahRaised[x] = true
    ataxia_setAffPrio(x, n)
  end
end
function Algedonic.pariahPlaguesHeld()
  local n = 0
  for _, p in ipairs(Algedonic.PARIAH_PLAGUES) do if affed(p) then n = n + 1 end end
  return n
end
function Algedonic.pariahDefenceSwap()
  local ps = ataxia.prioritySwaps
  if not (ps and ps.pariahDefence and ps.pariahDefence.active) then return end
  if ataxia_facingClass() ~= "Pariah" then return end
  raiseTo("voyria", Algedonic.PARIAH_VOYRIA_PRIO)
  if Algedonic.pariahPlaguesHeld() >= 2 then
    for _, p in ipairs(Algedonic.PARIAH_PLAGUES) do raiseTo(p, Algedonic.PARIAH_PRIO) end
  end
  for _, x in ipairs(Algedonic.PARIAH_BLOOD) do raiseTo(x, Algedonic.PARIAH_PRIO) end
end
-- The names the set raises, for RestoreSwaps.
Algedonic.PARIAH_RAISED = { voyria = true, haemophilia = true, scytherus = true, pyramides = true, flushings = true,
                            rebbies = true, sandfever = true, mycalium = true }

-- The Pariah state ends without a cure line too: our death (trigger 407), a new target with no Pariah on us, and a full affliction list (a cure line lost
-- in a blackout). `held` = the names the game still lists (nil: none held, so every raised name goes back). Only names
-- WE raised are put back, and the tree flag goes with a voyria that is no longer held.
function Algedonic.pariahRelease(held)
  ataxiaTemp = ataxiaTemp or {}
  local raised = ataxiaTemp.pariahRaised
  if raised and ataxia_getPrio and ataxia_defaultPrioAff and ataxia_restorePrio then
    for name in pairs(raised) do
      if not (held and held[name]) then
        raised[name] = nil
        if ataxia_getPrio(name) ~= ataxia_defaultPrioAff(name) then ataxia_restorePrio(name) end
      end
    end
  end
  if not (held and held.voyria) then ataxiaTemp.pariahTreeDone = nil end
end

local function heldFromGmcpList()
  local held = {}
  local list = gmcp and gmcp.Char and gmcp.Char.Afflictions and gmcp.Char.Afflictions.List
  for _, affl in pairs(type(list) == "table" and list or {}) do
    if type(affl) == "table" and type(affl.name) == "string" then held[affl.name:lower()] = true end
  end
  return held
end
ataxiaTemp = ataxiaTemp or {}
for _, h in ipairs({ "pariahTargetHandler", "pariahListHandler" }) do
  if ataxiaTemp[h] then pcall(killAnonymousEventHandler, ataxiaTemp[h]) end
end
-- A new target ends it only when no Pariah is still on us (a group fight changes target often). Our death: trigger 407.
ataxiaTemp.pariahTargetHandler = registerAnonymousEventHandler("changed target", function()
  if not (ataxia_facingClass and ataxia_facingClass() == "Pariah") then Algedonic.pariahRelease(nil) end
end)
ataxiaTemp.pariahListHandler = registerAnonymousEventHandler("gmcp.Char.Afflictions.List", function()
  Algedonic.pariahRelease(heldFromGmcpList())
end)

function Algedonic.ApplySwaps(aff)
  if not ataxia.prioritySwaps then ataxia_resetSwaps() end
  local ps = ataxia.prioritySwaps
  -- A one-shot migration of an old save (the same row as ataxia_checkMissingSwaps, swaps/002).
  if ps.pariahDefence == nil then
    ps.pariahDefence = {active = true, desc = "Against a Pariah: immunity first, plagues before three stand, haemophilia early."}
  end
  local tc = ataxia_facingClass()

  Algedonic.pariahDefenceSwap()

  -- scyPara: boost scytherus if paralyzed
  if ps.scyPara and ps.scyPara.active then
    if affed("scytherus") and affed("paralysis") and ataxia_getPrio("scytherus") ~= 2 then
      ataxia_setAffPrio("scytherus", 2)
    end
  end

  -- conDis: boost confusion if disrupted+impatient
  if ps.conDis and ps.conDis.active then
    if affed("confusion") and affed("disrupted") and affed("impatience")
       and not affed("whisperingmadness") and ataxia_getPrio("confusion") ~= 2 then
      ataxia_setAffPrio("confusion", 2)
    end
  end

  -- astImp: impatience prio vs Alchemist/Serpent when para+asthma
  -- Not against a Serpent with asthma and weariness both up. The user confirmed this reading of
  -- "astimp can be implemented" on 2026-11-09 (kb/CONFLICTS.md, Resolved, was #74). Those two let a
  -- monkshood impulse land. With impatience at 1 its herb goes first, asthma stays, and the next
  -- impulse can give impatience again. astWear below raises asthma. AstImpPutBack undoes a raise
  -- made before the weariness. Asthma at 1 would rank asthma above paralysis, so we do not use it.
  if ps.astImp and ps.astImp.active and tc then
    if not Algedonic.AstImpPutBack() and affed("paralysis") and affed("asthma")
       and (tc == "Alchemist" or tc == "Serpent")
       and ataxia_getPrio("impatience") ~= 1 then
      ataxia_setAffPrio("impatience", 1)
    end
  end

  -- WATER: boost nausea vs Blademaster
  -- WATER, paraAst, astWear and fratLock had no `ataxia_getPrio(x) ~= N` test, unlike the swaps
  -- around them: ApplySwaps runs on every affliction gain, so each gain re-sent a write the server
  -- already held (once a second per affliction, prioWaitfor), spending one of the four writes a
  -- second the throttle allows (002_Prio_Management) and queueing restores behind it. Trigger 719
  -- keeps ataxia.curingprio in step with the server's confirmation line.
  if ps.WATER and ps.WATER.active and tc then
    if affed("nausea") and (affed("asthma") or affed("weariness"))
       and tc == "Blademaster" and ataxia_getPrio("nausea") ~= 1 then
      ataxia_setAffPrio("nausea", 1)
    end
  end

  -- brSlick: boost slickness when kelp stacked
  if ps.brSlick and ps.brSlick.active then
    if (affed("sensitivity") or affed("clumsiness") or affed("weariness"))
       and affed("asthma") and affed("slickness") and not affed("anorexia")
       and ataxia_getPrio("slickness") ~= 1 then
      ataxia_setAffPrio("slickness", 1)
    end
  end

  -- hypoImp: prio hypochondria over impatience. Every 3.1 s hypochondria gives the first of nausea, lethargy and
  -- impatience that we do not have (38 of 38 steps in our logs; .claude/classes/serpent.md, "Hypochondria's delayed
  -- impatience"), so with one of the first two up the impatience is one step nearer. Addiction is not in that chain
  -- (it was in this test until v4.7.562).
  if ps.hypoImp and ps.hypoImp.active then
    if (affed("lethargy") or affed("nausea"))
       and affed("hypochondria") and ataxia_getPrio("hypochondria") ~= 1 then
      ataxia_setAffPrio("impatience", 4)
      ataxia_setAffPrio("hypochondria", 1)
    end
  end

  -- ravaged: swap sipping priority on mindravaged
  if ps.ravaged and ps.ravaged.active and aff == "mindravaged" then
    Algedonic.sipMana("mindravaged", true)
  end

  -- paraAst: prio paralysis when asthma blocks smoking
  if ps.paraAst and ps.paraAst.active then
    if affed("asthma") and affed("paralysis") and affed("slickness")
       and ataxia_getPrio("paralysis") ~= 1 then
      ataxia_setAffPrio("paralysis", 1)
    end
  end

  -- astWear: boost asthma vs Serpent when weariness present
  if ps.astWear and ps.astWear.active and tc then
    if affed("asthma") and affed("weariness") and tc == "Serpent"
       and ataxia_getPrio("asthma") ~= 3 then
      ataxia_setAffPrio("asthma", 3)
    end
  end

  -- fratLock: boost fratricide when approaching softlock
  if ps.fratLock and ps.fratLock.active then
    if affed("fratricide") and affed("asthma") and affed("slickness")
       and ataxia_getPrio("fratricide") ~= 4 then
      ataxia_setAffPrio("fratricide", 4)
    end
  end

  -- psionBleed: boost haemophilia when bleed >= 125
  if ps.psionBleed and ps.psionBleed.active then
    if affed("haemophilia") and ataxia.vitals.bleed >= 125
       and ataxia_getPrio("haemophilia") > 2 then
      ataxia_setAffPrio("haemophilia", 2)
    end
  end

  -- magi: handle burns/frozen/dehydrated
  if ps.magi and ps.magi.active then
    if (aff == "dehydrated" or (aff == "burning" and affed("dehydrated")))
       and ataxia_getPrio("dehydrated") > 1 then
      -- The whole family, not just the base. A bare write sets the BASE, which the static
      -- burning4/burning5 overrides beat -- so raising only the base leaves the two most
      -- dangerous levels LESS urgent than the three below them.
      ataxia_setAffPrio("burning", 1)
      ataxia_setAffPrio("burning4", 1)
      ataxia_setAffPrio("burning5", 1)
    elseif aff == "hypothermia" then
      ataxia_sendPrioSwap("curing priority shivering 20;curing priority frozen 20", false)
    end
    if affed("frozen") or (affed("shivering") and ataxia_getPrio("frozen") ~= 2) then
      ataxia_sendPrioSwap("curing priority frozen 2;curing priority shivering 2;curing priority defence insulation 2", false)
    end
  end

  -- Disloyalty while our class fights with loyals (loyalFirst): behind aeon and slickness, the two that share its pipe
  -- balance, and in front of hellsight and manaleech. Its table value is 15 (always runs).
  if affed("disloyalty") and loyalSeat() and ataxia_getPrio("disloyalty") ~= 4 then
    ataxia_setAffPrio("disloyalty", 4)
  end

  -- scaldTimeflux: deprioritize scalded during timeflux (always runs)
  if aff == "timeflux" then
    if ataxia_getPrio("scalded") < 26 and affed("timeflux") then
      ataxia_sendPrioSwap("curing priority scalded 26")
    end
  end
end

-- ============================================================================
-- RESTORE SWAPS — undo persistent prio changes when triggering aff is cured
-- ============================================================================

function Algedonic.RestoreSwaps(aff)
  -- Ahead of the prioritySwaps guard: AntiPaladin is a CLASS handler, not a toggleable
  -- swap, so its escalation must be undone whether or not the swap table exists.
  if Algedonic.RestorePaladin then Algedonic.RestorePaladin() end
  if not ataxia.prioritySwaps then return end
  local ps = ataxia.prioritySwaps

  -- scyPara restore
  if ps.scyPara and ps.scyPara.active and aff == "scytherus" then
    if ataxia_getPrio("scytherus") ~= ataxia_defaultPrioAff("scytherus") then
      ataxia_restorePrio("scytherus")
    end
  end

  -- conDis restore
  if ps.conDis and ps.conDis.active and aff == "confusion" then
    if ataxia_getPrio("confusion") ~= ataxia_defaultPrioAff("confusion") then
      ataxia_restorePrio("confusion")
    end
  end

  -- astImp restore
  if ps.astImp and ps.astImp.active then
    if not (affed("paralysis") and affed("asthma")) then
      if ataxia_defaultPrioAff("impatience") ~= ataxia_getPrio("impatience") then
        ataxia_restorePrio("impatience")
      end
    end
  end

  -- brSlick restore
  if ps.brSlick and ps.brSlick.active then
    if not affed("asthma") and not (affed("sensitivity") or affed("clumsiness") or affed("weariness")) then
      if ataxia_defaultPrioAff("slickness") ~= ataxia_getPrio("slickness") then
        ataxia_restorePrio("slickness")
      end
    end
  end

  -- hypoImp restore
  if ps.hypoImp and ps.hypoImp.active and aff == "hypochondria" then
    ataxia_restorePrio("hypochondria")
    ataxia_restorePrio("impatience")
  end

  -- ravaged restore
  if aff == "mindravaged" then Algedonic.sipMana("mindravaged", false) end

  -- paraAst restore
  if ps.paraAst and ps.paraAst.active and (aff == "paralysis" or aff == "asthma") then
    if ataxia_getPrio("paralysis") ~= ataxia_defaultPrioAff("paralysis") then
      ataxia_restorePrio("paralysis")
    end
  end

  -- astWear restore
  if ps.astWear and ps.astWear.active and (aff == "asthma" or aff == "weariness") then
    if ataxia_getPrio("asthma") ~= ataxia_defaultPrioAff("asthma") then
      ataxia_restorePrio("asthma")
    end
  end

  -- fratLock restore
  if ps.fratLock and ps.fratLock.active
     and (aff == "fratricide" or aff == "asthma" or aff == "slickness") then
    if ataxia_getPrio("fratricide") ~= ataxia_defaultPrioAff("fratricide") then
      ataxia_restorePrio("fratricide")
    end
  end

  -- pariahDefence restore: the raised name is cured (whatever we face now). Not gated on the setting: one switched off
  -- while a name stood raised must still put it back (review MEDIUM, 2026-12-18). Idempotent: nothing is sent when the
  -- name already holds the set's own value.
  if aff == "voyria" and ataxiaTemp then ataxiaTemp.pariahTreeDone = nil end  -- a new voyria may have its own tree
  local raised = ataxiaTemp and ataxiaTemp.pariahRaised
  if Algedonic.PARIAH_RAISED[aff] and raised and raised[aff] then
    raised[aff] = nil
    if ataxia_getPrio and ataxia_defaultPrioAff and ataxia_restorePrio
       and ataxia_getPrio(aff) ~= ataxia_defaultPrioAff(aff) then
      ataxia_restorePrio(aff)
    end
  end

  -- psionBleed restore
  if ps.psionBleed and ps.psionBleed.active and aff == "haemophilia" then
    if ataxia_getPrio("haemophilia") ~= ataxia_defaultPrioAff("haemophilia") then
      ataxia_restorePrio("haemophilia")
    end
  end

  -- magi restore
  if ps.magi and ps.magi.active then
    if aff == "hypothermia" then
      if affed("frozen") or affed("shivering") then
        ataxia_sendPrioSwap("curing priority frozen 2;curing priority shivering 2;curing priority defence insulation 2", false)
      else
        if ataxia_getPrio("frozen") ~= ataxia_defaultPrioAff("frozen") then ataxia_restorePrio("frozen") end
        if ataxia_getPrio("shivering") ~= ataxia_defaultPrioAff("shivering") then
          ataxia_restorePrio("shivering")
          ataxia_sendCuringPriority("curing priority defence insulation 20", false)
        end
      end
    elseif aff == "dehydrated" then
      -- Restores the same three names ApplySwaps raises. The old line also forced
      -- `ataxia.afflictions.burning = 1` -- a client-state lie that was harmless only while
      -- the decoder never produced a real burn level, and would now clobber the reading
      -- checkDamnationThreat depends on.
      for _, b in ipairs({"burning", "burning4", "burning5"}) do
        if ataxia_getPrio(b) ~= ataxia_defaultPrioAff(b) then ataxia_restorePrio(b) end
      end
    end
  end

  -- Disloyalty back (always runs)
  if aff == "disloyalty" and ataxia_getPrio("disloyalty") ~= ataxia_defaultPrioAff("disloyalty") then
    ataxia_restorePrio("disloyalty")
  end

  -- scaldTimeflux restore (always runs)
  if aff == "timeflux" then
    if ataxia_getPrio("scalded") ~= ataxia_defaultPrioAff("scalded") then
      ataxia_restorePrio("scalded")
    end
  end
end

-- ============================================================================
-- CLASS-SPECIFIC ANTI-PRIORITY FUNCTIONS
-- ============================================================================

function Algedonic.AntiAirlord()
  local close = (ataxia.afflictions.pressure or 0) >= 3
  if not close or not Algedonic.lockGrows() then Algedonic.prioWhile("pressure", close) end
end
function Algedonic.AntiAlchemist()
  local sanguine, phlegmatic = ataxia.afflictions.temperedsanguine or 0, ataxia.afflictions.temperedphlegmatic or 0
  -- Two warnings, each once in 8 s. Until v4.7.562 the first one was the first branch of the chain below: at five
  -- sanguine tempers it printed on each event, and no defence against the lock came after it. No count ever reached it.
  if sanguine >= 5 then Algedonic.killBox("aurify", "SANGUINE " .. sanguine .. ": LEAVE BEFORE YOU BLEED INTO AURIFY", nil, 8) end
  if phlegmatic >= 6 then Algedonic.killBox("phlegmatic", "PHLEGMATIC " .. phlegmatic .. ": ANOREXIA AND SLICKNESS COME", nil, 8) end
  if Algedonic.lockGrows() then return end
  if phlegmatic >= 6 and ataxia.afflictions.impatience then
    Algedonic.prioWhile("impatience", true)
  elseif phlegmatic >= 6 and not ataxia.afflictions.impatience and ataxia.afflictions.asthma then
    -- With a second kelp affliction held, the aurum takes one of them at random (kb/CONFLICTS.md #107), so the order buys
    -- asthma only by a draw, while magnesium always takes the paralysis. Then the order gives way to paralysis and goes out
    -- at its cure (this handler runs again on each loss). The death of 2026-12-17 19:51 (the Arcturus fight page,
    -- kb/combat/fights/): the eat over paralysis took the weariness, and the inundate shut the eating 0.09 s later.
    Algedonic.prioWhile("asthma", true, Algedonic.stackOf("kelp") >= 2)
  elseif not ataxia.afflictions.paralysis and Algedonic.stackOf("goldenseal") == 1 and ataxia.afflictions.impatience then
    ataxia_prioAff("impatience", true)
  elseif not ataxia.afflictions.paralysis and Algedonic.stackOf("goldenseal") >= 2 and ataxia.afflictions.impatience
      and ataxia.afflictions.asthma then
    ataxia_prioAff("asthma", true)
  elseif not ataxia.afflictions.paralysis and ataxia.afflictions.slickness and ataxia.afflictions.asthma then
    ataxia_prioAff("asthma", true)
  else
    Algedonic.alchemistTempers()
  end
end

-- ANTIMONY BEFORE THE INUNDATE (2026-12-18). Every route of his needs tempers: INUNDATE phlegmatic gives lethargy at 2,
-- anorexia at 4, slickness at 6 and weariness at 8 at once (ABADMIN 40), and REAVE needs a tempered humour, faster with each
-- one (ABADMIN 43). In the `alchemist` set the four tempers sit in tier 3, below asthma, slickness and impatience
-- (kb/raw/logs/ours/2026-12-17_194826_Arcturus.log:1194-1199): 12 antimony eats in the Arcturus fight, all in lulls, and
-- phlegmatic held 8 for 8.9 s before the inundate that locked us. One antimony or ginger eat takes 1 to 3 tempers from the
-- highest humour (OURS, 12 eats). So when none of the orders above stands, the slot goes to the most tempered humour, and
-- it YIELDS to paralysis (whatcures names the tempers under ginger, so the door's paralysis rule applies).
-- The simulation (an Arcturus-like Alchemist against the alchemist set, 600 fights a cell, MODEL, UNCHECKED;
-- .claude/projects/curing/README.md, "Antimony against an Alchemist"): his phlegmatic route killed 25% with the shipped
-- order and 6% with this one, a choleric-first route 69% and 65%, an inundate at 6 0% and 0%. The fight page's first idea
-- (antimony at phlegmatic 6+ over asthma) made it worse: 74%, and 45% against the inundate at 6. Not a set write: the set
-- keeps its own values, and the order ends with the tempers (the cure), another class (Algedonic.Prioritize), or an order
-- above it. `prioaff tempered...` is not yet seen answered by the game (docs/live-checks.md).
local ALCHEMIST_OWN = { impatience = true, asthma = true, tempered = true } -- AntiAlchemist's own orders (Algedonic.slotFreeFor)
local HUMOURS = { "phlegmatic", "sanguine", "choleric", "melancholic" } -- a tie goes to phlegmatic, as the eat does (OURS 2 of 2)
function Algedonic.alchemistTempers()
  local a = ataxia.afflictions
  local best, n = nil, 0
  for _, h in ipairs(HUMOURS) do
    local v = tonumber(a["tempered" .. h]) or 0
    if v > n then best, n = "tempered" .. h, v end
  end
  local slot = ataxia_prioSlot()
  if not best then
    -- No temper left: the next one is a new order, with its line. Not while the slot still names a temper: an eat is
    -- Remove(old level) and then Add(new level), and between the two every stack reads 0 (review of 51f566571, M1).
    if not (slot and slot:find("^tempered")) then ataxiaTemp.alchemistTemperOrder = nil end
    return false
  end
  -- Any tempered humour in the slot will do: the eat takes the highest one whichever is named. The marker is set here too,
  -- so the release in Prioritize finds our order whatever the marker said before (review of 51f566571, M1).
  if slot and slot:find("^tempered") and (tonumber(a[slot]) or 0) > 0 then
    ataxiaTemp.prioSlot.yields = true
    if ataxiaTemp.prioSlot.ours then ataxiaTemp.alchemistTemperOrder = true end
    return false
  end
  if not Algedonic.slotFreeFor(ALCHEMIST_OWN) then return false end
  local sent = Algedonic.prioWhile(best, true, true)
  if ataxia_prioSlot() == best and not ataxiaTemp.alchemistTemperOrder then
    ataxiaTemp.alchemistTemperOrder = true
    Algedonic.Echo("<red>ALCHEMIST: ANTIMONY FIRST<white> - his INUNDATE and REAVE need our tempers (" .. best:sub(9) .. " "
      .. n .. "). It waits behind paralysis and his other orders.")
  end
  return sent
end

-- WITH TWO LOCK AFFLICTIONS UP THE PROMPT HEARTBEAT OWNS THE SLOT (lockGrows). The handlers of Apostate, Depthswalker,
-- Pariah, Sentinel and Shaman did not ask until v4.7.563: they took the slot on each event, and the heartbeat took it back
-- on the next prompt. They still do all that is not a `curing prioaff`.
local function slotFor(aff, yields)
  if Algedonic.lockGrows() then return false end
  return ataxia_prioAff(aff, yields)
end

function Algedonic.AntiApostate()
  
  --Fitness Classes
  local myclass = ataxiaTemp.class
      if ataxia.afflictions.impatience and ataxia.afflictions.paralysis and ataxia.afflictions.anorexia and ataxia.afflictions.slickness and not ataxia.afflictions.asthma then
        slotFor("impatience")
        send("curseward")
      elseif Algedonic.stackOf("kelp") >= 3 and ataxia.afflictions.asthma and not ataxia.afflictions.paralysis then
        Algedonic.Echo("Digging for <green>asthma<white>! Be ready to hit <orange>FITNESS!")
        slotFor("asthma", true)
      elseif ataxia.afflictions.asthma and ataxia.afflictions.manaleech then
        slotFor("asthma")  
        
      end
    

end
function Algedonic.AntiBard()
      if Algedonic.diminishedFirst() then
        ataxia_prioAff("diminished", true)
        return
      end
      -- IMPATIENCE FIRST (2026-12-18). A Bard gives impatience ONLY by its Sunset's head tonal (TONAL 3167, SUNSET 3161;
      -- .claude/classes/bard.md): the one truelock piece it cannot give again by its position or its refrain, so the one
      -- a Bard must prep about nine actions for. Every other piece (paralysis, slickness, asthma, anorexia) it refills
      -- each move. So the goldenseal goes before the bloodroot, and it does NOT yield to paralysis (the Bard's paean
      -- gives paralysis almost every move: a yield would never cure the impatience). The model: a Bard's kill share
      -- against a victim who cures impatience first fell from 74% to 35% (fork salisa, x0.905, 200 seeds, every victim
      -- row; tools/sim/bard/bard_sim.py --vprio impatience=1; MODEL, UNCHECKED). With two lock afflictions up the
      -- heartbeat owns the slot and asks Algedonic.bardFirst (below), which makes the same choice.
      if Algedonic.bardImpatience() then
        ataxiaTemp.bardImpatienceOrder = true -- taken back by Algedonic.Prioritize when we no longer face a Bard
        Algedonic.prioWhile("impatience", true, false)
        return
      end
      -- (x or 0) for the same reason as AntiAlchemist: an absent crescendo threw here.
      -- Two lock afflictions go first: FINALE at five crescendos is a hindrance, not a kill (record 3189).
      local close = (ataxia.afflictions.crescendo or 0) >= 4
      if not close or not Algedonic.lockGrows() then Algedonic.prioWhile("crescendo", close) end
end

-- DIMINISHED FIRST, when it alone holds back our class cure and a lock grows on a kelp stack: one bellwort then frees
-- FITNESS, SHRUGGING or BLOODBOIL, and to dig for the asthma costs two or more herbs. Not on a seat that has no class
-- cure, or whose cure is used or blocked by something else. With anorexia up we cannot eat it, and with a kelp stack of
-- one the kelp is the same price.
function Algedonic.diminishedFirst()
  local a = ataxia.afflictions
  if a.diminished and not a.anorexia and not a.paralysis and Algedonic.stackOf("kelp") >= 2 and ataxia_canActive(true)
     and (ataxia_needLockBreak() or ataxia_needPreLockCure()) then
    return "diminished"
  end
end

-- What the handler of this class wants to cure first when two of the three lock afflictions are up, or nil. The prompt
-- heartbeat (ataxia_preLockEscalate) asks, so that its own choice, asthma, does not take the slot back.
-- Impatience against a Bard (AntiBard, above): held, we can eat (anorexia stops the goldenseal), and no lock grows (with
-- two lock afflictions up the prompt heartbeat owns the slot and asks Algedonic.bardFirst instead). Not in the tower: no
-- denizen gives a Bard's Sunset.
function Algedonic.bardImpatience()
  local a = ataxia.afflictions
  if not a.impatience or a.anorexia or Algedonic.aeonUp() then return false end
  if ataxiaBasher and ataxiaBasher.inMnemosyne == true then return false end
  return Algedonic.lockGrows() == false
end

-- The pre-lock heartbeat's question for a Bard: diminished when it alone holds back our class cure, else impatience
-- (its second value true: the choice stands over paralysis, as in AntiBard).
function Algedonic.bardFirst()
  local d = Algedonic.diminishedFirst()
  if d then return d end
  local a = ataxia.afflictions
  if a.impatience and not a.anorexia and not Algedonic.aeonUp() and not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then
    ataxiaTemp.bardImpatienceOrder = true
    return "impatience", true
  end
end

Algedonic._preLock = { Bard = "bardFirst", Magi = "slicknessFirst", Druid = "druidFirst", Occultist = "occultistFirst",
  Unnamable = "catastropheFirst", Monk = "throatFirst", Shikudo = "throatFirst", Psion = "unweavingFirst", Sentinel = "sentinelFirst" }
function Algedonic.preLockPick()
  local f = Algedonic._preLock[ataxia_facingClass() or ""]
  if not f then return nil end
  return Algedonic[f]() -- the second value, when there is one: this choice does not give way to paralysis
end


function Algedonic.Blademaster()
  ataxia_tryVultureTalon()
end

-- EMBRACE (v4.7.560). The kill needs "both arms and both legs at least damaged to the point of needing the
-- restoration salve" (record 2162), and since 2026-10-23 it works in any room (classlead #324). So one healthy limb
-- stops it. Restoration heals one limb in 4 s: from two such limbs on, a limb goes before every other salve. A leg
-- comes first, because a leg is also the way out (tumble, stand). At three a box names the last limb.
-- `broken` is level 1 (mending heals it) and does not count.
Algedonic.DRUID_LIMBS = { "leftleg", "rightleg", "leftarm", "rightarm" }
local function druidLimbs()
  local a, hurt, last = ataxia.afflictions, {}, nil
  for _, limb in ipairs(Algedonic.DRUID_LIMBS) do
    local aff = (a["mangled" .. limb] and "mangled" .. limb) or (a["damaged" .. limb] and "damaged" .. limb)
    if aff then hurt[#hurt + 1] = aff else last = limb end
  end
  -- Keep the limb that holds the slot: to change it each time would restart the choice, not the salve.
  local slot = ataxia_prioSlot()
  return hurt, last, slot and table.contains(hurt, slot) and slot or hurt[1]
end

-- At three limbs one hit is left to EMBRACE, so the limb goes before two lock afflictions also (the heartbeat asks this).
-- The fire comes next when our health is near the line of INCINERATE (003_Kill_Alarms). While we are slick no salve works,
-- and the cure of aeon goes before every salve.
function Algedonic.druidFirst()
  if ataxia.afflictions.slickness or Algedonic.aeonUp() then return end
  local hurt, _, limb = druidLimbs()
  if #hurt >= 3 then return limb end
  if Algedonic.fireClose and Algedonic.fireClose() then return "burning" end
end

function Algedonic.AntiDruid()
  local a = ataxia.afflictions
  local hurt, last, limb = druidLimbs()
  if Algedonic.druidFirst() == "burning" then
    if ataxia_prioSlot() ~= "burning" then ataxia_prioAff("burning") end
    return
  end
  if #hurt < 2 then return end
  -- Slick: slickness goes first. With asthma up too, or with anorexia and one more, the pre-lock rule owns the slot.
  local slot = ataxia_prioSlot()
  if a.slickness then
    if not a.asthma and not a.paralysis and not heartbeatHolds() and slot ~= "slickness" then ataxia_prioAff("slickness", true) end
  elseif not Algedonic.aeonUp() and slot ~= limb and (#hurt >= 3 or not heartbeatHolds()) then
    ataxia_prioAff(limb)
  end
  if #hurt < 3 then return end
  ataxiaTemp = ataxiaTemp or {}
  local key = #hurt .. (last or "")
  local box = ataxiaTemp.druidBox
  if box and box.key == key and getEpoch() - box.at < 4 then return end
  ataxiaTemp.druidBox = { key = key, at = getEpoch() }
  if last then
    ataxia_boxEcho("EMBRACE: ONLY YOUR " .. last:gsub("^(%a+)(%a%a%a)$", "%1 %2"):upper() .. " IS LEFT - LEAVE", "white:a_darkred")
  else
    ataxia_boxEcho("EMBRACE NOW: ALL FOUR LIMBS - LEAVE", "white:red")
  end
end
-- THE SHIELD UNDER TIMELOOP (2026-12-19). Timeloop doubles each Shadowmancy instill (kb/afflictions/database.md, Timeloop),
-- so the shield goes up while it lasts. Until v4.7.756 this sent `cq all;shield` on every call: Prioritize runs on each gain
-- and loss, so one timeloop sent it 3 times in 0.13 s, each `cq all` cleared our queue, and the bare `shield` is no command
-- (kb/raw/logs/ours/2026-12-18_135810_Dunn.log, rows 1675-1710: "[System]: All queued commands cleared.", no shield line).
-- Now: `touch shield` at most once per TIMELOOP_SHIELD_EVERY, with no `cq all` (the SLC reaction's rule,
-- self_limb_tracking/004: a defence must not wipe the offence's queue; off balance the game queues the raw touch). Prone it
-- goes through the basher's shield helper (a `freestand` entry and a stand), as in 004. Returns what it did, or why not.
local TIMELOOP_SHIELD_EVERY = 4
function Algedonic.timeloopShield()
  local a, d = ataxia.afflictions or {}, ataxia.defences or {}
  if d.shield then return "the shield is up" end
  ataxiaTemp = ataxiaTemp or {}
  local now = getEpoch()
  local at = ataxiaTemp.timeloopShieldAt
  if at and now - at < TIMELOOP_SHIELD_EVERY then return "tried " .. string.format("%.1f", now - at) .. " s ago" end
  -- The game refuses a touch while we cannot act; a due lock-breaker or a leave goes first (004, 003_Kill_Alarms).
  -- Each refusal returns BEFORE the stamp, so the touch goes the moment it is cured. The shield tattoo is
  -- "Useable paralysed: No" and "Useable entangled: No" (kb/raw/abadmin/tattoos_shield_1476.txt), as in 003_Kill_Alarms.
  for _, aff in ipairs({ "stun", "sleeping", "aeon", "retardation", "paralysis" }) do
    if a[aff] then return aff end
  end
  for _, bind in ipairs(Algedonic.TREE_BINDS or { "entangled", "webbed", "impaled", "transfixation" }) do
    if a[bind] then return bind end
  end
  if ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead() then return "the shield tattoo is inert" end
  if ataxia_shieldWaitsForLockBreak and ataxia_shieldWaitsForLockBreak() then return "a lock-breaker goes first" end
  if ataxia_leaving and ataxia_leaving() then return "leaving" end
  local prone = a.prone
  if type(prone) == "number" then prone = prone > 0 end
  if prone and not ataxiaBasher_queueShield then return "prone, no shield helper" end
  if prone then
    local ok, why = ataxiaBasher_queueShield(false)
    if not ok then return tostring(why) end -- not stamped: once we stand the next call tries
  else
    local _ = (ataxia_sendTattoo or send)("touch shield")
  end
  ataxiaTemp.timeloopShieldAt = now
  return "sent"
end

function Algedonic.AntiDepthswalker()

  if ataxia.afflictions.timeloop then
    slotFor("timeloop")
    Algedonic.timeloopShield()
  elseif ataxia.afflictions.hypochondria and not ataxia.afflictions.paralysis then
    slotFor("hypochondria", true)
  end
end

function Algedonic.AntiInfernal()
    -- All four limbs at least level 1 broken = restore immediately
    local leftArmBroken = ataxia.afflictions.brokenleftarm or ataxia.afflictions.damagedleftarm or ataxia.afflictions.mangledleftarm
    local rightArmBroken = ataxia.afflictions.brokenrightarm or ataxia.afflictions.damagedrightarm or ataxia.afflictions.mangledrightarm
    local leftLegBroken = ataxia.afflictions.brokenleftleg or ataxia.afflictions.damagedleftleg or ataxia.afflictions.mangledleftleg
    local rightLegBroken = ataxia.afflictions.brokenrightleg or ataxia.afflictions.damagedrightleg or ataxia.afflictions.mangledrightleg

    if leftArmBroken and rightArmBroken and leftLegBroken and rightLegBroken then
        Algedonic.Echo("<red>ALL LIMBS BROKEN - RESTORE!<white>")
        send("restore")
        return
    end
end

-- SLICKNESS BEFORE THE KELP STACK (v4.7.560). A Magi player names the mistake that the lock waits for: a victim who
-- "eats kelp instead of bloodroot when deeply kelp-stacked and slick" (classlead #48). One bloodroot opens the salve
-- again, and with two kelp afflictions the asthma needs two herbs. The first branch here sent FOCUS while we were
-- fulminated and slick: "Successful attempts to focus your mind to cure an affliction will cause you to be struck
-- down with paralysis" (AFFLICTION SHOW fulminated), so it gave the Magi the third piece of the focus lock. FOCUS
-- stays in the branch where we are paralysed already.
function Algedonic.slicknessFirst()
  local a = ataxia.afflictions
  if a.slickness and not a.paralysis and not a.anorexia and Algedonic.stackOf("kelp") >= 2 then return "slickness" end
end

function Algedonic.AntiMagi()
  if Algedonic.magiOpener then Algedonic.magiOpener() end
  if Algedonic.slicknessFirst() then
    ataxia_prioAff("slickness", true)
  elseif ataxia.afflictions.fulminated and ataxia.afflictions.paralysis and Algedonic.stackOf("goldenseal") >= 1 then
    send("focus")
  elseif heartbeatHolds() then -- the slot is for anorexia: nothing below can be eaten
  elseif ataxia.afflictions.fulminated and not ataxia.afflictions.paralysis and not ataxia.afflictions.asthma then
    ataxia_prioAff("fulminated", true)
  elseif ataxia.afflictions.asthma and not ataxia.afflictions.paralysis then
    ataxia_prioAff("asthma", true)
  elseif not ataxia.afflictions.asthma and not ataxia.afflictions.paralysis and ataxia.afflictions.healthleech then
    ataxia_prioAff("healthleech", true)
  end
  Algedonic.magiTabsRules(true)
  ataxia_tryVultureTalon()
end

-- ============================================================================
-- TABS'S TWO CURING RULES AGAINST A MAGI (the Magi wave, 2026-12-17)
-- ============================================================================
-- "Tabs, via the maintainer, 2026-12-17" (kb/combat/tabethys-as-magi.md section 7 on branch tabethys; Tabs is evidence,
-- not authority). Her first rule, asthma over fulminated, is AntiMagi above. These are the other two:
--
-- 1. FROZEN OVER BURNING, UNLESS CONFLAGRATED. A conflagration ends only when every ablaze stack is cured
--    (kb/afflictions/class-cures.md, the conflagration row; AFFLICTION SHOW conflagration), and while it stands a
--    reading at 40% or less lets the Magi DESTROY us (record 3257). Frozen is all GLACIATE needs. Both are salves
--    (caloric, mending), so the order on the salve balance is the choice. The Magi swap (ApplySwaps, ps.magi) puts frozen
--    and shivering at 2 and, while dehydrated stands, the burning family at 1. Here, only while we face a Magi:
--      conflagration up             -> burning, burning4, burning5 at MAGI_BURN_FIRST (1): over frozen's 2;
--      frozen or shivering, no conflagration, and the burning family at or over frozen's slot (the dehydrated swap)
--                                   -> the burning family just under frozen (frozen's value + 1).
--    The rule's own writes go through ataxia_sendPrioSwap: the Magi swap may have written the same names in this pass
--    (a write ataxia_setAffPrio would hold back for a second), and ataxia.curingprio holds the game's confirmed value,
--    which is the old one until 719 reads the answer. So a write of the swap in this pass (the gain or loss of dehydrated,
--    a burning gained while dehydrated: ataxiaTemp.gainedAt / lostAt stamped NOW) is followed by ours at once.
-- 2. FOCUS: WITHOUT FULMINATED BY DEFAULT, WITH IT WHILE ANOREXIA OR STUPIDITY STANDS. "Successful attempts to focus ...
--    will cause you to be struck down with paralysis" (AFFLICTION SHOW fulminated). With anorexia no herb goes down and
--    FOCUS is the mind's only cure; stupidity is cured by goldenseal or focus. The server holds the setting ("Focus with
--    fulminated: No" in CURING STATUS, kb/raw/live/2026-12-15_curing-status-scenario-goldcap.txt:23; changes 463 #26).
--    The command is CURING FOCUS WITHFULMINATED / WITHOUTFULMINATED, by Tabs's words and the WITH/WITHOUTGUILT form of
--    2021 (kb/raw/announcements/old_classleads_2021.txt:495): UNVERIFIED, a live check (docs/live-checks.md).
--    ataxia.settings.magiFocusOurs is SAVED on purpose, as sipOurs is: the server keeps the setting over a restart.
--
-- EVERY PATH GIVES IT BACK: a cure (AntiMagi on each loss while we face a Magi; the "aff cured" handler below when we
-- do not), a new target, our death, a full affliction list, and a reload of this file. Only what WE changed goes back
-- (ataxiaTemp.magiBurnOrder, ataxia.settings.magiFocusOurs); a class set gets its own value (ataxia_restorePrio).
Algedonic.MAGI_BURNS = { "burning", "burning4", "burning5" }
Algedonic.MAGI_BURN_FIRST = 1

local function magiSwapOn()
  local ps = ataxia.prioritySwaps
  return (ps and ps.magi and ps.magi.active) and true or false
end

-- Did the Magi swap (ApplySwaps / RestoreSwaps) write the burning family in this pass? A stamp of this pass is a few ms
-- old, never equal to a later getEpoch() (bug pattern "no == on getEpoch()"; review 735, C2).
local MAGI_PASS = 0.5
local function magiSwapTouchedBurns()
  local t, now = ataxiaTemp or {}, getEpoch()
  local g, l = t.gainedAt or {}, t.lostAt or {}
  local function recent(at) return type(at) == "number" and now - at < MAGI_PASS end
  return recent(g.dehydrated) or recent(l.dehydrated) or (recent(g.burning) and affed("dehydrated"))
end

local function burnsTo(n)
  local cmd = {}
  for _, b in ipairs(Algedonic.MAGI_BURNS) do cmd[#cmd + 1] = "curing priority " .. b .. " " .. n end
  return ataxia_sendPrioSwap(table.concat(cmd, ";"), false)
end

-- What rule 1 wants now: "first", "below", or nil. `facing`: we face a Magi.
function Algedonic.magiBurnWant(facing)
  if not (facing and magiSwapOn()) then return nil end
  if affed("conflagration") then return "first" end
  if affed("frozen") or affed("shivering") then return "below" end
  return nil
end

function Algedonic.magiBurnOrder(facing)
  if not (ataxia_getPrio and ataxia_sendPrioSwap and ataxia_restorePrio) then return nil end
  ataxiaTemp = ataxiaTemp or {}
  local want, touched = Algedonic.magiBurnWant(facing), magiSwapTouchedBurns()
  if want == "first" then
    local need = touched
    for _, b in ipairs(Algedonic.MAGI_BURNS) do
      if ataxia_getPrio(b) ~= Algedonic.MAGI_BURN_FIRST then need = true end
    end
    if need then burnsTo(Algedonic.MAGI_BURN_FIRST) end
    ataxiaTemp.magiBurnOrder = { kind = "first", value = Algedonic.MAGI_BURN_FIRST }
    return "first"
  elseif want == "below" then
    local fz = tonumber(ataxia_getPrio("frozen")) or 0
    if fz < 1 then return nil end                       -- no confirmed value for frozen yet: nothing to order against
    local need = touched and affed("dehydrated")
    for _, b in ipairs(Algedonic.MAGI_BURNS) do
      local v = tonumber(ataxia_getPrio(b)) or 0
      if v > 0 and v <= fz then need = true end
    end
    if need then
      burnsTo(fz + 1)
      ataxiaTemp.magiBurnOrder = { kind = "below", value = fz + 1 }
    end
    return "below"
  end
  -- Nothing holds: give back what we wrote. While dehydrated stands the Magi swap's own value (1), else the set's.
  -- By what we SENT (review 735, C4): a release within one round trip of our write finds the old confirmed value, and
  -- ataxia_restorePrio sends nothing when that is already the set's own. So the confirmed mirror takes the value we sent
  -- first; trigger 719 corrects it from the game's answer either way.
  local ours = ataxiaTemp.magiBurnOrder
  if not ours then return nil end
  ataxiaTemp.magiBurnOrder = nil
  if magiSwapOn() and affed("dehydrated") then
    burnsTo(1)
  else
    for _, b in ipairs(Algedonic.MAGI_BURNS) do
      if type(ours) == "table" and ours.value and ataxia.curingprio and ataxia_defaultPrioAff
         and ataxia_getPrio(b) == ataxia_defaultPrioAff(b) then
        ataxia.curingprio[b] = ours.value
      end
      if ataxia_defaultPrioAff and ataxia_getPrio(b) ~= ataxia_defaultPrioAff(b) then ataxia_restorePrio(b) end
    end
  end
  return "released"
end

-- Rule 2. `facing`: we face a Magi.
function Algedonic.magiFocusWant(facing)
  return (facing and magiSwapOn() and (affed("anorexia") or affed("stupidity"))) and true or false
end

function Algedonic.magiFocusOrder(facing)
  local set = ataxia.settings
  if not set then return nil end
  local want = Algedonic.magiFocusWant(facing)
  if want and not set.magiFocusOurs then
    set.magiFocusOurs = true
    send("curing focus withfulminated", false)
    return "with"
  elseif not want and set.magiFocusOurs then
    set.magiFocusOurs = nil
    send("curing focus withoutfulminated", false)
    return "without"
  end
  return nil
end

-- The game's own word (CURING STATUS, "Focus with fulminated: Yes|No", trigger curing/003; the row is SOURCE in
-- kb/raw/live/2026-12-15_curing-status-scenario-goldcap.txt:23). The answer to the setting command itself is not captured,
-- so the status row settles the flag (review 735, C5): "No" while we believe ours = our order did not take (a refused
-- syntax), so the flag goes and the next order is tried again; "Yes" while we want it = ours is confirmed.
function Algedonic.magiFocusStatus(word)
  local set = ataxia.settings
  if not set then return end
  if word == "No" then
    set.magiFocusOurs = nil
  elseif word == "Yes" and Algedonic.magiFocusWant(ataxia_facingClass and ataxia_facingClass() == "Magi") then
    set.magiFocusOurs = true
  end
end

-- Both rules, from the state. AntiMagi calls it with facing = true; the handlers below with whether we face a Magi.
function Algedonic.magiTabsRules(facing)
  if facing == nil then facing = (ataxia_facingClass and ataxia_facingClass() == "Magi") or false end
  return Algedonic.magiBurnOrder(facing), Algedonic.magiFocusOrder(facing)
end

-- The paths that do not pass AntiMagi: a cure while we face another class, a new target, our death, a full list (a
-- cure line lost), and this reload (no handler ran in between). Death and the target change give everything back.
ataxiaTemp = ataxiaTemp or {}
for _, h in ipairs({ "magiRulesCured", "magiRulesTarget", "magiRulesDeath", "magiRulesList" }) do
  if ataxiaTemp[h] then pcall(killAnonymousEventHandler, ataxiaTemp[h]) end
end
ataxiaTemp.magiRulesCured = registerAnonymousEventHandler("aff cured", function()
  if not (ataxia_facingClass and ataxia_facingClass() == "Magi") then Algedonic.magiTabsRules(false) end
end)
ataxiaTemp.magiRulesTarget = registerAnonymousEventHandler("changed target", function() Algedonic.magiTabsRules(false) end)
ataxiaTemp.magiRulesDeath = registerAnonymousEventHandler("player death", function() Algedonic.magiTabsRules(false) end)
ataxiaTemp.magiRulesList = registerAnonymousEventHandler("gmcp.Char.Afflictions.List", function() Algedonic.magiTabsRules() end)
if ataxia and ataxia.afflictions and ataxia.settings then pcall(Algedonic.magiTabsRules) end
  
-- The window between his SERPENT (voyria) and his second ACCELERATE (then incurable: the maintainer, 2026-12-17). It is
-- two of his moments, about 3.5 s at the logged trace gap (Talo, kb/combat/pariah.md). Immunity may be blocked by
-- LATENCY, so the tree (a random cure; paralysis blocks it) and a shield (it blocks his ACCELERATE and his traces until
-- a FISSURE: .claude/classes/pariah.md) go at once. The tree ONCE per voyria (ataxiaTemp.pariahTreeDone, cleared at
-- the voyria's cure in RestoreSwaps), the shield once in killShield's 4 s.
-- Only for a voyria a Pariah gave: a hit of a Pariah on us within PARIAH_HIT_WINDOW s (classDetect's hit, stamped on
-- his attack line). With a Pariah as target and no hit, facingClass() still says "Pariah", and any voyria (a Serpent's
-- dart, a groupmate's) fired the window (review LOW, 2026-12-18). The SERPENT that gives the voyria is itself his hit.
Algedonic.PARIAH_HIT_WINDOW = 10
-- The binds that stop a tree touch, as they stop the shield (killShield, 003; "Useable entangled: No", record 1476).
Algedonic.TREE_BINDS = { "entangled", "webbed", "impaled", "transfixation" }

function Algedonic.pariahHitRecent(secs)
  local st = classDetect and classDetect.state
  local t = getEpoch()
  for _, hit in pairs(st and st.hits or {}) do
    if hit.class == "Pariah" and hit.at and t - hit.at <= (secs or Algedonic.PARIAH_HIT_WINDOW) then return true end
  end
  return false
end

--- The tree for the voyria window: Algedonic.canTree() (no paralysis, an arm, not used), no bind, a tattoo that works
--- (ataxiaBasher_tattoosDead: Rimewrought in the tower). Returns true, or false and the reason.
function Algedonic.pariahCanTree()
  if not Algedonic.canTree() then return false, "the tree cannot go (paralysis, both arms, or used)" end
  local a = ataxia.afflictions
  if a.aeon then return false, "aeon" end
  for _, bind in ipairs(Algedonic.TREE_BINDS) do
    if a[bind] then return false, bind end
  end
  if ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead() then return false, "the tattoos are dead" end
  return true
end

function Algedonic.pariahVoyriaWindow()
  local ps = ataxia.prioritySwaps
  if not (ps and ps.pariahDefence and ps.pariahDefence.active) then return false, "pariahDefence is off" end
  if not Algedonic.pariahHitRecent() then
    return false, "no hit of a Pariah in " .. Algedonic.PARIAH_HIT_WINDOW .. " s: this voyria is not his"
  end
  if Algedonic.killBox then
    Algedonic.killBox("pariahvoyria", "VOYRIA (PARIAH): IMMUNITY, TREE, SHIELD BEFORE HIS 2ND ACCELERATE", "white:red")
  end
  ataxiaTemp = ataxiaTemp or {}
  if not ataxiaTemp.pariahTreeDone and Algedonic.pariahCanTree() then
    ataxiaTemp.pariahTreeDone = true
    local _ = (ataxia_sendTattoo or send)("touch tree")
  end
  if not Algedonic.killShield then return false, "the shield helper (003_Kill_Alarms) is not loaded" end
  return Algedonic.killShield()
end

function Algedonic.AntiPariah()
  -- The maintainer, 2026-12-17: "Yes but most pariah go straight for accelerate kill instead" (board question ach-17).
  -- First the ACCELERATE kill (voyria up: its window), then LATENCY's three plagues, then SCOURGE.
  if ataxia.afflictions.voyria then
    stoplatency = true
    Algedonic.pariahVoyriaWindow()
  elseif ataxia.afflictions.pyramides and ataxia.afflictions.flushings and ataxia.afflictions.rebbies then
    if Algedonic.stackOf("kelp") <= 1 then
      slotFor("rebbies")
    elseif Algedonic.stackOf("ginseng") <= 1 then
      slotFor("flushings")
    else
      slotFor("pyramides")
    end
  elseif ataxia.afflictions.sandfever and ataxia.afflictions.asthma then
    slotFor("sandfever")
  --Stop Scourge Kill - Needs Pramides, Scytherus, Haemophilia and Bleed >= 200
  elseif ataxia.vitals.bleed >= 190 and ataxia.afflictions.haemophilia then
    -- Put this in the combatQueue() function that if this is true then shield
    stopscourge = true
    --Need to shield and cure ginseng
    send("curing queue insert 1 ginseng")
  elseif ataxia.afflictions.pyramides and ataxia.afflictions.haemophilia and ataxia.vitals.bleed > 140 then
      slotFor("haemophilia")
  elseif not ataxia.afflictions.paralysis and not ataxia.afflictions.haemophilia and ataxia.afflictions.scytherus then
    slotFor("scytherus", true)
  end
end

-- DECONSTRUCT (record 2705) kills when two of mind, body and spirit are unravelled three times each. With two of them at
-- two or more, one herb on the higher of the two that a herb cures goes before the lock. Returns that one, or nil.
function Algedonic.unweavingFirst()
  local a = ataxia.afflictions
  if a.anorexia or Algedonic.aeonUp() then return end
  local mind, body, spirit = a.unweavingmind or 0, a.unweavingbody or 0, a.unweavingspirit or 0
  local near = (mind >= 2 and 1 or 0) + (body >= 2 and 1 or 0) + (spirit >= 2 and 1 or 0)
  if near >= 2 then return mind > body and "unweavingmind" or "unweavingbody" end
end

-- FLURRY (record 2704): "The more unwoven their spirit is, the more blows you will be able to slip past their guard", and
-- "blocked by shield/prismatic". The spirit is smoked off one level a smoke, so asthma holds it. OURS, the Veera spars of
-- 2026-12-17 (kb/combat/fights/2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md): she gave paralysis with nearly
-- every weave (we were paralysed 38%, 61% and 59% of the three fights), the asthma rule below gave way to it, and the asthma
-- stood 34 s while the spirit rose one level each 4.0 s; "a devastating flurry of 4 strikes" at level 4 took 5968 health
-- twice (Healthy to Dying) and killed once. So from level 2 with asthma the asthma goes first; from level 3 a box, and a
-- shield while we can raise one (she must CLEAVE it).
--
-- WHY ASTHMA STANDS OVER PARALYSIS HERE, ALSO WITH A SECOND KELP AFFLICTION HELD (the PM's ruling on review 740, B-2/B-5).
-- With two or three kelp afflictions an aurum eat takes asthma only by a draw (kb/CONFLICTS.md #107), and the Alchemist's
-- asthma order (AntiAlchemist) gives way to paralysis for that reason: there a magnesium eat always takes the paralysis
-- before the INUNDATE that ends the eating. Against a Psion the trade is the other way. Her next weave paralyses again about
-- 2.1 s later (OURS, the page above), so a magnesium eat buys about 1 s of action, while every aurum eat is a chance at
-- asthma, and only a smoke after it takes the spirit down: nothing else stops the FLURRY. In a duel only; in a group fight
-- paralysis goes first (prioParalysisWins, the impale guard), and anorexia never reaches here (two lock pieces: lockGrows).
--
-- The shield (review 740, B-1). Any aggressive act or move dispels it (kb/raw/abadmin/tattoos_shield_1476.txt), so the box
-- says DO NOT ATTACK; her CLEAVE through it knocks us prone (kb/raw/abadmin/weaving_cleave_2360.txt), which opens her
-- OVERHAND. So one shield for each spirit level she reaches (a new climb after PSION_SHIELD_RESET s), never from the prone
-- path (killShield's queue helper clears our queue and holds our rounds), and none in a group fight (the Magi mudslide's rule).
Algedonic.PSION_FLURRY_ASTHMA, Algedonic.PSION_FLURRY_BOX = 2, 3
Algedonic.PSION_SHIELD_RESET = 30 -- s, MODEL: a climb this long after the last shield is a new one
local function stackLevel(v) return type(v) == "number" and v or (v and 1 or 0) end

-- The shield of one FLURRY warning: sent, or why not. One for each level; a level change passes 0 (the game takes the old
-- level away first), so the record is kept by time, not cleared at 0.
local function psionFlurryShield(spirit)
  ataxiaTemp = ataxiaTemp or {}
  local last = ataxiaTemp.psionFlurryShield
  if prioGroupFight() then return false, "group fight" end
  if ataxia.afflictions.prone then return false, "prone" end
  if last and spirit <= last.level and getEpoch() - last.at < Algedonic.PSION_SHIELD_RESET then
    return false, "sent at level " .. last.level
  end
  if not Algedonic.killShield then return false, "no shield helper" end
  local sent, why = Algedonic.killShield()
  if sent then ataxiaTemp.psionFlurryShield = { level = spirit, at = getEpoch() } end
  return sent, why
end

-- THE BLOODFIRE LOCK (2026-12-18). EXSANGUINATE gives anorexia "if they're already bleeding significantly" (record 2703) and
-- COMBUSTION sets the blood aflame "if someone is bleeding sufficiently", a bloodfire "cured once all bleeding is clotted away"
-- (record 2724). Haemophilia stops the clot. OURS, the Veera spars of 2026-12-17 (kb/combat/fights/
-- 2026-12-17_leviticus_serpent-vs-psion-veera_three-losses.md): no EXSANGUINATE gave anorexia while the server clotted (four
-- of four in F1), every one did with haemophilia held (bleed ticks of 180 and more before the hit), and the lock that killed
-- in F1 (anorexia, bloodfire, paralysis on impatience) and the end of F2 both came with haemophilia held, 42% of F1 and 65%
-- of F2. In the normal set haemophilia is 11, behind every piece she gives, and her paralysis on each weave took the eats.
-- So against a Psion haemophilia goes first while it is held; the server clots at its clot line at once after the cure
-- ("Your blood regains its ability to clot." then "[Curing]: CLOT 500", F1). It YIELDS to paralysis, and the FLURRY
-- asthma order and the DECONSTRUCT pair go before it. The simulation (a Veera-like Psion against the package's set,
-- .claude/projects/curing/README.md, "A Psion's bloodfire lock"; MODEL, UNCHECKED): her bloodfire route killed 100% of
-- 400 fights with the shipped order and 0% with this one, also when it yields to paralysis; with the shipped order a lower
-- clot line (30) left it at 100%, and a tree kept for the lock at 96%. Ends: the cure (the server's slot ends with it),
-- another class (Algedonic.Prioritize), death, login and reload (ataxia_prioDeferredClear).
local PSION_OWN = { asthma = true, unweavingmind = true, unweavingbody = true, haemophilia = true } -- AntiPsion's own orders
local function psionHaemophilia()
  if not Algedonic.slotFreeFor(PSION_OWN) then return end -- another system's order keeps the slot (review of 51f566571, M2)
  Algedonic.prioWhile("haemophilia", true, true)
  if ataxia_prioSlot() == "haemophilia" and not ataxiaTemp.psionHaemOrder then
    ataxiaTemp.psionHaemOrder = true
    Algedonic.Echo("<red>PSION: HAEMOPHILIA FIRST<white> - her EXSANGUINATE (anorexia) and COMBUSTION (bloodfire) need our "
      .. "bleeding, and haemophilia stops the clot. It waits behind paralysis.")
  end
end

function Algedonic.AntiPsion()
  local a = ataxia.afflictions
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.psionHaemOrder and not a.haemophilia then ataxiaTemp.psionHaemOrder = nil end
  local spirit = stackLevel(a.unweavingspirit)
  if spirit >= Algedonic.PSION_FLURRY_BOX and a.asthma and Algedonic.killBox then -- killBox and killShield: 003_Kill_Alarms
    local sent, why = psionFlurryShield(spirit)
    local up = sent or why == "the shield is up" or why == "sent" or (why or ""):find("^sent at level")
    Algedonic.killBox("psionFlurry", "FLURRY: UNWEAVING SPIRIT " .. spirit .. " AND ASTHMA - CURE ASTHMA, "
      .. (up and "SHIELD, DO NOT ATTACK" or ("NO SHIELD: " .. tostring(why))))
  end
  -- Below level 2 the order that stood over paralysis gives way to it again (review 740, B-4). Not a release: a level change
  -- passes 0 for a moment, and a release there would cost two commands each 4 s.
  if ataxiaTemp.psionAsthmaOrder and spirit < Algedonic.PSION_FLURRY_ASTHMA then
    ataxiaTemp.psionAsthmaOrder = nil
    if ataxia_prioSlot() == "asthma" then ataxiaTemp.prioSlot.yields = true end
  end
  local first = Algedonic.unweavingFirst()
  for _, aff in ipairs({ "unweavingmind", "unweavingbody" }) do
    if aff ~= first and (a[aff] or 0) < 2 then Algedonic.prioWhile(aff, false) end
  end
  if first then
    Algedonic.prioWhile(first, true, true)
  elseif Algedonic.lockGrows() then return
  elseif (a.unweavingmind or 0) >= 2 then
    Algedonic.prioWhile("unweavingmind", true)
  elseif (a.unweavingbody or 0) >= 2 then
    Algedonic.prioWhile("unweavingbody", true)
  elseif spirit >= Algedonic.PSION_FLURRY_ASTHMA and a.asthma then
    -- Over paralysis in a duel, a kelp buffer or not: see WHY ASTHMA STANDS OVER PARALYSIS above.
    Algedonic.prioWhile("asthma", true)
    ataxiaTemp.psionAsthmaOrder = true
  elseif affed("unweavingspirit") and a.asthma and not a.paralysis then
    Algedonic.prioWhile("asthma", true, true)
  elseif a.haemophilia then
    psionHaemophilia()
  end
end

-- The genuine rift lock, as ataxia_promptLocks() defines it: asthma + slickness/bloodfire +
-- BOTH arms out. That is the state in which you cannot outrift, and shielding is the correct
-- panic response. A single damaged arm is not it.
local function sentinelRiftLocked()
  local a = ataxia.afflictions
  local leftOut  = a.damagedleftarm  or a.mangledleftarm  or a.brokenleftarm
  local rightOut = a.damagedrightarm or a.mangledrightarm or a.brokenrightarm
  return (a.asthma and (a.slickness or a.bloodfire) and leftOut and rightOut) and true or false
end

-- SKULLBASH needs PRONE **and** a BROKEN HEAD -- both, simultaneously (user-confirmed game
-- mechanic, 2026-08-19). That single fact explains the whole Sentinel endgame:
--
--   * TRIP does double duty -- it prones us AND breaks the leg, so one action supplies half
--     the kill condition and removes our ability to stand out of the other half.
--   * The affliction lock is not a parallel win condition. It exists to make BOTH conditions
--     uncurable at once: prone cannot be stood out of (broken leg + weariness) and the head
--     cannot be restored (anorexia/slickness block the salve). In the death log the true lock
--     landed at 09:59:55.789 -- BEFORE the leg break (09:59:58) and the head break (10:00:02).
--   * He parked both limbs at 1-hit-from-break for 19s and 8s respectively and cashed them
--     only once the lock was up, because restoration is ~4s and heals ONE limb.
--
-- Therefore the alarm that matters is the CONJUNCTION, and the counter is to break EITHER leg
-- of it: restore the head, or stand. Warning on a broken head alone fires constantly against
-- any limb class and trains you to ignore it.
local function sentinelLimbWarn()
  if not ataxia_selfLimbBroken then return end
  local headBroken = ataxia_selfLimbBroken("head")
  local prone = ataxia.afflictions and ataxia.afflictions.prone

  if headBroken and prone then
    ataxia_boxEcho("SKULLBASH RANGE - HEAD BROKEN + PRONE - STAND OR RESTORE HEAD NOW", "a_darkred")
  elseif headBroken then
    ataxia_boxEcho("HEAD BROKEN - DO NOT GO PRONE - SKULLBASH KILLS", "a_darkred")
  elseif prone and ataxia_selfHitsToBreak and ataxia_selfHitsToBreak("head") <= 1 then
    -- The head is one hit away and we are already prone: he only needs the throw.
    ataxia_boxEcho("PRONE + HEAD 1 HIT FROM BREAK - STAND NOW", "a_darkred")
  end
end

-- =====================================================================================
-- WHAT A SENTINEL CAN ACTUALLY INFLICT, AND THE ORDER TO DIG IT OUT (v4.7.277)
--
-- Enumerated from the 2026-08-19 Grulk log + the Skirmishing/Woodlore wiki. He has three
-- delivery channels and they do not compete with each other:
--
--   VENOMS (ride every weapon hit -- 40 of 44 limb hits carried one)
--     curare paralysis | kalmia asthma | gecko slickness | slike anorexia
--     euphorbia impatience | vernalius weariness | prefarar sensitivity
--     eurypteria haemophilia | epseth healthleech | xentio stupidity | notechis shyness
--   ABILITY-INHERENT
--     TRIP prone | GOUGE weariness | LACERATE haemophilia | DOUBLESTRIKE anorexia+impatience
--   COMPANIONS (free actions, cost him nothing)
--     lemming vertigo + defence strips | raven paranoia | badger addiction/nausea
--     wolf hallucinations + damage | fox bleed amplification
--
-- FIVE OF THOSE ARE KELP/AURUM AFFS -- asthma, weariness, sensitivity, healthleech,
-- clumsiness -- i.e. five of the six things one herb can cure. That is not coincidence, it is
-- the design: one eat removes ONE of them, and paralysis (curare on nearly every hit) is
-- already saturating that same balance. In the log: 27 magnesium, ZERO herbs, in 123 seconds.
--
-- SO THE DIG ORDER MATTERS MORE THAN THE PRIORITIES DO. Ranked by what each cure BUYS:
--
--   1. WEARINESS  -- the only one that pays for itself. It blocks FITNESS; curing it hands
--                    back a free, off-balance asthma purge. One eat -> two afflictions gone.
--   2. ASTHMA     -- but prefer FITNESS, which costs no eat balance at all. Asthma also
--                    blocks SMOKING, which is one of only two ways to cure anorexia.
--   3. SENSITIVITY-- measured +33% damage taken (wolf 1,113->1,480; leech 1,062->1,390).
--   4. HEALTHLEECH-- 16.5% of all damage taken in that fight, never cured once.
--   5. CLUMSINESS -- 25% miss chance (classleads 169), 33% for a battlerage ability (Changes 427); real, but it only costs offence, not survival.
--
-- The static table cannot express this because the right answer depends on whether FITNESS is
-- available, so it is done here with `curing prioaff` (temporary, writes no stored priority --
-- safe against the curingset write hazard in memory/curing.md).
-- =====================================================================================

local SENTINEL_KELP_DIG = {"weariness", "asthma", "sensitivity", "healthleech", "clumsiness"}

-- Does our class have the cure that weariness blocks (FITNESS)? can(x)/003 names each class's blocker.
local function sentinelFitnessSeat()
  local blockers = ataxia_activeCureBlockers and ataxia_activeCureBlockers()
  local mine = blockers and ataxiaTemp and blockers[ataxiaTemp.class or ""]
  return (mine and mine[1] == "weariness") and true or false
end

-- What to dig, and the size of the stack. Nil for one kelp aff: the normal table handles it fine.
local function sentinelDigPick()
  local stack, pick, fitness = 0, nil, sentinelFitnessSeat()
  for _, aff in ipairs(SENTINEL_KELP_DIG) do
    if ataxia.afflictions[aff] then
      stack = stack + 1
      if not pick and (aff ~= "weariness" or fitness) then pick = aff end
    end
  end
  return stack >= 2 and pick or nil, stack
end

-- For the prompt heartbeat (two lock afflictions up): weariness before the asthma, also over paralysis, while FITNESS
-- waits for nothing else. That is rule 1 of the dig order above, and what overParalysis says below.
function Algedonic.sentinelFirst()
  local a = ataxia.afflictions
  if a.weariness and a.asthma and not a.anorexia and sentinelFitnessSeat() and not ataxiaTemp.activeCureUsed and not Algedonic.aeonUp() then
    return "weariness", true
  end
end

function Algedonic.sentinelKelpDig()
  local a = ataxia.afflictions
  local pick, stack = sentinelDigPick()
  if stack < 2 then return end

  if Algedonic.kelpDigThrottle then return end
  Algedonic.kelpDigThrottle = true
  tempTimer(1.5, function() Algedonic.kelpDigThrottle = nil end)

  -- FITNESS first when it can actually go out: it removes asthma WITHOUT touching the
  -- contended eat balance, which is the whole problem. ataxia_lockBreak owns the send.
  -- ataxia_tryActiveCure, NOT ataxia_lockBreak: the latter only fires when a lock exists or is
  -- one component away, so a pure kelp stack (asthma + sensitivity, no lock partner) never
  -- reached FITNESS at all. FITNESS clears asthma OFF the contended eat balance, which is the
  -- entire problem, so it is free value whenever the stack is up.
  -- Only a FITNESS class: a Magi's cure here is `cast bloodboil`, 3.12 s of the equilibrium we attack
  -- with (2026-12-02, 11:04:28.08: asthma with clumsiness and sensitivity, no lock partner).
  local fitness = sentinelFitnessSeat()
  if a.asthma and fitness and ataxia_tryActiveCure then ataxia_tryActiveCure() end

  -- The dig goes over paralysis for one reason: weariness blocks FITNESS, and FITNESS takes the asthma
  -- for free (the Grulk log, 2026-08-19). That needs a FITNESS class with asthma on it. A Magi has no
  -- FITNESS: on 2026-12-02 the dig held the balance for weariness and sensitivity through 3.7 s of
  -- paralysis, and the Sentinel impaled and wrenched us (v4.7.559).
  local overParalysis = fitness and a.asthma
  if pick and slotFor(pick, not overParalysis) and ataxia_prioSlot() == pick and stack >= 3 then
    ataxia_boxEcho("KELP STACK " .. stack .. "/5 - DIGGING " .. pick:upper(), "a_darkred")
  end
end

function Algedonic.AntiSentinel()
local wrenchBleed = ataxia.afflictions.impaled and ataxia.afflictions.haemophilia and ataxia.vitals.bleed >= 150
if ataxia.afflictions.slickness and ataxia.afflictions.paralysis and not ataxia.afflictions.asthma then
  send("endure")
  slotFor("paralysis")
-- WRENCH does more for each point that we bleed (the developer, classlead #187), and haemophilia stops the clotting. While
-- we are impaled it is the next thing that comes. Until v4.7.563 this test was the last branch, behind the one for prone.
elseif wrenchBleed then
  slotFor("haemophilia", true)
-- With a kelp stack the dig below makes the choice. One choice in each pass: two changed the slot on every event.
elseif sentinelDigPick() then
-- v4.7.275: was `tAffs.prone` -- the TARGET's prone -- inside a branch that is entirely about
-- OUR curing. It was therefore never true in a 1v1, which gated off the kelp-stack handling
-- below: the one piece of code that addresses a Sentinel overloading the herb balance.
elseif ataxia.afflictions.prone then
  if ataxia.afflictions.impatience then
    slotFor("impatience")
  elseif ataxia.afflictions.haemophilia and ataxia.vitals.bleed >= 150 then
    slotFor("haemophilia", true)
  end
--Prevent Getting Asthma from Badger
elseif ataxia.afflictions.haemophilia and ataxia.vitals.bleed >= 150 then
    slotFor("haemophilia")
end

if ataxia.afflictions.impaled then
  local hp = Algedonic.vitalPct("hp", "maxhp")
  Algedonic.killBox("wrench", "WRENCH RANGE: IMPALED, BLEEDING " .. math.floor(ataxia.vitals.bleed) .. (hp and ", HEALTH " .. math.floor(hp) .. "%" or ""),
    "white:red")
end

-- HEALTHLEECH (v4.7.275). 14,056 damage across 12 unblockable ticks in the 2026-08-19 log --
-- 16.5% of everything we took -- and it was NEVER cured, because it sits at priority 9 behind a
-- four-way tie at 7 on the same herb. The fox applies it on a free companion action, so it comes
-- straight back; the point is to make SSC spend one herb on it when it is the biggest single
-- source of incoming damage. Sensitivity first when both are up: it amplified every tick by 31%
-- (1,062 -> 1,390 the moment it landed), so curing it is worth more than curing the leech alone.
-- SENSITIVITY is a MEASURED +33% damage multiplier (v4.7.276): wolf bite 1,113 -> 1,480
-- (+33.0%) and healthleech tick 1,062 -> 1,390 (+30.9%) in the same log, two independent
-- sources. It multiplies EVERYTHING he and his animals do, so it outranks the leech itself --
-- and it is worth prioritising on its own, not only when healthleech happens to be up too.
if not wrenchBleed then Algedonic.sentinelKelpDig() end

-- RIFT LOCK / limb kill watch.
--
-- v4.7.275 -- what this block used to be, and why every line of it changed:
--
--   if ataxia.afflictions.damagedleftarm or ataxia.afflictions.damagedrightarm and not ...prone then
--       expandAlias("goto 11090")
--       preventriftlock = true
--       ataxia_boxEcho("TOUCH SHIELD TOUCH SHIELD - RIFT LOCK - RIFT LOCK -", "a_darkred")
--   end
--
-- Algedonic.Prioritize() runs on every affliction GAIN AND LOSS, and paralysis cycled 24 times
-- in that fight, so this fired ~20 times. The results, all visible in the log:
--
--   * `A or B and not C` parses as `A or (B and not C)` -- a damaged LEFT arm triggered it
--     regardless of prone. It also fired on a single damaged arm, which is not a rift lock.
--   * `goto 11090` is a hardcoded room id the mapper could not route to from the caverns:
--     "(mapper): Don't know how to get there (11090) from here :(" -- NINE times. A silent
--     no-op that reads like an escape plan. Auto-walking mid-fight on a hardcoded id is now
--     gone entirely; the user gets told to run instead.
--   * `preventriftlock` makes combatQueue() send `cq all;touch shield` on EVERY dispatch. We
--     shielded six times and a lemming stripped it within ~2s every single time, and each
--     `cq all` cleared our own attack queue. Six balances spent to block ourselves.
--
-- Now: the real rift-lock condition only, once per engagement, with no movement.
-- SKULLBASH EMERGENCY (v4.7.276). Confirmed condition: PRONE **and** BROKEN HEAD, together.
-- Both halves are individually cheap to cure, so the correct response is to attack whichever
-- one SSC can actually reach right now -- not to pick one and hope. `curing prioaff` is a
-- TEMPORARY prioritisation and does not write stored priorities, so this is safe to spam
-- (see memory/curing.md on the curingset write hazard).
if ataxia_selfLimbBroken and ataxia_selfLimbBroken("head") and ataxia.afflictions.prone then
  ataxia_prioAff("prone")
  ataxia_prioAff("damagedhead")
end

-- RIFT LOCK.
--
-- v4.7.276: this no longer sets `preventriftlock`, i.e. it no longer drives `touch shield`.
-- Shielding a Sentinel is a losing trade TWICE over and the 2026-08-19 log proves it:
--   * `ENRAGE LEMMING` (Woodlore) strips SHIELD before REBOUNDING and costs him NO BALANCE.
--     He stripped six of our shields, each within ~2 seconds of it going up.
--   * `RIVE` (Skirmishing, 2.25s) shatters a shield outright.
-- Every shield we raised cost a balance and bought about two seconds, and each one also fired
-- `cq all` through combatQueue(), clearing our own attack queue. Warn instead; the human can
-- still shield if they judge it worth it.
if sentinelRiftLocked() then
  if not Algedonic.sentinelRiftWarned then
    Algedonic.sentinelRiftWarned = true
    ataxia_boxEcho("RIFT LOCKED - BOTH ARMS OUT - RUN (shield gets lemming-stripped in ~2s)", "a_darkred")
  end
else
  Algedonic.sentinelRiftWarned = false
end

sentinelLimbWarn()
end


-- Can we tree? (not paralyzed, arms not both broken, OUR tree off cooldown)
-- ataxiaTemp.usedTree is OUR tree: the touch lines set it (curing_bals/001, 003), and "You may
-- utilise the tree tattoo again." clears it (004). tBals.tree is the TARGET's tree (trigger 389).
-- Reading that one held our tree for 13 s after HE treed, and sent it while ours was down.
function Algedonic.canTree()
    local a = ataxia.afflictions
    return not a.paralysis and not (a.brokenleftarm and a.brokenrightarm) and not ataxiaTemp.usedTree
end

-- THE BOMB (v4.7.562). With addiction and nausea on us, a scytherus bite also does CAMUS damage, and with haemophilia
-- twice: the game's own EKANELIA table (kb/raw/logs/ours/2026-11-23_083421_Xylarys.log, rows 2913 to 3194). One hit took
-- 16% of the victim's health, and a relapse of the scytherus repeats it 2.5 s later. A player: "If you eat kelp, you get
-- bombed; if you eat ginseng, you get locked" (classlead #12).
-- One ginseng before the bite breaks it. In our fight logs the target ate ginseng or ferrum between our addiction and
-- nausea and the next scytherus bite 12 times, and the reaction did not come once; without that herb it came 8 of 8 times.
-- Most of those victims ate for paralysis. Waiting for the haemophilia is too late: it leaves 1.65 s, one herb, and that
-- herb then misses one time in three.
-- Which goes first? A small model of the fight (2000 fights for each cell; a model, not a fact of the game) says: ginseng
-- over paralysis while none of asthma, slickness and anorexia is up, else paralysis first. Deaths 40% -> 14%, truelocks
-- 4% -> 6%. Over paralysis at all times was worse: truelocks 23%. Haemophilia and health under 80% with one lock
-- affliction up: ginseng first too, because four hits are 65 to 80% of our health.
-- Returns: the bomb is being built, and whether the herb gives way to paralysis.
function Algedonic.serpentBomb()
  local a = ataxia.afflictions
  if not (a.addiction and a.nausea) or a.anorexia or Algedonic.aeonUp() then return false end
  local comps = #ataxia_lockComponents()
  if comps >= 2 then return false end
  local hp = Algedonic.vitalPct("hp", "maxhp")
  return true, comps == 1 and not (a.haemophilia and hp ~= nil and hp < 80)
end

-- `addiction` only names the herb: the herb takes one of its afflictions by chance (kb/curing/server-side-curing.md).
local function bombHerb()
  local on, yields = Algedonic.serpentBomb()
  if not on then
    if not (ataxia.afflictions.addiction and ataxia.afflictions.nausea) then ataxia_prioRelease("addiction") end
    return false
  end
  local slot = ataxiaTemp.prioSlot
  if slot and slot.aff == "addiction" then
    slot.yields = yields -- a paralysis that comes now asks this (ataxia_paralysisFirst)
  else
    ataxia_prioAff("addiction", yields)
  end
  return true
end

function Algedonic.AntiSerpent()
    local hasAsthma = ataxia.afflictions.asthma
    local hasParalysis = ataxia.afflictions.paralysis
    local hasSlickness = ataxia.afflictions.slickness
    local hasAnorexia = ataxia.afflictions.anorexia
    local hasImpatience = ataxia.afflictions.impatience
    local canTree = Algedonic.canTree()

    -- APPROACHING LOCK: asthma + slickness + (impatience OR anorexia)
    -- Tree NOW before paralysis locks us out
    local approachingLock = hasAsthma and hasSlickness and (hasImpatience or hasAnorexia)

    if canTree and approachingLock then
        Algedonic.Echo("<red>APPROACHING LOCK - TREE!<white>")
        local _ = (ataxia_sendTattoo or send)("touch tree")
        return
    end

    local bomb = bombHerb()

    -- IMPATIENCE: Cure immediately and shield to block next serpent attack. The shield also stops the bite of the bomb.
    if hasImpatience and not hasParalysis then
        if not bomb and not Algedonic.lockGrows() then ataxia_prioAff("impatience", true) end
        -- Prioritize() runs on every affliction gain and loss, and `cq all` clears our own queue
        -- each time. One shield per 4 s: the tattoo spends 3.40 s of equilibrium on our seat
        -- (kb/raw/live/probes_2026-11-01.txt:55), and at most 4.00 s (kb/mechanics/foundations.md),
        -- so a sooner send finds equilibrium still down. The prioaff is free, so it is not throttled.
        -- Not while our shield is up (GMCP Char.Defences, deffing/001): the touch has nothing to
        -- add, and the `cq all` in front of it still cleared our queue, a held lock-breaker with it.
        local shielded = ataxia.defences and ataxia.defences.shield
        -- A due lock-breaker goes first (the user, 2026-11-09: "Lock breaker and then shield").
        if not shielded and not ataxiaTemp.serpentShieldThrottle and not ataxia_shieldWaitsForLockBreak() then
            ataxiaTemp.serpentShieldThrottle = true
            tempTimer(4, function() ataxiaTemp.serpentShieldThrottle = nil end)
            local _ = (ataxia_sendTattoo or send)("cq all;touch shield")
            Algedonic.Echo("<red>TOUCH SHIELD - IMPATIENCE!<white>")
        end
        return
    end

    -- Both branches below are CURING PRIOAFF: temporary, no stored priority is written, so they
    -- are right in whichever curingset class detection has switched to (against a Serpent, the
    -- in-game `serpent` set, whose priorities were never captured). Like every prioaff here they
    -- yield to paralysis. They need no throttle of their own: Prioritize() runs on affliction
    -- gain and loss (004_Aff_gains_losses: gotAff/lostAff), not on every prompt, the same as the
    -- branches above. The paralysis cure is itself a loss, so the prioaff follows it at once.

    if bomb or Algedonic.lockGrows() then return end

    -- HYPOCHONDRIA gives nausea, then lethargy, then impatience, one each 3.1 s, and it skips what we have already
    -- (.claude/classes/serpent.md). So impatience comes after 9.3 s, and after 3.1 s when the other two are up.
    -- The branch AntiDepthswalker has.
    if ataxia.afflictions.hypochondria and not hasParalysis then
        ataxia_prioAff("hypochondria", true)
        return
    end

    -- FRATRICIDE with SCYTHERUS: the ginseng for the scytherus, not the lobelia for the fratricide (until 2026-12-18).
    -- Scytherus makes the venoms relapse (kb/raw/live/affliction_show/scytherus.txt); fratricide only makes them hit harder:
    -- "major negative poison resist". ANOTHER PLAYER, one victim against one Serpent: a relapse took 973 and 1217 health with
    -- scytherus alone, 1186 and 1483 with fratricide too, so x1.22. One herb on the fratricide saves 18% of a relapse; one on
    -- the scytherus saves all of it when it hits, at 1 in 2 to 1 in 4 with other ginseng afflictions up.
    if ataxia.afflictions.fratricide and ataxia.afflictions.scytherus and not hasParalysis then
        ataxia_prioAff("scytherus", true)
    end
end


function Algedonic.AntiShaman()
local myclass = ataxiaTemp.class
  if Algedonic.lockGrows() then return end -- every branch here is a choice for the slot
    --Prevent Tza Instant Kill
  if Algedonic.stackOf("goldenseal") >= 3 and not ataxia.afflictions.paralysis then
      if ataxia.afflictions.impatience then
          ataxia_prioAff("impatience", true)
   
      elseif not ataxia.afflictions.impatience and ataxia.afflictions.stupidity then
          ataxia_prioAff("stupidity", true)
      elseif not ataxia.afflictions.impatience and not ataxia.afflictions.stupidity and ataxia.afflictions.dizziness then
          ataxia_prioAff("dizziness", true)
      end
  elseif ataxia.afflictions.impatience and ataxia.afflictions.stupidity and ataxia.afflictions.dizziness and ataxia.afflictions.epilepsy then
    ataxia_prioAff("impatience")
  elseif ataxia.afflictions.impatience and ataxia.afflictions.stupidity and ataxia.afflictions.dizziness or ataxia.afflictions.epilepsy then
    ataxia_prioAff("impatience")  
  -- Prevent Lock
  elseif Algedonic.stackOf("kelp") >= 3 and ataxia.afflictions.asthma and not ataxia.afflictions.impatience and not ataxia.afflictions.paralysis then
        ataxia_prioAff("asthma", true)
 
  
  
    
  elseif ataxia.afflictions.asthma and ataxia.afflictions.impatience and not ataxia.afflictions.paralysis then
        ataxia_prioAff("impatience", true)
  -- Prevent Coag if we can
  elseif ataxia.afflictions.haemophilia and ataxia.vitals.bleed > 100 and not ataxia.afflictions.paralysis then
        ataxia_prioAff("haemophilia", true)
    
  end

end


function Algedonic.AntiSylvan()

-- `hseed` off is a choice for this session; nil = nobody chose.
if ataxiaTemp.heartseedMode == nil then ataxiaTemp.heartseedMode = true end
--Algedonic.Echo("<gold>Sylvan Heartseed Mode is ON <white>.")

end


-- Algedonic.AntiUnnamable, AntiShikudo, AntiJester, AntiEarthlord and AntiFirelord are in 003_Kill_Alarms.lua.

-- ============================================================================
-- ABSOLVE: the Priest kills on MANA (v4.7.560)
-- ============================================================================
--
-- "Be warned though, your enemy must be on less than half of his maximum mana" (record 1039) is the ONE condition, and
-- the developers want it so: "absolve should be a mana based instakill" (classlead #147). Until v4.7.560 our mana went
-- first only after a sap WITH inquisition ("no INQ = no kill threat"). Inquisition only makes the sap larger (1030).
-- Players give the route as: break both legs, sap into absolve (#252), and a victim who cures well ends on 52 to 58%
-- mana after two saps and a wrath. So the mana sip must start before 50% is near.
--
-- A PRIEST IS ON US for 20 s after a sap, after a moment in which a Priest is among those who hit us (classDetect), or
-- in which our target is a Priest in this room. Not "whoever hit us last": in a group fight that changes every second.
--   on   mana 65% or less, and health 35% or more;
--        mana 75% or less, or a sap in the last 10 s with mana 90% or less, or inquisition; and health 60% or more.
--   off  no Priest on us; health under 30% (under 50% while mana is above 65%; once it was at 65%, above 75%, so that mana on the
--        edge does not turn the order at each prompt); or mana 90% or more with no sap in 10 s
--        and no inquisition.
-- The order is only an order: health is still sipped when mana is above its threshold. The numbers are our choice, not
-- the game's: no fight with a Priest is filed yet.
local PRIEST_HOLD = 20

function Algedonic.vitalPct(cur, max)
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  local c, m = tonumber(v and v[cur]), tonumber(v and v[max])
  if not c or not m or m <= 0 then return nil end
  return c / m * 100
end

-- Is a person of this class on us, or our target in this room?
function Algedonic.classHere(class)
  local cd = classDetect and classDetect.state
  for _, hit in pairs(cd and cd.hits or {}) do
    if hit.class == class then return true end
  end
  if type(target) ~= "string" or not ataxia_targetClass or ataxia_targetClass() ~= class:lower() then return false end
  for _, p in pairs(type(ataxia.playersHere) == "table" and ataxia.playersHere or {}) do
    if type(p) == "string" and p:lower() == target:lower() then return true end
  end
  return false
end

function Algedonic.priestMana()
  if not (ataxia and ataxia.afflictions) then return false end -- before login
  ataxiaTemp = ataxiaTemp or {}
  local st, now = ataxiaTemp.priestMana, getEpoch()
  if Algedonic.classHere("Priest") then
    st = st or {}
    ataxiaTemp.priestMana, st.seenAt = st, now
  end
  if not st or not st.seenAt then return false end
  local mana, hp = Algedonic.vitalPct("mp", "maxmp"), Algedonic.vitalPct("hp", "maxhp")
  if not mana or not hp then return false end
  local onUs = now - st.seenAt <= PRIEST_HOLD
  local sapped = st.sapAt and now - st.sapAt <= 10
  local inq = ataxia.afflictions.inquisition and true or false
  local urgent = mana <= (st.on and st.urgent and 75 or 65)
  st.urgent = urgent
  local want = st.on or false
  if not onUs or hp < (urgent and 30 or 50) or (mana >= 90 and not sapped and not inq) then
    want = false
  elseif hp >= 35 and urgent or hp >= 60 and (mana <= 75 or inq or (sapped and mana <= 90)) then
    want = true
  end
  if Algedonic.sipWanted(want, st.on) then
    st.on = want
    sipForClass("Priest", want, "ABSOLVE kills under 50%")
  end
  -- The box: once at 60%, once under 50% and then every 8 s. Mana back over 65% (55%) arms it again.
  local level = mana < 50 and 2 or mana <= 60 and 1 or 0
  if mana >= 65 then st.box = 0 elseif mana >= 55 and st.box == 2 then st.box = 1 end
  if onUs and (level > (st.box or 0) or (level == 2 and now - (st.boxAt or 0) >= 8)) then
    st.box, st.boxAt = level, now
    ataxia_boxEcho(level == 2 and "ABSOLVE RANGE: MANA " .. math.floor(mana) .. "% - LEAVE"
      or "MANA " .. math.floor(mana) .. "% - ABSOLVE KILLS UNDER 50", level == 2 and "white:red" or "white:a_darkred")
  end
  return want
end

-- The angel's sap on us (trigger 768, "casts a piercing glance at you"). Only a Priest has the angel, so the line proves
-- the Priest, whoever hit us last and whoever our target is.
function Algedonic.priestSapped()
  ataxiaTemp = ataxiaTemp or {}
  local st = ataxiaTemp.priestMana or {}
  ataxiaTemp.priestMana = st
  st.sapAt, st.seenAt = getEpoch(), getEpoch()
  return Algedonic.priestMana()
end

-- ============================================================================
-- MANA FIRST AGAINST A CLASS THAT READS OUR MANA (2026-12-18; the Apostate's rule of v4.7.748 is one row of it)
-- ============================================================================
-- The maintainer, 2026-12-16, on the lock whose last piece was a kena: "we should've switched to mana until our health was in a
-- danger zone then switch back". OURS (kb/raw/logs/ours/2026-12-16_085948_Arcturus.log): 4 of 4 kenas came with our mana at Low or
-- Very Low, and 22 health sips went down at Healthy or Full.
--   line   the mana percent that his ability reads, with its source
--   kills  true: the ability kills at the line. Not true: it is a piece of a lock, and there our health goes first when it is low
--   drain  with one of these on us the rule starts 10% higher
--   more   each of these on us lifts the line by 5
-- A class of the table is ON US for 20 s after a moment in which one is among those who hit us, or is our target in this room.
--   on   mana at line + 25 or less (line + 35 with a drain) and health 60% or more; at line + 15 and a kill: health 35% or more.
--   off  nobody of the class on us; health under 50% (under 30% at line + 15 and a kill, and from there up to line + 25, so that
--        mana on the edge does not turn the order at each prompt); or mana at line + 40 (90 at most), no drain.
-- The distances are the Priest rule's (our choice, not the game's). It delays a drain, it cannot beat a faster one. It is an order,
-- not a ban: the server still sips health while our mana is above its own line (75% on 2026-12-04, kb/raw/live/2026-12-04_curing-status.txt).
-- NOT here: the Priest (his own rule above, with the sap) and the Alchemist. AURIFICATION needs health AND mana at 60% or less
-- (record 23), so health above 60% alone denies it, and health first does that.
local CLASS_HOLD = 20
Algedonic.MANA_LINES = {
  Apostate = { line = 50, kills = true, what = "CATHARSIS kills under 50%", drain = { "manaleech" } }, -- record 226
  Depthswalker = { line = 40, kills = true, what = "DICTATE kills under 40% and more", drain = { "manaleech" }, -- record 2402
    more = { "depression", "shadowmadness", "retribution", "parasite" } },
  Psion = { line = 30, kills = true, what = "EXCISE kills under 30%", drain = { "manaleech", "mindravaged" } }, -- record 2725
  -- Classlead #201 (40%), #98 (a damaged head: PITHAKHAN drains at each hit). MANNAZ gives manaleech.
  Runewarden = { line = 40, what = "KENA gives impatience at 40%", drain = { "manaleech", "damagedhead", "mangledhead" } },
  Occultist = { line = 40, what = "CLEANSEAURA opens our truename at 40%", drain = { "manaleech" } }, -- records 972, 2342
}

-- Until v4.7.752 the Apostate's state had its own name; a reimport in a fight must not lose who turns his order off.
if ataxiaTemp and ataxiaTemp.apostateMana then
  ataxiaTemp.classMana = ataxiaTemp.classMana or {}
  ataxiaTemp.classMana.Apostate = ataxiaTemp.classMana.Apostate or ataxiaTemp.apostateMana
  ataxiaTemp.apostateMana = nil
end

local function anyOnUs(list)
  for _, aff in ipairs(list) do if ataxia.afflictions[aff] then return true end end
  return false
end

function Algedonic.classMana(class)
  local row = Algedonic.MANA_LINES[class]
  if not row or not (ataxia and ataxia.afflictions) then return false end -- before login
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.classMana = ataxiaTemp.classMana or {}
  local st, now = ataxiaTemp.classMana[class], getEpoch()
  if Algedonic.classHere(class) then
    st = st or {}
    ataxiaTemp.classMana[class], st.seenAt = st, now
  end
  if not st then return false end
  local mana, hp = Algedonic.vitalPct("mp", "maxmp"), Algedonic.vitalPct("hp", "maxhp")
  if not mana or not hp then return false end
  local line = row.line
  for _, aff in ipairs(row.more or {}) do if ataxia.afflictions[aff] then line = line + 5 end end
  local drain = anyOnUs(row.drain)
  local urgent = row.kills and mana <= line + (st.on and st.urgent and 25 or 15)
  st.urgent = urgent
  local want = st.on or false
  if now - st.seenAt > CLASS_HOLD or hp < (urgent and 30 or 50) or (mana >= math.min(90, line + 40) and not drain) then
    want = false
  elseif urgent and hp >= 35 or hp >= 60 and mana <= line + (drain and 35 or 25) then
    want = true
  end
  if Algedonic.sipWanted(want, st.on) then
    st.on = want
    sipForClass(class, want, row.what)
  end
  return want
end

if Algedonic.priestVitals then pcall(killAnonymousEventHandler, Algedonic.priestVitals) end
Algedonic.priestVitals = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  Algedonic.sipPutBack()
  Algedonic.sipCheck()
  -- A new login empties the affliction list without a cure line, and this reason would hold mana first for the whole session.
  local sip = ataxiaTemp and ataxiaTemp.sip
  if sip and sip.reasons.mindravaged and ataxia.afflictions and not ataxia.afflictions.mindravaged then
    Algedonic.sipMana("mindravaged", false)
  end
  Algedonic.priestMana()
  for class in pairs(Algedonic.MANA_LINES) do Algedonic.classMana(class) end
  if Algedonic.druidFire then Algedonic.druidFire() end
  if Algedonic.skullGuard then Algedonic.skullGuard() end
  if Algedonic.earthHeadDone then Algedonic.earthHeadDone() end
  -- A balance that comes back between the fulminate and the mudslide: the shield can still go up.
  if Algedonic.magiOpener and ataxia_facingClass and ataxia_facingClass() == "Magi" then Algedonic.magiOpener() end
end)

-- THE TWO-LEG ROUTE (v4.7.562): both legs broken, SAP, SAP, ABSOLVE. The clock in classlead #252 is 8.2 s from the first
-- leg to the ABSOLVE, and "if they tree or class-cure one leg" the victim can "stand and shield before the absolve". So
-- the moment for the shield is when we stand again after such a break, not while we are down. Its 3.4 s of equilibrium are
-- only worth it when the mana is already on its way down.
local LEG_WINDOW = 10
local function priestLegs()
  local a, st = ataxia.afflictions, ataxiaTemp.priestMana or {}
  ataxiaTemp.priestMana = st
  local function hurt(leg) return a["broken" .. leg] or a["damaged" .. leg] or a["mangled" .. leg] end
  if a.prone then
    if hurt("leftleg") and hurt("rightleg") then st.downAt = getEpoch() end
    return
  end
  if not st.downAt or getEpoch() - st.downAt > LEG_WINDOW then return end
  local mana = Algedonic.vitalPct("mp", "maxmp")
  if not mana or mana > 75 then return end -- a sap that comes in the window asks again
  if Algedonic.killShield and Algedonic.killShield() then
    st.downAt = nil -- one shield for one fall
    Algedonic.Echo("<red>PRIEST - UP AGAIN, MANA " .. math.floor(mana) .. "%: SHIELD BEFORE THE ABSOLVE<white>")
  end
end

-- Defence timing, not proof of the attacker's prayer length. PLAYER advice:
-- clan chat 2026-12-10 (outside git; .claude/classes/priest.md). HERESY needs both
-- guilt and spiritburn (kb/raw/abadmin/zeal_rebuke_2777.txt:18-20).
function Algedonic.priestCanUseInquisition()
  if not selfLimbDamage or (selfLimbDamage.config and selfLimbDamage.config.enabled == false) then
    return true, "limb tracking off"
  end
  local a = ataxia and ataxia.afflictions or {}
  if a.inquisition then return true, "inquisition" end
  if a.prone then return true, "prone" end
  for _, side in ipairs({ "left", "right" }) do
    for _, level in ipairs({ "damaged", "broken", "mangled" }) do
      if a[level .. side .. "leg"] then return true, side .. " leg " .. level end
    end
  end
  -- kb/raw/abadmin/zeal_fragility_2761.txt:11-12: FRAGILITY boosts the next mace hit's limb damage by about 30%.
  for _, leg in ipairs({ "left leg", "right leg" }) do
    local d = selfLimbDamage[leg]
    local last = d and d.lastHit or 0
    if last > 0 and (d.damage or 0) + last * 1.3 >= 100 then return true, leg .. " prepped" end
  end
  return false, "no leg prepped, not prone, no inquisition"
end

function Algedonic.AntiPriest()
    ataxiaTemp = ataxiaTemp or {}
    Algedonic.priestMana()
    priestLegs()
    local canInquisition, reason = Algedonic.priestCanUseInquisition()
    if ataxiaTemp.priestInquisitionGate ~= canInquisition then
        if ataxiaTemp.priestInquisitionGate == true and not canInquisition then
            ataxia_prioRelease("guilt")
            ataxia_prioRelease("spiritburn")
        end
        ataxiaTemp.priestInquisitionGate = canInquisition
        Algedonic.Echo("PRIEST: " .. reason .. (canInquisition
            and " - guilt and spiritburn cured first" or " - guilt and spiritburn wait"))
    end
    -- Keep the existing shield rule; guilt and spiritburn priority waits for leg danger.

    -- Track the three dangerous afflictions
    local hasGuilt = ataxia.afflictions.guilt
    local hasSpiritburn = ataxia.afflictions.spiritburn
    local hasTenderskin = ataxia.afflictions.tenderskin

    -- Count how many of the 3 key afflictions we have
    local dangerCount = 0
    if hasGuilt then dangerCount = dangerCount + 1 end
    if hasSpiritburn then dangerCount = dangerCount + 1 end
    if hasTenderskin then dangerCount = dangerCount + 1 end

    -- Check shield status
    local hasShield = ataxia.defences.shield

    -- EMERGENCY DEFENSIVE MODE: 2+ afflictions = approaching kill condition
    if dangerCount >= 2 then
        -- Shield if not already shielded
        if not hasShield and not ataxia_shieldWaitsForLockBreak() and not (ataxia_leaving and ataxia_leaving()) then
            Algedonic.Echo("<red>PRIEST KILL SETUP - SHIELD!<white>")
            local _ = (ataxia_sendTattoo or send)("touch shield")
        end

    end

    -- Prioritize curing, shielded or not. With the gate open: guilt > spiritburn > tenderskin.
    -- With two lock afflictions up the prompt heartbeat owns the slot.
    if Algedonic.lockGrows() then return end
    -- HELLSIGHT is the gate to slickness: ANGEL PANIC gives slickness while we have it (change post 2026-10-23, #53), and RECITE
    -- REVELATIONS gives it (record 2778). Valerian cures it, so behind asthma it stays: the kelp goes first.
    if ataxia.afflictions.hellsight and ataxia.afflictions.asthma and not ataxia.afflictions.paralysis then
        Algedonic.prioWhile("asthma", true, true)
    elseif canInquisition and hasGuilt then
        ataxia_prioAff("guilt")
    elseif canInquisition and hasSpiritburn then
        ataxia_prioAff("spiritburn")
    elseif hasTenderskin then
        ataxia_prioAff("tenderskin")
    end
end


local function priestLimbDamaged()
  if not ataxia_facingClass or ataxia_facingClass() ~= "Priest" then
    return false, "not facing Priest"
  end
  local a = ataxia and ataxia.afflictions or {}
  if not (a.guilt or a.spiritburn) then return false, "no guilt or spiritburn" end
  -- Use the GMCP entry point so loyalFirst and skullGuard keep the same slot checks.
  Algedonic.Prioritize()
  return true
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.priestLimbHandler then killAnonymousEventHandler(ataxiaTemp.priestLimbHandler) end
ataxiaTemp.priestLimbHandler = registerAnonymousEventHandler("self limb damaged", priestLimbDamaged)


-- ENLIGHTEN (record 980) needs six of these 14, and five with whispering madness; then UNRAVEL kills. So whispering
-- madness is a piece of the kill, and to cure it first costs the Occultist the route: "too easily countered with a
-- single priority swap" (a player, classlead #374). It is EATEN (lobelia, AFFLICTION SHOW), and it makes each focus
-- cost 60% more, which is what clears the other pieces.
Algedonic.INSANITIES = { "claustrophobia", "agoraphobia", "lovers", "dementia", "epilepsy", "hallucinations", "confusion",
  "stupidity", "paranoia", "vertigo", "shyness", "addiction", "recklessness", "masochism" }

-- How many of them we have, and how many ENLIGHTEN needs now.
function Algedonic.insanities()
  local n = 0
  for _, aff in ipairs(Algedonic.INSANITIES) do
    if ataxia.afflictions[aff] then n = n + 1 end
  end
  return n, ataxia.afflictions.whisperingmadness and 5 or 6
end

-- Rules 3 and 7 below for the prompt heartbeat: what goes first when slickness stands beside asthma or paralysis.
function Algedonic.occultistFirst()
  local a = ataxia.afflictions
  if not a.slickness or a.anorexia or Algedonic.aeonUp() then return nil end
  if a.paralysis and not (a.asthma and a.impatience) then return "paralysis" end
  if a.asthma and a.impatience then return Algedonic.stackOf("kelp") >= 2 and "asthma" or "slickness" end
end

function Algedonic.AntiOccultist()
  local hasAsthma = ataxia.afflictions.asthma
  local hasAeon = Algedonic.aeonUp()
  local hasParalysis = ataxia.afflictions.paralysis
  local hasSlickness = ataxia.afflictions.slickness
  local hasAnorexia = ataxia.afflictions.anorexia
  local hasWhisperingmadness = ataxia.afflictions.whisperingmadness
  local hasImpatience = ataxia.afflictions.impatience
  local hasProne = ataxia.afflictions.prone -- ours; it also read the TARGET's prone until v4.7.560
  local insane, insaneNeed = Algedonic.insanities()
  local kelpStack = Algedonic.stackOf("kelp") or 0

  -- PRIORITY 1: AEON - Must cure asthma to smoke elm (with anorexia up we cannot eat for it)
  if hasAeon and hasAsthma and not heartbeatHolds() then
    Algedonic.Echo("<red>AEON + ASTHMA - Digging for asthma to smoke elm!<white>")
    ataxia_prioAff("asthma")
    return
  end

  -- ENLIGHTEN is near: a box once per 5 s, one piece before it.
  if insane >= insaneNeed - 1 and not (ataxiaTemp.enlightenBoxAt and getEpoch() - ataxiaTemp.enlightenBoxAt < 5) then
    ataxiaTemp.enlightenBoxAt = getEpoch()
    ataxia_boxEcho("ENLIGHTEN: " .. insane .. " OF " .. insaneNeed .. " INSANITIES", "white:a_darkmagenta")
  end

  -- Aeon without asthma: gotAff (ataxia/004) gave the slot to aeon, and nothing below may take it (v4.7.560).
  if hasAeon then return end

  -- PRIORITY 2: Paralysis + Slickness + Prone = stuck, need endure
  if hasProne and hasParalysis and hasSlickness then
    Algedonic.Echo("<yellow>STUCK - Endure + para priority!<white>")
    send("endure")
    if not heartbeatHolds() then ataxia_prioAff("paralysis") end
    return
  end

  -- PRIORITY 3: Asthma lock developing (asthma + slickness + impatience/anorexia)
  if hasAsthma and hasSlickness and (hasImpatience or hasAnorexia) then
    if kelpStack >= 2 then
      Algedonic.Echo("<orange>LOCK DEVELOPING - Digging for asthma!<white>")
      ataxia_prioAff("asthma")
    else
      -- Low kelp, try slickness first
      ataxia_prioAff("slickness")
    end
    return
  end

  -- Anorexia with asthma or slickness, and no lock yet: the prompt heartbeat asks for anorexia, and nothing below can be
  -- eaten (v4.7.560). ENDURE is still worth its send.
  if heartbeatHolds() then
    if hasParalysis and hasSlickness then send("endure") end
    return
  end

  -- PRIORITY 4: whispering madness with three or more insanities, also while asthma is up (v4.7.560). Asthma with
  -- slickness is two of the three lock afflictions: that goes first (rule 5 and ataxia_preLockEscalate).
  if hasWhisperingmadness and insane >= 3 and not hasParalysis and not (hasAsthma and hasSlickness) then
    ataxia_prioAff("whisperingmadness", true)
    return
  end

  -- PRIORITY 5: Asthma alone (blocks smoking elm for aeon cure)
  if hasAsthma and not hasParalysis then
    ataxia_prioAff("asthma", true)
    return
  end

  -- PRIORITY 6: whispering madness with fewer (eaten: lobelia)
  if hasWhisperingmadness and not hasAsthma and not hasParalysis then
    ataxia_prioAff("whisperingmadness", true)
    return
  end

  -- PRIORITY 7: Heavy paralysis spam - enable endure when para + slick
  if hasParalysis and hasSlickness then
    send("endure")
    ataxia_prioAff("paralysis")
    return
  end
end

function Algedonic.AntiWaterlord()
  local hasParalysis = ataxia.afflictions.paralysis
  local hasAsthma = ataxia.afflictions.asthma
  local hasSlickness = ataxia.afflictions.slickness

  -- EMERGENCY: par + ast + sli = full defensive mode
  -- Clear queue (stop attacking), endure for para, shield for safety
  if hasParalysis and hasAsthma and hasSlickness then
    local _ = (ataxia_sendTattoo or send)(ataxia_shieldWaitsForLockBreak() and "endure" or "cq all;endure;touch shield")
    ataxia_prioAff("paralysis")
    return
  end

  -- PRIORITY 1: Haemophilia (ginseng) — prevents severe bleeding for latch kill
  if ataxia.afflictions.haemophilia then
    ataxia_prioAff("haemophilia")
    return
  end

  -- PRIORITY 2: Weariness (kelp) — blocks Purify passive cure
  if ataxia.afflictions.weariness then
    ataxia_prioAff("weariness")
    return
  end

  -- PRIORITY 3: Other ginseng affs (latch components + dangerous)
  local ginsengs = {"nausea", "lethargy", "addiction", "darkshade", "scytherus"}
  for _, aff in ipairs(ginsengs) do
    if ataxia.afflictions[aff] then
      ataxia_prioAff(aff)
      return
    end
  end
end
