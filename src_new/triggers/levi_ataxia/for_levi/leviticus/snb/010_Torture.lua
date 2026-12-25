--[[mudlet
type: trigger
name: Torture
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes Other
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
- pattern: ^An agonised expression contorts the face of (\w+).$
  type: 1
]]--

-- TORTURE: an ally's line is the same as ours, so it counts whoever struck (see 009). Only our own strike is called to the party.
local ours = ataxia_ourWindow() and ataxia_isClass("Infernal")
if isTargeted(matches[2]) then
	tarAffed("haemophilia")
	if partyrelay and ours and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "haemophilia") end
end
if ours then ataxiaTemp.ignoreShield = nil end
