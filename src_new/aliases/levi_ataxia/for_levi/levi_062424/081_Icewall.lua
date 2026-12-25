--[[mudlet
type: alias
name: Icewall
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^iw(n|ne|nw|o|i|w|e|se|sw|u|d|s)$
command: ''
packageName: ''
]]--

-- `iwn`, `iwse`, ...: an icewall in that direction with the Bracers of Frost, ours by misc_scripts/038 ataxia_bracers (2026-12-24: the
-- ids of Leviticus stood here, 12 times).
local long = { n = "north", ne = "northeast", e = "east", se = "southeast", s = "south", sw = "southwest", w = "west", nw = "northwest",
  u = "up", d = "down", i = "in", o = "out" }
local bracers = ataxia_bracers("frost")
if not bracers then
  ataxiaEcho("No icewall: your artefact list holds no Bracers of Frost. Read it again with <green>aconfig artefact scan<NavajoWhite>.")
  return
end
send("queue add free point " .. bracers .. " " .. long[matches[2]])
