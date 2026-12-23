-- F3 the leech lock: Tabethys's drill route (her kill, kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt
-- 5389-5977). No finisher: the kill is healthleech and the damage of the cycle on a target the focus lock keeps from
-- curing and (if anorexia blocks sips) from sipping. No vibrations.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  return F.shield(S) or F.leechLock(S)
end
