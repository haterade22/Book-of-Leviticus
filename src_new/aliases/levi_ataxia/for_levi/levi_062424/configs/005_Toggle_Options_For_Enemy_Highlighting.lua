--[[mudlet
type: alias
name: Toggle Options For Enemy Highlighting
hierarchy:
- Levi_Ataxia
- Ataxia
- NDB
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aneh (i|u|b)$
command: ''
packageName: ''
]]--

local x = { i = "italics", b = "bold", u = "underline" }
local opt = x[matches[2]]
if not ataxiaNDB.enemySettings[opt] then
	ataxiaNDB.enemySettings[opt] = true
	ataxiaEcho("Enemies <green>will now have <NavajoWhite>"..opt.." applied to it.")
else
	ataxiaNDB.enemySettings[opt] = false
	ataxiaEcho("Enemies <red>will no longer have <NavajoWhite>"..opt.." applied to it.")
end
if ataxiaNDB.highlightPriority ~= "enemies" then ataxiaEcho("Shown only with <green>an prio enemies<NavajoWhite>; the priority is city now.") end
ataxiaNDB_enemyHighlights()
ataxia_saveSettings(false) -- typed by hand, and a hunt does not save the name database