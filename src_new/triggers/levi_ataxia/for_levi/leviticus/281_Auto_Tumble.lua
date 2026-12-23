--[[mudlet
type: trigger
name: Auto Tumble
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Defence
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
- pattern: ^You raise your hands dramatically and summon an icewall to the (.+)\.$
  type: 1
]]--

mytumbledirection = matches[2]

mytumbleroom = gmcp.Room.Info.num

-- The tower's swarm remembers our walls by this line (mnemosyne/009 S.onIcewall, 2026-12-14).
local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if SW and SW.onIcewall then pcall(SW.onIcewall, matches[2]) end
