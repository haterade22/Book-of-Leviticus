--[[mudlet
type: alias
name: DEFORM
hierarchy:
- Levi_Ataxia
- Classes
- Earth Lord
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^for$
command: ''
packageName: ''
]]--

send("clearqueue all;forsake earth;wear scalemail;wield shield")
if ataxia_isMaintainer() then -- the mapper's settings are the player's own; `mi` is MIND IMPATIENCE at the target
  expandAlias("mconfig gallop true")
  expandAlias("mi")
end
ataxia.settings.paused = false
