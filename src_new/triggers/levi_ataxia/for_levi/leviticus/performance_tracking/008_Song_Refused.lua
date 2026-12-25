--[[mudlet
type: trigger
name: Song Refused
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
- pattern: How are you going to perform a song without your instrument wielded?
  type: 3
]]--

-- Our COMPOSE was refused: the lyre is not in our hand (OURS, raw record 2026-12-19 16:46:23.048). The swing goes on at once, and the
-- song stays owed: ataxiaBasher_bardSongTry (basher/002) sends it again.
if ataxiaBasher_bardComposeFree then ataxiaBasher_bardComposeFree() end
