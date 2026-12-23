-- Death replay 2026-12-10_132307 (ripple 38: Airborne, Blazing, Venomous; Serpent, v4.7.651): the hit and run went back in
-- from 62945 by one alias, "setalias lvmove stand/leap ne/<the hit>/stand/leap sw", and the map took its LAST word as our
-- move. 65505 was recorded as reached by "southwest", so the way back was "ne", a door that 65505 does not have (the game:
-- southwest, west, northwest). From 13:22:59.215 the low-health escape sent "ne" seven times and never left.
-- Made with tools/death_replay.py (the window from 13:22:53), then edited: the second denizen's id, the boons, the
-- hit and run's record (a pin), the properties; the arrival of 13:22:56.974 carries no direction, so the map has only our own sends to tell the way.
-- Analysis: .wades/deaths/2026-12-10_132307.md (outside git). How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-10_132307",
  death = "13:23:06.985", -- slain by an errant magma elemental, Serpent, v4.7.651
  start = "13:22:53.000",
  stop = "13:23:06.985",
  init = {
    class = "Serpent", ripple = 38, maxhp = 17375, room = 62945,
    -- The boon the text shows in use: Maklak's Promise ("followers: Maklak's Promise sheds them").
    globals = { mnemMaklaksPromise = true },
    affixes = { "Airborne", "Blazing", "Venomous" }, -- 13:21:47.006
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 0, nil, { "down" } }, -- 13:21:47.095
    { 64895, nil, { "south" } }, -- 13:21:47.766
    { 0, nil, { "north", "west" } }, -- 13:21:59.236
    { 0, nil, { "east", "northwest" } }, -- 13:22:00.218
    { 58461, nil, { "southeast", "south", "west" } }, -- 13:22:01.167
    { 57688, nil, { "north", "northeast" } }, -- 13:22:13.532
    { 58461, "north", { "southeast", "south", "west" } }, -- 13:22:23.869
    { 57688, "south", { "north", "northeast" } }, -- 13:22:29.032
    { 58461, "north", { "southeast", "south", "west" } }, -- 13:22:29.947
    { 57688, "south", { "north", "northeast" } }, -- 13:22:35.273
    { 62945, "northeast", { "northeast", "southwest" } }, -- 13:22:39.356
    { 65505, "northeast", { "southwest", "west", "northwest" } }, -- 13:22:40.311
    { 62945, "southwest", { "northeast", "southwest" } }, -- 13:22:53.050
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   57688: north=58461, northeast=62945
  --   58461: south=57688
  --   62945: northeast=65505, southwest=57688
  --   65505: southwest=62945
  timeline = {
    { at = "13:22:53.616", room = 62945, exits = { "northeast", "southwest" } }, -- a look: no move line since the last room
    { at = "13:22:53.617", prompt = true },
    { at = "13:22:53.794", prompt = true },
    { at = "13:22:53.894", prompt = true },
    { at = "13:22:53.996", prompt = true },
    { at = "13:22:54.420", prompt = true },
    { at = "13:22:54.534", prompt = true },
    { at = "13:22:55.149", vit = { hp = 14241, bal = 0, eq = 1 } },
    { at = "13:22:55.149", prompt = true },
    { at = "13:22:55.244", hit = { 20, "raw" } },
    { at = "13:22:55.435", vit = { hp = 15089, bal = 0, eq = 1 } },
    { at = "13:22:55.436", prompt = true },
    -- ours 13:22:55.660: swarm back in: HIT AND RUN -- one health sip (86%), one blow in there is not lethal: back in to hit again.
    -- ours 13:22:55.661: swarm escape mode: ESCAPE MODE -- attacks held until we are out (hit and run: in, hit, out).
    -- ours 13:22:55.661: swarm in, hit, out: HIT AND RUN -- in, hit, out as one queue entry: leap ne, the hit, then leap sw when balance returns (2/3).
    -- The cycle's first half is not in this window (13:22:40 to 53: two broken legs, 12 s of refusals the log does not carry
    -- whole), so its record is pinned: the swarm room, the way back in, the bite of 13:22:41.485. The entry is the real
    -- S._hitRunGoIn: it builds the alias and sends it, and the map's own handler reads that send.
    { at = "13:22:55.661", why = "the hit and run's record: cycle 1 left 65505 by sw, its hit the bite", pin = function(ctx)
      local S, M = ctx.S, ctx.M
      M.explore.fromRoom, M.explore.fromDir = 65505, "southwest" -- the step out of 13:22:53.050
      S.state, S.mode, S.swarmRoom, S.funnelRoom = "funnel", "wall", 65505, 62945
      S.backShort, S.backLong, S.fwdShort = "sw", "southwest", "ne"
      S.wallRaised = { [65505] = "southwest" } -- "summon an icewall to the southwest"
      S._hitRun = { room = 65505, why = "one attack here took 5555", big = 5555, hit = "secrete camus;bite 384423",
                    hitTarget = 384423, seen = { [384423] = true, [384424] = true }, landedAt = getEpoch() - 2.6 }
      ataxiaTemp.mnemRateRooms = { [65505] = { at = getEpoch() - 3, pct = 60, ripple = 38 } }
      target = 384423
      S._dyingFastAt = nil
      S._hitRunGoIn()
    end },
    { at = "13:22:55.797", prompt = true },
    { at = "13:22:56.642", prompt = true },
    -- ours 13:22:56.965: swarm hit-and-run continues: progress since last pull (target 100%->72%) -- hit-and-run continues.
    -- ours 13:22:56.965: swarm hit and run: in: the queued hit, then the step out sw (held by the game until balance; watched and re-sent if it does not go)
    { at = "13:22:56.974", room = 65505, exits = { "southwest", "west", "northwest" } },
    { at = "13:22:56.974", den = { [384423] = "an errant magma elemental", [384424] = "an errant magma elemental" } }, -- 384424: the log does not give its id
    { at = "13:22:57.051", vit = { hp = 9689, bal = 1, eq = 0 } },
    { at = "13:22:57.052", hit = { 2665, "fire" } },
    { at = "13:22:57.055", hit = { 2735, "fire" } },
    { at = "13:22:57.057", prompt = true },
    { at = "13:22:57.141", vit = { hp = 11079, bal = 0, eq = 1 } },
    { at = "13:22:57.141", prompt = true },
    { at = "13:22:57.233", vit = { hp = 10015, bal = 0, eq = 1 } },
    { at = "13:22:57.234", hit = { 1064, "fire" } },
    { at = "13:22:57.235", prompt = true },
    { at = "13:22:58.282", target = { id = 384423, hp = 70, name = "an errant magma elemental" } },
    { at = "13:22:58.290", prompt = true },
    { at = "13:22:58.778", vit = { hp = 4109, bal = 0, eq = 1 } },
    { at = "13:22:58.780", hit = { 3002, "fire" } },
    { at = "13:22:58.783", hit = { 2904, "fire" } },
    { at = "13:22:58.784", prompt = true },
    -- ours 13:22:59.215: swarm escape mode: ESCAPE MODE -- attacks held until we are out (LOW HP (23%) -- retreating to recover).
    -- ours 13:22:59.215: swarm leap: LOW HP (23%) -- retreating to recover -> ne.
    { at = "13:22:59.216", prompt = true },
    { at = "13:22:59.303", target = { id = 384423, hp = 63, name = "an errant magma elemental" } },
    { at = "13:22:59.310", prompt = true },
    { at = "13:22:59.364", prompt = true },
    { at = "13:22:59.789", vit = { hp = 10195, bal = 0, eq = 1 } },
    { at = "13:22:59.789", prompt = true },
    { at = "13:23:00.275", prompt = true },
    { at = "13:23:00.363", prompt = true },
    { at = "13:23:00.363", aff = { crippledleftleg = true } }, -- "Both of your legs must be free ..."; the prompt shows ll1
    { at = "13:23:00.760", hit = { 20, "raw" } },
    { at = "13:23:00.849", vit = { hp = 6218, bal = 1, eq = 1 } },
    { at = "13:23:00.850", hit = { 2595, "fire" } },
    { at = "13:23:00.854", hit = { 1362, "physical blunt" } },
    { at = "13:23:00.856", prompt = true },
    { at = "13:23:01.383", prompt = true },
    -- ours 13:23:01.468: swarm resend move: escape move lost -- not started 1.0s after we could move; re-sending 1/2 ne.
    { at = "13:23:01.567", prompt = true },
    { at = "13:23:02.215", vit = { hp = 5154, bal = 1, eq = 1 } },
    { at = "13:23:02.216", hit = { 1064, "fire" } },
    { at = "13:23:02.216", prompt = true },
    -- ours 13:23:02.724: swarm resend move: escape move lost -- not started 1.0s after we could move; re-sending 2/2 ne.
    { at = "13:23:02.891", prompt = true },
    { at = "13:23:03.080", vit = { hp = 1739, bal = 1, eq = 1 } },
    { at = "13:23:03.082", hit = { 1168, "physical blunt" } },
    { at = "13:23:03.084", hit = { 1437, "fire" } },
    { at = "13:23:03.085", hit = { 810, "physical cutting" } },
    { at = "13:23:03.087", prompt = true },
    { at = "13:23:03.092", prompt = true },
    { at = "13:23:03.204", prompt = true },
    { at = "13:23:03.212", vit = { hp = 3129, bal = 1, eq = 1 } },
    { at = "13:23:03.213", prompt = true },
    -- ours 13:23:03.983: swarm hand back: escape move lost -- not started 1.0s after we could move, after 2 re-sends; the ladder may act.
    -- ours 13:23:04.174: swarm act again: LOW HP -- 18% -- the escape move is LOST (not started 1.0s after we could move, after 2 re-sends); acting again.
    -- ours 13:23:04.175: swarm escape mode: ESCAPE MODE -- attacks held until we are out (LOW HP (18%) -- retreating to recover).
    -- ours 13:23:04.175: swarm leap: LOW HP (18%) -- retreating to recover -> ne.
    { at = "13:23:04.320", prompt = true },
    { at = "13:23:04.409", vit = { hp = 6363, bal = 1, eq = 1 } },
    { at = "13:23:04.409", prompt = true },
    { at = "13:23:04.782", prompt = true },
    { at = "13:23:04.873", vit = { hp = 2797, bal = 1, eq = 1 } },
    { at = "13:23:04.874", hit = { 2398, "fire" } },
    { at = "13:23:04.876", hit = { 1168, "physical blunt" } },
    { at = "13:23:04.878", prompt = true },
    -- ours 13:23:05.427: swarm resend move: escape move lost -- not started 1.0s after we could move; re-sending 1/2 ne.
    { at = "13:23:05.629", vit = { hp = 3665, bal = 1, eq = 1 } },
    { at = "13:23:05.629", prompt = true },
    -- ours 13:23:06.683: swarm resend move: escape move lost -- not started 1.0s after we could move; re-sending 2/2 ne.
    { at = "13:23:06.816", prompt = true },
    { at = "13:23:06.982", hit = { 1332, "fire" } },
    { at = "13:23:06.982", den = {  } },
    { at = "13:23:06.984", hit = { 859, "physical cutting" } },
    { at = "13:23:06.985", hit = { 1474, "fire" } },
    { at = "13:23:06.985", explore = false },
  },
  properties = {
    { name = "anchor: in, hit, out went as one alias from 62945, and we arrived in 65505", anchor = true, at = "13:22:57.000",
      check = function(rec, ctx)
        local body
        for _, m in ipairs(ctx.H.moves(rec, "13:22:55.000", "13:22:57.000")) do
          if m.body:find("leap ne/", 1, true) and m.body:find("/stand/leap sw$") then body = m.body end
        end
        return body ~= nil and ctx.MAP.current == 65505, "the alias: " .. tostring(body) .. "; room " .. tostring(ctx.MAP.current)
      end },
    -- WHERE IT WAS LOST: "The arrival by leap ne was recorded as southwest."
    { name = "the map knows we came in by northeast: the way back is sw", at = "13:22:57.000",
      check = function(_, ctx)
        local a = ctx.MAP._lastArrival or {}
        local back = ctx.S._backDir()
        return a.to == 65505 and a.dir == "northeast" and back == "sw",
          "arrival " .. tostring(a.dir) .. " into " .. tostring(a.to) .. ", way back " .. tostring(back)
      end },
    -- The escape's door, and each re-send, to the death: a door that the game listed.
    { name = "the low-health escape of 13:22:59 takes a door that 65505 has, and no move asks for another",
      check = function(rec, ctx)
        local H, n = ctx.H, 0
        for _, m in ipairs(H.moves(rec, "13:22:57.500", "13:23:06.980")) do
          local d = m.body:match("(%a+)$")
          if m.body:find("point", 1, true) == nil or d then
            n = n + 1
            if d ~= "sw" and d ~= "w" and d ~= "nw" then return false, H.stamp(m.t) .. " sent: " .. m.body end
          end
        end
        local last = H.moves(rec, "13:23:00.400", "13:23:06.980")
        last = last[#last] and last[#last].body or "none"
        -- With ll1 the leap over our own wall (sw) is refused too: the last word must be a tumble through w or nw.
        if last ~= "stand/tumble w" and last ~= "stand/tumble nw" then return false, "with a leg out the last move is: " .. last end
        return n > 0, n .. " move(s), all through sw, w or nw; with a leg out: " .. last
      end },
  },
}
