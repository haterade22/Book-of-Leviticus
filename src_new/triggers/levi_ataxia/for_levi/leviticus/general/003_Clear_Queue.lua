--[[mudlet
type: trigger
name: Clear Queue
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- General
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
- pattern: '[System]: Your queue is full.'
  type: 3
]]--

-- The bash alias (ataxia/003, stage A): our last `queue add free lvbash` may have failed. Says why; the
-- clear below resets it as well (the send wrapper).
if ataxiaBasher_bashQueueFull then ataxiaBasher_bashQueueFull() end
send("queue clear free")
send("queue clear freestand")
-- A step out of the swarm that waited in that queue goes again, behind the two clears (mnemosyne/009, v4.7.854).
local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if S and S.onQueueCleared then S.onQueueCleared() end
