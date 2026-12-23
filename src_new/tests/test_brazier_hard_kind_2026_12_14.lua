-- Deaths 2026-12-09_135637 (a shadowy basilisk, summoned 3.7 s after its kin took 41% of our health in 6 s) and
-- 2026-12-09_151509 (an undead colonel, summoned 1:48 after a colonel killed us): the Convocation pull refuses a kind that hit
-- us hard in this ripple (008 M._brazierHardNote, M._brazierPick). The real 008 and 009 run on the lines and numbers of the
-- two logs (src_new/tests/replay/harness.lua).
local H = dofile("src_new/tests/replay/harness.lua")
local BASILISK, BOAR = "a shadowy basilisk", "a savage boar"
-- The attack lines before the `Health lost:` rows, and the rows (13:56:02 to 13:56:07 of the raw log: 41% in 6 s).
local TUSKS = "A savage boar slashes at you with his sharp tusks, tearing a dirty wound in your flesh."

local function hit(stamp, n, dtype, text)
  return { at = stamp, why = "one Health lost row, with its attack line", pin = function(ctx) ctx.S.noteRoomHit(n, dtype, text) end }
end

local function scn(over)
  local s = {
    start = "13:56:00.000", stop = "13:56:30.000",
    init = { class = "Runewarden", ripple = 31, maxhp = 17503, room = 68513, explore = true,
             globals = { mnemConvocation = true }, swarm = { enabled = true, threshold = 3 } },
    walked = { { 68000, nil, { "southeast" } }, { 68513, "southeast", { "east", "northwest" } } },
    timeline = {
      { at = "13:56:00.100", den = { [690908] = BASILISK } },
      { at = "13:56:00.200", vit = { hp = 17000, bal = 1, eq = 1 } },
      { at = "13:56:01.000", tick = true, why = "the sweep stops for the denizen and learns its keyword" },
      hit("13:56:02.154", 1187, "psychic"), hit("13:56:03.252", 1262, "psychic"), hit("13:56:04.434", 1569, "psychic"),
      hit("13:56:05.583", 1239, "poison"),
      { at = "13:56:20.881", den = {} },
      { at = "13:56:22.200", room = 68873, dir = "east", exits = { "west", "northeast" } },
      { at = "13:56:22.210", den = {} },
      { at = "13:56:24.400", vit = { hp = 17000, bal = 1, eq = 1 } },
      { at = "13:56:24.592", tick = true, why = "the live pick: touch brazier basilisk" },
    },
    properties = {},
  }
  for k, v in pairs(over or {}) do s[k] = v end
  return s
end
local function sentBrazier(rec)
  for _, x in ipairs(rec.sends) do if x.cmd:find("^touch brazier") then return x.cmd end end
end
local function steps(rec, from) -- the sweep's own steps: a glance or a move after `from`
  local n = 0
  for _, x in ipairs(H.between(rec, from, nil)) do
    if x.cmd:find("^glance ") or x.cmd:find("^setalias lvmove ") then n = n + 1 end
  end
  return n
end

describe("The brazier does not summon a kind that hit us hard this ripple (deaths 2026-12-09)", function()
  it("13:56:24: no basilisk after a basilisk's room met the rate bar; the sweep walks on and says why", function()
    local why
    local s = scn()
    s.properties = { { name = "why", at = "13:56:24.700", check = function(_, ctx) why = ctx.M.explore._brazierWhy; return true, "" end } }
    local rec = H.run(s)
    if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
    expect(sentBrazier(rec)).toBeNil()
    expect(why).toContain("not summoning basilisk: a room with it took 30% of our health in 6 s in this ripple")
    expect(#H.echoes(rec, "13:56:20.000", "13:56:30.000", "the sweep walks to what is left")).toBe(1) -- once, not on each tick
    expect(steps(rec, "13:56:24.500") > 0).toBeTrue()
  end)

  -- THE OPPOSITE CASE: a kind that did not reach the bar is summoned as before.
  it("a mild kind is summoned: the same fight with half the damage", function()
    local s = scn()
    for i, e in ipairs(s.timeline) do
      if e.pin and (e.at == "13:56:03.252" or e.at == "13:56:04.434") then s.timeline[i] = { at = e.at, prompt = true } end
    end
    expect(sentBrazier(H.run(s))).toBe("touch brazier basilisk")
  end)

  it("only the kinds that hit us in those 6 s: the boar beside the basilisk is still summoned", function()
    local s = scn()
    s.timeline[1] = { at = "13:56:00.100", den = { [690908] = BASILISK, [691870] = BOAR } }
    local t = {}
    for _, e in ipairs(s.timeline) do
      if not (e.pin or e.tick and e.at == "13:56:01.000") then t[#t + 1] = e end
    end
    for i, n in ipairs({ 2200, 1800, 1500 }) do
      t[#t + 1] = hit("13:56:0" .. (i + 1) .. ".154", n, "psychic", "A shadowy basilisk fixes his gaze upon you.")
    end
    t[#t + 1] = { at = "13:56:10.000", why = "the keyword the sweep learned", pin = function() ataxiaTemp.mnemBrazierKey = "boar" end }
    s.timeline = t
    local hardB, hardBoar
    s.properties = { { name = "x", at = "13:56:24.700", check = function(_, ctx)
      hardB, hardBoar = ctx.M._brazierHardWhy("basilisk"), ctx.M._brazierHardWhy("boar")
      return true, ""
    end } }
    local rec = H.run(s)
    expect(type(hardB)).toBe("string")
    expect(hardBoar).toBeNil()
    expect(sentBrazier(rec)).toBe("touch brazier boar")
    expect(TUSKS:find("boar", 1, true) ~= nil).toBeTrue()
  end)

  it("a hard kind is not learned again over a milder one, and the next ripple forgets it", function()
    local s = scn()
    local kept, later
    s.properties = { { name = "x", at = "13:56:24.700", check = function(_, ctx)
      local M = ctx.M
      ataxiaTemp.mnemBrazierKey = "boar"
      ataxia.denizensHere = { ["690908"] = BASILISK }
      M._learnBrazierKey()
      kept = ataxiaTemp.mnemBrazierKey
      M.run.ripple = 32
      M._learnBrazierKey()
      later = ataxiaTemp.mnemBrazierKey
      return true, ""
    end } }
    H.run(s)
    expect(kept).toBe("boar")
    expect(later).toBe("basilisk")
  end)

  -- Gemini 9: the held pause read only the learned keyword, which is nil or a milder kind when a hard one is what is left.
  it("the held pause names every hard kind, whatever the learned keyword is", function()
    local s = scn()
    s.properties = { { name = "held", at = "13:56:26.000", check = function(_, ctx)
      local E, M = ctx.M.explore, ctx.M
      M._brazierHardNote({ "an undead colonel" }, "one killed us in this ripple")
      ataxiaTemp.mnemBrazierKey = nil
      M._nextExploreStep = function() return nil end
      E.moving, E.settling, ctx.S.state = false, false, "idle"
      E.sweptPause, E._sweptTries = { at = 0, why = "test" }, 4
      M._exploreTick()
      return true, ""
    end } }
    expect(#H.echoes(H.run(s), "13:56:25.900", nil, "not summoned, they hit us hard in this ripple: basilisk, colonel")).toBe(1)
  end)

  -- Gemini 6: M.run.ripple comes late, from the tracker's answer; the map's number is set by the game's line.
  it("the map's ripple ends the marks although the tracker still says the old one", function()
    local s = scn()
    local old, new
    s.properties = { { name = "x", at = "13:56:24.700", check = function(_, ctx)
      local M = ctx.M
      ctx.MAP._ripple = 31
      M._brazierHardNote({ "an undead colonel" }, "one killed us in this ripple")
      old = M._brazierHardWhy("colonel")
      ctx.MAP._ripple = 32 -- and M.run.ripple is 31 until the tracker answers
      new = M._brazierHardWhy("colonel")
      return true, ""
    end } }
    H.run(s)
    expect(type(old)).toBe("string")
    expect(new).toBeNil()
  end)

  it("15:14:42: what killed us is not summoned, with the explorer off too (the killer's name, no rate needed)", function()
    local s = scn({
      init = { class = "Runewarden", ripple = 44, maxhp = 15519, room = 65001, explore = false,
               globals = { mnemConvocation = true }, swarm = { enabled = true, threshold = 3 }, basher = { enabled = true } },
      walked = { { 65000, nil, { "north" } }, { 65001, "north", { "southeast", "south" } } },
    })
    local before, after, why
    s.start, s.stop = "15:12:50.000", "15:14:45.000"
    s.timeline = {
      { at = "15:12:50.100", den = { [682426] = "an undead colonel" } },
      { at = "15:12:53.992", why = "trigger mnemosyne/007: You have been slain by an undead colonel.",
        pin = function(ctx) before = ctx.M._brazierHardWhy("colonel"); ctx.M.exploreOnDeath("an undead colonel") end },
      { at = "15:14:39.000", den = { [682426] = "an undead colonel" } },
      { at = "15:14:39.002", den = {} },
      { at = "15:14:42.200", vit = { hp = 15519, bal = 1, eq = 1 } },
      { at = "15:14:42.301", why = "the basher's room-clear point", pin = function(ctx)
        ataxiaTemp.mnemBrazierKey = "colonel" -- learned from the colonel of 15:14:33, before this rule
        ataxiaTemp.mnemBrazierFoughtRoom = ctx.MAP.current
        _, why = ctx.M.onBrazierRoomClear()
        after = true
      end },
    }
    local rec = H.run(s)
    expect(before).toBeNil()
    expect(after).toBeTrue()
    expect(sentBrazier(rec)).toBeNil()
    expect(why).toContain("not summoning colonel: one killed us in this ripple")
  end)

  it("slain by misadventure: the kinds that hit us in the last 6 s are marked, not the word", function()
    local s = scn()
    local word, kind
    s.timeline = {
      { at = "13:56:00.100", den = { [690908] = BASILISK } },
      hit("13:56:02.154", 1187, "psychic"),
      { at = "13:56:04.000", why = "the death line", pin = function(ctx)
        ctx.M.exploreOnDeath("misadventure")
        word, kind = ctx.M._brazierHardWhy("misadventure"), ctx.M._brazierHardWhy("basilisk")
      end },
    }
    H.run(s)
    expect(word).toBeNil()
    expect(kind).toContain("before a death in this ripple")
  end)

  -- THE SWEEP CANNOT STALL ON A REFUSAL: at the end of the sweep the patrols run as without the boon, and when the last
  -- one found nothing the pause says how to call the kind by hand.
  it("nowhere new to go: the patrols go on after the refusal, and the held pause says what is left", function()
    local s = scn()
    s.walked = { { 68000, nil, { "southeast" } }, { 68513, "southeast", { "northwest" } } }
    s.stop = "13:57:50.000"
    local t = {}
    for _, e in ipairs(s.timeline) do
      if e.room then t[#t + 1] = { at = e.at, room = 68000, dir = "northwest", exits = { "southeast" } } else t[#t + 1] = e end
    end
    -- the step of the second loop lands too (two loops before the first pause, 2026-12-21)
    t[#t + 1] = { at = "13:56:23.200", room = 68513, dir = "southeast", exits = { "northwest" } }
    table.sort(t, function(x, y) return x.at < y.at end)
    s.timeline = t
    s.properties = { { name = "held", at = "13:57:40.000", check = function(_, ctx)
      local E = ctx.M.explore
      E.moving, E.settling, ctx.S.state = false, false, "idle"
      E.sweptPause, E._sweptTries = { at = 0, why = "test" }, 4 -- the four patrols are spent
      ctx.M._exploreTick()
      return true, ""
    end } }
    local rec = H.run(s)
    if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
    expect(sentBrazier(rec)).toBeNil()
    expect(#H.echoes(rec, "13:56:21.000", "13:56:30.000", "patrolling again in 30 s")).toBe(1)
    expect(steps(rec, "13:56:50.000") > 0).toBeTrue()
    expect(#H.echoes(rec, "13:57:39.000", nil, "not summoned, they hit us hard in this ripple: basilisk")).toBe(1)
  end)
end)
