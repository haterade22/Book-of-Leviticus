--[[mudlet
type: trigger
name: Focus Extra Cure
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Highlighting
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
- pattern: ^Your intense focus lifts another malady
  type: 1
]]--

-- SOHTANATE'S SUFFERING: "Your intense focus lifts another malady from your mind." (captured 2026-11-20,
-- kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt:105 and :199). It comes with EVERY focus while the boon is held, also when nothing more was
-- cured (OURS, 2026-12-21: 100 of 100, a second cure in 34). The wade log (mnemosyne/020) counts the line per ripple as `focusx`, next to
-- `focus` (balances/009, the FOCUS line itself). Counts only; no colour.
if ataxiaWades and ataxiaWades.onFocusExtra then pcall(ataxiaWades.onFocusExtra) end
