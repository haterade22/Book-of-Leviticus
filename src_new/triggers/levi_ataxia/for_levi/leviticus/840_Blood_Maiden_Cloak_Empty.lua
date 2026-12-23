--[[mudlet
type: trigger
name: Blood Maiden Cloak Empty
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
- pattern: You have not shed enough blood to activate your cloak's power.
  type: 3
]]--

-- The cloak's refusal: it is empty, whatever we counted (kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt:559). Without this line the
-- shield's round was sent for 8 s with no attack in it.
if ataxiaBasher_bloodshieldRefused then ataxiaBasher_bloodshieldRefused() end
