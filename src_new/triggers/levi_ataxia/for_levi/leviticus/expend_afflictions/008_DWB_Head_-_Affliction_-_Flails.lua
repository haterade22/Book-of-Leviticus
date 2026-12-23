--[[mudlet
type: trigger
name: DWB Head - Affliction - Flails
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Runie
- DWB
- Dual Blunt
- Expend Afflictions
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
- pattern: ^You feel your blow land with a brutal crunch to the side of (\w+)'s head\.$
  type: 1
]]--

-- Our own hit can be on somebody who is not our target.
if not isTargeted(matches[2]) then return end

if not tAffs.healthleech then
  tarAffed("healthleech")
   if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "healthleech") end
   
end

-- No relapse is recorded: its line is not captured (see 006).
