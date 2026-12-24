--[[mudlet
type: trigger
name: Corrupted Priest Comes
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
- pattern: ^Blinding light flashes across your vision, the sacred flames
  type: 1
]]--

-- "Blinding light flashes across your vision, the sacred flames resolving into the form of a corrupted priest, mace in hand and eyes set with disgust."
-- (OURS, 2026-12-22, ripples 65 to 73). His first blow comes within 0.3 s, before the room's list names him: mnemosyne/032 P.onBorn.
local P = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.priest
if P and P.onBorn then P.onBorn() end
