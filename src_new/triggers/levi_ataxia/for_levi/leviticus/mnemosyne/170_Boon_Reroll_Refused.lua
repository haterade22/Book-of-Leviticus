--[[mudlet
type: trigger
name: Boon Reroll Refused
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: 'You have no boon rerolls remaining.'
  type: 3
]]--

-- The answer to BOON REROLL with an empty bank (OURS, 2026-12-22 15:43:41). Autopick (027) claims from the set that stands.
local M = ataxia and ataxia.mnemosyne
if M and M.onRerollRefused then M.onRerollRefused() end
