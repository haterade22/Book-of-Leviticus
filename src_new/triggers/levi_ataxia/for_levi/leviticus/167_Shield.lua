--[[mudlet
type: trigger
name: Shield
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- MONK 1
- Monk
- Shikudo Triggers
- Shikudo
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
- pattern: ^A dizzying beam of energy strikes you as your attack rebounds off of (\w+)'s shield\.$
  type: 1
- pattern: ^You are prevented from doing that by the magical shield around (\w+)\.$
  type: 1
]]--

targshield = true
-- Both lines are our attack stopped by his shield (ataxia/017 ataxia_attackBlocked). 275 stamps the beam line too; one
-- line is one stamp.
if ataxia_attackBlocked then ataxia_attackBlocked(matches[2], "shield", "line") end
-- "You are prevented ..." gives our target the shield too: until v4.7.747 it only stamped the block, so no DEMON STRIP (or
-- raze) was chosen and the same attack went into the shield again. The beam line's give is 275's.
if isTargeted(matches[2]) and matches[1]:find("You are prevented", 1, true) then tarAffed("shield") end