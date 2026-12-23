--[[mudlet
type: trigger
name: Untargeted Rend
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Affs Post Queue - Gated
- Classes A-J
- Dragon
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
- pattern: ^Lunging forward with long, flashing claws extended, you tear into (\w+) ruthlessly.$
  type: 1
]]--

-- The Dragon round (dragon/002, wave B3 review M6): the venom of the round that RAN lands, as trigger 817 does. Until then
-- this read envenomList[1], a list no Dragon code fills, handed tarAffed a venom name, and with partyrelay on sent
-- "pt <target>: " .. nil (a Lua error).
if type(dragonOffense) == "table" and dragonOffense.rendHit then
  local aff = dragonOffense.rendHit(matches[2])
  if aff and partyrelay and ataxia_partyCallAllowed and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, aff) end
end