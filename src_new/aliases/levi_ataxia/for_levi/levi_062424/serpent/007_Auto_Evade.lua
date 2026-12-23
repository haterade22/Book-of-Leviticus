--[[mudlet
type: alias
name: Serpent Auto Evade
hierarchy:
- Levi_Ataxia
- Classes
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^srevade(?: (on|off|engaged on|engaged off))?$
command: ''
packageName: ''
]]--

-- `srevade` shows the Serpent auto-evade settings; `srevade on|off` sets the evade from 2 attackers,
-- `srevade engaged on|off` the EVADE that replaces a walk while someone has us engaged (serpent/003_Auto_Evade).
-- Both are on by default, and what you type is kept over a restart (misc_scripts/057).
if not (serpent and serpent.evade) then
  cecho("\n<red>srevade: the Serpent auto-evade script is not loaded.")
  return
end
local want = matches[2]
if want == "on" then
  serpent.config.autoEvade = true
elseif want == "off" then
  serpent.config.autoEvade = false
elseif want == "engaged on" then
  serpent.config.engagedEvade = true
elseif want == "engaged off" then
  serpent.config.engagedEvade = false
end
if want == "on" or want == "off" then ataxia_keepSetting("serpent.config.autoEvade") end
if want == "engaged on" or want == "engaged off" then ataxia_keepSetting("serpent.config.engagedEvade") end
local E = serpent.evade
cecho("\n<white>Serpent auto-evade: " .. (serpent.config.autoEvade == false and "<red>OFF" or "<green>ON")
  .. "<white> -- " .. E.NEEDED .. " attackers within " .. E.WINDOW .. " s, with balance, not "
  .. table.concat(E.BLOCKERS, "/") .. ".")
cecho("\n<white>Serpent evade when engaged: " .. (serpent.config.engagedEvade == false and "<red>OFF" or "<green>ON")
  .. "<white> -- a walk is EVADE while someone here has us engaged, in PvP (not hunting).")
