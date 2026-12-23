--[[mudlet
type: trigger
name: Mnemosyne Songstep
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
- pattern: ^Songstep\s+\d+\s+\w+
  type: 1
]]--

-- BOONS row (legendary): "Your dances gain additional bonuses. Hawkstep: Gain 25% resistance
-- to damage. Wavedance: Ignore 75% of a denizen's resistance. Harrying: Deal 50% bonus
-- damage."
--
-- A dance costs a BALANCE (2.50 s BASE, ABADMIN 3193; 2.3 s OURS) and the dances exclude each other, so a dance is a
-- STATE that the Bard round switches only when the switch pays. Which dance, from the numbers (2026-12-15): basher/002
-- ataxiaBasher_bardDancePick, and `.claude/classes/bard.md`, "Songstep: which dance".
--
-- Cleared on run start and on the confirmed run end.
if ataxiaBasher_boonRowHere and not ataxiaBasher_boonRowHere("Songstep") then return end -- only in the tower (basher/001)
mnemSongstep = true
