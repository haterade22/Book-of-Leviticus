--[[mudlet
type: script
name: Runewarden Group Lock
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

-- THE RUNEWARDEN ON THE GROUP TRUELOCK ENGINE (wave B2, 2026-12-17; .claude/classes/runewarden.md, "Kill routes (all)" and
-- "Group truelock on the engine"). The maintainer, 2026-12-17 (R1): in a group, truelock first, damage second. Each bladed
-- spec hands the engine (ataxia/012, ataxiaGroupLock) its piece table and puts the engine's picks in its venom slots:
--   Dual Cutting     DSL: two venoms a round (Duality, kb/raw/abadmin/weaponmastery_duality_523.txt:5), RSL one (534)
--   Sword and Shield the slice of a COMBINATION: one venom; the shield attack (008) gives paralysis or asthma beside it
--   Two Handed       the bastard: one venom a hit; no curare (the maintainer, 2026-10-28: "there is no way to stick curare")
-- Dual Blunt is not here: ENVENOM needs an edged weapon (kb/raw/abadmin/weaponmastery_envenom_539.txt), so a flail gives no
-- venom piece. A venom of our own Envenom is a class ability, not a handaxe gap (kb/classes/venom-gaps.md, Runewarden):
-- spec.handaxe stays false.
-- No scytherus (the review of wave B2, F7): our code knows no vial stock (the only reader of VENOMLIST, `vlist`
-- in inventory/001_Vial_Summary.lua, is a manual summary and keeps no stock), and a Runewarden buys his vials, so a
-- scytherus pick could name a venom we do not carry. The darkshade buffer keeps vardrax and euphorbia.
-- Each table is a plain literal: tools/sim/group/group_sim.py reads it from this file (LIVE_SPECS), so the simulator runs
-- what ships. cost: the seconds of the action that gives the piece (only the order of equal costs matters here):
-- DSL 1.94 s ANOTHER PLAYER (Arcturus, .claude/classes/runewarden.md, "Measured against our Apostate"); COMBINATION 2.0 s
-- ANOTHER PLAYER (other knights, 1.8 to 2.2 s, the same page, "Seen in group fights"); the 2H hit 3.0 s MODEL (HEW: "Balance
-- cost varies based on weapon speed", kb/raw/abadmin/weaponmastery_hew_2069.txt).
rwGroupLock = rwGroupLock or {}

rwGroupLock.DWC_SPEC = {
  class = "Runewarden", slots = 2,
  onDamage = "curare and kalmia beside the damage (the old pair)",
  pieces = {
    paralysis = { cmd = "curare", clock = "bal", cost = 1.94 },
    asthma = { cmd = "kalmia", clock = "bal", cost = 1.94 },
    slickness = { cmd = "gecko", clock = "bal", cost = 1.94 },
    anorexia = { cmd = "slike", clock = "bal", cost = 1.94 },
    weariness = { cmd = "vernalius", clock = "bal", cost = 1.94 },
    recklessness = { cmd = "eurypteria", clock = "bal", cost = 1.94 },
    stupidity = { cmd = "aconite", clock = "bal", cost = 1.94 },
    voyria = { cmd = "voyria", clock = "bal", cost = 1.94 },
  },
  universal = {
    darkshade = { cmd = "darkshade", clock = "bal", cost = 1.94 },
    addiction = { cmd = "vardrax", clock = "bal", cost = 1.94 },
    nausea = { cmd = "euphorbia", clock = "bal", cost = 1.94 },
  },
}

rwGroupLock.SNB_SPEC = {
  class = "Runewarden", slots = 1,
  onDamage = "the old slice venom list (prefarar, xentio, vernalius, euphorbia)",
  pieces = {
    paralysis = { cmd = "curare", clock = "bal", cost = 2.0 },
    asthma = { cmd = "kalmia", clock = "bal", cost = 2.0 },
    slickness = { cmd = "gecko", clock = "bal", cost = 2.0 },
    anorexia = { cmd = "slike", clock = "bal", cost = 2.0 },
    weariness = { cmd = "vernalius", clock = "bal", cost = 2.0 },
    recklessness = { cmd = "eurypteria", clock = "bal", cost = 2.0 },
    stupidity = { cmd = "aconite", clock = "bal", cost = 2.0 },
    voyria = { cmd = "voyria", clock = "bal", cost = 2.0 },
  },
  universal = {
    darkshade = { cmd = "darkshade", clock = "bal", cost = 2.0 },
    addiction = { cmd = "vardrax", clock = "bal", cost = 2.0 },
    nausea = { cmd = "euphorbia", clock = "bal", cost = 2.0 },
  },
}

-- No `class`: the engine's giverOf would read the Runewarden row of CLASS_GIVES (the bladed specs' paralysis), and a Two
-- Handed Runewarden gives no paralysis. gecko waits for asthma: the 2H list's own rule since v4.7.465 (rw2h.config.venoms).
rwGroupLock.TWOHANDED_SPEC = {
  slots = 1,
  onDamage = "the old bastard venom list (euphorbia first)",
  pieces = {
    asthma = { cmd = "kalmia", clock = "bal", cost = 3.0 },
    slickness = { cmd = "gecko", clock = "bal", cost = 3.0, needHeld = { "asthma" } },
    anorexia = { cmd = "slike", clock = "bal", cost = 3.0 },
    weariness = { cmd = "vernalius", clock = "bal", cost = 3.0 },
    recklessness = { cmd = "eurypteria", clock = "bal", cost = 3.0 },
    stupidity = { cmd = "aconite", clock = "bal", cost = 3.0 },
    voyria = { cmd = "voyria", clock = "bal", cost = 3.0 },
  },
  universal = {
    darkshade = { cmd = "darkshade", clock = "bal", cost = 3.0 },
    addiction = { cmd = "vardrax", clock = "bal", cost = 3.0 },
    nausea = { cmd = "euphorbia", clock = "bal", cost = 3.0 },
  },
}

--- The engine's venoms for up to `n` slots: a list of { venom, aff, kind }, and the plan (nil with no engine). An empty
--- list means the class's own fallback decides: no engine loaded, the engine said damage (no piece left that we give, or
--- the truelock is unreachable: the engine says that once a target), or every pick was excluded. `exclude`: the
--- afflictions another part of this round already gives (the Sword and Shield's shield attack).
function rwGroupLock.venoms(spec, n, exclude)
  local G = ataxiaGroupLock
  if not (G and G.pick) then return {}, nil end
  local ok, plan = pcall(G.pick, spec, { exclude = exclude })
  if not ok or type(plan) ~= "table" then
    if ataxiaEcho then ataxiaEcho("Runewarden group lock: the engine failed (" .. tostring(plan) .. "): the old venom order.") end
    return {}, nil
  end
  local out = {}
  if plan.prefer ~= "damage" then
    for _, p in ipairs(plan.picks or {}) do
      if #out >= n then break end
      local e = p.entry
      if type(e) == "table" and type(e.cmd) == "string" and not e.handaxe then
        out[#out + 1] = { venom = e.cmd, aff = p.aff, kind = p.kind }
      end
    end
  end
  return out, plan
end

-- ---------------------------------------------------------------------------------------------
-- THE CHARGE (build rule 1 of the class wave): an engine piece counts when the GAME RUNS the round that carries it,
-- never on the key press. The maintainer holds the key; each press with balance sends a new `queue addclearfull`, which
-- REPLACES the round before it, so a send is no proof. `expect` records the attack text of the round just sent and the
-- engine's pieces in it; a newer round replaces the record (a replaced round charges nothing). `ran` reads the game's run
-- line ("[System]: Running queued free command: DSL JAKIRO KALMIA CURARE", kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825;
-- an alias of ours runs as "LVFREE", kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1836, and is read through the alias
-- body we sent, ataxia/003) from trigger clean-up/001, and charges only on the target the round was sent at.
-- ---------------------------------------------------------------------------------------------
function rwGroupLock.expect(main, charges)
  ataxiaTemp = ataxiaTemp or {}
  if type(main) ~= "string" or main == "" or type(charges) ~= "table" or #charges == 0 then
    ataxiaTemp.rwGroupPending = nil
    return
  end
  ataxiaTemp.rwGroupPending = { main = main:lower():match("^%s*(.-)%s*$"), charges = charges,
                                target = tostring(target):lower() }
end

function rwGroupLock.ran(cmd)
  local T = ataxiaTemp
  local P = T and T.rwGroupPending
  if not T or type(cmd) ~= "string" then return false end
  local low = cmd:lower():match("^%s*(.-)%s*$")
  local rs = T.roundSend
  local a = rs and rs.aliases and rs.aliases[low]
  local text = (a and type(a.text) == "string") and a.text:lower() or low
  if text:find("falcon slay " .. tostring(target):lower(), 1, true) then rwGroupLock.falconRan() end
  rwGroupLock.roundRan(text)
  if not P or not text:find(P.main, 1, true) then return false end
  T.rwGroupPending = nil
  -- A round that ran on a target we left charges nothing (the engine's streaks belong to the current target).
  if P.target ~= tostring(target):lower() then return false end
  if not (ataxiaGroupLock and ataxiaGroupLock.charge) then return false end
  for _, aff in ipairs(P.charges) do ataxiaGroupLock.charge(aff) end
  return true
end

-- The main attack of our last round (007 sets ataxiaTemp.rwRound) ran. What a round queued AHEAD of the balance may not send at once
-- goes now: ENGAGE needs our equilibrium, and ASSESS reads the health after the hit. And the answer to this round comes next:
-- "You cannot see that being here." is about him (misc_scripts/059).
function rwGroupLock.roundRan(text)
  local r = ataxiaTemp and ataxiaTemp.rwRound
  if not (r and r.main and text:find(r.main, 1, true)) then return false, "not our round" end
  ataxiaTemp.rwRound = nil
  if r.who ~= target then return false, "the target changed" end
  if ownAttack and ownAttack.ran then ownAttack.ran(r.who) end
  for _, cmd in ipairs(r.after or {}) do send(cmd) end
  return true, "ran"
end

-- FALCON SLAY (Sword and Shield 008, Two Handed rw_2h/001) goes in front of the main attack in every round until the game
-- answers it ("Through the bond with your falcon, you ask it to attack X.", trigger 301 -> falconattack). It needs balance
-- and spent none in 4 of 4 (OURS, 2026-12-21_135420_Titonus.log): sent after the attack it was refused ("You must regain
-- balance first."), waited 1.6 to 1.9 s in the balance queue, and one of 5 was wiped there. The FLOOR runs from the moment
-- the slay RAN: a round replaced before it ran brings its slay again at once, and a falcon that is dead or away costs one
-- refused command in FALCON_FLOOR s, not one a round.
rwGroupLock.FALCON_FLOOR = 2
function rwGroupLock.falconRan()
  ataxiaTemp.rwFalcon = { who = target, at = getEpoch() }
end
--- Seconds since our slay ran for this target with no answer yet, under the floor; else nil.
function rwGroupLock.falconWaits()
  local f = ataxiaTemp and ataxiaTemp.rwFalcon
  local age = f and f.who == target and getEpoch() - f.at
  return age and age >= 0 and age < rwGroupLock.FALCON_FLOOR and age or nil
end

--- `lua rwGroupLock.status()`: the engine's view and pick for our spec now (charges nothing).
function rwGroupLock.status()
  local knight = ataxia and ataxia.vitals and ataxia.vitals.knight
  local spec = knight == "Dual Cutting" and rwGroupLock.DWC_SPEC or knight == "Sword and Shield" and rwGroupLock.SNB_SPEC
    or knight == "Two Handed" and rwGroupLock.TWOHANDED_SPEC or nil
  if not spec then
    if ataxiaEcho then ataxiaEcho("Runewarden group lock: no piece table for " .. tostring(knight) .. " (Dual Blunt gives no venom).") end
    return nil
  end
  if not (ataxiaGroupLock and ataxiaGroupLock.status) then return nil end
  return ataxiaGroupLock.status(spec)
end
