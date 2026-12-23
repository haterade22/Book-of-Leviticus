--[[mudlet
type: alias
name: cath
hierarchy:
- Levi_Ataxia
- Classes
- Apostate
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^cath$
command: ''
packageName: ''
]]--

-- `cath` is also the Psion excise (psionics/006).
if not ataxia_isClass("apostate") then return end
apostate_lock()