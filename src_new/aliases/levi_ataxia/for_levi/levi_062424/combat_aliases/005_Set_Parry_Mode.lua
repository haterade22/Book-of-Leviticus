--[[mudlet
type: alias
name: Set Parry Mode
hierarchy:
- Levi_Ataxia
- Combat
- Combat Aliases
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^parryy (\w+)$
command: ''
packageName: ''
]]--

local x = matches[2]
local ok, later
if not ataxia.parrying then
	ataxia_createParry()
end

if x == "none" then
	ataxiaEcho("The automatic parry is off until the next login or the next `parryy <mode>`. <green>slc autoparry off<NavajoWhite> keeps it off.")
	ataxia.settings.use.parry = false
elseif x == "manual" then
	-- For this session only, as `pll` does: the saved mode (slc parry) comes back at the next login and when the basher starts; `parryy auto` saves adaptive.
	ataxia.settings.use.parry = true
	ataxia.parry = "manual"
	ataxiaEcho("Parrying method switched to manual.")
else
	ok, later = ataxia_setParryMode(x == "auto" and "adaptive" or x)
end

if ok then
	local why = ataxia_autoParryStart()
	ataxiaEcho("Parrying method switched to " .. (later and selfLimbDamage.config.parryModeSaved .. ", when the basher stops." or ataxia.parry .. ".")
		.. (why and " No parry goes out: " .. why .. "." or ""))
	ataxia_saveSettings(false)
elseif ok == false then
	ataxiaEcho("Invalid parrying method.")
	cecho("\n<white>AUTO  :            <green>The automatic parry: a changing mix over the limbs his class needs (slc shows it).")
	cecho("\n<white>STAND :            <green>Focus on parrying what will get/keep you standing.")
	cecho("\n<white>DEFEND:            <green>Focus on parrying what's closest to breaking, with weights.")
	cecho("\n<white>MANUAL:            <green>Manually set your parrying.")
	cecho("\n<white>RANDOM (ARM|LEG):  <green>Parries a random arm/leg. Has a 'cooldown' timer of 2.5 seconds between swaps.")
end