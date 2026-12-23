--[[mudlet
type: trigger
name: Dragon Rend Hit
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
- pattern: ^You rip into (\w+) with your massive, deadly claws\.$
  type: 1
]]--

-- The untargeted REND (wave B3, 2026-12-17): the venom of the Dragon round that ran lands (dragon/002). The same line
-- is a basher hit in 337_Our_Attacks (its own state only); another player's Dragon prints the third-person form
-- "Zaphael rips into Ficus with his massive, deadly claws." (kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:63).
if type(dragonOffense) == "table" and dragonOffense.rendHit then dragonOffense.rendHit(matches[2]) end
