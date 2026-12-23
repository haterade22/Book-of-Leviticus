--[[mudlet
type: script
name: Heartseed Management
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
- Priority-related
- Swaps
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--Borrowed from wundersys, and cleaned up to be more readible.
--Couldn't be bothered figuring it out, myself.
local fakeApply = fakeApply or false

--For handling automatic fake applies. Probably more reliable than manualling it for most people.
function ataxia_heartseedMendCheck(event, aff)
	local affl = {"brokenrightleg", "brokenleftleg", "brokenrightarm", "brokenleftarm"}
	if event == "aff cured" and ataxiaTemp.heartseedMode then
		if table.contains(affl, aff) then
			fakeApply = true
			if ataxiaTables.limbTimers.fakeApplyTimer then killTimer(ataxiaTables.limbTimers.fakeApplyTimer); ataxiaTables.limbTimers.fakeApplyTimer = nil end
			ataxiaTables.limbTimers.fakeApplyTimer = tempTimer(1.9, [[fakeApply = false; ataxiaTables.limbTimers.fakeApplyTimer = nil]])
		end
	end
end

--Will apply fake, in an attempt to bait the Sylvan to heartseed.			
function ataxia_heartseedFake()
	if ataxiaTemp.heartseedMode and fakeApply then
		if not affed("heartseed") then
			if affed("damagedrightleg") or affed("damagedleftleg") then
				send("apply mass to legs")
			elseif affed("damagedleftarm") or affed("damagedrightarm") then
				send("apply mass to arms")
			end
		end
		fakeApply = false
	end
end
	
-- The eight names that ataxia_heartseedDisable parks at 26, which the game reads as "ignored".
local PARKED = { "damagedleftleg", "damagedrightleg", "mangledleftleg", "mangledrightleg",
  "damagedleftarm", "damagedrightarm", "mangledleftarm", "mangledrightarm" }

-- THE PARK ENDS WITH THE SYLVAN (v4.7.805). The only release was a cured heartseed with a damaged leg still up. After a fight that ended in
-- any other way the server ignored every damaged and mangled arm and leg on that set, through our death and the next login. So: while one
-- of the eight is a live swap (ataxia/002), look every WATCH s, and put it back when no Sylvan is among those who hit us or is our target in
-- this room. A restore that cannot go now (no link, the set not known, the bash set in force) is tried again at the next look.
local WATCH = 5
function ataxia_heartseedWatch()
	ataxiaTemp.heartseedWatch = nil
	local live = {}
	for _, aff in ipairs(PARKED) do
		if ataxia_prioLive and ataxia_prioLive(aff) then live[#live + 1] = aff end
	end
	if #live == 0 then return end
	-- Nobody is logged in yet after a start of Mudlet: the lines would land on the name or password prompt.
	local inGame = gmcp and gmcp.Char and (gmcp.Char.Name or gmcp.Char.Status)
	if inGame and not (Algedonic and Algedonic.classHere and Algedonic.classHere("Sylvan")) then
		for _, aff in ipairs(live) do
			-- After a crash the saved table can be older than the live file and say the default; the restore would believe it.
			if ataxia.curingprio and ataxia.curingprio[aff] == ataxia_defaultPrioAff(aff) then ataxia.curingprio[aff] = nil end
			ataxia_restorePrio(aff)
		end
	end
	ataxiaTemp.heartseedWatch = tempTimer(WATCH, ataxia_heartseedWatch)
end
-- A swap outlives a restart in its file, so look once at each load too.
if ataxiaTemp.heartseedWatch then killTimer(ataxiaTemp.heartseedWatch) end
ataxiaTemp.heartseedWatch = tempTimer(WATCH, ataxia_heartseedWatch)

--Turn limb curing off if a Sylvan is hitting us (or, with no attacker known, is our target)
function ataxia_heartseedDisable(event, aff)
	local affl = {"damagedleftleg", "damagedrightleg", "damagedleftarm", "damagedrightarm"}
	if event == "aff gained" and ataxiaTemp.heartseedMode and ataxia_facingClass() == "Sylvan" then
		if table.contains(affl, aff) then
			for _, name in ipairs(PARKED) do ataxia_setAffPrio(name, 26) end
			if not ataxiaTemp.heartseedWatch then ataxiaTemp.heartseedWatch = tempTimer(WATCH, ataxia_heartseedWatch) end
		end
	end		
end
registerAnonymousEventHandler("aff gained", "ataxia_heartseedDisable")

--Turn limb curing back on.
function ataxia_heartseedCured(event, aff)
	if event == "aff cured" and aff == "heartseed" then
		if ataxiaTemp.heartseedMode then
			for _, name in ipairs(PARKED) do ataxia_restorePrio(name) end
		end
	end
end

registerAnonymousEventHandler("aff cured", "ataxia_heartseedCured")