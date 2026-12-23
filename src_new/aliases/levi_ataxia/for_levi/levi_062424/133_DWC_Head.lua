--[[mudlet
type: alias
name: DWC Head
hierarchy:
- Levi_Ataxia
- Classes
- Knight
- RUNIE
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^xxx$
command: ''
packageName: ''
]]--

-- These read the limb count of the target: a player gets one here, a denizen has none.
if type(target) == "string" and not lb[target] then lb.initTarget(target) end
if not lb[target] then return ataxiaEcho("This attack is for a player: the target is a denizen.") end
dwcpriosheadprep()