--[[mudlet
type: trigger
name: Shooting
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'yes'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 1
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You draw your bow back and let fly an arrow in the direction of (\w+)\.$
  type: 1
- pattern: Your arrow strikes true!
  type: 3
]]--

-- The hit line holds no name: the name is on the shot line, one line before it.
local at = multimatches[1][2]
if ataxia_partyCallAllowed(at) then send("pt LoS at " .. at .. " - Direct Hit") end
