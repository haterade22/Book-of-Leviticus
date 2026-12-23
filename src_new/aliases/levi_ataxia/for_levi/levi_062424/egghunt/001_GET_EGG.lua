--[[mudlet
type: alias
name: GET EGG
hierarchy:
- Levi_Ataxia
- General
- Egghunt
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^gu$
command: ''
packageName: ''
]]--

-- In dragon form `gu` is the gut attack (043_GUT).
local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""
if cls:find("Dragon") then return end
send("queue addclear free get tumtum")