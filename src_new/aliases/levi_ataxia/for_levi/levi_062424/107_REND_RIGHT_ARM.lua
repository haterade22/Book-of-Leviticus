--[[mudlet
type: alias
name: REND RIGHT ARM
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^ora$
command: ''
packageName: ''
]]--

-- The Dragon round with the rend on this limb (dragon/002).
if dragonOffense then dragonOffense.dispatch("solo", "right arm") end
