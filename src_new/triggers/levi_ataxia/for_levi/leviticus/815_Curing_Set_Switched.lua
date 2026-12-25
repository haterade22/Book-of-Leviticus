--[[mudlet
type: trigger
name: Curing Set Switched
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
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
- pattern: ^You will now cure using the (\S+) set\.$
  type: 1
]]--

-- "You will now cure using the <set> set." -- the game's answer to `curingset switch <set>` (OURS: bash in the wade
-- records of 2026-12-15/16, 4 times; normal in kb/raw/live/survey_silence_death_2026-12-03.txt:81; sentinel and normal
-- in kb/raw/logs/2026-08-19_leviticus_blademaster-vs-sentinel_loss_Sentinel.txt:1108 and :1395). The bash profile's
-- release waits for it, and it settles an unknown set (ataxia/008 ataxia_bashSwitchSeen, v4.7.706).
if ataxia_bashSwitchSeen then ataxia_bashSwitchSeen(matches[2]) end
if ataxia_curingsetSeen then ataxia_curingsetSeen(matches[2]) end

-- A set carries its own defence list (v4.7.709). A line our own switchers did not mark is a hand-typed or foreign
-- switch: re-apply our list once (deffing/001 ataxia_switchLineSeen).
-- The priorities follow a switch of that kind too (2026-12-24, ataxia/002 ataxia_prioSwitchSeen).
local whose = ataxia_switchLineSeen and ataxia_switchLineSeen(matches[2])
if ataxia_prioSwitchSeen then ataxia_prioSwitchSeen(matches[2], whose == "ours") end
