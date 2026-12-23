--[[mudlet
type: alias
name: DW Set Scythe
hierarchy:
- Levi_Ataxia
- Classes
- Depthswalker
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^dwscythe (.+)$
command: ''
packageName: ''
]]--

-- `dwscythe <id>` -- the scythe to wield, kept over a restart (misc_scripts/057). `dwscythe none` forgets it: the scythe of
-- your weapon list answers again (ataxia_scythe, misc_scripts/038).
depthswalker.config.scytheId = matches[2] ~= "none" and matches[2] or nil
ataxia_keepSetting("depthswalker.config.scytheId")
if ataxiaEcho then
    ataxiaEcho("[DW] Scythe ID set to: " .. (depthswalker.config.scytheId or "none (your weapon list answers)"))
end
