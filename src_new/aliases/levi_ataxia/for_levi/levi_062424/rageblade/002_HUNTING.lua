--[[mudlet
type: alias
name: HUNTING
hierarchy:
- Levi_Ataxia
- Artefacts
- Rageblade
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^rage$
command: ''
packageName: ''
]]--

send("wield shield rageblade")
-- In the tower the two low curing lines stay unsent (2026-12-21: 63 s under 80% health with the sip balance free).
if ataxiaBasher and ataxiaBasher.inMnemosyne then
  leviEcho("cure", "IN THE TOWER -- the sip and moss lines stay as they are: no <cyan>curing siphealth 30<reset>.")
else
  send("curing siphealth 30")
  send("curing mosshealth 25")
end
-- `rage` and `norage` were each a TOGGLE of the jab: a second `rage` took it off, and `norage` first put it on.
if not ataxiaBasher.rageWas then
	ataxiaBasher.rageWas = { jab = ataxiaBasher.jabBash == true, incant = ataxiaBasher.dragonIncant == true, wot = ataxiaBasher.wotBash == true }
end
ataxiaBasher.jabBash, ataxiaBasher.dragonIncant, ataxiaBasher.wotBash = true, false, false
ataxiaEcho("Rageblade hunt: we jab in dragonform. <green>norage<NavajoWhite> ends it.")
ataxia_saveSettings(false)