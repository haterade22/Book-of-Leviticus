-- test_step_blocked_2026_12_23.lua -- a denizen blocks the step out of a pull: the jump goes at once, not after the balance and a second more.
-- The maintainer, 2026-12-23, with a treemite's CONSIDER ("It will block those who attempt to flee."). The line is real: the raw wade record of
-- 2026-12-23, 14:50:15.475 (outside git), quoted in kb/raw/live/2026-12-23_denizen_blocks_step.txt. REAL 009, 008 and trigger 766 in the replay harness.
local H = dofile("src_new/tests/replay/harness.lua")
local TL = dofile("src_new/tests/trigger_lib.lua")
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
  if f == "basher/008_Denizen_State.lua" then LOAD[#LOAD + 1] = "basher/013_Mounts.lua" end
end
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/766_Wall.lua"
local ROW
for l in io.lines("kb/raw/live/2026-12-23_denizen_blocks_step.txt") do ROW = ROW or l:match("| (A Fomori of Unsidhe stops you from moving that way%.)%s*$") end

local T, E = "10:00:01.000", "10:00:01.400"
-- We stand in the swarm room 200, off balance after the swing, and the step out `s` is watched; then the game's line comes.
local able, armed
local function blocked(change, text, after)
  local ok, why, resends, bad
  local scn = {
    id = "step-blocked", start = "10:00:00.000", stop = "10:00:08.000",
    init = { class = "Serpent", ripple = 24, maxhp = 20000, room = 200, explore = true, walk = "log", swarm = { enabled = true, threshold = 3 } },
    walked = { { 100, nil, { "north" } }, { 200, "north", { "south" } } },
    load = LOAD, timeline = { { at = "10:00:00.100", vit = { hp = 20000, bal = 0, eq = 1 } } }, properties = {},
  }
  scn.properties[1] = { name = "the block", at = T, check = function(_, ctx)
    local S = ctx.S
    ataxiaBasher.inMnemosyne = true
    ataxiaBasher_mountedSet(false)
    S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 200, 100, "s", "south", "n", "pull"
    S.wallRaised, S.icyRooms, S.state = {}, {}, "pulling"
    ctx.MAP.current = 200
    S._watchMove("s", function() return S._tacticalGo("s") end, "walk")
    if change then change(ctx) end
    able = S._moveAble()
    armed = nil
    local realArm = ctx.M._tacticalArm
    ctx.M._tacticalArm = function(d, t) armed = t or 5; return realArm(d, t) end
    local real = S.onStepBlocked
    S.onStepBlocked = function(who) ok, why = real(who); return ok, why end
    local savedLine, savedMatches, savedWalk = line, matches, walkblocked
    line = text or ROW
    matches = { line, line:match("^(.+) stops you from moving that way%.$") }
    dofile(TRIG)
    line, matches, walkblocked = savedLine, savedMatches, savedWalk
    S.onStepBlocked = real
    -- The harness catches an error of a step, so a failed expect in `after` is carried out by hand.
    if after then local good, e = pcall(after, ctx); if not good then bad = tostring(e) end end
    ctx.M._tacticalArm = realArm
    resends = S._moveWatch and S._moveWatch.resends
    return true, ""
  end }
  local rec = H.run(scn)
  if bad then error(bad, 0) end
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  local out = {}
  for _, m in ipairs(H.moves(rec, T, E)) do out[#out + 1] = m.body end
  return table.concat(out, " | "), ok, why, resends
end

describe("a denizen blocks the step out", function()
  it("the real line fits the trigger's pattern", function()
    expect(ROW ~= nil).toBeTrue()
    expect(TL.anyMatches(TL.patterns(TRIG), ROW)).toBeTrue()
  end)
  it("off balance: the leap is queued at once, and it counts as a re-send", function()
    local sent, ok, why, resends = blocked()
    expect(able).toBeFalse() -- the harness really is off balance (review: it was not)
    expect(sent).toBe("stand/leap s")
    expect(ok).toBeTrue()
    expect(why).toBe("leap")
    expect(resends).toBe(1)
  end)
  it("from the saddle: the mountjump; with a leg out: the tumble", function()
    expect((blocked(function() ataxiaBasher_mountedSet(true) end))).toBe("stand/mountjump s")
    expect((blocked(function() ataxia.afflictions = { brokenleftleg = true } end))).toBe("stand/tumble s")
  end)
  it("not for a jump of ours, the way back in, another room, a tumble in flight, or a move with no re-send left", function()
    for _, change in ipairs({
      function(ctx) ctx.S._moveWatch.verb = "leap" end,
      function(ctx) ctx.S._moveWatch.verb = "tumble" end,
      function(ctx) ctx.S.state = "reenter" end,
      function(ctx) ctx.S.swarmRoom = 300 end,
      function(ctx) ctx.S._moveWatch.room = 100 end,
      function(ctx) ctx.S._moveWatch.lost = "gone" end,
      function(ctx) ctx.S._moveWatch.resends = 2 end,
      function(ctx) ctx.S.moveLocked = function() return true end end,
      function(ctx) ctx.S._moveWatch = nil end,
    }) do
      local sent, ok, why = blocked(change)
      expect(ok).toBeFalse()
      expect(type(why)).toBe("string")
      expect(sent).toBe("")
    end
  end)
  it("the timer waits for the balance as the pull's does (8 s, not the 5 s of a move)", function()
    blocked()
    expect(armed).toBe(8)
  end)
  it("a re-send that is refused ends the pull, and nothing says that it goes", function()
    local sent, ok = blocked(function(ctx)
      ctx.S._moveWatch.resend = function() return false, "no such door" end
    end, nil, function(ctx)
      expect(ctx.S.state).toBe("idle")
      expect(ctx.S._moveWatch.lost).toBe("no such door")
    end)
    expect(ok).toBeFalse()
    expect(sent).toBe("")
  end)
  it("in, hit, out: the line before the room's message is answered at the arrival, and an old one is not", function()
    for _, late in ipairs({ false, true }) do
      local sent, ok, why = blocked(function(ctx)
        ctx.MAP.current = 100
        ctx.S._hitRun = { room = 200, inHit = true }
        ctx.S._moveWatch.room = 100
      end, nil, function(ctx)
        if late then ctx.S._blockedIn.at = ctx.S._blockedIn.at - 1 end
        ctx.MAP.current = 200
        expect(ctx.S._hitRunArrived()).toBeTrue()
        expect(ctx.S._blockedIn).toBeNil()
      end)
      expect(ok).toBeFalse()
      expect(why).toBe("kept for the arrival")
      expect(sent).toBe(late and "" or "stand/leap s")
    end
  end)
  it("a wall is not a denizen: the explorer's own answer keeps it", function()
    local _, ok = blocked(nil, "A wall blocks your way.")
    expect(ok).toBeNil()
  end)
end)
