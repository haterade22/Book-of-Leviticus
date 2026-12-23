--[[mudlet
type: script
name: Monk Group Lock
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
- Monk
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--
-- THE MONK ON THE GROUP TRUELOCK ENGINE (wave B3, 2026-12-17; .claude/classes/monk.md, "Kill routes (all)" and "Group
-- truelock on the engine (`sr`)"). The maintainer, 2026-12-17 (R1): in a group, truelock first, damage second. Both specs
-- hand the engine (ataxia/012, ataxiaGroupLock) a piece table and send what it picks:
--   Tekura   MIND IMPATIENCE and MIND PARALYSE (Telepathy, equilibrium). No punch or kick of TK6 gives a truelock piece;
--            PALMSTRIKE gives impatience (Tekura record, "impatience if they do not have it") but costs a prep punch of
--            the combo, so it is not used here (the class doc, "Kill routes (all)").
--   Shikudo  the staff strikes of the form the round is in (each form's attack list is its record: Oak 2502, Rain 2497,
--            Willow 2491, Gaital 2506, Maelstrom 2510, Tykonos 2487), two a combo, and the two MIND commands.
-- The engine runs ONLY WITH AN ALLY KNOWN (a party friend or a citizen of our city in the room: G.roster). Alone, `sr` is
-- the class's own round: Shikudo the lock of Mystor's counted route (shikudo/007, and the maintainer's 2026-11-02 rule that
-- impatience waits for two afflictions), Tekura its kai and combo ladder (tekura/002 runGroup). `srd` never asks the engine.
--
-- Each table below is a plain literal: tools/sim/group/group_sim.py reads it from this file (LIVE_SPECS), so the simulator
-- runs what ships. cost (only the order of near costs matters): MIND IMPATIENCE 1.50 s and MIND PARALYSE 2.00 s of
-- equilibrium, BASE (kb/raw/abadmin/telepathy_impatience_920.txt, telepathy_paralyse_927.txt; ours 1.07 s and about
-- 1.44 s in Rain, kb/combat/shikudo.md); a Shikudo combo 2.1 s of balance, ANOTHER PLAYER (Mystor, kb/combat/shikudo.md,
-- "Balance": every combo but Willow's 1.9 s).
-- No handaxe (R4): Shikudo gives every piece itself (kb/classes/venom-gaps.md, "Monk/Shikudo: No gaps"); Tekura's gaps
-- (asthma, slickness, anorexia, weariness) could take a thrown envenomed handaxe, which no class sends yet (live check 297).

monkGroupLock = monkGroupLock or {}
local M = monkGroupLock

M.MIND_MANA = 200 -- MIND IMPATIENCE and MIND PARALYSE (records 920, 927)

-- Tekura: no `class`. The engine's giverOf would read the Monk row of CLASS_GIVES, which is spec-blind (Shikudo's six), and
-- a Tekura monk gives only these two: with allies known, a missing asthma nobody gives must read "unreachable".
monkGroupLock.TEKURA_SPEC = {
  slots = 1,
  onDamage = "its kai and combo ladder (KAI ENFEEBLE, KAI CRIPPLE, the zz combo)",
  pieces = {
    -- The maintainer, 2026-11-02 (and the PM's ruling of 2026-12-17: in a group too): impatience only with two or more
    -- afflictions stuck on the target, prone not counting. This literal counts what the engine's view holds (the
    -- simulator's seat); the live spec (M.spec) counts every affliction the tracker holds (shikudo.stuckCount, 006).
    impatience = { cmd = "mind impatience", clock = "eq", cost = 1.5, needs = function(view)
      local n, bar = 0, (ataxiaGroupLock and ataxiaGroupLock.HELD) or 0.7
      for aff, p in pairs(view and view.held or {}) do
        if aff ~= "impatience" and aff ~= "prone" and (tonumber(p) or 0) >= bar then n = n + 1 end
      end
      if n >= 2 then return true end
      return false, "impatience waits for 2 afflictions stuck on the target (" .. n .. " now): the maintainer, 2026-11-02"
    end },
    paralysis = { cmd = "mind paralyse", clock = "eq", cost = 2.0 },
  },
}

-- Shikudo, every form at once: the simulator's seat (an UPPER bound: a live round has only its form's strikes, and a MIND
-- round carries no combo). The live round builds its spec from FORM_GIVES each press (M.spec).
monkGroupLock.SHIKUDO_SPEC = {
  class = "Monk", slots = 2,
  -- What Shikudo gives outside the form a round is in (the engine's giverOf reads `gives`): the Monk row of CLASS_GIVES
  -- lists only paralysis and impatience (the PM's ruling of the wave B3 review: a Tekura ally gives no more, and the
  -- player database has no specialisation), so without this a missing anorexia outside Willow read "unreachable".
  gives = { "paralysis", "impatience", "asthma", "slickness", "anorexia", "weariness" },
  onDamage = "its own lock round (shikudo/007)",
  pieces = {
    -- The maintainer, 2026-11-02 (and the PM's ruling of 2026-12-17: in a group too): impatience only with two or more
    -- afflictions stuck on the target, prone not counting. This literal counts what the engine's view holds (the
    -- simulator's seat); the live spec (M.spec) counts every affliction the tracker holds (shikudo.stuckCount, 006).
    impatience = { cmd = "mind impatience", clock = "eq", cost = 1.5, needs = function(view)
      local n, bar = 0, (ataxiaGroupLock and ataxiaGroupLock.HELD) or 0.7
      for aff, p in pairs(view and view.held or {}) do
        if aff ~= "impatience" and aff ~= "prone" and (tonumber(p) or 0) >= bar then n = n + 1 end
      end
      if n >= 2 then return true end
      return false, "impatience waits for 2 afflictions stuck on the target (" .. n .. " now): the maintainer, 2026-11-02"
    end },
    paralysis = { cmd = "nervestrike", clock = "bal", cost = 2.1 },
    asthma = { cmd = "livestrike", clock = "bal", cost = 2.1 },
    slickness = { cmd = "ruku torso", clock = "bal", cost = 2.1 },
    anorexia = { cmd = "hiraku", clock = "bal", cost = 2.1 },
    weariness = { cmd = "kuro %leg", clock = "bal", cost = 2.1 },
  },
}

-- The staff strike that gives each piece in each form. The form lists are the records above; the afflictions are the
-- strikes' records: LIVESTRIKE 2503 asthma, NERVESTRIKE 2505 paralysis, RUKU 2499 slickness on the torso, KURO 2501
-- weariness (lethargy when already weary), HIRAKU 2496 anorexia. Tykonos has none (THRUST, SWEEP, RISINGKICK).
M.FORM_GIVES = {
  Oak = { paralysis = "nervestrike", asthma = "livestrike", slickness = "ruku torso", weariness = "kuro %leg" },
  Rain = { slickness = "ruku torso", weariness = "kuro %leg" },
  Willow = { anorexia = "hiraku" },
  Gaital = { slickness = "ruku torso", weariness = "kuro %leg" },
  Maelstrom = { asthma = "livestrike", slickness = "ruku torso" },
  Tykonos = {},
}
M.COMBO_COST = 2.1

-- A MIND command costs 200 mana: not below the mana floor (`manause`, shikudo.manaAllows, 006). Unknown mana does not block.
local function mindNeeds()
  if shikudo and shikudo.manaAllows and not shikudo.manaAllows(M.MIND_MANA) then
    return false, "200 mana would take us below the mana floor (manause)"
  end
  return true
end

-- IMPATIENCE waits for two afflictions stuck on the target, prone not counting (the maintainer, 2026-11-02; the PM's ruling,
-- 2026-12-17: in a group too, where the tracker also holds what our allies landed and called). Until then the engine picks
-- the next piece. Counted by shikudo.stuckCount (006: the tracker's mirror, prone and the defences left out) and
-- shikudo.STUCK_NEEDED, the count 007 and 011 use; without 006, the literal's own count of the engine's view.
local function impatienceNeeds(view)
  local ok, why = mindNeeds()
  if not ok then return false, why end
  if shikudo and shikudo.stuckCount then
    local n, need = shikudo.stuckCount(), shikudo.STUCK_NEEDED or 2
    if n >= need then return true end
    return false, string.format("impatience waits for %d afflictions stuck on the target (%d now): the maintainer, 2026-11-02",
      need, n)
  end
  return M.TEKURA_SPEC.pieces.impatience.needs(view)
end

local function copy(e)
  local out = {}
  for k, v in pairs(e) do out[k] = v end
  return out
end

--- The live spec: `kind` "tekura" or "shikudo"; `form` the Shikudo form the round is in (after its transition).
function M.spec(kind, form)
  local base = kind == "shikudo" and M.SHIKUDO_SPEC or M.TEKURA_SPEC
  local spec = { class = base.class, slots = base.slots, onDamage = base.onDamage, gives = base.gives, pieces = {} }
  for _, aff in ipairs({ "impatience", "paralysis" }) do
    local e = copy(M.TEKURA_SPEC.pieces[aff])
    e.needs = aff == "impatience" and impatienceNeeds or mindNeeds
    spec.pieces[aff] = e
  end
  if kind == "shikudo" then
    -- The form's strike before the MIND command: NERVESTRIKE gives Oak's paralysis on the combo's balance.
    for aff, strike in pairs(M.FORM_GIVES[form] or {}) do
      spec.pieces[aff] = { cmd = strike, clock = "bal", cost = M.COMBO_COST }
    end
  end
  return spec
end

--- The engine's plan for this round, or nil and why the class's own round goes instead: no engine, no ally known, or the
--- engine says damage (no piece left that we give now, or the truelock is unreachable: said once a target by the engine).
function M.plan(kind, form)
  local G = ataxiaGroupLock
  if not (G and G.view and G.choose) then return nil, "the group lock engine (ataxia/012) is not loaded" end
  -- The raw path (`aconfig rounds raw`, or the basher on; the wave B3 review): Mudlet splits the round's `;` and the run
  -- line names only its first command (G BODY), so the engine's pieces could never be charged and REPEAT_LIMIT never
  -- applies. The engine waits for the alias path; the class's own round goes.
  if not (ataxia_roundMode and ataxia_roundMode() == "alias") then
    return nil, "the raw round path (aconfig rounds raw, or the basher on): the run line would name only the first"
      .. " command, so no engine piece could be charged; the class's own sr round"
  end
  local spec = M.spec(kind, form)
  local ok, view = pcall(G.view, spec)
  if not ok or type(view) ~= "table" then return nil, "the engine's view failed: " .. tostring(view) end
  if not (view.group and (view.group.count or 0) > 0) then
    return nil, "no ally known in the room (party, friend or same city): the class's own sr round"
  end
  local plan
  ok, plan = pcall(G.choose, spec, view)
  if not ok or type(plan) ~= "table" then return nil, "the engine failed: " .. tostring(plan) end
  plan.view = view
  if G.sayUnreachable then G.sayUnreachable(plan) end
  plan.line = G.planLine and G.planLine(plan, view) or ""
  if plan.prefer == "damage" or not plan.picks[1] then
    return nil, tostring(plan.preferWhy or "no piece to give"), plan
  end
  return plan
end

--- Tekura: { cmd, charges, aff, why, line } for one MIND command, or nil and why.
function M.tekuraRound()
  local plan, why = M.plan("tekura")
  if not plan then return nil, why end
  local p = plan.picks[1]
  return { cmd = p.entry.cmd .. " " .. tostring(target), charges = { p.aff }, aff = p.aff, why = p.why, line = plan.line }
end

--- Shikudo: a MIND round { kind = "mind", cmd, charges } or the combo's staff strikes { kind = "combo", strikes, charges },
--- or nil and why. opts.mindOk: 007 allows a MIND round now (its cap and the kata lapse); opts.leg: this combo's leg.
function M.shikudoRound(form, opts)
  opts = opts or {}
  local plan, why = M.plan("shikudo", form)
  if not plan then return nil, why end
  local first = plan.picks[1]
  if first.entry.clock == "eq" and opts.mindOk then
    return { kind = "mind", cmd = first.entry.cmd .. " " .. tostring(target), charges = { first.aff }, aff = first.aff,
             why = first.why, line = plan.line }
  end
  local strikes, charges, seen = {}, {}, {}
  for _, p in ipairs(plan.picks) do
    if #strikes >= 2 then break end
    if p.entry.clock == "bal" then
      local s = p.entry.cmd:gsub("%%leg", opts.leg or "left")
      if not seen[s] then
        seen[s] = true
        strikes[#strikes + 1] = s
        charges[#charges + 1] = p.aff
      end
    end
  end
  if #strikes == 0 then
    return nil, string.format("the engine's piece (%s) is a MIND command, and a MIND round cannot go now (the MIND cap or"
      .. " the kata lapse); no strike of %s gives a missing piece", first.aff, tostring(form)), plan
  end
  return { kind = "combo", strikes = strikes, charges = charges, aff = charges[1], why = first.why, line = plan.line,
           skippedMind = first.entry.clock == "eq" and first.aff or nil }
end

-- ---------------------------------------------------------------------------------------------
-- THE CHARGE (build rule 1 of the class wave): an engine piece counts when the GAME RUNS the round that carries it, never
-- on the key press (the Runewarden's pattern, dwc_runie/009). `expect` records the round just sent and its engine pieces; a
-- newer round of ours replaces the record (a replaced round charges nothing; a round with no engine piece clears it).
-- `ran` reads the game's run line from trigger clean-up/001 ("[System]: Running queued free command: ...", an alias of ours
-- runs as "LVFREE" and is read through the alias body we sent, ataxia/003) and charges only on the target it was sent at.
-- On the raw path (`aconfig rounds raw`) only the round's first command is queued and printed, so nothing is charged.
-- ---------------------------------------------------------------------------------------------
-- The first command of a raw queue line, lower case.
local function rawFirst(delivered)
  local sep = ataxia and ataxia.settings and ataxia.settings.separator
  local text = delivered:lower():match("^%s*queue%s+%a+%s+[%w!]+%s+(.+)$") or ""
  if type(sep) == "string" and sep ~= "" and sep ~= ";" then text = text:gsub((sep:lower():gsub("%p", "%%%0")), ";") end
  return text:match("^%s*([^;]*)"):match("^(.-)%s*$")
end

-- `serial`: ataxiaTemp.sendSerial read BEFORE the send (G.serial). A round over the alias limit (ataxia/003
-- ROUND_MAX_TEXT) goes raw although the mode is alias (the shim's `lastDelivered` is then the whole queue line): no run
-- line will name it, so it is charged here, once, if a line left (G.chargeIfSent; the engine's header allows it).
-- A round of ONE command goes raw too (ataxia/003 roundPlan; so since v4.7.800, when the prefix can be empty). The run line
-- names its first queued command, so when that is our main command the round waits for the run line like any other.
function M.expect(main, charges, serial)
  ataxiaTemp = ataxiaTemp or {}
  if type(main) ~= "string" or main == "" or type(charges) ~= "table" or #charges == 0 then
    ataxiaTemp.monkGroupPending = nil
    return
  end
  local mainLow = main:lower():match("^%s*(.-)%s*$")
  local rs = ataxiaTemp.roundSend
  local delivered = rs and rs.lastDelivered
  if type(delivered) == "string" and delivered:lower():find("^%s*queue%s") and rawFirst(delivered) ~= mainLow
    and ataxiaGroupLock and ataxiaGroupLock.chargeIfSent then
    ataxiaTemp.monkGroupPending = nil
    for _, aff in ipairs(charges) do ataxiaGroupLock.chargeIfSent(serial or 0, aff) end
    return
  end
  ataxiaTemp.monkGroupPending = { main = mainLow, charges = charges,
                                  target = tostring(target):lower() }
end

function M.ran(cmd)
  local T = ataxiaTemp
  local P = T and T.monkGroupPending
  if not P or type(cmd) ~= "string" then return false end
  local low = cmd:lower():match("^%s*(.-)%s*$")
  local rs = T.roundSend
  local a = rs and rs.aliases and rs.aliases[low]
  local text = (a and type(a.text) == "string") and a.text:lower() or low
  if not text:find(P.main, 1, true) then return false end
  T.monkGroupPending = nil
  if P.target ~= tostring(target):lower() then return false end
  if not (ataxiaGroupLock and ataxiaGroupLock.charge) then return false end
  for _, aff in ipairs(P.charges) do ataxiaGroupLock.charge(aff) end
  return true
end

--- `lua monkGroupLock.status()`: the engine's view and pick for our spec and form now (charges nothing).
function M.status()
  local v = ataxia and ataxia.vitals or {}
  local kind = v.stance and "tekura" or "shikudo"
  if not (ataxiaGroupLock and ataxiaGroupLock.status) then return nil end
  return ataxiaGroupLock.status(M.spec(kind, v.form))
end
