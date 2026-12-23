--[[mudlet
type: trigger
name: Wade Confirm Asked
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
- pattern: CONFIRM
  type: 0
]]--

-- WADE MNEMOSYNE <mode> asks for CONFIRM (Changes 469, 2026-12-23). OURS, 2026-12-23 14:19:50: "You are about to wade the
-- Mnemosyne with the following modes: ascension 0." and "Enter WADE MNEMOSYNE ASCENSION CONFIRM to proceed." The word is read only in the 5 s after gowade's own wade command (mnemosyne/019 ataxiaGoWade_onConfirmAsked). Live check 855.
if ataxiaGoWade_onConfirmAsked then ataxiaGoWade_onConfirmAsked() end
