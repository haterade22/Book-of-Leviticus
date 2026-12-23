--[[mudlet
type: trigger
name: DEMON STRIP
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Apostate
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
- pattern: ^You bid your Baalzadeen to strip a defence from (\w+)\.$
  type: 1
- pattern: ^\w+ shield defence is stripped\.$
  type: 1
]]--

-- DEMON STRIP took his shield: "You bid your Baalzadeen to strip a defence from Ulvin.", then "His shield defence is
-- stripped." (kb/raw/logs/2026-12-17_tabethys_apostate-vs-psion_win_4SX0tqDC.txt:7061-7062, ANOTHER PLAYER). The first line
-- names him and stamps our target; only the second one, right after it, takes the shield off (apostate/015,
-- apostate.noteStrip and apostate.noteShieldStripped).
if apostate and apostate.noteStrip then
  if matches[2] then apostate.noteStrip(matches[2]) else apostate.noteShieldStripped() end
end
