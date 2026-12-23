--[[mudlet
type: alias
name: QUAKE
hierarchy:
- Levi_Ataxia
- Classes
- Earth Lord
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^qu$
command: ''
packageName: ''
]]--

local atk = combatQueue()


if shape > 1 and
 ataxiaTemp.parriedLimb == "torso" then
atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake;terran powderise "..target.." torso"

elseif shape > 1 and
 ataxiaTemp.parriedLimb == "head" then
atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake;terran powderise "..target.." head"

elseif shape > 1 and
 ataxiaTemp.parriedLimb == "right leg" then
atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake;terran powderise "..target.." right leg"

elseif shape > 1 and
 ataxiaTemp.parriedLimb == "left leg" then
atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake;terran powderise "..target.." left leg"

elseif shape == 4
and ataxiaTemp.parriedLimb == "none" then

atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake;terran powderise "..target.." "..targetlimb


elseif shape < 2 then


atk = atk.."terran magnet rise;wield shield;assess "..target..";manifest quake"

end
if atk ~= "" then
  send("queue addclear free "..atk)
else
  ataxiaEcho("QUAKE: nothing sent. It needs shape 0 or 1, a parry on head, torso or a leg, or shape 4 and no parry.")
end
