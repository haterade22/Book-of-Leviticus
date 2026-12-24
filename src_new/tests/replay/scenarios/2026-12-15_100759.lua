-- Death replay 2026-12-15_100759 (the second life of the same ripple 36; Runewarden, v4.7.686): 60 s after the first
-- death the same thing again, with the explorer off. One lesser water elemental's wave queued the DYING FAST tumble
-- south; 0.24 s later a sip had us at 93%, and 1.3 s after that the tumble ran, into the room where the other elemental tended its wounds.
-- Made with tools/death_replay.py (the window from 10:07:34), then edited: the denizens are the Char.Items rows of the
-- raw wade record, the properties. How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-15_100759",
  death = "10:07:59.330", -- slain by a lesser water elemental, Runewarden, v4.7.686
  start = "10:07:34.200",
  stop = "10:07:59.330",
  init = {
    class = "Runewarden", ripple = 36, maxhp = 13089, room = 67405,
    -- The boon the text shows in use: Roll Hide (the panic tumbles). Acrobat shows only in the 0.1 s tumble.
    globals = { mnemRollHide = true },
    explore = false, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
    basher = { battlerage = { Runewarden = { raze = "fragment" } } }, -- a saved setting the log does not carry
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
    { 0, nil, { "down" } }, -- 10:06:11.196
    { 68131, nil, { "south" } }, -- 10:06:11.848
    { 68116, "south", { "north", "southeast" } }, -- 10:06:31.543
    { 68192, "southeast", { "northeast", "south", "northwest" } }, -- 10:06:37.897
    { 67405, nil, { "down" } }, -- 10:06:38.458
  },
  -- The walked edges this text proves (room -> direction -> room):
  --   68116: north=68131, southeast=68192
  --   68131: south=68116
  --   68192: northwest=68116
  timeline = {
    { at = "10:07:34.262", room = 68664, exits = { "down" } },
    { at = "10:07:34.262", vit = { hp = 13089, bal = 0, eq = 1 } },
    { at = "10:07:34.263", prompt = true },
    { at = "10:07:37.060", prompt = true },
    { at = "10:07:37.123", prompt = true },
    { at = "10:07:37.137", prompt = true },
    { at = "10:07:39.596", den = { ["335841"] = "a lesser water elemental" } }, -- Char.Items
    { at = "10:07:39.602", room = 68131, indoors = true, exits = { "south" } },
    { at = "10:07:39.602", target = { id = 335841, name = "a lesser water elemental" } },
    { at = "10:07:39.602", prompt = true },
    { at = "10:07:39.647", vit = { hp = 11494, bal = 1, eq = 1 } },
    { at = "10:07:39.648", hit = { 1595, "asphyxiation" } },
    { at = "10:07:39.650", prompt = true },
    { at = "10:07:39.750", target = { id = 335841, hp = 100, name = "a lesser water elemental" } },
    { at = "10:07:39.751", prompt = true },
    { at = "10:07:39.787", target = { id = 335841, hp = 98, name = "a lesser water elemental" } },
    { at = "10:07:39.787", prompt = true },
    { at = "10:07:40.421", prompt = true },
    { at = "10:07:41.162", prompt = true },
    -- ours 10:07:41.581: swarm escape mode: ESCAPE MODE -- attacks held until we are out (panic tumble).
    -- ours 10:07:41.581: basher hold: the danger level says wait: the panic tumble owns the moment (dying fast: the shed goes fi | sent cq all + setalias lvmove stand/tumble s + queue addclear free lvmove
    { at = "10:07:41.582", target = { id = 335841, hp = 96, name = "a lesser water elemental" } },
    { at = "10:07:41.582", vit = { hp = 8351, bal = 0, eq = 1 } },
    -- ours 10:07:41.582: swarm panic: DYING FAST (63% hp) -- Roll Hide tumble s sheds all pursuers; healing to 95% before going back in.
    -- ours 10:07:41.582: danger panic first: 63%: dying fast: the shed goes first -- no last stand and no attack
    { at = "10:07:41.583", hit = { 3797, "cold" } },
    { at = "10:07:41.583", prompt = true },
    { at = "10:07:41.733", prompt = true },
    { at = "10:07:41.826", vit = { hp = 12275, bal = 0, eq = 1 } },
    { at = "10:07:41.826", prompt = true },
    { at = "10:07:42.152", vit = { hp = 11724, bal = 0, eq = 1 } },
    { at = "10:07:42.152", hit = { 551, "fire" } },
    { at = "10:07:42.153", prompt = true },
    { at = "10:07:42.292", prompt = true },
    { at = "10:07:43.138", line = "You begin to tumble agilely to the south." },
    { at = "10:07:43.138", prompt = true },
    { at = "10:07:43.211", den = { ["337411"] = "a lesser water elemental" } }, -- Char.Items
    { at = "10:07:43.214", room = 68116, indoors = true, dir = "south", exits = { "north", "southeast" } },
    { at = "10:07:43.215", target = { id = 337411, name = "a lesser water elemental" } },
    { at = "10:07:43.215", prompt = true },
    { at = "10:07:43.267", target = { id = 337411, hp = 96, name = "a lesser water elemental" } },
    { at = "10:07:43.267", vit = { hp = 7492, bal = 0, eq = 1 } },
    { at = "10:07:43.268", hit = { 4232, "cold" } },
    { at = "10:07:43.268", prompt = true },
    { at = "10:07:43.290", prompt = true },
    { at = "10:07:43.364", target = { id = 337411, hp = 52, name = "a lesser water elemental" } },
    { at = "10:07:43.364", vit = { hp = 8539, bal = 0, eq = 1 } },
    { at = "10:07:43.364", prompt = true },
    -- ours 10:07:43.486: swarm diagnose: healed by our own tracking (96%): one DIAGNOSE confirms before we land
    { at = "10:07:43.761", prompt = true },
    { at = "10:07:44.975", prompt = true },
    { at = "10:07:45.108", vit = { hp = 4784, bal = 1, eq = 1 } },
    { at = "10:07:45.108", hit = { 3755, "cold" } },
    { at = "10:07:45.110", prompt = true },
    -- ours 10:07:45.488: swarm land and resume: fully recovered (100%, aff-free) -- landing and resuming.
    -- ours 10:07:45.582: swarm fight here: company arrived mid-recovery (36%) -- no second retreat; killing it here.
    { at = "10:07:45.712", prompt = true },
    { at = "10:07:46.086", target = { id = 438534, name = "a razor-winged demon" } },
    { at = "10:07:46.271", vit = { hp = 7611, bal = 1, eq = 0 } },
    { at = "10:07:46.271", prompt = true },
    { at = "10:07:47.100", vit = { hp = 6556, bal = 1, eq = 0 } },
    { at = "10:07:47.101", hit = { 1055, "physical blunt" } },
    { at = "10:07:47.101", prompt = true },
    { at = "10:07:47.144", vit = { hp = 6005, bal = 1, eq = 0 } },
    { at = "10:07:47.145", hit = { 551, "fire" } },
    { at = "10:07:47.145", prompt = true },
    { at = "10:07:47.304", prompt = true },
    { at = "10:07:47.490", prompt = true },
    { at = "10:07:48.028", hit = { 23, "raw" } },
    { at = "10:07:48.974", vit = { hp = 5982, bal = 1, eq = 0 } },
    { at = "10:07:48.974", prompt = true },
    -- ours 10:07:49.104: danger last stand: 32% and no way out: shield, attacks held until 70%
    -- ours 10:07:49.104: basher shield: the danger level says shield: the last stand: no way out (the explorer is off) at 32%, shi | sent cq all + queue addclear freestand touch shield
    { at = "10:07:49.105", vit = { hp = 4256, bal = 0, eq = 1 } },
    { at = "10:07:49.105", hit = { 1726, "asphyxiation" } },
    { at = "10:07:49.106", prompt = true },
    { at = "10:07:49.248", prompt = true },
    { at = "10:07:49.324", prompt = true },
    { at = "10:07:49.416", vit = { hp = 5303, bal = 0, eq = 1 } },
    { at = "10:07:49.416", prompt = true },
    { at = "10:07:49.674", prompt = true },
    { at = "10:07:50.741", vit = { hp = 8394, bal = 0, eq = 1 } },
    { at = "10:07:50.741", prompt = true },
    { at = "10:07:50.834", prompt = true },
    { at = "10:07:51.004", prompt = true },
    { at = "10:07:51.155", prompt = true },
    -- ours 10:07:52.109: danger last stand over: health back to 76%
    { at = "10:07:52.110", vit = { hp = 9990, bal = 1, eq = 0 } },
    { at = "10:07:52.111", hit = { 551, "fire" } },
    { at = "10:07:52.111", prompt = true },
    { at = "10:07:53.120", prompt = true },
    { at = "10:07:53.523", hit = { 12, "raw" } },
    { at = "10:07:54.302", target = { id = 337411, hp = 50, name = "a lesser water elemental" } },
    { at = "10:07:54.302", vit = { hp = 9978, bal = 0, eq = 1 } },
    { at = "10:07:54.307", prompt = true },
    { at = "10:07:55.219", vit = { hp = 6120, bal = 0, eq = 1 } },
    { at = "10:07:55.220", hit = { 3858, "cold" } },
    { at = "10:07:55.220", prompt = true },
    { at = "10:07:55.301", vit = { hp = 8366, bal = 0, eq = 1 } },
    { at = "10:07:55.302", prompt = true },
    { at = "10:07:55.307", prompt = true },
    { at = "10:07:55.325", prompt = true },
    { at = "10:07:55.393", vit = { hp = 7390, bal = 0, eq = 1 } },
    { at = "10:07:55.394", hit = { 976, "physical blunt" } },
    { at = "10:07:55.395", prompt = true },
    { at = "10:07:55.441", vit = { hp = 8437, bal = 0, eq = 1 } },
    { at = "10:07:55.442", prompt = true },
    { at = "10:07:55.535", prompt = true },
    { at = "10:07:55.615", prompt = true },
    { at = "10:07:56.357", target = { id = 337411, hp = 46, name = "a lesser water elemental" } },
    { at = "10:07:56.357", prompt = true },
    { at = "10:07:56.943", prompt = true },
    { at = "10:07:57.181", vit = { hp = 7886, bal = 0, eq = 1 } },
    { at = "10:07:57.182", hit = { 551, "fire" } },
    { at = "10:07:57.182", prompt = true },
    { at = "10:07:57.282", vit = { hp = 5276, bal = 0, eq = 1 } },
    { at = "10:07:57.283", hit = { 999, "physical blunt" } },
    { at = "10:07:57.284", hit = { 1611, "asphyxiation" } },
    { at = "10:07:57.284", prompt = true },
    { at = "10:07:57.352", prompt = true },
    { at = "10:07:57.429", prompt = true },
    { at = "10:07:57.434", prompt = true },
    { at = "10:07:57.994", prompt = true },
    { at = "10:07:58.210", prompt = true },
    { at = "10:07:58.810", prompt = true },
    { at = "10:07:58.980", prompt = true },
    -- ours 10:07:59.327: basher shield: the danger level says shield: extreme incoming damage in a no-flee area (the shield is que | sent queue addclear freestand touch shield
    -- ours 10:07:59.328: swarm note: the room is clear and we are fit (100%): the one retreat is ours again (the explorer is off)
    { at = "10:07:59.329", hit = { 1702, "asphyxiation" } },
    { at = "10:07:59.329", hit = { 3574, "cold" } },
  },
  properties = {
    -- ANCHOR (passes on every branch): the panic at the live time, the tumble into the next room queued off balance.
    { name = "anchor: DYING FAST queues the tumble south out of 68131, off balance", anchor = true, at = "10:07:41.600",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "10:07:41.500", "10:07:41.600")) do
          if m.body == "stand/tumble s" and ctx.S.state == "recovering" and ctx.MAP.current == 68131 then
            return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\""
          end
        end
        return false, "no tumble south queued: state " .. tostring(ctx.S.state) .. ", room " .. tostring(ctx.MAP.current)
      end },
    -- The first moment another choice was open: healed, one denizen, and the tumble still waiting for the balance.
    { name = "healed before the tumble went: it is taken back and the fight goes on", at = "10:07:42.000",
      check = function(rec, ctx)
        local H, cleared = ctx.H, nil
        for _, x in ipairs(H.between(rec, "10:07:41.700", "10:07:42.000")) do
          if x.cmd == "clearqueue free" then cleared = x end
        end
        local T = ataxiaTemp
        local ok = cleared ~= nil and ctx.S.state == "idle" and T.swarmHold == nil and T.escapeMode == nil and ctx.S._retreat == nil
        return ok, ok and (H.stamp(cleared.t) .. " the tumble is taken back, attacks are free")
          or ("the stale tumble still waits at " .. tostring(ataxia.vitals.hpp) .. "%: state " .. tostring(ctx.S.state)),
          H.describe(H.rows(rec, "10:07:41.700", "10:07:42.000", "swarm"), "why")
      end },
    -- The race: the game began the tumble all the same (the log's own line), so we leave and heal where it lands.
    { name = "a clear that came too late: the recovery runs again when the tumble begins", at = "10:07:43.150",
      check = function(rec, ctx)
        local S = ctx.S
        local ok = S.state == "recovering" and S.recoverGround == true and ataxiaTemp.swarmHold == true and S._lastPanicAt ~= nil
        return ok, "state " .. tostring(S.state) .. ", ground " .. tostring(S.recoverGround) .. ", hold " .. tostring(ataxiaTemp.swarmHold)
      end },
  },
}
