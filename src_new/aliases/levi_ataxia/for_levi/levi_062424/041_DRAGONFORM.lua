--[[mudlet
type: alias
name: DRAGONFORM
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^dra(?: (black|blue|gold|green|red|silver))?$
command: ''
packageName: ''
]]--

-- An elder dragon can take any colour: DRAGONFORM <COLOUR> (the maintainer, 2026-12-23). `dra blue` keeps the colour for the next `dra`.
if matches[2] and matches[2] ~= "" then ataxia.settings.dragonColour = matches[2] end
local colour = ataxia.settings.dragonColour
send("clearqueue all;tell "..ataxia.getMount().." come here;dragonform"..(colour and " "..colour or ""))
expandAlias("mconfig gallop false")
expandAlias("mconfig gare true")
ataxia.settings.paused = true
ataxiaEcho("System has been "..(ataxia.settings.paused and "<red>paused." or "<green>unpaused."))