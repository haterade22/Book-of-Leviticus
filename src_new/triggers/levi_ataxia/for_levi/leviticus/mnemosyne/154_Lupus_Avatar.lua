--[[mudlet
type: trigger
name: Mnemosyne Lupus Avatar
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: issues the first howl of the Hunter's Avatar.
  type: 0
]]--

-- SHRINE SANCTIFY at the shrine to Lupus (Season 3). The line ends: "Back peel your lips, and from the depths of your
-- prodigious chest issues the first howl of the Hunter's Avatar." (kb/raw/live/2026-12-19_lupus_shrine_lycanthropy.txt).
-- A substring of the tail: the game sends the whole line. The Avatar's three attacks go into every class's bash
-- (mnemosyne/004 M.onLupusAvatar, basher/001 ataxiaBasher_lycanRound).
if ataxia and ataxia.mnemosyne and ataxia.mnemosyne.onLupusAvatar then
  ataxia.mnemosyne.onLupusAvatar()
end
