--[[mudlet
type: trigger
name: Song Started
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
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
- pattern: ^You raise .+ and channel .+ into an? .+\.$
  type: 1
- pattern: The beauty of your symphony rises to underpin your song
  type: 2
]]--

-- Our COMPOSE landed (OURS, raw record 2026-12-19 17:34:53.786, with "Equilibrium used: 2.12s." in the same block):
--   You raise a Lasallian lyre and channel avenging hostility into a rousing paean.
--   The beauty of your symphony rises to underpin your song as you weave the maqam, prelude, scherzo, and sonata movements
--   into your piece.
-- The first line is the paean's; another song's words are UNVERIFIED, so the second line, about the movements, counts too.
if ataxiaBasher_bardComposeDone then ataxiaBasher_bardComposeDone() end
bardperformance = true
