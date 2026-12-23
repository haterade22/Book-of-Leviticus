--[[mudlet
type: alias
name: Pvp Leave
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^pvpleave(?: (.+))?$'
command: ''
packageName: ''
]]--

-- `pvpleave [direction | stop | status | advice, sound or call on|off]`: leave the fight by the best way there is
-- (misc_scripts/055_Leave.lua). When to press it: the LEAVE box (misc_scripts/054_Fight_State.lua).
if ataxiaLeave and ataxiaLeave.command then
  ataxiaLeave.command(matches[2])
elseif ataxiaEcho then
  ataxiaEcho("The leave key is not loaded (misc_scripts/055_Leave.lua).")
end
