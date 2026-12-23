--[[mudlet
type: trigger
name: Hyena Too Far
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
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
- pattern: ^Your hyena is too far away for you to command like that\.$
  type: 1
]]--

-- The pet has wandered out of command range, so every maul from here on is a no-op until
-- she is back. Recall her and set her to follow so it does not happen again this room
-- (user-directed response).
--
-- This line ALSO means the maul never fired -- so release the cooldown we optimistically
-- armed from our own "You command your hyena to maul..." line (trigger 367). Without this
-- a single out-of-range order would cost a full 30s of maul uptime for nothing.
-- Each time: a second refusal within 10 s left a false cooldown of 30 s (v4.7.830). basher/005 has the 10 s between two recalls.
if ataxiaBasher_hyenaMaulReady then ataxiaBasher_hyenaMaulReady() end
-- Not in a fight: the falcon's recall took 2.97 s of equilibrium (basher/005). The whistle line (trigger 021) drops her and sets her to follow.
ataxiaBasher_petStrayed("hyena")
