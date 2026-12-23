-- F2 GLACIATE behind the lock: the freeze ladder (insulation, shivering, frozen: record 710) is cured by caloric (a
-- salve), so the lock first; then freeze until frozen, HYPOTHERMIA (no curing frozen, record 2044), GLACIATE
-- ('terrible damage', 3147). A player's rule: glaciate needs water and air at 2 (classlead 205, kb/CONFLICTS.md #31).
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  local a = S.affs
  local r = F.shield(S) or F.killGlaciate(S)
  if r then return r end
  if not S.affs.slickness then return F.leechLock(S) end   -- salves blocked: what a salve cures now stays
  if S.water == 3 and not a.nocaloric then return F.c(S, "emanation", "water") end   -- strips insulation (3148)
  return F.c(S, "freeze")
end
