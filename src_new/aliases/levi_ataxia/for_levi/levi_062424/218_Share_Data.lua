--[[mudlet
type: alias
name: Share Data
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi share(?: (on|off))?$'
command: ''
packageName: ''
]]--

-- `levi share [on|off]`: one cleaned file of your wade records, to send by hand if you want to (misc_scripts/061)
if ataxiaShare and ataxiaShare.command then ataxiaShare.command(matches[2]) end
