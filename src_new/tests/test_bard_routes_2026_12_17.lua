-- Bard wave B1 (2026-12-17, docs/plans/all-classes-adaptive.md R7): every kill route, and the solo round picks the one
-- whose kill condition is closest (bard.killRoutes, bard.fillMove: bard/001 SECTION 8c). Also the held key: no counter
-- moves on a key press (R1 rules; .claude/AGENTS.md "Round history moves when the GAME RUNS the round").
-- Each case names its break-back: the regression that must make it fail (each was reverted once and seen to fail).
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local sent, raw, affs, clock, echoed, frame
local RD = 20 -- a rapier hit; the game value is learned live (limb/004), 20 is a fixture

local function hitsAt(prepped)
  local h = {}
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    h[limb] = prepped[limb] and (100 - RD) or 0
  end
  return h
end

local function reset(opts)
  opts = opts or {}
  sent, raw, affs, clock, echoed = {}, {}, {}, 1000, {}
  for k, v in pairs(opts.affs or {}) do affs[k] = v end
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp = "Bob", opts.tAffs or { crescendo = 1 }, {}
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob" }, afflictions = {} }
  ataxiaBasher = { enabled = false }
  ataxiaTables = { limbData = { bardRapier = opts.rd or RD } }
  lb = { Bob = { hits = hitsAt(opts.prepped or {}) } }
  gmcp = { Char = { Status = { class = "Bard" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxiaWhy, ataxia_proneShieldHolding = nil, nil, nil
  ataxia_selfArmsOut = function() return false end
  ataxia_targetClass = function() return "monk" end
  ataxia_activeCureBlockers = function() return {} end
  tdeliverance, bard, bard_groupDispatch = nil, nil, nil
  bardsunset, bardsunrise = false, false
  bardtempo, bardtempostance, bardtemposequence = opts.pos, "none", 0
  envenomList = {}
  ataxia_sendWrapped = true
  send = function(cmd)
    sent[#sent + 1] = cmd
    ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1
  end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  cecho, leviEcho = function() end, function() end
  ataxiaEcho = function(t) echoed[#echoed + 1] = t end
  killAlias, tempAlias = function() end, function() return 1 end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  haveAffV3 = function(a) return affs[a] == true end
  getAffProbabilityV3, affConfigV3 = nil, nil
  affed = function(a) return ataxia.afflictions[a] == true end
  getLockingAffliction, checkTargetLocks = function() end, function() end
  checkAffList = function() return false end
  ataxiaNDB_getClass, ataxiaNDB_getCitizenship, ataxia_isFriend = nil, nil, nil
  -- No event leaves this file: 017 registers a handler by NAME, which the mock cannot call (restored at the end).
  registerAnonymousEventHandler, raiseEvent = function() return 1 end, function() end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua")
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
  -- These cases pin the MOVE; the refrain order of wave B3 (asthma first) has its own file,
  -- test_bard_adaptive_2026_12_18.lua. Here the old table order (paralysis first) stays.
  bard.config.soloOrder = "table"
  dofile(LEVI .. "levi_scripts/bard/002_Bard_Group.lua")
  bladefinale = false
end

local function logging()
  frame = { skips = {} }
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...) frame.pick, frame.pickWhy = name, string.format(fmt, ...) end,
    skip = function(name, fmt, ...) frame.skips[#frame.skips + 1] = name .. ": " .. string.format(fmt, ...) end,
    hold = function(fmt, ...) frame.hold = string.format(fmt, ...) end,
  }
end
local function attack() return ((sent[#sent] or ""):match("wield right rapier;(.*)$")) end
local function byName(routes)
  local out = {}
  for _, r in ipairs(routes) do out[r.name] = r end
  return out
end
local function skipped(name)
  for _, s in ipairs(frame.skips) do if s:find(name, 1, true) == 1 then return s end end
  return nil
end

describe("bard: every kill route, with its condition and distance", function()
  -- Break-back: drop a not-built row from bard.killRoutes and the list is incomplete.
  it("lists the two built saga routes and the three that are not built, each with a reason", function()
    reset()
    bard.calcPreps()
    local routes = byName((bard.killRoutes()))
    expect(routes.saga_fill.status).toBe("built")
    expect(routes.saga_sunset.status).toBe("built")
    for _, name in ipairs({ "darkshade", "voyria", "damage" }) do
      expect(routes[name].status).toContain("not built")
    end
    expect(routes.darkshade.status).toContain("live check 297")
  end)
  -- Impatience missing: head 4 hits and an arm 4 hits to the prep (80 to go at 20 a hit), five pieces missing.
  -- Break-back: count the head only, and the distance is 9.
  it("impatience missing: the Sunset route, its distance from the hits to the preps", function()
    reset()
    bard.calcPreps()
    local routes, best = bard.killRoutes()
    expect(best.name).toBe("saga_sunset")
    expect(byName(routes).saga_sunset.dist).toBe(13)
    expect(byName(routes).saga_fill.dist).toBeNil()
  end)
  it("the rapier hit not measured: no Sunset distance, and it says why", function()
    reset({ rd = 0 })
    bard.calcPreps()
    local routes, best = bard.killRoutes()
    expect(best).toBeNil()
    expect(byName(routes).saga_sunset.why).toContain("not measured")
  end)
  -- Break-back: make saga_fill depend on the Sunset flag instead of the impatience the tracker holds.
  it("impatience held (any source): the fill route, its distance the missing pieces", function()
    reset({ affs = { impatience = true, asthma = true, slickness = true } })
    bard.calcPreps()
    local routes, best = bard.killRoutes()
    expect(best.name).toBe("saga_fill")
    expect(byName(routes).saga_fill.dist).toBe(2)
    expect(bard.routesLine(routes, best)).toBe("closest saga_fill (saga_fill=2 saga_sunset=-)")
  end)
end)

describe("bard solo: the round takes the closest route's move", function()
  local FILL = { impatience = true, asthma = true, slickness = true }   -- missing: paralysis, anorexia
  -- JAB 3150: the torso from the back gives anorexia (no refrain gives it); the refrain carries paralysis.
  -- Break-back: delete the `elseif fill` branch of dispatchOne and the chain sends "blade highsun Bob head ode".
  it("zz from the back: the torso jab for anorexia, paean for paralysis", function()
    reset({ pos = "back", affs = FILL }); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade jab Bob torso paean")
    expect(frame.pickWhy).toContain("route saga_fill")
    expect(frame.pickWhy).toContain("closest saga_fill")
  end)
  -- Break-back: delete the `elseif fill` branch of dispatchTwo.
  it("xx from the back: the same", function()
    reset({ pos = "back", affs = FILL })
    bard.dispatchTwo()
    expect(attack()).toBe("blade jab Bob torso paean")
  end)
  -- HIGHSUN 3165 from the back: paralysis first. A broken head is skipped for a back arm (bard.BROKEN_KEY).
  -- Break-back: drop the broken-part check of bard.fillMove and it sends "blade highsun Bob head elegy".
  it("anorexia held, the head broken: highsun at an arm from the back", function()
    reset({ pos = "back", affs = { impatience = true, asthma = true, slickness = true, anorexia = true },
            tAffs = { crescendo = 1, damagedhead = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm elegy")
  end)
  -- From the front no move gives a piece: the chain decides, and the record says why the route had no move.
  it("from the front: the chain's move, the skip says no move gives a piece", function()
    reset({ pos = "front", affs = FILL }); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
    expect(skipped("route saga_fill")).toContain("no move gives a missing piece from the front")
  end)
  -- Impatience missing: the Sunset route; the round is the existing chain (unchanged).
  it("impatience missing: the chain's prep, unchanged", function()
    reset({ pos = "back" }); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm ode")
    expect(skipped("route saga_fill")).toContain("closest saga_sunset")
  end)
  -- A shield still comes first (punctuate nomos), before any route.
  it("a shield comes first", function()
    reset({ pos = "back", affs = { impatience = true, shield = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade punctuate Bob nomos")
  end)
end)

describe("bard solo: the Sunset waits for its slot (bard.sunsetNow; simulated as bard_sim fork zz_b1)", function()
  local PREP = { head = true, ["left arm"] = true }
  -- Break-back: let bard.sunsetNow answer true always (the v4.7.716 rule) and the front sends the Sunset.
  it("front: the other arm is prepped while the Sunset waits", function()
    reset({ prepped = PREP, pos = "front" }); bardtempostance = "Moderato"; logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob right arm paean")
    expect(frame.pickWhy).toContain("waiting for the last side slot")
  end)
  it("side, not its last slot: the torso jab while it waits", function()
    reset({ prepped = PREP, pos = "side" }); bardtempostance, bardtemposequence = "Moderato", 0
    bard.dispatchOne()
    expect(attack()).toBe("blade jab Bob torso paean")
  end)
  -- Break-back: drop the back clause of bard.sunsetNow.
  it("a back slot: the Sunset", function()
    reset({ prepped = PREP, pos = "back" })
    bard.dispatchOne()
    expect(attack()).toBe("blade sunset Bob left paean")
  end)
  -- The wait is time from the first round that saw both parts prepped; a held key does not restart it.
  -- Break-back: restart the wait at every press (a fresh bardSunsetWait each call) and no Sunset ever goes.
  it("held key from the front: the Sunset goes once SUNSET_WAIT_SECS have passed", function()
    reset({ prepped = PREP, pos = "front" })
    local firstSunset
    for i = 1, 20 do
      bard.dispatchOne()
      if not firstSunset and attack():find("^blade sunset") then firstSunset = i end
      clock = clock + 0.43
    end
    -- Press 1 at 0 s; press 15 at 6.02 s is the first at or past 6 s.
    expect(firstSunset).toBe(15)
  end)
  -- Break-back: never clear bardSunsetWait, and a later pair of preps fires at once from the front.
  it("the wait ends when the parts are no longer prepped", function()
    reset({ prepped = PREP, pos = "front" })
    bard.dispatchOne()
    expect(ataxiaTemp.bardSunsetWait ~= nil).toBeTrue()
    lb.Bob.hits = hitsAt({})
    bard.dispatchOne()
    expect(ataxiaTemp.bardSunsetWait).toBeNil()
  end)
end)

-- The follow-up steps (2026-12-17): each simulated first (bard_sim zz flags; bard.md, "Kill routes (all)").
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function trigBody(path)
  local f = assert(io.open(TRIG .. path, "r")); local t = f:read("*a"); f:close()
  return assert(loadstring(assert(t:match("%]%]%-%-\r?\n(.*)$")), path))
end

describe("bard solo: the flick (bard.wantFlick)", function()
  -- FLICK 3211: from the side a flick gives earworm, no crescendo. Break-back: the old `crescendo == 0` branch flicks.
  it("crescendo 0 from the side: no flick, the chain's move", function()
    reset({ pos = "side", tAffs = { crescendo = 0 } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
  end)
  it("crescendo 0 from the front: the flick", function()
    reset({ pos = "front", tAffs = { crescendo = 0 } })
    bard.dispatchOne()
    expect(attack()).toBe("blade flick Bob paean")
  end)
  -- The gap runs from our flick's LINE (the real trigger 004, front), never from the press. Break-back: drop the
  -- bardFlickAt stamp in ataxia_bardCrescendoStep and the round flicks again at once.
  it("our flick's line: no second flick for 6 s, even if crescendo reads 0 again", function()
    reset({ pos = "front", tAffs = { crescendo = 0 } })
    multimatches = { { "You flick out ..." }, { "1" }, { "Bob reels." } }
    trigBody("blade_dance/004_Flick.lua")()
    expect(tAffs.crescendo).toBe(1)
    tAffs.crescendo = 0                                   -- an ash eat took it (herbs/006)
    clock = clock + 2
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
    clock = clock + 4.5
    bard.dispatchOne()
    expect(attack()).toBe("blade flick Bob paean")
  end)
  -- Break-back: stamp the gap in bard.wantFlick (the press) and the held key flicks once, then stops.
  it("held key at crescendo 0 with no flick line: every press is the flick, no stamp", function()
    reset({ pos = "front", tAffs = { crescendo = 0 } })
    for _ = 1, 10 do bard.dispatchOne(); clock = clock + 0.43 end
    expect(attack()).toBe("blade flick Bob paean")
    expect(ataxiaTemp.bardFlickAt).toBeNil()
  end)
end)

describe("bard solo: even preps (bard.evenPrep)", function()
  -- The head ahead of the left arm: the arm. Break-back: drop the `elseif even` branch and the head is hit again.
  it("zz: the head at 20, the left arm at 0: the left arm", function()
    reset({ pos = "front" }); lb.Bob.hits.head = 20
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
  end)
  it("zz: the left arm at 20, the head at 0: the head", function()
    reset({ pos = "front" }); lb.Bob.hits["left arm"] = 20
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob head paean")
  end)
  -- Break-back: drop the `elseif even` branch of dispatchTwo.
  it("xx: the same rule", function()
    reset({ pos = "front" }); lb.Bob.hits.head = 20
    bard.dispatchTwo()
    expect(attack()).toBe("blade highsun Bob left arm paean")
  end)
end)

describe("bard: the prosodion strip of a deaf target (bard.deafStripRound)", function()
  local TL = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true }
  -- Break-back: drop the deafStripRound call in specialRound and the recital goes at once.
  it("a truelock on a deaf target: the prosodion jab first, one queue entry", function()
    reset({ affs = TL, tAffs = { crescendo = 1, deafness = true } }); logging()
    bard.dispatchOne()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Bob torso prosodion")
    expect(frame.pick).toBe("prosodion strip")
  end)
  -- Our prosodion line (the real trigger composition/001 -> tarAffed("sensitivity"), 017) clears deafness: the next
  -- round recites.
  it("our prosodion line strips the deafness: the next round recites", function()
    reset({ affs = TL, tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()
    matches = { "The nobility of your prosodion brings misfortune unto Bob.", "Bob" }
    trigBody("composition/001_Prosodion.lua")()
    expect(tAffs.deafness).toBeFalse()
    clock = clock + 2.2
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
  -- No line ever clears it: bounded. Break-back: drop the DEAF_STRIP_SECS check and the recital never goes.
  it("still deaf after 6 s of strips: the recital goes, said once", function()
    reset({ affs = TL, tAffs = { crescendo = 1, deafness = true } })
    for _ = 1, 20 do bard.dispatchOne(); clock = clock + 0.43 end
    local recites = 0
    for _, s in ipairs(sent) do if s:find("recite endbringer", 1, true) then recites = recites + 1 end end
    expect(recites).toBe(1)
    local said = 0
    for _, e in ipairs(echoed) do if e:find("still reads as deaf", 1, true) then said = said + 1 end end
    expect(said).toBe(1)
  end)
  -- Under rebounding the aura goes first (the chain's nomos), not the recital. Break-back: return false for the aura
  -- (the old `not under rebounding` rule) and a deaf target gets the recital.
  it("deaf and rebounding: the chain's nomos round, no recital", function()
    reset({ affs = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true,
                     rebounding = true }, tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()
    expect(sent[1]:find("recite", 1, true)).toBeNil()
    expect(sent[1]:find("nomos", 1, true) ~= nil).toBeTrue()
  end)
  it("not deaf: the recital at once", function()
    reset({ affs = TL, tAffs = { crescendo = 1, deafness = false } })
    bard.dispatchOne()
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
end)

-- The tier-1 review of 3c96cba22: the strip's bound belongs to one truelock and starts when the strip RUNS.
describe("bard: the prosodion strip's bound (review of 3c96cba22)", function()
  local function TL() return { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true } end
  local function recites()
    local n = 0
    for _, s in ipairs(sent) do if s:find("recite endbringer", 1, true) then n = n + 1 end end
    return n
  end
  local function runLine(cmd)
    queue_Scan, ataxiaBasher_bashRan = function() end, nil
    matches = { "[System]: Running queued freestand command: " .. cmd, cmd }
    trigBody("clean-up/001_Queue_Scanning.lua")()
  end
  -- F1. Break-back: drop the clear of bardDeafStrip when the truelock is lost, and the old stamp (t0) lets the
  -- recital go at t0+20 on a deaf target.
  it("strip, prosodion line, lock lost, deaf again, lock back at t0+20: the strip again, not the recital", function()
    reset({ affs = TL(), tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()                                        -- t0: the strip (no run line seen: bound from the send)
    matches = { "The nobility of your prosodion brings misfortune upon Bob.", "Bob" }
    trigBody("composition/001_Prosodion.lua")()
    expect(tAffs.deafness).toBeFalse()
    affs.paralysis = false; clock = clock + 2                 -- the lock is lost
    bard.dispatchOne()
    tAffs.deafness = true                                     -- he eats hawthorn: deaf again (herbs/011)
    affs.paralysis = true; clock = clock + 18                 -- t0+20: the lock is back
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Bob torso prosodion")
  end)
  -- F1. A strip wiped before it ran starts no bound (run lines are on). Break-back: stamp at the send again, and the
  -- recital goes 6 s after the first press although no strip ever ran.
  it("a strip that never ran starts no bound; its run line does", function()
    reset({ affs = TL(), tAffs = { crescendo = 1, deafness = true } })
    ataxiaTemp.bardRunSeen = true
    for _ = 1, 20 do bard.dispatchOne(); clock = clock + 0.43 end   -- 8.6 s, no run line
    expect(recites()).toBe(0)
    ataxia_roundDeliver(sent[#sent])
    runLine("lvfreestand")                                    -- the strip ran now
    for _ = 1, 10 do bard.dispatchOne(); clock = clock + 0.43 end   -- 4.3 s: still inside the bound
    expect(recites()).toBe(0)
    for _ = 1, 10 do bard.dispatchOne(); clock = clock + 0.43 end   -- past 6 s from the run line
    expect(recites()).toBe(1)
  end)
  -- tests F2. Break-back: drop the target check at the head of deafStripRound and Ada inherits Bob's old bound.
  it("a new target starts its own bound", function()
    reset({ affs = TL(), tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()                                        -- Bob: the bound starts (from the send)
    clock = clock + 10
    target = "Ada"
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Ada torso prosodion")
  end)
  -- tests F2. Break-back: keep bardDeafStrip when the target reads not deaf, and the next deafness finds an old bound.
  it("not deaf clears the bound: a later deafness is stripped again", function()
    reset({ affs = TL(), tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()                                        -- t0: the strip
    tAffs.deafness = false; clock = clock + 1
    bard.dispatchOne()                                        -- the recital (and the bound cleared)
    expect(recites()).toBe(1)
    clock = clock + 7                                         -- the queued recital's hold ends (6 s, no run line)
    tAffs.deafness = true
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Bob torso prosodion")
  end)
  it("bardreset clears the bound", function()
    reset({ affs = TL(), tAffs = { crescendo = 1, deafness = true } })
    bard.dispatchOne()
    expect(ataxiaTemp.bardDeafStrip ~= nil).toBeTrue()
    bard.reset()
    expect(ataxiaTemp.bardDeafStrip).toBeNil()
  end)
  -- F3. The game says "upon <name>" (kb/raw/logs/ours/2026-11-03_081532_Tabethys.log:7704). Break-back: put back the
  -- pattern with "unto" only, or drop the name binding (the other target's line clears ours).
  it("the real prosodion pattern reads 'upon' and 'unto', bound to our target", function()
    reset({ tAffs = { crescendo = 1, deafness = true } })
    local f = assert(io.open(TRIG .. "composition/001_Prosodion.lua", "r")); local src = f:read("*a"); f:close()
    local pat = src:match("%- pattern: (%^The nobility[^\n]*)")
    expect(pat).toBe("^The nobility of your prosodion brings misfortune (?:unto|upon) (\\w+)\\.$")
    local function fire(line)
      local name = line:match("^The nobility of your prosodion brings misfortune unto (%w+)%.$")
        or line:match("^The nobility of your prosodion brings misfortune upon (%w+)%.$")
      if not name then return false end
      matches = { line, name }
      trigBody("composition/001_Prosodion.lua")()
      return true
    end
    expect(fire("The nobility of your prosodion brings misfortune upon Ada.")).toBeTrue()
    expect(tAffs.deafness).toBeTrue()                         -- not our target
    expect(fire("The nobility of your prosodion brings misfortune upon Bob.")).toBeTrue()
    expect(tAffs.deafness).toBeFalse()
  end)
  -- F2. A Blademaster's Phoenix (the real trigger body): the target reads deaf again, as a new target does.
  -- Break-back: put `deafness = false` back in the Phoenix trigger and the truelock recites at once.
  it("after the target's Phoenix, a truelock gets the prosodion jab", function()
    reset({ tAffs = { crescendo = 1, deafness = false } })
    ataxiaNDB_getClass = function() return "Blademaster" end
    isTargeted = function(n) return n == target end
    selectString, fg, resetFormat, ataxia_boxEcho = function() end, function() end, function() end, function() end
    matches = { "Throwing back his head, Bob shouts out ...", "Bob" }
    trigBody("passive_active/010_Phoenix_(BM).lua")()
    for a in pairs(TL()) do affs[a] = true end
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Bob torso prosodion")
  end)
  -- F2. Our kill (the real trigger 401 body; its `res` alias, which sets deafness true itself, stubbed out to test this
  -- line alone). Break-back: `deafness = false` in 401.
  it("after the target's death and the same name again, a truelock gets the prosodion jab", function()
    reset({ tAffs = { crescendo = 1, deafness = false } })
    isTargeted = function(n) return n == target end
    apostate, shikudo, pariah, magi, blademaster, tekura6 = nil, nil, nil, nil, nil, nil
    ataxia_resetTargetBals, twohanded_resetFractures, expandAlias = function() end, function() end, function() end
    ataxia_paused, ataxia_isClass = function() return false end, function() return false end
    ataxia.defences = {}
    matches = { "You have slain Bob.", "Bob" }
    trigBody("401_Target_Has_Died.lua")()
    expect(tAffs.deafness).toBeTrue()
    for a in pairs(TL()) do affs[a] = true end
    tAffs.crescendo = 1
    bard.dispatchOne()
    expect(sent[#sent]).toBe("queue addclearfull freestand wield left lyre;wield right rapier;blade jab Bob torso prosodion")
  end)
end)

describe("bard: the Sunset's wait and xx's waiting move (review of 3c96cba22, commands F2 and F4)", function()
  -- Break-back: drop the otherPrepped check of bard.sunsetWaitMove and the wait hits the prepped right arm (a break).
  it("zz: the other arm already prepped: the torso jab, not a break", function()
    reset({ prepped = { head = true, ["left arm"] = true, ["right arm"] = true }, pos = "front" })
    bard.dispatchOne()
    expect(attack()).toBe("blade jab Bob torso paean")
  end)
  -- Break-back: the old xx branch flicks here (any crescendo, any position).
  it("xx: head, left arm and torso prepped, not the slot, crescendo 1: the other arm, no flick", function()
    reset({ prepped = { head = true, ["left arm"] = true, torso = true }, pos = "side" })
    bard.dispatchTwo()
    expect(attack()).toBe("blade jab Bob torso paean")
    reset({ prepped = { head = true, ["left arm"] = true, torso = true }, pos = "front" })
    bard.dispatchTwo()
    expect(attack()).toBe("blade highsun Bob right arm paean")
  end)
end)

describe("bard solo: after the Sunset (bard.postSunsetMove)", function()
  -- Every branch (tests F3): each was reached here. Break-back of each: drop its line and the round falls to the next.
  it("both arms broken, head whole, from the back, anorexia held: highsun the head for paralysis", function()
    reset({ pos = "back", affs = { anorexia = true }, tAffs = { crescendo = 1, damagedleftarm = true, damagedrightarm = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob head ode")
  end)
  it("the head broken, crescendo 0, from the front: the flick", function()
    reset({ pos = "front", tAffs = { crescendo = 0, damagedhead = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade flick Bob paean")
  end)
  it("the head broken, from the side, asthma missing: the torso jab", function()
    reset({ pos = "side", tAffs = { crescendo = 1, damagedhead = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade jab Bob torso paean")
  end)
  it("both arms broken, head whole, from the front: the head again", function()
    reset({ pos = "front", tAffs = { crescendo = 1, damagedleftarm = true, damagedrightarm = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob head paean")
  end)
  it("head and left arm broken, from the front: the right arm", function()
    reset({ pos = "front", tAffs = { crescendo = 1, damagedhead = true, damagedleftarm = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob right arm paean")
  end)
  -- The head broken, from the back with anorexia missing: the torso jab. Break-back: drop the `elseif post` branch and
  -- the chain preps the arms.
  it("the head broken, from the back: the torso jab for anorexia", function()
    reset({ pos = "back", tAffs = { crescendo = 1, damagedhead = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade jab Bob torso paean")
  end)
  -- One arm broken, the head and the other arm whole: the chain readies the other arm for the next Sunset.
  -- Break-back: post on one broken arm (the first version) and the round hits the prepped head.
  it("only the left arm broken, the head prepped: the right arm for the next Sunset", function()
    reset({ pos = "front", prepped = { head = true }, tAffs = { crescendo = 1, damagedleftarm = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob right arm paean")
  end)
end)

describe("bard: a held key moves no counter (presses 0.43 s apart, no run line)", function()
  -- Break-back: count crescendo or start the voice clock on the press.
  it("zz held: ten presses, the crescendo count and the voice clock stay where they were", function()
    reset({ pos = "back", affs = { impatience = true, asthma = true, slickness = true } })
    for _ = 1, 10 do bard.dispatchOne(); clock = clock + 0.43 end
    expect(#sent).toBe(10)
    expect(tAffs.crescendo).toBe(1)
    expect(ataxiaTemp.bardVoiceAt).toBeNil()
    expect(ataxiaTemp.groupLock == nil or next(ataxiaTemp.groupLock.streaks) == nil).toBeTrue()
  end)
  -- The recital goes out once and the presses after it hold (it waits in the queue); with no run line no voice is
  -- spent. Break-back: start the voice clock at the send (test_bard_rounds has the run-line half).
  it("zz held on a truelock: one recital, then holds, the voice clock at 0", function()
    reset({ affs = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true } })
    for _ = 1, 10 do bard.dispatchOne(); clock = clock + 0.43 end
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
    expect(ataxiaTemp.bardVoiceAt).toBeNil()
  end)
  -- sr held: every press sends with balance up; the engine's streak stays 0 until the game's run line
  -- (test_bard_group.lua has the run line). Break-back: charge the engine at the send.
  it("sr held: ten presses, the engine's streaks stay empty", function()
    reset()
    for _ = 1, 10 do bard_groupDispatch(); clock = clock + 0.43 end
    expect(#sent).toBe(10)
    expect(next(ataxiaTemp.groupLock.streaks)).toBeNil()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_bard_routes_2026_12_17.lua stopped early: " .. tostring(fileErr)) end
