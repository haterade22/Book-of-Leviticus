--[[mudlet
type: alias
name: DROP
hierarchy:
- Levi_Ataxia
- General
- Shopkeeping
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^dro$
command: ''
packageName: ''
]]--

if not herbivore then return ataxiaEcho("No herb is set: name it first with `her <herb>`.") end
send("generosity;drop group all "..herbivore)