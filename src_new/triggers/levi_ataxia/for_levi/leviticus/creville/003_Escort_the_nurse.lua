--[[mudlet
type: trigger
name: Escort the nurse
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Questing
- Creville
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
- pattern: A deeply wounded nurse exclaims, "Oh my! Not him again! Please, I beg of you, you must help me escape him!"
  type: 3
]]--

-- The numbers are those of one run of Leviticus (2026-12-24): nothing goes out for another player.
if ataxia_ownOnly() then send("agree 259761",false) end
ataxia_Echo("Go outside one of the entrances to Creville.")