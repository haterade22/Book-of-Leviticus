--[[mudlet
type: trigger
name: Mnemosyne Roll Hide Shed
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: ^Your inelegant departure sends your pursuers
  type: 1
]]--

-- Roll Hide (tower boon): our tumble out lost them. "Your inelegant departure sends your pursuers reeling in confusion."
-- The swarm waits for nobody next door then (mnemosyne/009 S.onShed).
local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if S and S.onShed then S.onShed() end
