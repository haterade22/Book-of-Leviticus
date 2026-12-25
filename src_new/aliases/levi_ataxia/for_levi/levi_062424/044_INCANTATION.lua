--[[mudlet
type: alias
name: INCANTATION
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^inc$
command: ''
packageName: ''
]]--

if ataxia_isMaintainer() then return expandAlias("kconfig bashing attackcommand stand/wield shield/incantation &tar") end -- see `gu`
if not (gmcp.Char.Status.class or ""):find("Dragon") then return end
if ataxiaBasher.dragonIncant then ataxiaEcho("The basher uses the incantation already.") return end
expandAlias("bash incant")
