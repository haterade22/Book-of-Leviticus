--[[mudlet
type: alias
name: Set Highlight Prioritiy
hierarchy:
- Levi_Ataxia
- Ataxia
- NDB
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^an prio (enemies|city)$
command: ''
packageName: ''
]]--

local type, colour = matches[2], matches[3]

if ataxiaNDB.highlightPriority ~= matches[2] then
	ataxiaNDB.highlightPriority = matches[2]
	ataxiaEcho("Highlighting will give priority to "..ataxiaNDB.highlightPriority..".")
	ataxiaNDB_enemyHighlights()
	ataxia_saveSettings(false) -- typed by hand, and a hunt does not save the name database
else
	ataxiaEcho("Already prioritising highlighting of that.")
end
