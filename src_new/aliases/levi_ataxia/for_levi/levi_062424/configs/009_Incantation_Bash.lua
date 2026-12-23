--[[mudlet
type: alias
name: Incantation Bash
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^bash incant$
command: ''
packageName: ''
]]--

if not ataxiaBasher.dragonIncant then
	local was = ataxiaBasher.jabBash and "the jab" or ataxiaBasher.wotBash and "the whip" or "gut"
	ataxiaBasher.dragonIncant, ataxiaBasher.jabBash, ataxiaBasher.wotBash = true, false, false -- one main attack (v4.7.437, v4.7.806)
	ataxiaEcho("Will bash using incantation in dragon instead of "..was.."."
		.. (ataxiaBasher.dragonBlast and " The blast still comes first, while <green>bash blast<NavajoWhite> is on." or ""))
else
	ataxiaBasher.dragonIncant = false
	ataxiaEcho("Will bash using gut in dragon instead of incantation.")
end
ataxiaBasher.rageWas = nil
ataxia_saveSettings(false)
