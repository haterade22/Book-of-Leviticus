-- Review of 5b5c7d58 (2026-12-14), shown by probe: the sweep walked into an unexplored room at 14% health. A pull from 65505
-- landed in 62945 and three followed; one attack took 3000; at 2400 of 17375 the lethal hit lifted the spent retreat, so the
-- low-health branch of S.onTick ran, and its `return false` (the cooldown, or "the swarm follows every retreat") gave the
-- tick to the explorer 0.15 s after the last follower died: "glance south", then "stand/s". The real 004, 008 and 009 run
-- (replay/harness.lua); the explorer's route is the real one.
local H = dofile("src_new/tests/replay/harness.lua")
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
end
local THREE = { [384423] = "an errant magma elemental", [384424] = "an errant magma elemental", [384425] = "an errant magma elemental" }

-- o: indoors, fire, stays (the last follower does not die), comes (a denizen walks in at 13:23:03), never (no health back),
-- silent (the low health comes with no prompt), cool (the emergency clock runs when the follower dies; else it is over).
local function run(o)
  local det = o.indoors and { "indoors" } or {}
  local out = { states = {} }
  local function look(name) return function(ctx) out[name] = { state = ctx.S.state, hold = ataxiaTemp.swarmHold, spent = ctx.S._spentRefuses() } end end
  local t = {
    { at = "13:22:56.000", den = THREE },
    { at = "13:22:56.100", why = "the pull landed in 62945 and three followed", pin = function(ctx)
      local S, M = ctx.S, ctx.M
      gmcp.Room.Info.details = det
      M._quiet = M._quiet or function() return true end
      if o.fire then M.onAblazeBurn() end
      S.state, S.mode, S.swarmRoom, S.funnelRoom = "funnel", "pull", 65505, 62945
      S.backShort, S.backLong, S.fwdShort, S.funnelAt = "sw", "southwest", "ne", getEpoch()
      S.retreatSpentAt, S.pursuedAt, S.peakFollowers, S.announcedFollow = getEpoch(), getEpoch(), 3, true
      M.explore.fromRoom, M.explore.fromDir = 65505, "southwest"
      M.explore.moving, M.explore.settling = false, false
    end },
    { at = "13:22:58.000", den = { [384425] = THREE[384425] } },
    { at = "13:22:58.100", vit = { hp = 5400, bal = 0, eq = 1 }, hit = { 3000, "fire" } },
    { at = "13:22:59.000", vit = { hp = 2400, bal = 0, eq = 1 } },
    { at = "13:22:59.050", why = "the exemption holds", pin = look("before") },
    { at = "13:22:59.060", pin = function(ctx) ctx.S._lastEmergencyAt = o.cool and getEpoch() or nil end, why = "the emergency clock" },
  }
  if o.silent then
    -- Outdoors with no fire S.onVitals hovers on the first low prompt. Here the tick sees the low health first.
    t[4] = { at = "13:22:58.100", hit = { 3000, "fire" } }
    t[5] = { at = "13:22:59.000", why = "2400 health, no prompt yet", pin = function()
      ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 2400, 13, "2400"
    end }
  end
  if not o.stays then t[#t + 1] = { at = "13:22:59.400", den = {} } end
  t[#t + 1] = { at = "13:22:59.550", tick = true, why = "the probe's tick" }
  t[#t + 1] = { at = "13:22:59.600", why = "after the tick", pin = look("after") }
  if o.comes then t[#t + 1] = { at = "13:23:03.000", den = { [384430] = "an errant magma elemental" } } end
  t[#t + 1] = { at = "13:23:04.500", why = "later", pin = look("later") }
  if not o.never then t[#t + 1] = { at = "13:23:08.000", vit = { hp = 17300, bal = 1, eq = 1 } } end
  local rec = H.run({
    load = LOAD, start = "13:22:55.000", stop = o.stop or "13:23:25.000", timeline = t,
    init = { class = "Serpent", ripple = 38, maxhp = 17375, room = 62945, indoors = o.indoors, explore = true,
             basher = { enabled = true, manual = true }, swarm = { enabled = true, threshold = 3, kite = false } },
    walked = { { 57688, nil, { "northeast", "north" } }, { 65505, "northeast", { "southwest", "west", "northwest" } },
               { 62945, "southwest", { "northeast", "south" } } },
    properties = { { name = "end", at = o.stop or "13:23:24.900", check = function(_, ctx) look("last")(ctx); return true, "" end } },
  })
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  return out, rec
end
-- The sweep's own steps: a glance, or a step into south or northeast.
local function steps(rec, from, to)
  local at = {}
  for _, x in ipairs(H.between(rec, from, to)) do
    if x.cmd:find("^glance ") or x.cmd:find("^setalias lvmove ") then at[#at + 1] = H.stamp(x.t) .. " " .. x.cmd end
  end
  return at
end
local function quiet(o)
  local out, rec = run(o)
  expect(out.before.state).toBe("funnel")
  expect(out.before.spent).toBeFalse() -- the lethal hit lifted the spent retreat: the branch runs
  local early = steps(rec, "13:22:59.100", "13:23:07.999")
  if #early > 0 then error("a step at 14% health: " .. table.concat(early, "; "), 0) end
  expect(out.after.state).toBe("recovering")
  expect(#H.rows(rec, "13:22:59.500", "13:22:59.600", "swarm", "nobody is here")).toBe(1)
  -- Healed: the recovery ends and the sweep goes on.
  expect(out.last.state ~= "recovering").toBeTrue()
  expect(#steps(rec, "13:23:08.000", "13:23:24.900") > 0).toBeTrue()
end

describe("A quiet funnel room heals at low health; the sweep does not walk on (review of 5b5c7d58)", function()
  it("outdoors with fire, after the cooldown and inside it", function()
    quiet({ fire = true })
    quiet({ fire = true, cool = true })
  end)
  it("indoors with no fire, after the cooldown and inside it", function()
    quiet({ indoors = true })
    quiet({ indoors = true, cool = true })
  end)
  it("outdoors with no fire: the hover goes first, and inside the cooldown we heal on the ground", function()
    local out, rec = run({ silent = true })
    expect(out.before.state).toBe("funnel")
    expect(out.after.state).toBe("recovering")
    expect(#H.rows(rec, "13:22:59.500", "13:22:59.600", "swarm", "flying to recover")).toBe(1)
    quiet({ cool = true, silent = true })
  end)
  it("the recovery hands back when a denizen comes, and ends at its cap when the health never comes", function()
    local out = run({ indoors = true, comes = true })
    expect(out.after.state).toBe("recovering")
    expect(out.later.state ~= "recovering").toBeTrue()
    out = run({ indoors = true, never = true, stop = "13:24:10.000" })
    expect(out.later.state).toBe("recovering")
    local _, rec = run({ indoors = true, never = true, stop = "13:24:10.000" })
    expect(#H.rows(rec, "13:23:58.000", "13:24:06.000", "swarm", "recover cap hit") > 0).toBeTrue()
  end)
  it("another room's denizen list is no 'nobody here': the tick waits for this room's list", function()
    local out
    local _, rec = run({ indoors = true, stop = "13:22:59.300" })
    expect(#steps(rec, "13:22:59.100", nil)).toBe(0)
    H.run({ load = LOAD, start = "13:22:55.000", stop = "13:22:56.500",
      init = { class = "Serpent", ripple = 38, maxhp = 17375, room = 62945, indoors = true, explore = true,
               basher = { enabled = true, manual = true }, swarm = { enabled = true, threshold = 3 } },
      walked = { { 65505, nil, { "southwest" } }, { 62945, "southwest", { "northeast", "south" } } },
      timeline = { { at = "13:22:56.000", why = "landed; the list is still 65505's", pin = function(ctx)
        local S = ctx.S
        S.state, S.mode, S.swarmRoom, S.funnelRoom, S.funnelAt = "funnel", "pull", 65505, 62945, getEpoch()
        ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 2400, 13, "2400"
        ataxia.denizensHere, ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = {}, 65505, getEpoch() - 5
        out = { S.onTick(), S.state }
        ataxiaTemp.denizensRoom, ataxiaTemp.denizensRoomAt = 62945, getEpoch()
        S.onTick()
        out[3] = S.state
      end } }, properties = {} })
    expect(out[1]).toBeTrue()
    expect(out[2]).toBe("funnel")
    expect(out[3]).toBe("recovering")
  end)

  -- THE OPPOSITE CASE: a denizen is here. Nothing of this acts: the fight goes on as before.
  it("a follower still lives: no recovery, no hold, and the refusal of the retreat as before", function()
    for _, o in ipairs({ { fire = true, stays = true, stop = "13:23:02.000" }, { indoors = true, stays = true, stop = "13:23:02.000" } }) do
      local out, rec = run(o)
      expect(out.after.state).toBe("funnel")
      expect(out.after.hold).toBeNil()
      expect(#H.rows(rec, nil, nil, "swarm", "nobody is here")).toBe(0)
    end
  end)
end)
