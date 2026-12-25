--[[mudlet
type: trigger
name: LDeck Already Up
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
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
- pattern: ^You are already under the effects of the legend of (.+)\.$
  type: 1
- pattern: This location is already protected by the power of such a legend.
  type: 3
]]--

-- The answer to a second draw while the card works. OURS: Morimbuul 2026-12-23 14:26:08, Maran ("This location ...") 2026-12-23 12:45:28; neither cost a
-- charge. An answer like the draw itself: the card layer (basher/010) stops asking and keeps the card's interval.
if ldm and ldm.matchFullName and ataxiaBasher_mnemLdeckConfirm then
    local cardKey = "Maran"
    if matches[2] then cardKey = ldm.matchFullName(matches[2]) end
    if cardKey then ataxiaBasher_mnemLdeckConfirm(cardKey) end
end
