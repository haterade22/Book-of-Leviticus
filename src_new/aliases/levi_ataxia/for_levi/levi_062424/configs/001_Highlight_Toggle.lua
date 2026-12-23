--[[mudlet
type: alias
name: Highlight Toggle
hierarchy:
- Levi_Ataxia
- Ataxia
- NDB
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^anhl$
command: ''
packageName: ''
]]--

if ataxiaNDB.highlightNames then
	--Remove the highlights, and turn off the toggle. The names of `highlight <name> <colour>` stay, as after a login.
	ataxiaNDB.highlightNames = false
	ataxiaNDB_loadHighlights()
	ataxiaEcho("Disabled name highlighting. The names that you chose yourself with <green>highlight<NavajoWhite> stay.")
else
	--Begin highlighting again, and enable them all.
	ataxiaNDB.highlightNames = true
	ataxiaNDB_loadHighlights()
	ataxiaEcho("Enabled name highlighting.")
end
ataxia_saveSettings(false) -- typed by hand; the next login reads it (login/001)