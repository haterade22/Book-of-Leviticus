--[[mudlet
type: alias
name: First Attack (All Classes)
hierarchy:
- Levi_Ataxia
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^zz$
command: ''
packageName: ''
]]--

-- No target: no class round can name one (the Bard round threw on lb[nil], Pariah concatenated nil;
-- the review of cce7f388, 2026-12-16). One line says why, and nothing is sent.
if type(target) ~= "string" or target == "" then
  local said = "zz: no target, so no attack is sent. Set one with t <name>."
  if leviEcho then leviEcho("fight", said) elseif ataxiaEcho then ataxiaEcho(said) end
  return
end

if ataxia_pvpPress and ataxia_pvpPress("zz") then return end

if gmcp.Char.Status.class == "Monk" then
  if ataxia.vitals.stance then
    tekura6.config.kaiMode = "surge"
    if ataxia_pvpRoute then ataxia_pvpRoute("tekura6.dispatch.run", "kai surge") end
    tekura6.dispatch.run()
  else
    if ataxia_pvpRoute then ataxia_pvpRoute("shikudo.dispatch", nil) end
    shikudo.dispatch()
  end
end

if gmcp.Char.Status.class == "Runewarden" and ataxia.vitals.knight == "Dual Blunt" then
  dwbRunie.setMode("torso")
  if ataxia_pvpRoute then ataxia_pvpRoute("dwbRunie.dispatch", "mode torso") end
  dwbRunie.dispatch()
end

if gmcp.Char.Status.class == "Runewarden" and ataxia.vitals.knight == "Two Handed" then
  if ataxia_pvpRoute then ataxia_pvpRoute("rw2h.dispatch", nil) end
  rw2h.dispatch("solo")
end

if gmcp.Char.Status.class == "Infernal" and ataxia.vitals.knight == "Dual Cutting" then
  if ataxia_pvpRoute then ataxia_pvpRoute("infernalDWCVivisect", nil) end
  infernalDWCVivisect()
end

if gmcp.Char.Status.class == "Depthswalker" then
  if ataxia_pvpRoute then ataxia_pvpRoute("depthswalker.dispatch", nil) end
  depthswalker.dispatch()
end

if gmcp.Char.Status.class == "Blademaster" then
  if ataxia_pvpRoute then ataxia_pvpRoute("bmd", nil) end
  bmd()
end

if gmcp.Char.Status.class == "Apostate" then
  apostate.setMode("lock")
  if ataxia_pvpRoute then ataxia_pvpRoute("apostate.dispatch", "mode lock") end
  apostate.dispatch()
end

if gmcp.Char.Status.class == "Serpent" then
  serp_setmode_lock()
  if ataxia_pvpRoute then ataxia_pvpRoute("serp_ekanelia_offense", "mode lock") end
  serp_ekanelia_offense()
end

if gmcp.Char.Status.class == "Shaman" then
  if ataxia_pvpRoute then ataxia_pvpRoute("shamanOffense.dispatch", nil) end
  shamanOffense.dispatch()
end

if gmcp.Char.Status.class == "Magi" then
  magi.offense.setMode("salve")
  if ataxia_pvpRoute then ataxia_pvpRoute("magi.offense.dispatch", "mode salve") end
  magi.offense.dispatch()
end

if gmcp.Char.Status.class == "Psion" then
  psion.setMode("mind")
  if ataxia_pvpRoute then ataxia_pvpRoute("psion.dispatch", "mode mind") end
  psion.dispatch()
end

-- Bard (2026-12-16): the solo offense had no key; dispatchOne preps head and arm for Sunset (bard/001).
if gmcp.Char.Status.class == "Bard" then
  if ataxia_pvpRoute then ataxia_pvpRoute("bard.dispatchOne", nil) end
  bard.dispatchOne()
end

-- Pariah (2026-12-16): its adaptive solo offense had no key either (pariah/001, no mode argument).
if gmcp.Char.Status.class == "Pariah" then
  if ataxia_pvpRoute then ataxia_pvpRoute("pariah.dispatch", nil) end
  pariah.dispatch()
end

-- Alchemist (wave B3, 2026-12-17): the solo round had no key. The same round as `sr` with no allies known to the group lock
-- engine: AURIFY or REAVE when its kill condition holds, else the truelock (class_things/006 and 007).
if gmcp.Char.Status.class == "Alchemist" then
  if alchemistGroup and alchemistGroup.dispatch then
    if ataxia_pvpRoute then ataxia_pvpRoute("alchemistGroup.dispatch", "solo") end
    alchemistGroup.dispatch("solo")
  else
    if ataxia_pvpRefuse then ataxia_pvpRefuse("zz: the Alchemist script (class_things/006) is not loaded") end
    ataxiaEcho("zz: the Alchemist script (class_things/006) is not loaded.")
  end
end

-- Dragon (wave B3, 2026-12-17): the truelock and its devour, or darkshade outdoors when it is closer (dragon/002, dragon/001).
if type(gmcp.Char.Status.class) == "string" and gmcp.Char.Status.class:find("Dragon", 1, true) then
  if dragonOffense and dragonOffense.dispatch then
    if ataxia_pvpRoute then ataxia_pvpRoute("dragonOffense.dispatch", "mode solo") end
    dragonOffense.dispatch("solo")
  else
    if ataxia_pvpRefuse then ataxia_pvpRefuse("zz: the Dragon script (dragon/002) is not loaded") end
    ataxiaEcho("zz: the Dragon script (dragon/002) is not loaded.")
  end
end

if ataxia_pvpEnd then ataxia_pvpEnd("zz") end
