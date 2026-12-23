--[[mudlet
type: trigger
name: Leave Move Lines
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
- pattern: 'You begin to tumble'
  type: 2
- pattern: 'You begin somersaulting towards'
  type: 2
- pattern: 'You cease your tumbling.'
  type: 3
- pattern: 'There is no exit in that direction.'
  type: 3
- pattern: 'You can''t evade in that direction.'
  type: 3
- pattern: 'A wall blocks your way.'
  type: 3
- pattern: 'A wall bars your path.'
  type: 3
- pattern: 'You must be standing first.'
  type: 3
- pattern: 'The hands of the grave grasp at your ankles and throw you off balance.'
  type: 3
- pattern: ^\w+ stops you from moving that way\.$
  type: 1
- pattern: 'You cannot move as both your legs are crippled.'
  type: 3
- pattern: 'A rite of piety prevents you from leaving.'
  type: 3
- pattern: 'You struggle to move, the very air rebelling against your passage.'
  type: 3
- pattern: 'You slip and fall on the ice as you try to leave.'
  type: 3
- pattern: ^As you turn away from \w+, (?:he|she|fae) delivers a vicious blow to your back
  type: 1
- pattern: 'You are gripped with fear - you cannot leave the ground.'
  type: 3
- pattern: 'You cannot fly'
  type: 2
- pattern: 'As you attempt to take to the air a black swarm of insects'
  type: 2
- pattern: 'The wings flare with power and shoot you quickly towards the ceiling'
  type: 2
]]--

-- The game's answers to a move of the leave key (`pvpleave`, misc_scripts/055_Leave.lua): the tumble has begun, or why the
-- move did not go. Only read while that order waits. Lines from kb/raw/logs and kb/raw/live (grep the text there), but the
-- somersault start: UNCAPTURED for our own (misc_alerts/004 has the same pattern).
if ataxiaLeave and ataxiaLeave.onLine then ataxiaLeave.onLine(line or matches[1]) end
