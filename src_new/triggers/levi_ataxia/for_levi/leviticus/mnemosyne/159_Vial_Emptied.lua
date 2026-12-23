--[[mudlet
type: trigger
name: Vial Emptied
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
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
- pattern: ^You have emptied .+ of its \w+\.$
  type: 1
]]--

-- "You have emptied a stygian vial of its salve." (OURS, 2026-12-21 11:51:18.041: our last mending). It names no salve: count (mnemosyne/029).
if ataxiaCureWatch then ataxiaCureWatch.onEmptied() end
