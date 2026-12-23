--[[mudlet
type: trigger
name: Trait No Free Slots
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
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
- pattern: You have no free trait slots.
  type: 3
]]--

-- "You have no free trait slots." -- the game's refusal of a TRAIT SELECT when every slot is taken
-- (kb/raw/live/explorer_stop_armour_swap_2026-12-14.txt, 8 times: one armour swap's 8 trait selects).
-- After a refusal the armour swap sends no trait selects for 15 minutes (misc_scripts/031).
if ataxia_traitNoSlots then ataxia_traitNoSlots() end
