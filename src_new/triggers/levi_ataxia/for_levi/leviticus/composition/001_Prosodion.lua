--[[mudlet
type: trigger
name: Prosodion
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Bard
- Bard Rework
- Composition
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
- pattern: ^The nobility of your prosodion brings misfortune (?:unto|upon) (\w+)\.$
  type: 1
]]--

-- Our prosodion refrain on OUR target: sensitivity, or, with his deafness up, the strip of the deafness (tarAffed, 017).
-- The game says "upon <name>" (the only named capture: kb/raw/logs/ours/2026-11-03_081532_Tabethys.log:7704, "brings
-- misfortune upon Gavai") and "unto you" to the victim; both words are read (the tier-1 review of 3c96cba22, F3).
if type(target) == "string" and matches[2] and matches[2]:lower() == target:lower() then
  tarAffed("sensitivity")
end