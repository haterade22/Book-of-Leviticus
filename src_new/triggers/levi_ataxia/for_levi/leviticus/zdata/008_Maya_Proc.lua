--[[mudlet
type: trigger
name: Maya Proc
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- zData
- zData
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
- pattern: The coalescence of power suffusing you empowers your blow.
  type: 0
]]--

-- THE NEXT DAMAGE ROW IS NO PLAIN HIT (v4.7.832). The figurine puts the overkill of a critical into this blow, and no critical line stands before its
-- row, so it counted as base damage: 33 to 57% of "base" in 7 raw records of ours (2026-12-21 to 23). As a critical of no known tier it counts as the
-- mean of our plain hits (basher/003 bashStats_baseHit), and every reader of lastHitWasCrit leaves it out. Trigger 350 clears it.
if bashStats then bashStats.lastHitWasCrit, bashStats.lastCritMult = true, nil end
ataxia.data.db.addChar("mayafigure")