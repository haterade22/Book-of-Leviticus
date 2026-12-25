--[[mudlet
type: alias
name: Armour Paragons
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'no'
  isFolder: 'no'
regex: ^barmp$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("three paragons", "Yours: <green>armour help<NavajoWhite>.") then return end
send("queue addclear free pry all;insert paragon417591 into armour embrasure 1; insert paragon361796 into armour embrassure 2;insert paragon514466 into armour embrassure 3")

