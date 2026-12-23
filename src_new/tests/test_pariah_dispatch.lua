--- test_pariah_dispatch.lua -- the Pariah solo round of phase 2 (2026-12-16): the decision model of the simulator
-- (tools/sim/pariah.lua F.adaptFinish) ported into pariah/001, its session state, the chase and the sends.
-- Loads the real self_limb_tracking/002, ataxia/007_Pariah_things and pariah/001_Pariah_Logic, and the real
-- trigger bodies that stamp the state. Facts and grades: .claude/classes/pariah.md, kb/combat/pariah.md.

require("mock_mudlet")

local LIMB = "src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/002_Track_The_Damage.lua"
local THINGS = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/007_Pariah_things.lua"
local LOGIC = "src_new/scripts/levi_ataxia/levi/levi_scripts/pariah/001_Pariah_Logic.lua"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local OPPDATA = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/013_Opponent_Data.lua"

local saved = { target = target, ataxia = ataxia, ataxiaTemp = ataxiaTemp, haveAff = haveAff, tAffs = tAffs,
                combatQueue = combatQueue, send = send, checkAffList = checkAffList, cecho = cecho,
                getEpoch = getEpoch, reboundHold = reboundHold, pariah = pariah, gmcp = gmcp,
                ataxia_targetClass = ataxia_targetClass, ataxia_defaultCuringPrios = ataxia_defaultCuringPrios,
                targetIshere = targetIshere, dir_left = dir_left, isTargeted = isTargeted, matches = matches,
                multimatches = multimatches, ataxiaBasher = ataxiaBasher, tarAffed = tarAffed, erAff = erAff,
                selectString = selectString, fg = fg, deselect = deselect, resetFormat = resetFormat,
                tempTimer = tempTimer, killTimer = killTimer, ataxia_boxEcho = ataxia_boxEcho,
                deleteFull = deleteFull, ataxia_Echo = ataxia_Echo, line = line, queue_Scan = queue_Scan,
                ataxia_attackQueueRan = ataxia_attackQueueRan, ataxiaBasher_bashRan = ataxiaBasher_bashRan,
                ataxiaWades = ataxiaWades, ataxiaBoonUse = ataxiaBoonUse, affTimers = affTimers, utf8 = utf8,
                deleteLine = deleteLine, affDuration = affDuration, passiveFailsafe = passiveFailsafe,
                tdeliverance = tdeliverance, rw2h = rw2h, ataxia_resetTargetBals = ataxia_resetTargetBals,
                twohanded_resetFractures = twohanded_resetFractures, expandAlias = expandAlias,
                ataxia_paused = ataxia_paused, ataxia_isClass = ataxia_isClass, resetStatesV3 = resetStatesV3,
                shikudo = shikudo, php = php, targetHealth = targetHealth, pm = pm, mindlocked = mindlocked,
                wantmindlock = wantmindlock, lightbind = lightbind, ataxiaOpponent = ataxiaOpponent,
                ataxiaOpponentData = ataxiaOpponentData }
-- The opponent model of an earlier test file must not answer here: each case stubs its own (the API of
-- .claude/projects/opponent-model/README.md, "The contract"). The herbs come from the real generated data (013).
ataxiaOpponent = nil
-- The queue line's other readers (clean-up/001) are not under test here.
queue_Scan = function() end
ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil

local held, sent, clock, class = {}, {}, 1000, "monk"
target = "Saibel"
pariah = nil  -- test_runner.lua sets pariah = "", and 007 starts with `pariah = pariah or {}`
tAffs = { bleed = 0 }
reboundHold = nil
ataxiaTemp = {}
gmcp = { Room = { Info = { num = 100 } } }
ataxia = { settings = { separator = ";" }, afflictions = {}, vitals = { epitaph = 0 } }
haveAff = function(aff) return held[aff] or false end
checkAffList = function(list, n)
  local c = 0
  for _, a in ipairs(list) do if held[a] then c = c + 1 end end
  return c >= n
end
local PREFIX = "g body;g gold;stand;"
combatQueue = function() return PREFIX end
getEpoch = function() return clock end
send = function(cmd) sent[#sent + 1] = cmd end
cecho = function() end
ataxia_targetClass = function() return class end
-- Our package's order for the plagues (001_Default_Curing_Prios): sandfever 4, mycalium 5, flushings 5, pyramides 6,
-- rebbies 7 (higher = cured later).
ataxia_defaultCuringPrios = function()
  return { sandfever = 4, mycalium = 5, flushings = 5, pyramides = 6, rebbies = 7 }
end
isTargeted = function(name) return name == target end
ataxiaBasher = { enabled = false }
tarAffed, erAff = function() end, function() end
selectString, fg, deselect, resetFormat = function() end, function() end, function() end, function() end
tempTimer, killTimer = function() return 1 end, function() end
ataxia_boxEcho, deleteFull, ataxia_Echo = function() end, function() end, function() end

for _, f in ipairs({ OPPDATA, LIMB, THINGS, LOGIC }) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end
-- 007 defines the real ataxia_targetClass (the NDB): the class of each case is set here instead.
ataxia_targetClass = function() return class end

-- A trigger's body, run on a game line: the header stripped, as Mudlet runs it.
local function fire(rel, m)
  local src = assert(io.open(TRIG .. rel)):read("*a")
  local body = src:gsub("^%-%-%[%[mudlet.-%]%]%-%-", "")
  matches = m
  local fn = assert(loadstring(body))
  fn()
end

local function reset(onTarget, opts)
  opts = opts or {}
  sent = {}
  held = onTarget or {}
  ataxia.afflictions = opts.ours or {}
  ataxiaTemp = {}
  tAffs = { bleed = opts.bleed or 0 }
  class = opts.class or "monk"
  targetIshere, dir_left = opts.here == nil and true or opts.here, opts.dir
  gmcp.Room.Info.num = 100
  pariah.state.virulenceTimer = nil
  pariah.state.bladePrepared = opts.blade ~= false
  pariah.config.sand = true
  local S = pariah.session()
  if opts.sand ~= false then S.sand = { room = 100, state = opts.sandState or "confirmed", at = clock } end
  if opts.last then S.last, S.lastAt, S.links = opts.last, clock - 1, opts.links or 1 end
  S.exposed = opts.exposed or false
  S.exposedAt = clock
  S.sandTries = {}
  gmcp.Char = nil
  S.burrowed = opts.burrowed or false
  if opts.latency then S.latencyUntil = clock + 10 end
end

local function entries()
  local out = {}
  for i, c in ipairs(sent) do
    local head = (i == 1) and "queue addclearfull free " or "queue add free "
    expect(c:sub(1, #head)).toBe(head)
    out[#out + 1] = c:sub(#head + 1)
  end
  return out
end

local function index(list, needle)
  for i, c in ipairs(list) do if c:find(needle, 1, true) then return i end end
  return nil
end

describe("pariah.dispatch: sends", function()
  -- Break-back: the old round sent one `;` chain, and only its first command was queued.
  it("queues every command alone, combatQueue's prefix included", function()
    reset({}, { last = "bear", links = 2, exposed = true })
    pariah.dispatch()
    local e = entries()
    for _, c in ipairs(sent) do expect(c:find(";", 1, true)).toBeNil() end
    expect(e[1]).toBe("g body")
    expect(e[2]).toBe("g gold")
    expect(e[3]).toBe("stand")
    expect(index(e, "trace ") ~= nil).toBeTrue()
  end)

  it("never sends TRANSPOSE", function()
    reset({ scytherus = true }, { last = "scorpion", links = 4, latency = true, burrowed = true, exposed = true })
    pariah.dispatch()
    for _, c in ipairs(sent) do expect(c:find("transpose", 1, true)).toBeNil() end
  end)
end)

describe("pariah.dispatch: builders ride an exposure", function()
  it("sends no sting or burrow without an exposure", function()
    reset({}, { last = "bear", links = 1, exposed = false })
    pariah.dispatch()
    expect(index(entries(), "swarm ")).toBeNil()
  end)

  -- Phase 3: the builders are the simulator's F.adaptv.eq: BURROW first, then the plague cured last. Break-back
  -- (2026-12-17): with phase 2's "sting pyramides first" restored in pariah.decide, this sent the pyramides sting.
  it("on an exposure, BURROWs first, before the trace", function()
    reset({}, { last = "bear", links = 2, exposed = true })
    pariah.dispatch()
    local e = entries()
    local s, t = index(e, "swarm burrow pyramides Saibel"), index(e, "trace ")
    expect(s ~= nil).toBeTrue()
    expect(s < t).toBeTrue()
    expect(index(e, "swarm sting")).toBeNil()
  end)

  it("burrowed, stings the plague before the trace", function()
    reset({}, { last = "bear", links = 2, exposed = true, burrowed = true })
    pariah.dispatch()
    local e = entries()
    local s, t = index(e, "swarm sting rebbies Saibel"), index(e, "trace ")
    expect(s ~= nil).toBeTrue()
    expect(s < t).toBeTrue()
  end)
end)

describe("pariah.dispatch: sand", function()
  it("lays sand first where there is none, before the trace", function()
    reset({}, { sand = false, last = "bear", links = 2, exposed = true })
    pariah.dispatch()
    local e = entries()
    local s, t = index(e, "accursed eternity"), index(e, "trace ")
    expect(s ~= nil).toBeTrue()
    expect(s < t).toBeTrue()
  end)

  it("lays no sand where the sand line was seen, and lays it again in a new room", function()
    reset({}, { sand = false, last = "bear", links = 2 })
    fire("misc/014_Eternity_Sand.lua", { "Sand swirls into existence, scattering outward." })
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed eternity")).toBeNil()
    gmcp.Room.Info.num = 101
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed eternity") ~= nil).toBeTrue()
  end)

  it("lays no sand into a shield (ETERNITY is blocked by one, AB 2914): FISSURE", function()
    reset({ shield = true }, { sand = false, last = "bear", links = 2 })
    pariah.dispatch()
    local e = entries()
    expect(index(e, "accursed eternity")).toBeNil()
    expect(index(e, "trace fissure Saibel") ~= nil).toBeTrue()
    expect(index(e, "blood accelerate")).toBeNil()
  end)
end)

describe("pariah.dispatch: SCOURGE", function()
  local FOUR = { scytherus = true, haemophilia = true, pyramides = true }

  it("sends SCOURGE on its four conditions, with no burrow", function()
    reset(FOUR, { bleed = 205, last = "bear", links = 2, burrowed = false })
    pariah.dispatch()
    local e = entries()
    expect(index(e, "swarm scourge") ~= nil).toBeTrue()
    expect(index(e, "trace ")).toBeNil()
  end)

  it("sends no SCOURGE under 200 bleeding", function()
    reset(FOUR, { bleed = 150, last = "bear", links = 2 })
    pariah.dispatch()
    expect(index(entries(), "swarm scourge")).toBeNil()
  end)

  it("traces SCORPION last, when the other three pieces stand", function()
    reset({ haemophilia = true, pyramides = true }, { bleed = 205, last = "bear", links = 3 })
    pariah.dispatch()
    expect(index(entries(), "trace scorpion Saibel") ~= nil).toBeTrue()
  end)

  it("never traces SCORPION after itself", function()
    reset({ haemophilia = true, pyramides = true }, { bleed = 205, last = "scorpion", links = 4 })
    pariah.dispatch()
    expect(index(entries(), "trace scorpion")).toBeNil()
  end)
end)

describe("pariah.dispatch: voyria", function()
  local PLAGUED = { pyramides = true, flushings = true, rebbies = true, haemophilia = true }

  it("sends LATENCY with the trace before SCORPION (the logged order)", function()
    reset(PLAGUED, { last = "bear", links = 3, burrowed = true, exposed = true })
    pariah.dispatch()
    local e = entries()
    local l, s = index(e, "swarm latency"), index(e, "trace scorpion Saibel")
    expect(l ~= nil).toBeTrue()
    expect(s ~= nil and l < s).toBeTrue()
  end)

  -- Phase 3: voyria is incurable from the second ACCELERATE (the maintainer, 2026-12-17), so a passive has two moments
  -- to take it, not 13 s; the sim (AB reading of #111): Priest 78% without LATENCY, 96% with. Break-back (2026-12-17):
  -- with phase 1b's `not passive and` restored on the latency rung this sent no LATENCY.
  it("sends LATENCY against a passive-cure class too, and the row says why", function()
    reset(PLAGUED, { class = "priest", last = "bear", links = 3, burrowed = true, exposed = true })
    pariah.dispatch()
    expect(index(entries(), "swarm latency") ~= nil).toBeTrue()
    local why = table.concat(pariah.decide().why, " | ")
    expect(why:find("incurable after two ACCELERATEs", 1, true) ~= nil).toBeTrue()
  end)

  it("traces SCORPION while LATENCY runs and no voyria is up, then SERPENT after it", function()
    -- After SCORPION the graph allows only SERPENT; the rule that matters is the SCORPION while LATENCY runs.
    reset(PLAGUED, { last = "bear", links = 3, burrowed = true, latency = true })
    pariah.dispatch()
    expect(index(entries(), "trace scorpion Saibel") ~= nil).toBeTrue()
    reset(PLAGUED, { last = "scorpion", links = 4, burrowed = true, latency = true })
    pariah.dispatch()
    expect(index(entries(), "trace serpent Saibel") ~= nil).toBeTrue()
  end)

  it("sends ACCELERATE in every moment while voyria is up", function()
    for _ = 1, 2 do
      reset({ voyria = true, paralysis = true }, { last = "serpent", links = 5, latency = true })
      pariah.dispatch()
      expect(index(entries(), "blood accelerate Saibel") ~= nil).toBeTrue()
      clock = clock + 1.7
    end
  end)
end)

describe("pariah.dispatch: the plague by the victim's order", function()
  -- Break-back (2026-12-17): without the paralysis branch of pariah.pickPlague the paralysed target got rebbies.
  it("stings the plague cured last; pyramides first only while paralysis holds (AB 2880)", function()
    reset({}, { last = "bear", links = 2, exposed = true, burrowed = true })
    pariah.dispatch()
    expect(index(entries(), "swarm sting rebbies") ~= nil).toBeTrue()  -- 7: cured last by our order
    reset({ paralysis = true }, { last = "bear", links = 2, exposed = true, burrowed = true })
    pariah.dispatch()
    expect(index(entries(), "swarm sting pyramides") ~= nil).toBeTrue()
  end)

  it("takes the learned order over the package's", function()
    reset({ pyramides = true }, { last = "bear", links = 2, exposed = true, burrowed = true })
    ataxiaTemp.opponentOrder = { Saibel = { sandfever = 20, rebbies = 1 } }
    pariah.dispatch()
    expect(index(entries(), "swarm sting sandfever") ~= nil).toBeTrue()
  end)
end)

describe("pariah.dispatch: VIRULENCE goes alone", function()
  it("with both our arms out it is the only attack", function()
    reset({ rebbies = true, sandfever = true, flushings = true }, { ours = { brokenleftarm = true, brokenrightarm = true } })
    pariah.dispatch()
    local e = entries()
    expect(index(e, "virulence Saibel") ~= nil).toBeTrue()
    expect(index(e, "trace ")).toBeNil()
    expect(index(e, "swarm ")).toBeNil()
  end)
end)

describe("pariah.dispatch: ENSORCELL and the chase", function()
  it("ENSORCELLs only with no chain alive", function()
    reset({}, { blade = false })
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell Saibel") ~= nil).toBeTrue()
    reset({}, { blade = false, last = "bear", links = 2 })
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell")).toBeNil()
  end)

  it("on our sand, follows by ETERNITY in his direction and ARISE, not by walking", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2 })
    pariah.dispatch()
    local e = entries()
    expect(index(e, "accursed eternity east") ~= nil).toBeTrue()
    expect(index(e, "accursed arise Saibel") ~= nil).toBeTrue()
    for _, c in ipairs(e) do expect(c == "east").toBeFalse() end
    -- With no sand here, combatQueue's step walks after him.
    reset({}, { here = false, dir = "east", sand = false, last = "bear", links = 2 })
    pariah.dispatch()
    e = entries()
    expect(index(e, "accursed arise")).toBeNil()
    expect(e[4]).toBe("east")
    PREFIX = "g body;g gold;stand;"
  end)
end)

describe("pariah.dispatch: the review of 2026-12-16", function()
  it("a sand line that never comes: assumed sand, a second try after 10 s, then on without sand", function()
    reset({ pyramides = true }, { sand = false, last = "bear", links = 2, exposed = true, burrowed = true })
    local t0 = clock
    pariah.dispatch()
    expect(index(entries(), "accursed eternity") ~= nil).toBeTrue()
    expect(pariah.session().sand).toBeNil()  -- sent, not run yet
    fire("clean-up/001_Queue_Scanning.lua", { "[System]: Running queued free command: ACCURSED ETERNITY",
                                              "ACCURSED ETERNITY" })
    expect(pariah.session().sand.state).toBe("assumed")
    -- No sand line yet, 2 s later: no second ETERNITY; the round goes on (a sting rides the exposure).
    clock = t0 + 2
    pariah.session().exposedAt = clock
    sent = {}
    pariah.dispatch()
    local e = entries()
    expect(index(e, "accursed eternity")).toBeNil()
    expect(index(e, "swarm sting") ~= nil).toBeTrue()
    -- 11 s after the first with no line: the second try.
    clock = t0 + 11
    pariah.session().exposedAt = clock
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed eternity") ~= nil).toBeTrue()
    -- 11 s after the second, still no line: two tries in 60 s, so on without sand, and the row says why.
    clock = t0 + 22
    pariah.session().exposedAt = clock
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed eternity")).toBeNil()
    local why = table.concat(pariah.decide().why, " | ")
    expect(why:find("going on without it", 1, true) ~= nil).toBeTrue()
    -- 61 s after the first try it is pruned: the room may be tried again.
    clock = t0 + 61.5
    pariah.session().exposedAt = clock
    expect(pariah.decide().eq).toBe("accursed eternity")
    expect(#pariah.session().sandSends[100]).toBe(1)
  end)

  it("an ETERNITY whose queued command never runs counts neither try nor sand, and still cannot loop", function()
    reset({}, { sand = false, last = "bear", links = 2 })
    local t0 = clock
    pariah.dispatch()
    expect(index(entries(), "accursed eternity") ~= nil).toBeTrue()
    expect(pariah.session().sand).toBeNil()
    expect(pariah.session().sandTries[100]).toBeNil()
    clock = t0 + 2
    expect(pariah.decide().eq ~= "accursed eternity").toBeTrue()   -- waiting for its line
    clock = t0 + 5
    expect(pariah.decide().eq).toBe("accursed eternity")          -- no line in 4 s: one more send
  end)

  it("the sand line confirms the sand: no second try", function()
    reset({}, { sand = false, last = "bear", links = 2 })
    local t0 = clock
    pariah.dispatch()
    fire("misc/014_Eternity_Sand.lua", { "Sand swirls into existence, scattering outward." })
    expect(pariah.session().sand.state).toBe("confirmed")
    clock = t0 + 30
    expect(pariah.decide().eq ~= "accursed eternity").toBeTrue()
  end)

  it("with no room number no sand is kept or laid, and the row says why", function()
    reset({}, { sand = false, last = "bear", links = 2 })
    gmcp.Room.Info.num = nil
    pariah.stampSand()
    expect(pariah.session().sand).toBeNil()
    local d = pariah.decide()
    expect(d.eq ~= "accursed eternity").toBeTrue()
    expect(table.concat(d.why, " | "):find("no room number", 1, true) ~= nil).toBeTrue()
  end)

  it("a held or fast-pressed key never wipes the queued trace", function()
    reset({}, { last = "bear", links = 2, exposed = true })
    pariah.dispatch()
    expect(#sent > 0).toBeTrue()
    gmcp.Char = { Vitals = { bal = "0", eq = "1" } }
    sent = {}
    pariah.dispatch()
    expect(#sent).toBe(0)
    -- Our trace line clears the moment: the next press goes.
    pariah.stampTrace("jackal")
    pariah.dispatch()
    expect(#sent > 0).toBeTrue()
    -- With balance and equilibrium both back nothing is held, whatever the flag says.
    sent = {}
    gmcp.Char = { Vitals = { bal = "1", eq = "1" } }
    pariah.dispatch()
    expect(#sent > 0).toBeTrue()
  end)

  it("a target change keeps the sand of the room", function()
    reset({}, { last = "bear", links = 2 })
    expect(pariah.session().sand.room).toBe(100)
    target = "Other"
    expect(pariah.session().sand.room).toBe(100)
    target = "Saibel"
  end)

  it("an exposure older than the window does not pay for a builder", function()
    reset({}, { last = "bear", links = 2, exposed = true })
    pariah.session().exposedAt = clock - 7
    pariah.dispatch()
    expect(index(entries(), "swarm ")).toBeNil()
  end)

  it("an ARISE that brings us to him confirms the sand in the new room", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2 })
    pariah.dispatch()
    PREFIX = "g body;g gold;stand;"
    gmcp.Room.Info.num = 101
    targetIshere = true
    pariah.session().moment = nil
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed eternity")).toBeNil()
    expect(pariah.session().sand.state).toBe("confirmed")
    expect(pariah.session().sand.room).toBe(101)
  end)

  it("ARISE once per departure; no sight of him in 4 s: walk, and the sand is no longer counted", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2, sandState = "assumed" })
    local t0 = clock
    pariah.dispatch()
    expect(index(entries(), "accursed arise Saibel") ~= nil).toBeTrue()
    -- 2 s later, same departure: nothing (the ARISE may still take).
    clock = t0 + 2
    sent = {}
    pariah.dispatch()
    expect(#sent).toBe(0)
    -- 4.5 s later, not seen: the walk goes, no second ARISE, and the sand here is not counted.
    clock = t0 + 4.5
    sent = {}
    pariah.dispatch()
    local e = entries()
    expect(index(e, "accursed arise")).toBeNil()
    expect(e[4]).toBe("east")
    expect(pariah.session().sand.state).toBe("unconfirmed")
    -- Every later press walks too.
    clock = t0 + 7
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed arise")).toBeNil()
    PREFIX = "g body;g gold;stand;"
  end)

  it("no ARISE on assumed sand older than 60 s", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2, sandState = "assumed" })
    pariah.session().sand.at = clock - 61
    pariah.dispatch()
    local e = entries()
    expect(index(e, "accursed arise")).toBeNil()
    expect(e[4]).toBe("east")
    PREFIX = "g body;g gold;stand;"
  end)

  it("the trace line of another target does not move our chain", function()
    reset({}, { last = "bear", links = 2 })
    fire("misc/010_Traced_Logograph.lua", { "x", "the leaping jackal", "Other" })
    expect(pariah.session().last).toBe("bear")
  end)

  it("the decision row says when the order is the package's, not his", function()
    reset({ pyramides = true }, {})
    local _, why = pariah.pickPlague()
    expect(why:find("package priorities, not his order", 1, true) ~= nil).toBeTrue()
  end)

  it("pariah sand off stops ETERNITY, and the alias says the status", function()
    reset({}, { sand = false, last = "bear", links = 2 })
    local echoed = {}
    local keep = pariah.echo
    pariah.echo = function(x) echoed[#echoed + 1] = x end
    local src = assert(io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/212_Pariah_Sand.lua")):read("*a")
    matches = { "pariah sand off", "off" }
    assert(loadstring((src:gsub("^%-%-%[%[mudlet.-%]%]%-%-", ""))))()
    pariah.echo = keep
    expect(pariah.config.sand).toBeFalse()
    expect(echoed[1]:find("Sand (ETERNITY before the trace): off", 1, true) ~= nil).toBeTrue()
    pariah.dispatch()
    expect(index(entries(), "accursed eternity")).toBeNil()
    pariah.config.sand = true
  end)
end)

describe("pariah.dispatch: the stress review of 2026-12-16", function()
  it("one ENSORCELL per target: done on its queue line, or 4 s after; again for a new target", function()
    reset({}, { blade = false })
    local t0 = clock
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell Saibel") ~= nil).toBeTrue()
    -- 2 s later, no line: the press holds (a new round would wipe the queued ENSORCELL).
    clock = t0 + 2
    sent = {}
    pariah.dispatch()
    expect(#sent).toBe(0)
    -- Its queue line: the next press traces.
    fire("clean-up/001_Queue_Scanning.lua", { "[System]: Running queued free command: CRUX ENSORCELL SAIBEL",
                                              "CRUX ENSORCELL SAIBEL" })
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell")).toBeNil()
    expect(index(entries(), "trace ") ~= nil).toBeTrue()
    -- No line at all: done 4 s after the send.
    reset({}, { blade = false })
    local t1 = clock
    pariah.dispatch()
    clock = t1 + 4.5
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell")).toBeNil()
    -- A new target: the opener again.
    target = "Other"
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "crux ensorcell Other") ~= nil).toBeTrue()
    target = "Saibel"
  end)

  it("a walk or a room change ends a pending ARISE; seen sand expires after 180 s and on leaving", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2 })
    pariah.session().room = 100
    pariah.dispatch()
    expect(pariah.session().arise ~= nil).toBeTrue()
    -- We are moved to a room where the target is not: no sand is confirmed there.
    gmcp.Room.Info.num = 105
    dir_left = nil
    pariah.session().moment = nil
    sent = {}
    pariah.dispatch()
    expect(pariah.session().arise).toBeNil()
    expect(pariah.session().sand).toBeNil()
    PREFIX = "g body;g gold;stand;"
    -- Seen sand counts 180 s in its room: ETERNITY lasts 3 minutes (classleads 79, 2021). Break-back (2026-12-17): with
    -- SAND_CONFIRMED back at 120 the sand of 150 s ago was laid again.
    reset({}, { last = "bear", links = 2 })
    pariah.session().room = 100
    pariah.session().sand.at = clock - 150
    expect(pariah.decide().eq ~= "accursed eternity").toBeTrue()
    pariah.session().sand.at = clock - 181
    expect(pariah.decide().eq).toBe("accursed eternity")
  end)

  it("a walk after another departure ends the pending ARISE: the room we walk into is not confirmed", function()
    PREFIX = "g body;g gold;stand;east;"
    reset({}, { here = false, dir = "east", last = "bear", links = 2 })
    pariah.session().room = 100
    pariah.dispatch()                       -- ARISE east, pending
    expect(pariah.session().arise ~= nil).toBeTrue()
    PREFIX = "g body;g gold;stand;west;"
    dir_left = "west"
    pariah.session().sand = nil             -- no counted sand now: the round walks west
    pariah.session().moment = nil
    sent = {}
    pariah.dispatch()
    expect(index(entries(), "accursed arise")).toBeNil()
    gmcp.Room.Info.num = 102
    targetIshere, dir_left = true, nil
    PREFIX = "g body;g gold;stand;"
    pariah.session().moment = nil
    sent = {}
    pariah.dispatch()
    expect(pariah.session().sand == nil or pariah.session().sand.state ~= "confirmed").toBeTrue()
  end)

  it("stress: presses every 1.5 s for 120 s with no game line repeat no command 5 times (the trace aside)", function()
    for _, opts in ipairs({ { blade = false, sand = false }, { sand = false, here = false, dir = "east" },
                            { blade = false, sand = false, class = "priest" } }) do
      if opts.here == false then PREFIX = "g body;g gold;stand;east;" end
      reset({}, opts)
      local counts = {}
      local stop = clock + 120
      while clock < stop do
        sent = {}
        pariah.dispatch()
        for _, c in ipairs(sent) do
          local cmd = c:gsub("^queue addclearfull free ", ""):gsub("^queue add free ", "")
          local prefix = cmd == "g body" or cmd == "g gold" or cmd == "stand" or cmd == "east"
            or cmd == "wield left knife" or cmd == "unwield right"
          if not prefix and not cmd:find("^trace ") then counts[cmd] = (counts[cmd] or 0) + 1 end
        end
        clock = clock + 1.5
      end
      for cmd, n in pairs(counts) do
        if n >= 5 then error("stress: '" .. cmd .. "' sent " .. n .. " times with no game line") end
      end
      PREFIX = "g body;g gold;stand;"
    end
  end)
end)

describe("pariah.dispatch: voyria incurable from the second ACCELERATE (the maintainer, 2026-12-17)", function()
  local LINE = "misc/013_Accelerate.lua"
  affTimers = affTimers or {}
  utf8 = utf8 or { char = function() return "" end }
  deleteLine = deleteLine or function() end
  affDuration = affDuration or function() return 0 end

  -- Break-back (2026-12-17): with both name checks removed (misc/013 isTargeted, pariah.stampAccelerate) the line
  -- naming Other counted on Saibel; either check alone holds it.
  it("counts ACCELERATE lines on our target with voyria up, not on another name or without voyria", function()
    reset({ voyria = true, paralysis = true }, { last = "serpent", links = 5, latency = true })
    fire(LINE, { "x", "Other" })
    expect(pariah.session().accels).toBe(0)
    fire(LINE, { "x", "Saibel" })
    expect(pariah.session().accels).toBe(1)
    expect(pariah.voyriaIncurable()).toBeFalse()
    fire(LINE, { "x", "Saibel" })
    expect(pariah.voyriaIncurable()).toBeTrue()
    reset({}, { last = "serpent", links = 5 })
    fire(LINE, { "x", "Saibel" })
    expect(pariah.session().accels).toBe(0)
  end)

  -- Break-back (2026-12-17): with VOYRIA_INCURABLE at 3 the row after two ACCELERATEs said "incurable from the second".
  it("the decision row says when voyria is incurable, and ACCELERATE goes on every moment", function()
    reset({ voyria = true, paralysis = true }, { last = "serpent", links = 5, latency = true })
    local d = pariah.decide()
    expect(d.reason:find("incurable from the second", 1, true) ~= nil).toBeTrue()
    pariah.session().accels = 2
    d = pariah.decide()
    expect(d.eq).toBe("blood accelerate Saibel")
    expect(d.reason:find("voyria is incurable (2 ACCELERATEs)", 1, true) ~= nil).toBeTrue()
  end)

  -- Break-back (2026-12-17): without `S.accels = 0` when voyria is gone, a new voyria started at "incurable".
  it("a cured voyria starts the count again", function()
    reset({ voyria = true }, { last = "serpent", links = 5, latency = true })
    pariah.session().accels = 2
    held.voyria = nil
    pariah.decide()
    expect(pariah.session().accels).toBe(0)
  end)

  -- The review of phase 3 (2026-12-17), LOW 3: a stale count read a new voyria as incurable.
  -- Break-back (2026-12-17): with stampAccelerate counting only while voyria is held (its old `if` without `else`), an
  -- ACCELERATE line with no voyria left the count at 2.
  it("an ACCELERATE with no voyria held, or the check itself, starts the count again", function()
    reset({}, { last = "serpent", links = 5 })
    pariah.session().accels = 2
    fire(LINE, { "x", "Saibel" })
    expect(pariah.session().accels).toBe(0)
    pariah.session().accels = 2
    expect(pariah.voyriaIncurable()).toBeFalse()
    expect(pariah.session().accels).toBe(0)
  end)

  -- Break-back (2026-12-17): without the pariah.stampVoyriaGone line in 394_Sipped_Something (and in
  -- 401_Target_Has_Died for the second half) the count stayed at 2.
  it("the target's sip that cures voyria, and his death, start the count again", function()
    reset({ voyria = true }, { last = "serpent", links = 5 })
    pariah.session().accels = 2
    pariah.state.latencyTimer = nil
    passiveFailsafe, rw2h, ataxia_targetHealthRaised = nil, nil, function() end
    fire("394_Sipped_Something.lua", { "x", "Saibel", "an immunity vial" })
    expect(pariah.session().accels).toBe(0)
    reset({ voyria = true }, { last = "serpent", links = 5 })
    pariah.session().accels = 2
    ataxia_resetTargetBals, twohanded_resetFractures = function() end, function() end
    expandAlias, ataxia_paused, ataxia_isClass = function() end, function() return false end, function() return false end
    resetStatesV3, shikudo = nil, nil
    fire("401_Target_Has_Died.lua", { "Saibel has been slain by Bob.", "Saibel", "Bob" })
    expect(pariah.session().accels).toBe(0)
  end)

  it("the kill factor goes into the decision row", function()
    reset({ haemophilia = true, pyramides = true }, { bleed = 205, last = "bear", links = 3, exposed = true, burrowed = true })
    local d = pariah.decide()
    expect(d.kf).toBe("kill factor: SCOURGE 1, voyria 11 moments (no opponent model)")
  end)
end)

-- PHASE 4 (2026-12-18): what the round reads from the live opponent model (ataxia/014). Each case stubs the model's
-- answer by its contract; the reading is the code under test.
local function stubModel(ranks, src, conf, habits)
  ataxiaOpponent = {
    rank = function(name, aff) return ranks[aff], conf or 0.7, src or "MODEL" end,
    confident = function() return (src or "MODEL") == "MODEL", conf or 0.7, "stub" end,
    habit = function(name, h) return (habits or {})[h] end,
  }
end

describe("pariah phase 4: the plague by its herb (pariah.config.herbPick)", function()
  -- His learned order: ginseng first (haemophilia 1), flushings cured last of the plagues by its own rank.
  local ORDER = { haemophilia = 1, scytherus = 2, rebbies = 3, pyramides = 9, mycalium = 10, sandfever = 15, flushings = 20 }

  -- Break-back (2026-12-18): with pariah.config.herbPick false (the phase 3 pick) the round stung flushings.
  it("does not sting flushings while he holds haemophilia and eats ginseng first: his ginseng takes it at random", function()
    reset({ pyramides = true, haemophilia = true }, { last = "bear", links = 2, exposed = true, burrowed = true })
    ataxiaTemp.opponentOrder = { Saibel = ORDER }
    stubModel(ORDER)
    local p, why = pariah.pickPlague()
    expect(p).toBe("sandfever")
    expect(why:find("not flushings", 1, true) ~= nil).toBeTrue()
    expect(why:find("MODEL conf 0.70", 1, true) ~= nil).toBeTrue()
    pariah.config.herbPick = false
    expect((pariah.pickPlague())).toBe("flushings")
    pariah.config.herbPick = true
    ataxiaOpponent = nil
  end)

  it("with no ginseng affliction held, flushings is his last again", function()
    reset({ pyramides = true }, { last = "bear", links = 2, exposed = true, burrowed = true })
    ataxiaTemp.opponentOrder = { Saibel = ORDER }
    expect((pariah.pickPlague())).toBe("flushings")
  end)

  it("a held affliction the order does not rank changes nothing (the package's table names only the plagues here)", function()
    reset({ asthma = true }, { last = "bear", links = 2, exposed = true, burrowed = true })
    expect((pariah.pickPlague())).toBe("rebbies")
  end)
end)

describe("pariah phase 4: the kill factor reads his order (source MODEL only)", function()
  -- Break-back (2026-12-18): with the KF_GINSENG_FIRST term removed, SCOURGE read 1 here.
  it("adds two moments to SCOURGE when he cures haemophilia and thinned blood before pyramides", function()
    reset({ haemophilia = true, pyramides = true }, { bleed = 205, last = "bear", links = 3, exposed = true, burrowed = true })
    stubModel({ haemophilia = 2, scytherus = 3, pyramides = 9 })
    local d = pariah.decide()
    expect(d.kf:find("SCOURGE 3,", 1, true) ~= nil).toBeTrue()
    expect(d.kf:find("source MODEL conf 0.70", 1, true) ~= nil).toBeTrue()
    expect(d.kf:find("he eats ginseng first", 1, true) ~= nil).toBeTrue()
    ataxiaOpponent = nil
  end)

  it("never from the DEFAULT order: the package's order says nothing about him", function()
    reset({ haemophilia = true, pyramides = true }, { bleed = 205, last = "bear", links = 3, exposed = true, burrowed = true })
    stubModel({ haemophilia = 2, scytherus = 3, pyramides = 9 }, "DEFAULT", 0.2)
    local d = pariah.decide()
    expect(d.kf:find("SCOURGE 1,", 1, true) ~= nil).toBeTrue()
    expect(d.kf:find("source DEFAULT", 1, true) ~= nil).toBeTrue()
    ataxiaOpponent = nil
  end)
end)

describe("pariah phase 4: NEST by what he does with FITNESS", function()
  -- Break-back (2026-12-18): with pariah.fitnessWanted returning the class row alone, the Monk who never used FITNESS
  -- still got NEST.
  it("a FITNESS class that had 30 s of chances and never used it gets no NEST, and the row says why", function()
    reset({ pyramides = true, haemophilia = true, paralysis = true, asthma = true },
      { bleed = 205, class = "monk", last = "bear", links = 1 })
    stubModel({}, "DEFAULT", 0, { ["unused:Fitness"] = 1 })
    local want, why = pariah.fitnessWanted("monk")
    expect(want).toBeFalse()
    expect(why:find("unused:Fitness", 1, true) ~= nil).toBeTrue()
    local d = pariah.decide()
    expect(d.logo == "nest").toBeFalse()
    local said = false
    for _, w in ipairs(d.why) do if w:find("never used FITNESS", 1, true) then said = true end end
    expect(said).toBeTrue()
    ataxiaOpponent = nil
  end)

  it("he used FITNESS: NEST stays; with no model, the class row decides", function()
    stubModel({}, "DEFAULT", 0, { ["unused:Fitness"] = 0 })
    expect((pariah.fitnessWanted("monk"))).toBeTrue()
    expect((pariah.fitnessWanted("magi"))).toBeTrue()
    ataxiaOpponent = nil
    expect((pariah.fitnessWanted("monk"))).toBeTrue()
    expect((pariah.fitnessWanted("magi"))).toBeFalse()
  end)
end)

describe("pariah session state: stamped from first-person lines", function()
  it("the trace, epitaph, exposure, burrow and latency lines write ataxiaTemp.pariah", function()
    reset({}, {})
    local S = pariah.session()
    fire("misc/010_Traced_Logograph.lua", { "x", "the savage bear", "Saibel" })
    expect(S.last).toBe("bear")
    fire("misc/011_Epitaph_Length.lua", { "x", "3" })
    expect(S.links).toBe(3)
    fire("misc/012_Expose.lua", { "x", "Saibel" })
    expect(S.exposed).toBeTrue()
    fire("misc/008_Lost_Expose.lua", { "x", "Saibel" })
    expect(S.exposed).toBeFalse()
    multimatches = { { "", "swarm burrow pyramides Saibel" }, { "", "Saibel" } }
    fire("misc/006_Burrowed.lua", { "x", "Saibel" })
    expect(S.burrowed).toBeTrue()
    fire("misc/007_Unburrowed.lua", { "x" })
    expect(S.burrowed).toBeFalse()
    fire("misc/005_Latency.lua", { "x", "Saibel" })
    expect(S.latencyUntil > clock).toBeTrue()
  end)

  it("a new target starts clean", function()
    reset({}, { last = "bear", links = 3, exposed = true })
    target = "Other"
    local S = pariah.session()
    expect(S.links).toBe(0)
    expect(S.exposed).toBeFalse()
    target = "Saibel"
  end)
end)

for k, v in pairs(saved) do _G[k] = v end
