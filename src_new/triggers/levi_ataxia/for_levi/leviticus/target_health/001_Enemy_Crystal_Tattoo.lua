--[[mudlet
type: trigger
name: Enemy Crystal Tattoo
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Target Health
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
- pattern: ^A look of relief crosses (\w+)'s face as \w+ touches a crystal tattoo\.$
  type: 1
]]--

if target == matches[2] then
php = 100
pm = 100
if type(ataxiaTemp) == "table" and type(ataxiaTemp.manaReading) == "table" and ataxiaTemp.manaReading.who == string.lower(matches[2]) then
  ataxiaTemp.manaReading = nil
end
-- The last ASSESS of him is from before the tattoo: no kill may read it (apostate.targetHealth and its like).
if type(ataxiaTemp) == "table" and type(ataxiaTemp.lastAssessWho) == "string" and ataxiaTemp.lastAssessWho:lower() == matches[2]:lower() then
  ataxiaTemp.lastAssess, ataxiaTemp.lastAssessHp, ataxiaTemp.lastAssessMax = nil, nil, nil
  ataxiaTemp.lastAssessAt, ataxiaTemp.lastAssessWho = nil, nil
end
end


ataxia_boxEcho("BISH TOUCHED CRYSTAL")
