--- harness.lua -- runs the REAL Psion solo offense (psion/001_Levi_Psion_Logic.lua) as a picker for
-- tools/sim/psion/psion_sim.py. The simulator loads, in one Lua 5.1 runtime (lupa): src_new/tests/mock_mudlet.lua,
-- psion/002 (psionGroup.mana, the fresh reading), the kill-route module psion/003 when the file exists, the 001 file
-- given by --src, then this file. Each round SIM.pick(snap) writes the state 001 reads and calls psion.buildAttack(),
-- the call of psion.dispatch that decides the round, and returns its command chain (the separator is "::" here).
-- psion.sendAttack (the queue) is not called: the simulator parses the chain.
--
-- What 001 reads, and where this harness puts it:
--   haveAff / getAffProbabilityV3 / checkAffList        psion.hasAff, psion.canPsiBlast (SECTION 3)
--   pm                                                  the global mana reading of the shipped file (any person's last)
--   ataxiaTemp.manaReading = { who, pct, at }           trigger 645's fresh reading (psionGroup.mana, 002)
--   ataxiaTemp.transcendence                            the transcendence (triggers psion/001-003)
--   ataxiaTemp.psionUnweaveAt[kind]                     when our unweave of that kind last landed (trigger unweave/001)
--   tprepare                                            the game's last "You prepare" line (trigger prepare/001)
--   tAffs.bleed                                         our bleeding belief (psion_bleedAdd)
--   lightbind                                           the bound flag (true once the victim is bound)
--   ataxiaNDB_getClass(target)                          the victim's class (the filler order of selectWeave)
-- Perfect tracking: a probability is 0 or 1 (what the victim really has). Our arms are never out here.

SIM = SIM or {}
SIM.TARGET = "Victim"
SIM.affs = {}
SIM.now = 0

affConfigV3 = { enabled = true }
haveAffV3 = function(aff) return SIM.affs[aff] == true end
haveAff = haveAffV3
getAffProbabilityV3 = function(aff) return SIM.affs[aff] and 1 or 0 end
checkAffList = function(list, n)
  local c = 0
  for _, a in ipairs(list) do if SIM.affs[a] then c = c + 1 end end
  return c >= n
end
getEpoch = function() return SIM.now end
ataxiaWhy = nil
combatQueue = nil
getLockingAffliction = nil
checkTargetLocks = nil
ataxia_selfArmsOut = function() return false end
cecho = function() end
echo = function() end
send = function() end
lb = nil

function SIM.start(cls)
  target = SIM.TARGET
  ataxia = ataxia or {}
  ataxia.afflictions = {}
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.separator = "::"
  ataxia.playersHere = { SIM.TARGET }
  ataxiaTemp = { transcendence = 0, psionUnweaveAt = {} }
  tAffs = { bleed = 0 }
  pm = 100
  tprepare = nil
  lightbind = false
  inverted = false
  SIM.class = cls
  ataxiaNDB_getClass = function() return SIM.class end
  psion.state.mode = "mind"
end

function SIM.sync(snap)
  SIM.now = snap.t
  SIM.affs = {}
  tAffs = { bleed = snap.bleed or 0 }
  for aff, on in pairs(snap.affs) do
    if on then SIM.affs[aff] = true; tAffs[aff] = true end
  end
  pm = math.floor(snap.mana * 100)
  ataxiaTemp.manaReading = { who = SIM.TARGET:lower(), pct = snap.mana * 100, at = snap.t }
  ataxiaTemp.transcendence = snap.trans
  local mine = {}
  for kind, at in pairs(snap.uwAt) do mine[kind] = at end
  ataxiaTemp.psionUnweaveAt = { [SIM.TARGET:lower()] = mine }
  tprepare = snap.prepare
  lightbind = snap.bound and true or false
end

function SIM.pick(snap)
  SIM.sync(snap)
  local chain = psion.buildAttack() or ""
  local route = psion.state and psion.state.lastRoute or ""
  return chain, tostring(route)
end
