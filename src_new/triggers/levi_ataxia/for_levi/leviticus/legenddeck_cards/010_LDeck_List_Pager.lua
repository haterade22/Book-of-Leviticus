--[[mudlet
type: trigger
name: LDM List Pager
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- LegendDeck Cards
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
- pattern: '[Type MORE if you wish to continue reading.'
  type: 2
- pattern: '[File continued via MORE]'
  type: 3
]]--

-- LDECK LIST is longer than a page: read the next one (legend_deck/003 ldm.deckPager). Only while the list is being read.
if ldm and ldm.deckPager and ldm.state and ldm.state.parsing then
  if line:find("[File continued", 1, true) then ldm.deckContinued() else ldm.deckPager() end
end
