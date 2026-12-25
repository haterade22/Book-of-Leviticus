--[[mudlet
type: trigger
name: Distortion Cast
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
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
packageName: ''
patterns:
- pattern: ^Bending your considerable will upon the temporal flow, you distort its nature within this location\.$
  type: 1
]]--

-- CONFIRMATION that CHRONO DISTORTION landed (captured live 2026-08-12). It marks the room, which ends
-- the replay of the cast (ataxiaBasher_dwTimequake, basher/002).
--
-- THE BOOSTED CAST (2026-12-01: the basher sends `chrono distortion boost`). The line was captured
-- from a plain cast. The pattern names nothing about the cost, so it fits a boosted cast if the game
-- prints the same line for it -- UNCONFIRMED, no boosted cast is captured. If it prints another line,
-- the hit of the boon (highlighting/048) marks the room, and else the refusal (074) of the next try.
if ataxiaBasher_dwDistortMark then ataxiaBasher_dwDistortMark(false) end
