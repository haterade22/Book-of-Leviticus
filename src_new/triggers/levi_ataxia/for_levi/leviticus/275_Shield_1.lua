--[[mudlet
type: trigger
name: Shield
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
- pattern: ^A dizzying beam of energy strikes you as your attack rebounds off of (\w+)'s shield.
  type: 1
]]--

-- His shield stopped our attack: BLOCKED (ataxia/017 ataxia_attackBlocked), stamped before the shield is given.
if ataxia_attackBlocked then ataxia_attackBlocked(matches[2], "shield", "line") end
if isTargeted(matches[2]) then tarAffed("shield") end   -- another player's shield is not our target's