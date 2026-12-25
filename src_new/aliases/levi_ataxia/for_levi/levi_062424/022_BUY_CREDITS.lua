--[[mudlet
type: alias
name: BUY CREDITS
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^cr (\d+) (\d+)$
command: ''
packageName: ''
]]--

-- `cr <credits> <price>`. The gold comes out of his pouch; for every other player out of the gold pack, and what is left goes back (2026-12-24).
local buy = "credits buy " .. matches[2] .. " at " .. matches[3]
if ataxia_isMaintainer() then
  send("clearqueue all;g pouch from kitbag;g gold from pouch;" .. buy .. ";put gold in tophat")
else
  local pack = ataxia_goldPack()
  send("clearqueue all;get gold from " .. pack .. ";" .. buy .. ";put gold in " .. pack)
end
