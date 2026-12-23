--[[mudlet
type: trigger
name: Defence Priority Answered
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
- pattern: ^You have set the '(\w+)' defence to the (\d+) priority\.$
  type: 1
- pattern: ^All your defence priorities have been reset to defaults\.$
  type: 1
]]--

-- The game's answer to each `curing priority defence` write, and to `curing priority defence list reset` (OURS:
-- kb/raw/logs/ours/2026-12-17_195720_Veera.log). gotDef asks it before it sends one more reset (deffing/001).
if matches[2] and ataxia_defencePrioLine then
  ataxia_defencePrioLine(matches[2], matches[3])
elseif not matches[2] and ataxia_defencePrioForget then
  ataxia_defencePrioForget()
end
