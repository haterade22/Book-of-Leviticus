--[[mudlet
type: trigger
name: ENGAGED
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- INFERNAL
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
- pattern: ^You move in to engage (\w+)\.$
  type: 1
]]--

-- Only for the target we hold, as 301: a late answer about the last one kept the next ENGAGE back (v4.7.688).
if type(target) ~= "string" or isTargeted(matches[2]) then
  engaged = true
  if ataxiaTemp then ataxiaTemp.engageRan = nil end -- it took: the next ENGAGE (he left and came back) goes at once
end
