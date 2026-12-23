--[[mudlet
type: trigger
name: Gold from pack
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
- Anti-theft/Gold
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
- pattern: ^You get (\d+) gold sovereigns from (.+).$
  type: 1
]]--

-- Leviticus only (v4.7.568): gold that leaves a container goes into the top hat at once. Anybody else who
-- takes gold out of a pack wants it in hand.
-- THE GOLD SAFETY. `levi restock go` pauses it for its own run (mnemosyne/026 ataxiaRestock_goldSafetyPaused) and
-- turns it on again in every ending; a reload of 026 turns it on too.
if ataxia_isMaintainer() and not (ataxiaRestock_goldSafetyPaused and ataxiaRestock_goldSafetyPaused()) then
  send("put sovereigns in tophat")
end