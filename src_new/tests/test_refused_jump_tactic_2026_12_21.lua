-- A jump that the game refuses and that nothing can replace ENDS the tactic that waits for it (mnemosyne/009 S._moveCannotGo).
-- Found by the review of 2026-12-21: the refusal took down the explorer's move timer, the only caller of S.onMoveFailed. A wall pull
-- stayed in "pulling" and a re-entry in "reenter" with nothing armed, and the sweep stood still for good.
-- Real code: 005, 008, 009, 013 and the triggers 160 and 345, in the replay harness (it saves and restores every global).
local H = dofile("src_new/tests/replay/harness.lua")
local TL = dofile("src_new/tests/trigger_lib.lua")
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
  if f == "basher/008_Denizen_State.lua" then LOAD[#LOAD + 1] = "basher/013_Mounts.lua" end
end
local TD = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local HAM, LEGS = TD .. "mnemosyne/160_Hamstrung_Jump_Refused.lua", TD .. "345_Broken_Legs_Block.lua"
local NO = "You can not do that with your legs in their current state."
local TANGLED, TIED = TD .. "mnemosyne/107_Tangled_Refusal.lua", "You are too tangled up to do that."
local FADE = "You feel the tightness in your hamstring subside, allowing free movement once again."
local BOTH = "Both of your legs must be free and unhindered to do that."
local GUARDS = { [1] = "a guard", [2] = "a guard", [3] = "a guard" }

-- A real trigger on a game line: its own pattern must match, then its body runs.
local function fire(path, text)
  if not TL.anyMatches(TL.patterns(path), text) then error("no pattern of " .. path .. " matches: " .. text, 0) end
  line, matches = text, { text }
  H.triggerBody(path)()
  line, matches = nil, nil
end

-- Room 100 (cleared) north to room 200, the swarm room, where we stand; 200 has an unwalked door east. `steps`: { { seconds, fn(ctx) } }.
local function world(stop, steps, room, init)
  local scn = {
    id = "refused-jump", start = "10:00:00.000", stop = "10:00:00.000",
    init = { class = "Runewarden", ripple = 30, maxhp = 20000, room = room or 200, explore = true, indoors = true,
             swarm = { enabled = true, threshold = 3, hitRun = false } },
    walked = { { 100, nil, { "north" } }, { 200, "north", { "south", "east" } } },
    load = LOAD,
    timeline = { { at = "10:00:00.010", vit = { hp = 20000, bal = 1, eq = 1 } } },
    properties = {},
  }
  if room == 100 then scn.walked[3] = { 100, "south", { "north" } } end
  for k, v in pairs(init or {}) do if k ~= "walked" and k ~= "vits" and k ~= "enter" then scn.init[k] = v end end
  if init and init.walked then scn.walked = init.walked end
  for _, v in ipairs(init and init.vits or {}) do -- prompts: { seconds, { hp = .., bal = .. } }
    scn.timeline[#scn.timeline + 1] = { at = H.secs("10:00:00.000") + v[1], vit = v[2] }
  end
  if init and init.enter then -- one room change: { seconds, room, door, exits }
    local e, at = init.enter, nil
    for i, row in ipairs(scn.timeline) do if not at and (type(row.at) == "number" and row.at or 0) > H.secs("10:00:00.000") + e[1] then at = i end end
    table.insert(scn.timeline, at or #scn.timeline + 1, { at = H.secs("10:00:00.000") + e[1], room = e[2], dir = e[3], exits = e[4], indoors = true, den = {} })
  end
  scn.stop = H.secs("10:00:00.000") + stop
  local ran = 0
  for i, s in ipairs(steps) do
    scn.properties[i] = { name = "step " .. i, at = H.secs("10:00:00.000") + s[1],
      check = function(_, ctx) s[2](ctx); ran = ran + 1; return true, "" end }
  end
  local rec = H.run(scn)
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  if ran ~= #steps then
    local why = {}
    for _, c in ipairs(rec.checks) do if not c.pass then why[#why + 1] = c.name .. ": " .. c.reason end end
    error("only " .. ran .. " of " .. #steps .. " steps ran: " .. table.concat(why, "; "), 0)
  end
  return rec
end
local function bodies(rec, from, to)
  local out, t0 = {}, H.BASE + H.secs("10:00:00.000")
  for _, m in ipairs(H.moves(rec, t0 + from, t0 + to)) do out[#out + 1] = m.body end
  return table.concat(out, " | ")
end
local function denizens(list)
  ataxia.denizensHere = {}
  for id, n in pairs(list) do ataxia.denizensHere[tostring(id)] = n end
  ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = gmcp.Room.Info.num, getEpoch()
  target = next(list)
end

-- The pull that waits in the swarm room: hit once, wall the door south, leap it. `up`: our wall stands already.
local function pull(ctx, up)
  local S = ctx.S
  denizens(GUARDS)
  if up then S.wallRaised = { [200] = "south" } end
  ctx.M.explore.fromRoom, ctx.M.explore.fromDir = 100, "north"
  local b, l, f = S._backDir()
  assert(b == "s", "the way back must be south, not " .. tostring(b))
  assert(S._beginPull(b, l, f, 3, "wall"), "the pull must begin")
  S.decorate("slaughter guard", ";", "slaughter guard")
  assert(S.state == "pulling" and S._moveWatch, "the pull must be on its way")
end

-- Next door in room 100, the way back in decided over our own wall (mode "wall").
local function reenter(ctx)
  local S = ctx.S
  denizens({})
  S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 200, 100, "s", "south", "n", "wall"
  S.wallRaised, S.state, S.funnelAt = { [200] = "south" }, "funnel", getEpoch() - 60
  S._beginReenter()
  assert(S.state == "reenter" and S._moveWatch, "the way back in must be on its way")
end
local function held() return tostring(ataxiaTemp.escapeMode) .. " " .. tostring(ataxiaTemp.swarmHold) end

describe("a refused jump with no replacement ends its tactic (2026-12-21)", function()
  it("a healthy wall pull: idle and swinging at once, no pull while the leap fails, then the leap again, and the sweep goes on", function()
    for _, c in ipairs({ { false, false, "leap", HAM, NO }, { true, true, "mountjump", HAM, NO }, { false, true, "leap", LEGS, BOTH } }) do
      local got = {}
      local rec = world(60, {
        { 1, function(ctx) ataxiaBasher_mountedSet(c[1]); pull(ctx, c[2]) end },
        { 1.5, function(ctx)
          if not c[2] then ctx.S.onIcewall("south") end -- "... and summon an icewall to the south.": the `point` ran before the leap was refused
          fire(c[4], c[5])
          got.lost, got.state, got.held = ctx.S._moveWatch.lost, ctx.S.state, held()
        end },
        { 5, function(ctx) got.later, got.latch, got.back = ctx.S.state, ctx.S.noTactics[200], ctx.S._backDir() end },
        { 9, function(ctx)
          if c[4] == HAM then fire(HAM, FADE) else ctx.S._legMendSeen() end
          got.again = ctx.S._backDir()
          raiseEvent("targets updated")
        end },
        { 10.5, function(ctx) got.pulls, got.second = ctx.S.pulls[200], ctx.S.state; ctx.S.reset("the test's room is cleared"); denizens({}); raiseEvent("targets updated") end },
      })
      expect(bodies(rec, 0, 1.4)).toBe(c[2] and ("stand/" .. c[3] .. " s") or "stand/point bracers417868 south/leap s")
      expect(got.lost).toBe("the game refused the " .. c[3] .. "; our icewall blocks the tumble")
      expect(got.state).toBe("idle")
      expect(got.held).toBe("nil nil")
      expect(bodies(rec, 1.4, 8.9)).toBe("")
      expect(got.later).toBe("idle")
      expect(got.latch).toBeNil()
      expect(got.back).toBeNil()
      expect(got.again).toBe("s")
      expect(got.pulls).toBe(2)
      expect(got.second).toBe("pulling")
      expect(bodies(rec, 11, 60):find("stand/", 1, true) ~= nil).toBeTrue()       -- the room is clear: the sweep steps on
    end
  end)

  it("a wall on the far side of the door refuses the way back too, only while the refusal is fresh", function()
    local got = {}
    world(14, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = { [100] = "north" }
        ctx.MAP._lastArrival = nil                           -- the map saw no arrival: only the pull knows the way we came
        fire(HAM, NO) end },
      { 2, function(ctx) got.state, got.back, got.why = ctx.S.state, ctx.S._backDir(), ctx.S._backWhyNot() end },
      { 11.5, function(ctx) got.after = ctx.S._backDir() end },
    })
    expect(got.state).toBe("idle")
    expect(got.back).toBeNil()
    expect(got.why).toBe(" (our icewall stands on the way back, and we cannot leap it now)")
    expect(got.after).toBe("s")
  end)

  it("a way back in: the state leaves reenter, nothing holds the tick, and the sweep steps on", function()
    for _, c in ipairs({ { false, "leap", HAM, NO }, { true, "mountjump", HAM, NO }, { false, "leap", LEGS, BOTH } }) do
      local got = {}
      local rec = world(20, {
        { 1, function(ctx) ataxiaBasher_mountedSet(c[1]); reenter(ctx) end },
        { 1.2, function(ctx)
          fire(c[3], c[4])
          got.lost, got.state, got.held = ctx.S._moveWatch.lost, ctx.S.state, held()
          got.tick = ctx.S.onTick()
        end },
      }, 100)
      expect(bodies(rec, 0, 1.1)).toBe("stand/" .. c[2] .. " n")
      expect(got.lost).toBe("the refused move is a re-entry, not an escape")
      expect(got.state).toBe("idle")
      expect(got.held).toBe("nil nil")
      expect(got.tick).toBeFalse()
      expect(bodies(rec, 1.2, 8):find("stand/", 1, true) ~= nil).toBeTrue()
    end
  end)

  it("the hit and run's queued entry: next door decides again at once, not after 8 s", function()
    local got = {}
    world(4, {
      { 1, function(ctx)
        local S = ctx.S
        ataxiaBasher_mountedSet(false); denizens({})
        S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 200, 100, "s", "south", "n", "wall"
        S.wallRaised, S.state, S.funnelAt = { [200] = "south" }, "pulling", getEpoch()
        S.pulls[200] = 1
        S._hitRun = { room = 200, hit = "slaughter guard", hitTarget = 1, seen = { [1] = true }, inHit = true, inHitAt = getEpoch(), landedAt = getEpoch() }
        assert(S._hitRunSendInHit(false), "the entry must go")
        fire(HAM, NO)
        got.state, got.lost, got.inHit, got.pulls, got.held = S.state, S._hitRun and S._hitRun.inHitLost, S._hitRun and S._hitRun.inHit, S.pulls[200], held()
      end },
    }, 100)
    expect(got.state).toBe("funnel")
    expect(got.lost).toBe(1)
    expect(got.inHit).toBeNil()
    expect(got.pulls).toBe(0)
    expect(got.held).toBe("nil nil")
  end)

  it("a re-send that is refused ends the pull too: from the watch, and after a trip", function()
    for _, how in ipairs({ "watch", "trip" }) do
      local got = {}
      world(6, {
        { 1, function(ctx)
          ataxiaBasher_mountedSet(false); pull(ctx, true)
          ctx.S.wallRaised = {}
          ataxia.afflictions.prone = true                    -- standing it walks (S._hurtWalks, v4.7.860)
          fire(HAM, NO)                                      -- no wall: the tumble goes
          got.first = ctx.S._moveWatch.verb .. " " .. ctx.S.state
          ctx.S.wallRaised = { [100] = "north" }             -- learned after it
          if how == "trip" then ctx.S.onDizzyFall() end
        end },
        { 2.6, function(ctx) got.state, got.lost, got.held = ctx.S.state, ctx.S._moveWatch.lost, held() end },
      })
      expect(got.first).toBe("tumble pulling")
      expect(got.state).toBe("idle")
      expect(got.lost).toBe("our icewall blocks the tumble")
      expect(got.held).toBe("nil nil")
    end
  end)

  it("a tumble in flight keeps its tactic and its attack hold", function()
    local got = {}
    world(3, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(false); pull(ctx, true)
        ctx.S.wallRaised = {}
        ctx.S.onTumbleStart("south")
        fire(LEGS, BOTH)
        got.state, got.esc = ctx.S.state, ataxiaTemp.escapeMode
      end },
    })
    expect(got.state).toBe("pulling")
    expect(got.esc).toBeTrue()
  end)
end)

-- A prompt every 0.5 s from `from` to `to`, all at `hp` of 20000 (or the health `hp(t)` gives).
local function prompts(from, to, hp, out)
  out = out or {}
  for t = from, to, 0.5 do out[#out + 1] = { t, { hp = type(hp) == "function" and hp(t) or hp, bal = 1, eq = 1 } } end
  return out
end
-- The game refuses every jump of ours 0.1 s after it is queued, until `done.over` is set.
local function refuseJumps(ctx, trigger, text)
  local done, seen = {}, #ctx.rec.sends
  local function look()
    if done.over then return end
    for i = seen + 1, #ctx.rec.sends do
      local r = ctx.rec.sends[i]
      if r.move and (r.move:find("leap ", 1, true) or r.move:find("mountjump ", 1, true)) then
        tempTimer(0.1, function() if not done.over then fire(trigger, text) end end)
      end
    end
    seen = #ctx.rec.sends
    tempTimer(0.05, look)
  end
  look()
  return done
end
local ONE_DOOR = { { 100, nil, { "north" } }, { 200, "north", { "south" } } }

describe("the readers of a refused way back, and every wait that had no end (second review, 2026-12-21)", function()
  it("dying behind our own wall: the refused leap is no route, the last stand may start, and the leap comes back", function()
    local got = {}
    local rec = world(12, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); fire(HAM, NO); got.game = refuseJumps(ctx, HAM, NO) end },
      { 4.2, function(ctx)
        got.dying, got.shut, got.last = ctx.S._dyingFast(), ctx.S._jumpRefused(), ctx.S._escapeLastResort()
        got.ready, got.wanted = ctx.S._escapeRouteReady(), ataxiaBasher_lastStandWanted(14)
        local rollHide = mnemRollHide
        mnemRollHide = true                                  -- only for this question
        got.panic, got.panicWhy = ctx.S.panicTumbleReady(14, true)
        mnemRollHide = rollHide
        ctx.S.icyRooms[200] = true
        got.ice = ctx.S._backDir()
        ctx.S.icyRooms[200] = nil
      end },
      { 6.2, function(ctx) got.game.over = true; fire(HAM, FADE); got.after, got.back = ctx.S._escapeRouteReady(), ctx.S._backDir() end },
    }, 200, { walked = ONE_DOOR, basher = { lastStand = true },
              vits = prompts(1.5, 11, function(t) return math.max(2800, 20000 - math.max(0, t - 1) * 7000) end) })
    expect(got.dying).toBeTrue()
    expect(got.shut).toBeTrue()
    expect(got.last).toBeNil()
    expect(got.ready).toBeFalse()
    expect(got.wanted).toBeTrue()
    expect(got.panicWhy).toBe(nil)
    expect(got.panic).toBe("s")                             -- a panic TUMBLES, whatever wall stands there: as before
    expect(got.ice).toBe("s")                               -- on ice the move is a tumble, and that crosses the wall
    expect(bodies(rec, 1.4, 6.1)).toBe("")
    expect(got.after).toBeTrue()
    expect(got.back).toBe("s")
    expect(bodies(rec, 6.2, 11):find("stand/leap s", 1, true) ~= nil).toBeTrue()
  end)

  it("low health with a cleared room next door: the escape takes it at once", function()
    local got = {}
    local rec = world(4, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); fire(HAM, NO) end },
      { 1.9, function(ctx) got.back, got.swap, got.dying = ctx.S._backDir(), ctx.S._leftAliveSwapDoor(), ctx.S._dyingFast() end },
    }, 200, { walked = { { 100, nil, { "north" } }, { 200, "north", { "south", "east" } }, { 300, "east", { "west" } },
                         { 200, "west", { "south", "east" } }, { 100, "south", { "north" } }, { 200, "north", { "south", "east" } } },
              vits = { { 2, { hp = 6800, bal = 1, eq = 1 } } } })
    expect(got.dying).toBeFalse()
    expect(got.back).toBeNil()
    expect(got.swap).toBe("e")
    expect(bodies(rec, 1.95, 2.5)).toBe("stand/e")           -- the walk on a hurt leg (S._hurtWalks, v4.7.860)
  end)

  it("bound for longer than the park lasts: the pull and the way back in end, and the room decides again", function()
    for _, c in ipairs({ { 200, pull, "pulling" }, { 100, reenter, "reenter" } }) do
      local got = {}
      local rec = world(40, {
        { 1, function(ctx) ataxiaBasher_mountedSet(false); c[2](ctx, true) end },
        { 1.3, function(ctx) ataxia.afflictions.webbed = true; ctx.S.onMoveRefusedBound() end },
        { 11, function(ctx) got.mid, got.parked = ctx.S.state, ctx.S._pendingFree ~= nil end },
        { 13.6, function(ctx) got.state, got.held = ctx.S.state, held() end },
        { 15, function(ctx) ataxia.afflictions.webbed = nil; ctx.S.reset("the test's room is cleared"); denizens({}); raiseEvent("targets updated") end },
      }, c[1], { vits = prompts(2, 14, 20000) })
      expect(got.mid).toBe(c[3])
      expect(got.parked).toBeTrue()
      expect(got.state).toBe("idle")
      expect(got.held).toBe("nil nil")
      expect(bodies(rec, 1.3, 13.4)).toBe("")
    end
  end)

  it("free again before the park ends: the move is sent again, once, as before", function()
    local rec = world(8, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true) end },
      { 1.3, function(ctx) ataxia.afflictions.webbed = true; ctx.S.onMoveRefusedBound() end },
      { 6.1, function() ataxia.afflictions.webbed = nil end },
    }, 200, { vits = prompts(2, 6.5, 20000) })
    expect(bodies(rec, 1.3, 7)).toBe("stand/leap s")
  end)

  it("a tumble that fails for the third time with the explorer's timer spent ends the pull", function()
    local got = {}
    world(20, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = {}; fire(HAM, NO) end },
      { 1.5, function(ctx) ctx.S.onTumbleStart("south") end },
      { 4, function(ctx) ctx.S.onTumbleCanceled() end },
      { 8, function(ctx) ctx.S.onTumbleCanceled() end },
      { 10.9, function(ctx) got.before, got.moving = ctx.S.state, ctx.M.explore.moving end },
      { 11, function(ctx) ctx.S.onTumbleCanceled(); got.state, got.held, got.dir = ctx.S.state, held(), ataxiaTemp.tumbleDir end },
    })
    expect(got.before).toBe("pulling")
    expect(got.moving).toBeFalse()
    expect(got.dir).toBeNil()
    expect(got.state).toBe("idle")
    expect(got.held).toBe("nil nil")
  end)

  it("a tumble that has just landed is no lost move: the room's own message may still be on its way", function()
    local got = {}
    world(6, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = {}; fire(HAM, NO)
        ctx.S.onTumbleStart("south"); ctx.S.onTumbleDone(); ctx.M._disarmMove(); ctx.S._stopMoveWatch("tumbling")
        got.now = ctx.S._endUncarried()
        got.state = ctx.S.state
      end },
      { 2.6, function(ctx) got.later = ctx.S._endUncarried(); got.end_ = ctx.S.state end },
    })
    expect(got.now).toBeFalse()
    expect(got.state).toBe("pulling")
    expect(got.later).toBeTrue()
    expect(got.end_).toBe("idle")
  end)

  it("the player's ESCAPE waits out the hamstring, attacks held, and then leaves", function()
    local got = {}
    local rec = world(9, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); denizens(GUARDS); ctx.S.wallRaised = { [200] = "south" }
        ctx.M.explore.fromRoom, ctx.M.explore.fromDir = 100, "north"
        got.pressed = ctx.S.playerOut(); fire(HAM, NO) end },
      { 3, function(ctx) got.stage = (ataxiaTemp.mnemOut or {}).stage; got.waits = ataxia_playerOutWaits() end },
      { 6.1, function() fire(HAM, FADE) end },
    }, 200, { vits = prompts(1.5, 8, 16000) })
    expect(got.pressed).toBeTrue()
    expect(got.stage).toBe("leaving")
    expect(tostring(got.waits):find("our icewall stands on the way back", 1, true) ~= nil).toBeTrue()
    expect(bodies(rec, 1.05, 6)).toBe("")
    expect(bodies(rec, 6.1, 7)).toBe("stand/leap s")
  end)

  it("the ESCAPE's wait for the wall ends too: after its 10 s it says so and the basher fights", function()
    local got = {}
    local rec = world(14, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); fire(HAM, NO); got.pressed = ctx.S.playerOut() end },
      { 10.5, function(ctx) ataxiaTemp.swarmHamRefused = { at = getEpoch(), verb = "leap" }; got.on = ataxiaTemp.mnemOut ~= nil end },
      { 12, function() got.order, got.waits = ataxiaTemp.mnemOut, ataxia_playerOutWaits() end },
    }, 200, { vits = prompts(1.5, 13, 16000) })
    expect(got.pressed).toBeTrue()
    expect(got.on).toBeTrue()
    expect(got.order).toBeNil()
    expect(got.waits).toBeNil()
    expect(bodies(rec, 1.05, 13)).toBe("")
  end)

  it("mounted, both legs out, our wall on the door: one more mountjump, then the tactic ends; a mend brings it back", function()
    local got = {}
    local rec = world(9, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(true); pull(ctx, true)
        ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = true, true
        fire(LEGS, BOTH)
        got.game = refuseJumps(ctx, LEGS, BOTH)
      end },
      { 5, function(ctx) got.state, got.held, got.back = ctx.S.state, held(), ctx.S._backDir(); got.game.over = true end },
      { 6, function(ctx)
        ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = nil, nil
        ctx.S._legMendSeen()
        got.again = ctx.S._backDir()
      end },
    }, 200, { vits = prompts(1.5, 5, 20000) })
    expect(bodies(rec, 0, 5)).toBe("stand/mountjump s | stand/mountjump s")
    expect(got.state).toBe("idle")
    expect(got.held).toBe("nil nil")
    expect(got.back).toBeNil()
    expect(got.again).toBe("s")
  end)

  -- The escape of the review's replay: on foot, `tumble s` cancelled twice, then webbed while the second re-send waits in the queue.
  local function webbedEscape(steps, stop, healthy, enter)
    local got = {}
    local all = {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = {}; fire(HAM, NO)
        ctx.S._escaping = not healthy or nil
      end },
      { 1.6, function(ctx) ctx.S.onTumbleStart("south") end },
      { 4, function(ctx) ctx.S.onTumbleCanceled() end },
      { 4.1, function(ctx) ctx.S.onTumbleStart("south") end },
      { 6.5, function(ctx) ctx.S.onTumbleCanceled(); ataxia.afflictions.webbed = true end },
      { 11.7, function(ctx) got.handed, got.locked, got.esc = ctx.S.state, ctx.S.moveLocked(), ctx.S._escaping end },
    }
    for _, s in ipairs(steps(got)) do all[#all + 1] = s end
    local rec = world(stop, all, 200, { vits = prompts(7, stop - 0.5, healthy and 20000 or 3200), enter = enter })
    return got, rec
  end

  it("webbed at the hand back: the tumble still in the queue keeps the escape, and it heals where it lands", function()
    local got, rec = webbedEscape(function(got) return {
      { 12.2, function() ataxia.afflictions.webbed = nil end },
      { 12.3, function(ctx) got.waits = ctx.S.state; ctx.S.onTumbleStart("south") end },
      { 16.2, function(ctx) got.before = ctx.S.state; ctx.S.onTumbleDone() end },
      { 18, function(ctx) got.landed, got.room = ctx.S.state, ctx.MAP.current end },
    } end, 22, false, { 16.3, 100, "south", { "north" } })
    expect(got.handed).toBe("pulling")
    expect(got.locked).toBeFalse()
    expect(got.esc).toBeTrue()
    expect(got.waits).toBe("pulling")
    expect(got.before).toBe("pulling")
    expect(got.room).toBe(100)
    expect(got.landed == "funnel" or got.landed == "recovering").toBeTrue()
    expect(bodies(rec, 16.3, 22):find(" n", 1, true)).toBeNil()   -- never back into the swarm at 16%
  end)

  it("a queued tumble that never begins ends too: 5 s free, or 12 s bound and then out of the queue", function()
    for _, free in ipairs({ true, false }) do
      local got, rec = webbedEscape(function(got) return {
        { 12.2, function() if free then ataxia.afflictions.webbed = nil end end },
        { 16.5, function(ctx)
          got.mid = ctx.S.state
          local real = ctx.S._moveCannotGo
          ctx.S._moveCannotGo = function(...) real(...); got.end_ = got.end_ or ctx.S.state; end
        end },
        { free and 18.2 or 24.3, function(ctx) got.held = ctx.S._tumbleLeft end },
      } end, 25, true)
      expect(got.handed).toBe("pulling")
      expect(got.mid).toBe("pulling")
      expect(got.end_).toBe("idle")
      expect(got.held).toBeNil()
      local cleared = 0
      for _, s in ipairs(rec.sends) do if s.cmd == "clearqueue free" then cleared = cleared + 1 end end
      expect(cleared).toBe(free and 0 or 1)
    end
  end)

  it("both legs out and tangled twice: the tumble needs no legs, so it goes again when we are free", function()
    local got = {}
    local rec = world(7, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = {}
        ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = true, true
        fire(LEGS, BOTH)
      end },
      { 1.7, function() ataxia.afflictions.webbed = true; fire(TANGLED, TIED) end },
      { 3.2, function() ataxia.afflictions.webbed = nil end },
      { 3.8, function() ataxia.afflictions.webbed = true; fire(TANGLED, TIED) end },
      { 3.9, function(ctx) got.state, got.lost = ctx.S.state, (ctx.S._moveWatch or {}).lost end },
      { 4.2, function() ataxia.afflictions.webbed = nil end },
    }, 200, { vits = prompts(1.5, 6, 20000) })
    expect(got.state).toBe("pulling")
    expect(got.lost).toBeNil()
    expect(bodies(rec, 3.4, 3.7)).toBe("stand/tumble s")
    expect(bodies(rec, 4.2, 4.7)).toBe("stand/tumble s")
  end)

  it("a web's refusal between two leg refusals does not start the count again", function()
    local got = {}
    local rec = world(7, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(true); pull(ctx, true)
        ataxia.afflictions.brokenleftleg, ataxia.afflictions.brokenrightleg = true, true
        fire(LEGS, BOTH)
      end },
      { 2.1, function() fire(TANGLED, TIED) end },
      { 3.1, function(ctx) fire(LEGS, BOTH); got.state, got.lost = ctx.S.state, ctx.S._moveWatch.lost end },
    }, 200, { vits = prompts(1.5, 6, 20000) })
    expect(bodies(rec, 0, 3)).toBe("stand/mountjump s | stand/mountjump s | stand/mountjump s")
    expect(got.state).toBe("idle")
    expect(got.lost).toBe("the game refused the mountjump twice on two hurt legs")
  end)

  it("no prompt at all: the queued tumble's wait still ends by its own timer", function()
    local got = {}
    world(30, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.S.wallRaised = {}; fire(HAM, NO); ctx.S.onTumbleStart("south") end },
      { 2, function(ctx) ctx.S.onTumbleCanceled(); ctx.S.onTumbleCanceled(); ataxia.afflictions.webbed = true end },
      { 7.2, function(ctx)
        got.handed, got.left = ctx.S.state, ctx.S._tumbleLeft ~= nil
        ctx.M._disarmMove()                                  -- the explorer's own timer is spent
        local real = ctx.S._moveCannotGo
        ctx.S._moveCannotGo = function(...) real(...); got.ended = getEpoch() - H.BASE - H.secs("10:00:00.000") end
      end },
    })
    expect(got.handed).toBe("pulling")
    expect(got.left).toBeTrue()
    expect(got.ended ~= nil and got.ended < 19.5).toBeTrue()
  end)

  it("the leg trigger drops the explorer's timer under a move it does not park: the watch's end ends the tactic", function()
    local got = {}
    world(20, {
      { 1, function(ctx) ataxiaBasher_mountedSet(false); pull(ctx, true); ctx.M._disarmMove(); ataxia.afflictions.stun = true end },
      { 12, function(ctx) got.mid = ctx.S.state end },
      { 13.6, function(ctx) got.state, got.watch, got.held = ctx.S.state, ctx.S._moveWatch, held() end },
    })
    expect(got.mid).toBe("pulling")
    expect(got.watch).toBeNil()
    expect(got.state).toBe("idle")
    expect(got.held).toBe("nil nil")
  end)

  it("each carrier keeps the tactic; with none left the explorer's own tick ends it", function()
    local got = {}
    world(4, {
      { 1, function(ctx)
        local S, M = ctx.S, ctx.M
        ataxiaBasher_mountedSet(false); pull(ctx, true)
        got.timer = S._endUncarried()
        M._disarmMove(); got.watch = S._endUncarried()
        S._stopMoveWatch("the test"); S._pendingFree = { dir = "s", room = 200, at = getEpoch() }; got.parked = S._endUncarried()
        S._pendingFree = nil; ataxiaTemp.swarmPullDir = "s"; got.swing = S._endUncarried()
        ataxiaTemp.swarmPullDir = nil; ataxiaTemp.tumbleDir = "south"; got.tumble = S._endUncarried()
        ataxiaTemp.tumbleDir = nil
        got.state = S.state
        got.tick, got.after = S.onTick(), S.state
      end },
    })
    for _, k in ipairs({ "timer", "watch", "parked", "swing", "tumble" }) do expect(got[k]).toBeFalse() end
    expect(got.state).toBe("pulling")
    expect(got.tick).toBeTrue()
    expect(got.after).toBe("idle")
    world(3, {
      { 1, function(ctx)
        ataxiaBasher_mountedSet(false); reenter(ctx)
        ctx.M._disarmMove(); ctx.S._stopMoveWatch("the test")
        got.inState, got.inTick, got.inAfter = ctx.S.state, ctx.S.onTick(), ctx.S.state
      end },
    }, 100)
    expect(got.inState).toBe("reenter")
    expect(got.inTick).toBeTrue()
    expect(got.inAfter).toBe("idle")
  end)
end)
