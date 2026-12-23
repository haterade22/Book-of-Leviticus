--[[mudlet
type: alias
name: Remove Unranked/Retired
hierarchy:
- Levi_Ataxia
- Ataxia
- NDB
- Actions
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^an remove (rank|level) (\d+)$
command: ''
packageName: ''
]]--

local remove = {}
local cat, num = matches[2], tonumber(matches[3])

for i,v in pairs(ataxiaNDB.players) do
	if cat == "rank" then
		if v.xp_rank == nil or v.xp_rank == 0 or v.xp_rank > num then
			table.insert(remove, v.name)
			ataxiaNDB.players[v.name] = nil
		end
	else
		if not v.level or v.level < num then
			table.insert(remove, v.name)
			ataxiaNDB.players[v.name] = nil
		end		
	end
end
table.sort(remove)
-- A name that is gone keeps no highlight, and the file on the disk gets the same list (until v4.7.802 they came back when the
-- client closed before the next whole save).
for _, name in ipairs(remove) do
	local trig = ataxiaNDB.highlightTriggers and ataxiaNDB.highlightTriggers[name]
	if trig then
		killTrigger(trig)
		ataxiaNDB.highlightTriggers[name] = nil
	end
end
if #remove > 0 then ataxia_saveSettings(false) end

ataxiaEcho("Removed a total of <green>"..#remove.."<NavajoWhite> unranked people from the database:\n - "..
	table.concat(remove, ", ")..".")
send(" ")
