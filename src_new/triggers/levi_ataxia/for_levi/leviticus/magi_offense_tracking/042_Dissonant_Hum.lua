--[[mudlet
type: trigger
name: Dissonant Hum
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Mage
- Magi Offense Tracking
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
mFgColor: ''
mBgColor: ''
mSoundFile: ''
colorTriggerFgColor: ''
colorTriggerBgColor: ''
patterns:
- pattern: ^A dissonant hum rises from the body of (\w+)\.$
  type: 1
- pattern: ^(\w+) eats (?:a plumbum flake|a goldenseal root)\.$
  type: 1
]]--

-- The target's dissonance stage (v4.7.718, mage/004 "THE TARGET'S DISSONANCE STAGE"): a hum is one stage on the
-- person it names; a goldenseal or plumbum eaten by our target may end it (noteGoldenseal checks V3 first: dissonance
-- is always the last goldenseal cure, record 774). Both lines are captured:
-- kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt:5905 ("A dissonant hum rises from the body of
-- Aegoth.") and :5879 ("Aegoth eats a plumbum flake."); "eats a goldenseal root." in kb/raw/logs (Atalkez, 11 rows).
if not (magi and magi.offense and matches and matches[2]) then return end
if line:find("dissonant hum", 1, true) then
  magi.offense.noteHum(matches[2])
else
  magi.offense.noteGoldenseal(matches[2])
end
