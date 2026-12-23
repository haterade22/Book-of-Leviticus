--[[mudlet
type: trigger
name: Dragoncurse Hit
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Third Person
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
- pattern: ^(\w+) convulses under the influence of some invisible force.$
  type: 1
]]--

-- The Dragon round (dragon/002): the target may take a new delayed curse.
if type(dragonOffense) == "table" and dragonOffense.curseStruck then dragonOffense.curseStruck(matches[2]) end
if isTargeted(matches[2]) and ataxiaTemp.dragoncurse then
	tarAffed(ataxiaTemp.dragoncurse)
  confirmAffV2(ataxiaTemp.dragoncurse)
	ataxiaTemp.dragoncurse = nil
end