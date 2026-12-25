--[[mudlet
type: alias
name: SHROOM
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^shroom$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a mushroom in the kitbag") then return end
send("cq all;g mushroom from kitbag;attach mushroom to monolith")