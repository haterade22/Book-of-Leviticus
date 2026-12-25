--[[mudlet
type: alias
name: SHOP OUT
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^shopout$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("the shop key in the kitbag") then return end
send("g pouch from kitbag;g key from pouch;unlock door up;open door up;up;put key in pouch;put pouch in kitbag")