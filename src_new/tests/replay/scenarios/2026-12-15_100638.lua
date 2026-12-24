-- Death replay 2026-12-15_100638 (ripple 36, Deluge, Tundral, Blazing; Runewarden Sword and Shield, v4.7.686): one lesser
-- water elemental's wave queued the DYING FAST tumble off balance; a sip had us at 95% before the balance came, and the
-- tumble ran all the same, 6.2 s of balance, into a room where the first elemental and a second one joined us 0.4 s
-- later. Made with tools/death_replay.py (the window from 10:06:11), then edited: the denizens are the Char.Items
-- rows of the raw wade record (its List came BEFORE the Room.Info of the room, as here), the properties.
-- How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-15_100638",
  death = "10:06:37.915", -- slain by a lesser water elemental, Runewarden, v4.7.686
  start = "10:06:11.000",
  stop = "10:06:37.915",
  init = {
    class = "Runewarden", ripple = 36, maxhp = 13183, room = 67405,
    -- The boon the text shows in use: Roll Hide (the panic tumbles). Acrobat shows only in the 0.1 s tumble.
    globals = { mnemRollHide = true },
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
    basher = { battlerage = { Runewarden = { raze = "fragment" } } }, -- a saved setting the log does not carry
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   68116: north=68131, southeast=68192
  --   68131: south=68116
  --   68192: northwest=68116
  timeline = {
    { at = "10:06:11.028", vit = { hp = 13183, bal = 1, eq = 0 } },
    { at = "10:06:11.028", explore = true },
    { at = "10:06:11.029", prompt = true },
    { at = "10:06:11.118", prompt = true },
    { at = "10:06:11.194", room = 67405, exits = { "down" } },
    { at = "10:06:11.196", prompt = true },
    { at = "10:06:11.202", prompt = true },
    { at = "10:06:11.207", prompt = true },
    { at = "10:06:11.717", walk = "d" }, -- the explorer: "room clear -> moving d"
    { at = "10:06:11.761", prompt = true },
    { at = "10:06:11.846", den = { ["337411"] = "a lesser water elemental" } }, -- Char.Items
    { at = "10:06:11.848", room = 68131, indoors = true, dir = "down", exits = { "south" } },
    { at = "10:06:11.848", target = { id = 337411, name = "a lesser water elemental" } },
    { at = "10:06:11.848", prompt = true },
    { at = "10:06:11.856", vit = { hp = 12291, bal = 1, eq = 1 } },
    { at = "10:06:11.857", hit = { 892, "physical blunt" } },
    { at = "10:06:11.858", prompt = true },
    { at = "10:06:12.041", target = { id = 337411, hp = 100, name = "a lesser water elemental" } },
    { at = "10:06:12.042", prompt = true },
    { at = "10:06:12.103", hit = { 555, "fire" } },
    { at = "10:06:12.130", target = { id = 337411, hp = 96, name = "a lesser water elemental" } },
    { at = "10:06:12.130", vit = { hp = 11736, bal = 1, eq = 1 } },
    { at = "10:06:12.130", prompt = true },
    { at = "10:06:13.021", prompt = true },
    { at = "10:06:13.512", target = { id = 337411, hp = 92, name = "a lesser water elemental" } },
    { at = "10:06:13.513", prompt = true },
    { at = "10:06:13.663", vit = { hp = 10774, bal = 0, eq = 1 } },
    { at = "10:06:13.664", hit = { 962, "physical blunt" } },
    { at = "10:06:13.664", prompt = true },
    { at = "10:06:13.715", prompt = true },
    { at = "10:06:13.793", prompt = true },
    { at = "10:06:14.043", prompt = true },
    { at = "10:06:14.390", hit = { 39, "raw" } },
    { at = "10:06:14.438", vit = { hp = 10735, bal = 0, eq = 1 } },
    { at = "10:06:14.440", prompt = true },
    { at = "10:06:15.119", target = { id = 337411, hp = 87, name = "a lesser water elemental" } },
    { at = "10:06:15.124", prompt = true },
    { at = "10:06:15.283", prompt = true },
    { at = "10:06:15.670", vit = { hp = 9834, bal = 0, eq = 1 } },
    { at = "10:06:15.671", hit = { 901, "physical blunt" } },
    { at = "10:06:15.672", prompt = true },
    { at = "10:06:15.941", vit = { hp = 12880, bal = 0, eq = 1 } },
    { at = "10:06:15.942", prompt = true },
    { at = "10:06:16.041", target = { id = 337411, hp = 86, name = "a lesser water elemental" } },
    { at = "10:06:16.041", prompt = true },
    { at = "10:06:17.044", target = { id = 337411, hp = 80, name = "a lesser water elemental" } },
    { at = "10:06:17.044", vit = { hp = 12325, bal = 0, eq = 1 } },
    { at = "10:06:17.044", hit = { 555, "fire" } },
    { at = "10:06:17.045", prompt = true },
    { at = "10:06:17.605", prompt = true },
    { at = "10:06:17.654", vit = { hp = 11452, bal = 0, eq = 1 } },
    { at = "10:06:17.655", hit = { 873, "physical blunt" } },
    { at = "10:06:17.656", prompt = true },
    { at = "10:06:17.793", prompt = true },
    { at = "10:06:17.887", prompt = true },
    { at = "10:06:18.073", target = { id = 337411, hp = 73, name = "a lesser water elemental" } },
    { at = "10:06:18.074", prompt = true },
    { at = "10:06:18.243", prompt = true },
    { at = "10:06:18.399", prompt = true },
    { at = "10:06:19.079", target = { id = 337411, hp = 72, name = "a lesser water elemental" } },
    { at = "10:06:19.079", prompt = true },
    { at = "10:06:19.319", vit = { hp = 12956, bal = 0, eq = 1 } },
    { at = "10:06:19.319", prompt = true },
    { at = "10:06:19.701", target = { id = 337411, hp = 65, name = "a lesser water elemental" } },
    { at = "10:06:19.701", vit = { hp = 11501, bal = 0, eq = 1 } },
    { at = "10:06:19.702", hit = { 1455, "asphyxiation" } },
    { at = "10:06:19.702", prompt = true },
    { at = "10:06:19.783", prompt = true },
    { at = "10:06:19.927", hit = { 16, "raw" } },
    { at = "10:06:20.044", vit = { hp = 11485, bal = 0, eq = 1 } },
    { at = "10:06:20.044", prompt = true },
    { at = "10:06:20.845", prompt = true },
    { at = "10:06:21.130", target = { id = 337411, hp = 59, name = "a lesser water elemental" } },
    { at = "10:06:21.130", vit = { hp = 12144, bal = 0, eq = 1 } },
    { at = "10:06:21.130", prompt = true },
    { at = "10:06:21.203", prompt = true },
    { at = "10:06:21.822", vit = { hp = 10746, bal = 0, eq = 1 } },
    { at = "10:06:21.822", hit = { 1398, "asphyxiation" } },
    { at = "10:06:21.823", prompt = true },
    { at = "10:06:22.094", vit = { hp = 12718, bal = 0, eq = 1 } },
    { at = "10:06:22.094", hit = { 555, "fire" } },
    { at = "10:06:22.095", prompt = true },
    { at = "10:06:23.406", target = { id = 337411, hp = 48, name = "a lesser water elemental" } },
    { at = "10:06:23.407", prompt = true },
    { at = "10:06:23.976", vit = { hp = 11812, bal = 0, eq = 1 } },
    { at = "10:06:23.977", hit = { 906, "physical blunt" } },
    { at = "10:06:23.978", prompt = true },
    { at = "10:06:24.108", target = { id = 337411, hp = 43, name = "a lesser water elemental" } },
    { at = "10:06:24.108", prompt = true },
    { at = "10:06:24.182", prompt = true },
    -- ours 10:06:24.695: swarm melt the wall: room done -- melting our wall so the sweep can walk that edge again.
    { at = "10:06:25.091", target = { id = 337411, hp = 42, name = "a lesser water elemental" } },
    { at = "10:06:25.091", prompt = true },
    { at = "10:06:25.402", hit = { 25, "raw" } },
    { at = "10:06:25.492", target = { id = 337411, hp = 39, name = "a lesser water elemental" } },
    { at = "10:06:25.492", vit = { hp = 11787, bal = 1, eq = 1 } },
    { at = "10:06:25.492", prompt = true },
    { at = "10:06:25.916", vit = { hp = 10102, bal = 1, eq = 1 } },
    { at = "10:06:25.917", hit = { 1685, "asphyxiation" } },
    { at = "10:06:25.918", prompt = true },
    { at = "10:06:25.967", prompt = true },
    { at = "10:06:26.152", target = { id = 337411, hp = 38, name = "a lesser water elemental" } },
    { at = "10:06:26.157", prompt = true },
    { at = "10:06:26.537", prompt = true },
    { at = "10:06:26.586", vit = { hp = 12921, bal = 0, eq = 1 } },
    { at = "10:06:26.586", prompt = true },
    { at = "10:06:27.038", target = { id = 337411, hp = 37, name = "a lesser water elemental" } },
    { at = "10:06:27.038", prompt = true },
    { at = "10:06:27.131", vit = { hp = 12366, bal = 0, eq = 1 } },
    { at = "10:06:27.131", hit = { 555, "fire" } },
    { at = "10:06:27.133", prompt = true },
    { at = "10:06:27.535", prompt = true },
    { at = "10:06:27.882", prompt = true },
    { at = "10:06:27.888", vit = { hp = 10936, bal = 0, eq = 1 } },
    { at = "10:06:27.888", hit = { 1430, "asphyxiation" } },
    { at = "10:06:27.889", prompt = true },
    { at = "10:06:27.939", prompt = true },
    { at = "10:06:29.115", target = { id = 337411, hp = 33, name = "a lesser water elemental" } },
    { at = "10:06:29.120", prompt = true },
    { at = "10:06:29.351", prompt = true },
    { at = "10:06:29.888", vit = { hp = 8520, bal = 0, eq = 1 } },
    { at = "10:06:29.889", hit = { 3920, "cold" } },
    { at = "10:06:29.889", prompt = true },
    -- ours 10:06:29.939: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 10:06:29.940: swarm panic: DYING FAST (72% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    { at = "10:06:29.941", vit = { hp = 9574, bal = 0, eq = 1 } },
    { at = "10:06:29.941", prompt = true },
    -- ours 10:06:30.085: swarm leave the wall: wall didn't melt after 4 tries -- leaving it (no icewall line since the first try: forgotten).
    { at = "10:06:30.117", target = { id = 337411, hp = 29, name = "a lesser water elemental" } },
    { at = "10:06:30.118", prompt = true },
    { at = "10:06:30.149", prompt = true },
    -- ours 10:06:30.731: swarm melt the wall: room done -- melting our wall so the sweep can walk that edge again.
    { at = "10:06:30.922", hit = { 16, "raw" } },
    { at = "10:06:31.134", vit = { hp = 10217, bal = 0, eq = 1 } },
    { at = "10:06:31.139", prompt = true },
    { at = "10:06:31.181", vit = { hp = 12611, bal = 0, eq = 1 } },
    { at = "10:06:31.181", prompt = true },
    { at = "10:06:31.465", line = "You begin to tumble agilely to the south." },
    { at = "10:06:31.466", prompt = true },
    { at = "10:06:31.537", den = {} }, -- Char.Items
    { at = "10:06:31.543", room = 68116, indoors = true, dir = "south", exits = { "north", "southeast" } },
    { at = "10:06:31.545", prompt = true },
    { at = "10:06:31.938", den = { ["335841"] = "a lesser water elemental", ["337411"] = "a lesser water elemental" } }, -- Char.Items
    { at = "10:06:31.939", prompt = true },
    { at = "10:06:31.943", vit = { hp = 10951, bal = 0, eq = 1 } },
    { at = "10:06:31.945", hit = { 1660, "asphyxiation" } },
    { at = "10:06:31.946", prompt = true },
    { at = "10:06:32.111", prompt = true },
    { at = "10:06:32.116", prompt = true },
    { at = "10:06:32.119", vit = { hp = 10396, bal = 0, eq = 1 } },
    { at = "10:06:32.119", hit = { 555, "fire" } },
    { at = "10:06:32.120", prompt = true },
    { at = "10:06:32.298", prompt = true },
    { at = "10:06:32.488", prompt = true },
    { at = "10:06:33.628", prompt = true },
    { at = "10:06:34.173", vit = { hp = 4882, bal = 0, eq = 1 } },
    { at = "10:06:34.174", hit = { 3755, "cold" } },
    { at = "10:06:34.175", hit = { 1759, "asphyxiation" } },
    { at = "10:06:34.175", prompt = true },
    { at = "10:06:34.181", prompt = true },
    -- ours 10:06:34.452: swarm fight here: company arrived mid-recovery (37%) -- no second retreat; killing it here.
    -- ours 10:06:34.629: basher hold: the danger level says wait: the swarm disengages (no reason given) | sent cq all + setalias lvmove stand/tumble se + queue addclear free lvmove
    -- ours 10:06:34.630: swarm retreat anyway: LETHAL HIT -- one attack here took 5514 (0s ago) and we have 4882; leaving although we already left one room.
    -- ours 10:06:34.630: swarm escape mode: ESCAPE MODE -- attacks held until we are out (DISENGAGE (incoming damage) -- breaking off).
    -- ours 10:06:34.630: swarm tumble: DISENGAGE (incoming damage) -- breaking off [NO VALIDATED ROUTE -- dying fast, taking the best exit: unexplored] -> se.
    -- ours 10:06:34.630: swarm disengage: DISENGAGE (incoming damage) -- breaking off rather than trading.
    { at = "10:06:34.632", prompt = true },
    { at = "10:06:34.777", prompt = true },
    { at = "10:06:35.076", prompt = true },
    { at = "10:06:35.589", vit = { hp = 7489, bal = 0, eq = 1 } },
    { at = "10:06:35.678", prompt = true },
    { at = "10:06:35.848", prompt = true },
    { at = "10:06:36.063", vit = { hp = 8543, bal = 0, eq = 1 } },
    { at = "10:06:36.063", prompt = true },
    -- ours 10:06:36.065: swarm leave the wall: wall didn't melt after 4 tries -- leaving it (no icewall line since the first try: forgotten).
    { at = "10:06:36.180", vit = { hp = 2492, bal = 0, eq = 1 } },
    { at = "10:06:36.181", hit = { 1694, "asphyxiation" } },
    { at = "10:06:36.182", hit = { 4357, "cold" } },
    { at = "10:06:36.182", prompt = true },
    { at = "10:06:36.275", prompt = true },
    { at = "10:06:36.414", hit = { 8, "raw" } },
    { at = "10:06:37.102", vit = { hp = 1929, bal = 0, eq = 1 } },
    { at = "10:06:37.103", hit = { 555, "fire" } },
    { at = "10:06:37.103", prompt = true },
    { at = "10:06:37.712", prompt = true },
    { at = "10:06:37.718", line = "You begin to tumble agilely to the southeast." },
    { at = "10:06:37.719", prompt = true },
    { at = "10:06:37.892", den = { ["335789"] = "a lesser water elemental" } }, -- Char.Items
    { at = "10:06:37.896", room = 68192, indoors = true, dir = "southeast", exits = { "northeast", "south", "northwest" } },
    { at = "10:06:37.897", target = { id = 335789, name = "a lesser water elemental" } },
    { at = "10:06:37.897", prompt = true },
    { at = "10:06:37.915", hit = { 1929, "cold" } },
    { at = "10:06:37.915", explore = false },
    -- ours 10:06:38.472: swarm note: the room is clear and we are fit (95%): the one retreat is ours again (the explorer is off)
  },
  properties = {
    -- ANCHOR (passes on every branch): the panic at the live time, the tumble into the next room queued off balance.
    { name = "anchor: DYING FAST queues the tumble south out of 68131, off balance", anchor = true, at = "10:06:29.950",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "10:06:29.850", "10:06:29.950")) do
          if m.body == "stand/tumble s" and ctx.S.state == "recovering" and ctx.MAP.current == 68131 then
            return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\""
          end
        end
        return false, "no tumble south queued: state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- The first moment another choice was open: healed, one denizen, and the tumble still waiting for the balance.
    { name = "healed before the tumble went: it is taken back and the fight goes on", at = "10:06:31.300",
      check = function(rec, ctx)
        local H, cleared = ctx.H, nil
        for _, x in ipairs(H.between(rec, "10:06:31.150", "10:06:31.300")) do
          if x.cmd == "clearqueue free" then cleared = x end
        end
        local T = ataxiaTemp
        local ok = cleared ~= nil and ctx.S.state == "idle" and T.swarmHold == nil and T.escapeMode == nil and ctx.S._retreat == nil
        return ok, ok and (H.stamp(cleared.t) .. " the tumble is taken back, attacks are free")
          or ("the stale tumble still waits at " .. tostring(ataxia.vitals.hpp) .. "%: state " .. tostring(ctx.S.state)),
          H.describe(H.rows(rec, "10:06:31.150", "10:06:31.300", "swarm"), "why")
      end },
    -- The race: the game began the tumble all the same (the log's own line), so we leave and heal where it lands.
    { name = "a clear that came too late: the recovery runs again when the tumble begins", at = "10:06:31.470",
      check = function(rec, ctx)
        local S = ctx.S
        local ok = S.state == "recovering" and S.recoverGround == true and ataxiaTemp.swarmHold == true and S._lastPanicAt ~= nil
        return ok, "state " .. tostring(S.state) .. ", ground " .. tostring(S.recoverGround) .. ", hold " .. tostring(ataxiaTemp.swarmHold)
      end },
  },
}
