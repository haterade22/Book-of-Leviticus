--[[mudlet
type: trigger
name: MIND THROWN
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'no'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 0
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You are jolted violently (\w+)wards by powers unseen.$
  type: 1
]]--




	selectString(line,1)
	fg("black") bg("LightSkyBlue")
	resetFormat()
  
	-- A direction that is not here ("inwards") left the one of the last fight in dir_left, and the chase went there.
	local back = { southeast = "northwest", southwest = "northeast", northwest = "southeast", northeast = "southwest", north = "south",
		south = "north", up = "down", down = "up", east = "west", west = "east", ["in"] = "out", out = "in" }
	dir_left = back[matches[2]]

	if not string.find(matches[1], "tumble") then
		erAff("paralysis")
	end

	ataxia_boxEcho(target.." GOING BACK TO "..(dir_left or "?"), "black:green")

	-- CLEANUP BEFORE THE CHASE DECISION (v4.7.275) -- see 637_Target_Left.lua for the full
	-- reasoning. Chasing disabled means "do not follow", never "do not clean up": leaving
	-- the queue loaded fires our combo into an empty room.
	send("cq all")
	targetIshere = false
	enableTimer("TargetOutOfRoom")

	if ataxia_leaving and ataxia_leaving() then return end -- we leave (misc_scripts/055): no chase
	if not dir_left then return end
	if not chasing_Targets then cecho("<red>           -= Target chasing is currently disabled =-") return end
if jumping then
	sendAll("cq all", "queue addclear free mountjump "..dir_left)
  else

	sendAll("cq all", "queue addclear free "..dir_left)
end
	if tChaseTimer then
		killTimer(tostring(tChaseTimer))
 	end
 	tChaseTimer = tempTimer(2.5, [[tChaseTimer = nil]])

	if ataxiaTemp.tarTumble then ataxiaTemp.tarTumble = nil end
	if ataxiaTemp.tumbleTimer then killTimer(ataxiaTemp.tumbleTimer) end

	targetIshere = false
	enableTimer("TargetOutOfRoom")
	
	if ataxiaTemp.repeatOffence and not ataxiaTemp.doRepeat and chasing_Targets then
		enableTrigger("Repeat Offence")
	end
