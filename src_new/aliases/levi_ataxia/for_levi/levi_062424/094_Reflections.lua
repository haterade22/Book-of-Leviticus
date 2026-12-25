--[[mudlet
type: alias
name: Reflections
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^wan$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("a wand", "Yours: POINT <wand> AT ME.") then return end
send("cq all;clearqueue all;queue addclear freestand point  wand234800 at me")