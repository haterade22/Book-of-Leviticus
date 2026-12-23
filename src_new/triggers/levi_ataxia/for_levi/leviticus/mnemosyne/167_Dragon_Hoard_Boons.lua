--[[mudlet
type: trigger
name: Dragon Hoard Boons
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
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
- pattern: 'Currently, we have invested our glorious wealth to obtain the following boons:'
  type: 3
]]--

-- DEF and HOARD BOONS: the hoard's active boons follow, one on each row (kb/raw/live/2026-12-23_dragon_hoard.txt).
if ataxiaGoWade_onHoardHeader then ataxiaGoWade_onHoardHeader() end
