-- F6 elemental damage, no lock: spend each plane at major (EMANATION, 3148: all emanations deal damage), STORMHAMMER at
-- 25% or less (our config), else the resonant spell that grows the two highest planes.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  local r = F.shield(S)
  if r then return r end
  local hp = F.hp(S)
  if hp and hp <= 25 then return F.c(S, "stormhammer") end
  for _, pl in ipairs({ "fire", "air", "water", "earth" }) do
    if S[pl] == 3 then return F.c(S, "emanation", pl) end
  end
  if not S.scalded then return F.c(S, "magma") end
  local best, bestv
  for spell, pl in pairs(F.PAIRS) do
    local v = S[pl[1]] + S[pl[2]]
    if bestv == nil or v > bestv or (v == bestv and spell < best) then best, bestv = spell, v end
  end
  return F.c(S, best)
end
