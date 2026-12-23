--[[mudlet
type: key
name: Bash
hierarchy:
- Levi_Ataxia
- Levitax
- Movement/Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
keyCode: 16777265
keyModifier: 0
command: ''
packageName: ''
]]--

if not ship_unstable then
  if ataxia_deathRoomRelease then ataxia_deathRoomRelease() end -- pressed in the death room's hold: fight now
  ataxiaBasher_attack()
end