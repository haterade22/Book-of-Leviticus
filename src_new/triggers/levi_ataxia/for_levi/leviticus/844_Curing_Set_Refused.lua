--[[mudlet
type: trigger
name: Curing Set Refused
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
- pattern: You have no such set.
  type: 3
]]--

-- "You have no such set." -- the game's answer to `curingset switch <a set that does not exist>`
-- (kb/raw/live/2026-12-16_curing-and-diagnose-answers.txt). The server stays on the set it was on, and the list that we asked for
-- in the same send names it (ataxia/002 ataxia_prioListHeader). With no switch of ours on its way it does nothing.
if ataxia_switchRefused then ataxia_switchRefused() end
