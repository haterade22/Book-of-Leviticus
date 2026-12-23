--[[mudlet
type: alias
name: GUT
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^gu$
command: ''
packageName: ''
]]--

-- `gu` is also the egg hunt's get (egghunt/001): this one is the dragon's.
local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""
if not cls:find("Dragon") then return end
expandAlias("kconfig bashing attackcommand stand/wield shield/gut &tar")