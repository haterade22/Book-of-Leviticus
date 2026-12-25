--[[mudlet
type: trigger
name: Frontkick (prone)
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Third Person
- 3rd Person Shikudo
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
- pattern: ^The foot of \w+ smashes into the vulnerable cluster of nerves beneath the arm of (\w+), sending \w+ spinning to the ground\.$
  type: 1
]]--
-- An ally's front kick to the arm (ours: 571, from our damage line). The same kick "sends him tumbling from the back of his
-- steed": whether he then lies on the ground is not known, so that line is not read.
if isTargeted(matches[2]) then tarAffed("prone") end
