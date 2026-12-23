--[[mudlet
type: trigger
name: Knight SnB Class Grab
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
- Priority Management
- Determine Class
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
- pattern: ^(\w+) quickly lunges to the side, bringing \w+ shield around to smash into
  type: 1
- pattern: ^(\w+) drives the edge of .+ into your throat
  type: 1
- pattern: ^(\w+) smashes the edge of .+ into your kneecaps
  type: 1
- pattern: ^(\w+) pivots rapidly and brings \w+ shield around to batter your head
  type: 1
- pattern: ^(\w+) swings \w+ shield around, smashing your temple
  type: 1
- pattern: ^(\w+) draws .+ back, then lunges forward with a savage strike to your ribs
  type: 1
]]--

-- SnB patterns are shared by all knight classes. Check NDB for specific class.
local attacker = matches[2]
local knownClass = ataxiaNDB_getClass and ataxiaNDB_getClass(attacker)
-- The throat, the temple and the ribs (2026-12-21; the old throat pattern asked for a word between "shield" and "into" and never
-- matched) name a class only for a known knight (class_detect/001, "A KNIGHT'S BLOW THAT PROVES NO CLASS").
if (line:find(" into your throat", 1, true) or line:find(" smashing your temple", 1, true) or line:find(" strike to your ribs", 1, true))
   and not classDetect.KNIGHTS[knownClass or ""] then
  return classDetect.blowOnly(attacker)
end
if knownClass and knownClass ~= "Unknown" then
  classDetect.setAttackerClass(attacker, knownClass)
else
  classDetect.setAttackerClass(attacker, "Runewarden")
end
classDetect.state.attackerSpec = "SnB"
