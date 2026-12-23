--[[mudlet
type: alias
name: Spar Mates
hierarchy:
- Levi_Ataxia
- Combat
- Combat Aliases
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^sparmates(?: (on|off))?$
command: ''
packageName: ''
]]--

-- `sparmates` toggles, `sparmates on|off` sets: our own party and city mates can be targets (ataxia_isFriend, ataxia/016). This session only.
local want = matches[2]
ataxiaTemp.sparMates = want == "on" or (want ~= "off" and ataxiaTemp.sparMates ~= true) or nil
ataxiaTemp.typedTarget = nil
if ataxiaTemp.sparMates then
	ataxiaEcho("Spar mates ON: one `t <name>` targets a party or city mate. `sparmates off` after the spar, and ally them again.")
else
	ataxiaEcho("Spar mates OFF: a friend's name must be typed twice to attack.")
end
