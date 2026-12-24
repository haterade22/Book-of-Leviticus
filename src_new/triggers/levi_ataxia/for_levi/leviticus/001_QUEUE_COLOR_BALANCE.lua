--[[mudlet
type: trigger
name: QUEUE COLOR BALANCE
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
- pattern: ^(.*) was added to your balance queue\.$
  type: 1
- pattern: ^(.*) was added to your class balance queue\.$
  type: 1
]]--

if ataxia_roundHeld then ataxia_roundHeld(matches[2]) end
local swarm = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if swarm and swarm.onHitWaits then swarm.onHitWaits(matches[2]) end -- the hit and run's own hit waits (mnemosyne/009)
deleteFull()
