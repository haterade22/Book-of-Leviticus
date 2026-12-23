--[[mudlet
type: trigger
name: Behead start
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Misc Tracking
- Warnings
- Warnings
- Instakills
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
- pattern: ^([A-Z][a-z]+) raises (?:his|her|faes) [\w' -]+ over (?:his|her|faes) head and begins to swing it in a wide circle
  type: 1
]]--

-- The first row of a BEHEAD, 10 s before the end (kb/raw/logs/2026-10-11_mystor_shikudo-vs-shaman_loss_t54WWU6b.txt:3718). It names
-- no victim: an alarm when we are held, else the small warning. The pattern stops before the tail, so a wrapped row matches too.
if not (Algedonic and Algedonic.beheadRaise and Algedonic.beheadRaise(matches[2])) then
  ataxia_setWarning(matches[2].." beheading someone", 2)
end
