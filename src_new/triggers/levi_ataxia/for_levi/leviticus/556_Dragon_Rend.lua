--[[mudlet
type: trigger
name: Dragon Rend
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
  isMultiline: 'yes'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 1
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: Lunging forward with long, flashing claws extended, you tear into the flesh of (\w+)'s (.+)\.$
  type: 1
- pattern: '1'
  type: 5
- pattern: ^As you carve into (\w+), you perceive that you have dealt ([0-9\.]+)\% damage to \w+ (torso|head|left arm|right
    arm|right leg|left leg).$
  type: 1
]]--

ataxiaTemp.lastLimbHit = multimatches[1][3]

if isTargeted(multimatches[1][2]) then
  lastLimbAttack = "dragonRend"
  -- The venom of the Dragon round that ran (dragon/002). Until wave B3 this read envenomList[1], which no Dragon code
  -- fills (another class's list, or nil), and handed tarAffed a VENOM name instead of its affliction.
  if type(dragonOffense) == "table" and dragonOffense.rendHit then dragonOffense.rendHit(multimatches[1][2]) end
end
