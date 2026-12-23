--[[mudlet
type: trigger
name: Wade Refused By Grace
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
- pattern: You currently walk in Divine Grace
  type: 2
]]--

-- Divine Grace refuses WADE MNEMOSYNE (OURS, 2026-12-23 14:19:44). Read only in the 5 s after gowade's own wade command (mnemosyne/019
-- ataxiaGoWade_onGrace), which renounces it once and wades again.
if ataxiaGoWade_onGrace then ataxiaGoWade_onGrace() end
