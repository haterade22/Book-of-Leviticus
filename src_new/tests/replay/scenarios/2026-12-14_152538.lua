-- Death replay 2026-12-14_152538 (ripple 39, Blazing; Serpent, v4.7.675): the player walked down by hand with the explorer
-- off into two lesser fire elementals. DYING FAST at 15:25:36: the basher asked the panic first (S.panicFirst), which
-- refused because the explorer was off ("the swarm is off"); the disengage refused for the same reason; the last stand
-- raised a shield that the ash flare passes. Roll Hide and balance were up. Made with tools/death_replay.py (the window
-- from 15:25:20), then edited: the room ids and directions of the hand walk, the second denizen, the properties.
-- Analysis: .wades/deaths/2026-12-14_152538.md (outside git). How a scenario works: src_new/tests/replay/README.md.
return {
  id = "2026-12-14_152538",
  death = "15:25:38.074", -- slain by a lesser fire elemental, Serpent, v4.7.675
  start = "15:25:20.000",
  stop = "15:25:38.074",
  init = {
    class = "Serpent", ripple = 39, maxhp = 13428, room = 69732,
    -- The boons the text shows in use: Roll Hide (the panic tumbles) and Convocation (the brazier).
    globals = { mnemConvocation = true, mnemRollHide = true },
    explore = false, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's (the `walk` events); README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  -- The rooms of this text before the window, in order (room, the way we moved in, its exits): the map the
  -- window starts with. The harness feeds them to the real map (005 MAP.onRoom, MAP.onExitsLine); 0 = not named.
  walked = {
  },
  -- The walked edges this text proves (room -> direction -> room):
  timeline = {
    { at = "15:25:21.773", vit = { hp = 13108 } },
    { at = "15:25:21.773", prompt = true },
    { at = "15:25:22.703", prompt = true },
    { at = "15:25:24.356", prompt = true },
    { at = "15:25:25.230", prompt = true },
    { at = "15:25:25.706", prompt = true },
    { at = "15:25:26.560", room = nil --[[TODO: the room id]], exits = { "down" } },
    { at = "15:25:26.561", prompt = true },
    -- The hand walk. The typed moves are not in the text: the ids and the directions are the walked edges of this ripple
    -- (the list above: 70656 down=69736, 69736 south=69734, 69734 south=69733) and the exits each room printed.
    { at = "15:25:29.153", room = 69736, dir = "down", exits = { "southeast", "south" } },
    { at = "15:25:29.153", prompt = true },
    { at = "15:25:29.683", prompt = true },
    { at = "15:25:31.249", room = 69734, dir = "south", exits = { "north", "northeast", "south" } },
    { at = "15:25:31.250", prompt = true },
    { at = "15:25:31.393", vit = { hp = 11772 } },
    { at = "15:25:31.394", hit = { 1336, "fire" } },
    { at = "15:25:31.394", prompt = true },
    { at = "15:25:32.854", room = 69733, dir = "south", exits = { "north", "south" } },
    { at = "15:25:32.854", prompt = true },
    -- 69732 (the D rows name it); "south" from 69733: its only other exit is north, the way we came.
    { at = "15:25:33.928", room = 69732, dir = "south", exits = { "north", "east" } },
    { at = "15:25:33.928", den = { ["520489"] = "a lesser fire elemental", ["?2"] = "a lesser fire elemental" } }, -- den=2: "There are 2 lesser fire elementals here."
    { at = "15:25:33.928", target = { id = 520489, name = "a lesser fire elemental" } },
    { at = "15:25:33.928", prompt = true },
    { at = "15:25:34.100", target = { id = 520489, hp = 73, name = "a lesser fire elemental" } },
    { at = "15:25:34.100", prompt = true },
    { at = "15:25:34.790", target = { id = 520489, hp = 70, name = "a lesser fire elemental" } },
    { at = "15:25:34.790", vit = { hp = 12034, bal = 1, eq = 0 } },
    { at = "15:25:34.790", prompt = true },
    { at = "15:25:35.022", vit = { hp = 13108, bal = 1, eq = 0 } },
    { at = "15:25:35.023", prompt = true },
    { at = "15:25:35.811", target = { id = 520489, hp = 67, name = "a lesser fire elemental" } },
    { at = "15:25:35.817", prompt = true },
    { at = "15:25:35.960", prompt = true },
    { at = "15:25:36.046", vit = { hp = 1591, bal = 1, eq = 0 } },
    { at = "15:25:36.048", hit = { 2803, "fire" } },
    { at = "15:25:36.048", hit = { 3398, "asphyxiation" } },
    { at = "15:25:36.049", hit = { 2197, "fire" } },
    { at = "15:25:36.050", hit = { 3119, "asphyxiation" } },
    { at = "15:25:36.050", prompt = true },
    { at = "15:25:36.171", target = { id = 520489, hp = 66, name = "a lesser fire elemental" } },
    { at = "15:25:36.171", vit = { hp = 5046, bal = 1, eq = 0 } },
    { at = "15:25:36.173", prompt = true },
    { at = "15:25:36.353", prompt = true },
    { at = "15:25:36.446", vit = { hp = 3632, bal = 1, eq = 0 } },
    { at = "15:25:36.448", hit = { 1414, "fire" } },
    { at = "15:25:36.448", prompt = true },
    -- ours 15:25:36.801: basher shield: the danger level says shield: the last stand: no way out (the explorer is off) at 29%, shi | sent cq all + queue addclear freestand touch shield
    -- ours 15:25:36.802: danger last stand: 29% and no way out: shield, attacks held until 70%
    { at = "15:25:36.811", target = { id = 520489, hp = 62, name = "a lesser fire elemental" } },
    { at = "15:25:36.811", vit = { hp = 3894, bal = 1, eq = 0 } },
    { at = "15:25:36.812", prompt = true },
    { at = "15:25:37.069", prompt = true },
    { at = "15:25:37.553", prompt = true },
    { at = "15:25:37.807", target = { id = 520489, hp = 59, name = "a lesser fire elemental" } },
    { at = "15:25:37.807", vit = { hp = 4156, bal = 1, eq = 0 } },
    { at = "15:25:37.809", prompt = true },
    { at = "15:25:38.072", den = {  } },
    -- ours 15:25:38.072: danger last stand over: health back to 100%
    -- ours 15:25:38.072: basher shield: the danger level says shield: extreme incoming damage in a no-flee area (the shield is que | sent queue addclear freestand touch shield
    { at = "15:25:38.073", hit = { 2222, "fire" } },
    { at = "15:25:38.074", hit = { 1934, "asphyxiation" } },
  },
  properties = {
    -- ANCHOR (passes on every branch): at 15:25:36.1 the replay stands where the live code stood: in 69732, the explorer
    -- off, the damage watchdog at DYING FAST (11,517 in one second), balance up and Roll Hide held.
    { name = "anchor: DYING FAST in 69732 with the explorer off and balance up", anchor = true, at = "15:25:36.100",
      check = function(rec, ctx)
        local extreme = ataxiaBasher_isDamageRateExtreme and ataxiaBasher_isDamageRateExtreme()
        local ok = ctx.MAP.current == 69732 and ctx.M.explore.on == false and extreme == true
          and ataxia.vitals.bal == true and mnemRollHide == true
        return ok, string.format("room %s, explorer %s, DYING FAST %s, balance %s, Roll Hide %s", tostring(ctx.MAP.current),
          tostring(ctx.M.explore.on), tostring(extreme), tostring(ataxia.vitals.bal), tostring(mnemRollHide))
      end },
    -- WHERE IT WAS LOST: "At 36.148, and again at 36.802, we had balance, Roll Hide and Acrobat ... and 2 exits, north and
    -- east." / "Our code held this tool and did not use it, because the explorer was off." THE CHANGE: "Then a ready Roll
    -- Hide or Terror shed tumbles at the panic floor or when DYING FAST, like the kite does."
    { name = "DYING FAST with Roll Hide ready: a shed tumble is queued before the killing flare (15:25:38.07)",
      at = "15:25:38.000",
      check = function(rec, ctx)
        local H = ctx.H
        for _, m in ipairs(H.moves(rec, "15:25:36.000", "15:25:38.000")) do
          if m.body:find("tumble", 1, true) then return true, H.stamp(m.t) .. " queued \"" .. m.body .. "\"" end
        end
        -- The REASON is the danger level's first refusal to leave in the window, the line the live code printed at 36.148:
        -- "DANGER: cannot leave this room -- <why>". No such line: the reason says so. The rest is context.
        local refusal = H.echoes(rec, "15:25:36.000", "15:25:38.000", "DANGER: cannot leave this room")[1]
        local why = H.rows(rec, "15:25:36.000", "15:25:38.000", "danger")
        local sent = {}
        for _, x in ipairs(H.between(rec, "15:25:36.000", "15:25:38.000")) do sent[#sent + 1] = x.cmd end
        return false, "no tumble; " .. (refusal and (H.stamp(refusal.t) .. " " .. refusal.text) or "no refusal to leave was said"),
          "sent: " .. (#sent > 0 and table.concat(sent, " + ") or "nothing") .. "; danger rows: " .. H.describe(why, "why")
      end },
  },
}
