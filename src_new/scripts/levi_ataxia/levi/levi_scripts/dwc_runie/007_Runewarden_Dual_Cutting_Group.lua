--[[mudlet
type: script
name: Runewarden Dual Cutting Group
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- RuneWarden
- DWC RUNIE
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Damage plus core venom support on the called target. No solo limb preparation,
-- unscoped health finisher, or claim that the core afflictions constitute a full lock.
-- Sources and pending game checks: .claude/classes/runewarden.md, Group round (`sr`).
-- Reused selectors: dwc/003_Runewarden_Group_Lock.lua:205,233; V3 reader: :123.
-- The class-lock tail of those selectors returns curse names for some classes
-- (:140-153; scripts/_groups.yaml:322). Once the core is covered we reinforce
-- curare/kalmia instead. This round never enters that tail or calls its dispatcher.
ataxiaTemp = ataxiaTemp or {}

-- Decision-log ownership follows the released group rounds. combatQueue may pick
-- parry or chase; keep that as a TAKEN note while the attack owns the final pick.
local wHead, wRoute, wCq
-- The round that runs now: the Dual Cutting one, or Sword and Shield (v4.7.685, below). Both go through `dispatch`.
local NAME, LABEL = "rwdwcGroup_dispatch", "rwdwc"
local function wTop()
  local W = ataxiaWhy
  if not (W and W.live and W.live()) then return nil end
  local ok, top = pcall(function() local s = W.state(); return s.stack[#s.stack] end)
  if ok and top == "pvp" then return W end
  return nil
end

local function wOpen()
  wHead, wRoute, wCq = NAME, nil, nil
  local W = ataxiaWhy
  if not (W and W.on and W.live and W.open) then return end
  pcall(function() if W.on() and not W.live() then W.open("pvp", { press = "other" }) end end)
  if wTop() then
    pcall(function()
      local f = W.state().frames.pvp
      if f and f.pick == wHead then
        wRoute = f.pick
        if f.pickWhy then wHead = wHead .. ": " .. f.pickWhy end
      end
    end)
  end
end

local function echo(text)
  if leviEcho then leviEcho("runie", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

-- `quiet`: recorded in the decision log only (`why` shows it), for a hold that is the normal course of a held key.
local function hold(why, quiet)
  local W = wTop()
  if W then pcall(W.hold, "%s", NAME .. ": " .. why) end
  if not quiet then echo(LABEL .. " group holds: " .. why) end
  return false, why
end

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

local function wPick(r)
  local W = wTop()
  if not W then return end
  pcall(function()
    local text = wHead .. " | " .. r.reason .. " | sends " .. table.concat(r.parts, " / ")
      .. (r.raw and #r.raw > 0 and (" / then " .. table.concat(r.raw, " / ")) or "")
    local f = W.state().frames.pvp
    if wCq then
      W.pick(r.rung, "%s", text)
      W.skip(wCq.name, "TAKEN: %s", tostring(wCq.why))
      wCq = nil
    elseif f and f.pick and f.pick ~= wRoute then
      W.skip(r.rung, "TAKEN: %s", text)
    else
      W.pick(r.rung, "%s", text)
    end
  end)
end

-- THE GROUP TRUELOCK ENGINE (wave B2, 2026-12-17): the venoms are the engine's picks for our piece table
-- (009, rwGroupLock.DWC_SPEC): the missing truelock pieces we give in the engine's order, a live universal route, the
-- target's class blocker. A slot the engine leaves empty (nothing left that we give, the truelock unreachable, no
-- engine loaded) takes the old selector (dwc/003): curare/kalmia once the core is covered. `charges` are the engine's
-- pieces only; 009 charges them when the game runs the DSL or RSL (rwGroupLock.ran), never on the press.
local function engineVenoms(n)
  if not (rwGroupLock and rwGroupLock.venoms and rwGroupLock.DWC_SPEC) then return {}, nil end
  return rwGroupLock.venoms(rwGroupLock.DWC_SPEC, n)
end

local function decide()
  local d, t = runeGroupLock, target
  local w1, w2 = ataxia.getWeapon("weapon1"), ataxia.getWeapon("weapon2")
  local r = { parts = { "wield " .. w1 .. " " .. w2, "wipe " .. w1, "wipe " .. w2 },
    first = {}, second = {}, charges = {} }
  -- hasLocked is only a core-affliction predicate here, never proof of a lock.
  local covered = d.hasLocked()
  local support = "core covered: reinforce paralysis/asthma while dealing damage"
  if not covered then
    for _, aff in ipairs({ "asthma", "slickness", "anorexia", "paralysis" }) do
      if not d.hasAff(aff) then support = "support: target lacks " .. aff; break end
    end
  end
  local shield = d.hasAff("shield") or (tAffs and tAffs.shield)
  local rebound = d.hasAff("rebounding") or (tAffs and tAffs.rebounding)
  local slots = (shield or rebound) and 1 or 2
  local picks, plan = engineVenoms(slots)
  local chosen = {}
  for _, p in ipairs(picks) do
    chosen[#chosen + 1] = p.venom
    r.charges[#r.charges + 1] = p.aff
  end
  if #picks > 0 then
    local gives = {}
    for _, p in ipairs(picks) do gives[#gives + 1] = p.aff end
    support = "group lock (" .. tostring(plan and plan.level) .. "): gives " .. table.concat(gives, "+")
  elseif plan and plan.prefer == "damage" then
    support = support .. "; group lock: " .. tostring(plan.preferWhy)
  end
  r.plan = plan
  if shield or rebound then
    local venom = chosen[1] or (covered and "kalmia" or d.selectRSLVenom())
    r.rung = shield and "rung 1 shield" or "rung 2 rebounding"
    r.reason = "razeslash strips the tracked defence; " .. support .. "; venom " .. venom
    r.parts[#r.parts + 1] = "rsl " .. t .. " " .. venom
    -- The raze triggers do not increment hitCount. The only slash is hit 1,
    -- so 008_Slash_nolimb reads envenomList, not envenomListTwo.
    r.first = { venom }
  else
    local v1, v2 = chosen[1], chosen[2]
    if not v1 then
      if covered then v1, v2 = "curare", "kalmia" else v1, v2 = d.selectVenoms() end
    elseif not v2 then
      -- One engine pick: the other blade reinforces the old pair, never the same venom twice.
      v2 = (v1 ~= "curare") and "curare" or "kalmia"
    end
    r.rung = "rung 3 doubleslash"
    r.reason = "damage on the called target; " .. support .. "; venoms " .. v1 .. "/" .. v2
    r.parts[#r.parts + 1] = "dsl " .. t .. " " .. v1 .. " " .. v2
    r.first, r.second = { v1 }, { v2 }
  end
  r.main = r.parts[#r.parts]
  return r
end

-- SWORD AND SHIELD (v4.7.685, rebuilt in v4.7.688): the decision is 008, rwsnb.decide. This file has the one path for both.
-- A round `r`: parts = queue entries in order; first, second = the venom lists of the hit triggers; and, from 008 only,
-- raw = commands sent after the queue, when the attack has taken our balance (SHIELDSTRIKE LOW and CLUB cost none then);
-- skips = reasons for the decision log; warn = one more echo; onSent = the bookkeeping of what went out.
-- `through`: what the spec does while we are paralysed. It returns the queue type to use, or nil and the reason.
-- Did the first line of this round leave? `serial` is ataxiaTemp.sendSerial read before it. The round shim says ""
-- for a line it dropped in a slowed round's gap; the send wrapper raises the serial for every line that leaves (only
-- where the wrapper is installed: ataxia_sendWrapped).
local function firstLeftWhy(serial)
  local T = ataxiaTemp or {}
  if T.roundSend and T.roundSend.lastDelivered == "" then return "a slowed round went out inside its gap (ataxia/003)" end
  if ataxia_sendWrapped and (tonumber(T.sendSerial) or 0) <= serial then
    return "the send wrapper dropped it (misc_scripts/031: a repeated round, the prone-shield hold, a trait filter)"
  end
  return nil
end
local function firstLeft(serial) return firstLeftWhy(serial) == nil end

-- THE ROUND IN FLIGHT (v4.7.800). The guards read the balance that GMCP gave last, and it drops only when the round we sent
-- has run: about 0.24 s later (OURS, 2026-12-21_135420_Titonus.log). A second press in that gap sent the whole round again.
-- At 14:00:31.468 it put a second ENGAGE in the equilibrium queue, and the combination waited 1.59 s with balance up; at
-- 37.006 the first round ran with the venom list of the second. So a press on the SAME target waits until the balance
-- drops (the balance hold then takes over) or IN_FLIGHT s pass. A new target goes at once. Only a round that left sets it.
local IN_FLIGHT = 0.5
local function inFlight()
  local f = ataxiaTemp and ataxiaTemp.rwInFlight
  local age = f and f.who == target and getEpoch() - f.at
  return age and age >= 0 and age < IN_FLIGHT + (f.ahead or 0) and age or nil
end

-- THE PRESS BEFORE THE BALANCE (v4.7.826; the Magi has had it since 2026-12-02, mage/004 queueAhead). A round went out only when the
-- "1" was here: the press came 0.02 to 0.18 s after the balance and the game ran it 0.09 to 0.35 s after the press, 0.29 s of every
-- 2.3 s round in 15 rounds (OURS, 2026-12-22_175548_Minkai.log). The game's `free` queue runs a waiting round in the moment of the
-- recovery. So a press in the last rwQueueAhead s queues it (`lua rwQueueAhead = 0` switches it off). Not earlier: the venom would be an old choice. Returns the seconds left
-- when this press may queue ahead, else nil and the reason. NOT ahead, because they are sent beside the attack and need its
-- balance to be spent, or need an answer on it: a full ferocity (SHIELDSTRIKE LOW), a broken leg (IMPALE and CLUB), a BISECT.
-- Nor while something else waits for the same balance, because our `queue addclearfull` wipes every held command: a lock breaker, a
-- cure, a shield or a TUMBLE that he typed (ataxia_queueHoldsOther), or the STAND, PARRY and pickup of combatQueue (dispatch, below).
rwQueueAhead = rwQueueAhead or 0.4
local function aheadLeft(spec)
  if not (tonumber(rwQueueAhead) and rwQueueAhead > 0) then return nil, "rwQueueAhead is off" end
  local left = ataxia_recoveryLeft and ataxia_recoveryLeft()
  if not left then return nil, "the time of the recovery is not known (CONFIG SEEBALANCES)" end
  if left > rwQueueAhead then return nil, string.format("%.1f s to go", left) end
  if ataxia.afflictions and ataxia.afflictions.paralysis then return nil, "we are paralysed" end
  local breaking = attemptedLockBreak or (ataxia_needLockBreak and ataxia_needLockBreak())
    or (ataxia_needPreLockCure and ataxia_needPreLockCure())
  if breaking and not (ataxiaTemp and ataxiaTemp.activeCureUsed) then return nil, "the lock breaker has the next balance" end
  local other = ataxia_queueHoldsOther and ataxia_queueHoldsOther()
  if other then return nil, "'" .. other .. "' waits for the balance" end
  if spec == "Sword and Shield" then
    if rw2h.hasAff("impaled") or rw2h.legBroken() then return nil, "the next round is an impale or a disembowel" end
    if rwsnb.ferocityFull() then return nil, "ferocity is full: the shieldstrike goes with the balance" end
    if not rwsnb.bisectHeld(false) then return nil, "the next round is a bisect" end
  end
  return math.max(left, 0)
end

-- A NEW TARGET ON THE GROUP KEY (v4.7.800). ataxia/016 assumes rebounding on each new target, which is right for a duel. The
-- maintainer, 2026-11-10: "In group (sr, srd) we should not start out with flaying, we should just hit" (serpent/002 has done
-- so since). 3 of our 4 opening rounds in 2026-12-21_135420_Titonus.log razed nothing. So the first group round at a target
-- drops the assumption, unless a line showed an aura or a shield on him since he became the target ("tar afflicted", below).
-- With an aura up, the first hit rebounds once and that line teaches it (trigger 274). The solo keys keep the assumption.
local function dropAssumedAura()
  local f = ataxiaTemp and ataxiaTemp.rwFresh
  if not (f and f.who == target and tAffs) then return end
  local W = wTop()
  if W and tAffs.rebounding and not f.seen.rebounding then
    pcall(W.skip, "raze", "%s", "rebounding on " .. tostring(target) .. " is only assumed (new target): the group round hits")
  end
  for _, aff in ipairs({ "rebounding", "shield" }) do
    if not f.seen[aff] then tAffs[aff] = false end
  end
end

local function dispatch(spec, decide, self, through)
  wOpen()
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if cls ~= "Runewarden" then return hold("class is " .. tostring(cls) .. ", requires Runewarden") end
  if not (ataxia and ataxia.vitals and ataxia.vitals.knight == spec) then
    return hold("requires " .. spec .. " spec")
  end
  if not target or target == "" then return hold("no target set") end
  if ataxia.afflictions and ataxia.afflictions.aeon then return hold("in aeon") end
  local v = gmcp.Char.Vitals or {}
  local ahead
  if v.bal ~= "1" or v.eq ~= "1" then
    local why
    ahead, why = aheadLeft(spec)
    -- Not said: it is the normal state between two of our rounds (80 such rows in the minute of 14:00:10, OURS,
    -- 2026-12-21_135420_Titonus.log). `why` shows it.
    if not ahead then
      return hold("balance " .. tostring(v.bal) .. ", equilibrium " .. tostring(v.eq) .. " (both must be 1; not queued ahead: " .. why .. ")", true)
    end
  end
  -- No round at a corpse: 8 useless rounds in one skirmish (OURS, 2026-12-21_135420_Titonus.log), and the refused run line
  -- charged the engine. The mark is every class's (trigger 401 -> shikudo.markDead, 6 s; a starburst or his return ends it).
  -- We hold and do not choose another target. Said once a death.
  if shikudo and shikudo.targetUsable then
    local ok, why = shikudo.targetUsable(target, true)
    if not ok and why == "dead" then
      local dead = ataxiaTemp.targetDead
      local said = ataxiaTemp.rwDeadSaid == dead
      ataxiaTemp.rwDeadSaid = dead
      return hold(target .. " is dead", said)
    end
  end
  local flying = inFlight()
  if flying then return hold(string.format("our round of %.2f s ago is on its way (%s)", flying, target), true) end
  if not (ataxia.playersHere and table.contains(ataxia.playersHere, target)) then
    return hold(tostring(target) .. " is not in ataxia.playersHere")
  end
  local gone = ownAttack and ownAttack.goneHolds and ownAttack.goneHolds()
  if gone then return hold(string.format("the game could not see %s: the next try in %.1f s", target, gone), true) end
  if reboundHold and reboundHold.gate(self) then
    return hold("rebound hold: waiting for our rebounding to drop")
  end
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    if ataxia_proneShieldHeldSay then ataxia_proneShieldHeldSay("the Runewarden " .. LABEL .. " group round") end
    return hold("prone-shield hold: the whole round waits")
  end

  local before, mark = target, wMark()
  local pre = combatQueue and combatQueue() or ""
  wNoteCq(mark)
  if tdeliverance == true or target ~= before then
    return hold("Deliverance or target change after combatQueue: " .. tostring(before) .. " -> " .. tostring(target))
  end
  -- Off balance the game would HOLD these, and the round's `queue addclearfull` would wipe them (the review of v4.7.826): both wait.
  if ahead and pre ~= "" then return hold("not queued ahead: " .. pre .. " goes with the balance", true) end
  -- Preserve combatQueue's commands before holding, as in psion/002:400-407.
  -- Duality, Razeslash and Envenom say Useable paralysed: No (ABADMIN 523:19, 534:15, 539:15).
  local qtype, dedicated = "free", false
  if ataxia.afflictions and ataxia.afflictions.paralysis then
    local way, why
    if through then way, why = through() end
    if not way then
      local sep = ataxia.settings and ataxia.settings.separator or ";"
      if sep ~= "" and pre:sub(-#sep) == sep then pre = pre:sub(1, -#sep - 1) end
      if pre ~= "" then send(pre) end
      return hold("we are paralysed" .. (why and (", and " .. why) or "") .. "; combatQueue commands sent: " .. (pre ~= "" and pre or "none"))
    end
    qtype, dedicated = way, true
  end
  local d = runeGroupLock
  if not (d and d.hasAff and d.hasLocked and d.selectVenoms and d.selectRSLVenom and ataxia.getWeapon)
      or (affConfigV3 and affConfigV3.enabled and not haveAffV3) then
    return hold("required weapon or Runewarden venom/V3 helper is not loaded")
  end

  dropAssumedAura()
  local r = decide(dedicated)
  if dedicated then
    table.insert(r.parts, 1, "dedication")
    r.reason = "DEDICATION through our paralysis; " .. r.reason
  end
  local raw = r.raw or {}
  -- Do not let a configured weapon or separator turn one queue entry into a chain.
  local sep = ataxia.settings and ataxia.settings.separator or ";"
  for _, list in ipairs({ r.parts, raw }) do
    for _, part in ipairs(list) do
      if part:find(";", 1, true) or part:find("::", 1, true) or part:find("[\r\n]")
          or (sep ~= "" and part:find(sep, 1, true)) then
        return hold("a round command contains a separator: check weapon configuration")
      end
    end
  end
  local W = wTop()
  for _, skip in ipairs(W and r.skips or {}) do pcall(W.skip, skip[1], "%s", skip[2]) end
  wPick(r)
  -- Same raw combatQueue prefix handling as the released group rounds.
  if sep ~= "" and pre:sub(-#sep) == sep then pre = pre:sub(1, -#sep - 1) end
  if pre ~= "" then send(pre) end
  -- The `queue add` parts go only when the first line LEFT (the review of wave B2, F1). Under retardation the round shim
  -- drops a line inside its 1.2 s slow gap (ataxia/003, lastDelivered ""), and the send wrapper drops a repeated round
  -- (misc_scripts/031, no sendSerial rise): the `queue add` lines would still go, and each such press queued another
  -- stale DSL behind the one that waits. The venom lists change only for a round that left.
  local serial = (ataxiaTemp and ataxiaTemp.sendSerial) or 0
  local rsend = ataxiaTemp and ataxiaTemp.roundSend
  if rsend then rsend.lastDelivered = nil end
  for i, part in ipairs(r.parts) do
    send((i == 1 and "queue addclearfull " or "queue add ") .. qtype .. " " .. part)
    if i == 1 and not firstLeft(serial) then return hold("the round's first line did not leave (" .. firstLeftWhy(serial) .. "): the round queued before stands, and this one sends nothing more") end
  end
  if ataxiaTemp then
    ataxiaTemp.rwInFlight, ataxiaTemp.rwFresh = { who = target, at = getEpoch(), ahead = ahead }, nil
    -- 009, rwGroupLock.roundRan: a round queued ahead sends its raw commands when the game runs it.
    ataxiaTemp.rwRound = { who = target, main = r.parts[#r.parts]:lower(), after = ahead and raw or nil,
      engage = r.engage, untargeted = r.untargeted }
  end
  envenomList, envenomListTwo = r.first, r.second
  if not ahead then for _, part in ipairs(raw) do send(part) end end
  if r.onSent then r.onSent() end
  -- The engine's pieces of this round wait for the game's run line of its attack (009, rwGroupLock.ran). A round with
  -- none clears the record: the round it replaced charges nothing.
  if rwGroupLock and rwGroupLock.expect then rwGroupLock.expect(r.main, r.charges or {}) end
  -- Only a change is said (v4.7.702); the warning below prints every time.
  if ataxia_echoOnChange then ataxia_echoOnChange("rwgroup:round", r.rung .. " | " .. r.reason, function(t) echo(t) end) else echo(r.rung .. " | " .. r.reason) end
  if r.warn then echo(r.warn) end
  return true, r.reason
end

function rwdwcGroup_dispatch()
  NAME, LABEL = "rwdwcGroup_dispatch", "rwdwc"
  return dispatch("Dual Cutting", decide, rwdwcGroup_dispatch)
end

function rwsnbGroup_dispatch()
  NAME, LABEL = "rwsnbGroup_dispatch", "rwsnb"
  if not (rwsnb and rwsnb.decide and rw2h and rw2h.hasAff and rw2h.legBroken and rw2h.healthKnown) then
    wOpen()
    return hold("a helper is not loaded (dwc_runie/008 or rw_2h/001)")
  end
  return dispatch("Sword and Shield", rwsnb.decide, rwsnbGroup_dispatch, rwsnb.throughParalysis)
end

-- What a new target ends (switchTarget, ataxia/016, clears the game's queue and orders the falcon passive): the round in
-- flight, and the ENGAGE and the FALCON SLAY that wait for their answers. Also for the same name chosen again after another one.
function rwGroup_onTargetChanged()
  local T = ataxiaTemp
  if not T then return end
  T.rwInFlight, T.rwFalcon, T.rwRound = nil, nil, nil
  if T.rwsnb then T.rwsnb.engage = nil end
  T.rwFresh = { who = target, seen = {} }   -- dropAssumedAura, above; ends with the first round that leaves
end

-- A round queued ahead still waits and will not run: the next press may send another one, and what this one would have done (ENGAGE,
-- TARGET NOTHING) was not done.
local function forgetAhead()
  local T = ataxiaTemp
  local w = T and T.rwRound
  if not (w and w.after) then return false end
  if T.rwsnb and w.engage then T.rwsnb.engage = nil end
  if T.rwsnb and w.untargeted then T.rwsnb.untargeted = nil end
  T.rwInFlight, T.rwRound = nil, nil
  return true
end

--- A lock breaker goes out now (ataxia_breakLock): the game runs one list in the order of addition, so our waiting round would take
--- the balance and the breaker would wait a whole round more. It leaves the queue. True when one was taken out.
--- Only a round that can still wait (inFlight), and never the move of the leave key, which waits in the same queue (misc_scripts/055):
--- another clear can have wiped our round, and no line ends its record then.
function rwGroup_yieldAhead()
  local waits = inFlight()
  if not forgetAhead() then return false, "no round queued ahead" end
  if not waits then return false, "the record is old" end
  if ataxia_leaving and ataxia_leaving() then return false, "the leave key's move owns the queue" end
  send("clearqueue free", false)
  echo(LABEL .. " group: the waiting round leaves the queue, the lock breaker takes the balance")
  return true
end

-- "tar afflicted" (ataxia/017): a line showed the new target's rebounding or shield.
function rwGroup_onTargetAfflicted(added)
  -- A round queued ahead still waits and his shield went up: the next press may replace it (queue addclearfull) with the raze.
  local w = ataxiaTemp and ataxiaTemp.rwRound
  if w and w.after and w.who == target then
    for _, aff in pairs(type(added) == "table" and added or { added }) do
      if aff == "rebounding" or aff == "shield" then forgetAhead() end
    end
  end
  local f = ataxiaTemp and ataxiaTemp.rwFresh
  if not f or f.who ~= target then return end
  for _, aff in pairs(type(added) == "table" and added or { added }) do
    if aff == "rebounding" or aff == "shield" then f.seen[aff] = true end
  end
end

if registerAnonymousEventHandler then
  if ataxiaTemp.rwGroupTargetH and killAnonymousEventHandler then killAnonymousEventHandler(ataxiaTemp.rwGroupTargetH) end
  ataxiaTemp.rwGroupTargetH = registerAnonymousEventHandler("changed target", function() rwGroup_onTargetChanged() end)
  if ataxiaTemp.rwGroupAffH and killAnonymousEventHandler then killAnonymousEventHandler(ataxiaTemp.rwGroupAffH) end
  ataxiaTemp.rwGroupAffH = registerAnonymousEventHandler("tar afflicted", function(_, added) rwGroup_onTargetAfflicted(added) end)
end
