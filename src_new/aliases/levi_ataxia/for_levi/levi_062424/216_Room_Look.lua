--[[mudlet
type: alias
name: Room Look
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^(?i)(rl|roomlook)$'
command: ''
packageName: ''
]]--

-- RL / ROOMLOOK (the game's command: the description of the room we are in, kb/raw/help/2.8_looking-and-gaining-
-- information-about-your-surroundings.txt). The alias sends it unchanged and blinks our room on the mapper
-- (misc_scripts/056 leviFlashRoom), as a FARSEE answer does (the maintainer, 2026-12-19).
send(matches[2])
local here = mmp and tonumber(mmp.currentroom)
if here and leviFlashRoom then
  leviFlashRoom(here)
elseif leviDebug then
  leviDebug("locate", "no flash: the mapper does not know our room")
end
