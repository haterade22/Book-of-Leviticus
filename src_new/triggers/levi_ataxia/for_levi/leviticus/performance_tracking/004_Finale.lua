--[[mudlet
type: trigger
name: Finale
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Bard
- Bard Rework
- Performance Tracking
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
- pattern: You allow the pinnacle of your song to flow through you in a devastating finale.
  type: 3
]]--

-- The finale landed: "This ends your current performance" (kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt:11-12),
-- so no finale until a new performance builds again. Our crescendo count goes too: the Bard round reads the game's
-- "crescendo is at hand" line (blade_dance/012), and this count must not hold a finale up (the tier-1 review).
bladefinale = false
if tAffs then tAffs.crescendo = 0 end