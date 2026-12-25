--[[mudlet
type: alias
name: Portal
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^pwan$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a wand", "Yours: POINT <wand> AT <name>.") then return end
send("point wand409987 at " ..target)