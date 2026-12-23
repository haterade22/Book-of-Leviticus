--[[mudlet
type: trigger
name: Jinx Stopped
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Shaman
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
- pattern: ^(\w+) is protected from your (\w+) curse by a ward.$
  type: 1
]]--

if not isTargeted(matches[2]) then return end
selectString(line,1)
fg("tomato")
resetFormat()
tarAffed("curseward")
-- 001_Curses and 002_Jinx gave the curse on its own line. What he had before it he still has, and `bleed` is a count, not an affliction.
local curse = curseConvert(matches[3])
if curse ~= "bleed" and curse ~= "breach" and not (ataxiaTemp.curseHad or {})[curse] then erAff(curse) end
tAffs.bleed = math.max((tAffs.bleed or 0) - 40, 0)
