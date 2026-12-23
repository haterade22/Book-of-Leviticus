--[[mudlet
type: trigger
name: Glass Lily Refused In Air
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
- pattern: You should be on the ground before dropping that.
  type: 3
]]--

-- "You should be on the ground before dropping that." (live 2026-12-15, once per lily, while flying). The drop did
-- not happen: take the attempt back (misc_scripts/024, v4.7.697). The EXACT whole line (type 3); it is 49 characters.
if ataxia_lilyRefused then ataxia_lilyRefused() end
