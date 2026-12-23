-- F1 fire to DESTROY (forklib F.fireBuild): DESTROY needs a conflagration and 40% health or less (record 3257). No
-- lock gate: against server-side curing the lock does not hold (.claude/classes/magi.md "Adaptive forks", the sim's
-- finding), so the burns are raced against the one-a-balance mending, not locked.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  return F.shield(S) or F.killDestroy(S) or F.fireBuild(S)
end
