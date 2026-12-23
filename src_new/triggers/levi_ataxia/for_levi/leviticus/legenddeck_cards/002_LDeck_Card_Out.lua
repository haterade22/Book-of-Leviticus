--[[mudlet
type: trigger
name: LDeck Card Out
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
- pattern: ^A card depicting (.+) currently lacks the power to invoke its stored potential\.$
  type: 1
- pattern: ^All of the potential for a card depicting (.+) has been expended for the moment\.$
  type: 1
]]--

-- Card is out of charges — set to 0 via generic lookup
if ldm and ldm.matchFullName then
    local fullName = matches[2]
    local cardKey = ldm.matchFullName(fullName)
    if cardKey and ldm.deck[cardKey] then
        ldm.deck[cardKey].charges = 0
    end
    -- "All of the potential ... has been expended" stands where 001's "may be used N more times" stands, after a draw that WORKED
    -- with the last charge. Matic's draw line does not match 006 ("You draw a card from your deck, looking upon the solemn face of
    -- Matic Ridley."), so its last charge was never confirmed: the card layer sent the draw three times more and then spent the
    -- joker on it, while the defence was up (OURS, 2026-12-21 11:54:41 to 11:54:44; v4.7.789).
    if cardKey and line:find("^All of the potential") and ataxiaBasher_mnemLdeckConfirm then
        ataxiaBasher_mnemLdeckConfirm(cardKey)
    end
end
