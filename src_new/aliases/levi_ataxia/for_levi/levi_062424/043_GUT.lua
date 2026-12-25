--[[mudlet
type: alias
name: GUT
hierarchy:
- Levi_Ataxia
- Classes
- Dragon
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^gu$
command: ''
packageName: ''
]]--

-- `gu` is also the egg hunt's get (egghunt/001): this one is the dragon's.
local cls = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""
if not cls:find("Dragon") then return end
-- `kconfig` is an alias of another system, and nobody else has it: here the setting of the basher itself.
if ataxia_isMaintainer() then return expandAlias("kconfig bashing attackcommand stand/wield shield/gut &tar") end
ataxiaBasher.dragonIncant, ataxiaBasher.jabBash, ataxiaBasher.wotBash, ataxiaBasher.rageWas = false, false, false, nil
ataxiaEcho("Will bash using gut in dragon.")
ataxia_saveSettings(false)
