--[[mudlet
type: trigger
name: Eternity Sand
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Pariah
- Misc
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
- pattern: ^Sand swirls into existence, scattering outward\.
  type: 1
]]--

-- ACCURSED ETERNITY laid sand in this room (ours or another Pariah's: sand is sand). The room line is CAPTURED from a
-- victim's seat (kb/raw/logs/2026-11-01_claes_runewarden-vs-pariah_loss_Vr.NkCGD.txt:8; WKu:51); that the caster sees
-- the same line is UNVERIFIED (live check 265). It decides which trace exposes (kb/combat/pariah.md, "Exposure").
if pariah and pariah.stampSand then pariah.stampSand() end
