--[[mudlet
type: trigger
name: SLEIZAK RELEASE
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Double Slash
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
- pattern: ^The sleizak rune glitters bright upon (.*).$
  type: 1
]]--

-- SLEIZAK fired: "delivers nausea. If they are already afflicted with nausea, delivers voyria instead" (AB RUNELORE SLEIZAK,
-- 2026-12-21). The one reader of this line since v4.7.797: trigger 232 read it too for our longsword, gave the nausea first, and this
-- one then took it for voyria.
local gave = tAffs.nausea and "voyria" or "nausea"
tarAffed(gave)
if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, gave) end
