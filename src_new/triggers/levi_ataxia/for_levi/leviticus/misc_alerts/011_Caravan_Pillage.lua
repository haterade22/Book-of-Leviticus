--[[mudlet
type: trigger
name: Caravan Pillage
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Misc Tracking
- Warnings
- Misc Alerts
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
- pattern: '^You begin rifling through the caravan'
  type: 1
- pattern: '^You make off with '
  type: 1
- pattern: '^.{1,60} strips the caravan of the last of its cargo'
  type: 1
- pattern: '^You strip the caravan of the last of its cargo'
  type: 1
]]--

-- `pillage` (misc_scripts/051_Caravan_Pillage.lua). The lines are the maintainer's own client, 2026-12-16 (kb/mechanics/caravans.md,
-- "Pillage"). Patterns are early phrases (the wrap rule); the script reads the rest. The `You strip` form is UNVERIFIED.
if leviCaravan_onLine then leviCaravan_onLine(line) end
