--- group.lua -- a GROUP attacker for the whole-fight engine (tools/sim/fight.lua): N allies and our seat on one target.
-- Pure Lua 5.1: no Mudlet calls, no files. tools/sim/group/group_sim.py loads it after the engine files and the REAL
-- group lock engine (src_new/.../ataxia/012_Group_Lock_Engine.lua), and wires it with GS.wire(victim, engine).
--
-- Every number is in tools/sim/group/params.json with its tag (BASE, OURS, ANOTHER PLAYER, MODEL); the python side
-- passes them in `p`. A run is a MODEL, not a log.
--
-- THE SEATS. Each seat acts on its own period (BASE seconds of the action that gives its pieces) and gives `per`
-- pieces an action, or deals damage. An ally picks the first missing piece of its class's order on the TRUE board
-- (MODEL: a good player's tracker). Our seat runs one of four policies:
--   fixed   our class's group order today (the `sr` branch, read from the code; group_sim.py FIXED)
--   engine  the real engine's pick (ataxiaGroupLock.choose) with no group model: the solo order
--   group   the real engine with the group model: the allies' classes (from the player database) and the party calls
--   damage  no pieces: damage every action
-- Our tracker sees our own pieces, and an ally's piece with chance p.seen (a party call); every cure is seen.
--
-- MAGI (wave B1, 2026-12-17): our Magi seat in the ENGINE and GROUP policies hands the engine the REAL Magi piece table
-- (src_new/.../mage/008_Magi_Group_Lock.lua, magiGroupLock.spec) built from its resonance each action, so a piece is
-- given by resonance and one MUDSLIDE can land three. The seat keeps its four planes (each cast raises the planes it
-- channels by one, an EMANATION clears its plane; a plane falls one level p.reso_fade s after the last cast on it, OURS
-- logs) and the fulminate chain (fulminated, epilepsy; dizziness from EMANATION air, each kept p.chain_hold s, MODEL).
-- Each action lasts the cast's BASE cost (magiGroupLock.CAST). No vibration is modelled: no OVERLOAD.

local GS = {}
local V, G

function GS.wire(victim, engine)
  V, G = victim, engine
  return GS
end

local function held(s, aff) return s.affs[aff] and true or false end

-- A row's gate: every affliction of row.need is on the board (or was picked earlier in this action).
local function gateOpen(board, row, exclude)
  for _, a in ipairs(row.need or {}) do
    if not board[a] and not exclude[a] then return false end
  end
  return true
end

-- The first `n` missing pieces of an ordered list with gates (each row { aff, need = { aff, ... } }).
local function firstMissing(board, order, n, exclude)
  local out = {}
  for _, row in ipairs(order) do
    local aff = row.aff
    if not board[aff] and not exclude[aff] and gateOpen(board, row, exclude) then
      out[#out + 1] = aff
      exclude[aff] = true
      if #out >= n then break end
    end
  end
  return out
end

-- The Magi seat's state at time t: the planes after their fades.
local function magiState(att, i, t, p)
  att.magi = att.magi or {}
  local ms = att.magi[i]
  if not ms then
    ms = { r = { air = 0, earth = 0, fire = 0, water = 0 }, last = {}, chain = {} }
    att.magi[i] = ms
  end
  for plane, lv in pairs(ms.r) do
    while lv > 0 and ms.last[plane] and t - ms.last[plane] >= p.reso_fade do
      lv = lv - 1
      ms.last[plane] = ms.last[plane] + p.reso_fade
    end
    ms.r[plane] = lv
  end
  return ms
end

-- The Alchemist seat's humour counts on the target (wave B3). MODEL: they never fall (the victim's ginger and antimony,
-- and the faster fade when we leave the room, classlead #62, are not modelled): an upper bound for a humour route.
local function alchState(att, i)
  att.alch = att.alch or {}
  local a = att.alch[i]
  if not a then
    a = { t = { sanguine = 0, choleric = 0, melancholic = 0, phlegmatic = 0 } }
    att.alch[i] = a
  end
  return a
end

local function chainHeld(ms, a, t, p)
  return ms.chain[a] ~= nil and t - ms.chain[a] < p.chain_hold
end

-- The group model the GROUP policy hands the engine: the allies' classes, and what we saw each land in the last
-- SEEN_FOR seconds.
local function rosterOf(cfg, att, t)
  local group = { allies = {}, count = 0, affliction = 0, damage = 0, mixed = 0, unknown = 0, onTarget = 0 }
  for j, other in ipairs(cfg.seats) do
    if not other.ours then
      local giving = {}
      local seen = false
      for aff, at in pairs(att.seenAt[j] or {}) do
        if t - at <= G.SEEN_FOR then giving[aff] = true; seen = true end
      end
      local role = G.roleOf(other.cls)
      group.allies[#group.allies + 1] = { name = "ally" .. j, class = other.cls, role = role, giving = giving,
                                          onTarget = seen }
      group.count = group.count + 1
      group[role] = (group[role] or 0) + 1
      if seen then group.onTarget = group.onTarget + 1 end
    end
  end
  return group
end

-- DEPTHSWALKER (wave B3, 2026-12-17): a reap has two slots, the instill (a rung of a Shadowmancy ladder) and the venom.
-- The ladders (record 2384 and each instill's record; depthswalker/015 INSTILL_STACKS): the game gives the FIRST MISSING
-- rung, and the next hit after a full ladder is its capstone (degeneration: damage, halved without the shadow; depression:
-- anorexia and masochism; leach: the shadow). Hypochondria starts the victim's chain to impatience (fight.lua).
-- Not modelled: the timeloop (no loop), madness and retribution, the attune.
local DW_STACKS = { degeneration = { "clumsiness", "weariness", "paralysis" },
                    depression = { "depression", "nausea", "hypochondria" },
                    leach = { "parasite", "healthleech", "manaleech" } }

-- depthswalker/015 selectInstillDamage (the `sr` instill before the engine, and the engine's fallback): degeneration until
-- clumsiness sticks, leach until the shadow is claimed, then degeneration.
local function dwDamageInstill(board, ds)
  if not board.clumsiness then return "degeneration", "kelp" end
  if not ds.shadow then return "leach", "shadow" end
  return "degeneration", "damage"
end

-- One reap's instill on the TRUE board: the affliction(s) it gives, and the capstone's effect.
local function dwRung(s, ds, instill)
  for _, a in ipairs(DW_STACKS[instill] or {}) do
    if not s.affs[a] then return { a }, nil end
  end
  if instill == "depression" then return { "anorexia", "masochism" }, "capstone" end
  if instill == "leach" then ds.shadow = true return {}, "shadow" end
  return {}, "burst"
end

local function land(s, aff, landed)
  if not s.affs[aff] then
    s.affs[aff] = true
    landed[#landed + 1] = aff
    return true
  end
  return false
end

--- The script for fight.lua. cfg = { seats = { {cls, period, per, order = {rows}, dmg, lockDmg, role, ours, policy,
--- spec, damagePeriod} }, p = params, blocker, fitness }.
function GS.script(cfg)
  local p = cfg.p
  local function policy(s, t, model, env, st)
    local att = s.attacker
    if not att then
      att = { next = {}, belief = {}, seenAt = {}, hp = p.victim_hp, hpAt = t, trueSince = nil, deadAt = nil,
              lockAt = nil, killBy = nil, ourPieces = 0, ourDamage = 0, dup = 0, log = {} }
      for i, seat in ipairs(cfg.seats) do att.next[i] = t + (seat.offset or 0) end
      s.attacker = att
    end
    -- Healing since the last moment, and the cures the victim made (seen by everyone).
    att.hp = math.min(p.victim_hp, att.hp + p.heal_per_s * (t - att.hpAt))
    att.hpAt = t
    for aff in pairs(att.belief) do
      if not s.affs[aff] then att.belief[aff] = nil end
    end
    -- The truelock label as fight.lua sets it (victim.lua V.labels).
    local classDown = model.classcure ~= nil and t < s.ready.class
    local _, tru = V.labels(s.affs, model.labelBlocker, classDown)
    if tru then
      att.trueSince = att.trueSince or t
      att.lockAt = att.lockAt or t
    else
      att.trueSince = nil
    end
    if att.trueSince and t - att.trueSince >= p.truelock_kill then
      att.deadAt, att.killBy = t, "truelock"
      return nil
    end
    if att.hp <= 0 then
      att.deadAt, att.killBy = t, "damage"
      return nil
    end
    if t >= (env.groupHorizon or math.huge) then return nil end
    local landed = {}
    local did = {}
    for i, seat in ipairs(cfg.seats) do
      if t >= att.next[i] then
        local picks = {}
        local damage = false
        local period = seat.period
        local MG = seat.magi and magiGroupLock
        if MG and seat.ours and (seat.policy == "engine" or seat.policy == "group") then
          -- THE MAGI SEAT: the real piece table at this seat's resonance, the real engine's pick, the pieces the cast gives.
          local ms = magiState(att, i, t, p)
          local heldV = {}
          for aff in pairs(att.belief) do heldV[aff] = 1 end
          local view = { r = ms.r, has = function(a)
            if a == "fulminated" or a == "epilepsy" or a == "dizziness" then return chainHeld(ms, a, t, p) end
            return att.belief[a] and true or false
          end }
          local plan = G.choose(MG.spec(view), { held = heldV, blocker = cfg.blocker, fitness = cfg.fitness,
                                                 outdoors = false, exclude = {}, resting = {},
                                                 group = seat.policy == "group" and rosterOf(cfg, att, t) or nil })
          local first = plan.picks[1]
          if first and plan.prefer ~= "damage" then
            local cmd = first.entry.cmd
            local word, arg = cmd:match("^(%a+)%s*(%a*)$")
            -- What the cast does on the TRUE board (the chain on the seat's own clock).
            local truth = { r = ms.r, has = function(a)
              if a == "fulminated" or a == "epilepsy" or a == "dizziness" then return chainHeld(ms, a, t, p) end
              return s.affs[a] and true or false
            end }
            for _, aff in ipairs(MG.gives(cmd, truth)) do picks[#picks + 1] = aff end
            if word == "fulminate" then
              if not chainHeld(ms, "fulminated", t, p) then ms.chain.fulminated = t
              elseif not chainHeld(ms, "epilepsy", t, p) then ms.chain.epilepsy = t end
            end
            if word == "emanation" then
              if arg == "air" and not chainHeld(ms, "dizziness", t, p) then ms.chain.dizziness = t end
              ms.r[arg] = 0
              ms.last[arg] = t
            else
              for _, plane in ipairs(MG.PLANES[word] or {}) do
                ms.r[plane] = math.min(3, ms.r[plane] + 1)
                ms.last[plane] = t
              end
            end
            period = MG.CAST[word] or period
            att.magiCasts = (att.magiCasts or 0) + 1
            att.lastCmd = cmd
            if #picks == 0 then picks.none = true end
          else
            damage = true
          end
        elseif seat.dw and seat.ours and seat.policy ~= "damage" then
          -- THE DEPTHSWALKER SEAT: the venom slot and the instill slot. FIXED: the `sr` before the engine (016 VENOMS on our
          -- belief, the damage instill). ENGINE and GROUP: the real engine's plan on the real piece table, mapped onto the
          -- two slots by the SHIPPED depthswalkerGroup.assign (016).
          att.dw = att.dw or {}
          local ds = att.dw
          local instill, venomAff
          if seat.policy == "fixed" then
            instill = dwDamageInstill(att.belief, ds)
            venomAff = firstMissing(att.belief, seat.order, 1, {})[1]
          else
            local heldV = {}
            for aff in pairs(att.belief) do heldV[aff] = 1 end
            local plan = G.choose(seat.spec, { held = heldV, blocker = cfg.blocker, fitness = cfg.fitness, outdoors = false,
                                               group = seat.policy == "group" and rosterOf(cfg, att, t) or nil,
                                               exclude = {}, resting = {} })
            local a = depthswalkerGroup.assign(plan, {
              has = function(x) return att.belief[x] and true or false end,
              damageInstill = function() return dwDamageInstill(att.belief, ds) end })
            instill, venomAff = a.instill, a.aff
            -- No engine venom: the old list (curare is never on a depression blade, record 2384).
            if not venomAff then
              local ex = (instill == "depression") and { paralysis = true } or {}
              venomAff = firstMissing(att.belief, seat.order, 1, ex)[1]
            end
          end
          local gave, cap = dwRung(s, ds, instill)
          for _, aff in ipairs(gave) do picks[#picks + 1] = aff end
          if venomAff then picks[#picks + 1] = venomAff end
          if cap == "burst" then att.hp = att.hp - seat.dmg * (ds.shadow and 1 or 0.5) end
          att.lastCmd = instill .. (cap and ("[" .. cap .. "]") or "")
          if #picks == 0 then picks.none = true end
        elseif seat.alch and seat.ours and seat.policy ~= "damage" then
          -- THE ALCHEMIST SEAT (wave B3): its humour counts, the round of the shipped code, the pieces it gives.
          local as = alchState(att, i)
          local tp = as.t
          if seat.policy == "fixed" then
            -- class_things/006 before wave B3 (v4.7.725): TEMPER sanguine to 2, then choleric (INUNDATE choleric at 3:
            -- health loss, a damage hit here); TRUEWRACK the first two of wrackOrder the target lacks (paralysis only at
            -- two sanguine; a same-humour pair landed whole: an UPPER bound for this policy), none lacking: the first two.
            local lacking, allowed = {}, {}
            for _, a in ipairs({ "paralysis", "asthma", "sensitivity", "slickness", "anorexia", "clumsiness" }) do
              if not (a == "paralysis" and tp.sanguine < 2) then
                allowed[#allowed + 1] = a
                if not att.belief[a] then lacking[#lacking + 1] = a end
              end
            end
            local pick = (#lacking > 0) and lacking or allowed
            for k = 1, math.min(2, #pick) do picks[#picks + 1] = pick[k] end
            if tp.choleric >= 3 then
              tp.choleric = 0
              att.hp = att.hp - seat.dmg
            elseif tp.sanguine < 2 then
              tp.sanguine = tp.sanguine + 1
            else
              tp.choleric = math.min(8, tp.choleric + 1)
            end
            as.last = "fixed"
          else
            local heldV = {}
            for aff in pairs(att.belief) do heldV[aff] = 1 end
            local view = { held = heldV, blocker = cfg.blocker, fitness = cfg.fitness, outdoors = false, exclude = {},
                           resting = {}, group = seat.policy == "group" and rosterOf(cfg, att, t) or nil }
            local r = alchemistLock.round(view, tp, {})
            if r.route == "lock" then
              local hum = r.humour
              if hum and hum.verb == "inundate" then
                for _, a in ipairs(alchemistLock.phlegmaticGives(tp[hum.humour] or 0, false)) do picks[#picks + 1] = a end
                tp[hum.humour] = 0
              elseif hum then
                tp[hum.humour] = math.min(8, (tp[hum.humour] or 0) + 1)
              end
              for k = 1, 2 do
                if r.wrack[k] then picks[#picks + 1] = r.wrack[k] end
              end
              -- One affliction is a WRACK (2.00 s, record 28), two a TRUEWRACK (2.80 s, record 38).
              if not r.wrack[2] then period = alchemistLock.WRACK end
              as.last = (hum and (hum.verb .. " " .. hum.humour) or "-")
            else
              damage = true
            end
          end
          if #picks == 0 and not damage then damage = true end
        elseif seat.policy == "damage" or #seat.order == 0 and not seat.spec then
          damage = true
        elseif seat.policy == "fixed" or not seat.ours then
          local board = seat.ours and att.belief or s.affs
          local view = {}
          for k, v in pairs(board) do view[k] = v end
          if seat.ours and seat.pairs then
            -- A FIXED order of venom PAIRS (the Runewarden Dual Cutting `sr` before wave B2, dwc/003 selectVenoms): the
            -- first row whose `when` is missing gives both of its venoms' afflictions, held or not.
            local row
            for _, r in ipairs(seat.pairs) do
              if not view[r.when] then row = r break end
            end
            for _, a in ipairs((row and row.give) or seat.pairsElse or {}) do picks[#picks + 1] = a end
          else
            picks = firstMissing(view, seat.order, seat.per, {})
          end
          if #picks == 0 then damage = true end
        else
          -- The real engine. Our view: what we believe. The group model: the allies' classes, and what they landed in
          -- the last SEEN_FOR seconds that we saw.
          local heldV = {}
          for aff in pairs(att.belief) do heldV[aff] = 1 end
          local group = nil
          if seat.policy == "group" then group = rosterOf(cfg, att, t) end
          local exclude = {}
          local slots = seat.per
          -- A piece the class gives OUTSIDE its spec (Serpent's IMPULSE: impatience): one slot, while it is missing.
          if seat.impulse and not att.belief[seat.impulse] then
            picks[#picks + 1] = seat.impulse
            exclude[seat.impulse] = true
            slots = slots - 1
          end
          for _ = 1, slots do
            local plan = G.choose(seat.spec, { held = heldV, blocker = cfg.blocker, fitness = cfg.fitness,
                                                 outdoors = false, group = group, exclude = exclude, resting = {} })
            local first = plan.picks[1]
            if plan.prefer == "damage" and #picks == 0 then damage = true break end
            if not first then break end
            -- A first step (setup) lands what its step gives now (Blademaster CHEST: hypochondria; the victim runs the
            -- hypochondria chain, fight.lua), not its piece.
            picks[#picks + 1] = (first.entry and first.entry.setup and first.entry.step) or first.aff
            exclude[first.aff] = true
          end
          if #picks == 0 then damage = true end
        end
        if damage then
          -- A seat whose damage action takes another time than its piece action (Blademaster: LEGSLASH 2.50 s against
          -- POMMELSTRIKE 1.50 s, wave B2).
          period = seat.damagePeriod or period
          att.hp = att.hp - seat.dmg
          if seat.ours then att.ourDamage = att.ourDamage + 1 end
          did[#did + 1] = (seat.ours and "us/" or "") .. seat.cls .. ":damage"
        else
          att.hp = att.hp - (seat.lockDmg or 0)
          for _, aff in ipairs(picks) do
            local new = land(s, aff, landed)
            if seat.ours then
              att.ourPieces = att.ourPieces + 1
              if not new then att.dup = att.dup + 1 end
              att.belief[aff] = true
            elseif new then
              -- A party call: our tracker and the group model see it with chance p.seen.
              if st.attacker() < p.seen then
                att.belief[aff] = true
                att.seenAt[i] = att.seenAt[i] or {}
                att.seenAt[i][aff] = t
              end
            end
          end
          did[#did + 1] = (seat.ours and "us/" or "") .. seat.cls .. ":" .. (MG and seat.ours and att.lastCmd
            and (att.lastCmd .. "=") or "") .. table.concat(picks, "+")
        end
        att.next[i] = t + period
      end
    end
    if #att.log < 400 and #did > 0 then att.log[#att.log + 1] = string.format("%6.2f %s", t, table.concat(did, " ")) end
    local nxt = math.huge
    for i = 1, #cfg.seats do if att.next[i] < nxt then nxt = att.next[i] end end
    if att.trueSince then nxt = math.min(nxt, att.trueSince + p.truelock_kill) end
    if nxt <= t then nxt = t + 0.01 end
    -- Come back at least every second, so a truelock that forms between two actions starts its clock in time.
    nxt = math.min(nxt, t + 1.0)
    return { kind = "group", text = table.concat(did, "; "), venoms = {}, nextAt = nxt,
             apply = function() return "hit", landed, false, nil end }
  end
  return { policy = policy }
end

return GS
