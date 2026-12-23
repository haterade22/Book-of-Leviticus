--[[mudlet
type: trigger
name: Player Slain
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Remove Afflictions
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
- pattern: ^You have been slain by
  type: 1
- pattern: You have slain yourself.
  type: 3
]]--

-- "You have slain yourself." is a death too (2026-12-15, our own salve under Tenderised Flesh: mnemosyne/024_Tender_Salve).

-- We just died. Fire death handler immediately to stop the basher
-- before the next prompt can dispatch another attack.
-- ataxiaBasher_onDeath() is idempotent — safe to call from both
-- "You have been slain" and "Your starburst tattoo flares".
ataxiaBasher_onDeath()
if ataxiaOpponent and ataxiaOpponent.onDeath then ataxiaOpponent.onDeath() end
-- DEFEND or LEAVE (misc_scripts/054): the fight is over, and so is a leave that waits (055).
if ataxiaFightState and ataxiaFightState.onDeath then ataxiaFightState.onDeath() end
-- The Pariah priority raises go back with us (algedonic_defense 001; no "player death" event is raised).
if Algedonic and Algedonic.pariahRelease then Algedonic.pariahRelease(nil) end
-- The Bard's finale gate dies with us (bard/001).
if ataxia_bardFinaleClear then ataxia_bardFinaleClear("our death") end
-- A restock run or its plan ends (mnemosyne/026).
if ataxiaRestock_onDeath then ataxiaRestock_onDeath() end
