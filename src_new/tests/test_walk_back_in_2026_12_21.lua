-- The way back into the swarm room is a WALK where no wall stands on the door (mnemosyne/009 S._reentryWalks), and the
-- afflictions that three affixes keep on us for a whole ripple hold no recovery (mnemosyne/017 `wholeRipple`).
-- The wade of 2026-12-21 (OURS, the raw wade record, which stays outside git): 105 of 105 mountjumps printed "Balance used: 1.0s."
-- among the denizens we jumped to; no plain walk of 1039 did. Real code: 005, 008, 009, 013, 017 and trigger 025, in the replay harness
-- (it saves and restores every global).
local H = dofile("src_new/tests/replay/harness.lua")
-- The harness's own files, with the mount module and the parsers (ataxia_permanentAff) that it leaves out.
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
  if f == "basher/008_Denizen_State.lua" then LOAD[#LOAD + 1] = "basher/013_Mounts.lua" end
end
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/025_Wall_Blocked.lua"

-- Two rooms: 100 (next door, where we stand) and 200 (the swarm room) to the north. `steps`: { { at, fn(ctx) }, ... }.
local function world(steps, over)
  local scn = {
    id = "walk-back-in", start = "10:00:00.000", stop = "10:00:20.000",
    init = { class = "Runewarden", ripple = 30, maxhp = 20000, room = 100, explore = true, walk = "log",
             swarm = { enabled = true, threshold = 3 } },
    walked = { { 100, nil, { "north" } }, { 200, "north", { "south" } }, { 100, "south", { "north" } } },
    load = LOAD,
    timeline = { { at = "10:00:00.100", vitals = { hp = 20000, bal = 1, eq = 1 } } },
    properties = {},
  }
  for k, v in pairs(over or {}) do scn.init[k] = v end
  local ran = 0
  for i, s in ipairs(steps) do
    scn.properties[i] = { name = "step " .. i, at = s[1], check = function(_, ctx) s[2](ctx); ran = ran + 1; return true, "" end }
  end
  local rec = H.run(scn)
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  if ran ~= #steps then
    local why = {}
    for _, c in ipairs(rec.checks) do why[#why + 1] = tostring(c.name) .. ": " .. tostring(c.why or c.msg or c.detail) end
    error("only " .. ran .. " of " .. #steps .. " steps ran: " .. table.concat(why, "; "), 0)
  end
  return rec
end
-- In room 100, healed, the way back in decided.
local function ready(ctx, mounted)
  local S = ctx.S
  ataxiaBasher.inMnemosyne = true
  ataxiaBasher_mountedSet(mounted ~= false)
  S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 200, 100, "s", "south", "n", "pull"
  S.wallRaised, S.icyRooms, S.state = {}, {}, "reenter"
end
local function bodies(rec, from, to)
  local out = {}
  for _, m in ipairs(H.moves(rec, from, to)) do out[#out + 1] = m.body end
  return table.concat(out, " | ")
end
local T, E = "10:00:01.000", "10:00:01.500"

describe("the way back in is a walk (2026-12-21)", function()
  it("mounted, on foot and as a Bard: a plain step, and no jump is noted for the mounted refusal", function()
    for _, c in ipairs({ { true, "Runewarden" }, { false, "Runewarden" }, { false, "Bard" } }) do
      local last
      local rec = world({ { T, function(ctx)
        ready(ctx, c[1]); gmcp.Char.Status.class = c[2]
        ataxiaTemp.lastJump = nil
        ctx.S._tacticalGo("n", "back in")
        last = ataxiaTemp.lastJump
      end } })
      expect(bodies(rec, T, E)).toBe("stand/n")
      expect(last).toBeNil()
      expect(#H.rows(rec, T, E, "swarm", "walk: back in")).toBe(1)
    end
  end)

  it("the ordinary re-entry (S._beginReenter), the lock retreat's and ESCAPE's way back all walk", function()
    local rec = world({ { T, function(ctx)
      ready(ctx); ctx.S.state = "funnel"; ctx.S._beginReenter()
    end } })
    expect(bodies(rec, T, E)).toBe("stand/n")
    rec = world({ { T, function(ctx)
      ready(ctx); ctx.S.state = "idle"; ctx.S._lockReturn = { from = 200, at = getEpoch() }; ctx.S._lockGoBack()
    end } })
    expect(bodies(rec, T, E)).toBe("stand/n")
    rec = world({ { T, function(ctx)
      ready(ctx); ctx.S.state = "idle"
      ataxiaTemp.mnemOut = { from = 200, at = getEpoch(), stage = "healing", ripple = 30 }
      ctx.S._outGoBack()
    end } })
    expect(bodies(rec, T, E)).toBe("stand/n")
  end)

  it("a wall on either side of the door, or an unknown far side: the jump, as before", function()
    for _, set in ipairs({
      function(ctx) ctx.S.wallRaised = { [100] = "north" } end,
      function(ctx) ctx.S.wallRaised = { [200] = "south" } end,
      function(ctx) ctx.S.wallRaised = { [200] = true } end,
      function(ctx) local r = ctx.MAP.rooms[100]; r.edges, r.exits = {}, { north = 0 } end,
    }) do
      local rec = world({ { T, function(ctx) ready(ctx); set(ctx); ctx.S._tacticalGo("n", "back in") end } })
      expect(bodies(rec, T, E)).toBe("stand/mountjump n")
    end
    -- A wall on ANOTHER door of the swarm room is not on ours.
    local rec = world({ { T, function(ctx) ready(ctx); ctx.S.wallRaised = { [200] = "east" }; ctx.S._tacticalGo("n") end } })
    expect(bodies(rec, T, E)).toBe("stand/n")
  end)

  it("NEVER a retreat: the pull's step out, its re-send and an escape still jump", function()
    for _, escaping in ipairs({ false, true }) do
      local rec = world({ { T, function(ctx)
        ready(ctx)
        ctx.MAP.current = 200
        ctx.S.state, ctx.S._escaping = "pulling", escaping or nil
        ctx.S._tacticalGo("s", "out")
      end } })
      expect(bodies(rec, T, E)).toBe("stand/mountjump s")
    end
    -- An escape out of the room next door through the forward door (its last choice): the same door, and still a jump.
    local rec = world({ { T, function(ctx) ready(ctx); ctx.S.state = "pulling"; ctx.S._tacticalGo("n", "out") end } })
    expect(bodies(rec, T, E)).toBe("stand/mountjump n")
    -- The state alone does not make a walk: the door must be the one back in, from the room next door.
    local a, b, c
    world({ { T, function(ctx)
      ready(ctx)
      a = ctx.S._reentryWalks("s", "mountjump")
      ctx.MAP.current = 200; b = ctx.S._reentryWalks("n", "mountjump")
      ctx.MAP.current = 100; c = ctx.S._reentryWalks("n", "mountjump")
    end } })
    expect(a).toBeFalse()
    expect(b).toBeFalse()
    expect(c).toBeTrue()
  end)

  it("ice and a leg out keep the tumble", function()
    local ice, leg
    world({ { T, function(ctx)
      ready(ctx); ctx.S.icyRooms = { [100] = true }
      ice = { ctx.S.moveVerb("n"), ctx.S._reentryWalks("n", ctx.S.moveVerb("n")) }
      ctx.S.icyRooms = {}; ataxia.afflictions.brokenleftleg = true
      leg = { ctx.S.moveVerb("n"), ctx.S._reentryWalks("n", ctx.S.moveVerb("n")) }
      ataxia.afflictions.brokenleftleg = nil
    end } })
    expect(ice[1]).toBe("tumble"); expect(ice[2]).toBeFalse()
    expect(leg[1]).toBe("tumble"); expect(leg[2]).toBeFalse()
  end)
end)

describe("a walk back in that fails (2026-12-21)", function()
  it("a wall we did not know: \"A wall blocks your way.\" jumps the same door at once", function()
    local rec = world({
      { T, function(ctx) ready(ctx); ctx.S._tacticalGo("n", "back in") end },
      { "10:00:01.100", function() dofile(TRIG) end },
    })
    expect(bodies(rec, T, "10:00:01.050")).toBe("stand/n")
    expect(bodies(rec, "10:00:01.060", E)).toBe("stand/mountjump n")
  end)

  it("no line at all: the move watch finds the walk lost about a second after we could move, and re-sends a JUMP", function()
    local rec = world({ { T, function(ctx) ready(ctx); ctx.S._tacticalGo("n", "back in") end } })
    expect(bodies(rec, T, "10:00:01.900")).toBe("stand/n")
    expect(bodies(rec, "10:00:01.900", "10:00:02.600")).toBe("stand/mountjump n")
  end)

  it("a trip (dizziness, gravehands) is no lost move: the walk again", function()
    local rec = world({
      { T, function(ctx) ready(ctx); ctx.S._tacticalGo("n", "back in") end },
      { "10:00:01.200", function(ctx) ctx.S.onGraveGrab() end },
    })
    expect(bodies(rec, T, "10:00:01.300")).toBe("stand/n | stand/n")
  end)
end)

-- kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:38 for Rimewrought; the other two as Season 3 prints them (OURS, 2026-12-21).
local TEXT = {
  Apathetic = "You are plagued with indifference and your apathy reduces your critical hit damage by 33%.",
  Rimewrought = "Perpetual ice coats your body, rendering tattoos ineffective, and denizens cause additional freezing on their attacks.",
  ["Feeble Spirit"] = "You are permanently diminished and you take 40% more physical damage.",
}
local function affixes(ctx, ...)
  local list = {}
  for _, n in ipairs({ ... }) do list[#list + 1] = { name = n, description = TEXT[n] or "x" } end
  ctx.M.onAffixesSeen(list)
end

describe("an affliction an affix keeps for the whole ripple holds no recovery (2026-12-21)", function()
  it("each of the three, only under its own affix; the afflictions a cure takes still hold it", function()
    for affix, aff in pairs({ Apathetic = "indifference", Rimewrought = "icefisted", ["Feeble Spirit"] = "diminished" }) do
      local before, after, mixed, other
      world({ { T, function(ctx)
        local S = ctx.S
        ataxiaBasher.inMnemosyne = true
        ctx.M.history = ctx.M.history or {}
        ctx.M.history.claims, ctx.M.history.run = ctx.M.history.claims or {}, ctx.M.history.run or 1
        ataxia.afflictions = { [aff] = true }
        affixes(ctx, "Steel Skin")
        before = table.concat(S._blockingAffs(), ",")
        affixes(ctx, affix)
        after = table.concat(S._blockingAffs(), ",")
        ataxia.afflictions = { [aff] = true, hypochondria = true, shadowmadness = true, depression = true }
        mixed = table.concat(S._blockingAffs(), ",")
        ctx.M.affixReset() -- the next ripple
        ataxia.afflictions = { [aff] = true }
        other = table.concat(S._blockingAffs(), ",")
      end } })
      expect(before).toBe(aff)
      expect(after).toBe("")
      expect(mixed).toBe("depression,hypochondria,shadowmadness")
      expect(other).toBe(aff)
    end
  end)
end)
