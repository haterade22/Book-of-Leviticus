--[[mudlet
type: alias
name: Sysupdate
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^sysupdate$
command: ''
packageName: ''
]]--

local page = "https://github.com/haterade22/Book-of-Leviticus/releases/latest"
ataxiaEcho("You have v" .. tostring(ataxiaVersion) .. ". Nothing updates by itself: remove the old package in the Package Manager, install the newest one, restart Mudlet once.")
if cechoLink then cechoLink("<cyan>[Open the download page]<reset>\n", string.format("openUrl(%q)", page), page, true) end
