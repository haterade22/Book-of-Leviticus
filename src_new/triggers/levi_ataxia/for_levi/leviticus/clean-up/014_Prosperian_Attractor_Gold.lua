--[[mudlet
type: trigger
name: Prosperian Attractor Gold
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
- Clean-up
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
- pattern: ^.+ from the corpse, flying into your hands before they can reach the ground.$
  type: 1
]]--

-- The gold flew into our hands, "before they can reach the ground": none lies in the room (v4.7.708). The round's
-- `get gold` (basher/001) reads goldInRoom; in four wades 788 GETs found nothing (705 of all GETs ran from the queue).
-- Only a coin that came in the same moment (GMCP comes before the text line): gold that a groupmate's kill spilled
-- earlier still lies there, and the round still takes it (tier-1 review of v4.7.706). UNVERIFIED: that the coin's
-- GMCP row and this line arrive within 0.5 s, and whether the attractor's coin is a room row at all (live check 245).
ataxiaTemp = ataxiaTemp or {}
local at = tonumber(ataxiaTemp.goldInRoomAt)
local now = getEpoch and getEpoch() or 0
if ataxiaTemp.goldInRoom and at and now - at >= 0 and now - at < 0.5 then
  ataxiaTemp.goldInRoom = false
end
if type(target) == "number" and ataxiaBasher.enabled then
	bashConsoleEcho("gold", "Yoinked their gold!")
  ataxiaTemp.goldinhand = true
  if not ataxiaBasher.manual then
  	deleteFull()
  end
end
