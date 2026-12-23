--[[mudlet
type: trigger
name: Humour Balance Back
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Alchemist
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
- pattern: You may manipulate another's humours once more.
  type: 3
]]--

-- Our humour balance is back (Elmer's log kb/raw/logs/2026-11-01_elmer_alchemist-vs-serpent_loss_Z5cyffxx.txt:142, 209,
-- 290, 362). REAVE (12 s of humour balance, ABADMIN 43) is sent only after this line came since our last TEMPER or
-- INUNDATE (class_things/006 alchemistGroup.humourReady; wave B3 review, M2).
if alchemistGroup and alchemistGroup.onHumourBack then alchemistGroup.onHumourBack() end
