--[[mudlet
type: trigger
name: Hyena Attack Variable
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Knight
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
- pattern: ^Through the bond with your hyena, you order it to crush (\w+)\.$
  type: 1
- pattern: ^Through the bond with your falcon, you ask it to attack (\w+)\.$
  type: 1
]]--

-- Only for the target we hold: a late answer about the last one kept the pet off the new one (v4.7.688).
if type(target) ~= "string" or isTargeted(matches[2]) then falconattack = true end