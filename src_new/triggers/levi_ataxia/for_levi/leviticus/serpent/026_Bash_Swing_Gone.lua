--[[mudlet
type: trigger
name: Bash Swing Gone
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Serpent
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
- pattern: 'You sink your fangs into '
  type: 2
- pattern: 'You slip behind '
  type: 2
- pattern: 'You leap from the shadows and plunge your dagger into '
  type: 2
]]--

-- OUR SWING WENT (v4.7.846): the bite, the garrote or the backstab. The short swing's "first swing in this room" ends here
-- (ataxiaBasher_serpentSwung, basher/002), not when a round is queued: a queued round can still be replaced.
--   You sink your fangs into a manifested nightmare, injecting just the proper amount of camus.
--   You slip behind a lesser water elemental and garrote it with your whip.
-- (OURS, the wade record of 2026-12-23.)
if ataxiaBasher_serpentSwung then ataxiaBasher_serpentSwung(line) end
