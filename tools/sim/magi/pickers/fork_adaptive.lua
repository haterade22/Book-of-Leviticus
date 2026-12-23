-- F7 ADAPTIVE, corrected after phase 1b (2026-12-16; .claude/classes/magi.md "Adaptive forks"). Each round, in order:
--   1. CONVERGENCE when its record condition holds (stage 4, every plane 2; a shield first gets ERODE MAINTAIN);
--   2. a shield (not converged): ERODE MAINTAIN when a kill waits, else a meteorite growing a plane (004 P2);
--   3. a kill whose record condition holds: DESTROY (a reading at 40% or less; with no reading, a probe every 6 s
--      while conflagrated), earth emanation at serious trauma, the frozen chain;
--   4. the fire build (F1).
-- Dropped from the first F7: the class-cure blocker (it cost the fight in S1 and 28 s of p90 in S9) and the dissonance
-- planes rung (the stage settings are guesses: live checks). Room: dissonance (prepared) for rung 1.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  if S.diss >= 4 and not S.converged and S.air >= 2 and S.earth >= 2 and S.fire >= 2 and S.water >= 2 then
    return S.shield and F.c(S, "erode", "maintain") or F.c(S, "convergence")
  end
  if S.shield and not S.converged then
    -- P2 of 004 (selectMeteorite): ERODE MAINTAIN when a kill waits behind the shield, else a meteorite that grows a
    -- plane (records 715, 3273), else erode.
    local hp = F.hp(S)
    if S.conflagrated and (not hp or hp <= 40) then return F.c(S, "erode", "maintain") end
    if S.fire < 3 then return F.c(S, "meteorite", "flaming 4") end
    if S.earth < 3 then return F.c(S, "meteorite", "pure 4") end
    if S.water < 3 then return F.c(S, "meteorite", "frozen 4") end
    return F.c(S, "erode", "maintain")
  end
  return F.kill(S) or F.fireBuild(S)
end
