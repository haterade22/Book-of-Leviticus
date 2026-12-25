--[[mudlet
type: alias
name: FURY
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^fur$
command: ''
packageName: ''
]]--

send("perform battlesong")
if partyrelay ~= false then send("pt FURY! INCREASE BAL AND EQ") end