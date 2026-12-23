--[[mudlet
type: trigger
name: Target Switch Chatter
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
- pattern: '^(\w+) is not currently an ally\.$'
  type: 1
- pattern: '^(\w+) is already an enemy\.$'
  type: 1
- pattern: '^Your target is now: (\w+) \(an adventurer\)$'
  type: 1
]]--

-- The answers of our own target switch that say nothing new are not shown (misc_scripts/059, ownAttack.chatter).
if not ownAttack then return false, "ownAttack is not loaded" end
local drop, why = ownAttack.chatter(line)
if drop then deleteLine() end
return drop, why
