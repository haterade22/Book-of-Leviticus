--[[mudlet
type: timer
name: Battlefury Perceive
hierarchy:
- Levi_Ataxia
- For Levi
- Levi_062424
- leviticus
- Levi Ataxia
- MY TIMERS
attributes:
  isActive: 'no'
  isFolder: 'no'
  isTempTimer: 'no'
  isOffsetTimer: 'no'
time: '00:00:01.000'
command: ''
packageName: ''
]]--

-- the nightly refresh (misc_scripts/052, AUTOMATIC) must not read this timer's send as the player's
ataxiaTemp = ataxiaTemp or {}
ataxiaTemp.sendMark = "battlefury perceive timer"
local ok, err = pcall(function() send("battlefury perceive " ..target) end)   -- inside the pcall: a nil target must not leave the mark set
ataxiaTemp.sendMark = nil
if not ok then error(err, 0) end
