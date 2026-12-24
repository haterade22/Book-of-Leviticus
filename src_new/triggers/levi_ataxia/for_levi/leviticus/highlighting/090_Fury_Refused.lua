--[[mudlet
type: trigger
name: Fury Refused For Today
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Highlighting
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
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
packageName: ''
patterns:
- pattern: ^Too much fury in a day is unhealthy!
  type: 1
]]--
-- FURY ON is refused: the limit of the day is used up (OURS, 2026-12-22, raw wade record, 09:51:38 to 09:59:07). Basher/002 "THE LIMIT".
if ataxiaBasher_furyRefused then ataxiaBasher_furyRefused() end
