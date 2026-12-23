--[[mudlet
type: alias
name: Catheris
hierarchy:
- Levi_Ataxia
- Classes
- Psion
- Psionics
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^cath$
command: ''
packageName: ''
]]--

-- `cath` is also the Apostate lock (apostate/011): each acts for its own class only.
if not ataxia_isClass("psion") then return end
send("queue addclear free psi excise " ..target)
