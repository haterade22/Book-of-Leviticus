--[[mudlet
type: trigger
name: Accelerate
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes K-S
- Pariah
- Misc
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
- pattern: ^You raise your right hand, directing the arcane flows to speed the beating of (\w+)'s heart.$
  type: 1
]]--


-- Phase 3 (2026-12-17): only an ACCELERATE on our target counts, toward the incurable voyria (the maintainer's word:
-- incurable from the second ACCELERATE; pariah/001 pariah.stampAccelerate). This first-person line is not captured in
-- kb/raw: UNVERIFIED until live check 265. "Used too many times, duration reset!" is gone: ACCELERATE can no longer
-- reset voyria's progress (changes 52 #28, 2021-03-15).
if not isTargeted(matches[2]) then return end
if pariah and pariah.stampAccelerate then pariah.stampAccelerate(matches[2]) end

if affTimers.voyria then
  affTimers.voyria = affTimers.voyria - 10
  local timeRemaining = 30 - affDuration("voyria")
  deleteLine()
  cecho("\n   <green>"..utf8.char(187).." <Orange>Accelerated VOYRIA <green>"..utf8.char(171))
  if pariah and pariah.voyriaIncurable and pariah.voyriaIncurable() then
    cecho(" <red>INCURABLE (second ACCELERATE)")
  elseif timeRemaining >= 0 then
    cecho(" <green>Time left: "..timeRemaining)
  end
end

if taccelerates == 0 then
taccelerates = 1
elseif taccelerates == 1 then
taccelerates = 2
end
