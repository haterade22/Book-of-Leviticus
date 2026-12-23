--[[mudlet
type: trigger
name: Sowulu Nails
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Highlighting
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
- pattern: ^Your sowulu rune flares in a flash of earthen magic
  type: 1
]]--

-- HAMMER AND NAIL: our Sowulu rune on the ground strikes a denizen as we hit one, also from the Lupus CLAW (OURS, 2026-12-22):
-- "Your sowulu rune flares in a flash of earthen magic, causing ethereal nails to strike at Ramean, the Arcadian gatekeeper."
-- The maintainer, 2026-12-22: "highlight sowulu as a light purple". RUNE family (style guide, section 6).
if leviHighlight then leviHighlight("rune", line) end
