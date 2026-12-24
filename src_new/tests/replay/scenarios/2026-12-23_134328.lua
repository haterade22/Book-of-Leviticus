-- Death replay 2026-12-23_134328 (ripple 19; Serpent, v4.7.829): the glance said "3 denizens ahead" and we walked in at full health. Two massive
-- swamp pythons and a fungal toad: 4,585 of 11,390 in the first 70 ms, 19% left after 2.7 s, dead after 4.4 s. By our own record of their blows the
-- room deals about 201% of our health in 10 s, known on the first prompt. The first attack went out alone and the way out came 65 ms behind it, by
-- itself; from v4.7.848 the first attack carries it (S.firstLook, S._knownDeadly). Not a claim that we would have lived: the log cannot say when
-- the balance came back. Made with tools/death_replay.py, then edited: the names of the two pythons (the room's text), and the
-- list at the arrival (the pick of 13:43:23.778 was made from it). 70931 is a made-up id for the room west of it, which the log does not name.
-- How a scenario works: ../README.md.
return {
  id = "2026-12-23_134328",
  death = "13:43:28.170", -- slain by a fungal toad, Serpent, v4.7.829
  start = "13:43:22.400",
  stop = "13:43:28.200",
  init = {
    class = "Serpent", ripple = 19, maxhp = 11390, room = 70930,
    explore = true, -- the last "[explore] on/off" line before the window
    walk = "log", -- the explorer's route is the log's; README.md, "The explorer's route"
    swarm = { enabled = true, threshold = 3 },
  },
  walked = {},
  timeline = {
    { at = "13:43:22.419", prompt = true },
    { at = "13:43:22.519", walk = "w" }, -- the explorer: "room clear -> moving w"
    { at = "13:43:22.601", prompt = true },
    { at = "13:43:22.827", room = 70931, dir = "west", exits = { "northeast", "east", "southeast" } },
    { at = "13:43:22.828", prompt = true },
    { at = "13:43:23.021", prompt = true },
    { at = "13:43:23.378", prompt = true },
    { at = "13:43:23.479", walk = "ne" }, -- the explorer: "room clear -> moving ne"
    { at = "13:43:23.480", pin = function() local E = ataxia.mnemosyne.explore; E.fromRoom, E.fromDir = 70931, "ne" end,
      why = "the sweep's own step ne: the replay's explorer still waits for the answer of its glance, which is not in the timeline" },
    { at = "13:43:23.566", prompt = true },
    { at = "13:43:23.777", room = 70932, dir = "northeast", exits = { "northeast", "southwest" } },
    { at = "13:43:23.777", den = { ["271349"] = "a fungal toad", ["271350"] = "a massive swamp python", ["271351"] = "a massive swamp python" } },
    { at = "13:43:23.778", target = { id = 271349, name = "a fungal toad" } },
    { at = "13:43:23.778", prompt = true },
    { at = "13:43:23.843", vit = { hp = 6805, bal = 1, eq = 1 } },
    { at = "13:43:23.845", hit = { 2241, "physical cutting" } },
    { at = "13:43:23.847", hit = { 2344, "unblockable" } },
    { at = "13:43:23.848", prompt = true },
    { at = "13:43:23.902", target = { id = 271349, hp = 100, name = "a fungal toad" } },
    { at = "13:43:23.902", prompt = true },
    { at = "13:43:23.904", prompt = true },
    { at = "13:43:23.906", prompt = true },
    { at = "13:43:23.907", target = { id = 271349, hp = 95, name = "a fungal toad" } },
    { at = "13:43:23.907", prompt = true },
    { at = "13:43:23.993", prompt = true },
    { at = "13:43:23.998", vit = { hp = 9330, bal = 1, eq = 1 } },
    { at = "13:43:23.999", prompt = true },
    { at = "13:43:24.083", prompt = true },
    { at = "13:43:25.000", target = { id = 271349, hp = 88, name = "a fungal toad" } },
    { at = "13:43:25.000", vit = { hp = 9557, bal = 0, eq = 1 } },
    { at = "13:43:25.002", prompt = true },
    { at = "13:43:25.424", prompt = true },
    { at = "13:43:26.006", vit = { hp = 7289, bal = 0, eq = 1 } },
    { at = "13:43:26.009", hit = { 2268, "unblockable" } },
    { at = "13:43:26.011", prompt = true },
    { at = "13:43:26.016", prompt = true },
    { at = "13:43:26.484", vit = { hp = 2105, bal = 0, eq = 1 } },
    { at = "13:43:26.485", hit = { 1826, "physical cutting" } },
    { at = "13:43:26.487", hit = { 3358, "asphyxiation" } },
    { at = "13:43:26.488", prompt = true },
    { at = "13:43:26.573", prompt = true },
    { at = "13:43:27.453", prompt = true },
    { at = "13:43:27.552", prompt = true },
    { at = "13:43:27.827", prompt = true },
    { at = "13:43:28.168", den = {  } },
    { at = "13:43:28.169", hit = { 2105, "unblockable" } },
    { at = "13:43:28.170", explore = false },
  },
  properties = {
    { name = "anchor: in 70932 with the three of them, before their first blow", anchor = true, at = "13:43:23.800",
      check = function(_, ctx)
        local n = 0
        for _ in pairs(ataxia.denizensHere) do n = n + 1 end
        return ctx.MAP.current == 70932 and n == 3 and ataxia.vitals.hp == 11390,
          "room " .. tostring(ctx.MAP.current) .. ", " .. n .. " denizens, health " .. tostring(ataxia.vitals.hp)
      end },
    { name = "the first attack in there carries the step back sw", at = "13:43:23.842",
      check = function(rec, ctx)
        local H = ctx.H
        local first
        for _, x in ipairs(H.between(rec, "13:43:23.777", "13:43:23.842")) do
          if not first and x.cmd:find("queue addclearfull", 1, true) then first = x end
        end
        if not first then return false, "no attack" end
        local carries = first.cmd:find("lvmove", 1, true) ~= nil
        for _, m in ipairs(H.moves(rec, "13:43:23.777", "13:43:23.842")) do
          if carries and m.body:find("sw$") then return true, H.stamp(first.t) .. " " .. first.cmd .. " = " .. m.body end
        end
        return false, "the first attack went alone: " .. first.cmd
      end },
    { name = "the reason is what we know of who stands there", at = "13:43:23.842",
      check = function(rec, ctx)
        local rows = ctx.H.rows(rec, "13:43:23.777", "13:43:23.842", "swarm", "who stands here deals about 2")
        return #rows > 0, rows[1] and rows[1].why or "no such row"
      end },
  },
}
