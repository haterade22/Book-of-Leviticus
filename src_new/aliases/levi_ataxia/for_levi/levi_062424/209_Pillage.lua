--[[mudlet
type: alias
name: Pillage
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^pillage(?: (stop|status|fight on|fight off))?$'
command: ''
packageName: ''
]]--

-- Caravan pillage loop: .claude/projects/caravans/README.md
if leviCaravan_command then leviCaravan_command(matches[2]) else leviEcho("caravan", "The pillage script is not loaded.") end
