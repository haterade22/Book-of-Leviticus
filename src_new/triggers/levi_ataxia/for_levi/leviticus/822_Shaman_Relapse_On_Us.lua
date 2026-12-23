--[[mudlet
type: trigger
name: Shaman Relapse On Us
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
- pattern: ^The lips of (\w+) turn up in a sinister smile as (?:s?he|fae) gestures deliberately in your direction\.$
  type: 1
]]--

-- INVOKE RELAPSE on us: the curse of this round comes back about 3 s later (kb/classes/shaman.md; 20 of 20 filed
-- returns, ANOTHER PLAYER; 15 of the 20 have this row, the logger's client replaced it in the other 5). Recorded, no order: algedonic_defense_1.0/003, Algedonic.relapseSeen.
if Algedonic and Algedonic.relapseSeen then Algedonic.relapseSeen(matches[2]) end
