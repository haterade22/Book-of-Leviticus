--[[mudlet
type: trigger
name: GET GOLD
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- MINE ALL MINE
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
- pattern: (.*) spills from the corpse.
  type: 1
- pattern: (.*) spill from the corpse.
  type: 1
]]--

-- The attractor's line puts the gold in our hands: no GET then, only the PUT (misc_scripts/038, v4.7.708).
local cmd, why = ataxia_goldSpillCommand(line)
if why and ataxia_pveNote then ataxia_pveNote("get gold", why, "gold") end
if cmd then send(cmd) end