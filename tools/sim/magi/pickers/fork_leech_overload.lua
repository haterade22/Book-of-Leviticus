-- F3b the leech lock with OVERLOAD: an oscillate and a disorientation vibration prepared in the room before the fight;
-- when one lock piece is missing, VIBE DESTABILISE <vibe> <target> <piece> gives exactly it (record 3289; Tabethys's
-- OSCILLATE ... ASTHMA, drill log 437-455). Each overload spends its vibration.
local F = dofile("tools/sim/magi/pickers/forklib.lua")
return function(S)
  local r = F.shield(S)
  if r then return r end
  local miss = F.missing(S)
  if #miss == 1 then
    for _, v in ipairs({ "oscillate", "disorientation" }) do
      if S.vibes[v] then return "vibe destabilise " .. v .. " " .. S.T .. " " .. miss[1] end
    end
  end
  return F.leechLock(S)
end
