-- Death 2026-12-10_132307: the low-health escape sent "ne" seven times in a room whose exits were southwest, west and
-- northwest. The map's record of our way in was wrong (005 MAP._captureSend, fixed in v4.7.669; the death is
-- replay/scenarios/2026-12-10_132307.lua). Here the second question: WHATEVER the map believes, no escape asks for a door
-- that the room's exits line does not name (009 S._doorListed, S._backDir, S._tacticalGo).
local H = dofile("src_new/tests/replay/harness.lua")

-- The state of 13:22:56.974 as v4.7.651 left it: 65505 "reached by southwest", so its walked edge northeast -> 62945.
local function phantom(ctx)
  local MAP, M = ctx.MAP, ctx.M
  MAP.rooms[65505].edges = { northeast = 62945, southwest = 62945 }
  M.explore.fromRoom, M.explore.fromDir = 62945, "southwest"
  MAP._lastArrival = { from = 62945, dir = "southwest", to = 65505, at = getEpoch() }
end
local function run(fn, over)
  local scn = {
    start = "13:22:56.900", stop = "13:23:07.000",
    init = { class = "Serpent", ripple = 38, maxhp = 17375, room = 65505, explore = true, indoors = true,
             basher = { enabled = true, manual = true }, swarm = { enabled = true, threshold = 3 } },
    walked = { { 57688, nil, { "north", "northeast" } }, { 62945, "northeast", { "northeast", "southwest" } },
               { 65505, "northeast", { "southwest", "west", "northwest" } } },
    timeline = {
      { at = "13:22:56.974", den = { [384423] = "an errant magma elemental", [384424] = "an errant magma elemental" } },
      { at = "13:22:59.215", why = "the phantom edge of v4.7.651", pin = function(ctx) phantom(ctx); fn(ctx) end },
    },
    properties = {},
  }
  for k, v in pairs(over or {}) do scn[k] = v end
  local rec = H.run(scn)
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  return rec
end
local function dirs(rec)
  local out = {}
  for _, m in ipairs(H.moves(rec, "13:22:59.200", nil)) do out[#out + 1] = m.body:match("(%a+)$") end
  return out
end

describe("No escape through a door the room does not have (death 2026-12-10 13:23:06)", function()
  it("a phantom way back is refused, and the low-health escape takes a listed door", function()
    local back, dying, ready, noRoute, went
    local rec = run(function(ctx)
      back = ctx.S._backDir()
      ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 4109, 23, "4109"
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
      dying = ctx.S._dyingFast()
      ready, noRoute = ctx.S._escapeRouteReady(), ctx.S._routeWhyNot()
      went = ctx.S._beginEscape("LOW HP (23%) -- retreating to recover")
    end)
    -- Not dying fast: no last resort. The cleared room next door answers (Gemini 5, S._leftAliveSwapDoor).
    expect(dying).toBeFalse()
    expect(ready).toBeTrue()
    expect(noRoute).toBeNil()
    expect(went).toBeTrue()
    expect(back).toBeNil()
    local d = dirs(rec)
    expect(#d > 0).toBeTrue()
    for _, x in ipairs(d) do
      if x ~= "sw" and x ~= "w" and x ~= "nw" then error("a move through " .. x .. ", which 65505 does not have", 0) end
    end
    expect(d[1]).toBe("sw") -- the cleared room, not an unexplored one
    expect(#H.rows(rec, nil, nil, "swarm", "this room has no exit northeast (it has northwest, southwest, west)") > 0).toBeTrue()
  end)

  it("the choke: a stale record that asks S._tacticalGo for ne sends nothing and frees the ladder", function()
    local ok, why, state, hold
    local rec = run(function(ctx)
      local S = ctx.S
      S.state, S.swarmRoom, S.backShort, S._escaping, S._escapeStartedAt = "pulling", 65505, "ne", true, getEpoch()
      ataxiaTemp.swarmHold = true
      ok, why = S._tacticalGo("ne", "test")
      state, hold = S.state, ataxiaTemp.swarmHold
    end)
    expect(ok).toBeFalse()
    expect(why).toBe("this room has no exit northeast (it has northwest, southwest, west)")
    expect(state).toBe("idle")
    expect(hold).toBeNil()
    for _, x in ipairs(dirs(rec)) do expect(x ~= "ne").toBeTrue() end
  end)

  -- Gemini 2 and the second reviewer's probe: at 87% the state "reenter" stood for 108 s, "move pending" on every tick.
  -- Each caller that sets it: the trickle re-entry, the lock retreat's return, the player's ESCAPE return, the entry's re-send.
  local function reenterCase(fn)
    local state, hold, escape, watch, moving, stepped
    local rec = run(function(ctx)
      local S, M = ctx.S, ctx.M
      ataxia.denizensHere = {}
      ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 15116, 87, "15116"
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
      S._mayReturn = function() return true end
      S.swarmRoom, S.funnelRoom, S.fwdShort, S.mode, S.state = 62945, 65505, "ne", "pull", "funnel"
      ataxiaTemp.swarmHold = true
      fn(ctx)
      state, hold, escape, watch, moving = S.state, ataxiaTemp.swarmHold, ataxiaTemp.escapeMode, S._moveWatch, M.explore.moving
      M._nextExploreStep = function() stepped = true; return nil end
    end)
    expect(state).toBe("idle")
    expect(hold).toBeNil()
    expect(escape).toBeNil()
    expect(watch).toBeNil()
    expect(moving).toBeFalse()
    expect(stepped).toBeTrue() -- the explorer's own tick ran after it, and it decides a step
    for _, x in ipairs(dirs(rec)) do expect(x ~= "ne").toBeTrue() end
    return rec
  end
  it("a refused way back in ends the state, and the sweep goes on: the trickle re-entry, plain and over our wall", function()
    reenterCase(function(ctx) expect(ctx.S._beginReenter()).toBeFalse() end)
    reenterCase(function(ctx) ctx.S.mode = "wall"; expect(ctx.S._beginReenter()).toBeFalse() end)
  end)
  it("a refused way back in ends the state: the lock retreat's return", function()
    reenterCase(function(ctx)
      local S = ctx.S
      S.state, S._lockReturn = "idle", { from = 62945, at = getEpoch() }
      S._noteLockTrip = function() end
      S._doorTo = function() return "ne" end
      expect(S._lockGoBack()).toBeFalse()
      expect(S._lockReturn).toBeNil()
    end)
  end)
  it("a refused way back in ends the state and the order says the real reason: the player's ESCAPE", function()
    local rec = reenterCase(function(ctx)
      local S = ctx.S
      S.state = "idle"
      ataxiaTemp.mnemOut = { stage = "healing", from = 62945, at = getEpoch(), ripple = 38 }
      S.outActive = function() return ataxiaTemp.mnemOut end
      S._doorTo = function() return "ne" end
      S._outGoBack()
    end)
    expect(#H.echoes(rec, nil, nil, "not going back in: this room has no exit northeast") > 0).toBeTrue()
    expect(#H.echoes(rec, nil, nil, "costs more than our maximum")).toBe(0)
  end)
  it("a refused way back in ends the state: the hit and run's entry and its re-send", function()
    reenterCase(function(ctx)
      local S = ctx.S
      S.state, S.backShort = "pulling", "sw"
      S._hitRun = { room = 62945, hit = "bite 1", inHit = true }
      S._hitRunResend()
    end)
  end)

  -- Gemini 3: the re-send of three watches dropped the refusal, so the watch went on and the explorer stayed "moving".
  it("a watched move that is refused is lost at once: the step out of a hit and run, with no swing, and of the round", function()
    for _, start in ipairs({ "arrived", "noswing", "round", "tripped" }) do
      local st, lost, moving, hit
      run(function(ctx)
        local S, M = ctx.S, ctx.M
        gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
        S.swarmRoom, S.funnelRoom, S.backShort, S.backLong, S.fwdShort, S.mode = 65505, 62945, "sw", "southwest", "ne", "pull"
        S.state = "pulling"
        if start == "arrived" then
          S._hitRun = { room = 65505, inHit = true, hit = "bite 1" }
          S._hitRunArrived()
        elseif start == "noswing" or start == "tripped" then
          ataxiaTemp.swarmPullDir = "sw"
          S._pullNoSwing("test")
        else
          ataxiaTemp.swarmPullDir = "sw"
          S.decorate("bite 384423", ";", "bite 384423")
        end
        hit = S._moveWatch
        S.backShort = "ne" -- the record of the way out goes wrong under the watch
        if start == "tripped" then
          S.onMoveTripped("the hands of the grave held us")
        else
          hit.sentAt, hit.ableAt = getEpoch() - 3, getEpoch() - 2
          st = S._checkMoveWatch()
        end
        lost, moving = hit.lost, M.explore.moving
      end)
      if start ~= "tripped" and st ~= "lost" then error(start .. ": the watch says " .. tostring(st), 0) end
      expect(tostring(lost)).toContain("this room has no exit northeast")
      expect(moving).toBeFalse()
    end
  end)

  -- Gemini 10: nothing is spent and no room is marked for a move that cannot go.
  it("the SAFE door of a running pull is asked, and a refused door spends no exemption and marks no room", function()
    local safe, went, fled, spent
    run(function(ctx)
      local S = ctx.S
      S.state, S.swarmRoom, S.funnelRoom, S.backShort = "pulling", 65505, 62945, "ne"
      safe = S.safeRoom()
      S.state = "idle"
      S._escapeDoor = function() return "ne", "northeast", "sw", 62945 end
      S._exitRank = function() return 1 end
      S._retreatBlock = function() return nil end
      S._spendExemption = function() spent = true end
      S._fled = nil
      went, fled = S._beginEscape("test"), S._fled
    end)
    expect(safe and safe.dir).toBe("sw") -- the panic's door into the cleared room
    expect(went).toBeFalse()
    expect(spent).toBeNil()
    expect(fled).toBeNil()
  end)

  -- The second reviewer: a list recorded under dementia is invented, also after the cure.
  it("no claim for a room recorded under dementia, after the cure too", function()
    local listed
    run(function(ctx)
      local MAP = ctx.MAP
      MAP.rooms["dr:2,1"] = { num = "dr:2,1", exits = { east = 0 }, edges = { southwest = 62945 }, visited = true }
      MAP.current = "dr:2,1"
      expect(MAP.drActive()).toBeFalse()
      listed = ctx.S._doorListed("sw")
      MAP.current = 65505
    end)
    expect(listed).toBeTrue()
  end)

  -- THE OPPOSITE CASES: a real door goes, and where the exits are no witness nothing is refused.
  it("a listed door, a room with no exits known, and dementia are not refused", function()
    local real, unknown, dement, backReal
    run(function(ctx)
      local S, MAP = ctx.S, ctx.MAP
      real = S._doorListed("sw")
      MAP.rooms[65505].edges = { southwest = 62945 }
      ctx.M.explore.fromDir = "northeast"
      backReal = S._backDir()
      local ex = MAP.rooms[65505].exits
      MAP.rooms[65505].exits = {}
      unknown = S._doorListed("ne")
      MAP.rooms[65505].exits = ex
      local dr = MAP.drActive
      MAP.drActive = function() return true end
      dement = S._doorListed("ne")
      MAP.drActive = dr
    end)
    expect(real).toBeTrue()
    expect(backReal).toBe("sw")
    expect(unknown).toBeTrue()
    expect(dement).toBeTrue()
  end)

  -- The first cause, with the literal sends of 13:22:55.661 (v4.7.669's rule: the alias names its FIRST move).
  it("the in, hit, out alias is read as the way in, and the queue line adds nothing", function()
    local dir
    run(function(ctx)
      ctx.MAP._lastMoveDir = nil
      send("cq all")
      send("setalias lvmove stand/leap ne/secrete camus/bite 384423/stand/leap sw")
      send("queue addclear free lvmove")
      dir = ctx.MAP._lastMoveDir
      ctx.MAP._lastMoveDir = nil
    end)
    expect(dir).toBe("northeast")
  end)
end)
