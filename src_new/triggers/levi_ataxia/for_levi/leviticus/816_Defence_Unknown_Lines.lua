--[[mudlet
type: trigger
name: Defence Unknown Lines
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
- pattern: ^I cannot fathom the meaning of "(\w+)"\.$
  type: 1
- pattern: ^I'm sorry, I don't know what "(\w+)" does\.$
  type: 1
]]--

-- SSC sends every defence of the curing set's own list at each prompt. A set that holds another class's list
-- (2026-12-16 17:21 Central: the infernal set on a Bard, six names at every prompt) fills the screen with these two
-- lines. Three of them for defence names within 2 s reset the set's defence list once and re-apply ours
-- (deffing/001 ataxia_defenceSpamLine). The line is not gagged here: other triggers own that (011_GAG2, 027_GAG3).
if ataxia_defenceSpamLine then ataxia_defenceSpamLine(matches[2]) end
