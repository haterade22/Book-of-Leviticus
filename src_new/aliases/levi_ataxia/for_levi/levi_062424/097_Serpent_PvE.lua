--[[mudlet
type: alias
name: Serpent PvE
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'no'
  isFolder: 'no'
regex: ^serppve$
command: ''
packageName: ''
]]--

if not ataxia_ownOnly("three paragons", "Yours: <green>armour help<NavajoWhite>.") then return end
tempTimer(2,[[send("pry armour embrasure 1;pry armour embrasure 2;pry armour embrasure 3;insert paragon361796 into armour embrasure 1;insert paragon500167 into armour embrasure 2;insert paragon514466 into armour embrasure 3")]])  