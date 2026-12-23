--[[mudlet
type: alias
name: REND TORSO
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^oat$
command: ''
packageName: ''
]]--

-- The Dragon round with the rend on this limb (dragon/002).
if dragonOffense then dragonOffense.dispatch("solo", "torso") end
