--[[mudlet
type: alias
name: PROP
hierarchy:
- Levi_Ataxia
- Classes
- Knight
- RUNIE
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^prop$
command: ''
packageName: ''
]]--

-- `prop` is also the Sylvan propagations (sylvan_things/003).
if not ataxia_isClass("runewarden") then return end
send("cq all;dismount;wield totem;stand totem")