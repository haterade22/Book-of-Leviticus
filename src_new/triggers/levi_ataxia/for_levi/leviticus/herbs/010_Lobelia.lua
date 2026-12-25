--[[mudlet
type: trigger
name: Lobelia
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
- pattern: ^(\w+) eats (a lobelia seed|an argentum flake).$
  type: 1
- pattern: '1'
  type: 5
- pattern: (.*)
  type: 1
]]--

local name = multimatches[1][2]
if isTargeted(multimatches[1][2]) then
	if targetAteProofV3 then targetAteProofV3() else erAff("anorexia") end   -- the eat proves no anorexia (008)
	if anorexiaFailsafe then
		tAffs[lastFocus] = true
		ataxiaEcho("Backtracked anorexia being cured with last focus.")
		anorexiaFailsafe = nil
		lastFocus = nil
	end
  if passiveFailsafe then restorePassiveCure() end
	
	-- The next line names what this eat took: that one only.
	local function took(aff)
		if ataxia_noteCureV3 then ataxia_noteCureV3({ aff }, "anorexia") end   -- for a late party call (ataxia/001)
		erAff(aff)
	end
	if tostring(multimatches[3][1]):match("^" .. name .. " straightens, as if some great burden had been lifted from %a+ shoulders%.$") then
			took("guilt")
  elseif tostring(multimatches[3][1]):match("^" .. name .. " ceases %a+ violent trembling%.$") then
    took("whisperingmadness")
  elseif multimatches[3][1] == "The orange sparks playing across the skin of "..name.." go out."
    or multimatches[3][1] == "The orange sparks playing across the skin of "..name.." begin to gutter out." then
    -- This eat took horror, and other_things_fading/008 lowers the count on the same line. Only an Unnamable
    -- sees it. Charging the eat here too took a second affliction.
    erAff("anorexia")
	else
		targetAteWrapper("lobelia")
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