--[[mudlet
type: alias
name: Set Serverside Separator
hierarchy:
- Levi_Ataxia
- Ataxia
- Config
- Toggles
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^aconfig separator (.+)$
command: ''
packageName: ''
]]--

ataxia.settings.separator = leviSetup and leviSetup.separatorWord and leviSetup.separatorWord(matches[2]) or matches[2]
ataxiaEcho("Will now use "..ataxia.settings.separator.." as our separator.")
if ataxia.settings.separator ~= ";" and leviSetup and leviSetup.SEPARATOR_WARNING then ataxiaEcho(leviSetup.SEPARATOR_WARNING) end
ataxia_saveSettings(false)

