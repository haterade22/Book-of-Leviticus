--[[mudlet
type: alias
name: Set Colours of Orgs
hierarchy:
- Levi_Ataxia
- Ataxia
- NDB
- Configs
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^anhl (\w+) (\w+)$
command: ''
packageName: ''
]]--

local cities = {"Ashtan", "Cyrene", "Eleusis", "Hashan", "Mhaldor", "Targossas", "Rogues", "Enemies"}

local city, colour = "", ""

if table.contains(cities, matches[2]:title()) then
	city = matches[2]:title()
	colour = matches[3]
elseif table.contains(cities, matches[3]:title()) then
	city = matches[3]:title()
	colour = matches[2]
else
	ataxiaEcho("That is not a valid option, please choose from: <green>Ashtan, Cyrene, Eleusis, Enemies, Hashan, Mhaldor, Rogues, or Targossas.")
end

if city ~= "" then
	if table.contains(color_table, colour) then
		ataxiaEcho(city.." will now be highlighted in <"..colour..">"..colour..".")
		if city ~= "Enemies" then
			ataxiaNDB_updateHighlights(city, colour)
		else
			ataxiaNDB.highlighting.Enemies = colour -- until v4.7.802 it said the new colour and stored nothing
			if ataxiaNDB.highlightPriority ~= "enemies" then ataxiaEcho("Shown only with <green>an prio enemies<NavajoWhite>; the priority is city now.") end
			ataxiaNDB_enemyHighlights()
		end
		ataxia_saveSettings(false) -- typed by hand, and a hunt does not save the name database
	else
		ataxiaEcho("That is not a valid colour to choose from.")
	end
end