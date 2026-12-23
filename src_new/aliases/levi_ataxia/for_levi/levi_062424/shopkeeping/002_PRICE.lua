--[[mudlet
type: alias
name: PRICE
hierarchy:
- Levi_Ataxia
- General
- Shopkeeping
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^pri (\d+)$
command: ''
packageName: ''
]]--

if not herbivore then return ataxiaEcho("No herb is set: name it first with `her <herb>`.") end
send("price "..herbivore.." at "..matches[2])