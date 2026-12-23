--- test_group_lock_engine.lua -- the group truelock engine (ataxia/012_Group_Lock_Engine.lua), its party-call intake
--- (426), and the two classes that use it: Shaman (shaman/028) and, in test_serpent_spar_fixes.lua, Serpent.
---
--- Loads the REAL engine, the REAL Shaman offense and the REAL body of trigger 426. Every global touched is restored at
--- the end (one shared Lua state for all test files). Each rule here was broken back: see .claude/projects/group-lock/
--- README.md, "Tests".

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains
table.contains = table.contains or function(t, v)
  for _, x in pairs(t or {}) do if x == v then return true end end
  return false
end

local ENGINE = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/012_Group_Lock_Engine.lua"
local SHAMAN = "src_new/scripts/levi_ataxia/levi/levi_scripts/shaman/028_Shaman_Offense.lua"
local PARTY = "src_new/triggers/levi_ataxia/for_levi/leviticus/426_Party_Afflictions.lua"

ataxiaGroupLock, shamanOffense = nil, nil
ataxiaTemp = {}
local clock = 100
getEpoch = function() return clock end
local echoes = {}
ataxiaEcho = function(s) echoes[#echoes + 1] = s end
registerAnonymousEventHandler = nil -- the engine registers nothing here; the tests call G.onAfflicted
assert(pcall(dofile, ENGINE))
local G = ataxiaGroupLock
-- The rules as a fresh load sets them (read before any test changes one).
local FRESH = { LANDING_LAST = G.LANDING_LAST, USE_COVER = G.USE_COVER, PREFER_DAMAGE = G.PREFER_DAMAGE,
  ORDER_BY = G.ORDER_BY }
local TL = dofile("src_new/tests/trigger_lib.lua")

-- A spec with every piece (the shape a class hands the engine).
local ALL = { pieces = {
  paralysis = { cmd = "P" }, asthma = { cmd = "A" }, slickness = { cmd = "S" }, impatience = { cmd = "I" },
  anorexia = { cmd = "N" }, weariness = { cmd = "W" } } }

local function heldOf(list)
  local t = {}
  for _, a in ipairs(list or {}) do t[a] = 1 end
  return t
end

local function firstAffs(plan, n)
  local out = {}
  for i = 1, n do out[i] = plan.picks[i] and plan.picks[i].aff or "-" end
  return table.concat(out, ",")
end

local ok, err = pcall(function()

describe("group lock engine: the pick order (the simulation's choice)", function()
  it("an empty board: impatience first, then paralysis, asthma, slickness, anorexia", function()
    local plan = G.choose(ALL, { held = {} })
    expect(firstAffs(plan, 5)).toBe("impatience,paralysis,asthma,slickness,anorexia")
  end)

  it("a held piece is not picked; a piece the class does not give is skipped with a reason", function()
    local shamanLike = { pieces = { paralysis = { cmd = "paralyse" }, asthma = { cmd = "asthma" },
      impatience = { cmd = "impatience" }, anorexia = { cmd = "anorexia" } } }
    local plan = G.choose(shamanLike, { held = heldOf({ "impatience", "paralysis" }) })
    expect(firstAffs(plan, 2)).toBe("asthma,anorexia")
    expect(plan.skipped.slickness).toContain("gives no slickness")
  end)

  it("needHeld: a piece waits for the afflictions it needs", function()
    local spec = { pieces = { anorexia = { cmd = "slike", needHeld = { "impatience" } }, asthma = { cmd = "kalmia" } } }
    expect(firstAffs(G.choose(spec, { held = {} }), 2)).toBe("asthma,-")
    expect(firstAffs(G.choose(spec, { held = heldOf({ "impatience", "asthma" }) }), 1)).toBe("anorexia")
  end)

  it("the class blocker comes after the pieces, and never twice when it is a piece", function()
    local plan = G.choose(ALL, { held = heldOf({ "impatience", "paralysis", "asthma" }), blocker = "weariness" })
    expect(firstAffs(plan, 3)).toBe("slickness,anorexia,weariness")
    expect(plan.picks[3].kind).toBe("blocker")
    plan = G.choose(ALL, { held = {}, blocker = "paralysis" })
    local n = 0
    for _, pk in ipairs(plan.picks) do if pk.aff == "paralysis" then n = n + 1 end end
    expect(n).toBe(1)
  end)

  it("nothing to give: prefer damage, with the reason", function()
    local plan = G.choose({ pieces = { asthma = { cmd = "A" } } }, { held = heldOf({ "asthma" }) })
    expect(#plan.picks).toBe(0)
    expect(plan.prefer).toBe("damage")
    expect(plan.preferWhy).toContain("no piece left")
  end)

  it("the lock's bar (0.70) from both sides: 0.69 is missing, 0.70 is held", function()
    expect(G.choose(ALL, { held = { impatience = 0.69 } }).picks[1].aff).toBe("impatience")
    expect(G.choose(ALL, { held = { impatience = 0.70 } }).picks[1].aff).toBe("paralysis")
  end)

  it("a fresh load: the three group rules are OFF and the order is the plain order", function()
    expect(FRESH.LANDING_LAST).toBeFalse()
    expect(FRESH.USE_COVER).toBeFalse()
    expect(FRESH.PREFER_DAMAGE).toBeFalse()
    expect(FRESH.ORDER_BY).toBe("order")
  end)

  it("USE_COVER on: a piece the allies' classes cannot give goes before one they can", function()
    -- An ally class that gives paralysis and impatience only. This case used a Shaman ally until wave B2 (its row now
    -- lists slickness) and a Monk until wave B3 (its row now lists Shikudo's six): a row of the test's own since then.
    G.CLASS_GIVES.TestTwoPieces = { pieces = { "paralysis", "impatience" }, period = 2.5, per = 1 }
    local group = { count = 1, mixed = 1, allies = { { name = "Harkon", class = "TestTwoPieces", role = "mixed",
      giving = {}, onTarget = false } } }
    expect(G.choose(ALL, { held = {}, group = group }).picks[1].aff).toBe("impatience")
    G.USE_COVER = true
    local plan = G.choose(ALL, { held = {}, group = group })
    G.USE_COVER = false
    G.CLASS_GIVES.TestTwoPieces = nil
    expect(plan.picks[1].aff).toBe("asthma")   -- the first piece in order that the ally does not give
  end)

  it("PREFER_DAMAGE on: a damage-heavy group and a class with fewer than three pieces prefer damage", function()
    local two = { pieces = { paralysis = { cmd = "p" }, asthma = { cmd = "a" } } }
    local group = { count = 2, damage = 2, allies = {
      { name = "A", class = "Blademaster", role = "damage", giving = {} },
      { name = "B", class = "Blademaster", role = "damage", giving = {} } } }
    -- This group can give no impatience: UNREACHABLE_DAMAGE (its own rule, test_magi_group_lock) is off here so the
    -- case reads PREFER_DAMAGE alone.
    -- Both rules are put back before any expect can throw (the review, tests LOW-1).
    local keepU = G.UNREACHABLE_DAMAGE
    G.UNREACHABLE_DAMAGE = false
    local ok1, before = pcall(G.choose, two, { held = {}, group = group })
    G.PREFER_DAMAGE = true
    local ok2, plan = pcall(G.choose, two, { held = {}, group = group })
    G.PREFER_DAMAGE = false
    G.UNREACHABLE_DAMAGE = keepU
    assert(ok1, before)
    assert(ok2, plan)
    expect(before.prefer).toBe("lock")
    expect(plan.prefer).toBe("damage")
    expect(plan.preferWhy).toContain("damage-heavy")
  end)

  it("a blocker that is no affliction key (getLockingAffliction's 'paralyse') is ignored: truelock reads right", function()
    target, ataxiaTemp, ataxia = "Xylarys", {}, { playersHere = { "Xylarys" } }
    getAffProbabilityV3, affConfigV3, gmcp = nil, nil, nil
    local held = { impatience = true, paralysis = true, asthma = true, slickness = true, anorexia = true }
    haveAff = function(a) return held[a] and true or false end
    getLockingAffliction = function() return "paralyse" end
    local view = G.view(ALL)
    expect(view.blocker).toBeNil()
    expect(G.choose(ALL, view).level).toBe("truelock")
    getLockingAffliction = function(kind) return kind == "name" and "weariness" or "weariness" end
    view = G.view(ALL)
    expect(view.blocker).toBe("weariness")
    expect(G.choose(ALL, view).level).toBe("hardlock")
  end)
end)

describe("group lock engine: universal kill routes", function()
  local SERP = { pieces = { asthma = { cmd = "kalmia" } },
    universal = { darkshade = { cmd = "darkshade" }, addiction = { cmd = "vardrax" } } }

  it("darkshade is live outdoors on a ginseng stack of two: we add the key after the missing pieces", function()
    local plan = G.choose(SERP, { held = heldOf({ "haemophilia", "nausea" }), outdoors = true })
    expect(firstAffs(plan, 2)).toBe("asthma,darkshade")
    expect(plan.picks[2].kind).toBe("route")
  end)

  it("indoors, or with the room not read, the route is not picked", function()
    expect(firstAffs(G.choose(SERP, { held = heldOf({ "haemophilia", "nausea" }), outdoors = false }), 2)).toBe("asthma,-")
    expect(firstAffs(G.choose(SERP, { held = heldOf({ "haemophilia", "nausea" }) }), 2)).toBe("asthma,-")
  end)

  it("darkshade held: we add the missing buffer piece", function()
    local plan = G.choose(SERP, { held = heldOf({ "darkshade", "asthma" }), outdoors = true })
    expect(firstAffs(plan, 1)).toBe("addiction")
  end)

  it("a class with no darkshade uses an envenomed handaxe only when it has the skill", function()
    local noKey = { pieces = { asthma = { cmd = "x" } }, universal = { nausea = { cmd = "vomiting" } } }
    local view = { held = heldOf({ "asthma", "haemophilia", "addiction" }), outdoors = true }
    expect(firstAffs(G.choose(noKey, view), 1)).toBe("-")
    noKey.handaxe = true
    view.target = "Xylarys"
    local plan = G.choose(noKey, view)
    expect(plan.picks[1].aff).toBe("darkshade")
    expect(plan.picks[1].entry.cmd).toBe("throw handaxe at Xylarys")
    expect(plan.picks[1].entry.venom).toBe("darkshade")
  end)

  it("the route's pick records day or night (ataxia.time, IRE.Time); night stays a live check", function()
    local plan = G.choose(SERP, { held = heldOf({ "haemophilia", "nausea", "asthma" }), outdoors = true, daynight = "night" })
    expect(plan.picks[1].why).toContain("outdoors, night")
    plan = G.choose(SERP, { held = heldOf({ "haemophilia", "nausea", "asthma" }), outdoors = true })
    expect(plan.picks[1].why).toContain("day or night not read")
  end)

  it("voyria is offered but never live: no sip blocker is known", function()
    local spec = { pieces = {}, universal = { voyria = { cmd = "voyria" } } }
    local plan = G.choose(spec, { held = heldOf({ "voyria" }), outdoors = true })
    expect(#plan.picks).toBe(0)
    local offered = false
    for _, ro in ipairs(plan.routes) do if ro.name == "voyria" then offered = true end end
    expect(offered).toBeTrue()
    expect(table.concat(plan.routeNote, " | ")).toContain("voyria: no sip blocker known")
  end)
end)

describe("group lock engine: the group model", function()
  local function room()
    target = "Xylarys"
    ataxiaTemp = {}
    echoes = {}
    ataxia = { playersHere = { "Xylarys", "Valkyri", "Harkon", "Stranger" }, channels = { ct = "Mhaldor" } }
    local ndb = { Valkyri = { "Serpent", "Ashtan" }, Harkon = { "Shaman", "Mhaldor" }, Stranger = { "Magi", "Cyrene" } }
    ataxiaNDB_getClass = function(n) return ndb[n] and ndb[n][1] or "Unknown" end
    ataxiaNDB_getCitizenship = function(n) return ndb[n] and ndb[n][2] or "Unknown" end
    ataxia_isFriend = function(n) return n == "Valkyri" end
    ataxia_venomToAff = function(w) return ({ curare = "paralysis" })[w:lower()] or w:lower() end
  end

  it("the roster: a party friend and a same-city player are allies; another city is not", function()
    room()
    local g = G.roster(target)
    expect(g.count).toBe(2)
    local names = {}
    for _, a in ipairs(g.allies) do names[#names + 1] = a.name .. ":" .. a.class .. ":" .. a.role end
    table.sort(names)
    expect(table.concat(names, " ")).toBe("Harkon:Shaman:affliction Valkyri:Serpent:affliction")
    expect(G.kind(g)).toBe("affliction")
  end)

  it("a party call is an observation: landing now for SEEN_FOR seconds, a venom as its affliction", function()
    room()
    G.observe("Valkyri", "curare", "Xylarys")
    local g = G.roster(target)
    local v
    for _, a in ipairs(g.allies) do if a.name == "Valkyri" then v = a end end
    expect(v.giving.paralysis).toBeTrue()
    expect(v.onTarget).toBeTrue()
    clock = clock + G.SEEN_FOR + 1
    g = G.roster(target)
    for _, a in ipairs(g.allies) do if a.name == "Valkyri" then v = a end end
    expect(v.giving.paralysis).toBeNil()
    clock = 100
  end)

  it("a call about another target, or by 'You', is not ours", function()
    room()
    G.observe("You", "curare", "Xylarys")
    G.observe("Valkyri", "curare", "Somebody")
    local g = G.roster(target)
    for _, a in ipairs(g.allies) do expect(next(a.giving)).toBeNil() end
  end)

  it("no ally known: the solo order, said once a target", function()
    room()
    ataxia.playersHere = { "Xylarys" }
    getAffProbabilityV3, affConfigV3, getLockingAffliction = nil, nil, nil
    haveAff = function() return false end
    gmcp = nil
    local plan = G.pick(ALL)
    expect(plan.kind).toBe("none")
    expect(plan.picks[1].aff).toBe("impatience")
    G.pick(ALL)
    local n = 0
    for _, e in ipairs(echoes) do if e:find("solo order", 1, true) then n = n + 1 end end
    expect(n).toBe(1)
  end)

  it("the group rules, when switched on: a piece an ally is landing now goes last", function()
    room()
    G.LANDING_LAST = true
    G.observe("Valkyri", "impatience", "Xylarys")
    local plan = G.choose(ALL, { held = {}, group = G.roster(target) })
    G.LANDING_LAST = false
    expect(plan.picks[1].aff).toBe("paralysis")
    expect(plan.picks[#plan.picks].aff).toBe("impatience")
  end)
end)

describe("group lock engine: no endless repeat (charged on a SENT round only)", function()
  local function live()
    target = "Xylarys"
    ataxiaTemp = {}
    echoes = {}
    ataxia = { playersHere = { "Xylarys" } }
    getAffProbabilityV3, affConfigV3, getLockingAffliction, gmcp = nil, nil, nil, nil
    haveAff = function() return false end
  end
  local function restingNow()
    local n = 0
    for _ in pairs(ataxiaTemp.groupLock and ataxiaTemp.groupLock.resting or {}) do n = n + 1 end
    return n
  end

  it("five picks with no send leave nothing resting (a build is not a round)", function()
    live()
    for _ = 1, 5 do
      expect(G.pick(ALL).picks[1].aff).toBe("impatience")
      clock = clock + 2
    end
    expect(restingNow()).toBe(0)
    clock = 100
  end)

  it("sent rounds with no landing line rest the piece REST seconds, said each time, shown in the plan line", function()
    live()
    for i = 1, G.REPEAT_LIMIT do
      G.charge("impatience")
      clock = clock + 2
    end
    expect(restingNow()).toBe(1)
    local plan = G.pick(ALL)
    expect(plan.picks[1].aff).toBe("paralysis")
    expect(plan.line).toContain("resting: impatience")
    clock = clock + G.REST + 0.1
    expect(G.pick(ALL).picks[1].aff).toBe("impatience")
    for i = 1, G.REPEAT_LIMIT do
      G.charge("impatience")
      clock = clock + 2
    end
    local said = 0
    for _, e in ipairs(echoes) do if e:find("it rests", 1, true) then said = said + 1 end end
    expect(said).toBe(2)
    clock = 100
  end)

  it("a piece that lands each time (the tracker adds it) never rests", function()
    live()
    for _ = 1, G.REPEAT_LIMIT + 3 do
      G.charge("impatience")
      clock = clock + 1
      G.onAfflicted("tar afflicted", { "impatience" })
      clock = clock + 1
    end
    expect(restingNow()).toBe(0)
    clock = 100
  end)

  it("a rest belongs to its target: a target change ends it", function()
    live()
    for _ = 1, G.REPEAT_LIMIT do G.charge("impatience") end
    expect(G.pick(ALL).picks[1].aff).toBe("paralysis")
    target = "Somebody"
    expect(G.pick(ALL).picks[1].aff).toBe("impatience")
  end)

  it("chargeIfSent counts only when the send serial moved (a dropped round does not charge)", function()
    live()
    ataxiaTemp.sendSerial = 7
    for _ = 1, G.REPEAT_LIMIT do G.chargeIfSent(7, "impatience") end
    expect(restingNow()).toBe(0)
    for _ = 1, G.REPEAT_LIMIT do
      local s0 = G.serial()
      ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
      G.chargeIfSent(s0, "impatience")
    end
    expect(restingNow()).toBe(1)
  end)

  it("status charges nothing and says no solo line", function()
    live()
    for _ = 1, 6 do G.status(ALL) end
    expect(restingNow()).toBe(0)
    for _, e in ipairs(echoes) do expect(e:find("solo order", 1, true)).toBeNil() end
  end)
end)

describe("426: a party call reaches the engine with its caller", function()
  it("the real ataxia_venomToAff (ataxia/001) turns a venom into its affliction", function()
    ataxia_venomToAff = nil
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua"))
    expect(ataxia_venomToAff("Curare")).toBe("paralysis")
    expect(ataxia_venomToAff("impatience")).toBe("impatience")
    target, ataxiaTemp = "Xylarys", {}
    G.observe("Valkyri", "gecko", "Xylarys")
    expect(ataxiaTemp.groupLock.observed.valkyri.affs.slickness).toBe(clock)
  end)

  -- The REAL 426 patterns on captured rows: TL.captures builds Mudlet's matches table from the trigger's own patterns.
  local function run426(row)
    local f = assert(io.open(PARTY)); local src = f:read("*a"); f:close()
    local body = assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
    local caps = TL.captures(TL.patterns(PARTY), row)
    expect(caps ~= nil).toBeTrue()
    line, matches = row, caps
    body()
  end
  local function world426(tgt)
    target = tgt
    ataxiaTemp = {}
    ataxia_venomToAff = function(w) return ({ curare = "paralysis" })[w:lower()] or w:lower() end
    paAff = function() end
    isTargeted = function(n) return n == tgt end
    ataxia_isCalledAff = function() return true end
  end

  it("'Xylarys hit with curare.' records Valkyri giving paralysis on our target", function()
    world426("Xylarys")
    run426('(Party): Valkyri says, "Xylarys hit with curare."')
    local row = ataxiaTemp.groupLock.observed.valkyri
    expect(row.tgt).toBe("xylarys")
    expect(row.affs.paralysis).toBe(clock)
  end)

  it("Mystor's colon row (kb/raw/logs/ours/2026-11-11_101431_Mizik.log:76) is Mystor landing paralysis on Mizik", function()
    world426("Mizik")
    run426('(Party): Mystor says, "Mizik: paralysis."')
    local row = ataxiaTemp.groupLock.observed.mystor
    expect(row.tgt).toBe("mizik")
    expect(row.affs.paralysis).toBe(clock)
    expect(ataxiaTemp.groupLock.observed.mizik).toBeNil()   -- the caller is matches[2], the target matches[3]
  end)

  it("Titonus's bracket row (kb/raw/live/party-calls-bracket_2026-11-19.txt) is a REPORT, not a landing", function()
    world426("Mizik")
    run426('(Party): Titonus says, "Mizik - [sensitivity] [paralysis] - 42%HP."')
    local row = ataxiaTemp.groupLock.observed.titonus
    expect(row.tgt).toBe("mizik")
    expect(row.reports.paralysis).toBe(clock)
    expect(row.reports.sensitivity).toBe(clock)
    expect(next(row.affs)).toBeNil()
  end)
end)

describe("Shaman group round on the engine", function()
  local affs
  local function setupShaman(opts)
    opts = opts or {}
    shamanOffense = nil
    assert(pcall(dofile, SHAMAN))
    target = "Nikolais"
    affs = {}
    for _, a in ipairs(opts.affs or {}) do affs[a] = true end
    tAffs, tBals = { bleed = 0 }, {}
    affConfigV3, haveAffV3, getAffProbabilityV3 = nil, nil, nil
    haveAff = function(a) return affs[a] and true or false end
    getLockingAffliction = function(kind) return kind == "name" and "weariness" or "weariness" end
    combatQueue = function() return "" end
    curseCharge = nil
    ataxiaTemp = { canJinx = opts.jinx or false }
    ataxia = { playersHere = { "Nikolais" } }
    gmcp = nil
    shaman = { spiritisbound = function() return false end }
    shamanOffense.state.mode = "group"
    shamanOffense.state.strategy = "group"
    shamanOffense.state.dollTarget = "Someone"
    shamanOffense.state.swiftFired, shamanOffense.state.jinxUsedThisCycle = false, false
  end

  it("impatience held: the engine curses paralysis (GROUP_PRIORITY cursed asthma)", function()
    setupShaman({ affs = { "impatience" } })
    local primary, secondary, aff = shamanOffense.selectGroupCurses()
    expect(primary).toBe("paralyse")
    expect(aff).toBe("paralysis")
    expect(secondary).toBeNil()
    expect(shamanOffense.buildAttack()).toContain("paralyse")
  end)

  it("jinx charged: the partner is the engine's next piece", function()
    setupShaman({ affs = { "impatience" }, jinx = true })
    local primary, secondary = shamanOffense.selectGroupCurses()
    expect(primary).toBe("paralyse")
    expect(secondary).toBe("asthma")
  end)

  it("every piece and the blocker held: GROUP_PRIORITY's other curses still go", function()
    setupShaman({ affs = { "impatience", "paralysis", "asthma", "anorexia", "slickness", "weariness" } })
    local primary = shamanOffense.selectGroupCurses()
    expect(primary).toBe("clumsy")
  end)

  -- UNREACHABLE_DAMAGE reaches Shaman (the PM, 2026-12-17). No Shaman curse gives slickness, and a Monk's class
  -- gives none either: the engine says "damage" and GROUP_PRIORITY decides. A Serpent ally (its class gives slickness),
  -- or slickness seen landing, gives the engine's curse again. Break-back: groupEngineCurses without its prefer check.
  it("a Monk ally only (a Psion gives bloodfire for slickness since wave B3) (nobody gives slickness): GROUP_PRIORITY's order; a slickness giver brings the engine back", function()
    local function allyOf(name, cls)
      ataxia.playersHere = { "Nikolais", name }
      ataxia_isFriend = function(n) return n == name end
      ataxiaNDB_getClass = function(n) return n == name and cls or "Unknown" end
    end
    setupShaman({ affs = { "impatience" } })
    allyOf("Brutus", "Monk")
    echoes = {}
    expect((shamanOffense.selectGroupCurses())).toBe("asthma")
    -- The engine's line names what a Shaman does then (the tier 1 review, state F5). Break-back: no `onDamage`.
    expect(table.concat(echoes, "\n")).toContain("its own curse order (GROUP_PRIORITY) until a giver is known")
    expect(shamanOffense.state.groupPlan.prefer).toBe("damage")
    expect(table.concat(shamanOffense.state.groupPlan.unreachable, ",")).toBe("slickness")
    allyOf("Valkyri", "Serpent")
    expect((shamanOffense.selectGroupCurses())).toBe("paralyse")
    allyOf("Brutus", "Monk")
    G.observe("Brutus", "slickness", "Nikolais")
    expect((shamanOffense.selectGroupCurses())).toBe("paralyse")
    ataxia_isFriend, ataxiaNDB_getClass = nil, nil
  end)

  it("the damage mode keeps GROUP_PRIORITY's order", function()
    setupShaman({ affs = { "impatience" } })
    shamanOffense.state.mode = "damage"
    expect((shamanOffense.selectGroupCurses())).toBe("asthma")
  end)

  -- A send that counts as the wrapper does (misc_scripts/031 sendSerial).
  local sent
  local function countingSend()
    sent = {}
    send = function(c) sent[#sent + 1] = c; ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  end
  local function streakOf(aff)
    local s = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
    return s and s.n or 0
  end

  -- Since 2026-12-17 a sent round charges on its run line (shaman/028 groupRan, from clean-up/001), once.
  it("a built round charges nothing; a SENT round with the engine's curse charges it once, when it runs", function()
    setupShaman({ affs = { "impatience" } })
    countingSend()
    for _ = 1, 5 do shamanOffense.buildAttack() end
    expect(streakOf("paralysis")).toBe(0)
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    expect(sent[1]).toContain("paralyse")
    expect(streakOf("paralysis")).toBe(0)
    shamanOffense.groupRan("CURSE NIKOLAIS PARALYSE")
    expect(streakOf("paralysis")).toBe(1)
    shamanOffense.groupRan("CURSE NIKOLAIS PARALYSE")
    expect(streakOf("paralysis")).toBe(1)
  end)

  it("a held round (target not in the room) charges nothing", function()
    setupShaman({ affs = { "impatience" } })
    countingSend()
    ataxia.playersHere = { "Somebody" }
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    expect(#sent).toBe(0)
    expect(streakOf("paralysis")).toBe(0)
  end)

  it("a jinx round is ONE queue entry: the jinx goes into the round alias (003, Shaman by default)", function()
    setupShaman({ affs = { "impatience" }, jinx = true })
    ataxia.settings = { separator = ";" }
    gmcp = { Char = { Status = { class = "Shaman" } } }
    ataxiaBasher = nil
    local raw = {}
    ataxia_rawSend = function(c) raw[#raw + 1] = c end
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua"))
    local atk = shamanOffense.buildAttack()
    expect(atk).toContain("jinx paralyse asthma Nikolais")
    local out = ataxia_roundDeliver("queue addclear free " .. atk)
    expect(out).toBe("queue addclear free lvfree")
    expect(raw[1]).toContain("setalias lvfree")
    expect(raw[1]).toContain("jinx paralyse asthma Nikolais")
  end)

  -- The send wrapper's two steps that matter here (misc_scripts/031): the round shim, then the serial of a line that left.
  local function shimSend()
    ataxia.settings = { separator = ";" }
    gmcp = { Char = { Status = { class = "Shaman" } } }
    ataxiaBasher = nil
    ataxia_rawSend = function() end
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua"))
    send = function(c)
      local out = ataxia_roundDeliver(c)
      if out ~= "" then ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
    end
  end

  it("the charge reads what the round shim delivered: a curse cut from the alias (after TOUCH TENTACLE) charges nothing", function()
    setupShaman({ affs = { "impatience" } })
    shimSend()
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    shamanOffense.groupRan("CURSE NIKOLAIS PARALYSE")
    expect(streakOf("paralysis")).toBe(1)
    setupShaman({ affs = { "impatience" } })
    shimSend()
    combatQueue = function() return "touch tentacle;" end
    local atk = shamanOffense.buildAttack()
    expect(atk).toContain("paralyse")
    shamanOffense.sendAttack(atk)
    expect(ataxiaTemp.roundSend.lastDelivered).toBe("touch tentacle")
    expect(ataxiaTemp.roundSend.aliases.lvfree.text).toBe("touch tentacle")
    expect(shamanOffense.groupRan("LVFREE")).toBe(false)   -- the alias ran without the curse: nothing to charge
    expect(streakOf("paralysis")).toBe(0)
    expect(ataxiaTemp.shamanGroupPending).toBeNil()
  end)

  it("a RESTING piece is not sent by the GROUP_PRIORITY fallback either (only paralysis missing)", function()
    setupShaman({ affs = { "impatience", "asthma", "anorexia", "slickness", "weariness" } })
    for _ = 1, G.REPEAT_LIMIT do G.charge("paralysis") end
    echoes = {}
    local shown = {}
    cecho = function(t) shown[#shown + 1] = t end
    local atk = shamanOffense.buildAttack()
    expect(atk:find("paralyse", 1, true)).toBeNil()
    expect(table.concat(shown, "\n")).toContain("paralysis rests")
  end)
end)

describe("group lock engine: an old session table", function()
  it("a groupLock table of an older load (no streaks) does not break G.charge", function()
    target = "Xylarys"
    ataxiaTemp = { groupLock = { observed = {}, said = {}, streak = { aff = nil, n = 0 }, resting = {} } }
    local ok2 = pcall(G.charge, "impatience")
    expect(ok2).toBeTrue()
    expect(ataxiaTemp.groupLock.streaks.impatience.n).toBe(1)
  end)
end)

describe("group lock engine: a slow piece of an ally's class row is no giver (wave B3, the PM's ruling)", function()
  -- Break-back: giverOf without the `slow` check returns "class Depthswalker" for impatience.
  it("a Depthswalker ally does not give impatience (slow), but gives weariness", function()
    local spec = { class = "Magi", pieces = {} }
    local group = { allies = { { name = "Ally", class = "Depthswalker" } } }
    expect(G.CLASS_GIVES.Depthswalker.slow.impatience ~= nil).toBeTrue()
    expect(G.giverOf(spec, group, "impatience")).toBeNil()
    expect(G.giverOf(spec, group, "weariness")).toBe("class Depthswalker")
  end)
  it("an ally whose calls name the slow piece still counts as seen", function()
    local spec = { class = "Magi", pieces = {} }
    local group = { allies = { { name = "Ally", class = "Depthswalker", giving = { impatience = true } } } }
    expect(G.giverOf(spec, group, "impatience")).toBe("seen")
  end)
end)

end)

-- Restore the shared Lua state.
table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
