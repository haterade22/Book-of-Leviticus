--[[mudlet
type: trigger
name: Drives Off An Affliction
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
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
- pattern: ^Gritting \w+ teeth, (\w+) drives off the attempt to afflict \w+ with (\w+)\.$
  type: 1
]]--

-- METABOLISE drove it off (kb/defences/metabolise.md): our give goes back, an ally's attempt changes nothing (ataxia/017).
-- This folder's own items run after its child folders: a multiline hit trigger that gives on this line has run.
if ataxia_drivenOff then ataxia_drivenOff(matches[2], matches[3]:lower()) end
