--[[mudlet
type: trigger
name: Failsafe Haemophilia
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Remove Afflictions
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
- pattern: ^(\w+) does not yet bleed enough for you to unleash the coagulation.$
  type: 1
]]--

-- The ONE handler of the coagulation refusal (wave B2 review F5: shaman/013 had the same pattern and ran first; it is deleted).
-- A refusal says the target does not bleed enough; it does not say whether his haemophilia was cured unseen. So:
-- 1. The FIRST refusal (or one more than 60 s after the last): lower the belief to 99, under 028's gate (200), and keep
--    haemophilia. A new bleed line (teraile's +40, shaman/001; a DISCERN band) raises the belief again.
-- 2. A SECOND refusal within 60 s at a believed 140 or more: the bleed did not build although we believed it did, so the
--    haemophilia we believe was cured unseen: erase it and set the bleed to 0 (028's coagulationReady then stops the resend).
-- (Wave B2 fix review: erasing on the FIRST refusal turned group slickness off for the rest of a fight, since the group
-- round never bloodlets.) The line itself is not captured: live check 362.
if isTargeted(matches[2]) then
	ataxiaTemp = ataxiaTemp or {}
	local who = tostring(matches[2]):lower()
	local believed = tonumber(tAffs.bleed) or 0
	local last = ataxiaTemp.coagRefused
	local again = type(last) == "table" and last.who == who and getEpoch() - (last.at or 0) <= 60
	if again and believed >= 140 then
		erAff("haemophilia")
		tAffs.bleed = 0
		ataxiaTemp.coagRefused = nil
	else
		tAffs.bleed = math.min(believed, 99)
		ataxiaTemp.coagRefused = { who = who, at = getEpoch() }
	end
	ataxiaTemp.coagulateAff = nil
end
