--[[mudlet
type: trigger
name: Standing Or Not
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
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
- pattern: You must be standing first.
  type: 3
- pattern: You stand up.
  type: 3
- pattern: You are not fallen or kneeling.
  type: 3
]]--

-- Our footing, by the game's own lines (kb/raw/live/shield-touch-prone_2026-11-24.txt): combatQueue sends its "stand" when we
-- are prone, and after a refusal until we stand (ataxia/ataxia/003, ataxia_idleNeeded).
if ataxia_standingLine then ataxia_standingLine(line or matches[1]) end
