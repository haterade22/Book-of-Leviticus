--[[mudlet
type: trigger
name: Hunger Lines
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: Your stomach notifies you that it is beginning to feel hungry.
  type: 2
- pattern: Your need for sustenance is becoming serious.
  type: 2
- pattern: Your legs begin to tremble with weakness and you feel light-headed and dizzy.
  type: 2
- pattern: Your mental equilibrium is disturbed by overpowering thoughts of food.
  type: 2
- pattern: You double over in pain as your stomach virtually collapses.
  type: 2
]]--

-- THE GAME'S HUNGER LINES (2026-12-16), mildest first: kb/raw/live/2026-12-16_hunger-lines.txt. None had a trigger
-- before, and a wade ended on six pass-outs. ataxia_hungerLine (misc_scripts/022) counts the boon screen's food sign
-- and eats: at the next safe moment for the first line (under Famine at once), at once for the others, until STAT says "not hungry".
-- Type 2 is "begin of line": the opening words, so a line that the server wraps still matches.
if leviHighlight then leviHighlight("danger", line) end
if ataxia_hungerLine then ataxia_hungerLine(line) end
