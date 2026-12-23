--[[mudlet
type: script
name: Bard Group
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

-- THE BARD'S GROUP ROUND (`sr`) on the group truelock engine (wave B1 of docs/plans/all-classes-adaptive.md; the
-- engine: ataxia/012, .claude/projects/group-lock/README.md). In a group the truelock comes first, damage second (R1).
-- Entry: bard_groupDispatch(). Each round:
--   1. a target shield: `blade punctuate <t> nomos` (nomos breaks the shield, punctuate the aura: one action);
--   2. the finisher: RECITE ENDBRINGER on a truelock, or a wanted FINALE (bard.specialRound, bard/001);
--   3. the engine's picks (bard.GROUP_SPEC): one blade move and one refrain, each giving a missing piece where it can
--      (a refrain rides any move: REFRAIN 3172, "the refrain hits before the bladedance attack");
--   4. no piece left: damage (flick until earworm is tracked, then the torso jab) with the refrain picker.
-- The round is ONE queue entry (the round shim, ataxia/003 ataxia_roundDeliver). The engine's pieces are charged when
-- the GAME RUNS the round (its run line, clean-up/001 -> bard.groupRan), never on the key press: a held key sends the
-- round again and again while balance is up, and only the game's line says it went (.claude/AGENTS.md, "Round history
-- moves when the GAME RUNS the round"). Facts and limits: .claude/classes/bard.md, "Group round (`sr`)".

ataxiaTemp = ataxiaTemp or {}

local ROUTE = "bard_groupDispatch"
local wHead, wCq

-- Match the released group rounds: preserve the alias route's reason, and move a
-- combatQueue pick to a TAKEN skip when the attack becomes the round's pick.
-- Log faults must not alter the round, including a failed state/live lookup.
local function wTop()
  local W = ataxiaWhy
  if not W then return nil end
  local ok, active = pcall(function()
    local s = W.state()
    return W.live() and s.stack[#s.stack] == "pvp"
  end)
  if ok and active then return W end
  return nil
end

local function wOpen()
  wHead, wCq = ROUTE, nil
  local W = ataxiaWhy
  if not W then return end
  pcall(function()
    if W.on() and not W.live() then W.open("pvp", { press = "other" }) end
    if wTop() then
      local f = W.state().frames.pvp
      if f and f.pick == ROUTE and f.pickWhy then wHead = ROUTE .. ": " .. f.pickWhy end
    end
  end)
end

local function wSkip(name, why)
  local W = wTop()
  if W then pcall(W.skip, name, "%s", why) end
end

local function wMark()
  local W = wTop()
  if W then
    local ok, f = pcall(function() return W.state().frames.pvp end)
    if ok and f then return { pick = f.pick, why = f.pickWhy } end
  end
  return nil
end

local function wNoteCq(mark)
  local W = wTop()
  if W and mark then
    pcall(function()
      local f = W.state().frames.pvp
      if f and f.pick and (f.pick ~= mark.pick or f.pickWhy ~= mark.why) then
        wCq = { name = f.pick, why = f.pickWhy }
      end
    end)
  end
end

local function wPick(r)
  local W = wTop()
  if W then
    pcall(function()
      local text = wHead .. " | " .. r.reason .. " | sends " .. table.concat(r.parts, " / ")
      local f = W.state().frames.pvp
      if wCq then
        W.pick(r.rung, "%s", text)
        W.skip(wCq.name, "TAKEN: %s", tostring(wCq.why))
      elseif f and f.pick and f.pick ~= ROUTE then
        W.skip(r.rung, "TAKEN: %s", text)
      else
        W.pick(r.rung, "%s", text)
      end
    end)
  end
end

local function echo(text)
  if leviEcho then leviEcho("bard", text) elseif ataxiaEcho then ataxiaEcho(text) end
end

local function hold(reason)
  local W = wTop()
  if W then pcall(W.hold, "%s: %s", ROUTE, reason) end
  -- Said when it changes (a held key repeats nothing, v4.7.702), never silent.
  if ataxia_echoOnChange then
    ataxia_echoOnChange("bardgroup:hold", "Group round held: " .. reason, function(t) echo(t) end)
  else
    echo("Group round held: " .. reason)
  end
  return nil, reason
end

bard = bard or {}

-- ---------------------------------------------------------------------------------------------
-- THE PIECE TABLE (the engine's spec). kind "refrain": a song that rides the round's blade move (the song's own record,
-- "When refrained: gives ...", kb/combat/bard-composition.md). kind "move": a blade move gives it from our dance position,
-- read at the press by bard.bladeAff (HIGHSUN 3165, JAB 3150; bard.BLADE_AFFS), or for the Sunset by the prepped parts
-- (SUNSET 3161: the head and the adjacent arm one hit from a break; the head tonal gives impatience, the head break
-- stupidity, the arm tonal slickness). One round carries ONE move and ONE refrain, so every piece costs the round:
-- BASE 2.20 s of balance (kb/classes/abadmin.json: HIGHSUN 3165 and SUNSET 3161 2.20, JAB 3150 and FLICK 3211 2.10).
-- The costs are equal on purpose: the engine's own order (G.PIECES, impatience first) decides.
-- ---------------------------------------------------------------------------------------------
local ROUND_COST = 2.2

-- The moves that can give an affliction, in the order tried. A HIGHSUN at a broken part is not used (bard.BROKEN_KEY,
-- bard/001). The jab at an arm gives clumsiness from the side and weariness from the back (JAB 3150).
bard.GROUP_MOVES = {
  paralysis    = { { "highsun", "head" }, { "highsun", "left arm" }, { "highsun", "right arm" } },
  asthma       = { { "jab", "torso" } },
  anorexia     = { { "jab", "torso" } },
  weariness    = { { "highsun", "left arm" }, { "highsun", "right arm" }, { "jab", "left arm" }, { "jab", "right arm" } },
  haemophilia  = { { "highsun", "left arm" }, { "highsun", "right arm" } },
  recklessness = { { "highsun", "head" } },
  confusion    = { { "highsun", "head" } },
  addiction    = { { "highsun", "head" } },
  nausea       = { { "jab", "torso" } },
}

-- The move (and its limb word) that gives `aff` now, or nil.
function bard.groupMoveFor(aff)
  if aff == "impatience" or aff == "stupidity" then
    if bard._preppedHead and bard._preppedLeftArm then return "sunset", "left" end
    if bard._preppedHead and bard._preppedRightArm then return "sunset", "right" end
    return nil
  end
  for _, mv in ipairs(bard.GROUP_MOVES[aff] or {}) do
    local key = bard.BROKEN_KEY and bard.BROKEN_KEY[mv[2]]
    local broken = key and tAffs and tAffs[key]
    if not (mv[1] == "highsun" and broken) and bard.bladeAff(mv[1], mv[2]) == aff then return mv[1], mv[2] end
  end
  return nil
end

local function moveNeeds(aff)
  return function()
    if bard.groupMoveFor(aff) then return true end
    if aff == "impatience" or aff == "stupidity" then
      return false, "the Sunset needs the head and an adjacent arm one hit from a break"
    end
    return false, "no blade move gives " .. aff .. " from the " .. bard.position()
  end
end
local function refrainPiece(song, src) return { kind = "refrain", cmd = song, clock = "bal", cost = ROUND_COST, src = src } end
local function movePiece(aff, src)
  return { kind = "move", cmd = aff, clock = "bal", cost = ROUND_COST, needs = moveNeeds(aff), src = src }
end

bard.GROUP_SPEC = {
  class = "Bard", slots = 2,
  pieces = {
    -- The truelock pieces.
    impatience = movePiece("impatience", "SUNSET 3161, the head tonal"),
    paralysis  = refrainPiece("paean", "PAEAN 3170 refrain; HIGHSUN 3165 from the back gives it too"),
    asthma     = refrainPiece("ode", "ODE 3182 refrain; JAB 3150 torso from the side gives it too"),
    slickness  = refrainPiece("ghazal", "GHAZAL 3183 refrain; the Sunset's arm tonal too"),
    anorexia   = movePiece("anorexia", "JAB 3150 torso from the back (no refrain gives it)"),
    -- The class blockers getLockingAffliction("name") can name (G.BLOCKERS); voyria is our gap (no ability gives it).
    weariness    = movePiece("weariness", "HIGHSUN 3165 arm front (second) or side (first); JAB 3150 arm from the back"),
    haemophilia  = movePiece("haemophilia", "HIGHSUN 3165 arm from the front (third)"),
    recklessness = movePiece("recklessness", "HIGHSUN 3165 head from the front (third)"),
    confusion    = movePiece("confusion", "HIGHSUN 3165 head from the side (third)"),
    stupidity    = movePiece("stupidity", "SUNSET 3161, the head break"),
  },
  -- The ginseng buffer of the darkshade route (G.UNIVERSAL). No ability of ours gives darkshade, so the engine never
  -- offers the route (G.routes: no key and no handaxe); listed so the route lights the day a key exists.
  universal = {
    addiction = refrainPiece("gusheh", "GUSHEH 3176 refrain"),
    lethargy  = refrainPiece("elegy", "ELEGY 3184 refrain"),
    nausea    = movePiece("nausea", "JAB 3150 torso from the front"),
  },
  -- R4 (a thrown venom fills only a gap): our gap is voyria (kb/classes/venom-gaps.md), and no voyria route is live
  -- (no sip blocker). Which classes throw a handaxe is live check 297.
  handaxe = false,
}

-- ---------------------------------------------------------------------------------------------
-- THE CHARGE ON THE GAME'S LINE. A round that went out keeps the engine pieces it carries PENDING; the game's run line
-- of that round (clean-up/001: "[System]: Running queued <q> command: <cmd>", the alias name or the command) charges
-- them (ataxiaGroupLock.charge), once. A newer round replaces the pending one, as the game's ADDCLEARFULL replaced the
-- queued one: its pieces go uncharged. With no run line ever (CONFIG SHOWQUEUEALERTS OFF) nothing is charged, so a
-- piece that never lands cannot rest; that is said once, after GROUP_UNRAN_SAY such rounds.
-- ---------------------------------------------------------------------------------------------
bard.GROUP_UNRAN_SAY = 3

local function pend(main, charges)
  ataxiaTemp = ataxiaTemp or {}
  local T = ataxiaTemp
  local key = main:lower()
  local P = T.bardGroupPending
  if P and P.main == key and P.target == tostring(target):lower() then return end -- the same round, still queued
  if P then
    T.bardGroupUnran = (T.bardGroupUnran or 0) + 1
    local seen = T.bardGroupRunSeen == tostring(target):lower()
    if T.bardGroupUnran >= bard.GROUP_UNRAN_SAY and not T.bardGroupUnranSaid and not seen then
      T.bardGroupUnranSaid = true
      local raw = ataxia_roundMode and ataxia_roundMode() ~= "alias"
      local msg = "No run line came for " .. T.bardGroupUnran .. " group rounds, so the group lock counted none of"
        .. " their pieces (a piece that never lands cannot rest). The game shows the lines with CONFIG SHOWQUEUEALERTS ON."
        .. (raw and " (Round delivery is raw here: each part is its own queue entry, and the blade's own run line counts.)" or "")
      if leviEcho then leviEcho("bard", msg) elseif ataxiaEcho then ataxiaEcho(msg) end
    end
  end
  if #charges == 0 then
    T.bardGroupPending = nil
  else
    T.bardGroupPending = { main = key, charges = charges, target = tostring(target):lower(),
                           at = (getEpoch and getEpoch()) or os.time() }
  end
end

--- The game ran a queued command (clean-up/001). When it is our pending group round (the alias that holds it, or the
--- round itself), its engine pieces are charged now. Returns true when it charged.
function bard.groupRan(cmd)
  local T = ataxiaTemp
  local P = T and T.bardGroupPending
  if not P or type(cmd) ~= "string" then return false end
  local low = cmd:lower():match("^%s*(.-)%s*$")
  local rs = T.roundSend
  local a = rs and rs.aliases and rs.aliases[low]
  local text = (a and type(a.text) == "string") and a.text:lower() or low
  if not text:find(P.main, 1, true) then return false end
  T.bardGroupPending = nil
  -- Per target: the said-once line may come again on the next target (the tier-1 review of 3c96cba22, F5).
  T.bardGroupRunSeen, T.bardGroupUnran = tostring(target):lower(), 0
  -- A round that ran on a target we left charges nothing (the engine's streaks belong to the current target).
  if P.target ~= tostring(target):lower() then return false end
  if not (ataxiaGroupLock and ataxiaGroupLock.charge) then return false end
  for _, aff in ipairs(P.charges) do ataxiaGroupLock.charge(aff) end
  return true
end

-- ---------------------------------------------------------------------------------------------
-- THE ROUND
-- ---------------------------------------------------------------------------------------------

-- The damage move: flick until earworm is tracked, then the torso jab.
local function damageMove(t)
  if not bard.hasAff("earworm") then
    return "flick", nil, "blade flick " .. t .. " ",
      "earworm missing: flick deals damage and seeks earworm as the dance reaches side or back"
  end
  return "jab", "torso", "blade jab " .. t .. " torso ",
    "earworm tracked: torso jab for damage and positional support afflictions"
end

-- What the move gives by itself (the refrain never repeats it), and the one affliction the refrain picker skips.
local function moveGives(move, limb)
  if move == "sunset" then return { impatience = true, stupidity = true, slickness = true }, "slickness" end
  local a = bard.bladeAff and bard.bladeAff(move, limb) or nil
  if a then return { [a] = true }, a end
  return {}, nil
end

local function groupPlan()
  if not (ataxiaGroupLock and ataxiaGroupLock.pick) then return nil, "the group lock engine is not loaded" end
  local ok, plan = pcall(ataxiaGroupLock.pick, bard.GROUP_SPEC)
  if not ok or type(plan) ~= "table" then return nil, "the group lock engine failed (" .. tostring(plan) .. ")" end
  return plan
end

--- The engine's picks as one blade move and one refrain. Returns the move pick { aff, move, limb } or nil, the refrain
--- pick { aff, song } or nil, and the move's own afflictions (gives) when the move is known.
function bard.groupAssign(plan)
  local picks = {}
  for _, pk in ipairs(plan and plan.picks or {}) do
    if pk.entry and not pk.entry.handaxe then picks[#picks + 1] = pk end
  end
  local function refrainBesides(gives, other)
    for _, pk in ipairs(picks) do
      if pk.entry.kind == "refrain" and not gives[pk.aff] and pk.aff ~= other then
        return { aff = pk.aff, song = pk.entry.cmd }
      end
    end
    return nil
  end
  -- The move slot for the first pick only a move gives (`onlyPieces`: a truelock piece, such as anorexia or impatience;
  -- else any, such as a class blocker), when a move gives it now; the refrain then the first refrain pick the move does
  -- not give itself.
  local function moveOnly(onlyPieces)
    for _, pk in ipairs(picks) do
      if pk.entry.kind == "move" and (pk.kind == "piece" or not onlyPieces) then
        local m, l = bard.groupMoveFor(pk.aff)
        if m then
          local mv = { aff = pk.aff, move = m, limb = l }
          return mv, refrainBesides(moveGives(m, l), pk.aff)
        end
      end
    end
    return nil
  end
  -- 1. A truelock piece only a move gives.
  local mv, rf = moveOnly(true)
  if mv then return mv, rf end
  -- 2. A refrain piece our position gives by the move (paralysis by a back highsun, asthma by a side torso jab), with
  --    ANOTHER piece in the refrain, so one round gives two truelock pieces.
  for _, pk in ipairs(picks) do
    local m, l = bard.groupMoveFor(pk.aff)
    if m and pk.entry.kind == "refrain" then
      local other = refrainBesides(moveGives(m, l), pk.aff)
      if other then return { aff = pk.aff, move = m, limb = l }, other end
    end
  end
  -- 3. A class blocker (or a buffer piece) only a move gives, after the truelock pieces (the engine's order).
  mv, rf = moveOnly(false)
  if mv then return mv, rf end
  -- 4. Only one piece is there to give: the refrain carries it, and the damage move goes.
  return nil, refrainBesides({}, nil)
end

local function decide(t, plan)
  local function parts(main) return { "wield left lyre", "wield right rapier", main } end
  if bard.hasShield() then
    local main = "blade punctuate " .. t .. " nomos"
    return { target = t, rung = "rung 1 punctuate (shield)", refrain = "nomos", main = main, charges = {},
             reason = "target shield: nomos breaks it and punctuate the aura, one action", parts = parts(main) }
  end
  wSkip("rung 1 punctuate (shield)", "no target shield")
  local mv, rf
  if plan and plan.prefer ~= "damage" then mv, rf = bard.groupAssign(plan) end
  local charges = {}
  local move, limb, text, why
  if mv then
    move, limb = mv.move, mv.limb
    text = "blade " .. move .. " " .. t .. " " .. limb .. " "
    why = move .. " " .. limb .. " gives " .. mv.aff .. " from the " .. bard.position()
    charges[#charges + 1] = mv.aff
  else
    move, limb, text, why = damageMove(t)
  end
  local gives, skip = moveGives(move, limb)
  local refrain, rung, rwhy
  if bard.hasRebounding() then
    refrain, rung = "nomos", "rung 2 nomos (rebounding)"
    rwhy = "target rebounding: the nomos refrain breaks the aura before the " .. move .. " lands"
  else
    wSkip("rung 2 nomos (rebounding)", "no target rebounding")
    -- The damage move can give the refrain pick's affliction itself: then the engine's next refrain pick.
    if rf and gives[rf.aff] then
      rf = nil
      for _, pk in ipairs(plan and plan.picks or {}) do
        if pk.entry and pk.entry.kind == "refrain" and not gives[pk.aff] and not (mv and mv.aff == pk.aff) then
          rf = { aff = pk.aff, song = pk.entry.cmd }
          break
        end
      end
    end
    if rf then
      refrain = rf.song
      rwhy = "the refrain " .. refrain .. " gives " .. rf.aff
      charges[#charges + 1] = rf.aff
    else
      refrain = bard.selectRefrain(skip)
      rwhy = "the shared refrain picker chose " .. refrain
    end
    rung = (#charges > 0) and "rung 3 lock" or "rung 4 damage"
  end
  local main = text .. refrain
  local lockWhy = plan and plan.line or "the group lock engine gave no plan"
  return { target = t, rung = rung, refrain = refrain, main = main, charges = charges,
           reason = why .. "; " .. rwhy .. " | " .. lockWhy, parts = parts(main) }
end

-- Send the combatQueue prefix alone (a hold after it keeps its stand, parry or shield).
local function sendPrefix(pre)
  local sep = (ataxia and ataxia.settings and ataxia.settings.separator) or ";"
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  local p = pre
  if p:sub(-#sep) == sep then p = p:sub(1, -#sep - 1) end
  if p ~= "" then send(p) end
end

function bard_groupDispatch()
  wOpen()
  -- Both Sagas and Woe use Bladedance and Composition. No variant-specific action.
  local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if cls ~= "Bard" then return hold("class is " .. tostring(cls) .. ", requires Bard") end
  if type(target) ~= "string" or target == "" then return hold("no player target set") end
  if ataxia and ataxia.afflictions and ataxia.afflictions.aeon then return hold("in aeon") end
  local v = gmcp.Char.Vitals or {}
  if v.bal ~= "1" or v.eq ~= "1" then
    return hold("balance " .. tostring(v.bal) .. ", equilibrium " .. tostring(v.eq) .. ": both must be 1")
  end
  if not (ataxia and ataxia.playersHere and table.contains(ataxia.playersHere, target)) then
    return hold(tostring(target) .. " is not in ataxia.playersHere")
  end
  if reboundHold and reboundHold.gate(bard_groupDispatch) then
    return hold("rebound hold: waiting for our rebounding to drop")
  end
  if ataxia_proneShieldHolding and ataxia_proneShieldHolding() then
    if ataxia_proneShieldHeldSay then ataxia_proneShieldHeldSay("the bard group round") end
    return hold("prone-shield hold: the queued stand and shield must finish")
  end
  if not combatQueue then return hold("combatQueue is not loaded") end
  if not (bard and bard.selectRefrain and bard.hasAff and bard.hasShield and bard.hasRebounding and bard.roundPrefix
          and bard.specialRound and bard.calcPreps and bard.reciteHeld and bard.sendCounted) then
    return hold("the solo helpers (bard/001) are not loaded")
  end

  local before = target
  local mark = wMark()
  -- combatQueue's prefix without its pickups (bard.roundPrefix, bard/001); it rides in the round's one queue entry.
  local pre = bard.roundPrefix()
  wNoteCq(mark)
  if tdeliverance == true then return hold("Deliverance on the called target") end
  if target ~= before then return hold("target changed in combatQueue; wait for the next press") end
  -- A queued or running ENDBRINGER: an attack round now would wipe it or break the channel (bard/001).
  local held = bard.reciteHeld()
  if held then return hold("ENDBRINGER sent: no round may wipe it (bard.RECITE_HOLD_SECS; bardreset ends it)") end
  -- ABADMIN says these blade attacks cannot be used paralysed. The prefix still goes, alone.
  if ataxia.afflictions and ataxia.afflictions.paralysis then sendPrefix(pre); return hold("we are paralysed") end
  -- kb/raw/abadmin/bladedance_jab_3150.txt:32: Requires arms: 1.
  if ataxia_selfArmsOut and ataxia_selfArmsOut() then
    sendPrefix(pre)
    return hold("both arms are unusable: blade attacks require an arm")
  end

  -- The finisher first: RECITE ENDBRINGER on a truelock, or a wanted FINALE (bard/001 bard.specialRound: one queue
  -- entry, its own gates and records).
  bard.calcPreps()
  if bard.specialRound(pre) then
    ataxiaTemp.bardGroup = { target = target, rung = "rung 0 finisher", reason = tostring(bard.state.lastAttack),
                             parts = { tostring(bard.state.lastAttack) } }
    pend("", {})
    return true, ataxiaTemp.bardGroup
  end

  local plan, planErr = groupPlan()
  if plan then
    if ataxia_echoOnChange then ataxia_echoOnChange("bardgroup:plan", "group: " .. plan.line, function(t) echo(t) end) end
  elseif ataxia_echoOnChange then
    ataxia_echoOnChange("bardgroup:plan", "group: " .. planErr .. ": the damage round", function(t) echo(t) end)
  else
    echo("group: " .. planErr .. ": the damage round")
  end
  local r = decide(target, plan)
  wPick(r)
  -- Existing attack tracking owns the afflictions; a send is never proof of a hit.
  envenomList = {}
  local sep = (ataxia.settings and ataxia.settings.separator) or ";"
  if type(sep) ~= "string" or sep == "" then sep = ";" end
  if ataxia_roundMode and ataxia_roundMode() ~= "alias" then
    -- Raw delivery (`aconfig rounds raw`, or the basher on): the shim leaves a `;` chain alone, and Mudlet would split it
    -- so that only its first command is queued. So the old layout: the prefix alone, then each part its own queue
    -- entry (the tier-1 review of 3c96cba22, F5). The blade's own run line still charges the pieces (bard.groupRan).
    local p = pre
    if p:sub(-#sep) == sep then p = p:sub(1, -#sep - 1) end
    if p ~= "" then send(p) end
    local went = false
    for i, part in ipairs(r.parts) do
      local ok = bard.sendCounted((i == 1 and "queue addclearfull free " or "queue add free ") .. part)
      if i == #r.parts then went = ok end
    end
    if went then pend(r.main, r.charges) end
  elseif bard.sendCounted("queue addclearfull freestand " .. pre .. table.concat(r.parts, sep)) then
    pend(r.main, r.charges)
  end
  -- Debug information only, not a hit, cooldown, count or success latch.
  ataxiaTemp.bardGroup = r
  -- Only a change is said (v4.7.702).
  if ataxia_echoOnChange then ataxia_echoOnChange("bardgroup:round", r.rung .. " | " .. r.reason, function(t) echo(t) end) else echo(r.rung .. " | " .. r.reason) end
  return true, r
end
