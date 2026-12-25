--[[mudlet
type: alias
name: Siren Song
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^sir$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a bottle") then return end
send("queue add free open bottle527390")