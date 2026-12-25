-- Death 2026-12-10_132522 (ripple 38: Airborne, Blazing, Venomous): at 13:25:12.323 a fly-kite started in a room that burned,
-- and at 12.380 it was a recovery hover at 27%, with the fly still in the queue: every attack held on the ground for 4.6 s.
-- Airborne has its own rule (S._canFly, test_mnemosyne.lua). Here: the same fight with no Airborne affix. THE RULE (the PM's
-- ruling, 2026-12-14): a fly-kite does not START in a room that burns; one that already flies is not touched. The real 004
-- (the burn line), 008 and 009 run on the log's times (replay/harness.lua).
local H = dofile("src_new/tests/replay/harness.lua")
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
end
local ELEM = { [63197] = "an unbound magma elemental", [63198] = "a bubbling magma slime", [63199] = "a bubbling magma slime" }

-- `burns`: the inferno's line at 13:25:07.7 (every 5 s: 12.771 in the log), or its time. `open`: the retreat is not spent.
local function run(o)
  local out = {}
  local scn = {
    load = LOAD, start = "13:24:59.500", stop = "13:25:13.000",
    init = { class = "Serpent", ripple = 38, maxhp = 17179, room = 65504, explore = o.explore ~= false, affixes = o.affixes,
             basher = { enabled = true, manual = true }, swarm = { enabled = true, threshold = 3, kite = true } },
    walked = { { 65400, nil, { "north" } }, { 65504, "north", { "south", "north" } }, { 65505, "north", { "south", "east" } } },
    timeline = {
      { at = "13:25:01.000", den = ELEM },
      { at = type(o.burns) == "string" and o.burns or "13:25:07.771", why = "The roaring inferno engulfs you (trigger 049)", pin = function(ctx)
        ctx.M._quiet = ctx.M._quiet or function() return true end -- 002 (the reporter), not loaded here
        if o.burns then ctx.M.onAblazeBurn() end
      end },
      { at = "13:25:12.320", vit = { hp = 12000, bal = 0, eq = 1 } },
      { at = "13:25:12.323", why = "the pull landed and three followed: the fly-kite", pin = function(ctx)
        local S = ctx.S
        S.state, S.mode, S.funnelRoom, S.swarmRoom = "funnel", "pull", 65505, 65504
        S.backShort, S.fwdShort, S.funnelAt = "s", "n", getEpoch()
        if not o.open then S.retreatSpentAt = getEpoch() end
        if o.flies then S.flying = true end -- the kite was up before the room burned
        S.onTick()
        out.kite, out.kiteState = S.flying, S.state
        S._dyingFastAt, S._lastEmergencyAt = nil, nil
      end },
      { at = "13:25:12.380", why = "27%: the disengage of the live log", pin = function(ctx)
        ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 4804, 27, "4804"
        if o.up then ctx.S.flightConfirmed = true end
        out.ok, out.why = ctx.S.disengage("incoming damage")
        out.state, out.flying, out.hold = ctx.S.state, ctx.S.flying, ataxiaTemp.swarmHold
        out.stamp = ctx.S._lastDisengageAt
      end },
    },
    properties = {},
  }
  -- The cleared room the kite could walk to: the sweep came through it (65400), beside the kite's room.
  local rec = H.run(scn)
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  return out, rec
end

local function flySends(rec)
  local n = 0
  for _, x in ipairs(rec.sends) do if x.cmd:find("fly", 1, true) then n = n + 1 end end
  return n
end

describe("A fly-kite does not start in a burning room (death 2026-12-10 13:25)", function()
  it("the room is held on the ground, with the reason, and nothing waits for a flight", function()
    local o, rec = run({ burns = true })
    expect(o.kite).toBeNil()
    expect(o.kiteState).toBe("funnel")
    expect(flySends(rec)).toBe(0)
    expect(#H.rows(rec, nil, nil, "swarm", "holding this room (no fly-kite: the room is ablaze (the air burns))")).toBe(1)
    expect(o.ok).toBeFalse() -- the retreat is spent: the disengage says so, and the fight goes on
    expect(o.hold).toBeNil()
    expect(#H.rows(rec, nil, nil, "swarm", "staying airborne to recover")).toBe(0)
  end)

  -- 2026-12-24: under Blazing the recovery hover goes (test_hover_affix_fire_2026_12_24.lua); the kite still does not start.
  it("Blazing, every room burns: still no fly-kite, with the same words", function()
    local o, rec = run({ burns = true, affixes = { "Blazing", "Venomous" } })
    expect(o.kite).toBeNil()
    expect(o.kiteState).toBe("funnel")
    expect(#H.rows(rec, nil, nil, "swarm", "FLY-KITE")).toBe(0)
    expect(#H.rows(rec, nil, nil, "swarm", "holding this room (no fly-kite: the room is ablaze (the air burns))")).toBe(1)
    expect(o.ok).toBeTrue() -- the hover needs no retreat, so the disengage at 27% goes up
    expect(o.state).toBe("recovering")
    expect(flySends(rec)).toBe(1)
  end)

  it("Blazing, and no burn line for 12.7 s (in the air only the smoke's line comes): the ground burns all the same, no fly-kite", function()
    local o, rec = run({ burns = "13:24:59.600", affixes = { "Blazing", "Venomous" } })
    expect(o.kite).toBeNil()
    expect(#H.rows(rec, nil, nil, "swarm", "holding this room (no fly-kite: the room is ablaze (the air burns))")).toBe(1)
    local p = run({ burns = "13:24:59.600" }) -- one burning room: 12 s without the line, so we are out of it, and the kite starts
    expect(p.kite).toBeTrue()
  end)

  it("with a way out the low health takes the ground path", function()
    local o, rec = run({ burns = true, open = true })
    expect(o.kite).toBeNil()
    expect(o.ok).toBeTrue()
    expect(o.state).toBe("pulling")
    expect(flySends(rec)).toBe(0)
    expect(#H.moves(rec, "13:25:12.379", "13:25:12.400") > 0).toBeTrue()
  end)

  -- THE OPPOSITE CASES.
  it("no fire: the kite starts, and at low health it is the recovery hover, as before", function()
    local o, rec = run({ burns = false })
    expect(o.kite).toBeTrue()
    expect(o.ok).toBeTrue()
    expect(o.state).toBe("recovering")
    -- v4.7.830: the kite's fly waited for balance and we stood on the ground: the recovery is the normal ladder's, which takes off at once.
    expect(#H.rows(rec, nil, nil, "swarm", "staying airborne to recover")).toBe(0)
    expect(#H.rows(rec, nil, nil, "swarm", "flying to recover")).toBe(1)
    expect(flySends(rec)).toBe(2)                                       -- the kite's own, and the recovery's
  end)

  it("a kite that is in the air stays there: no second fly", function()
    local o, rec = run({ burns = false, up = true })
    expect(o.state).toBe("recovering"); expect(flySends(rec)).toBe(1)
    expect(#H.rows(rec, nil, nil, "swarm", "staying airborne to recover")).toBe(1)
  end)

  it("a kite that already flies when the fire is learned is not touched", function()
    local o = run({ burns = true, flies = true, up = true })
    expect(o.kite).toBeTrue()
    expect(o.state).toBe("recovering")
    expect(o.flying).toBeTrue()
  end)

  it("Airborne: today's rule starts no kite at all", function()
    local o = run({ burns = true, affixes = { "Airborne", "Blazing", "Venomous" } })
    expect(o.kite).toBeNil()
    expect(o.flying).toBeNil()
  end)
end)
