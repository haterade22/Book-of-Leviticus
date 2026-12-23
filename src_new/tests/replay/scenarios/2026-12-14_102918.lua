-- Death replay 2026-12-14_102918 (ripple 32, Tundral, Khentimen's Enmity, Snakeblood; Serpent, v4.7.665): the hit and run
-- in 61455 walled the door south with Maklak's Promise and leapt it. The room was icy ("The ground is slick with ice."),
-- our code did not know it before the first slip, and 15 of 15 leaps over our own wall slipped ("Balance used: 0.9s"
-- each). Made with tools/death_replay.py (the window from 10:28:44), then edited: the denizens the log does not name, the
-- affixes, the properties; cut at 10:29:10 (with the fix the log is no evidence of the world after the tumble).
-- Analysis: .wades/deaths/2026-12-14_102918.md (outside git). How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-14_102918",
  death = "10:29:18.653", -- slain by an Unsidhe wretch, Serpent, v4.7.665
  start = "10:28:44.000",
  stop = "10:29:10.000",
  init = {
    class = "Serpent", ripple = 32, maxhp = 13108, room = 57686,
    -- The boons the text shows in use: Maklak's Promise ("followers: Maklak's Promise sheds them") and Convocation.
    globals = { mnemConvocation = true, mnemMaklaksPromise = true },
    affixes = { "Snakeblood", "Khentimen's Enmity", "Tundral" }, -- 10:24:28.097, before the first room
    indoors = true,
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 69528, nil, { "down" } }, -- 10:24:28.187
    { 0, nil, { "northwest" } }, -- 10:24:28.906
    { 68365, nil, { "east", "southeast" } }, -- 10:24:30.124
    { 0, "southeast", { "northwest" } }, -- 10:24:46.723
    { 68559, nil, { "northwest" } }, -- 10:24:47.278
    { 68365, nil, { "east", "southeast" } }, -- 10:25:17.666
    { 68664, nil, { "east", "west" } }, -- 10:25:24.711
    { 68365, "west", { "east", "southeast" } }, -- 10:25:32.022
    { 68664, "east", { "east", "west" } }, -- 10:25:38.722
    { 68365, "west", { "east", "southeast" } }, -- 10:25:50.525
    { 68664, "east", { "east", "west" } }, -- 10:25:59.603
    { 68365, "west", { "east", "southeast" } }, -- 10:26:10.621
    { 68664, "east", { "east", "west" } }, -- 10:26:19.685
    { 68365, "west", { "east", "southeast" } }, -- 10:26:30.815
    { 68664, nil, { "east", "west" } }, -- 10:26:33.560
    { 0, nil, { "south", "west" } }, -- 10:26:40.469
    { 69213, nil, { "north", "south" } }, -- 10:26:41.307
    { 69110, nil, { "north", "southwest" } }, -- 10:26:45.519
    { 0, "north", { "north", "south" } }, -- 10:26:56.763
    { 69213, nil, { "north", "south" } }, -- 10:26:57.318
    { 69110, nil, { "north", "southwest" } }, -- 10:27:09.952
    { 68509, nil, { "northeast", "northwest" } }, -- 10:27:15.550
    { 62385, nil, { "southeast", "northwest" } }, -- 10:27:27.017
    { 68509, "southeast", { "northeast", "northwest" } }, -- 10:27:41.123
    { 62385, nil, { "southeast", "northwest" } }, -- 10:28:03.926
    { 68509, "southeast", { "northeast", "northwest" } }, -- 10:28:08.554
    { 62385, "northwest", { "southeast", "northwest" } }, -- 10:28:19.995
    { 57686, nil, { "north", "southeast" } }, -- 10:28:27.352
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   62385: southeast=68509
  --   68365: east=68664
  --   68509: northwest=62385
  --   68664: west=68365
  timeline = {
    { at = "10:28:45.160", target = { id = 465552, hp = 2 } },
    { at = "10:28:45.160", vit = { hp = 13108 } },
    { at = "10:28:45.160", prompt = true },
    { at = "10:28:45.400", prompt = true },
    { at = "10:28:45.535", prompt = true },
    { at = "10:28:45.849", prompt = true },
    { at = "10:28:46.000", prompt = true },
    { at = "10:28:46.125", prompt = true },
    { at = "10:28:46.174", den = {  } },
    { at = "10:28:47.383", walk = "n" }, -- the explorer: "room clear -> moving n"
    { at = "10:28:47.444", prompt = true },
    { at = "10:28:47.726", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:28:47.727", prompt = true },
    { at = "10:28:47.780", prompt = true },
    { at = "10:28:47.867", prompt = true },
    { at = "10:28:48.062", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:28:48.062", prompt = true },
    { at = "10:28:48.109", prompt = true },
    { at = "10:28:48.201", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:28:48.201", prompt = true },
    { at = "10:28:48.249", prompt = true },
    { at = "10:28:48.342", room = 61455, indoors = true, exits = { "southeast", "south" } },
    { at = "10:28:48.342", prompt = true },
    { at = "10:28:48.343", den = { [465832] = "an Unsidhe wretch" } },
    { at = "10:28:48.487", target = { id = 465832, hp = 100 } },
    { at = "10:28:48.487", prompt = true },
    { at = "10:28:50.114", target = { id = 465832, hp = 93 } },
    { at = "10:28:50.115", prompt = true },
    { at = "10:28:50.260", prompt = true },
    { at = "10:28:50.351", vit = { hp = 11553, bal = 1, eq = 1 } },
    { at = "10:28:50.351", hit = { 1555, "poison" } },
    { at = "10:28:50.352", prompt = true },
    { at = "10:28:50.358", prompt = true },
    { at = "10:28:51.175", prompt = true },
    { at = "10:28:51.317", prompt = true },
    { at = "10:28:51.322", prompt = true },
    { at = "10:28:51.886", target = { id = 465832, hp = 90 } },
    { at = "10:28:51.886", prompt = true },
    { at = "10:28:52.020", prompt = true },
    { at = "10:28:52.326", vit = { hp = 9910, bal = 1, eq = 1 } },
    { at = "10:28:52.327", hit = { 1643, "poison" } },
    { at = "10:28:52.328", prompt = true },
    { at = "10:28:52.472", prompt = true },
    { at = "10:28:52.482", vit = { hp = 12900, bal = 0, eq = 1 } },
    { at = "10:28:52.482", prompt = true },
    { at = "10:28:53.104", target = { id = 465832, hp = 87 } },
    { at = "10:28:53.104", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "10:28:53.108", prompt = true },
    { at = "10:28:53.632", prompt = true },
    { at = "10:28:54.047", target = { id = 465832, hp = 82 } },
    { at = "10:28:54.048", prompt = true },
    { at = "10:28:54.356", vit = { hp = 10987, bal = 0, eq = 1 } },
    { at = "10:28:54.356", hit = { 2121, "asphyxiation" } },
    { at = "10:28:54.357", prompt = true },
    { at = "10:28:54.465", vit = { hp = 12537, bal = 0, eq = 1 } },
    -- ours 10:28:54.465: swarm hit and run: HIT AND RUN -- this room took 40% of our health in 6 s (wade 32, 95%): hit once, wall the door and leap it, one heal next door, back in (1/3
    { at = "10:28:54.466", prompt = true },
    -- ours 10:28:55.108: basher bite: a venom boon makes the venom the damage: purge, secrete camus, bite | sent setalias lvmove stand/point bracers417868 south/leap s + queue addclearfull freestand stand;purge;secrete camus;bite 465
    -- ours 10:28:55.109: swarm escape mode: ESCAPE MODE -- attacks held until we are out (pull).
    { at = "10:28:55.115", target = { id = 465832, hp = 79 } },
    { at = "10:28:55.120", prompt = true },
    { at = "10:28:55.167", prompt = true },
    { at = "10:28:55.267", prompt = true },
    { at = "10:28:55.925", prompt = true },
    { at = "10:28:56.306", vit = { hp = 10719, bal = 0, eq = 1 } },
    { at = "10:28:56.308", hit = { 1818, "psychic" } },
    { at = "10:28:56.308", prompt = true },
    { at = "10:28:56.452", prompt = true },
    { at = "10:28:57.252", target = { id = 465832, hp = 74 } },
    { at = "10:28:57.252", vit = { hp = 10981, bal = 0, eq = 1 } },
    { at = "10:28:57.253", prompt = true },
    { at = "10:28:57.444", den = { [465832] = "an Unsidhe wretch", [465833] = "an Unsidhe wretch" } }, -- 465833: the log does not give its id
    { at = "10:28:57.445", vit = { hp = 9028, bal = 0, eq = 1 } },
    { at = "10:28:57.445", hit = { 1953, "poison" } },
    { at = "10:28:57.446", prompt = true },
    { at = "10:28:57.603", vit = { hp = 13108, bal = 0, eq = 1 } },
    { at = "10:28:57.604", prompt = true },
    { at = "10:28:57.979", prompt = true },
    { at = "10:28:58.130", prompt = true },
    { at = "10:28:58.231", target = { id = 465832, hp = 35 } },
    { at = "10:28:58.231", prompt = true },
    { at = "10:28:58.384", vit = { hp = 11102, bal = 0, eq = 1 } },
    { at = "10:28:58.384", hit = { 2006, "psychic" } },
    { at = "10:28:58.384", prompt = true },
    { at = "10:28:59.156", target = { id = 465832, hp = 31 } },
    { at = "10:28:59.160", prompt = true },
    { at = "10:28:59.363", vit = { hp = 9406, bal = 0, eq = 1 } },
    { at = "10:28:59.364", hit = { 1696, "poison" } },
    { at = "10:28:59.365", prompt = true },
    { at = "10:28:59.524", prompt = true },
    { at = "10:28:59.609", prompt = true },
    { at = "10:29:00.183", target = { id = 465832, hp = 27 } },
    { at = "10:29:00.188", prompt = true },
    { at = "10:29:00.371", vit = { hp = 7034, bal = 1, eq = 0 } },
    { at = "10:29:00.373", hit = { 2372, "asphyxiation" } },
    { at = "10:29:00.374", prompt = true },
    { at = "10:29:01.173", target = { id = 465832, hp = 24 } },
    { at = "10:29:01.176", prompt = true },
    { at = "10:29:01.243", prompt = true },
    { at = "10:29:01.381", vit = { hp = 5355, bal = 1, eq = 0 } },
    { at = "10:29:01.383", hit = { 1679, "poison" } },
    { at = "10:29:01.384", prompt = true },
    { at = "10:29:01.477", prompt = true },
    { at = "10:29:01.891", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:01.891", prompt = true },
    { at = "10:29:02.229", target = { id = 465832, hp = 20 } },
    { at = "10:29:02.229", vit = { hp = 8345, bal = 0, eq = 1 } },
    { at = "10:29:02.235", prompt = true },
    { at = "10:29:02.357", prompt = true },
    { at = "10:29:02.773", prompt = true },
    { at = "10:29:02.847", prompt = true },
    { at = "10:29:02.939", prompt = true },
    { at = "10:29:03.388", vit = { hp = 6325, bal = 0, eq = 1 } },
    { at = "10:29:03.388", hit = { 2675, "physical cutting" } },
    { at = "10:29:03.389", prompt = true },
    { at = "10:29:03.468", prompt = true },
    { at = "10:29:03.562", prompt = true },
    { at = "10:29:03.655", vit = { hp = 7373, bal = 0, eq = 1 } },
    { at = "10:29:03.656", prompt = true },
    -- ours 10:29:03.878: swarm resend move: escape move lost -- refused: must regain equilibrium; re-sending 1/2 s.
    -- ours 10:29:03.922: swarm leap: DYING FAST (56%) -- retreating to recover -> s.
    { at = "10:29:03.968", prompt = true },
    { at = "10:29:03.974", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:03.974", prompt = true },
    -- ours 10:29:03.974: swarm leap: pull move lost -- retry 1 -> s.
    { at = "10:29:04.025", prompt = true },
    { at = "10:29:04.113", prompt = true },
    { at = "10:29:04.331", prompt = true },
    { at = "10:29:04.420", vit = { hp = 5747, bal = 0, eq = 1 } },
    { at = "10:29:04.422", hit = { 1626, "poison" } },
    { at = "10:29:04.424", prompt = true },
    { at = "10:29:04.430", prompt = true },
    { at = "10:29:04.796", vit = { hp = 7297, bal = 0, eq = 1 } },
    { at = "10:29:04.796", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:04.796", prompt = true },
    -- ours 10:29:04.796: swarm leap: pull move lost -- retry 2 -> s.
    { at = "10:29:04.933", prompt = true },
    { at = "10:29:05.376", vit = { hp = 5145, bal = 0, eq = 1 } },
    { at = "10:29:05.377", hit = { 2152, "psychic" } },
    { at = "10:29:05.377", prompt = true },
    { at = "10:29:05.637", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:05.637", prompt = true },
    -- ours 10:29:06.001: swarm hit and run: HIT AND RUN -- this room took 54% of our health in 6 s (wade 32, 39%): out first, no hit (DYING FAST), one heal next door, back in (2/3); fo
    { at = "10:29:06.002", prompt = true },
    -- ours 10:29:06.002: swarm escape plain: DYING FAST -- out first, no hit; escaping plain -> s.
    { at = "10:29:06.153", prompt = true },
    { at = "10:29:06.235", prompt = true },
    { at = "10:29:06.385", vit = { hp = 8351, bal = 0, eq = 1 } },
    { at = "10:29:06.385", hit = { 2037, "asphyxiation" } },
    { at = "10:29:06.386", prompt = true },
    { at = "10:29:06.535", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:06.536", prompt = true },
    -- ours 10:29:06.536: swarm leap: pull move lost -- retry 1 -> s.
    { at = "10:29:06.710", prompt = true },
    { at = "10:29:06.813", vit = { hp = 10626, bal = 0, eq = 1 } },
    { at = "10:29:06.813", prompt = true },
    { at = "10:29:07.433", vit = { hp = 8286, bal = 0, eq = 1 } },
    { at = "10:29:07.433", hit = { 2340, "psychic" } },
    { at = "10:29:07.435", prompt = true },
    { at = "10:29:07.524", line = "You slip and fall on the ice as you try to leave." },
    -- ours 10:29:07.525: swarm leap: pull move lost -- retry 2 -> s.
    { at = "10:29:07.526", prompt = true },
    { at = "10:29:07.673", prompt = true },
    { at = "10:29:07.786", prompt = true },
    { at = "10:29:07.875", prompt = true },
    { at = "10:29:08.333", line = "You slip and fall on the ice as you try to leave." },
    { at = "10:29:08.334", prompt = true },
    { at = "10:29:08.430", vit = { hp = 6238, bal = 0, eq = 1 } },
    { at = "10:29:08.431", hit = { 2048, "asphyxiation" } },
    { at = "10:29:08.431", prompt = true },
    { at = "10:29:09.336", prompt = true },
    { at = "10:29:09.445", vit = { hp = 4463, bal = 1, eq = 1 } },
    { at = "10:29:09.446", hit = { 1775, "psychic" } },
    { at = "10:29:09.446", prompt = true },
    { at = "10:29:09.524", prompt = true },
    { at = "10:29:09.601", prompt = true },
    { at = "10:29:09.703", vit = { hp = 5511, bal = 1, eq = 1 } },
    { at = "10:29:09.703", prompt = true },
  },
  properties = {
    { name = "anchor: the hit and run starts in 61455 on the room rate (10:28:54.465)", anchor = true, at = "10:28:55.120",
      check = function(rec, ctx)
        local rows = ctx.H.rows(rec, "10:28:53.500", "10:28:55.120", "swarm", "HIT AND RUN")
        local hr = ctx.S._hitRun
        return #rows > 0 and hr ~= nil and hr.room == 61455 and ctx.S.backShort == "s",
          #rows .. " hit and run row(s), cycle " .. tostring(hr and hr.room) .. ", way out " .. tostring(ctx.S.backShort)
      end },
    -- WHERE IT WAS LOST: "The step out could have been a tumble south with no wall." Judged on the move that rides the
    -- hit (live: "setalias lvmove stand/point bracers417868 south/leap s").
    { name = "no wall on the icy room's door, and the step out is a tumble (10:28:55)", at = "10:28:56.000",
      check = function(rec, ctx)
        local moves = ctx.H.moves(rec, "10:28:53.500", "10:28:56.000")
        if #moves == 0 then return false, "no move was queued" end
        for _, m in ipairs(moves) do
          if m.body:find("point", 1, true) then return false, "a wall on an icy room's door: " .. m.body end
          if m.body:find("leap", 1, true) then return false, "a leap from the ice: " .. m.body end
        end
        local last = moves[#moves].body
        return last == "stand/tumble s", "the step out is: " .. last
      end },
  },
}
