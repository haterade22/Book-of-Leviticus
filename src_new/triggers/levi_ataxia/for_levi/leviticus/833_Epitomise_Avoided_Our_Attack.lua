--[[mudlet
type: trigger
name: Epitomise Avoided Our Attack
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
- pattern: ^Even as you begin your attack (\w+) is in motion, confounding your attempt with preternatural grace\.$
  type: 1
]]--

-- His EPITOMISE avoided our attack: BLOCKED, neither landed nor refused (ataxia/017 ataxia_attackBlocked). Without this the
-- group lock engine counted the round toward "went out 4 times and no line showed it land: it rests 8 s".
if ataxia_attackBlocked then ataxia_attackBlocked(matches[2], "epitomise", "line") end
