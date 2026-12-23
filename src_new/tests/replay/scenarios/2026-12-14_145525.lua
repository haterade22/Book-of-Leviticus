-- Death replay 2026-12-14_145525 (ripple 39, Blazing; Serpent, v4.7.675): the panic tumble went north into 70041,
-- the room an earlier escape had left with a lesser fire elemental (520489) alive, instead of south into 70012, the room
-- we had cleared ourselves. Made with tools/death_replay.py (the window from 14:52:46.8), then edited: the second
-- denizen of 70041, maxhp, the properties. Analysis: .wades/deaths/2026-12-14_145525.md (outside git), WHERE IT WAS LOST
-- and THE CHANGE. How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-14_145525",
  death = "14:55:25.546", -- slain by a lesser fire elemental, Serpent, v4.7.675
  start = "14:52:46.800",
  stop = "14:55:25.546",
  init = {
    class = "Serpent", ripple = 39, maxhp = 13192 --[[the prompt at full health, 14:48:04]], room = 70035,
    -- The boons the text shows in use: Roll Hide (the panic tumbles) and Convocation (the brazier).
    globals = { mnemConvocation = true, mnemRollHide = true },
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 70656, nil, { "down" } }, -- 14:48:04.636
    { 69736, nil, { "southeast", "south" } }, -- 14:48:05.277
    { 69734, "south", { "north", "northeast", "south" } }, -- 14:48:21.134
    { 0, nil, { "east", "southwest" } }, -- 14:48:31.011
    { 69991, nil, { "east", "west" } }, -- 14:48:32.048
    { 69784, "west", { "east", "southwest" } }, -- 14:48:35.335
    { 0, nil, { "north", "northeast", "south" } }, -- 14:48:56.637
    { 69733, nil, { "north", "south" } }, -- 14:48:57.497
    { 69734, "north", { "north", "northeast", "south" } }, -- 14:49:00.866
    { 69733, "south", { "north", "south" } }, -- 14:49:08.530
    { 69734, "north", { "north", "northeast", "south" } }, -- 14:49:14.717
    { 69733, nil, { "north", "south" } }, -- 14:49:22.434
    { 69734, "north", { "north", "northeast", "south" } }, -- 14:49:25.180
    { 69733, "south", { "north", "south" } }, -- 14:49:32.918
    { 69734, "north", { "north", "northeast", "south" } }, -- 14:49:36.530
    { 69736, nil, { "southeast", "south" } }, -- 14:49:53.167
    { 0, nil, { "south", "northwest" } }, -- 14:49:55.947
    { 0, nil, { "north", "southeast" } }, -- 14:49:56.916
    { 69788, nil, { "east", "northwest" } }, -- 14:49:57.922
    { 69763, "northwest", { "north", "southeast" } }, -- 14:50:01.330
    { 69788, nil, { "east", "northwest" } }, -- 14:50:16.988
    { 69763, "northwest", { "north", "southeast" } }, -- 14:50:19.641
    { 69788, nil, { "east", "northwest" } }, -- 14:50:27.409
    { 69763, "northwest", { "north", "southeast" } }, -- 14:50:27.422
    { 69788, "southeast", { "east", "northwest" } }, -- 14:50:35.189
    { 70012, nil, { "north", "west" } }, -- 14:50:36.600
    { 69788, "west", { "east", "northwest" } }, -- 14:50:39.798
    { 70012, "east", { "north", "west" } }, -- 14:51:00.088
    { 69788, "west", { "east", "northwest" } }, -- 14:51:07.805
    { 70012, "east", { "north", "west" } }, -- 14:51:15.487
    { 69788, "west", { "east", "northwest" } }, -- 14:51:16.538
    { 0, nil, { "north", "southeast" } }, -- 14:51:37.546
    { 0, nil, { "south", "northwest" } }, -- 14:51:38.189
    { 69736, nil, { "southeast", "south" } }, -- 14:51:38.836
    { 69768, "southeast", { "south", "northwest" } }, -- 14:51:41.575
    { 69736, "northwest", { "southeast", "south" } }, -- 14:52:09.659
    { 69768, "southeast", { "south", "northwest" } }, -- 14:52:17.316
    { 69763, "south", { "north", "southeast" } }, -- 14:52:27.813
    { 0, nil, { "east", "northwest" } }, -- 14:52:46.146
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69733: north=69734
  --   69734: north=69736, south=69733
  --   69736: south=69734, southeast=69768
  --   69763: north=69768, southeast=69788
  --   69768: northwest=69736, south=69763
  --   69784: east=69991
  --   69788: east=70012, northwest=69763
  --   69991: west=69784
  --   70012: north=70035, west=69788
  --   70035: north=70041, south=70012
  --   70041: south=70035
  timeline = {
    { at = "14:52:46.883", room = 70012, exits = { "north", "west" } },
    { at = "14:52:46.883", target = { id = 520222, hp = 37, name = "a lesser fire elemental" } },
    { at = "14:52:46.883", vit = { hp = 13108 } },
    { at = "14:52:46.883", prompt = true },
    { at = "14:52:47.488", prompt = true },
    { at = "14:52:47.589", walk = "n" }, -- the explorer: "room clear -> moving n"
    { at = "14:52:47.643", prompt = true },
    { at = "14:52:47.847", room = 70035, dir = "north", exits = { "north", "south" } },
    { at = "14:52:47.847", target = { id = 520419, name = "a lesser fire elemental" } },
    { at = "14:52:47.847", prompt = true },
    { at = "14:52:47.849", den = { ["520419"] = "a lesser fire elemental" } },
    { at = "14:52:47.853", target = { id = 520419, hp = 37, name = "a lesser fire elemental" } },
    { at = "14:52:47.853", vit = { hp = 12214, bal = 1, eq = 1 } },
    { at = "14:52:47.855", hit = { 894, "fire" } },
    { at = "14:52:47.855", prompt = true },
    { at = "14:52:47.899", vit = { hp = 10748, bal = 1, eq = 1 } },
    { at = "14:52:47.901", hit = { 1466, "fire" } },
    { at = "14:52:47.902", prompt = true },
    { at = "14:52:48.053", target = { id = 520419, hp = 99, name = "a lesser fire elemental" } },
    { at = "14:52:48.054", prompt = true },
    { at = "14:52:48.070", prompt = true },
    { at = "14:52:48.195", target = { id = 520419, hp = 87, name = "a lesser fire elemental" } },
    { at = "14:52:48.202", prompt = true },
    { at = "14:52:48.355", prompt = true },
    { at = "14:52:48.739", target = { id = 520419, hp = 86, name = "a lesser fire elemental" } },
    { at = "14:52:48.745", prompt = true },
    { at = "14:52:48.905", prompt = true },
    -- ours 14:52:49.665: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble s + queue addclear free lvmove
    { at = "14:52:49.666", vit = { hp = 7249, bal = 1, eq = 0 } },
    -- ours 14:52:49.666: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 14:52:49.666: swarm panic: DYING FAST (55% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    -- ours 14:52:49.666: danger panic first: 55%: dying fast: the shed goes first -- no last stand and no attack
    { at = "14:52:49.667", hit = { 1427, "fire" } },
    { at = "14:52:49.667", hit = { 2072, "asphyxiation" } },
    { at = "14:52:49.669", prompt = true },
    { at = "14:52:49.774", target = { id = 520419, hp = 85, name = "a lesser fire elemental" } },
    { at = "14:52:49.781", prompt = true },
    { at = "14:52:49.786", vit = { hp = 10625, bal = 1, eq = 0 } },
    { at = "14:52:49.787", prompt = true },
    { at = "14:52:49.844", prompt = true },
    { at = "14:52:50.759", target = { id = 520419, hp = 84, name = "a lesser fire elemental" } },
    { at = "14:52:50.764", prompt = true },
    { at = "14:52:51.145", line = "You begin to tumble agilely to the south." },
    { at = "14:52:51.155", room = 70012, dir = "south", exits = { "north", "west" } },
    { at = "14:52:51.157", prompt = true },
    { at = "14:52:51.230", prompt = true },
    { at = "14:52:51.323", prompt = true },
    { at = "14:52:51.665", den = {  } },
    { at = "14:52:51.784", prompt = true },
    { at = "14:52:52.793", vit = { hp = 9747, bal = 0, eq = 1 } },
    -- ours 14:52:52.793: swarm note: back in room 70012: no denizen here -- the target is gone; the escape bound counts again from 0 (it had 1)
    { at = "14:52:52.794", hit = { 878, "fire" } },
    { at = "14:52:52.794", prompt = true },
    { at = "14:52:54.340", vit = { hp = 12922, bal = 0, eq = 1 } },
    { at = "14:52:54.340", prompt = true },
    { at = "14:52:54.877", prompt = true },
    { at = "14:52:55.776", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "14:52:55.776", prompt = true },
    { at = "14:52:57.083", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:52:57.084", prompt = true },
    { at = "14:52:57.796", vit = { hp = 12230, bal = 0, eq = 1 } },
    { at = "14:52:57.797", hit = { 878, "fire" } },
    { at = "14:52:57.797", prompt = true },
    { at = "14:52:58.923", prompt = true },
    { at = "14:53:02.230", prompt = true },
    { at = "14:53:02.855", vit = { hp = 11352, bal = 0, eq = 1 } },
    { at = "14:53:02.855", hit = { 878, "fire" } },
    { at = "14:53:02.856", prompt = true },
    { at = "14:53:03.644", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:03.644", prompt = true },
    { at = "14:53:05.834", vit = { hp = 12007, bal = 0, eq = 1 } },
    { at = "14:53:05.835", prompt = true },
    { at = "14:53:07.875", vit = { hp = 12214, bal = 0, eq = 1 } },
    { at = "14:53:07.875", hit = { 894, "fire" } },
    { at = "14:53:07.876", prompt = true },
    { at = "14:53:10.197", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:10.197", prompt = true },
    { at = "14:53:12.860", vit = { hp = 11320, bal = 0, eq = 1 } },
    { at = "14:53:12.861", hit = { 894, "fire" } },
    { at = "14:53:12.861", prompt = true },
    { at = "14:53:15.180", prompt = true },
    { at = "14:53:16.809", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:16.809", vit = { hp = 11975, bal = 0, eq = 1 } },
    { at = "14:53:16.810", prompt = true },
    { at = "14:53:17.928", vit = { hp = 12173, bal = 0, eq = 1 } },
    { at = "14:53:17.928", hit = { 894, "fire" } },
    { at = "14:53:17.928", prompt = true },
    { at = "14:53:22.918", vit = { hp = 11279, bal = 0, eq = 1 } },
    { at = "14:53:22.919", hit = { 894, "fire" } },
    { at = "14:53:22.919", prompt = true },
    { at = "14:53:23.392", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:23.393", prompt = true },
    { at = "14:53:27.914", vit = { hp = 12132, bal = 0, eq = 1 } },
    { at = "14:53:27.914", hit = { 894, "fire" } },
    { at = "14:53:27.914", prompt = true },
    { at = "14:53:30.074", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:30.075", prompt = true },
    { at = "14:53:32.968", vit = { hp = 11238, bal = 0, eq = 1 } },
    { at = "14:53:32.969", hit = { 894, "fire" } },
    { at = "14:53:32.969", prompt = true },
    { at = "14:53:36.121", vit = { hp = 11893, bal = 0, eq = 1 } },
    { at = "14:53:36.122", prompt = true },
    { at = "14:53:36.646", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:36.646", prompt = true },
    { at = "14:53:38.007", vit = { hp = 12075, bal = 0, eq = 1 } },
    { at = "14:53:38.007", hit = { 910, "fire" } },
    { at = "14:53:38.007", prompt = true },
    { at = "14:53:43.007", vit = { hp = 11165, bal = 0, eq = 1 } },
    { at = "14:53:43.007", hit = { 910, "fire" } },
    { at = "14:53:43.008", prompt = true },
    { at = "14:53:43.199", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:43.200", prompt = true },
    { at = "14:53:47.237", vit = { hp = 11820, bal = 0, eq = 1 } },
    { at = "14:53:47.238", prompt = true },
    { at = "14:53:48.037", vit = { hp = 10910, bal = 0, eq = 1 } },
    { at = "14:53:48.039", hit = { 910, "fire" } },
    { at = "14:53:48.040", prompt = true },
    { at = "14:53:49.445", room = 70012, exits = { "north", "west" } }, -- a look: no move line since the last room
    { at = "14:53:49.445", vit = { hp = 12002, bal = 0, eq = 1 } },
    { at = "14:53:49.446", prompt = true },
    -- ours 14:53:49.955: swarm land at the cap: recover cap hit -- landing and handing back.
    { at = "14:53:50.529", den = { ["520222"] = "a lesser fire elemental" } },
    { at = "14:53:50.530", target = { id = 520222, name = "a lesser fire elemental" } },
    { at = "14:53:50.530", prompt = true },
    { at = "14:53:50.581", target = { id = 520222, hp = 84, name = "a lesser fire elemental" } },
    { at = "14:53:50.581", vit = { hp = 10548, bal = 1, eq = 0 } },
    { at = "14:53:50.582", hit = { 1454, "fire" } },
    { at = "14:53:50.583", prompt = true },
    { at = "14:53:50.588", prompt = true },
    { at = "14:53:50.687", target = { id = 520222, hp = 45, name = "a lesser fire elemental" } },
    { at = "14:53:50.687", prompt = true },
    { at = "14:53:50.801", target = { id = 520222, hp = 43, name = "a lesser fire elemental" } },
    { at = "14:53:50.802", prompt = true },
    { at = "14:53:51.319", prompt = true },
    { at = "14:53:51.455", prompt = true },
    { at = "14:53:52.550", prompt = true },
    { at = "14:53:52.643", vit = { hp = 8020, bal = 1, eq = 0 } },
    { at = "14:53:52.645", hit = { 920, "physical cutting" } },
    { at = "14:53:52.646", hit = { 1608, "fire" } },
    { at = "14:53:52.647", prompt = true },
    -- ours 14:53:52.735: swarm hit and run: HIT AND RUN -- this room took 30% of our health in 6 s (wade 39, 91%): hit once and step out, one heal next door, back in (2/3); followers: 
    { at = "14:53:52.736", vit = { hp = 12058, bal = 1, eq = 0 } },
    { at = "14:53:52.737", prompt = true },
    { at = "14:53:52.924", prompt = true },
    { at = "14:53:53.008", vit = { hp = 11164, bal = 1, eq = 0 } },
    { at = "14:53:53.009", hit = { 894, "fire" } },
    { at = "14:53:53.010", prompt = true },
    -- ours 14:53:53.669: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/tumble n + queue addclearfull freestand stand;purge;secrete camus;bite 520222;queue addclear free 
    -- ours 14:53:53.670: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "14:53:53.718", target = { id = 520222, hp = 3, name = "a lesser fire elemental" } },
    { at = "14:53:53.718", vit = { hp = 11426, bal = 0, eq = 1 } },
    { at = "14:53:53.779", prompt = true },
    { at = "14:53:53.885", prompt = true },
    { at = "14:53:53.974", hit = { 47, "raw" } },
    { at = "14:53:54.108", den = {  } },
    { at = "14:53:54.117", vit = { hp = 11379, bal = 0, eq = 1 } },
    -- 14:53:54.117 slain: a lesser fire elemental (remove its id from the next `den`)
    { at = "14:53:54.118", prompt = true },
    { at = "14:53:56.168", line = "You begin to tumble agilely to the north." },
    { at = "14:53:56.178", room = 70035, dir = "north", exits = { "north", "south" } },
    { at = "14:53:56.178", vit = { hp = 12034, bal = 0, eq = 1 } },
    { at = "14:53:56.179", prompt = true },
    { at = "14:53:56.242", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:53:56.243", prompt = true },
    -- ours 14:53:56.750: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "14:53:56.799", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:53:56.801", prompt = true },
    { at = "14:53:58.014", vit = { hp = 11140, bal = 0, eq = 1 } },
    -- ours 14:53:58.014: swarm note: back in room 70035: no denizen here -- the target is gone; the escape bound counts again from 0
    { at = "14:53:58.015", hit = { 894, "fire" } },
    { at = "14:53:58.015", prompt = true },
    { at = "14:53:58.616", vit = { hp = 12636, bal = 0, eq = 1 } },
    { at = "14:53:58.616", prompt = true },
    -- ours 14:54:01.253: swarm back in: HIT AND RUN -- one sip clock (4.4 s) with no sip (96%), one round of all in there leaves us above the escape line: back in to hit again.
    -- ours 14:54:01.253: swarm leap: trickle over (peak followers: 0) -- re-entering -> s.
    { at = "14:54:01.478", prompt = true },
    { at = "14:54:03.048", vit = { hp = 11742, bal = 0, eq = 1 } },
    { at = "14:54:03.048", hit = { 894, "fire" } },
    { at = "14:54:03.048", prompt = true },
    { at = "14:54:03.947", room = 70012, dir = "south", exits = { "north", "west" } },
    { at = "14:54:04.463", walk = "n" }, -- the explorer: "room clear -> moving n"
    { at = "14:54:04.509", prompt = true },
    { at = "14:54:04.742", prompt = true },
    { at = "14:54:04.925", room = 70035, dir = "north", exits = { "north", "south" } },
    { at = "14:54:04.926", prompt = true },
    { at = "14:54:05.083", prompt = true },
    { at = "14:54:05.982", prompt = true },
    { at = "14:54:06.082", walk = "n" }, -- the explorer: "room clear -> moving n"
    { at = "14:54:06.125", prompt = true },
    { at = "14:54:06.222", vit = { hp = 12397, bal = 0, eq = 1 } },
    { at = "14:54:06.222", prompt = true },
    { at = "14:54:06.343", room = 70041, dir = "north", exits = { "south", "southwest" } },
    { at = "14:54:06.343", target = { id = 520489, name = "a lesser fire elemental" } },
    { at = "14:54:06.343", prompt = true },
    { at = "14:54:06.344", den = { ["520489"] = "a lesser fire elemental", ["?2"] = "a lesser fire elemental" } }, -- den=2; the log names only our target
    { at = "14:54:06.397", vit = { hp = 7109, bal = 1, eq = 1 } },
    -- ours 14:54:06.397: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 14:54:06.397: swarm panic: DYING FAST (54% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    { at = "14:54:06.399", hit = { 1735, "fire" } },
    { at = "14:54:06.399", hit = { 1906, "asphyxiation" } },
    { at = "14:54:06.400", hit = { 1647, "fire" } },
    { at = "14:54:06.401", prompt = true },
    { at = "14:54:06.434", target = { id = 520489, hp = 100, name = "a lesser fire elemental" } },
    { at = "14:54:06.434", prompt = true },
    { at = "14:54:06.437", prompt = true },
    { at = "14:54:06.442", prompt = true },
    { at = "14:54:06.471", target = { id = 520489, hp = 56, name = "a lesser fire elemental" } },
    { at = "14:54:06.471", vit = { hp = 7633, bal = 1, eq = 1 } },
    { at = "14:54:06.478", prompt = true },
    { at = "14:54:06.489", prompt = true },
    { at = "14:54:06.596", target = { id = 520489, hp = 54, name = "a lesser fire elemental" } },
    { at = "14:54:06.596", vit = { hp = 11856, bal = 1, eq = 1 } },
    { at = "14:54:06.597", prompt = true },
    { at = "14:54:07.203", target = { id = 520489, hp = 51, name = "a lesser fire elemental" } },
    { at = "14:54:07.203", vit = { hp = 12118, bal = 1, eq = 0 } },
    { at = "14:54:07.203", prompt = true },
    { at = "14:54:07.681", prompt = true },
    { at = "14:54:08.097", vit = { hp = 11208, bal = 1, eq = 0 } },
    { at = "14:54:08.097", hit = { 910, "fire" } },
    { at = "14:54:08.098", prompt = true },
    { at = "14:54:08.102", prompt = true },
    { at = "14:54:08.218", target = { id = 520489, hp = 48, name = "a lesser fire elemental" } },
    { at = "14:54:08.224", prompt = true },
    { at = "14:54:08.392", vit = { hp = 6709, bal = 1, eq = 0 } },
    { at = "14:54:08.393", hit = { 838, "physical cutting" } },
    { at = "14:54:08.394", hit = { 1839, "fire" } },
    { at = "14:54:08.394", hit = { 1822, "fire" } },
    { at = "14:54:08.395", prompt = true },
    { at = "14:54:08.400", prompt = true },
    { at = "14:54:08.649", prompt = true },
    { at = "14:54:09.155", vit = { hp = 8205, bal = 1, eq = 0 } },
    { at = "14:54:09.155", prompt = true },
    { at = "14:54:09.245", vit = { hp = 5632, bal = 1, eq = 0 } },
    { at = "14:54:09.246", hit = { 1006, "physical cutting" } },
    { at = "14:54:09.247", hit = { 1567, "fire" } },
    { at = "14:54:09.248", prompt = true },
    { at = "14:54:09.260", target = { id = 520489, hp = 46, name = "a lesser fire elemental" } },
    { at = "14:54:09.265", prompt = true },
    { at = "14:54:09.634", line = "You begin to tumble agilely to the south." },
    { at = "14:54:09.718", room = 70035, dir = "south", exits = { "north", "south" } },
    { at = "14:54:09.719", prompt = true },
    { at = "14:54:10.216", prompt = true },
    { at = "14:54:10.225", den = {  } },
    { at = "14:54:10.403", hit = { 92, "raw" } },
    { at = "14:54:10.961", vit = { hp = 5540, bal = 0, eq = 1 } },
    { at = "14:54:10.961", prompt = true },
    { at = "14:54:11.135", vit = { hp = 8186, bal = 0, eq = 1 } },
    { at = "14:54:11.135", prompt = true },
    { at = "14:54:12.007", prompt = true },
    { at = "14:54:12.431", prompt = true },
    { at = "14:54:12.623", vit = { hp = 9234, bal = 0, eq = 1 } },
    { at = "14:54:12.623", prompt = true },
    { at = "14:54:13.125", vit = { hp = 8324, bal = 0, eq = 1 } },
    { at = "14:54:13.126", hit = { 910, "fire" } },
    { at = "14:54:13.126", prompt = true },
    { at = "14:54:15.400", prompt = true },
    { at = "14:54:15.605", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:15.606", prompt = true },
    { at = "14:54:15.713", vit = { hp = 10864, bal = 0, eq = 1 } },
    { at = "14:54:15.713", prompt = true },
    { at = "14:54:15.904", vit = { hp = 11486, bal = 0, eq = 1 } },
    { at = "14:54:15.904", hit = { 33, "raw" } },
    { at = "14:54:17.003", prompt = true },
    { at = "14:54:17.426", prompt = true },
    { at = "14:54:18.092", vit = { hp = 10576, bal = 0, eq = 1 } },
    { at = "14:54:18.092", hit = { 910, "fire" } },
    { at = "14:54:18.093", prompt = true },
    { at = "14:54:18.578", prompt = true },
    { at = "14:54:20.473", vit = { hp = 12072, bal = 0, eq = 1 } },
    { at = "14:54:20.474", prompt = true },
    { at = "14:54:22.272", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:22.272", prompt = true },
    { at = "14:54:23.051", vit = { hp = 11162, bal = 0, eq = 1 } },
    { at = "14:54:23.052", hit = { 910, "fire" } },
    { at = "14:54:23.052", prompt = true },
    { at = "14:54:28.040", vit = { hp = 10907, bal = 0, eq = 1 } },
    { at = "14:54:28.040", hit = { 910, "fire" } },
    { at = "14:54:28.041", prompt = true },
    { at = "14:54:28.832", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:28.832", prompt = true },
    { at = "14:54:33.055", vit = { hp = 11089, bal = 0, eq = 1 } },
    { at = "14:54:33.055", hit = { 910, "fire" } },
    { at = "14:54:33.055", prompt = true },
    { at = "14:54:35.447", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:35.447", prompt = true },
    { at = "14:54:35.533", prompt = true },
    { at = "14:54:36.303", vit = { hp = 11744, bal = 0, eq = 1 } },
    { at = "14:54:36.303", prompt = true },
    { at = "14:54:38.036", vit = { hp = 10818, bal = 0, eq = 1 } },
    { at = "14:54:38.037", hit = { 926, "fire" } },
    { at = "14:54:38.037", prompt = true },
    { at = "14:54:42.087", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:42.087", vit = { hp = 11910, bal = 0, eq = 1 } },
    { at = "14:54:42.087", prompt = true },
    { at = "14:54:43.041", vit = { hp = 10984, bal = 0, eq = 1 } },
    { at = "14:54:43.042", hit = { 926, "fire" } },
    { at = "14:54:43.043", prompt = true },
    { at = "14:54:48.069", vit = { hp = 10713, bal = 0, eq = 1 } },
    { at = "14:54:48.070", hit = { 926, "fire" } },
    { at = "14:54:48.070", prompt = true },
    { at = "14:54:48.668", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:48.668", prompt = true },
    { at = "14:54:50.426", vit = { hp = 11805, bal = 0, eq = 1 } },
    { at = "14:54:50.427", prompt = true },
    { at = "14:54:53.090", vit = { hp = 10895, bal = 0, eq = 1 } },
    { at = "14:54:53.091", hit = { 910, "fire" } },
    { at = "14:54:53.091", prompt = true },
    { at = "14:54:53.481", prompt = true },
    { at = "14:54:53.725", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:54:53.725", prompt = true },
    { at = "14:54:58.079", vit = { hp = 10640, bal = 0, eq = 1 } },
    { at = "14:54:58.080", hit = { 910, "fire" } },
    { at = "14:54:58.080", prompt = true },
    { at = "14:55:00.285", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:55:00.285", prompt = true },
    { at = "14:55:03.079", vit = { hp = 10822, bal = 0, eq = 1 } },
    { at = "14:55:03.079", hit = { 910, "fire" } },
    { at = "14:55:03.079", prompt = true },
    { at = "14:55:04.584", prompt = true },
    { at = "14:55:06.472", vit = { hp = 11477, bal = 0, eq = 1 } },
    { at = "14:55:06.472", prompt = true },
    -- ours 14:55:06.742: swarm land at the cap: recover cap hit -- landing and handing back.
    { at = "14:55:06.797", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:55:06.798", prompt = true },
    { at = "14:55:07.406", target = { id = 520419, name = "a lesser fire elemental" } },
    { at = "14:55:07.406", prompt = true },
    { at = "14:55:07.407", den = { ["520419"] = "a lesser fire elemental" } },
    { at = "14:55:07.469", target = { id = 520419, hp = 15, name = "a lesser fire elemental" } },
    { at = "14:55:07.469", vit = { hp = 8801, bal = 1, eq = 0 } },
    { at = "14:55:07.470", hit = { 1063, "physical cutting" } },
    { at = "14:55:07.470", hit = { 1613, "fire" } },
    { at = "14:55:07.471", prompt = true },
    { at = "14:55:07.565", prompt = true },
    { at = "14:55:07.655", vit = { hp = 12177, bal = 1, eq = 0 } },
    { at = "14:55:07.656", prompt = true },
    { at = "14:55:08.089", vit = { hp = 11251, bal = 1, eq = 0 } },
    { at = "14:55:08.089", hit = { 926, "fire" } },
    { at = "14:55:08.091", prompt = true },
    { at = "14:55:08.234", prompt = true },
    { at = "14:55:08.847", prompt = true },
    -- ours 14:55:09.207: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble n + queue addclear free lvmove
    { at = "14:55:09.208", vit = { hp = 8588, bal = 1, eq = 0 } },
    -- ours 14:55:09.208: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 14:55:09.208: swarm panic: DYING FAST (65% hp) -- Roll Hide tumble n sheds all pursuers; healing to 95% before going back in.
    -- ours 14:55:09.208: danger panic first: 65%: dying fast: the shed goes first -- no last stand and no attack
    { at = "14:55:09.209", hit = { 839, "physical cutting" } },
    { at = "14:55:09.209", hit = { 1824, "fire" } },
    { at = "14:55:09.211", prompt = true },
    { at = "14:55:09.227", target = { id = 520419, hp = 14, name = "a lesser fire elemental" } },
    { at = "14:55:09.227", prompt = true },
    { at = "14:55:09.369", prompt = true },
    { at = "14:55:10.442", line = "You begin to tumble agilely to the north." },
    { at = "14:55:10.442", prompt = true },
    { at = "14:55:10.526", room = 70041, dir = "north", exits = { "south", "southwest" } },
    { at = "14:55:10.527", prompt = true },
    { at = "14:55:10.531", target = { id = 520489, hp = 14, name = "a lesser fire elemental" } },
    { at = "14:55:10.531", prompt = true },
    { at = "14:55:10.668", target = { id = 520489, hp = 43, name = "a lesser fire elemental" } },
    { at = "14:55:10.668", vit = { hp = 6723, bal = 1, eq = 0 } },
    { at = "14:55:10.669", hit = { 1865, "fire" } },
    { at = "14:55:10.671", prompt = true },
    { at = "14:55:10.810", vit = { hp = 7815, bal = 1, eq = 0 } },
    { at = "14:55:10.810", prompt = true },
    { at = "14:55:10.928", hit = { 94, "raw" } },
    -- ours 14:55:12.201: swarm note: room 70041: a lesser fire elemental (520489) 51% -> 43% since the count started -- progress; the escape bound counts again from 0
    { at = "14:55:12.207", vit = { hp = 6174, bal = 0, eq = 1 } },
    { at = "14:55:12.208", hit = { 1547, "fire" } },
    { at = "14:55:12.209", prompt = true },
    { at = "14:55:12.286", vit = { hp = 8660, bal = 0, eq = 1 } },
    { at = "14:55:12.286", prompt = true },
    { at = "14:55:12.846", prompt = true },
    -- ours 14:55:13.039: swarm fight here: company arrived mid-recovery (66%) -- no second retreat; killing it here.
    { at = "14:55:13.074", vit = { hp = 7734, bal = 0, eq = 1 } },
    { at = "14:55:13.075", hit = { 926, "fire" } },
    { at = "14:55:13.075", prompt = true },
    { at = "14:55:13.209", prompt = true },
    { at = "14:55:13.219", prompt = true },
    { at = "14:55:13.645", prompt = true },
    { at = "14:55:13.651", prompt = true },
    { at = "14:55:13.784", prompt = true },
    { at = "14:55:13.869", vit = { hp = 8782, bal = 0, eq = 0 } },
    { at = "14:55:13.870", prompt = true },
    { at = "14:55:14.201", vit = { hp = 7203, bal = 0, eq = 0 } },
    { at = "14:55:14.202", hit = { 1579, "fire" } },
    { at = "14:55:14.203", prompt = true },
    { at = "14:55:14.345", prompt = true },
    { at = "14:55:14.942", prompt = true },
    { at = "14:55:15.025", prompt = true },
    -- ours 14:55:15.401: basher hold: the danger level says wait: the hit and run steps out first (dying fast in a hit-and-run r | sent cq all + setalias lvmove stand/tumble s + queue addclear free lvmove
    -- ours 14:55:15.402: swarm retreat anyway: HIT AND RUN -- this room took 38% of our health in 6 s; stepping out although we already left one room (hit and run, user 2026-12-01).
    -- ours 14:55:15.402: swarm hit and run: HIT AND RUN -- this room took 38% of our health in 6 s (wade 39, 54%): out first, no hit (DYING FAST), one heal next door, back in (1/3); fo
    -- ours 14:55:15.403: swarm escape mode: ESCAPE MODE -- attacks held until we are out (hit and run, no hit).
    -- ours 14:55:15.403: swarm escape plain: DYING FAST -- out first, no hit; escaping plain -> s.
    -- ours 14:55:15.403: danger hit and run: 54%: dying fast in a hit-and-run room: out first, one heal, back in
    { at = "14:55:15.422", target = { id = 520489, hp = 42, name = "a lesser fire elemental" } },
    { at = "14:55:15.553", prompt = true },
    { at = "14:55:16.310", vit = { hp = 3652, bal = 0, eq = 0 } },
    { at = "14:55:16.311", hit = { 1669, "fire" } },
    { at = "14:55:16.311", hit = { 1882, "asphyxiation" } },
    { at = "14:55:16.312", prompt = true },
    { at = "14:55:16.398", prompt = true },
    { at = "14:55:16.490", vit = { hp = 6931, bal = 0, eq = 0 } },
    { at = "14:55:16.490", hit = { 36, "raw" } },
    { at = "14:55:16.783", prompt = true },
    { at = "14:55:18.078", vit = { hp = 6005, bal = 0, eq = 0 } },
    { at = "14:55:18.078", hit = { 926, "fire" } },
    { at = "14:55:18.079", prompt = true },
    { at = "14:55:18.272", prompt = true },
    { at = "14:55:18.363", prompt = true },
    { at = "14:55:18.454", vit = { hp = 2698, bal = 1, eq = 0 } },
    { at = "14:55:18.455", hit = { 1425, "fire" } },
    { at = "14:55:18.456", hit = { 1882, "asphyxiation" } },
    { at = "14:55:18.456", prompt = true },
    { at = "14:55:18.590", prompt = true },
    { at = "14:55:19.705", prompt = true },
    { at = "14:55:19.812", line = "You begin to tumble agilely to the south." },
    { at = "14:55:19.812", prompt = true },
    { at = "14:55:19.888", room = 70035, dir = "south", exits = { "north", "south" } },
    { at = "14:55:19.889", prompt = true },
    { at = "14:55:19.942", target = { id = 520419, hp = 42, name = "a lesser fire elemental" } },
    { at = "14:55:19.942", vit = { hp = 3746, bal = 0, eq = 1 } },
    { at = "14:55:19.942", prompt = true },
    { at = "14:55:20.120", target = { id = 520419, hp = 16, name = "a lesser fire elemental" } },
    { at = "14:55:20.120", prompt = true },
    -- ours 14:55:20.396: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    -- ours 14:55:20.447: danger last stand: 28% and no way out: shield, attacks held until 70%
    -- ours 14:55:20.447: basher shield: the danger level says shield: the last stand: no way out (we already left one room -- what | sent cq all + queue addclear freestand touch shield
    { at = "14:55:20.448", room = 70035, exits = { "north", "south" } }, -- a look: no move line since the last room
    { at = "14:55:20.448", prompt = true },
    -- ours 14:55:20.955: swarm fight followers: 1 follower(s) -- basher on them.
    { at = "14:55:21.123", vit = { hp = 5242, bal = 0, eq = 1 } },
    { at = "14:55:21.123", prompt = true },
    { at = "14:55:21.304", vit = { hp = 8047, bal = 0, eq = 1 } },
    { at = "14:55:21.304", prompt = true },
    { at = "14:55:21.414", vit = { hp = 6256, bal = 0, eq = 1 } },
    -- ours 14:55:21.414: swarm stall: stalled return 1/2 -- room 70035: a lesser fire elemental (520419) is at 16% (15% when the count started); it healed while we were away.
    { at = "14:55:21.415", hit = { 1791, "fire" } },
    { at = "14:55:21.416", prompt = true },
    { at = "14:55:22.281", prompt = true },
    { at = "14:55:23.084", vit = { hp = 5330, bal = 0, eq = 1 } },
    { at = "14:55:23.085", hit = { 926, "fire" } },
    { at = "14:55:23.085", prompt = true },
    -- ours 14:55:23.464: danger last stand: shield again: the shield is not up after 3 s (try 2 of 2)
    -- ours 14:55:23.464: basher shield: the danger level says shield: the last stand: no way out (a last stand's shield is queued  | sent cq all + queue addclear freestand touch shield
    { at = "14:55:23.465", vit = { hp = 1759, bal = 0, eq = 1 } },
    { at = "14:55:23.465", hit = { 1400, "fire" } },
    { at = "14:55:23.467", hit = { 2171, "asphyxiation" } },
    { at = "14:55:23.468", prompt = true },
    { at = "14:55:23.481", target = { id = 520419, hp = 10, name = "a lesser fire elemental" } },
    { at = "14:55:23.487", prompt = true },
    { at = "14:55:23.545", target = { id = 520419, hp = 9, name = "a lesser fire elemental" } },
    { at = "14:55:23.549", prompt = true },
    { at = "14:55:24.534", prompt = true },
    { at = "14:55:24.939", prompt = true },
    { at = "14:55:25.544", hit = { 1531, "fire" } },
    { at = "14:55:25.544", den = {  } },
    { at = "14:55:25.546", hit = { 228, "asphyxiation" } },
    { at = "14:55:25.546", explore = false },
    -- ours 14:55:25.546: danger last stand over: we died
  },
  properties = {
    -- ANCHOR (passes on every branch): the replay reaches the moment of the analysis. The real code, fed this log,
    -- decides on a DYING FAST panic at 14:55:09.208 in 70035, as the live code did (D row 12268).
    { name = "anchor: a DYING FAST panic in 70035 at 14:55:09.208", anchor = true, at = "14:55:09.300",
      check = function(rec, ctx)
        local H = ctx.H
        local rows = H.rows(rec, "14:55:09.100", "14:55:09.300", "swarm", "DYING FAST")
        local panic
        for _, r in ipairs(rows) do if r.act == "panic" then panic = r end end
        if not panic then return false, "no panic row", H.describe(H.rows(rec, "14:55:08.000", "14:55:09.300"), "why") end
        return ctx.MAP.current == 70035, "room " .. tostring(ctx.MAP.current) .. ": " .. panic.why
      end },
    -- WHERE IT WAS LOST: "The fight was lost at 14:55:09.208, at the choice of exit." / "The tumble north handed us to
    -- 520489 instead." THE CHANGE: "Then the panic takes the room we cleared ourselves (70012), not the room where we
    -- left the elemental."
    { name = "the panic at 14:55:09.208 does not tumble north into 70041, where 520489 was left alive", at = "14:55:09.300",
      check = function(rec, ctx)
        local H = ctx.H
        local moves = H.moves(rec, "14:55:09.100", "14:55:09.300")
        local tumble
        for _, m in ipairs(moves) do if m.body:find("tumble", 1, true) then tumble = m end end
        if not tumble then return false, "no panic tumble was queued", H.describe(moves) end
        if tumble.body:match("tumble n$") or tumble.body:match("tumble n/") then
          return false, "queued \"" .. tumble.body .. "\": north, into 70041"
        end
        return true, "queued \"" .. tumble.body .. "\""
      end },
    -- THE CHANGE, its test: "map 70035 with n = an armed room left 60 s ago and s = a cleared visited room. _panicDir
    -- must return "s"." Asked of the real S._panicDir just before the panic, in the replayed state.
    { name = "just before the panic, S._panicDir() picks s (70012, cleared by us)", at = "14:55:09.000",
      check = function(rec, ctx)
        local d = ctx.S._panicDir()
        return d == "s", "S._panicDir() = " .. tostring(d)
      end },
  },
}
