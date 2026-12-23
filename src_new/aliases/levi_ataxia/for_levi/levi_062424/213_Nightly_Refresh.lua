--[[mudlet
type: alias
name: Nightly Refresh
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi refresh nightly(?: (.*))?$'
command: ''
packageName: ''
]]--

-- `levi refresh nightly on|off|default|status|hour <0-23>|weekday <sun..sat>` (anything else gets the list of words) -- the capture of the game's own records
-- (classlead reports each day, ABADMIN each week), run while you are idle at 05:00 local. ON only for the maintainer's character by default. Script: misc_scripts/052.
if ataxiaNightly and ataxiaNightly.command then
  ataxiaNightly.command(matches[2])
else
  cecho("\n<cyan>[kb] The nightly refresh script (misc_scripts/052) is not loaded.")
end
