--[[mudlet
type: trigger
name: Boon Reroll Gained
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
- pattern: 'A fresh eddy of possibility coalesces - you have gained a boon reroll.'
  type: 3
]]--

-- One for every five ripples, just before the boss ripple's screen (OURS, 14 of these lines, 2026-12-21 to 23), and Lady Luck's Legacy
-- ("With a stroke of luck, you gain a free boon reroll!" comes first, then this line). With three held no line comes: the gain is lost.
local M = ataxia and ataxia.mnemosyne
if M and M.onRerollGained then M.onRerollGained() end
