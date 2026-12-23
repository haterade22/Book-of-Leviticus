--[[mudlet
type: alias
name: NO MORE HUNTING
hierarchy:
- Levi_Ataxia
- Artefacts
- Rageblade
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^norage$
command: ''
packageName: ''
]]--

send("wield shield")
send("curing siphealth " .. ataxia_sipLine("siphealth"))
send("curing mosshealth " .. ataxia_sipLine("mosshealth"))
local was = ataxiaBasher.rageWas -- nil: no `rage` since the last `norage`, so the attack is the player's own choice
if was then
	ataxiaBasher.jabBash, ataxiaBasher.dragonIncant, ataxiaBasher.wotBash = was.jab == true, was.incant == true, was.wot == true
	ataxiaBasher.rageWas = nil
	ataxiaEcho("Rageblade hunt over: in dragonform we "..(was.incant and "use the incantation" or was.jab and "jab" or was.wot and "whip" or "gut").." again.")
end
ataxia_saveSettings(false)