--[[mudlet
type: trigger
name: Hallucinations (eyes)
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Blademaster
- Striking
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
- pattern: ^With pinpoint strikes to (\w+)'s sockets, you burst blood vessels in \w+ eyes, causing them to run red.$
  type: 1
]]--

if isTargeted(matches[2]) then
  -- Only on a broken head: "When a target has a broken head, strike EYES now additionally delivers
  -- hallucinations" (classleads 178, Striking 270, 2026-10-23). What EYES gives on a whole head is not
  -- captured (the AB: "leave them blind and utterly confused"), so nothing is recorded then.
  if not ataxia_targetHeadBroken() then return end
		tarAffed("hallucinations")
  if not ataxia.afflictions.aeon and partyrelay then
  if ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "hallucinations") end
end
end