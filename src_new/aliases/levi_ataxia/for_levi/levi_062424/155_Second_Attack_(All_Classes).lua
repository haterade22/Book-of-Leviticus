--[[mudlet
type: alias
name: Second Attack (All Classes)
hierarchy:
- Levi_Ataxia
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^xx$
command: ''
packageName: ''
]]--

-- No target: no class round can name one (the Bard round threw on lb[nil], Pariah concatenated nil;
-- the review of cce7f388, 2026-12-16). One line says why, and nothing is sent.
if type(target) ~= "string" or target == "" then
  local said = "xx: no target, so no attack is sent. Set one with t <name>."
  if leviEcho then leviEcho("fight", said) elseif ataxiaEcho then ataxiaEcho(said) end
  return
end

if ataxia_pvpPress and ataxia_pvpPress("xx") then return end

if gmcp.Char.Status.class == "Monk" then
  if ataxia.vitals.stance then
    if ataxia_pvpRoute then ataxia_pvpRoute("tekura.dispatch.run", nil) end
    tekura.dispatch.run()
  else
    if ataxia_pvpRoute then ataxia_pvpRoute("shikudo.dispatch", nil) end
    shikudo.dispatch()
  end
end

if gmcp.Char.Status.class == "Blademaster" then
  if ataxia_pvpRoute then ataxia_pvpRoute("bmdq", nil) end
  bmdq()
end

if gmcp.Char.Status.class == "Runewarden" and ataxia.vitals.knight == "Dual Blunt" then
  dwbRunie.setMode("pulp")
  if ataxia_pvpRoute then ataxia_pvpRoute("dwbRunie.dispatch", "mode pulp") end
  dwbRunie.dispatch()
end

if gmcp.Char.Status.class == "Depthswalker" then
  if ataxia_pvpRoute then ataxia_pvpRoute("depthswalker.dispatch", nil) end
  depthswalker.dispatch()
end

if gmcp.Char.Status.class == "Infernal" and ataxia.vitals.knight == "Dual Cutting" then
  if ataxia_pvpRoute then ataxia_pvpRoute("infernalDWC2LVivisect", nil) end
  infernalDWC2LVivisect()
end

if gmcp.Char.Status.class == "Apostate" then
  apostate.setMode("mental")
  if ataxia_pvpRoute then ataxia_pvpRoute("apostate.dispatch", "mode mental") end
  apostate.dispatch()
end

if gmcp.Char.Status.class == "Serpent" then
  -- serp_setmode_hypnolock ends with the round itself (serp_ekanelia_offense), so the route comes first.
  if ataxia_pvpRoute then ataxia_pvpRoute("serp_ekanelia_offense", "mode hypnolock") end
  serp_setmode_hypnolock()
end

if gmcp.Char.Status.class == "Magi" then
  -- v4.7.718: xx runs the adaptive offense; `mm adaptive off` gives it Pharaus's fire path again (mage/004 xxMode).
  local xxMode = magi.offense.xxMode and magi.offense.xxMode() or "fire"
  magi.offense.setMode(xxMode)
  if ataxia_pvpRoute then ataxia_pvpRoute("magi.offense.dispatch", "mode " .. xxMode) end
  magi.offense.dispatch()
end

if gmcp.Char.Status.class == "Psion" then
  psion.setMode("flurry")
  if ataxia_pvpRoute then ataxia_pvpRoute("psion.dispatch", "mode flurry") end
  psion.dispatch()
end

-- Bard (2026-12-16): dispatchTwo, the Sunset timed to its tempo slot (bard/001).
if gmcp.Char.Status.class == "Bard" then
  if ataxia_pvpRoute then ataxia_pvpRoute("bard.dispatchTwo", nil) end
  bard.dispatchTwo()
end

if ataxia_pvpEnd then ataxia_pvpEnd("xx") end
