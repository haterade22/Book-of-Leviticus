--[[mudlet
type: alias
name: Manually Parry
hierarchy:
- Levi_Ataxia
- Combat
- Combat Aliases
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^(?!tpr$)t?p(h|tt|rl|ll|la|ra|c|l|r)$
command: ''
packageName: ''
]]--

-- Not `tpr`: that empties the party's target list (tutorial, "Group"), and Mudlet runs every alias that matches. Until v4.7.805 it also
-- turned the automatic parry off for the session. `pr` still parries right.
local limbs = {h = "head", tt = "torso" , rl = "right leg", ll = "left leg", ra = "right arm", la = "left arm",
	c = "center", l = "left", r = "r"
}
if ataxia.parry ~= "manual" then
	ataxia.parry = "manual"
	ataxiaEcho("Parrying method changed to manual.")
end
send((matches[1]:find("tp") and "true" or "").."parry "..limbs[matches[2]],false)
	