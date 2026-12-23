--[[mudlet
type: trigger
name: No Hugalaz Rune
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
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
- pattern: ^(.+) does not have the hugalaz rune sketched upon it\.$
  type: 1
]]--

-- BISECT refused (the maintainer's client, in a wade, 2026-12-15). basher/002, "THE HUGALAZ RUNE".
if ataxiaBasher_rwHugalazMissing then ataxiaBasher_rwHugalazMissing(matches[2]) end
