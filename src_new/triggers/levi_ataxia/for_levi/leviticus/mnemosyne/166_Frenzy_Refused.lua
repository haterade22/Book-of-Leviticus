--[[mudlet
type: trigger
name: Frenzy Refused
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
- pattern: You cannot summon your lycanthropic fury again so soon.
  type: 3
]]--

-- The Hunter's Avatar: the game refuses FRENZY (kb/raw/live/2026-12-22_frenzy_refused.txt). Its own line was hidden from us, so the 30 s
-- start here and the next rounds CLAW. While we know that it is spent (a second FRENZY in the queue), nothing changes.
if ataxiaBasher_frenzyRefused then ataxiaBasher_frenzyRefused() end
