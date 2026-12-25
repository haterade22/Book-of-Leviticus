-- The hover under the affix Blazing (2026-12-24, board q44). OURS, 2026-12-19, a Bard, ripple 5, Blazing: hamstrung, his escape on foot never
-- started, and two lives went (17:37:54, 17:38:39). The low-health hover was refused in the whole ripple: "the room is ablaze (the air burns)".
-- Between them he was in the air over that fire twice: 34 to 87% health in 7 s, 58 to 95% in 10 s. ONE burning room still refuses the hover, for a door leaves the fire.
-- The real 004 (the burn line), 008, 009, 017 and 018 run on the times of that log (replay/harness.lua).
local H = dofile("src_new/tests/replay/harness.lua")
local LOAD = {}
for _, f in ipairs(H.LOAD) do
  if f == "mnemosyne/005_Ripple_Map.lua" then LOAD[#LOAD + 1] = "mnemosyne/004_Parsers.lua" end
  LOAD[#LOAD + 1] = f
end
local THREE = { [89628] = "a Delosian guard", [87216] = "a Delosian guard", [90001] = "a Delosian guard" }

-- o: affixes, indoors, burns (the inferno's line at 17:35:53.9), ham (hamstrung), ask (a function(ctx, out) after the burn), up (in the air with nobody's flight),
-- quiet (the reporter's own switch).
local function run(o)
  local out = { said = {} }
  local t = {
    { at = "17:35:52.033", den = THREE },
    { at = "17:35:53.880", pin = function(ctx)
      ctx.M._quiet = function() return o.quiet == true end -- 002 (the reporter), not loaded here
      if o.indoors then gmcp.Room.Info.details = { "indoors" } end
      if o.burns ~= false then ctx.M.onAblazeBurn() end
      if o.ask then o.ask(ctx, out) end
    end, why = "The roaring inferno engulfs you (trigger 049)" },
  }
  if o.ham then t[#t + 1] = { at = "17:35:54.042", aff = { hamstrung = true } } end
  if o.up then
    t[#t + 1] = { at = "17:35:54.500", den = {} }
    t[#t + 1] = { at = "17:35:54.600", why = "in the air, and no hover or kite of ours", pin = function(ctx)
      gmcp.Room.Info.name = "Flying above a narrow paved roadway"
      ataxia.vitals.hp, ataxia.vitals.hpp, gmcp.Char.Vitals.hp = 4099, 34, "4099"
      ctx.S.state, ctx.S.flying, ctx.S._lastEmergencyAt = "idle", nil, nil
      ctx.S.onTick()
      out.state, out.flying = ctx.S.state, ctx.S.flying
    end }
  else
    t[#t + 1] = { at = "17:35:55.983", vit = { hp = 4099, bal = 1, eq = 1 } }
    t[#t + 1] = { at = "17:35:55.984", hit = { 753, "physical blunt" } }
    t[#t + 1] = { at = "17:35:56.100", why = "after the prompt", pin = function(ctx) out.state = ctx.S.state end }
  end
  local rec = H.run({
    load = LOAD, start = "17:35:50.000", stop = "17:35:56.200", timeline = t, properties = {},
    init = { class = "Bard", ripple = 5, maxhp = 12057, room = 70996, explore = true, affixes = o.affixes,
             basher = { enabled = true, manual = true }, swarm = { enabled = true, threshold = 9 } },
    walked = { { 70990, nil, { "north" } }, { 70996, "north", { "south", "north" } }, { 70997, "north", { "south", "west" } } },
  })
  if #rec.errors > 0 then error(table.concat(rec.errors, "\n"), 0) end
  return out, rec
end
local function flies(rec) return #H.rows(rec, nil, nil, "swarm", "flying to recover") end
local function sent(rec, what)
  local n = 0
  for _, x in ipairs(rec.sends) do if x.cmd:find(what, 1, true) then n = n + 1 end end
  return n
end
local function onFoot(rec) return sent(rec, "stand/backflip s") end

describe("The hover under the affix Blazing (2026-12-19 17:35:55, a Bard)", function()
  it("Blazing: every room burns, so at low health we fly up to heal", function()
    local o, rec = run({ affixes = { "Blazing" } })
    expect(o.state).toBe("recovering")
    expect(flies(rec)).toBe(1)
    expect(sent(rec, "stand/fly")).toBe(1)
    expect(onFoot(rec)).toBe(0)
  end)

  it("hamstrung too: the case of the two deaths", function()
    local o, rec = run({ affixes = { "Blazing" }, ham = true })
    expect(o.state).toBe("recovering")
    expect(sent(rec, "stand/fly")).toBe(1)
    expect(sent(rec, "tumble")).toBe(0); expect(sent(rec, "backflip")).toBe(0)
  end)

  it("in the air at low health with nobody's flight: it goes on as a hover, no landing into the fight", function()
    local o, rec = run({ affixes = { "Blazing" }, up = true })
    expect(o.state).toBe("recovering")
    expect(o.flying).toBeTrue()
    expect(#H.rows(rec, nil, nil, "swarm", "airborne with no hover or kite running")).toBe(0)
  end)

  -- THE OPPOSITE CASES.
  it("one burning room, no affix of fire: the way out is on foot, as before", function()
    local o, rec = run({ affixes = { "Famine" } })
    expect(o.state).toBe("pulling")
    expect(flies(rec)).toBe(0)
    expect(onFoot(rec)).toBe(1)
    local up, rec2 = run({ affixes = { "Famine" }, up = true })
    expect(up.state).toBe("idle")
    expect(#H.rows(rec2, nil, nil, "swarm", "airborne with no hover or kite running")).toBe(1)
  end)

  it("Volcanic: a fall costs health there and its smoke is not measured, so on foot as before", function()
    local _, rec = run({ affixes = { "Famine", "Volcanic" } })
    expect(flies(rec)).toBe(0)
    expect(onFoot(rec)).toBe(1)
    expect(#H.echoes(rec, nil, nil, "hover-healing is off until we leave.")).toBe(1)
  end)

  it("Blazing with an affix that takes the sky away, or indoors: on foot", function()
    for _, a in ipairs({ "Airborne", "Torrential" }) do
      local _, rec = run({ affixes = { "Blazing", a } })
      expect(flies(rec)).toBe(0)
      expect(onFoot(rec)).toBe(1)
    end
    local _, rec = run({ affixes = { "Blazing" }, indoors = true })
    expect(flies(rec)).toBe(0)
    expect(onFoot(rec)).toBe(1)
  end)

  it("the answers: the hover, its reason, and the Magi's kite agree", function()
    local function ask(ctx, out)
      local S = ctx.S
      out.can, out.why = S._canHover(true)
      out.fire, out.kite = S._overFire(), ctx.M.magiKite.flyWhyNot({})
    end
    local a = run({ affixes = { "Blazing" }, ask = ask })
    expect(a.can).toBeTrue(); expect(a.why).toBeNil(); expect(a.kite).toBeNil()
    expect(a.fire).toBe("the room is ablaze (the air burns)") -- the fire is still known: no fly-kite of the swarm (test_burning_kite)
    local b = run({ affixes = {}, ask = ask })
    expect(b.can).toBeFalse(); expect(b.why).toBe("the room is ablaze (the air burns)"); expect(b.kite).toBe(b.why)
    local c = run({ affixes = {}, burns = false, ask = ask })
    expect(c.can).toBeTrue(); expect(c.fire).toBeNil(); expect(c.kite).toBeNil()
    -- No burn line yet, or none for 12 s: under the affix the ground burns all the same.
    local d = run({ affixes = { "Blazing" }, burns = false, ask = ask })
    expect(d.can).toBeTrue(); expect(d.fire).toBe(a.fire)
  end)

  it("the first WADE STATUS says what our code does about Blazing", function()
    local _, rec = run({ affixes = { "Blazing" } }) -- the harness gives the affixes to 017 onAffixesSeen
    expect(#H.echoes(rec, nil, nil, "Affix <cyan>Blazing<reset>: the fire does not stop the low-health hover, but no fly-kite starts")).toBe(1)
    expect(#H.echoes(rec, nil, nil, "no response in our code")).toBe(0)
  end)

  it("the line on the screen says what we do", function()
    local _, a = run({ affixes = { "Blazing" } })
    expect(#H.echoes(a, nil, nil, "every room burns, so the fire does not stop the hover-healing.")).toBe(1)
    expect(#H.echoes(a, nil, nil, "hover-healing is off")).toBe(0)
    local _, b = run({ affixes = {} })
    expect(#H.echoes(b, nil, nil, "hover-healing is off until we leave.")).toBe(1)
    expect(#H.echoes(b, nil, nil, "every room burns")).toBe(0)
    -- With no sky (Airborne) it promises no flight: "we still fly up to heal" was false there (the review of this change).
    local _, d = run({ affixes = { "Blazing", "Airborne" } })
    expect(#H.echoes(d, nil, nil, "BURNING")).toBe(1); expect(#H.echoes(d, nil, nil, "we still fly up")).toBe(0)
    local _, c = run({ affixes = { "Blazing" }, quiet = true })
    expect(#H.echoes(c, nil, nil, "BURNING")).toBe(0)
  end)
end)
