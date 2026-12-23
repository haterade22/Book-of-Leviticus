--[[mudlet
type: trigger
name: Frenzy Ready
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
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
- pattern: Your lycanthropic fury builds once more, ready to be unleashed.
  type: 3
]]--

-- The Hunter's Avatar: FRENZY's 30 s are over (kb/raw/live/2026-12-21_lupus_avatar_timing.txt). The game's line outranks our count.
-- The maintainer, 2026-12-21: "The above should be highlighted to make it easy to see like the below" (Rage-Fuelled, trigger 137).
if ataxiaBasher_frenzyReady then ataxiaBasher_frenzyReady() end
if ataxiaBasher_dsAlert then ataxiaBasher_dsAlert("Hunter's Avatar: FRENZY is READY", "chartreuse") end
