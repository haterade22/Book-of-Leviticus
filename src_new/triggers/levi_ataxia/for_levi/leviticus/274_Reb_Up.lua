--[[mudlet
type: trigger
name: Reb Up
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- BM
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
- pattern: ^The attack rebounds back onto you!$
  type: 1
]]--

-- Our attack rebounded: it is BLOCKED, neither landed nor cured. The stamp goes first, so that it takes back the give of
-- the hit line before it, not the rebounding that the next call gives (ataxia/017 ataxia_attackBlocked).
if ataxia_attackBlocked then ataxia_attackBlocked(nil, "rebounding", "line") end
tAffs.rebounding = true
tarAffed("rebounding")