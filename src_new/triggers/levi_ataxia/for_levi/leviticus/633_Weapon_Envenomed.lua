--[[mudlet
type: trigger
name: Weapon Envenomed
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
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
- pattern: ^You rub some (\w+) on (.+)\.$
  type: 1
- pattern: ^You secrete (\w+) and deftly bring (.*) to your mouth, letting the venom drip upon it.$
  type: 1
]]--

ataxiaTemp.hitCount = 0
-- The venom of the hit that follows on the next line (dwc_runie/008, rwsnb.sliceVenom): the game's own word for it.
if matches[1]:find("^You rub") then ataxiaTemp.rubbedVenom = { venom = matches[2]:lower(), at = getEpoch() } end
