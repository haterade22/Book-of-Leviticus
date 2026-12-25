--[[mudlet
type: alias
name: death horn
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^deathhorn$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a horn", "Yours: BLOW <item>.") then return end
send("blow 170111")