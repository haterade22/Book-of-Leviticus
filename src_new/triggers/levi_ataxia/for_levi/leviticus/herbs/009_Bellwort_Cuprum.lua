--[[mudlet
type: trigger
name: Bellwort/Cuprum
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Remove Afflictions
- Herbs
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'yes'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 1
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^(\w+) eats a (cuprum flake|bellwort flower).$
  type: 1
- pattern: '1'
  type: 5
- pattern: (.*)
  type: 1
]]--

local name = multimatches[1][2]
if isTargeted(multimatches[1][2]) then
tdeliverance = false
	if anorexiaFailsafe then
		tAffs[lastFocus] = true
		ataxiaEcho("Backtracked anorexia being cured with last focus.")
		anorexiaFailsafe = nil
		lastFocus = nil
	end
  if passiveFailsafe then restorePassiveCure() end
	
	-- The next line names what this eat took: that one only, and the eat proves no anorexia (008) as any other does.
	local function took(aff)
		if targetAteProofV3 then targetAteProofV3() else erAff("anorexia") end
		if ataxia_noteCureV3 then ataxia_noteCureV3({ aff }, "anorexia") end   -- for a late party call (ataxia/001)
		erAff(aff)
	end
	if multimatches[3][1] == name .. " gives a sigh of relief." then
		took("retribution")
		-- (earworm is NOT a bellwort cure -- it is smoked, elm; WHATCURES, v4.7.372)
		-- V3: Definite cure (we know exactly what was cured)
	elseif tostring(multimatches[3][1]):match("^" .. name .. " shakes %a+ head and a look of clarity returns to %a+ eyes%.$") then
			took("lovers")
			-- V3: Definite cure (we know exactly what was cured)
	else
		targetAteWrapper("bellwort")
	end
	tBals.plant = false
  if tBals.timers.plant then killTimer(tBals.timers.plant) end
	if tAffs.mercury then
		erAff("mercury")
		tBals.timers.plant = tempTimer(1.9, [[tBals.plant = true; tBals.timers.plant = nil]])
	else
		tBals.timers.plant = tempTimer(1.3, [[tBals.plant = true; tBals.timers.plant = nil]])
	end
	targetIshere = true
end