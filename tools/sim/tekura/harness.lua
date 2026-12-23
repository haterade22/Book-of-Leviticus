--- harness.lua -- runs the REAL Tekura offense (tekura/002_Tekura_6Limb_Offense.lua, `zz`) as the picker of
-- tools/sim/tekura/tekura_sim.py. The simulator loads, in one Lua 5.1 runtime (lupa): src_new/tests/mock_mudlet.lua,
-- ataxia/monk/004 (kai: ataxia_kaiAfford), the 002 file given by --src, then this file. Each round SIM.pick(snap) writes
-- the state 002 reads and calls tekura6.dispatch.run(); the command it sends (send) comes back to the simulator, which
-- parses it. Perfect tracking: 002 reads what the victim really has (limb %, prone, afflictions, parry).
--
-- What 002 reads, and where this harness puts it:
--   lb[target].hits[limb]               the victim's limb % (our limb counter)
--   tAffs.<aff> (V3 off)                prone, impatience, stupidity, mangledhead (never set: 002 reads head >= 200)
--   ataxia.vitals.stance / kai          our stance and kai (ataxiaTemp.kaiAt makes the kai "read")
--   ataxiaTemp.parriedLimb              his parry
--   bruisedribs                         trigger 635's flag (a torso wrench)
--   ataxiaOpponent.clock(name,"apply")  his median gap between applies (the simulator's own count, 3 samples at least)
--   tekura6.sawApply(name, where)       his salve line (trigger limb/003), sent by the simulator at each application

SIM = SIM or {}
SIM.TARGET = "Victim"
SIM.now = 0
SIM.sent = nil
SIM.applyClock = nil

getEpoch = function() return SIM.now end
cecho = function() end
echo = function() end
ataxiaEcho = function() end
leviEcho = function() end
send = function(c)
  -- The send wrapper raises ataxiaTemp.sendSerial for a round that leaves (a repeat of the same line does not).
  if c ~= SIM.lastSent then ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  SIM.lastSent, SIM.sent = c, c
end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
tempTimer = function() return 1 end
killTimer = function() end
ataxiaWhy, combatQueue, ataxia_needLockBreak, tekura, affConfigV3 = nil, nil, nil, nil, nil
haveAffV3, getAffProbabilityV3, target_salveSlow, monkGroupLock = nil, nil, nil, nil

function SIM.start(kick, punch)
  target = SIM.TARGET
  ataxia = { vitals = { stance = "Scorpion", kai = 100 }, settings = { separator = ";" }, afflictions = {} }
  ataxiaTemp = { kaiAt = 0 }
  tAffs = {}
  tmounted = false
  bruisedribs = false
  lb = { [SIM.TARGET] = { hits = { head = 0, torso = 0, ["left arm"] = 0, ["right arm"] = 0, ["left leg"] = 0,
    ["right leg"] = 0 } } }
  if tekura6 and tekura6.state then
    tekura6.state.route, tekura6.state.cureWatch, tekura6.state.learned = nil, nil, nil
    tekura6.state.lastTarget, tekura6.state.mount = nil, nil
    tekura6.state.standSeen, tekura6.state.standWatch, tekura6.state.lastRoute = nil, nil, nil
    tekura6.state.kickDamage, tekura6.state.punchDamage = kick, punch
  end
  SIM.applyClock = nil
  ataxiaOpponent = { clock = function(_, ch) if ch == "apply" then return SIM.applyClock end end }
end

function SIM.pick(snap)
  SIM.now = snap.t
  local hits = lb[SIM.TARGET].hits
  for limb, v in pairs(snap.hits) do hits[limb] = v end
  tAffs = {}
  for aff, on in pairs(snap.affs) do if on then tAffs[aff] = true end end
  ataxia.vitals.stance = snap.stance
  ataxia.vitals.kai = snap.kai
  ataxiaTemp.parriedLimb = snap.parry or "none"
  bruisedribs = snap.ribs and true or false
  SIM.applyClock = snap.applyClock
  SIM.sent = nil
  tekura6.dispatch.run()
  local route = tekura6.state and (tekura6.state.lastRoute or (tekura6.state.route and tekura6.state.route.name)) or ""
  return SIM.sent or "", route
end

function SIM.apply(where)
  if tekura6.sawApply then tekura6.sawApply(SIM.TARGET, where) end
end
