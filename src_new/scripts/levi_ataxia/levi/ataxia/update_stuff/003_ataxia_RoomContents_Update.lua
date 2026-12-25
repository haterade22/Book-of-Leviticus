--[[mudlet
type: script
name: ataxia_RoomContents_Update
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Gmcp Related
- Update Stuff
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
eventHandlers:
- gmcp.Char.Items.List
- gmcp.Char.Items.Remove
- gmcp.Char.Items.Add
]]--

--[[mudlet
type: script
name: ataxia_RoomContents_Update
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Gmcp Related
- Update Stuff
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
eventHandlers:
- gmcp.Char.Items.List
- gmcp.Char.Items.Remove
- gmcp.Char.Items.Add
]]--

-- IRONBEARD GIVES GIFTS (2026-12-21, user: "Do not target Ironbeard in the wades. He is only there to give us gifts").
-- OURS, that day 10:07: he walked in, "just gave you a stocking!", we attacked, and he fought back for 14 s. So in a
-- wade he is no denizen: not a target, not learned, not counted. ONE EXCEPTION: a ripple whose Objective is "defeat
-- Ironbeard, the Magnanimous" (OURS, 10:12, ripple 25). There he blocks the way and hits us, and the ripple ends only with him.
-- `ataxiaTemp.giftGiver`: his id while he stands in our room as a guest, for the attacks that hit the whole room (basher/001 ataxiaBasher_areaHeld).
-- When he walks in, the round that waits in the queue was built without him, and the game runs it: OURS, 2026-12-21, queued 10:07:23.397, he came .496,
-- our next round went out at 10:07:24.359 and the old one ran 6 ms later. So we build it again at once (the Add below).
function ataxiaBasher_isGiftGiver(name)
	if type(name) ~= "string" or not name:lower():find("^ironbeard") then return false end
	if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return false end
	local boss = ataxia.mnemosyne and ataxia.mnemosyne.run and ataxia.mnemosyne.run.boss
	if type(boss) == "string" and boss ~= "" then return not boss:lower():find("ironbeard", 1, true) end
	return ataxiaTemp ~= nil and ataxiaTemp.mnemWavesRipple == true -- no objective read yet (a restart in his ripple): he may be the boss
end

-- WHO DIED (2026-12-24). "You have slain <name>, retrieving the corpse." has no id, and our `target` stood in for it: in 226 of 2,766 kills
-- (OURS, the wades of 2026-12-21 to -24) another denizen was the dead one, so a room that an escape left alive could rank as cleared while its
-- denizen lived. The game names the dead one just before that line (0 to 7 ms as a rule, at most 224): a room Remove of "the corpse of <name>", icon
-- "deadbody", with the denizen's own id. Two can die in one moment, so a short list; each line takes the first of its name. nil = none was named.
local CORPSE_LEAD = 1 -- s
local function corpseGone(item)
	if type(item) ~= "table" or item.icon ~= "deadbody" or type(item.name) ~= "string" or not tonumber(item.id) then return end
	local t, keep = getEpoch and getEpoch() or 0, {}
	for _, c in ipairs(type(ataxiaTemp.corpses) == "table" and ataxiaTemp.corpses or {}) do
		if t >= c.at and t - c.at <= CORPSE_LEAD then keep[#keep + 1] = c end
	end
	keep[#keep + 1] = { id = tonumber(item.id), name = item.name:lower(), at = t }
	ataxiaTemp.corpses = keep
end

function ataxia_corpseId(name)
	local list = ataxiaTemp and ataxiaTemp.corpses
	if type(name) ~= "string" or type(list) ~= "table" then return nil end
	local want, t = "the corpse of " .. name:lower(), getEpoch and getEpoch() or 0
	for i, c in ipairs(list) do
		if c.name == want and t >= c.at and t - c.at <= CORPSE_LEAD then table.remove(list, i); return c.id end
	end
	return nil
end

-- "a large wall of ice": the item that stands in a room for each icewall in it. OURS, the 12 raw wade records of 2026-12-21 to 12-24: it was in the
-- room's List at 185 of 185 "An icewall is here" lines, and a wall that left the List (29 times) came back only with a new wall (4 times).
-- The SKY above a room has the room's number and lists no wall (37 of 37 takeoffs).
function ataxia_isIcewall(name)
	return type(name) == "string" and name:find("wall of ice", 1, true) ~= nil
end

-- Ironbeard himself, alive, as our guest: his id, else nil. ("Ironbeard's armband" is an item, and its name begins like his.)
local function guestId(item)
	local flags = type(item) == "table" and item.attrib
	if type(flags) ~= "string" or not flags:find("m", 1, true) or flags:find("d", 1, true) then return nil end
	return ataxiaBasher_isGiftGiver(item.name) and tonumber(item.id) or nil
end

function ataxia_RoomContents_Update(event)
	--Create the table if it's not already there.
   ataxiaBasher_invalidateStormhammer()
	ataxia.denizensHere = ataxia.denizensHere or {}
	atempDenizens = atempDenizens or {}
	waterGuards = waterGuards or {}
  if not gmcp.Char or not gmcp.Char.Items or not gmcp.Char.Items.List then return end
  -- A list is the room's only when it says "room": a container answers as "rep<id>" (v4.7.570), and
  -- that list must not replace the denizens here.
  -- Both flags describe the room we stand in, so only a room list starts them over (the loop below
  -- sets them again). This used to run on every item event while the last List was not the
  -- inventory's, so a denizen walking in cleared them with the wall or sigil still standing.
  if event == "gmcp.Char.Items.List" and gmcp.Char.Items.List.location == "room" then
    ataxia.lightwall = false
    ataxiaTemp.monolith = false
  end
	ataxiaBasher_skipRoom = false

	--For QL/Entering a room.
	if event == "gmcp.Char.Items.List" and gmcp.Char.Items.List.location == "room" then
		-- The profaned-soul set (v4.7.338) belongs to the room we just left: ids never repeat, so
		-- this is housekeeping, not correctness.
		if ataxiaBasher_profanedForget then ataxiaBasher_profanedForget() end
		ataxia.denizensHere, ataxiaTemp.giftGiver = {}, nil
		-- THE LIST'S ROOM (2026-12-14, Gemini review of the count rule). The swarm reads the stamp (009 S._roomListFresh).
		-- THE LIST COMES FIRST (2026-12-21): on a move the game sends the new room's List BEFORE its Room.Info (OURS, the
		-- wade 2026-12-21_094634: 822 of 823 room changes in part 1, 541 of 542 in part 2, 2 to 3 ms before it, at most
		-- 0.118 s). So this stamp names the room we are LEAVING, and the Room.Info that follows claims the List for the new
		-- room (ataxia_roomListClaim, below). A List that comes after the Room.Info (a look, the 1 in 823) stamps its room here.
		ataxiaTemp.denizensRoom = gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
		-- ...and when (Gemini review of the death ports, 2026-12-14): 009 S._roomListProven needs a List AFTER the arrival.
		ataxiaTemp.denizensRoomAt = getEpoch and getEpoch() or nil
		ataxiaTemp.denizensListPending = { room = ataxiaTemp.denizensRoom, at = ataxiaTemp.denizensRoomAt }
		ataxiaTemp.denizensRoomClaimed = nil
		atempDenizens = {}
		ataxiaTemp.goldInRoom = false
		-- The icewalls in this List, and when it came (mnemosyne/009 S._wallNoteCheck). S.onRoomInfo sets nil (not known) in the sky.
		ataxiaTemp.icewallsHere, ataxiaTemp.icewallsAt, ataxiaTemp.icewallGoneAt = 0, ataxiaTemp.denizensRoomAt, nil
		local ignoreCount = 0
		for i,v in pairs(gmcp.Char.Items.List.items) do
			if ataxia_isIcewall(v.name) then ataxiaTemp.icewallsHere = ataxiaTemp.icewallsHere + 1 end
      if v.name:find("lightwall") then
        ataxia.lightwall = true 
      elseif v.name:find("monolith") then
        ataxiaTemp.monolith = true
			-- attrib is a flag-SET string (m=monster, d=dead, t=takeable, x=should-not-be-targeted,
			-- loyal to city/player...), so test membership, not whole-string equality. Exclude x
			-- (protected/loyal NPCs -- attacking them draws aggro/bounties and the auto-learn block
			-- below would write them to the persistent targetList) and d (corpses). `not find("d")`
			-- supersedes the old exact `~= "mdt"`, which missed d/md/dt combos.
			-- OUR OWN MOUNTS ARE NOT DENIZENS (v4.7.335, user: "These need to be not on the kill
			-- list as they are our mounts"). Excluded BY ID, learned from the mounts listing --
			-- never by name, because "a massive dire wolf" and "a lean grizzly bear" are real
			-- denizens and a keyword would blacklist every wild one. See basher/013_Mounts.
			elseif ataxiaBasher_isMount and ataxiaBasher_isMount(v.id) then
				-- skipped: not a target, not auto-learned, not counted as a denizen in the room
			elseif ataxiaBasher_isGiftGiver(v.name) then
				ataxiaTemp.giftGiver = guestId(v) or ataxiaTemp.giftGiver -- skipped the same way
			elseif v.attrib and not v.attrib:find("x") and not v.attrib:find("d")
			   and v.attrib ~= "t" and v.icon ~= "guard" then
				ataxia.denizensHere[tonumber(v.id)] = v.name
				
				if (v.name == "a guarded firewall" or v.name == "an audacious guardsman" or v.name == "a Vault guardian") and not table.contains(waterGuards, v.id) and #waterGuards < 10 and beckonGuards then
					send("beckon "..v.id)
					table.insert(waterGuards, v.id)
				-- These two read `waterguards`, which nothing defines (the list is waterGuards, above). Mudlet
				-- 5.1.1's table.contains answers false for a non-table, so the dedupe never saw a guard it
				-- had already saluted or grabbed, and a Mudlet whose table.contains walks pairs() threw here.
				elseif v.name == "an audacious guardsman" and not table.contains(waterGuards, v.id) and #waterGuards < 10 and saluteGuards then
					send("wsalute "..v.id)
					table.insert(waterGuards, v.id)
				elseif v.name == "a Coterie councillor" and not table.contains(waterGuards, v.id) and #waterGuards < 15 and saluteGuards then
					sendAll("grab "..v.id,false)
					table.insert(waterGuards, v.id)
				elseif v.name == "a Coterie councillor" and not table.contains(waterGuards, v.id) and #waterGuards < 10 and beckonGuards then
					sendAll("give document to "..v.id, "g document")
					table.insert(waterGuards, v.id)
				end
				
				atempDenizens[tonumber(v.id)] = v.name
				
			elseif v.icon == "coin" then
				ataxiaTemp.goldInRoom = true
      elseif table.contains(item_Pickup, v.name) then
        send("get "..v.id,false)
			end
		end

		-- Auto-learn: when basher is active, add new denizens to this area's targetList.
		-- Keyed via ataxiaBasher_areaKey(), NOT gmcp's area: in Mnemosyne that pins to "" (the
		-- key the tower has always used), so the incurable-dementia boon reporting a hallucinated
		-- real area cannot scatter tower denizens into a genuine hunting list on disk -- and the
		-- lookup side (search_targets) agrees, so we still find things to attack.
		if ataxiaBasher.enabled and ataxiaBasher.autoLearn and gmcp.Room and gmcp.Room.Info then
			local area = ataxiaBasher_areaKey and ataxiaBasher_areaKey() or gmcp.Room.Info.area
			ataxiaBasher.targetList = ataxiaBasher.targetList or {}
			if not ataxiaBasher.targetList[area] then
				ataxiaBasher.targetList[area] = {}
			end
			for _, name in pairs(ataxia.denizensHere) do
				if not table.contains(ataxiaBasher.targetList[area], name)
				   and not ataxiaBasher_isOwnDenizen(name)
				   and not (ataxiaBasher_keptOff and ataxiaBasher_keptOff(name)) then -- [R] in `bash room` (basher/001)
					table.insert(ataxiaBasher.targetList[area], name)
				end
			end
		end

	--Remove (either by leaving, or dying)
	elseif event == "gmcp.Char.Items.Remove" then
		if gmcp.Char.Items.Remove.location == "room" then corpseGone(gmcp.Char.Items.Remove.item) end
		if ataxiaTemp.giftGiver and ataxiaTemp.giftGiver == tonumber(gmcp.Char.Items.Remove.item.id) then ataxiaTemp.giftGiver = nil end
		for i,v in pairs(ataxia.denizensHere) do
      
			if tonumber(i) == tonumber(gmcp.Char.Items.Remove.item.id) then
				ataxia.denizensHere[i] = nil
      if ataxiaBasher.enabled then ataxiaBasher_invalidateStormhammer() end
			end
    
      
      if ataxiaTemp.retarget and tonumber(i) == ataxiaTemp.retarget then
        ataxiaTemp.retarget = nil
        ataxiaTemp.retargetsecond = nil
        if ataxiaTemp.mobshieldtimer then killTimer(ataxiaTemp.mobshieldtimer); ataxiaTemp.mobshieldtimer = nil end
      end
		end
		-- Room only (v4.7.706): our own PUT takes a coin out of the INVENTORY, and the room's gold is still there.
		if gmcp.Char.Items.Remove.item.icon == "coin" and gmcp.Char.Items.Remove.location == "room" then
			ataxiaTemp.goldInRoom = false
    -- Room only: a carried sigil leaving the inventory says nothing about the room we stand in.
    elseif gmcp.Char.Items.Remove.location == "room" and gmcp.Char.Items.Remove.item.name == "a monolith sigil" then
      ataxiaTemp.monolith = false
    elseif gmcp.Char.Items.Remove.location == "room" and gmcp.Char.Items.Remove.item.name == "a lightwall" then
      ataxia.lightwall = false
    elseif gmcp.Char.Items.Remove.location == "room" and ataxia_isIcewall(gmcp.Char.Items.Remove.item.name) and ataxiaTemp.icewallsHere then
      ataxiaTemp.icewallsHere = math.max(0, ataxiaTemp.icewallsHere - 1)
      ataxiaTemp.icewallGoneAt = getEpoch and getEpoch() or nil
		end		
		
	--Add the denizen. Only for an Add: an inventory List reaches this chain too, and it used to run
	--this branch on the last Add received, putting a wall or denizen from a room we had left into
	--this one (and throwing if no Add had arrived yet).
	elseif event == "gmcp.Char.Items.Add" then
		-- Same flag-set membership as the List loop above: require attrib (nil-guard the List loop
		-- had but this Add path lacked), exclude x (loyal/protected) and d (dead -- the Add path
		-- never checked d before, so a corpse Added to the room became an attackable "denizen").
		local guest = gmcp.Char.Items.Add.location == "room" and guestId(gmcp.Char.Items.Add.item)
		if guest and ataxiaTemp.giftGiver ~= guest then
			ataxiaTemp.giftGiver = guest
			if ataxiaBasher_guestCame then ataxiaBasher_guestCame() end -- before the new round: it reads the stamps
			if ataxiaBasher_requeueNow then ataxiaBasher_requeueNow("Ironbeard came as a guest") end
		end
		if gmcp.Char.Items.Add.location == "room" and gmcp.Char.Items.Add.item.attrib
		   and not gmcp.Char.Items.Add.item.attrib:find("x") and not gmcp.Char.Items.Add.item.attrib:find("d")
		   and gmcp.Char.Items.Add.item.attrib ~= "t" and gmcp.Char.Items.Add.item.icon ~= "guard"
		   -- Our own mount following us in is no denizen (2026-12-14, Gemini review: the List skipped it by id,
		   -- the Add did not, and the count rule read it as a third denizen). Same test as the List (v4.7.335).
		   and not (ataxiaBasher_isMount and ataxiaBasher_isMount(gmcp.Char.Items.Add.item.id))
		   and not ataxiaBasher_isGiftGiver(gmcp.Char.Items.Add.item.name) then
			-- A number, as the List writes it (2026-12-24): under the game's text id, `denizensHere[target]` missed everybody who walked in.
			local newId = tonumber(gmcp.Char.Items.Add.item.id) or gmcp.Char.Items.Add.item.id
			ataxia.denizensHere[newId] = gmcp.Char.Items.Add.item.name
			atempDenizens[newId] = gmcp.Char.Items.Add.item.name
		end
		-- Room only (v4.7.708): a coin that lands in our inventory (the Prosperian attractor's) is no gold on the ground,
		-- and a round's GET for it was refused ("I see no "gold" to take.").
		if gmcp.Char.Items.Add.item.icon == "coin" and gmcp.Char.Items.Add.location == "room" then
			if ataxiaBasher.enabled then
				ataxiaTemp.goldInRoom = true
				ataxiaTemp.goldInRoomAt = getEpoch and getEpoch() or nil -- clean-up/014 asks: the attractor's own coin?
			end
		end
		if gmcp.Char.Items.Add.item.name == "a lightwall" then
			ataxia.lightwall = true
    elseif gmcp.Char.Items.Add.location == "room" and gmcp.Char.Items.Add.item.name == "a monolith sigil" then
      ataxiaTemp.monolith = true
    elseif gmcp.Char.Items.Add.location == "room" and ataxia_isIcewall(gmcp.Char.Items.Add.item.name) and ataxiaTemp.icewallsHere then
      ataxiaTemp.icewallsHere = ataxiaTemp.icewallsHere + 1
		end
    
	end

	--Trigger the update of the list (debounced to coalesce rapid GMCP item changes).
	if not ataxiaTemp._targetsUpdatePending then
		ataxiaTemp._targetsUpdatePending = true
		tempTimer(0, function()
			ataxiaTemp._targetsUpdatePending = nil
			-- Reconcile the per-denizen combat-state table with the room (add newcomers,
			-- drop the departed/dead) before anyone reacts to "targets updated".
			if ataxiaBasher_dsSync then ataxiaBasher_dsSync() end
			raiseEvent("targets updated")
			ataxia_Update_RoomContents()
		end)
	end

end

function ataxia_Update_RoomContents() 
  if (ataxia.usegui == nil or ataxia.usegui == true) and ataxiagui.roomConsole then
    ataxiagui.roomConsole:clear()
    ataxiagui.roomConsole:setFontSize(7)
  elseif zgui then
    clearUserWindow("roomDenizensDisplay")
    zgui.showRoomInfo()
  end

	for id, denizen in pairs(ataxia.denizensHere) do
    if (ataxia.usegui == nil or ataxia.usegui == true) and ataxiagui.roomConsole then
		  ataxiagui.roomConsole:cecho("\n<a_darkcyan>[<DodgerBlue>"..string.rep(" ", 6-string.len(id))..id.."<a_darkcyan>] <NavajoWhite>"..denizen:title())
    else
      cecho("roomDenizensDisplay", "\n<a_darkcyan>[<DodgerBlue>"..string.rep(" ", 6-string.len(id))..id.."<a_darkcyan>] <NavajoWhite>"..denizen:title())
    end
	end
end

function mob_isHere(what)
	local found = false
	for id, name in pairs(ataxia.denizensHere) do
		if id == what or name:title() == what:title() then
			found = true
			return true
		end
	end
	if not found then return false end
end

-- THE ROOM.INFO CLAIMS THE LIST THAT CAME BEFORE IT (2026-12-21). On a move the game sends the new room's
-- Char.Items.List first and its Room.Info 2 to 3 ms later (OURS, the wade 2026-12-21_094634: 822 of 823 room
-- changes in part 1 and 541 of 542 in part 2; the gap at most 0.118 s, 99 of 100 under 0.035 s). The List
-- stamped the room we were leaving, so the swarm (009 S._roomListFresh) refused it for 2 s, 147 times in that
-- part 1 ("no denizen list for this room in 2 s"). A Room.Info of ANOTHER room, ROOM_LIST_LEAD s or less after a
-- List with no Room.Info between them, makes that List this room's: denizensRoom, denizensRoomAt (now) and
-- denizensRoomClaimed (009 S.onRoomInfo lifts denizensRoomAt to the arrival, so S._roomListProven holds too).
-- Every Room.Info spends the List; a re-push of the same room (a QL) keeps it. The cost: a look's List of the
-- old room, then a move whose List comes AFTER its Room.Info, within ROOM_LIST_LEAD: the old room's list counts
-- here until the new List comes (no such case in the wade above). Called on every Room.Info (the handler below)
-- and by each reader first (009), because Mudlet's order of the Room.Info handlers is not ours to pick.
-- Session state only (ataxiaTemp). True when it claimed the List now.
local ROOM_LIST_LEAD = 0.25
function ataxia_roomListClaim()
  local T = ataxiaTemp
  if type(T) ~= "table" then return false end
  local cur = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.num
  if cur == nil then return false end
  local p = T.denizensListPending
  if type(p) == "table" and cur ~= p.room then
    T.denizensListPending = nil
    local t = getEpoch and getEpoch() or nil
    local at = tonumber(p.at)
    if t and at and t - at <= ROOM_LIST_LEAD and T.denizensRoom == p.room then
      T.denizensRoom, T.denizensRoomAt, T.denizensRoomClaimed = cur, t, cur
      return true
    end
  end
  if T.denizensRoomClaimed ~= nil and T.denizensRoomClaimed ~= cur then T.denizensRoomClaimed = nil end
  return false
end

ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.roomListClaimH then pcall(killAnonymousEventHandler, ataxiaTemp.roomListClaimH) end
ataxiaTemp.roomListClaimH = registerAnonymousEventHandler("gmcp.Room.Info", function() pcall(ataxia_roomListClaim) end)
