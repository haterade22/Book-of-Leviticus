--[[mudlet
type: trigger
name: Blades Not Wielded
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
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
- pattern: You must be wielding two scimitars or battleaxes to use this ability.
  type: 3
- pattern: You have no scimitars or battleaxes in your hands!
  type: 3
]]--

-- A Dual Cutting knight's DSL or RAZESLASH refused (OURS, nine in a row, kb/raw/logs/ours/2026-11-06_120238_Aegoth.log:1138-1473). basher/002 ataxiaBasher_knightDisarmed.
if ataxiaBasher_knightDisarmed then ataxiaBasher_knightDisarmed() end
