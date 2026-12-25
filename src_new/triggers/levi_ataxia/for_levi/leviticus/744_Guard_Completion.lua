--[[mudlet
type: trigger
name: Guard Completion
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
- pattern: ^(.+) arrives with a practiced salute, quickly manning \w+ post.$
  type: 1
- pattern: Your concentration interrupted, you fail to summon a guard for duty.
  type: 3
]]--

-- Nothing of ours pauses the curing for a summon any more, and another citizen's guard gives the same row: it ended a pause that the player
-- had set. Leviticus keeps it (2026-12-24).
if ataxia_isMaintainer() then ataxiaToggle("on") end