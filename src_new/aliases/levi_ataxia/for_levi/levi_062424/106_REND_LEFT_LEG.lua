--[[mudlet
type: alias
name: REND LEFT LEG
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^oll$
command: ''
packageName: ''
]]--

-- The Dragon round with the rend on this limb (dragon/002).
if dragonOffense then dragonOffense.dispatch("solo", "left leg") end
