--[[mudlet
type: alias
name: Upheaval
hierarchy:
- Levi_Ataxia
- Classes
- Psion
- Emulation
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^gr$
command: ''
packageName: ''
]]--

-- `gr` is also the Infernal and Apostate Gravehands (oppression/001): each acts for its own class only.
if not ataxia_isClass("psion") then return end
send("enact upheaval")
