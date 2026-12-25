--[[mudlet
type: alias
name: Firelash
hierarchy:
- Levi_Ataxia
- Artefacts
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^fl(i|g|v|t)$
command: ''
packageName: ''
]]--

-- `fli`, `flg`, `flv`, `flt`: a firelash with the Bracers of Flame, ours by misc_scripts/038 ataxia_bracers (2026-12-24).
local at = { i = "icewall", g = "ground", v = "vines", t = "totem" }
local bracers = ataxia_bracers("flame")
if not bracers then
  ataxiaEcho("No firelash: your artefact list holds no Bracers of Flame. Read it again with <green>aconfig artefact scan<NavajoWhite>.")
  return
end
send("queue addclear free point " .. bracers .. " at " .. at[matches[2]])
