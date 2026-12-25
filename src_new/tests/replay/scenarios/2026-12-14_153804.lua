-- Death replay 2026-12-14_153804 (ripple 40, Tundral, Dreambound, Famine; Serpent, v4.7.675): the recovery hover landed
-- healed at 15:37:38.526 ("land and resume"), but escape mode, armed by the DISENGAGE at 33.857, stayed on until its 12 s
-- timer (45.857): the basher held every attack for 7 s at 100% health while a razer hit us. Made with
-- tools/death_replay.py (the window from 15:35:50), then edited: the denizens the log does not name, one room id, the
-- tick at 38.526, the properties. Analysis: .wades/deaths/2026-12-14_153804.md (outside git). How a scenario works:
-- src_new/tests/replay/README.md.
return {
  id = "2026-12-14_153804",
  death = "15:38:04.295", -- slain by an expulsor angel, Serpent, v4.7.675
  start = "15:35:50.000",
  stop = "15:37:50.000",
  init = {
    class = "Serpent", ripple = 40, maxhp = 13192, room = 69942,
    indoors = true, -- the title of that room says so
    -- The boons the text shows in use: Roll Hide (the panic tumbles) and Convocation (the brazier).
    globals = { mnemConvocation = true, mnemRollHide = true },
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 70656, nil, { "down" } }, -- 15:32:59.716
    { 69784, nil, { "east" } }, -- 15:33:00.497
    { 69991, "east", { "southeast", "west" } }, -- 15:33:17.811
    { 0, nil, { "west", "northwest" } }, -- 15:33:42.414
    { 69942, nil, { "northeast", "east", "southeast" } }, -- 15:33:43.386
    { 70041, "east", { "west", "northwest" } }, -- 15:33:46.624
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:33:54.328
    { 70041, "east", { "west", "northwest" } }, -- 15:34:00.768
    { 69942, nil, { "northeast", "east", "southeast" } }, -- 15:34:08.550
    { 70041, "east", { "west", "northwest" } }, -- 15:34:11.159
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:34:19.880
    { 70041, "east", { "west", "northwest" } }, -- 15:34:27.534
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:34:35.364
    { 70041, "east", { "west", "northwest" } }, -- 15:34:45.780
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:34:53.594
    { 70041, "east", { "west", "northwest" } }, -- 15:35:01.317
    { 69942, nil, { "northeast", "east", "southeast" } }, -- 15:35:33.446
    { 70041, "east", { "west", "northwest" } }, -- 15:35:41.361
    { 69942, "west", { "northeast", "east", "southeast" } }, -- 15:35:49.184
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   69784: east=69991
  --   69788: northeast=70035
  --   69942: east=70041, southeast=70035
  --   69991: west=69784
  --   70035: northwest=69942, southwest=69788
  --   70041: west=69942
  timeline = {
    { at = "15:35:50.410", target = { id = 487080, hp = 1 } },
    { at = "15:35:50.410", vit = { hp = 12852 } },
    { at = "15:35:50.410", prompt = true },
    { at = "15:35:50.547", vit = { hp = 11677 } },
    { at = "15:35:50.548", hit = { 1175, "physical cutting" } },
    { at = "15:35:50.549", prompt = true },
    { at = "15:35:50.646", prompt = true },
    { at = "15:35:50.783", prompt = true },
    { at = "15:35:51.632", den = { ["?1"] = "a denizen the log does not name" } }, -- den=1 in the D row
    -- ours 15:35:51.632: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble e + queue addclear free lvmove
    { at = "15:35:51.634", vit = { hp = 9530, bal = 0, eq = 1 } },
    -- ours 15:35:51.634: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 15:35:51.634: swarm panic: DYING FAST (72% hp) -- Roll Hide tumble e sheds all pursuers; healing to 95% before going back in.
    -- ours 15:35:51.634: danger panic first: 72%: dying fast: the shed goes first -- no last stand and no attack
    { at = "15:35:51.635", hit = { 2147, "psychic" } },
    { at = "15:35:51.636", prompt = true },
    { at = "15:35:51.641", prompt = true },
    { at = "15:35:51.773", prompt = true },
    { at = "15:35:53.142", vit = { hp = 7672, bal = 0, eq = 1 } },
    { at = "15:35:53.144", hit = { 1858, "psychic" } },
    { at = "15:35:53.145", prompt = true },
    { at = "15:35:53.237", vit = { hp = 8595, bal = 0, eq = 1 } },
    { at = "15:35:53.239", prompt = true },
    { at = "15:35:53.885", vit = { hp = 12492, bal = 0, eq = 1 } },
    { at = "15:35:53.886", prompt = true },
    { at = "15:35:54.090", prompt = true },
    { at = "15:35:54.633", vit = { hp = 10359, bal = 0, eq = 1 } },
    { at = "15:35:54.635", hit = { 2792, "cold" } },
    { at = "15:35:54.635", prompt = true },
    { at = "15:35:54.814", prompt = true },
    { at = "15:35:56.172", vit = { hp = 8112, bal = 0, eq = 1 } },
    { at = "15:35:56.173", hit = { 2247, "psychic" } },
    { at = "15:35:56.174", prompt = true },
    { at = "15:35:56.339", prompt = true },
    { at = "15:35:56.895", line = "You begin to tumble agilely to the east." },
    { at = "15:35:56.896", prompt = true },
    { at = "15:35:56.987", room = 70041, indoors = true, dir = "east", exits = { "west", "northwest" } },
    { at = "15:35:56.988", prompt = true },
    { at = "15:35:57.495", den = {  } },
    { at = "15:35:58.339", vit = { hp = 10519, bal = 0, eq = 1 } },
    { at = "15:35:58.339", prompt = true },
    { at = "15:35:58.735", prompt = true },
    { at = "15:35:59.132", prompt = true },
    { at = "15:36:02.865", vit = { hp = 12265, bal = 0, eq = 1 } },
    { at = "15:36:02.865", prompt = true },
    { at = "15:36:03.542", room = 70041, indoors = true, exits = { "west", "northwest" } }, -- a look: no move line since the last room
    { at = "15:36:03.542", prompt = true },
    { at = "15:36:04.818", vit = { hp = 13192, bal = 0, eq = 1 } },
    { at = "15:36:04.818", prompt = true },
    { at = "15:36:08.100", prompt = true },
    -- ours 15:36:10.054: swarm diagnose: healed by our own tracking (100%): one DIAGNOSE confirms before we land
    { at = "15:36:10.102", room = 70041, indoors = true, exits = { "west", "northwest" } }, -- a look: no move line since the last room
    { at = "15:36:10.104", prompt = true },
    { at = "15:36:10.190", prompt = true },
    -- ours 15:36:10.614: swarm land and resume: fully recovered (100%, aff-free) -- landing and resuming.
    { at = "15:36:11.222", prompt = true },
    { at = "15:36:11.224", den = { ["?1"] = "a denizen the log does not name" } }, -- den=1 in the D row
    { at = "15:36:11.365", prompt = true },
    { at = "15:36:11.502", vit = { hp = 10165, bal = 1, eq = 0 } },
    { at = "15:36:11.504", hit = { 3027, "cold" } },
    { at = "15:36:11.505", prompt = true },
    { at = "15:36:11.511", vit = { hp = 12507, bal = 1, eq = 0 } },
    { at = "15:36:11.511", prompt = true },
    { at = "15:36:12.439", prompt = true },
    { at = "15:36:13.113", vit = { hp = 11227, bal = 1, eq = 0 } },
    { at = "15:36:13.113", hit = { 1280, "physical cutting" } },
    { at = "15:36:13.114", prompt = true },
    -- ours 15:36:13.160: swarm hit and run: HIT AND RUN -- this room took 32% of our health in 6 s (wade 40, 85%): hit once and step out, one heal next door, back in (1/3); followers: 
    { at = "15:36:13.258", prompt = true },
    { at = "15:36:13.264", prompt = true },
    { at = "15:36:13.275", prompt = true },
    { at = "15:36:14.406", den = {  } },
    -- ours 15:36:14.406: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/tumble w + queue addclearfull freestand stand;get gold;open pack436363;put gold in pack436363;clos
    -- ours 15:36:14.407: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "15:36:14.416", vit = { hp = 12732, bal = 1, eq = 0 } },
    -- 15:36:14.417 slain: a manifested nightmare (remove its id from the next `den`)
    { at = "15:36:14.518", prompt = true },
    { at = "15:36:14.634", prompt = true },
    { at = "15:36:15.647", vit = { hp = 13192, bal = 1, eq = 0 } },
    { at = "15:36:15.648", prompt = true },
    { at = "15:36:17.558", prompt = true },
    { at = "15:36:17.606", room = 70041, indoors = true, exits = { "west", "northwest" } }, -- a look: no move line since the last room
    { at = "15:36:17.607", prompt = true },
    -- ours 15:36:18.167: swarm resend move: escape move lost -- refused: must regain equilibrium; re-sending 1/2 w.
    { at = "15:36:18.290", prompt = true },
    { at = "15:36:18.295", line = "You begin to tumble agilely to the west." },
    { at = "15:36:18.296", prompt = true },
    { at = "15:36:18.305", room = 69942, indoors = true, dir = "west", exits = { "northeast", "east", "southeast" } },
    { at = "15:36:18.306", prompt = true },
    -- ours 15:36:18.816: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "15:36:18.863", room = 69942, indoors = true, exits = { "northeast", "east", "southeast" } }, -- a look: no move line since the last room
    { at = "15:36:18.864", prompt = true },
    { at = "15:36:19.646", prompt = true },
    -- ours 15:36:20.916: swarm note: back in room 69942: no denizen here -- the target is gone; the escape bound counts again from 0
    -- ours 15:36:24.598: swarm back in: HIT AND RUN -- one sip clock (5.5 s) with no sip (100%), one round of all in there leaves us above the escape line: back in to hit again.
    -- ours 15:36:24.599: swarm leap: trickle over (peak followers: 0) -- re-entering -> e.
    { at = "15:36:24.730", prompt = true },
    { at = "15:36:26.096", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:26.096", prompt = true },
    { at = "15:36:26.651", prompt = true },
    { at = "15:36:26.997", prompt = true },
    { at = "15:36:28.784", prompt = true },
    -- ours 15:36:28.861: swarm resend move: escape move lost -- not started 1.0s after we could move; re-sending 1/2 e.
    { at = "15:36:28.998", prompt = true },
    { at = "15:36:29.004", line = "You begin to tumble agilely to the east." },
    { at = "15:36:29.004", prompt = true },
    { at = "15:36:29.011", room = 70041, indoors = true, dir = "east", exits = { "west", "northwest" } },
    { at = "15:36:29.013", prompt = true },
    { at = "15:36:29.522", walk = "w" }, -- the explorer: "room clear -> moving w"
    { at = "15:36:29.677", prompt = true },
    { at = "15:36:34.594", prompt = true },
    { at = "15:36:36.709", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:36.709", prompt = true },
    { at = "15:36:36.756", prompt = true },
    { at = "15:36:36.843", prompt = true },
    { at = "15:36:37.446", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:37.447", prompt = true },
    { at = "15:36:37.495", prompt = true },
    { at = "15:36:37.581", room = 69942, indoors = true, dir = "west", exits = { "northeast", "east", "southeast" } },
    { at = "15:36:37.583", prompt = true },
    { at = "15:36:38.150", prompt = true },
    { at = "15:36:38.250", walk = "ne" }, -- the explorer: "room clear -> moving ne"
    { at = "15:36:38.310", prompt = true },
    { at = "15:36:38.506", room = -1, dir = "northeast", exits = { "southwest" } }, -- the log names no id for this room: -1 stands for it
    { at = "15:36:38.506", prompt = true },
    { at = "15:36:39.014", walk = "sw" }, -- the explorer: "room clear -> moving sw"
    { at = "15:36:39.079", prompt = true },
    { at = "15:36:39.169", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.169", prompt = true },
    { at = "15:36:39.237", prompt = true },
    { at = "15:36:39.323", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.323", prompt = true },
    { at = "15:36:39.368", prompt = true },
    { at = "15:36:39.463", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.463", prompt = true },
    { at = "15:36:39.509", prompt = true },
    { at = "15:36:39.601", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.601", prompt = true },
    { at = "15:36:39.663", prompt = true },
    { at = "15:36:39.758", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.758", prompt = true },
    { at = "15:36:39.805", prompt = true },
    { at = "15:36:39.897", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:39.897", prompt = true },
    { at = "15:36:39.943", prompt = true },
    { at = "15:36:40.023", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:40.023", prompt = true },
    { at = "15:36:40.106", prompt = true },
    { at = "15:36:40.194", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:40.195", prompt = true },
    { at = "15:36:40.243", prompt = true },
    { at = "15:36:40.342", room = 69942, indoors = true, dir = "southwest", exits = { "northeast", "east", "southeast" } },
    { at = "15:36:40.342", prompt = true },
    { at = "15:36:40.900", prompt = true },
    { at = "15:36:41.001", walk = "se" }, -- the explorer: "room clear -> moving se"
    { at = "15:36:41.043", prompt = true },
    { at = "15:36:41.266", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:41.266", prompt = true },
    { at = "15:36:41.324", prompt = true },
    { at = "15:36:41.407", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:41.408", prompt = true },
    { at = "15:36:41.488", prompt = true },
    { at = "15:36:41.578", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:41.578", prompt = true },
    { at = "15:36:41.629", prompt = true },
    { at = "15:36:41.719", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:41.720", prompt = true },
    { at = "15:36:41.765", prompt = true },
    { at = "15:36:41.858", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:36:41.859", prompt = true },
    { at = "15:36:41.905", prompt = true },
    { at = "15:36:42.002", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:36:42.003", target = { id = 364554, name = "an expulsor angel" } },
    { at = "15:36:42.003", den = { ["364554"] = "an expulsor angel" } },
    { at = "15:36:42.003", prompt = true },
    { at = "15:36:42.048", vit = { hp = 11155, bal = 1, eq = 1 } },
    { at = "15:36:42.049", hit = { 2037, "physical blunt" } },
    { at = "15:36:42.049", prompt = true },
    { at = "15:36:42.939", target = { id = 364554, hp = 100, name = "an expulsor angel" } },
    { at = "15:36:42.941", prompt = true },
    { at = "15:36:43.095", target = { id = 364554, hp = 99, name = "an expulsor angel" } },
    { at = "15:36:43.096", prompt = true },
    { at = "15:36:43.120", prompt = true },
    { at = "15:36:43.293", prompt = true },
    { at = "15:36:43.440", prompt = true },
    { at = "15:36:44.783", vit = { hp = 9869, bal = 1, eq = 0 } },
    { at = "15:36:44.785", hit = { 1941, "physical cutting" } },
    { at = "15:36:44.786", prompt = true },
    -- ours 15:36:44.848: swarm hit and run: HIT AND RUN -- this room took 30% of our health in 6 s (wade 40, 75%): hit once and step out, one heal next door, back in (1/3); followers: 
    { at = "15:36:44.943", vit = { hp = 11858, bal = 1, eq = 0 } },
    { at = "15:36:44.943", prompt = true },
    -- ours 15:36:46.210: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/tumble nw + queue addclearfull freestand stand;purge;secrete camus;bite 364554;queue addclear free
    -- ours 15:36:46.211: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "15:36:46.223", target = { id = 364554, hp = 89, name = "an expulsor angel" } },
    { at = "15:36:46.223", vit = { hp = 13108, bal = 1, eq = 0 } },
    { at = "15:36:46.272", prompt = true },
    { at = "15:36:46.363", prompt = true },
    { at = "15:36:46.375", vit = { hp = 12165, bal = 1, eq = 0 } },
    { at = "15:36:46.375", hit = { 943, "physical cutting" } },
    { at = "15:36:46.376", prompt = true },
    { at = "15:36:46.763", target = { id = 364554, hp = 88, name = "an expulsor angel" } },
    { at = "15:36:46.763", vit = { hp = 12427, bal = 1, eq = 0 } },
    { at = "15:36:46.763", prompt = true },
    { at = "15:36:47.436", hit = { 53, "raw" } },
    { at = "15:36:47.785", target = { id = 364554, hp = 87, name = "an expulsor angel" } },
    { at = "15:36:47.785", vit = { hp = 12636, bal = 1, eq = 0 } },
    { at = "15:36:47.786", prompt = true },
    { at = "15:36:47.860", vit = { hp = 11791, bal = 1, eq = 0 } },
    { at = "15:36:47.861", hit = { 845, "physical cutting" } },
    { at = "15:36:47.862", prompt = true },
    { at = "15:36:48.775", target = { id = 364554, hp = 86, name = "an expulsor angel" } },
    { at = "15:36:48.775", vit = { hp = 12053, bal = 1, eq = 0 } },
    { at = "15:36:48.776", prompt = true },
    { at = "15:36:49.324", vit = { hp = 11278, bal = 1, eq = 0 } },
    { at = "15:36:49.325", hit = { 775, "physical cutting" } },
    { at = "15:36:49.325", prompt = true },
    { at = "15:36:49.495", target = { id = 364554, hp = 66, name = "an expulsor angel" } },
    { at = "15:36:49.495", vit = { hp = 11540, bal = 1, eq = 0 } },
    { at = "15:36:49.495", prompt = true },
    { at = "15:36:49.805", target = { id = 364554, hp = 65, name = "an expulsor angel" } },
    { at = "15:36:49.805", vit = { hp = 11802, bal = 1, eq = 0 } },
    { at = "15:36:49.805", prompt = true },
    { at = "15:36:50.755", target = { id = 364554, hp = 62, name = "an expulsor angel" } },
    { at = "15:36:50.755", vit = { hp = 12064, bal = 1, eq = 0 } },
    { at = "15:36:50.756", prompt = true },
    { at = "15:36:50.831", vit = { hp = 10984, bal = 1, eq = 0 } },
    { at = "15:36:50.832", hit = { 1080, "physical blunt" } },
    { at = "15:36:50.833", prompt = true },
    { at = "15:36:51.860", line = "You begin to tumble agilely to the northwest." },
    { at = "15:36:51.860", prompt = true },
    { at = "15:36:51.951", room = 69942, indoors = true, dir = "northwest", exits = { "northeast", "east", "southeast" } },
    { at = "15:36:51.952", prompt = true },
    { at = "15:36:52.461", den = {  } },
    -- ours 15:36:52.461: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "15:36:52.514", room = 69942, indoors = true, exits = { "northeast", "east", "southeast" } }, -- a look: no move line since the last room
    { at = "15:36:52.514", prompt = true },
    { at = "15:36:52.859", hit = { 19, "raw" } },
    { at = "15:36:57.086", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "15:36:57.087", den = { ["364554"] = "an expulsor angel" } },
    { at = "15:36:57.087", prompt = true },
    { at = "15:36:57.218", prompt = true },
    -- ours 15:36:57.247: swarm fight followers: 1 follower(s) -- basher on them.
    { at = "15:36:57.308", vit = { hp = 11487, bal = 0, eq = 1 } },
    { at = "15:36:57.309", hit = { 1621, "physical cutting" } },
    { at = "15:36:57.309", prompt = true },
    { at = "15:36:57.423", prompt = true },
    { at = "15:36:57.563", prompt = true },
    { at = "15:36:58.475", vit = { hp = 10518, bal = 0, eq = 1 } },
    { at = "15:36:58.476", hit = { 969, "physical blunt" } },
    { at = "15:36:58.477", prompt = true },
    { at = "15:36:58.623", prompt = true },
    { at = "15:36:59.805", vit = { hp = 10780, bal = 0, eq = 1 } },
    { at = "15:36:59.805", prompt = true },
    { at = "15:36:59.980", vit = { hp = 9837, bal = 0, eq = 1 } },
    { at = "15:36:59.981", hit = { 943, "physical cutting" } },
    { at = "15:36:59.981", prompt = true },
    { at = "15:37:00.117", prompt = true },
    { at = "15:37:00.128", vit = { hp = 11849, bal = 0, eq = 1 } },
    { at = "15:37:00.128", prompt = true },
    { at = "15:37:00.807", vit = { hp = 12111, bal = 0, eq = 1 } },
    { at = "15:37:00.814", prompt = true },
    { at = "15:37:00.970", prompt = true },
    { at = "15:37:01.497", vit = { hp = 9904, bal = 0, eq = 1 } },
    { at = "15:37:01.498", hit = { 2207, "physical blunt" } },
    { at = "15:37:01.498", prompt = true },
    { at = "15:37:01.808", vit = { hp = 10166, bal = 0, eq = 1 } },
    { at = "15:37:01.808", prompt = true },
    { at = "15:37:02.465", prompt = true },
    { at = "15:37:02.606", prompt = true },
    { at = "15:37:02.634", prompt = true },
    { at = "15:37:02.691", prompt = true },
    { at = "15:37:02.855", prompt = true },
    { at = "15:37:03.023", prompt = true },
    { at = "15:37:03.032", vit = { hp = 9382, bal = 1, eq = 1 } },
    { at = "15:37:03.033", hit = { 784, "physical cutting" } },
    { at = "15:37:03.033", prompt = true },
    { at = "15:37:03.859", vit = { hp = 9644, bal = 1, eq = 1 } },
    { at = "15:37:03.863", prompt = true },
    { at = "15:37:03.908", hit = { 44, "raw" } },
    { at = "15:37:04.009", vit = { hp = 9600, bal = 1, eq = 1 } },
    { at = "15:37:04.010", prompt = true },
    { at = "15:37:04.641", prompt = true },
    { at = "15:37:04.753", vit = { hp = 11781, bal = 1, eq = 1 } },
    { at = "15:37:04.753", prompt = true },
    { at = "15:37:04.758", vit = { hp = 10684, bal = 1, eq = 1 } },
    { at = "15:37:04.758", hit = { 1097, "physical blunt" } },
    { at = "15:37:04.759", prompt = true },
    { at = "15:37:04.877", vit = { hp = 11601, bal = 1, eq = 1 } },
    { at = "15:37:04.877", prompt = true },
    { at = "15:37:05.015", prompt = true },
    { at = "15:37:06.153", vit = { hp = 12049, bal = 1, eq = 1 } },
    { at = "15:37:06.154", hit = { 1059, "physical blunt" } },
    { at = "15:37:06.155", prompt = true },
    { at = "15:37:06.292", prompt = true },
    { at = "15:37:06.953", vit = { hp = 12311, bal = 1, eq = 1 } },
    { at = "15:37:06.953", prompt = true },
    { at = "15:37:07.049", prompt = true },
    { at = "15:37:07.689", vit = { hp = 10712, bal = 1, eq = 1 } },
    { at = "15:37:07.689", hit = { 1861, "physical cutting" } },
    { at = "15:37:07.690", prompt = true },
    { at = "15:37:07.834", prompt = true },
    { at = "15:37:07.923", prompt = true },
    { at = "15:37:08.955", prompt = true },
    { at = "15:37:09.099", prompt = true },
    { at = "15:37:09.182", vit = { hp = 9724, bal = 1, eq = 1 } },
    { at = "15:37:09.183", hit = { 988, "physical cutting" } },
    { at = "15:37:09.183", prompt = true },
    { at = "15:37:09.407", vit = { hp = 11587, bal = 1, eq = 1 } },
    { at = "15:37:09.407", prompt = true },
    { at = "15:37:09.411", hit = { 55, "raw" } },
    { at = "15:37:09.558", vit = { hp = 11532, bal = 1, eq = 1 } },
    { at = "15:37:09.558", prompt = true },
    { at = "15:37:10.306", den = {  } },
    -- 15:37:10.317 slain: an expulsor angel (remove its id from the next `den`)
    { at = "15:37:10.485", vit = { hp = 11794, bal = 0, eq = 1 } },
    { at = "15:37:10.485", prompt = true },
    { at = "15:37:10.497", prompt = true },
    { at = "15:37:10.624", prompt = true },
    { at = "15:37:10.889", prompt = true },
    -- ours 15:37:11.951: swarm back in: HIT AND RUN -- one health sip (89%), one round of all in there leaves us above the escape line: back in to hit again.
    -- ours 15:37:11.952: swarm tumble: trickle over (peak followers: 1) -- re-entering -> se.
    { at = "15:37:12.135", prompt = true },
    { at = "15:37:12.726", prompt = true },
    { at = "15:37:12.863", line = "You begin to tumble agilely to the southeast." },
    { at = "15:37:12.863", prompt = true },
    { at = "15:37:12.947", room = 70035, dir = "southeast", exits = { "southwest", "northwest" } },
    { at = "15:37:12.948", prompt = true },
    { at = "15:37:16.163", vit = { hp = 12449, bal = 0, eq = 1 } },
    { at = "15:37:16.164", prompt = true },
    { at = "15:37:16.423", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "15:37:16.424", prompt = true },
    { at = "15:37:16.458", prompt = true },
    { at = "15:37:20.736", prompt = true },
    { at = "15:37:20.836", walk = "sw" }, -- the explorer: "room clear -> moving sw"
    { at = "15:37:20.879", prompt = true },
    { at = "15:37:21.133", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:37:21.134", prompt = true },
    { at = "15:37:21.182", prompt = true },
    { at = "15:37:21.265", line = "You slip and fall on the ice as you try to leave." },
    { at = "15:37:21.265", prompt = true },
    { at = "15:37:21.335", prompt = true },
    { at = "15:37:21.421", prompt = true },
    { at = "15:37:22.074", room = 69788, indoors = true, dir = "southwest", exits = { "north", "northeast" } },
    { at = "15:37:22.076", target = { id = 343650, name = "an inquisitor angel" } },
    { at = "15:37:22.076", prompt = true },
    { at = "15:37:22.077", den = { ["343650"] = "an inquisitor angel", ["?2"] = "a denizen the log does not name", ["?3"] = "a denizen the log does not name", ["?4"] = "a denizen the log does not name" } }, -- den=4 in the D row
    { at = "15:37:22.135", vit = { hp = 7170, bal = 1, eq = 1 } },
    -- ours 15:37:22.135: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 15:37:22.135: swarm panic: DYING FAST (54% hp) -- Roll Hide tumble ne sheds all pursuers; healing to 95% before going back in.
    { at = "15:37:22.136", hit = { 1718, "magical" } },
    { at = "15:37:22.138", hit = { 749, "physical cutting" } },
    { at = "15:37:22.139", hit = { 2095, "magical" } },
    { at = "15:37:22.140", hit = { 1376, "psychic" } },
    { at = "15:37:22.141", prompt = true },
    { at = "15:37:22.167", vit = { hp = 10119, bal = 1, eq = 1 } },
    { at = "15:37:22.167", prompt = true },
    { at = "15:37:22.194", target = { id = 343650, hp = 100, name = "an inquisitor angel" } },
    { at = "15:37:22.195", prompt = true },
    { at = "15:37:22.201", prompt = true },
    { at = "15:37:22.207", prompt = true },
    { at = "15:37:22.291", target = { id = 343650, hp = 53, name = "an inquisitor angel" } },
    { at = "15:37:22.291", vit = { hp = 10381, bal = 1, eq = 1 } },
    { at = "15:37:22.297", prompt = true },
    { at = "15:37:22.309", prompt = true },
    { at = "15:37:22.330", prompt = true },
    { at = "15:37:23.039", target = { id = 343650, hp = 48, name = "an inquisitor angel" } },
    { at = "15:37:23.046", prompt = true },
    { at = "15:37:23.386", vit = { hp = 5952, bal = 1, eq = 0 } },
    { at = "15:37:23.387", hit = { 784, "physical cutting" } },
    { at = "15:37:23.388", hit = { 919, "physical cutting" } },
    { at = "15:37:23.389", hit = { 842, "physical cutting" } },
    { at = "15:37:23.390", hit = { 1884, "fire" } },
    { at = "15:37:23.391", prompt = true },
    { at = "15:37:23.438", prompt = true },
    { at = "15:37:23.518", prompt = true },
    { at = "15:37:23.765", prompt = true },
    { at = "15:37:24.045", target = { id = 343650, hp = 44, name = "an inquisitor angel" } },
    { at = "15:37:24.050", prompt = true },
    { at = "15:37:24.538", prompt = true },
    { at = "15:37:24.861", vit = { hp = 1601, bal = 1, eq = 0 } },
    { at = "15:37:24.862", hit = { 796, "physical cutting" } },
    { at = "15:37:24.863", hit = { 741, "physical cutting" } },
    { at = "15:37:24.864", hit = { 1991, "magical" } },
    { at = "15:37:24.865", hit = { 823, "physical cutting" } },
    { at = "15:37:24.865", prompt = true },
    { at = "15:37:24.979", prompt = true },
    { at = "15:37:25.086", target = { id = 343650, hp = 35, name = "an inquisitor angel" } },
    { at = "15:37:25.086", vit = { hp = 2518, bal = 1, eq = 0 } },
    { at = "15:37:25.086", prompt = true },
    { at = "15:37:25.397", line = "You begin to tumble agilely to the northeast." },
    { at = "15:37:25.398", prompt = true },
    { at = "15:37:25.478", room = 70035, dir = "northeast", exits = { "southwest", "northwest" } },
    { at = "15:37:25.479", prompt = true },
    { at = "15:37:25.990", den = {  } },
    { at = "15:37:26.040", vit = { hp = 2780, bal = 0, eq = 1 } },
    { at = "15:37:26.046", prompt = true },
    { at = "15:37:26.738", vit = { hp = 6774, bal = 0, eq = 1 } },
    { at = "15:37:26.738", prompt = true },
    { at = "15:37:28.081", prompt = true },
    { at = "15:37:28.184", vit = { hp = 7691, bal = 0, eq = 1 } },
    { at = "15:37:28.184", prompt = true },
    { at = "15:37:31.389", vit = { hp = 9787, bal = 0, eq = 1 } },
    { at = "15:37:31.389", prompt = true },
    { at = "15:37:32.040", room = 70035, exits = { "southwest", "northwest" } }, -- a look: no move line since the last room
    { at = "15:37:32.041", prompt = true },
    { at = "15:37:33.046", target = { id = 291280, name = "a muscular angelic razer" } },
    { at = "15:37:33.046", prompt = true },
    { at = "15:37:33.047", den = { ["291280"] = "a muscular angelic razer" } },
    { at = "15:37:33.202", target = { id = 291280, hp = 98, name = "a muscular angelic razer" } },
    { at = "15:37:33.202", prompt = true },
    -- ours 15:37:33.221: swarm fight here: company arrived mid-recovery (74%) -- no second retreat; killing it here.
    -- ours 15:37:33.856: basher hold: the danger level says wait: the swarm disengages (no reason given) | sent cq all + setalias lvmove stand/fly + queue addclear free lvmove
    -- ours 15:37:33.857: swarm escape mode: ESCAPE MODE -- attacks held until we are out (DISENGAGE (dying fast 5.7s ago) -- breaking off).
    -- ours 15:37:33.857: swarm hover: LOW HP (74%) -- flying to recover (land at 95%).
    -- ours 15:37:33.857: swarm disengage: DISENGAGE (dying fast 5.7s ago) -- breaking off rather than trading.
    { at = "15:37:34.005", prompt = true },
    { at = "15:37:34.015", room = 70035, exits = { "southwest", "northwest" } }, -- a look: no move line since the last room
    { at = "15:37:34.015", line = "The ring of shining metal carries you up into the skies." },
    { at = "15:37:34.015", prompt = true },
    { at = "15:37:34.097", prompt = true },
    { at = "15:37:34.579", den = {  } },
    -- The balance of the FLY (2.0 s at 34.015) is back here: our bar "BALANCE: 1.927" prints at 35.846 in the text. The tool had put the bal = 0 of an
    -- older decision row (corrected 2026-12-24).
    { at = "15:37:35.846", vit = { hp = 12866, bal = 1, eq = 1 } },
    { at = "15:37:35.846", prompt = true },
    { at = "15:37:35.947", prompt = true },
    -- ours 15:37:36.525: swarm diagnose: healed by our own tracking (98%): one DIAGNOSE confirms before we land
    { at = "15:37:36.844", prompt = true },
    -- ours 15:37:38.526: swarm land and resume: fully recovered (100%, aff-free) -- landing and resuming.
    -- The live tick that landed us ("land and resume", D row 12870). Its timer phase is not in the log (harness `tick`).
    { at = "15:37:38.526", tick = true, why = "the live recovery tick: land and resume (D row 12870)" },
    { at = "15:37:38.577", room = 70035, exits = { "southwest", "northwest" } }, -- a look: no move line since the last room
    { at = "15:37:38.577", vit = { hp = 13108, bal = 1, eq = 1 } },
    { at = "15:37:38.577", den = { ["291280"] = "a muscular angelic razer" } },
    { at = "15:37:38.578", prompt = true },
    { at = "15:37:38.688", vit = { hp = 12363, bal = 1, eq = 1 } },
    { at = "15:37:38.689", hit = { 745, "physical cutting" } },
    { at = "15:37:38.690", prompt = true },
    { at = "15:37:38.769", prompt = true },
    { at = "15:37:40.218", vit = { hp = 11516, bal = 1, eq = 1 } },
    { at = "15:37:40.219", hit = { 847, "physical cutting" } },
    { at = "15:37:40.219", prompt = true },
    { at = "15:37:40.407", prompt = true },
    { at = "15:37:41.810", vit = { hp = 9931, bal = 1, eq = 1 } },
    { at = "15:37:41.811", hit = { 1585, "psychic" } },
    { at = "15:37:41.812", prompt = true },
    { at = "15:37:41.917", vit = { hp = 11963, bal = 1, eq = 1 } },
    { at = "15:37:41.919", prompt = true },
    { at = "15:37:42.507", hit = { 48, "raw" } },
    { at = "15:37:43.287", vit = { hp = 11915, bal = 1, eq = 1 } },
    { at = "15:37:43.288", prompt = true },
    { at = "15:37:44.220", prompt = true },
    { at = "15:37:44.883", vit = { hp = 10388, bal = 1, eq = 1 } },
    { at = "15:37:44.884", hit = { 1527, "psychic" } },
    { at = "15:37:44.884", prompt = true },
    -- ours 15:37:45.065: swarm hit and run: HIT AND RUN -- this room took 30% of our health in 6 s (wade 40, 79%): hit once and step out, one heal next door, back in (2/3); followers: 
    { at = "15:37:45.066", prompt = true },
    { at = "15:37:45.231", vit = { hp = 11043, bal = 1, eq = 1 } },
    { at = "15:37:45.231", prompt = true },
    -- ours 15:37:46.277: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/tumble sw + queue addclearfull freestand stand;purge;secrete camus;bite 291280;queue addclear free
    { at = "15:37:46.329", prompt = true },
    { at = "15:37:46.418", prompt = true },
    -- ours 15:37:46.428: swarm stall: stalled return 1/2 -- room 70035: a muscular angelic razer (291280) is at 59% (35% when the count started); no progress since we came back.
    { at = "15:37:46.501", target = { id = 291280, hp = 59, name = "a muscular angelic razer" } },
    { at = "15:37:46.501", vit = { hp = 11567, bal = 0, eq = 1 } },
    { at = "15:37:46.502", prompt = true },
    { at = "15:37:47.197", target = { id = 291280, hp = 56, name = "a muscular angelic razer" } },
    { at = "15:37:47.201", prompt = true },
    { at = "15:37:47.471", vit = { hp = 13063, bal = 0, eq = 1 } },
    { at = "15:37:47.472", prompt = true },
    { at = "15:37:48.118", vit = { hp = 12106, bal = 0, eq = 1 } },
    { at = "15:37:48.119", hit = { 957, "physical cutting" } },
    { at = "15:37:48.119", prompt = true },
    { at = "15:37:48.229", target = { id = 291280, hp = 13, name = "a muscular angelic razer" } },
    { at = "15:37:48.229", vit = { hp = 12630, bal = 0, eq = 1 } },
    { at = "15:37:48.234", prompt = true },
    { at = "15:37:48.962", line = "You begin to tumble agilely to the southwest." },
    { at = "15:37:48.962", prompt = true },
    { at = "15:37:48.969", room = 69788, indoors = true, dir = "southwest", exits = { "north", "northeast" } },
    { at = "15:37:48.970", target = { id = 343650, name = "an inquisitor angel" } },
    { at = "15:37:48.970", prompt = true },
    { at = "15:37:48.971", den = { ["343650"] = "an inquisitor angel", ["?2"] = "a denizen the log does not name", ["?3"] = "a denizen the log does not name" } }, -- den=3 in the D row
    { at = "15:37:49.169", target = { id = 343650, hp = 27, name = "an inquisitor angel" } },
    { at = "15:37:49.169", vit = { hp = 10830, bal = 0, eq = 1 } },
    { at = "15:37:49.169", hit = { 936, "physical cutting" } },
    { at = "15:37:49.171", hit = { 864, "physical cutting" } },
    { at = "15:37:49.171", prompt = true },
    { at = "15:37:49.285", vit = { hp = 11092, bal = 0, eq = 1 } },
    { at = "15:37:49.290", prompt = true },
    { at = "15:37:49.363", prompt = true },
    -- ours 15:37:49.477: swarm funnel: in the funnel room -- fighting what follows (window 2s); then one heal and back in (hit and run).
    { at = "15:37:49.553", room = 69788, indoors = true, exits = { "north", "northeast" } }, -- a look: no move line since the last room
    { at = "15:37:49.553", prompt = true },
    { at = "15:37:49.734", target = { id = 343650, hp = 18, name = "an inquisitor angel" } },
    { at = "15:37:49.735", prompt = true },
    { at = "15:37:49.739", prompt = true },
    { at = "15:37:49.803", prompt = true },
    -- ours 15:37:50.311: swarm hold this room: the swarm followed (3) -- holding this room.
    -- ours 15:37:50.632: swarm fight here: the swarm followed the retreat (3 denizens here) -- another retreat will not shake them; fighting here.
    -- ours 15:37:50.632: swarm note: room 69788: an inquisitor angel (343650) 48% -> 18% since the count started -- progress; the escape bound counts again from 0
  },
  properties = {
    -- ANCHOR (passes on every branch): the replay lands where the live code landed -- the hover recovery in 70035 ends
    -- healed at 15:37:38.526. Since v4.7.851 it ends sooner (the prompt wakes the tick), so the window opens at 37.800.
    { name = "anchor: the hover recovery lands healed in 70035 at 15:37:38.526", anchor = true, at = "15:37:38.560",
      check = function(rec, ctx)
        local H = ctx.H
        local rows = H.rows(rec, "15:37:37.800", "15:37:38.560", "swarm", "fully recovered")
        if #rows == 0 then return false, "no landing", H.describe(H.rows(rec, "15:37:36.000", "15:37:38.560", "swarm"), "why") end
        return ctx.MAP.current == 70035 and ctx.S.state == "idle", "room " .. tostring(ctx.MAP.current) .. ", state "
          .. tostring(ctx.S.state) .. ": " .. rows[1].why
      end },
    -- ANCHOR: the hover held escape mode until the landing (armed by the DISENGAGE at 33.857 live, 33.202 here). Without it,
    -- "escape mode is off after the landing" would pass on a replay that never armed it (review of 2064de23).
    { name = "anchor: escape mode is on in the recovery hover just before the landing", anchor = true, at = "15:37:37.800",
      check = function(rec, ctx)
        local on = ataxiaTemp and ataxiaTemp.escapeMode
        local ok = on == true and ctx.S.state == "recovering" and ctx.MAP.current == 70035
        return ok, "escape mode " .. tostring(on) .. ", state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- THE CODE: "the end of the recovery (S._clearHold, state idle, 'land and resume') never calls S.escapeOff()".
    -- THE CHANGE: "Test: arm the hover, run 'land and resume' at 100% with one denizen in the room.
    -- ataxiaTemp.escapeMode must be nil".
    { name = "after the healed landing, escape mode is off", at = "15:37:38.560",
      check = function(rec, ctx)
        local on = ataxiaTemp and ataxiaTemp.escapeMode
        return not on, on and "escape mode is still on (armed in room " .. tostring(ataxiaTemp.escapeRoom) .. ")" or "off"
      end },
    -- WHERE IT WAS LOST: "At 15:37:38.576: 100% health, one razer, balance and equilibrium both ready, and no attack for
    -- 7.7 s. The cause was the escape mode of a hover that was already over." THE CHANGE: "...and the next basher round
    -- must attack."
    { name = "the basher attacks the razer (291280) within 3 s of the landing", at = "15:37:41.600",
      check = function(rec, ctx)
        local H = ctx.H
        for _, x in ipairs(H.between(rec, "15:37:38.526", "15:37:41.600")) do
          if x.cmd:find("queue addclearfull", 1, true) and x.cmd:find("291280", 1, true) then
            return true, H.stamp(x.t) .. " " .. x.cmd
          end
        end
        -- The REASON is the FIRST round after the landing: what held it. The others are context.
        local rounds = H.rows(rec, "15:37:38.526", "15:37:41.600", "basher")
        return false, "no attack; the first round after the landing: "
          .. (rounds[1] and (H.stamp(rounds[1].t) .. " " .. rounds[1].act .. ": " .. rounds[1].why) or "none ran"),
          "the rounds: " .. H.describe(rounds, "why")
      end },
  },
}
