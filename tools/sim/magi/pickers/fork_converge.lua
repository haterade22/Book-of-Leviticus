-- F4 CONVERGENCE: dissonance (a room vibration, prepared with creeps and disorientation before the fight) climbs a stage
-- a pulse; it is 'always the last goldenseal affliction to be cured' (record 774), so goldenseal mentals (fulminated,
-- epilepsy, shyness, dizziness) keep it. At stage 4 with every plane at 2, CONVERGENCE (3149): the shield no longer
-- stops us and our damage is multiplied. Then the leech lock's damage.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  if S.converged then return F.leechLock(S) end
  if S.diss >= 4 and S.air >= 2 and S.earth >= 2 and S.fire >= 2 and S.water >= 2 then
    if S.shield then return F.c(S, "erode", "maintain") end
    return F.c(S, "convergence")
  end
  local r = F.shield(S)
  if r then return r end
  if S.diss >= 3 then return F.c(S, F.lowest(S)) end    -- every plane to 2 by stage 4
  return F.leechLock(S)
end
