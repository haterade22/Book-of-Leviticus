--[[mudlet
type: alias
name: ENMESH
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^en$
command: ''
packageName: ''
]]--

-- `en` is also the Blademaster's evade to the north (blademaster/002).
if ataxia_isClass("blademaster") then return end
send("clearqueue all;enmesh "..target)