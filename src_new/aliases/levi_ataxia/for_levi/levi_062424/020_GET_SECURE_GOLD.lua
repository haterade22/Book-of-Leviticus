--[[mudlet
type: alias
name: GET SECURE GOLD
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^ggg$
command: ''
packageName: ''
]]--

-- His pouch in the kitbag; for every other player the container of `levi setup basher goldpack` (2026-12-24).
if ataxia_isMaintainer() then
  send("g pouch33977 from kitbag;g gold from pouch33977")
else
  send("get gold from " .. ataxia_goldPack())
end
