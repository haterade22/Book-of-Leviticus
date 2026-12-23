--[[mudlet
type: alias
name: WoT instead of gut
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig wot$
command: ''
packageName: ''
]]--

if not ataxiaBasher.wotBash then
	local was = ataxiaBasher.dragonIncant and "incantation" or ataxiaBasher.jabBash and "jab" or "gut"
	ataxiaBasher.wotBash, ataxiaBasher.dragonIncant, ataxiaBasher.jabBash = true, false, false
	ataxiaEcho("Will use whip of taming instead of "..was.." while in dragonform.")
else
	ataxiaBasher.wotBash = false
	ataxiaEcho("Returning to gutting while in dragonform.")
end
ataxiaBasher.rageWas = nil
ataxia_saveSettings(false)
