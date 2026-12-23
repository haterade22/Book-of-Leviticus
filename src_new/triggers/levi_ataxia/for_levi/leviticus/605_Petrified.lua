--[[mudlet
type: trigger
name: Petrified
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes Other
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
- pattern: ^(\w+) freezes suddenly, \w+ eyes locked in a state of frozen horror as \w+ becomes stone.$
  type: 1
]]--

if isTargeted(matches[2]) then
	ataxia_boxEcho(target.." JUST GOT THEIR WORLD ROCKED", "black:DarkSlateGrey")
  ataxia_tarAffTimed("petrified")   -- only time cures it, and its fade line is hidden from most (017)
end

