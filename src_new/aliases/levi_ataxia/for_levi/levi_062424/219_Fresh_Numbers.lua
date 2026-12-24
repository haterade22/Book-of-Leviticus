--[[mudlet
type: alias
name: Fresh Numbers
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi stats(?: (on|off|now))?$'
command: ''
packageName: ''
]]--

-- `levi stats [on|off|now]`: whose numbers the boon screen uses, and newer ones from LEVI's public repository (misc_scripts/062)
if ataxiaStats and ataxiaStats.command then ataxiaStats.command(matches[2]) end
