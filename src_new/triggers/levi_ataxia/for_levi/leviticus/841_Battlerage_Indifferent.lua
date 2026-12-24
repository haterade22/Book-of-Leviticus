--[[mudlet
type: trigger
name: Battlerage Refused By Indifference
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: You feel so indifferent to the rages of battle
  type: 2
]]--

-- "You feel so indifferent to the rages of battle that you cannot use that ability." (OURS, 42 in the raw wade records of 2026-12-21 and
-- 22). The game can hide the affliction from GMCP; this refusal is then the only sign. Basher/001 holds the battlerage for 5 s.
if ataxiaBasher_brIndifferent then ataxiaBasher_brIndifferent() end
