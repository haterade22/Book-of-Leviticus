-- F5 the torso behind the lock: an earth emanation calcifies the torso; uncured (restoration to the body, a salve:
-- slickness blocks it) it escalates the torso damage (calcifiedtorso record); an earth emanation at serious trauma
-- slays (3148).
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  local r = F.shield(S) or F.killTorso(S)
  if r then return r end
  if not S.affs.slickness then return F.leechLock(S) end   -- salves blocked: what a salve cures now stays
  if S.earth == 3 and not S.calcifiedTorso then return F.c(S, "emanation", "earth") end
  if S.earth < 3 then return F.c(S, S.water == 3 and "bombard" or "mudslide") end   -- earth up, keep slickness
  return F.leechLock(S)
end
