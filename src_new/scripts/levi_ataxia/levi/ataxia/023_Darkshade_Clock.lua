--[[mudlet
type: script
name: Darkshade Clock
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    THE DARKSHADE CLOCK (2026-12-17): how fast darkshade works where the victim stands. The ONE copy in the code: our
    defence (ataxia/004 ataxia_darkshadeThreshold, the sunlight tick count), the Serpent and Dragon kill routes
    (serpent/004 and dragon/001 darkKill) and the group engine's darkshade route read it. The facts, their sources and
    their grades: kb/afflictions/locks.md, the Darkshade row; the open questions: kb/CONFLICTS.md #114.

    What the logs show (ANOTHER PLAYER: kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt and
    2026-11-01_claes_runewarden-vs-serpent_loss_azbErKcK.txt; OURS by day: the 2026-12-17 spar, below):
      - The damage comes in ticks, "Sunlight shines down upon you mercilessly, rippling across your skin like fire."
        In a room with a lightwall a tick every 2.0 s (Nikita :1181-1456 and :6133-6491, six each; Claes :2118-2391),
        also INDOORS ("A grand foyer in the Oniar estate. (indoors)", Nikita :1034) and at night (:2277).
        Outdoors in daylight with no wall, one every 6.0 s (Claes :3640-3868, "The sun shines brightly overhead", :3434).
        OURS (kb/raw/logs/ours/2026-12-17_161653_Antoninus.log, on a target, outdoors at noon, no wall): the target's
        "<T> lets out a piercing scream, as if wounded by the very sunlight." every 6.05 s (4 intervals, 6.00-6.13 s).
      - The 7th tick is "The sun has rendered you too weak to move a muscle." with paralysis: 14.03 and 14.06 s after the
        darkshade line in a lightwall room (Nikita :1520, :6555).
      - Indoors with no wall the allergy rests: "You feel your allergy to the sun going into temporary remission."
        (Nikita :2109, :3756, :5124, each on entering "Servant quarters. (indoors)").
    The kill times are three arena players' word (ANOTHER PLAYER, Discord via the maintainer, 2026-12-17): about 22 s
    with a lightwall, about 60 s outdoors by day without one. Their ratio (2.7) is close to the tick ratio (3). No death
    by sunlight is logged. Night outdoors without a wall is not known: it is taken as day (the defence must not wait
    longer than by day; the record's own word is "sunlight", so night is no faster than day).

    This file is PURE: it reads the room (ataxia.lightwall, GMCP Room.Info.details, ataxia.time) or a given condition,
    and returns numbers. tools/sim/serpent/serpent_sim.py and tools/sim/dragon/dragon_sim.py load it.
]]--

ataxiaDarkshade = ataxiaDarkshade or {}
local D = ataxiaDarkshade

-- The sunlight tick: 2.0 s with a lightwall (ANOTHER PLAYER), 6.0 s in daylight without (ANOTHER PLAYER and OURS, above).
D.TICK_LIGHTWALL = 2.0
D.TICK_SUN = 6.0
-- The tick that paralyses (ANOTHER PLAYER, Nikita :1520 and :6555: 14 s at 2 s a tick). In daylight 7 x 6 = 42 s is
-- the same count at the slower tick: a MODEL, no log shows it.
D.PARA_TICK = 7
-- The kill: MAINTAINER (2026-12-19): "For serpent with lightwall darkshade is 22 seconds regardless of inside, outside,
-- sun or not. Regular 60 seconds without serpent lightwall". First ANOTHER PLAYER (Discord, 2026-12-17), the same values.
D.KILL_LIGHTWALL = 22
D.KILL_SUN = 60

-- The room now: { lightwall = bool, outdoors = true | false | nil (not read), night = true | false | nil (not read) }.
-- ataxia.lightwall is the room flag (update_stuff/003 from GMCP room items, misc_alerts/005 from the room line).
-- IRE.Time's daynight (misc_scripts/030) is read only when it is a word with "night" or "day" in it: its form is not
-- captured (live check, kb/CONFLICTS.md #114).
function D.liveCond()
  local cond = { lightwall = (type(ataxia) == "table" and ataxia.lightwall == true) or false }
  local det = gmcp and gmcp.Room and gmcp.Room.Info and gmcp.Room.Info.details
  if type(det) == "table" then
    cond.outdoors = true
    for _, d in ipairs(det) do
      if d == "indoors" then cond.outdoors = false end
    end
  end
  local dn = type(ataxia) == "table" and type(ataxia.time) == "table" and ataxia.time.daynight or nil
  if type(dn) == "string" then
    local l = dn:lower()
    if l:find("night", 1, true) then cond.night = true elseif l:find("day", 1, true) then cond.night = false end
  end
  return cond
end

--- The darkshade clock in a room: kill s, paralysis s, tick s and why. cond: as D.liveCond (nil: the room now).
--- Indoors with no lightwall: nil, nil, nil and why (the allergy rests). A room not read counts as outdoors by day.
function ataxia_darkshadeClock(cond)
  cond = cond or D.liveCond()
  if cond.lightwall == true then
    return D.KILL_LIGHTWALL, D.PARA_TICK * D.TICK_LIGHTWALL, D.TICK_LIGHTWALL, "a lightwall in the room"
  end
  if cond.outdoors == false then
    return nil, nil, nil, "indoors with no lightwall (the allergy rests)"
  end
  local why
  if cond.outdoors == nil then
    why = "the room not read: taken as outdoors by day"
  elseif cond.night == true then
    why = "outdoors at night (not known: taken as day)"
  elseif cond.night == false then
    why = "outdoors by day"
  else
    why = "outdoors (day or night not read: taken as day)"
  end
  return D.KILL_SUN, D.PARA_TICK * D.TICK_SUN, D.TICK_SUN, why
end
