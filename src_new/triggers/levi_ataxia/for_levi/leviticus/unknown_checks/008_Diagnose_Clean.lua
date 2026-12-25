--[[mudlet
type: trigger
name: Diagnose Clean
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
- Unknown Checks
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
- pattern: 'You are in perfect health.'
  type: 3
]]--

-- A DIAGNOSE that finds nothing answers with this one line (280 of 1,307 answers in our records of 2026-12-21 to -24) and no "You are:",
-- so nothing of ours knew the moment of that answer, and the end of a recovery waits for it (mnemosyne/009 S.onDiagnoseAnswer). The same
-- end as any answer, with no rows (022).
if ataxia_diagnoseAnswer then ataxia_diagnoseAnswer({}) end
