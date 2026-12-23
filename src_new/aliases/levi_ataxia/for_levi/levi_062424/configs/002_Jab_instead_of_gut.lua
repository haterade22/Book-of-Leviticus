--[[mudlet
type: alias
name: Jab instead of gut
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig jab$
command: ''
packageName: ''
]]--

-- One main attack: the round takes the incantation before the jab (basher/002), so `aconfig jab` with `bash incant` on changed nothing.
if not ataxiaBasher.jabBash then
	local was = ataxiaBasher.dragonIncant and "incantation" or ataxiaBasher.wotBash and "whip" or "gut"
	ataxiaBasher.jabBash, ataxiaBasher.dragonIncant, ataxiaBasher.wotBash = true, false, false
	ataxiaEcho("Will jab instead of "..was.." while in dragonform.")
else
	ataxiaBasher.jabBash = false
	ataxiaEcho("Returning to gutting while in dragonform.")
end
ataxiaBasher.rageWas = nil -- the player's own choice: `norage` keeps it
ataxia_saveSettings(false)
