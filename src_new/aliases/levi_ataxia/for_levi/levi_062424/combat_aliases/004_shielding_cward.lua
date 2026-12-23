--[[mudlet
type: alias
name: shielding/cward
hierarchy:
- Levi_Ataxia
- Combat
- Combat Aliases
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^(cwd|ts)$
command: ''
packageName: ''
]]--

local atk = combatQueue() -- the shield must stay out of the queue, an attack press would clear it there: ataxia/003, ROUND_RAW
local p1, p2, p3 = "", "", ""

if ataxia_isClass("magi") then
	atk = atk..(matches[2] == "ts" and "touch shield" or "curseward")
elseif ataxia_isClass("priest") then
	atk = atk..(matches[2] == "ts" and "angel aura" or "curseward")
else
	atk = atk..(matches[2] == "ts" and "touch shield" or "curseward")
end

if ataxiaLeave then ataxiaLeave.mine = true end -- typed: it goes while `pvpleave` waits, an automatic shield does not
send("queue addclear freestand " ..atk)