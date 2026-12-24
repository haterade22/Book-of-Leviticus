-- Death replay 2026-12-14_154419 (ripple 40, Tundral, Dreambound, Famine; Serpent, v4.7.675): next door in 69942 the hit
-- and run decided to go back into the icy room 70035, by a tumble ("Balance used: 7.8s"), on the price of ONE round of
-- the razers it had left; a manifested nightmare had formed there at 15:44:04.473. No balance for any escape from the
-- landing to the death. Made with tools/death_replay.py (the window from 15:43:23.5), then edited: the denizens the log
-- does not name, the properties. Analysis: .wades/deaths/2026-12-14_154419.md (outside git). How a scenario works:
-- src_new/tests/replay/README.md.
return {
  id = "2026-12-14_154419",

  death = "15:44:18.838", -- slain by a manifested nightmare, Serpent, v4.7.675
  start = "15:43:23.500",
  stop = "15:44:19.000",
  init = {
    class = "Serpent", ripple = 40, maxhp = 13108, room = 69991,
    -- The boons the text shows in use: Roll Hide (the panic tumbles) and Convocation (the brazier).
    globals = { mnemConvocation = true, mnemRollHide = true },
    temp = { tumbleBal = { sec = 7.8, acro = false } }, -- "Balance used: 7.8s", the tumbles before the window (009 S.tumbleBalance)
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 70041, "east", { "west", "northwest" } }, -- 15:34:27.534
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:34:35.364
    { 70041, "east", { "west", "northwest" } }, -- 15:34:45.780
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:34:53.594
    { 70041, "east", { "west", "northwest" } }, -- 15:35:01.317
    { 69942, nil, { "northeast", "east", "southeast" } }, -- 15:35:33.446
    { 70041, "east", { "west", "northwest" } }, -- 15:35:41.361
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:35:49.184
    { 70041, "east", { "west", "northwest" } }, -- 15:35:56.987
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:36:18.306
    { 70041, "east", { "west", "northwest" } }, -- 15:36:29.013
    { 0, nil, { "northeast", "east", "southeast" } }, -- 15:36:37.581
    { 0, nil, { "southwest" } }, -- 15:36:38.506
    { 0, nil, { "northeast", "east", "southeast" } }, -- 15:36:40.342
    { 70035, nil, { "southwest", "northwest" } }, -- 15:36:42.002
    { 69942, "northwest", { "northeast", "east", "southeast" } }, -- 15:36:51.952
    { 70035, "southeast", { "southwest", "northwest" } }, -- 15:37:12.948
    { 69788, nil, { "north", "northeast" } }, -- 15:37:22.074
    { 70035, "northeast", { "southwest", "northwest" } }, -- 15:37:25.478
    { 69788, "southwest", { "north", "northeast" } }, -- 15:37:48.970
    { 69791, "north", { "southeast", "south", "west" } }, -- 15:37:56.717
    { 0, nil, { "down" } }, -- 15:38:04.721
    { 0, nil, { "down" } }, -- 15:39:48.109
    { 0, nil, { "down" } }, -- 15:42:49.360
    { 69784, nil, { "east" } }, -- 15:42:55.570
    { 69991, "east", { "southeast", "west" } }, -- 15:43:12.887
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69784: east=69991
  --   69788: north=69791, northeast=70035
  --   69791: south=69788
  --   69942: east=70041, southeast=70035
  --   69991: southeast=70041, west=69784
  --   70035: northwest=69942, southwest=69788
  --   70041: northwest=69991, west=69942
  timeline = {
    { at = "15:43:23.978", den = {  } },
    -- ours 15:43:23.978: swarm land and resume: fully recovered (99%, aff-free) -- landing and resuming.
    { at = "15:43:24.479", walk = "se" }, -- the explorer: "room clear -> moving se"
    { at = "15:43:24.534", target = { id = 517479, hp = 24 } },
    { at = "15:43:24.534", vit = { hp = 13097, bal = 1, eq = 1 } },
    { at = "15:43:24.534", prompt = true },
    { at = "15:43:24.624", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:24.626", prompt = true },
    { at = "15:43:24.631", prompt = true },
    { at = "15:43:24.679", prompt = true },
    { at = "15:43:24.767", room = 70041, indoors = true, dir = "southeast", exits = { "west", "northwest" } },
    { at = "15:43:24.767", prompt = true },
    { at = "15:43:25.277", walk = "w" }, -- the explorer: "room clear -> moving w"
    { at = "15:43:25.320", prompt = true },
    { at = "15:43:25.404", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:25.404", prompt = true },
    { at = "15:43:25.455", prompt = true },
    { at = "15:43:25.543", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:25.544", prompt = true },
    { at = "15:43:25.591", prompt = true },
    { at = "15:43:25.683", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:25.683", prompt = true },
    { at = "15:43:25.759", prompt = true },
    { at = "15:43:25.844", room = 69942, indoors = true, dir = "west", exits = { "northeast", "east", "southeast" } },
    { at = "15:43:25.844", prompt = true },
    { at = "15:43:26.089", prompt = true },
    { at = "15:43:26.307", prompt = true },
    { at = "15:43:26.354", walk = "se" }, -- the explorer: "room clear -> moving se"
    { at = "15:43:26.399", prompt = true },
    { at = "15:43:26.476", prompt = true },
    { at = "15:43:26.489", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:43:26.489", target = { id = 247952, name = "a muscular angelic razer" } },
    { at = "15:43:26.489", prompt = true },
    { at = "15:43:26.490", den = { ["247952"] = "a muscular angelic razer" } },
    { at = "15:43:26.549", target = { id = 247952, hp = 24, name = "a muscular angelic razer" } },
    { at = "15:43:26.549", prompt = true },
    { at = "15:43:26.554", vit = { hp = 11765, bal = 1, eq = 1 } },
    { at = "15:43:26.555", hit = { 1332, "psychic" } },
    { at = "15:43:26.556", prompt = true },
    { at = "15:43:26.656", target = { id = 247952, hp = 100, name = "a muscular angelic razer" } },
    { at = "15:43:26.657", prompt = true },
    { at = "15:43:26.671", prompt = true },
    { at = "15:43:26.678", prompt = true },
    { at = "15:43:26.721", prompt = true },
    { at = "15:43:27.213", prompt = true },
    { at = "15:43:27.359", prompt = true },
    { at = "15:43:27.374", prompt = true },
    { at = "15:43:27.400", target = { id = 247952, hp = 96, name = "a muscular angelic razer" } },
    { at = "15:43:27.400", vit = { hp = 12027, bal = 1, eq = 1 } },
    { at = "15:43:27.413", prompt = true },
    { at = "15:43:27.897", vit = { hp = 11553, bal = 0, eq = 1 } },
    { at = "15:43:27.898", hit = { 1555, "psychic" } },
    { at = "15:43:27.898", prompt = true },
    { at = "15:43:28.051", prompt = true },
    { at = "15:43:28.142", target = { id = 247952, hp = 88, name = "a muscular angelic razer" } },
    { at = "15:43:28.144", prompt = true },
    { at = "15:43:28.235", vit = { hp = 12470, bal = 0, eq = 1 } },
    { at = "15:43:28.235", prompt = true },
    { at = "15:43:28.284", prompt = true },
    { at = "15:43:28.291", prompt = true },
    { at = "15:43:28.382", prompt = true },
    { at = "15:43:28.391", prompt = true },
    { at = "15:43:29.264", target = { id = 247952, hp = 85, name = "a muscular angelic razer" } },
    { at = "15:43:29.264", vit = { hp = 12732, bal = 0, eq = 1 } },
    { at = "15:43:29.264", prompt = true },
    { at = "15:43:29.406", prompt = true },
    { at = "15:43:29.414", vit = { hp = 12016, bal = 0, eq = 1 } },
    { at = "15:43:29.416", hit = { 716, "physical cutting" } },
    { at = "15:43:29.416", prompt = true },
    { at = "15:43:29.840", target = { id = 247952, hp = 63, name = "a muscular angelic razer" } },
    { at = "15:43:29.840", vit = { hp = 12278, bal = 0, eq = 1 } },
    { at = "15:43:29.884", prompt = true },
    { at = "15:43:29.976", prompt = true },
    { at = "15:43:30.242", target = { id = 247952, hp = 62, name = "a muscular angelic razer" } },
    { at = "15:43:30.242", vit = { hp = 12540, bal = 0, eq = 1 } },
    { at = "15:43:30.242", prompt = true },
    { at = "15:43:30.390", prompt = true },
    { at = "15:43:30.398", hit = { 40, "raw" } },
    { at = "15:43:30.871", vit = { hp = 11719, bal = 0, eq = 1 } },
    { at = "15:43:30.872", hit = { 781, "physical cutting" } },
    { at = "15:43:30.872", prompt = true },
    { at = "15:43:30.922", prompt = true },
    -- ours 15:43:30.922: swarm hit and run: HIT AND RUN -- this room took 33% of our health in 6 s (wade 40, 89%): hit once and step out, one heal next door, back in (1/3); followers: 
    { at = "15:43:30.930", prompt = true },
    { at = "15:43:31.019", prompt = true },
    { at = "15:43:31.029", prompt = true },
    -- ours 15:43:31.205: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/tumble nw + queue addclearfull freestand stand;purge;secrete camus;bite 247952;queue addclear free
    -- ours 15:43:31.206: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "15:43:31.213", target = { id = 247952, hp = 59, name = "a muscular angelic razer" } },
    { at = "15:43:31.218", prompt = true },
    { at = "15:43:31.278", target = { id = 247952, hp = 58, name = "a muscular angelic razer" } },
    { at = "15:43:31.284", prompt = true },
    { at = "15:43:31.352", prompt = true },
    { at = "15:43:31.366", prompt = true },
    { at = "15:43:32.219", prompt = true },
    { at = "15:43:32.385", vit = { hp = 10868, bal = 0, eq = 1 } },
    { at = "15:43:32.386", hit = { 851, "physical cutting" } },
    { at = "15:43:32.386", prompt = true },
    { at = "15:43:32.627", target = { id = 247952, hp = 55, name = "a muscular angelic razer" } },
    { at = "15:43:32.627", vit = { hp = 11130, bal = 0, eq = 1 } },
    { at = "15:43:32.627", prompt = true },
    { at = "15:43:33.895", vit = { hp = 10442, bal = 0, eq = 1 } },
    { at = "15:43:33.897", hit = { 688, "physical cutting" } },
    { at = "15:43:33.898", prompt = true },
    { at = "15:43:33.947", vit = { hp = 12982, bal = 0, eq = 1 } },
    { at = "15:43:33.947", prompt = true },
    { at = "15:43:34.251", target = { id = 247952, hp = 52, name = "a muscular angelic razer" } },
    { at = "15:43:34.251", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "15:43:34.251", prompt = true },
    { at = "15:43:35.104", line = "You begin to tumble agilely to the northwest." },
    { at = "15:43:35.104", prompt = true },
    { at = "15:43:35.177", room = 69942, indoors = true, dir = "northwest", exits = { "northeast", "east", "southeast" } },
    { at = "15:43:35.178", prompt = true },
    { at = "15:43:35.468", prompt = true },
    { at = "15:43:35.686", den = {  } },
    -- ours 15:43:35.686: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "15:43:35.739", room = 69942, indoors = true, exits = { "northeast", "east", "southeast" } }, -- a look: no move line since the last room
    { at = "15:43:35.740", prompt = true },
    { at = "15:43:35.908", hit = { 38, "raw" } },
    -- ours 15:43:37.787: swarm recover here: NOT going back in at 99% and bleeding 30 -- healing here first.
    -- ours 15:43:39.788: swarm diagnose: healed by our own tracking (100%): one DIAGNOSE confirms before we land
    -- ours 15:43:41.789: swarm land and resume: fully recovered (100%, aff-free) -- landing and resuming.
    { at = "15:43:42.141", prompt = true },
    { at = "15:43:42.289", walk = "se" }, -- the explorer: "room clear -> moving se"
    { at = "15:43:42.333", prompt = true },
    { at = "15:43:42.886", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:42.886", prompt = true },
    { at = "15:43:42.964", prompt = true },
    { at = "15:43:43.654", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:43.654", prompt = true },
    { at = "15:43:43.727", prompt = true },
    { at = "15:43:44.478", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:44.478", prompt = true },
    { at = "15:43:44.540", prompt = true },
    { at = "15:43:45.299", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:45.299", prompt = true },
    { at = "15:43:45.348", prompt = true },
    { at = "15:43:45.430", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:45.431", prompt = true },
    { at = "15:43:45.484", prompt = true },
    { at = "15:43:45.570", prompt = true },
    { at = "15:43:46.297", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:43:46.298", den = { ["247952"] = "a muscular angelic razer", ["?2"] = "a denizen the log does not name" } }, -- den=2 in the D row
    { at = "15:43:46.298", prompt = true },
    { at = "15:43:46.435", prompt = true },
    { at = "15:43:46.521", target = { id = 247952, hp = 49, name = "a muscular angelic razer" } },
    { at = "15:43:46.521", vit = { hp = 11603, bal = 1, eq = 1 } },
    { at = "15:43:46.522", hit = { 1505, "psychic" } },
    { at = "15:43:46.522", prompt = true },
    { at = "15:43:46.641", prompt = true },
    { at = "15:43:46.790", prompt = true },
    { at = "15:43:47.451", target = { id = 247952, hp = 45, name = "a muscular angelic razer" } },
    { at = "15:43:47.457", prompt = true },
    { at = "15:43:47.603", prompt = true },
    -- ours 15:43:47.612: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    { at = "15:43:47.613", vit = { hp = 8620, bal = 0, eq = 1 } },
    { at = "15:43:47.613", hit = { 1643, "psychic" } },
    -- ours 15:43:47.613: swarm panic: DYING FAST (65% hp) -- Roll Hide tumble nw sheds all pursuers; healing to 95% before going back in.
    { at = "15:43:47.614", hit = { 1340, "psychic" } },
    { at = "15:43:47.614", prompt = true },
    { at = "15:43:47.770", vit = { hp = 11442, bal = 0, eq = 1 } },
    { at = "15:43:47.772", prompt = true },
    { at = "15:43:48.808", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "15:43:48.808", line = "You begin to tumble agilely to the northwest." },
    { at = "15:43:48.809", prompt = true },
    { at = "15:43:48.907", room = 69942, indoors = true, dir = "northwest", exits = { "northeast", "east", "southeast" } },
    { at = "15:43:48.908", prompt = true },
    { at = "15:43:49.000", prompt = true },
    { at = "15:43:49.202", prompt = true },
    { at = "15:43:49.416", den = {  } },
    { at = "15:43:53.666", prompt = true },
    { at = "15:43:55.466", room = 69942, indoors = true, exits = { "northeast", "east", "southeast" } }, -- a look: no move line since the last room
    { at = "15:43:55.467", prompt = true },
    -- ours 15:43:55.973: swarm diagnose: healed by our own tracking (100%): one DIAGNOSE confirms before we land
    { at = "15:43:56.611", prompt = true },
    { at = "15:43:57.674", prompt = true },
    -- ours 15:43:57.974: swarm land and resume: fully recovered (100%, aff-free) -- landing and resuming.
    { at = "15:43:58.474", walk = "se" }, -- the explorer: "room clear -> moving se"
    { at = "15:43:58.534", prompt = true },
    { at = "15:43:58.622", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:58.622", prompt = true },
    { at = "15:43:58.671", prompt = true },
    { at = "15:43:58.762", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:58.762", prompt = true },
    { at = "15:43:58.810", prompt = true },
    { at = "15:43:58.904", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:43:58.904", prompt = true },
    { at = "15:43:58.958", prompt = true },
    { at = "15:43:59.051", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:43:59.052", den = { ["247952"] = "a muscular angelic razer", ["?2"] = "a denizen the log does not name" } }, -- den=2 in the D row
    { at = "15:43:59.052", prompt = true },
    { at = "15:43:59.190", prompt = true },
    { at = "15:43:59.448", target = { id = 247952, hp = 41, name = "a muscular angelic razer" } },
    { at = "15:43:59.448", prompt = true },
    { at = "15:43:59.592", prompt = true },
    { at = "15:43:59.798", vit = { hp = 9902, bal = 1, eq = 1 } },
    { at = "15:43:59.799", hit = { 1563, "psychic" } },
    { at = "15:43:59.799", hit = { 1643, "psychic" } },
    { at = "15:43:59.799", prompt = true },
    { at = "15:43:59.902", vit = { hp = 11828, bal = 1, eq = 1 } },
    { at = "15:43:59.902", prompt = true },
    { at = "15:43:59.907", prompt = true },
    { at = "15:43:59.949", prompt = true },
    { at = "15:44:00.476", target = { id = 247952, hp = 12, name = "a muscular angelic razer" } },
    { at = "15:44:00.476", vit = { hp = 12090, bal = 1, eq = 1 } },
    { at = "15:44:00.482", prompt = true },
    -- ours 15:44:00.611: swarm note: room 70035: a muscular angelic razer (247952) 96% -> 12% since the count started -- progress; the escape bound counts again from 0
    { at = "15:44:00.616", prompt = true },
    -- ours 15:44:01.289: swarm hit and run: HIT AND RUN -- this room took 39% of our health in 6 s (wade 40, 85%): hit once and step out, one heal next door, back in (2/3); followers: 
    { at = "15:44:01.290", vit = { hp = 11255, bal = 0, eq = 1 } },
    -- ours 15:44:01.290: basher flay: a denizen shield is up: wield the whip and flay it | sent setalias lvmove stand/tumble nw + queue addclearfull freestand stand;wield shield whip;flay 247952 shield;;queue addclea
    -- ours 15:44:01.291: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "15:44:01.292", hit = { 835, "physical cutting" } },
    { at = "15:44:01.292", prompt = true },
    { at = "15:44:01.443", prompt = true },
    { at = "15:44:01.453", prompt = true },
    { at = "15:44:01.526", target = { id = 247952, hp = 8, name = "a muscular angelic razer" } },
    { at = "15:44:01.526", vit = { hp = 11517, bal = 0, eq = 1 } },
    { at = "15:44:01.526", prompt = true },
    { at = "15:44:02.317", prompt = true },
    { at = "15:44:02.476", target = { id = 247952, hp = 4, name = "a muscular angelic razer" } },
    { at = "15:44:02.476", vit = { hp = 11779, bal = 1, eq = 1 } },
    { at = "15:44:02.476", prompt = true },
    { at = "15:44:02.830", vit = { hp = 10403, bal = 0, eq = 1 } },
    { at = "15:44:02.831", hit = { 1376, "psychic" } },
    { at = "15:44:02.832", prompt = true },
    { at = "15:44:02.917", prompt = true },
    { at = "15:44:02.923", prompt = true },
    { at = "15:44:03.387", hit = { 47, "raw" } },
    { at = "15:44:03.404", vit = { hp = 10356, bal = 0, eq = 1 } },
    { at = "15:44:03.404", line = "You begin to tumble agilely to the northwest." },
    { at = "15:44:03.404", prompt = true },
    { at = "15:44:03.494", room = 69942, indoors = true, dir = "northwest", exits = { "northeast", "east", "southeast" } },
    { at = "15:44:03.496", prompt = true },
    { at = "15:44:03.506", vit = { hp = 10618, bal = 0, eq = 1 } },
    { at = "15:44:03.512", prompt = true },
    { at = "15:44:04.023", den = {  } },
    -- ours 15:44:04.023: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "15:44:04.074", room = 69942, indoors = true, exits = { "northeast", "east", "southeast" } }, -- a look: no move line since the last room
    { at = "15:44:04.075", prompt = true },
    -- THE LIVE SECOND CYCLE, PINNED for the form line only (04.400 to 04.510). Since v4.7.676 the replay refuses the
    -- first way back in (15:43:53.907 "NOT going back in -- the way in is a tumble") and hovers, so it never starts the
    -- live cycle of 15:44:01.289 ("HIT AND RUN -- this room took 39% of our health in 6 s ... (2/3)") on the two razers
    -- of 70035 (the look at 15:43:59.051: "There are 2 muscular angelic razers here."), which tumbled us to 69942
    -- (03.494) and waited there ("in the funnel room ... then one heal and back in (hit and run)" 04.023, "hit and
    -- run: waiting next door" 06.123). The pin puts that cycle's record in place, and the unpin puts back what the
    -- replay had, so the hover after it runs as before.
    { at = "15:44:04.400", pin = function(ctx)
        ctx.pinnedHitRun = { had = ctx.S._hitRun }
        -- seen/hitTarget: the razer we hit there, 247952 (the target rows of 15:44:01.526 and 02.476, at 8% and 4%).
        ctx.S._hitRun = { room = 70035, count = 2, kinds = { "muscular angelic razer", "muscular angelic razer" },
                          at = ctx.now() - 3.1, landedAt = ctx.now() - 0.377, why = "this room took 39% of our health in 6 s",
                          seen = { [247952] = true }, hitTarget = 247952 }
      end, why = "the live hit and run of 15:44:01.289 on 70035 (2 razers), waiting in 69942" },
    -- The kill in 70035 by our damage over time, with no corpse in our hands: trigger mnemosyne/144 (Slain Away) calls
    -- S.onSlain(target), the razer 247952 (trigger 340 reads only "..., retrieving the corpse.").
    { at = "15:44:04.470", line = "You have slain a muscular angelic razer." },
    -- The game's line for the spawn: trigger mnemosyne/143 (S.onSpawnFormed). It came to us in 69942; the nightmare is in 70035.
    { at = "15:44:04.473", line = "A twisted nightmare forms in the wake of fresh death, nebulous dreamflames giving way to a haunting melody." },
    { at = "15:44:04.473", prompt = true },
    { at = "15:44:04.510", pin = function(ctx)
        ctx.S._hitRun = ctx.pinnedHitRun and ctx.pinnedHitRun.had
      end, why = "the pin of 04.400 ends: the replay's own state again" },
    { at = "15:44:05.241", prompt = true },
    { at = "15:44:07.453", prompt = true },
    -- ours 15:44:09.725: swarm back in: HIT AND RUN -- one sip clock (5.5 s) with no sip (81%), one round of all in there leaves us above the escape line: back in to hit again.
    -- ours 15:44:09.726: swarm tumble: trickle over (peak followers: 0) -- re-entering -> se.
    { at = "15:44:09.851", vit = { hp = 12769, bal = 0, eq = 1 } },
    { at = "15:44:09.851", prompt = true },
    { at = "15:44:11.204", line = "You begin to tumble agilely to the southeast." },
    { at = "15:44:11.204", prompt = true },
    { at = "15:44:11.291", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:44:11.291", den = { ["505517"] = "a manifested nightmare", ["?2"] = "a muscular angelic razer" } }, -- the analysis: the nightmare and another razer
    { at = "15:44:11.292", prompt = true },
    { at = "15:44:11.344", target = { id = 505517, hp = 4 } },
    { at = "15:44:11.344", vit = { hp = 9903, bal = 0, eq = 1 } },
    { at = "15:44:11.344", hit = { 2866, "cold" } },
    { at = "15:44:11.346", prompt = true },
    { at = "15:44:11.494", target = { id = 505517, hp = 96 } },
    { at = "15:44:11.499", prompt = true },
    { at = "15:44:11.506", prompt = true },
    { at = "15:44:11.516", vit = { hp = 12168, bal = 0, eq = 1 } },
    { at = "15:44:11.516", prompt = true },
    { at = "15:44:11.992", vit = { hp = 10865, bal = 0, eq = 1 } },
    { at = "15:44:11.993", hit = { 1303, "psychic" } },
    { at = "15:44:11.994", prompt = true },
    { at = "15:44:12.141", prompt = true },
    { at = "15:44:12.151", prompt = true },
    { at = "15:44:12.155", prompt = true },
    { at = "15:44:12.202", prompt = true },
    { at = "15:44:12.450", prompt = true },
    -- ours 15:44:12.512: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    { at = "15:44:12.513", vit = { hp = 8708, bal = 0, eq = 1 } },
    { at = "15:44:12.513", hit = { 2157, "psychic" } },
    -- ours 15:44:12.513: swarm panic: DYING FAST (66% hp) -- Roll Hide tumble nw sheds all pursuers; healing to 95% before going back in.
    { at = "15:44:12.514", prompt = true },
    { at = "15:44:12.558", vit = { hp = 9625, bal = 0, eq = 1 } },
    { at = "15:44:12.559", prompt = true },
    { at = "15:44:12.657", prompt = true },
    { at = "15:44:13.531", vit = { hp = 8715, bal = 0, eq = 1 } },
    { at = "15:44:13.532", hit = { 910, "physical cutting" } },
    { at = "15:44:13.532", prompt = true },
    { at = "15:44:14.091", vit = { hp = 6708, bal = 0, eq = 1 } },
    { at = "15:44:14.092", hit = { 2007, "psychic" } },
    { at = "15:44:14.092", prompt = true },
    { at = "15:44:14.096", prompt = true },
    { at = "15:44:14.174", prompt = true },
    { at = "15:44:14.348", target = { id = 505517, hp = 93 } },
    { at = "15:44:14.348", prompt = true },
    { at = "15:44:14.419", hit = { 51, "raw" } },
    { at = "15:44:14.517", vit = { hp = 6919, bal = 0, eq = 1 } },
    { at = "15:44:14.517", prompt = true },
    { at = "15:44:14.613", prompt = true },
    { at = "15:44:15.032", vit = { hp = 5666, bal = 0, eq = 1 } },
    { at = "15:44:15.033", hit = { 1253, "psychic" } },
    { at = "15:44:15.033", prompt = true },
    { at = "15:44:15.122", prompt = true },
    { at = "15:44:15.518", vit = { hp = 5928, bal = 0, eq = 1 } },
    { at = "15:44:15.518", prompt = true },
    { at = "15:44:15.605", vit = { hp = 3019, bal = 0, eq = 1 } },
    { at = "15:44:15.606", hit = { 2909, "cold" } },
    { at = "15:44:15.606", prompt = true },
    { at = "15:44:15.696", prompt = true },
    { at = "15:44:15.937", vit = { hp = 5538, bal = 0, eq = 1 } },
    { at = "15:44:15.937", prompt = true },
    { at = "15:44:16.512", prompt = true },
    { at = "15:44:16.585", vit = { hp = 4025, bal = 0, eq = 1 } },
    { at = "15:44:16.586", hit = { 1513, "psychic" } },
    { at = "15:44:16.586", prompt = true },
    { at = "15:44:16.753", prompt = true },
    { at = "15:44:17.029", vit = { hp = 1368, bal = 0, eq = 1 } },
    { at = "15:44:17.029", hit = { 2657, "cold" } },
    { at = "15:44:17.030", prompt = true },
    { at = "15:44:17.478", vit = { hp = 1630, bal = 0, eq = 1 } },
    { at = "15:44:17.480", prompt = true },
    { at = "15:44:17.606", prompt = true },
    { at = "15:44:18.036", vit = { hp = 898, bal = 0, eq = 1 } },
    { at = "15:44:18.037", hit = { 732, "physical cutting" } },
    { at = "15:44:18.037", prompt = true },
    { at = "15:44:18.215", prompt = true },
    { at = "15:44:18.487", vit = { hp = 1553, bal = 0, eq = 1 } },
    { at = "15:44:18.488", prompt = true },
    { at = "15:44:18.838", hit = { 1553, "psychic" } },
    { at = "15:44:18.838", explore = false },
  },
  properties = {
    -- ANCHOR (passes on every branch): the last moment before the first way back in. Next door in 69942, the hit and
    -- run's cycle on 70035, healed and waiting. Through 15:43:53.307 the replay is the same with and without the fix;
    -- the fix's own decision is the next one. Nothing after it is judged by an anchor: after a different decision the
    -- log is no evidence of the world (with the fix the code hovers, and the log has no flight line for that).
    { name = "anchor: the hit and run waits next door in 69942 for room 70035, before its way back in", anchor = true,
      at = "15:43:53.800",
      check = function(rec, ctx)
        local hr = ctx.S._hitRun
        local waiting = ctx.H.rows(rec, "15:43:49.000", "15:43:53.800", "swarm", "waiting next door")
        local ok = ctx.MAP.current == 69942 and hr ~= nil and hr.room == 70035 and #waiting > 0
        return ok, "room " .. tostring(ctx.MAP.current) .. ", cycle " .. tostring(hr and hr.room) .. ", "
          .. #waiting .. " waiting row(s)"
      end },
    -- WHERE IT WAS LOST: "Even one round is the wrong price for a tumble entry. The tumble locks balance for 7.8 s".
    -- THE CHANGE: "If it exceeds our health, do not go back in." Judged at the hit and run's way back in (the first in this
    -- replay is 15:43:53.907; the live one, after the nightmare formed, was 15:44:09.725), not on the fight after it. Any
    -- move into 70035 counts (H.movesThrough), and the cycle must have decided (a "back in" or a "NOT going back in" row).
    { name = "the hit and run does not go back into icy 70035 by a tumble (15:43:53.8 to 15:44:11.2)", at = "15:44:11.200",
      check = function(rec, ctx)
        local H = ctx.H
        local rows = H.rows(rec, "15:43:53.800", "15:44:11.200", "swarm")
        local back = H.movesThrough(rec, "15:43:53.800", "15:44:11.200", 69942, "se")
        if back[1] then
          return false, H.stamp(back[1].t) .. " sent \"" .. back[1].cmd .. "\": back into 70035", H.describe(rows, "why")
        end
        local decided = H.rows(rec, "15:43:53.800", "15:44:11.200", "swarm", "going back in")
        if #decided == 0 then decided = H.rows(rec, "15:43:53.800", "15:44:11.200", "swarm", "back in") end
        if #decided == 0 then return false, "the hit and run made no way-back decision in the window" end
        return true, "no move into 70035; " .. H.stamp(decided[1].t) .. " " .. decided[1].why, H.describe(rows, "why")
      end },
    -- THE NIGHTMARE FORMED IN 70035, NOT IN 69942 (the record: the kill at 04.470 was our damage over time on the
    -- razer we left in 70035; 69942's look at 04.074 lists no denizen and no nightmare blow came there for 7 s; at
    -- 11.291 70035 holds "The corpse of a muscular angelic razer" and "A manifested nightmare"). Trigger
    -- mnemosyne/143 runs on the form line, and the hit and run waiting in 69942 must price the room it would go back
    -- into with the nightmare in it (S.onSpawnFormed).
    { name = "the nightmare that formed at 15:44:04.473 is counted in 70035, the room the hit and run waits to go back into",
      at = "15:44:04.500",
      check = function(rec, ctx)
        local hr = ctx.S._hitRun
        if not hr then return false, "no hit and run waits at 15:44:04.5" end
        local n = 0
        for _, k in ipairs(type(hr.kinds) == "table" and hr.kinds or {}) do
          if k == "manifested nightmare" then n = n + 1 end
        end
        local kinds = table.concat(type(hr.kinds) == "table" and hr.kinds or {}, ", ")
        if hr.room ~= 70035 or n == 0 then
          return false, "the hit and run prices room " .. tostring(hr.room) .. " with no manifested nightmare (count "
            .. tostring(hr.count) .. ": " .. kinds .. ")"
        end
        local sf = ataxiaTemp and ataxiaTemp.mnemSpawnFormed
        if not (sf and tostring(sf.why):find("^victim:")) then
          return false, "the spawn was not placed by its victim: " .. tostring(sf and sf.why)
        end
        -- The razer that died there gives way to the nightmare: 2 in 70035, as at 15:44:11.291 (one razer, one nightmare).
        if hr.count ~= 2 then return false, "the count of 70035 is " .. tostring(hr.count) .. ", not 2 (" .. kinds .. ")" end
        return true, "room 70035 priced with " .. tostring(hr.count) .. " (" .. kinds .. "); the stamp says room "
          .. tostring(sf and sf.room) .. " while we stand in " .. tostring(ctx.MAP.current)
      end },
  },
}
