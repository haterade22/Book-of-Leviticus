--[[mudlet
type: trigger
name: Hellforge Channels
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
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
- pattern: Your relentless drive for the dominion of the one true Lord consumes you.
  type: 3
- pattern: The weak shall serve beneath the whip and all shall bend the knee.
  type: 3
- pattern: Your relentless drive regresses to less extreme levels.
  type: 3
- pattern: The pitiless fury of Evil descends upon you.
  type: 3
]]--

-- HELLFORGE CHANNEL RELENTLESS and CONQUEROR are up (another Infernal's own window, kb/raw/logs/2026-12-17_tabethys_infernal-vs-priest_loss_cbL3jC.txt:2427-2428).
-- basher/005 ataxiaBasher_channelTry sends what is missing at the start of a hunt.
-- The last two lines are HELLFORGE CHANNEL PITILESS with two up (the same log, 3544-3545): only two stand at a time, so ours are gone or will be.
if line:find("regresses", 1, true) or line:find("pitiless", 1, true) then
  if ataxiaBasher_channelsLost then ataxiaBasher_channelsLost(line:find("regresses", 1, true) and "relentless" or nil) end
elseif ataxiaBasher_channelUp then
  ataxiaBasher_channelUp(line:find("relentless drive", 1, true) and "relentless" or "conqueror")
end
