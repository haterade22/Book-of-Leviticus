--[[mudlet
type: alias
name: Window Layouts
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: '^levi layout(?: (\w+))?(?: (\w+))?$'
command: ''
packageName: ''
]]--

-- `levi layout`                -- the size of Mudlet now, and the sizes whose window places are stored
-- `levi layout save`           -- store the places of all windows for this size now (it also happens by itself)
-- `levi layout forget <size>`  -- drop a stored size, for example 1920x1040
-- `levi layout on|off`         -- load the places when the size changes (misc_scripts/058)
if ataxiaLayouts and ataxiaLayouts.command then ataxiaLayouts.command(matches[2], matches[3]) end
