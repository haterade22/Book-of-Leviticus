--[[mudlet
type: trigger
name: Restore Landed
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
- pattern: Energy wreathes itself about your body to heal your limbs.
  type: 3
]]--

-- CAPTURED: the Bard record of 2026-12-16 (7 times) and OURS of 2026-12-21, 11:54:22.794. The run line and the cost line judge a RESTORE without
-- it too (mnemosyne/024).
if ataxiaBoonUse then ataxiaBoonUse.onLine("restore") end
