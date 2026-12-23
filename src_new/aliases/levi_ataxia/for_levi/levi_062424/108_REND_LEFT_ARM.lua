--[[mudlet
type: alias
name: REND LEFT ARM
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^ola$
command: ''
packageName: ''
]]--

-- The Dragon round with the rend on this limb (dragon/002).
if dragonOffense then dragonOffense.dispatch("solo", "left arm") end
