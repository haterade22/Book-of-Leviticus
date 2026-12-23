--[[mudlet
type: script
name: Harvester Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Harvesting/Crafting
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- abext and abextm, on each prompt. Until v4.7.806 line one read a global that does not exist (`speedWalkCounter`), so every prompt was a
-- Lua error and no EXTRACT ever went out. One EXTRACT, then wait for its line (triggers extraction/004 and 005 mark the room and the walk
-- goes on); a line that never comes is asked again EXTRACT_WAIT s later, and after EXTRACT_TRIES the room counts as done.
local EXTRACT_WAIT, EXTRACT_TRIES = 4, 3
function ataxiaExtractor_check()
	if not (mmp.speedWalkCounter < 1 or mmp.paused) then return end
	local room, area = gmcp.Room.Info.num, gmcp.Room.Info.area
	local mineral = ataxiaExtraction and ataxiaExtraction[area]
	if harvested_in_room_stuff() then
		if mmp.paused then mmp.pause("off") else ataxiaBasher_nextRoom() end
		return
	elseif not mineral then
		ataxiaEcho("No mineral known for "..tostring(area)..". <green>ext<NavajoWhite> looks (it sends MINERALS); then start again.")
		disable_extractor()
		return
	end
	local ask = ataxiaTemp.extractAsk
	if not ask or ask.room ~= room then ask = { room = room, tries = 0, at = 0 } end
	ataxiaTemp.extractAsk = ask
	if getEpoch() - ask.at < EXTRACT_WAIT or not canBals() then return end
	if ask.tries >= EXTRACT_TRIES then
		ataxiaEcho("No answer to EXTRACT here: on to the next room.")
		ataxiaHarvester_harvested()
		return
	end
	ask.tries, ask.at = ask.tries + 1, getEpoch()
	send("extract "..mineral, false)
end

function ataxiaHarvester_check()
	if (mmp.speedWalkCounter < 1 or mmp.paused) then
		if #harvest_in_room == 0 and not harvested_in_room_stuff() then
			get_room_harvestables()
		elseif #harvest_in_room > 0 then
			ataxiaHarvester_harvest()
		else
			autoHarvest_rooms = autoHarvest_rooms or {}
			if not table.contains(autoHarvest_rooms, gmcp.Room.Info.num) then table.insert(autoHarvest_rooms, gmcp.Room.Info.num) end
			if mmp.paused then
				ataxiaHarvester_harvested()
				mmp.pause("off")
			elseif not ataxiaHarvester_manual_harvesting and #ataxiaBasher_path > 0 then
				harvest_in_room = {}
				expandAlias("goto "..ataxiaBasher_path[1])
			elseif not ataxiaHarvester_manual_harvesting then
				disable_harvester()
			end
		end
	end
end

function get_room_harvestables()
	harvest_in_room = {}
	ataxiaTemp.riftContents = ataxiaTemp.riftContents or {}
	get_herbHarvestTable()

	if table.contains(env_to_get, gmcp.Room.Info.environment) then
		local herb = ""
		for i,v in pairs(env_to_get[gmcp.Room.Info.environment]) do
			herb = v:gsub("harvest ", "")
			ataxiaTemp.riftContents[herb] = ataxiaTemp.riftContents[herb] or 0
			table.insert(harvest_in_room, v)
		end
		ataxiaHarvester_harvest()
	else
		ataxiaHarvester_harvested()
		ataxiaHarvester_harvester()
		mmp.pause("off")
	end
end

function ataxiaHarvester_harvester()
	if #ataxiaBasher_path > 0 and not ataxiaHarvester_manual_harvesting then
		harvest_in_room = {}
		harvest_goto = ataxiaBasher_path[1]
		expandAlias("goto "..ataxiaBasher_path[1], false)
	elseif not ataxiaHarvester_manual_harvesting then
		disable_harvester()
	end
end

function ataxiaHarvester_harvest()
	if #harvest_in_room > 0 then
		
		if canBals() then
			ataxiaHarvester_harvested()
			send(harvest_in_room[1])
		end
	else
		ataxiaHarvester_harvested()
		ataxiaHarvester_harvester()
	end
end

function harvested_in_room_stuff()
	if not autoHarvest_rooms then autoHarvest_rooms = {} end
	if table.contains(autoHarvest_rooms, gmcp.Room.Info.num) then
		return true
	else
		return false
	end
end

function ataxiaHarvester_harvested()
	if autoHarvesting or autoExtracting then
		autoHarvest_rooms = autoHarvest_rooms or {}
		if not table.contains(autoHarvest_rooms, gmcp.Room.Info.num) then table.insert(autoHarvest_rooms, gmcp.Room.Info.num) end
		if not ataxiaHarvester_manual_harvesting and not ataxiaHarvester_manual_extracting then
			for i,v in pairs(ataxiaBasher_path) do
				if tonumber(gmcp.Room.Info.num) == v then
					table.remove(ataxiaBasher_path, i)
					break
				end
			end
		end
	end
end


function get_herbHarvestTable()
	env_to_get = {
		["Desert"] = {"harvest pear"},
		["Forest"] = {"harvest elm", "harvest echinacea", "harvest ginseng", "harvest lobelia", "harvest myrrh", "harvest ginger"},
		["Freshwater"] = {"harvest kelp"},
		["Garden"] = {"harvest elm", "harvest echinacea", "harvest ginseng", "harvest lobelia", "harvest myrrh", "harvest ginger"},
		["Grasslands"] = {"harvest goldenseal", "harvest slipper",},
		["Hills"] = {"harvest bayberry", "harvest hawthorn"},
		["Jungle"] = {"harvest skullcap", "harvest kola", "harvest kuzu"},
		["Mountains"] = {"harvest valerian"},
		["Natural underground"] = {"harvest bloodroot", "harvest irid"},
		["Ocean"] = {"harvest kelp"},
		["River"] = {"harvest kelp"},
		["Swamp"] = {"harvest ash", "harvest bellwort", "harvest cohosh",},
		["Valley"] = {"harvest sileris"},
	}
end