--[[mudlet
type: alias
name: LESSERFORM
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^hu$
command: ''
packageName: ''
]]--

send("clearqueue all;lesserform")
-- The mapper's settings are the player's own, and `mi` is MIND IMPATIENCE at the target (telepathy/007).
if not ataxia_isMaintainer() then return end
expandAlias("mconfig gallop true")
expandAlias("mi")
expandAlias("mconfig gare false")
