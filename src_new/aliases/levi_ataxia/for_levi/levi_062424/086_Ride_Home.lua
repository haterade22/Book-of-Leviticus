--[[mudlet
type: alias
name: Ride Home
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^hom$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a mushroom in the pack") then return end
send("get mushroom from pack;put 50 monolith in pack;attach mushroom to monolith;say ride home")