--[[mudlet
type: trigger
name: Glass Lily None Held
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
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
- pattern: You hold no "lily".
  type: 3
]]--

-- 'You hold no "lily".' (our raw wade record of 2026-12-21, one line per `drop lily` with none left). Within 5 s of our
-- send the next try is 15 minutes away (misc_scripts/024). The EXACT whole line (type 3).
if ataxia_lilyNone then ataxia_lilyNone() end
