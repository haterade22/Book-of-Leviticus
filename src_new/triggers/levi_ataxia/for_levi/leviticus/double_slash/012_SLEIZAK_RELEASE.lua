--[[mudlet
type: trigger
name: SLEIZAK RELEASE
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Double Slash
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
- pattern: ^The sleizak rune glitters bright upon (.*).$
  type: 1
]]--

-- SLEIZAK fired (nausea, or voyria): ataxia/016 ataxia_sleizakHit. The one reader of this line since v4.7.797: trigger 232 read it too
-- for our longsword, gave the nausea first, and this one then took it for voyria. This wording is in no log of ours (v4.7.847: none in
-- kb/raw/logs, the fight logs or the wade records); trigger 194 reads the line that our own log has.
ataxia_sleizakHit()
