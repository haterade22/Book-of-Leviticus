--[[mudlet
type: trigger
name: Our Overload Line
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
- pattern: ^Turning your attention to an? (\w+) vibration, you observe the crystal resonance
  type: 1
- pattern: ^There is no such vibe at this location for you to destabilise\.$
  type: 1
]]--

-- Our DESTABILISE or OVERLOAD (records 2060, 3289): the vibration it names is destroyed. Both lines are captured, from
-- a Magi who overloaded (ANOTHER PLAYER, SINGLE): kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt:451
-- ("Turning your attention to an oscillate vibration, you observe the crystal resonance for a moment", the opening
-- row; its sentence goes on past the wrap) and :834 ("There is no such vibe at this location for you to destabilise.").
-- `sr` takes the vibration out of vibes_inRoom on this line, not on the send (the tier 1 review of wave B1, state F7),
-- and a waiting overload round of it is charged (mage/004 noteOverloadLine). The refusal names no vibration: the one
-- our last overload named goes.
if magi and magi.offense and magi.offense.noteOverloadLine then
  local vibe = matches[2]
  if line:find("There is no such vibe", 1, true) then vibe = nil end
  magi.offense.noteOverloadLine(vibe)
end
