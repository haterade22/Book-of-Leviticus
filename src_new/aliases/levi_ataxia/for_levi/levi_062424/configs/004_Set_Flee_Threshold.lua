--[[mudlet
type: alias
name: Set Flee Threshold
hierarchy:
- Levi_Ataxia
- Ataxia
- Basher
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^bash threshold (\d+)$
command: ''
packageName: ''
]]--

if tonumber(matches[2]) == 0 then
	ataxiaEcho("Flee at which health? A number above 0.")
	return
end
local pct = ataxiaBasher_setFleeHp(matches[2])
ataxia_saveSettings(false)
ataxiaEcho("The basher flees at <a_green>"..matches[2].." health<NavajoWhite>"..(pct and (" ("..pct.."% of your maximum)") or "").." and goes back in at 100%.")