--[[mudlet
type: trigger
name: Skywatch Pull
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Defence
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
- pattern: ^(\w+) flits into view directly overhead\.$
  type: 1
]]--

-- A name the player database does not hold stopped this with an error; it stays without a pull.
if ataxiaNDB_Exists(matches[2]) and ataxiaNDB_getCitizenship(matches[2]) ~= "Mhaldor" then 
send("queue addclear free touch tentacle " ..matches[2])
end