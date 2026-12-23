--[[mudlet
type: trigger
name: Flow State Dodge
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
- pattern: ^You effortlessly evade the efforts of
  type: 1
]]--

-- FLOW STATE (Bard, acrobatics) / SERPENT'S GRACE (weaving): "You effortlessly evade the efforts of <denizen>." One attack against us that
-- the 10% dodge stopped. The two boons print the same line: the analysis gives it to the one that we held (BOON_LINES "/" name).
-- Captured 2026-12-17 (kb/raw/live/2026-12-17_flow-state-dodge.txt; also kb/raw/logs/2026-11-20_mnemosyne-nightmare-death.txt:93).
-- Counted per ripple as `dodge` by the same recorder as Oracle (mnemosyne/020). LOUD family: goldenrod, bold.
if ataxiaWades and ataxiaWades.onForesight then pcall(ataxiaWades.onForesight) end
selectString(line, 1)
fg("goldenrod")
setBold(true)
deselect()
resetFormat()
