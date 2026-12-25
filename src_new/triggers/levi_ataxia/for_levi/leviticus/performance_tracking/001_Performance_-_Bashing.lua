--[[mudlet
type: trigger
name: Performance - Bashing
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
- pattern: ^Your grand performance shall last another .+\.$
  type: 1
]]--

-- The performance is running: nothing is owed and nothing holds the attack. This line is also the ANSWER to the per-ripple
-- PERFORMANCE SHOW (explorer M._bardPerformanceCheck); ataxiaBasher_bardComposeDone clears that probe too.
-- The answer has seconds as well: "Your grand performance shall last another 6 minutes and 30 seconds." (OURS, 2026-12-19 16:45:21.375). Until
-- 2026-12-24 the pattern wanted " minutes." at the end, so 76 of 105 ripple starts composed again over a song that played (OURS, UNCHECKED).
if ataxiaBasher_bardComposeDone then ataxiaBasher_bardComposeDone() end
bardperformance = true