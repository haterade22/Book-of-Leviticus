--[[mudlet
type: trigger
name: Underwater Fly Refused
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
- pattern: You cannot fly while under water.
  type: 3
]]--

-- The game's refusal of FLY in an underwater room (Torrential, Deluge, or an affix we do not know yet). Seen twice at
-- 09:48:45 and 09:48:47 in the ripple 46 death of 2026-12-17 (.wades/deaths/2026-12-17_094851.md). S.onUnderwaterRefused
-- Captured: kb/raw/live/2026-12-17_underwater-fly-refused.txt (our death log, lines 3767 and 3818).
-- (009) sets the Deluge flag for this ripple and turns a hover into the grounded retreat.
local S = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if S and S.onUnderwaterRefused then
	S.onUnderwaterRefused()
end
