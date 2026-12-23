--[[mudlet
type: alias
name: REND RIGHT LEG
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^orl$
command: ''
packageName: ''
]]--

-- The Dragon round with the rend on this limb (dragon/002).
if dragonOffense then dragonOffense.dispatch("solo", "right leg") end
