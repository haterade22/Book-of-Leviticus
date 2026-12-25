-- test_ground_runes_2026_12_22.lua -- the Runewarden's ground runes (v4.7.821: basher/002, mnemosyne/024 "Uruz rune" and "Dagaz rune").
--
-- User, 2026-12-22: "we should use dagaz and uruz runes for tougher situations, for example, when we have to hit or run or flee ...
-- for a maximum of 3". The rows of the room and the sketch lines below are CAPTURED (OURS, the wade records of 2026-12-22).
--
-- The REAL code runs, and the real triggers (157, 164, clean-up/001). One Lua state: every global is restored at the end.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LEV = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local ok, err = pcall(function()
local clock = 50000
getEpoch = function() return clock end
local timers, sent, rows = {}, {}, {}
tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end return true end
send = function(c) sent[#sent + 1] = tostring(c) end
ataxiaEcho = function() end
leviEcho = function() end
cecho = function() end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. tostring(why) end
ataxia_paused = function() return false end
ataxia_escapeOwnsEq, ataxiaBasher_classRiderHeld = nil, nil
ataxiaWades, ataxiaWhy = nil, nil
local curable, hp, dens = 0, 60, 0
ataxia_randomCurableCount = function() return curable end
battleRage_Timers = {}
target = 501
gmcp = { Room = { Info = { area = "", name = "A narrow viaduct", num = 56565, details = {} } },
         Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" }, Defences = {} },
         IRE = { Target = { Info = { hpperc = "90%", id = "501" } } } }
ataxia = { settings = { separator = ";" }, vitals = { mp = 9000, maxmp = 10000 }, afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher, ataxiaTemp, ataxiaTables = {}, {}, {}
ataxiaBoonUse = nil
local MAP, SW = { current = 56565, _ripple = 5 }, { state = "idle" }
ataxia.mnemosyne = { map = MAP, run = { ripple = 5 }, swarm = SW, explore = { on = true }, _denizenCount = function() return dens end }
local ok2, err2 = pcall(function()
  dofile(SCR .. "basher/001_Bashing_Functions.lua")
  dofile(SCR .. "basher/002_Class_Bashing.lua")
  dofile(SCR .. "mnemosyne/024_Boon_Use.lua")
end)
if not ok2 then error(err2) end
ataxiaBasher_safeHpp = function() return hp end
ataxia_randomCurableCount = function() return curable end
ataxiaBasher_classRiderHeld = function() return nil end
local U = ataxiaBoonUse

-- A real trigger file: its patterns on the line, then its body with `matches` and `line`.
local function trigger(file)
  local fh = io.open(file, "rb"); local text = fh:read("*a"); fh:close()
  local body = assert(loadstring(text, file))
  return { fire = function(_, l, above)
    getLineNumber = function() return 7 end
    getLines = function(a, b) return (a == 6 and b == 7) and { above or "A narrow viaduct.", l } or {} end
    if not TL.anyMatches(TL.patterns(file), l) then return false end
    line, matches = l, { l, l:match("sketching an? (%w+) rune") or l:match("SKETCH (%w+) ON GROUND") }
    body()
    return true
  end }
end
local BEGUN = trigger(LEV .. "mnemosyne/157_Ground_Rune_Begun.lua")
local SEEN = trigger(LEV .. "mnemosyne/164_Ground_Runes_Seen.lua")
local ROW = "The sun shines brightly overhead. A rune like a lightning bolt has been sketched into the ground here. "
  .. "A rune that looks like a nail has been sketched into the ground here. A razor-beaked falcon looms overhead, seeking prey."

local function advance(s)
  local to = clock + s
  for i = 1, #timers do
    local x = timers[i]
    if x.f and x.at <= to then clock = math.max(clock, x.at); local f = x.f; x.f = nil; f() end
  end
  clock = to
end
local function room(n) gmcp.Room.Info.num = n; MAP.current = n end
local function reset()
  clock = clock + 1000
  timers, sent, rows = {}, {}, {}
  curable, hp, dens = 0, 60, 0
  ataxiaTemp = { denizenState = {} }
  ataxiaBasher.inMnemosyne, ataxiaBasher.uruzAt, ataxiaBasher.dagazAt, ataxiaBasher.shielded, ataxiaBasher.paused = true, nil, nil, nil, nil
  ataxia.afflictions = {}
  ataxia.settings.boonUse = nil
  gmcp.Char.Status.class = "Runewarden"
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  gmcp.IRE.Target.Info.hpperc = "90%"
  MAP._ripple, MAP._glanceSkip = 5, nil
  for k in pairs(SW) do SW[k] = nil end
  SW.state = "idle"
  mnemHammerAndNail = nil
  room(56565)
end
local function saw(text) for _, c in ipairs(sent) do if c == text then return true end end return false end
local URUZ, DAGAZ = "queue add eqbal sketch uruz on ground", "queue add eqbal sketch dagaz on ground"

describe("the runes of each room", function()
  it("a room that we come back to in the same ripple keeps its rune, a new ripple has none", function()
    reset(); dens = 3
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    expect(BEGUN:fire("You begin sketching an uruz rune on the ground.")).toBeTrue()
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    room(64889)
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    BEGUN:fire("You begin sketching an uruz rune on the ground.")
    room(56565)
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    MAP._ripple = 6
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  it("outside the tower only the room we stand in counts", function()
    reset(); ataxiaBasher.inMnemosyne = nil; dens = 3
    ataxiaBasher_groundRuneBegun("uruz")
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    room(2); expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    room(56565); expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  it("the room's own row names them, and a glance next door does not", function()
    reset()
    MAP._glanceSkip = { dir = "n", at = clock }
    SEEN:fire(ROW)
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue()
    clock = clock + 4 -- a glance that printed no exits line: its mark ends by itself
    expect(SEEN:fire(ROW)).toBeTrue()
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeFalse()
    expect((ataxiaBasher_groundRuneFree("sowulu"))).toBeFalse()
    expect((ataxiaBasher_groundRuneFree("dagaz"))).toBeTrue()
  end)

  it("two steps in one packet: the first room's row is not the second room's (2026-12-22 15:45:53)", function()
    reset(); room(64889) -- GMCP is already back next door
    SEEN:fire(ROW, "Standing upon the shores of starlight.")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue()
    SEEN:fire("The sky darkens with the onset of night. A rune that looks like a nail has been sketched into the ground here.", "A narrow viaduct.")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue()
    expect((ataxiaBasher_groundRuneFree("sowulu"))).toBeFalse()
    gmcp.Room.Info.name = "Upon shimmering sands (indoors)"
    SEEN:fire(ROW, "Upon shimmering sands. (indoors)")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeFalse()
    gmcp.Room.Info.name = "A narrow viaduct"
  end)

  it("the row's word and the sketch's word are one rune", function()
    reset()
    SEEN:fire("A rune resembling a horse has been sketched into the ground here.")
    BEGUN:fire("You begin sketching a raido rune on the ground.")
    BEGUN:fire("You begin sketching an uruz rune on the ground.")
    expect((ataxiaBasher_groundRuneFree("dagaz"))).toBeTrue() -- two lie here, not three
  end)

  it("a row that counts replaces what we knew", function()
    reset(); ataxiaBasher_groundRuneBegun("uruz")
    SEEN:fire("A rune that looks like a nail has been sketched into the ground here.")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue()
  end)

  it("the game says that the rune lies here already", function()
    reset()
    expect(BEGUN:fire("There is no need to duplicate runes.")).toBeTrue()
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue() -- no run line: whose answer it is we do not know
    BEGUN:fire("[System]: Running queued equilibrium command: SKETCH URUZ ON GROUND")
    clock = clock + 5
    BEGUN:fire("There is no need to duplicate runes.")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeTrue() -- an old run line owns no answer
    BEGUN:fire("[System]: Running queued equilibrium command: SKETCH URUZ ON GROUND")
    BEGUN:fire("There is no need to duplicate runes.")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeFalse()
    expect((ataxiaBasher_groundRuneFree("sowulu"))).toBeTrue()
  end)

  it("two of one kind is the game's answer too", function()
    reset()
    BEGUN:fire("[System]: Running queued balance command: SKETCH SOWULU ON GROUND")
    expect(BEGUN:fire("There may not be more than two of a single type of rune per room.")).toBeTrue()
    expect((ataxiaBasher_groundRuneFree("sowulu"))).toBeFalse()
  end)

  it("a sketch that never begins is given up for a minute, not for the ripple", function()
    reset(); dens = 3
    for _ = 1, 9 do ataxiaBasher_rwUruz(";"); clock = clock + 1 end
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    expect((ataxiaBasher_groundRuneFree("uruz"))).toBeFalse()
    clock = clock + 61
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
  end)

  it("three at most, Homebound's raido counted", function()
    reset()
    SEEN:fire(ROW)
    expect((ataxiaBasher_groundRuneFree("dagaz"))).toBeTrue()
    BEGUN:fire("You begin sketching a raido rune on the ground.")
    local free, why = ataxiaBasher_groundRuneFree("dagaz")
    expect(free).toBeFalse()
    expect(why:find("three runes", 1, true) ~= nil).toBeTrue()
  end)

  it("the row's raido and the sketched raido are one rune", function()
    reset()
    BEGUN:fire("You begin sketching a raido rune on the ground.")
    SEEN:fire("A rune resembling a horse has been sketched into the ground here.")
    ataxiaBasher_groundRuneBegun("uruz")
    expect((ataxiaBasher_groundRuneFree("dagaz"))).toBeTrue()
  end)
end)

describe("in the fight", function()
  it("uruz goes with one follower in the room where we wait for them", function()
    reset(); dens = 1
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    SW.state, SW.funnelRoom = "funnel", 56565
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    SW.funnelRoom = 1
    expect(ataxiaBasher_rwUruz(";")).toBe("")
  end)

  it("uruz goes in a long fight with much of the target left", function()
    reset(); dens = 1
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    for _ = 1, 9 do clock = clock + 1; expect(ataxiaBasher_rwUruz(";")).toBe("") end
    clock = clock + 1
    gmcp.IRE.Target.Info.hpperc = "39%"
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    gmcp.IRE.Target.Info.hpperc = "40%"
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    hp = 80; expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    hp = 81; expect(ataxiaBasher_rwUruz(";")).toBe("") -- v4.7.829: at 80% or more it never paid
    curable = 3; expect(ataxiaBasher_rwDagaz(";")).toBe("sketch dagaz on ground;") -- and dagaz does not wait for a rune that is not due
    hp = 80; expect(ataxiaBasher_rwDagaz(";")).toBe("")
    dens, hp = 3, 100; expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;") -- three: at any health (the maintainer's rule)
    dens, hp, curable = 1, 60, 0
    clock = clock + 6 -- no round for 6 s: that fight ended
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    clock = clock + 4
    expect(ataxiaBasher_rwUruz(";")).toBe("")
  end)

  it("dagaz goes at three afflictions, after uruz, and not where we do not stay", function()
    reset(); dens = 3; curable = 3
    expect(ataxiaBasher_rwDagaz(";")).toBe("")
    ataxiaBasher_groundRuneBegun("uruz")
    expect(ataxiaBasher_rwDagaz(";")).toBe("sketch dagaz on ground;")
    curable = 2
    expect(ataxiaBasher_rwDagaz(";")).toBe("")
    ataxiaBasher.dagazAt = 2
    expect(ataxiaBasher_rwDagaz(";")).toBe("sketch dagaz on ground;")
    dens = 1
    expect(ataxiaBasher_rwDagaz(";")).toBe("")
  end)

  it("the class round carries dagaz once uruz lies here", function()
    reset(); dens = 3; curable = 4
    ataxia.vitals.rage, ataxiaBasher.battlerage = 0, { Runewarden = { raze = "shiver 501" } }
    ataxia.vitals.knight = "Sword and Shield"
    local cmd = ataxiaBasher_runewardenBashing()
    expect(cmd:find("sketch uruz on ground", 1, true) ~= nil).toBeTrue()
    expect(cmd:find("sketch dagaz", 1, true)).toBeNil()
    ataxiaBasher_groundRuneBegun("uruz")
    expect(ataxiaBasher_runewardenBashing():find("sketch dagaz on ground", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("in a wait our balance is free", function()
  it("the bloodshield, and a heal, go before the rune", function()
    reset(); SW.state, SW._hitRun = "funnel", {}
    local keepReady, ready = ataxiaBasher_bloodshieldReady, true
    ataxiaBasher_bloodshieldReady = function() return ready end
    expect(U.wait("in the hit-and-run wait")).toBeFalse()
    ready = false
    for i = 1, 12 do -- twelve names: `pairs` gives no order, so one name could pass by luck
      local name = "Test heal " .. i
      U.RULES[name] = { boon = name, held = function() return true end, command = "heal", uses = "eq", mana = 0, reserve = 0, blocks = {},
        due = function() return true, "a test" end }
      sent = {}
      expect(U.wait("in the hit-and-run wait")).toBeTrue()
      expect(saw("queue add eq heal")).toBeTrue(); expect(saw(URUZ)).toBeFalse()
      U.RULES[name] = nil
    end
    expect(U.wait("in the hit-and-run wait")).toBeTrue()
    expect(saw(URUZ)).toBeTrue()
    ataxiaBasher_bloodshieldReady = keepReady
  end)

  it("the fight's round and the sweep's step never ask, and write no row", function()
    reset(); SW.state = "funnel"; ataxia.settings.boonUse = false -- the next question would refuse aloud
    for _, kind in ipairs({ "round", "step", "clear" }) do
      local ok1, _, quiet = U.ready("Uruz rune", kind)
      expect(ok1).toBeFalse(); expect(quiet).toBeTrue()
    end
  end)

  it("not in the air, and with no target of its own a recovery heals to recoverAt", function()
    reset(); SW.state, SW.flying, SW.flightConfirmed = "funnel", true, true
    expect(U.wait("in the funnel room's wait")).toBeFalse()
    SW.state, SW.flying, SW._cfg, hp = "recovering", nil, function() return { recoverAt = 95 } end, 83
    expect(U.wait("in the ground recovery")).toBeTrue()
  end)

  it("a recovery lays uruz, then dagaz when an affliction is on us", function()
    reset(); SW.state, SW.recoverTarget = "recovering", 85
    curable = 1
    expect(U.wait("in the ground recovery")).toBeTrue()
    expect(saw(URUZ)).toBeTrue(); expect(saw(DAGAZ)).toBeFalse()
    U.onRan("SKETCH URUZ ON GROUND")
    BEGUN:fire("You begin sketching an uruz rune on the ground.")
    gmcp.Char.Vitals.bal = "0"; advance(0.6)
    expect(ataxiaTemp.boonUse["Uruz rune"].landed).toBe(1)
    expect(U.wait("in the ground recovery")).toBeFalse()
    gmcp.Char.Vitals.bal = "1"; advance(1)
    expect(U.wait("in the ground recovery")).toBeTrue()
    expect(saw(DAGAZ)).toBeTrue()
  end)

  it("a recovery that is nearly over lays no uruz; its last affliction gets dagaz only when health needs nothing", function()
    reset(); SW.state, SW.recoverTarget = "recovering", 85
    hp = 81
    expect(U.wait("x")).toBeFalse()
    hp = 80
    expect(U.wait("x")).toBeTrue()
    reset(); SW.state, SW.recoverTarget = "recovering", 85
    hp, curable = 95, 1
    expect(U.wait("x")).toBeTrue()
    expect(saw(DAGAZ)).toBeTrue(); expect(saw(URUZ)).toBeFalse()
    reset(); SW.state, SW.recoverTarget = "recovering", 85
    hp, curable = 95, 0
    expect(U.wait("x")).toBeFalse()
  end)

  it("a funnel gets uruz at full health too; the room next door of a hit and run from 90% down, and dagaz there does not wait for it", function()
    reset(); SW.state = "funnel"; hp = 100
    expect(U.wait("in the funnel room's wait")).toBeTrue()
    expect(saw(URUZ)).toBeTrue()
    reset(); SW.state, SW._hitRun, hp = "funnel", {}, 91
    expect(U.wait("in the hit-and-run wait")).toBeFalse()
    curable = 1
    expect(U.wait("in the hit-and-run wait")).toBeTrue()
    expect(saw(DAGAZ)).toBeTrue(); expect(saw(URUZ)).toBeFalse()
    reset(); SW.state, SW._hitRun, hp, curable = "funnel", {}, 90, 1
    expect(U.wait("in the hit-and-run wait")).toBeTrue()
    expect(saw(URUZ)).toBeTrue(); expect(saw(DAGAZ)).toBeFalse()
  end)

  it("not with a denizen here, off balance, paralysed, another class, switched off, or outside the tower", function()
    local function none(f) reset(); SW.state = "funnel"; curable = 2; f(); U.wait("x"); expect(#sent).toBe(0) end
    none(function() dens = 1 end)
    none(function() SW.state = "idle" end)
    none(function() gmcp.Char.Vitals.bal = "0" end)
    none(function() ataxia.afflictions.paralysis = true end)
    none(function() gmcp.Char.Status.class = "Infernal" end)
    none(function() ataxia.settings.boonUse = false end)
    none(function() ataxiaBasher.inMnemosyne = nil end)
    none(function() SEEN:fire(ROW); BEGUN:fire("You begin sketching a dagaz rune on the ground.") end)
  end)

  it("never holds the sweep's step and never makes a round", function()
    reset(); hp, curable = 50, 3
    expect(U.beforeStep("before the next step")).toBeFalse()
    expect(U.round()).toBeNil()
    expect(#sent).toBe(0)
  end)

  it("not with a broken limb: the game refuses the sketch", function()
    for _, a in ipairs({ "brokenleftarm", "brokenrightleg", "damagedrightarm", "mangledleftleg" }) do
      reset(); SW.state, SW.recoverTarget = "recovering", 90
      ataxia.afflictions[a] = 1; U.wait("in the recovery"); expect(saw(URUZ)).toBeFalse()
      ataxia.afflictions[a] = nil; U.wait("in the recovery"); expect(saw(URUZ)).toBeTrue()
    end
  end)

  it("where uruz comes too late, dagaz does not wait for it", function()
    for _, h in ipairs({ { 82, 85 }, { 90, 85 }, { 88, 95 } }) do
      reset(); SW.state, SW.recoverTarget, hp, curable = "recovering", h[2], h[1], 2
      U.wait("in the recovery"); expect(saw(DAGAZ)).toBeTrue(); expect(saw(URUZ)).toBeFalse()
    end
    reset(); SW.state, SW.recoverTarget, hp, curable = "recovering", 85, 80, 2
    U.wait("in the recovery"); expect(saw(DAGAZ)).toBeFalse(); expect(saw(URUZ)).toBeTrue()
  end)

  it("two refusals rest it for a minute, not for the ripple", function()
    reset(); SW.state = "funnel"; hp = 100
    for _ = 1, 2 do
      expect(U.wait("x")).toBeTrue()
      U.onRan("SKETCH URUZ ON GROUND"); advance(1); advance(5)
    end
    expect(U.wait("x")).toBeFalse()
    advance(61)
    expect(U.wait("x")).toBeTrue()
  end)
end)

-- The two deaths of 2026-12-23 (12:37:27, 12:38:11): three giant honey bees, about 830 damage a second each, 13,800 health.
local function bees(n, blow)
  ataxia.vitals.maxhp, ataxia.vitals.hp = 13800, 13800
  dens = n
  SW._kindsHere = function() local t = {}; for i = 1, n do t[i] = "giant honey bee" end return t end
  ataxiaMobs = { expect = function() return { blow = blow or 1660, every = 2 } end }
  ataxiaBasher_dmgSamples, ataxiaBasher_incSamples = {}, {}
end
describe("a rune that cannot pay is not sketched (two deaths, 2026-12-23)", function()
  it("three bees: no uruz and no dagaz; three weak denizens: uruz first, as the maintainer wants", function()
    reset(); bees(3); curable = 3
    expect(math.floor(ataxiaBasher_roomRatePct() * 10)).toBe(97) -- 0.54 of the 18% that the blows add up to
    expect(ataxiaBasher_rwUruz(";")).toBe("")
    ataxiaBasher_groundRuneBegun("uruz")
    expect(ataxiaBasher_rwDagaz(";")).toBe("")
    reset(); bees(3, 500)
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    ataxiaBasher_groundRuneBegun("uruz"); curable = 3
    bees(3, 700); expect(ataxiaBasher_rwDagaz(";")).toBe("")   -- 4.1% a second: over dagaz's 3
    bees(3, 200)
    expect(ataxiaBasher_rwDagaz(";")).toBe("sketch dagaz on ground;")
  end)
  it("OUR RECORDS (basher/020, 021): the bees stop uruz, the ordinary rooms of three do not", function()
    local function three(name, max, ripple)
      reset(); bees(3); ataxiaMobs, ataxia.vitals.maxhp, ataxia.mnemosyne.run.ripple = nil, max, ripple
      dofile(SCR .. "basher/020_Denizen_Blows_Data.lua"); dofile(SCR .. "basher/021_Denizen_Blows.lua")
      SW._kindsHere = function() return { name, name, name } end
      expect(ataxiaMobs.expect(name) ~= nil).toBeTrue()
      return ataxiaBasher_rwUruz(";")
    end
    local bee, buckawn, vampire = three("a giant honey bee", 13803, 29), three("a buckawn swordsman", 13803, 30), three("a nascent vampire", 33620, 64)
    local handmaiden = three("a dryad handmaiden", 13803, 20)
    ataxia.mnemosyne.run.ripple = 5
    expect(bee).toBe(""); expect(vampire).toBe("")
    expect(buckawn).toBe("sketch uruz on ground;"); expect(handmaiden).toBe("sketch uruz on ground;")
  end)
  it("what hits us now counts too, for denizens that we have not measured", function()
    reset(); bees(3); ataxiaMobs, ataxiaBasher.enabled = nil, true
    expect(ataxiaBasher_rwUruz(";")).toBe("sketch uruz on ground;")
    ataxiaBasher_recordDamage(1500); clock = clock + 1.5; ataxiaBasher_recordDamage(1500); clock = clock + 1.5
    local uruz = ataxiaBasher_rwUruz(";")
    ataxiaBasher.enabled = nil
    expect(uruz).toBe("")
  end)
  it("BISECT with a way out waiting: TWO real bees are a hard room too (the whole sum counts)", function()
    reset(); bees(2); ataxiaMobs, ataxia.mnemosyne.run.ripple = nil, 29
    dofile(SCR .. "basher/020_Denizen_Blows_Data.lua"); dofile(SCR .. "basher/021_Denizen_Blows.lua")
    ataxia.vitals.maxhp, mnemThunderclap = 13803, true
    SW._kindsHere = function() return { "a giant honey bee", "a giant honey bee" } end
    local real, free = ataxiaBasher_classRiderHeld, ataxiaBasher_rwBisect()
    ataxiaBasher_classRiderHeld = function() return "a pull's hit" end
    local held = ataxiaBasher_rwBisect()
    ataxiaBasher_classRiderHeld, mnemThunderclap, ataxia.mnemosyne.run.ripple = real, nil, 5
    expect(free).toBe("bisect 501"); expect(held).toBeNil()
  end)
  it("BISECT gives way to the short swing when a way out waits behind it in such a room", function()
    reset(); bees(3); mnemThunderclap = true
    expect(ataxiaBasher_rwBisect()).toBe("bisect 501")
    local real = ataxiaBasher_classRiderHeld
    ataxiaBasher_classRiderHeld = function() return "the escape owns the equilibrium: a pull's hit" end
    local hard = ataxiaBasher_rwBisect()
    bees(3, 300)
    local soft = ataxiaBasher_rwBisect()
    ataxiaBasher_classRiderHeld, mnemThunderclap = real, nil
    expect(hard).toBeNil()
    expect(soft).toBe("bisect 501")
  end)
end)

describe("a strayed pet is recalled after the fight", function()
  dofile(SCR .. "basher/005_Falcon_Cooldowns.lua")
  local FARLINE = "Your falcon is too far away for you to command like that."
  local function pet() reset(); ataxiaBasher.enabled = true end
  local function stray(p) line, matches = FARLINE, { FARLINE, p or "falcon" }; dofile(LEV .. "runie_dom/022_Pet_Too_Far.lua") end
  it("not while a denizen is here, nor in the middle of a tactic; then once", function()
    pet(); dens = 2
    stray(); stray()
    expect(saw("falcon recall")).toBeFalse()
    dens, SW.state = 0, "funnel"; advance(2)
    expect(saw("falcon recall")).toBeFalse()
    SW.state = "idle"; advance(2); advance(2); advance(2)
    local n = 0
    for _, c in ipairs(sent) do if c == "falcon recall" then n = n + 1 end end
    expect(n).toBe(1)
  end)
  it("never without balance or equilibrium, nor with a step on its way: it would run in the next room", function()
    for _, v in ipairs({ { bal = false, eq = true }, { bal = true, eq = false } }) do
      pet(); ataxia.vitals.bal, ataxia.vitals.eq = v.bal, v.eq
      stray(); advance(2); expect(saw("falcon recall")).toBeFalse()
      ataxia.vitals.bal, ataxia.vitals.eq = true, true
      ataxia.mnemosyne.explore.moving = true; advance(2); expect(saw("falcon recall")).toBeFalse()
      ataxia.mnemosyne.explore.moving, ataxia.mnemosyne.explore.settling = nil, true; advance(2); expect(saw("falcon recall")).toBeFalse()
      ataxia.mnemosyne.explore.settling = nil; advance(2); expect(saw("falcon recall")).toBeTrue()
    end
    ataxia.vitals.bal, ataxia.vitals.eq = nil, nil
  end)
  it("the whistle ends the wait; a recall that was wiped goes again", function()
    local function n() local c = 0; for _, x in ipairs(sent) do if x == "falcon recall" then c = c + 1 end end return c end
    pet(); stray(); advance(9); expect(n()).toBe(1); advance(3); expect(n()).toBe(2)
    dofile(LEV .. "runie_dom/021_Pet_Recall_Redeploy.lua")
    advance(12); advance(12); expect(n()).toBe(2)
    expect(ataxiaTemp.petStray).toBeNil()
    pet(); stray(); for _ = 1, 40 do advance(5) end; expect(n()).toBe(3) -- no whistle: three times, not for ever
    pet(); ataxiaBasher.enabled = nil; stray(); for _ = 1, 20 do advance(5) end; expect(n()).toBe(1) -- not hunting: once
    pet(); dens = 3; stray(); ataxiaBasher.enabled = nil; for _ = 1, 20 do advance(5) end; expect(n()).toBe(0)
  end)
  it("the hyena: a maul that she obeys ends it, a refused one does not, and each refusal gives the maul back", function()
    local function far() dofile(LEV .. "373_Hyena_Too_Far.lua") end
    pet(); dens = 2; far()
    clock = clock + 3; ataxiaBasher_hyenaMaulCooldown(); far(); expect(ataxiaBasher.hyenaMaulReady).toBeTrue()
    advance(2); advance(2); dens = 0; advance(2); expect(saw("hyena recall")).toBeTrue()
    pet(); dens = 2; far(); clock = clock + 3; ataxiaBasher_hyenaMaulCooldown()
    clock = clock + 2; dens = 0; advance(2); advance(2); expect(saw("hyena recall")).toBeFalse()
  end)
  it("an order that she obeys ends the wait, and the wait has an end", function()
    pet(); dens = 2; stray()
    ataxiaBasher_falconRakeCooldown(); dens = 0; advance(2)
    expect(saw("falcon recall")).toBeFalse()
    pet(); dens = 2; stray()
    for _ = 1, 160 do advance(2) end
    dens = 0; advance(2)
    expect(saw("falcon recall")).toBeFalse()
    expect(ataxiaTemp.petStray).toBeNil()
  end)
  it("in a quiet room, or with the basher off, at once; the hyena through her own trigger", function()
    pet(); stray(); expect(saw("falcon recall")).toBeTrue()
    pet(); ataxiaBasher.enabled, dens = nil, 2; stray(); expect(saw("falcon recall")).toBeTrue()
    pet(); stray("hyena"); expect(saw("hyena recall")).toBeFalse()
    dofile(LEV .. "373_Hyena_Too_Far.lua"); expect(saw("hyena recall")).toBeTrue()
    expect(ataxiaBasher.hyenaMaulReady).toBeTrue()
  end)
end)

-- q37, 2026-12-24: only a login that found an Infernal called the hyena and sent the channels of the armour.
describe("the start of an Infernal's hunt", function()
  dofile(SCR .. "basher/005_Falcon_Cooldowns.lua")
  local BOTH = "hellforge channel relentless;hellforge channel conqueror"
  local UP = { relentless = "Your relentless drive for the dominion of the one true Lord consumes you.",
    conqueror = "The weak shall serve beneath the whip and all shall bend the knee." }
  local ENDS, PITILESS = "Your relentless drive regresses to less extreme levels.", "The pitiless fury of Evil descends upon you."
  local oldGmcp, oldMaintainer, oldArm = gmcp, ataxia_isMaintainer, ataxia_selfArmOut
  local function start(class, his)
    gmcp = oldGmcp; reset(); ataxiaBasher.enabled = true
    ataxia.vitals.bal, ataxia.vitals.eq = nil, nil
    gmcp = { Char = { Status = { class = class or "Infernal" } } }
    ataxia_isMaintainer, ataxia_selfArmOut = function() return his ~= false end, function() return false end
  end
  local function n(what) local c = 0; for _, x in ipairs(sent) do if x == what then c = c + 1 end end return c end
  local function out() return table.concat(sent, "|") end
  local CHANNEL = trigger(LEV .. "843_Hellforge_Channels.lua")
  local function up(which) expect(CHANNEL:fire(UP[which])).toBeTrue() end

  it("both channels at once in a quiet room, again after 10 s without an answer, three times at the most", function()
    start(); expect(ataxiaBasher_infernalStart()).toBeTrue(); expect(n(BOTH)).toBe(1)
    advance(9); expect(n(BOTH)).toBe(1); advance(2); expect(n(BOTH)).toBe(2)
    for _ = 1, 20 do advance(10) end; expect(n(BOTH)).toBe(3)
    ataxiaBasher_infernalStart(); expect(n(BOTH)).toBe(4) -- the next hunt asks again
    start(); ataxiaBasher_infernalStart(); advance(11); ataxiaBasher_infernalStart(); expect(n(BOTH)).toBe(3) -- also one that begins inside the wait
    for _ = 1, 20 do advance(10) end; expect(n(BOTH)).toBe(5)
    start(); dens = 1; ataxiaBasher_infernalStart(); ataxiaBasher_infernalStart(); dens = 0; advance(2); expect(n(BOTH)).toBe(1) -- one wait, not two
  end)
  it("the game's line ends it, and only what is missing goes again", function()
    start(); ataxiaBasher_infernalStart(); up("relentless"); advance(10)
    expect(n(BOTH)).toBe(1); expect(n("hellforge channel conqueror")).toBe(1)
    up("conqueror"); for _ = 1, 5 do advance(10) end; expect(#sent).toBe(2)
    local ok, why = ataxiaBasher_infernalStart(); expect(ok).toBeFalse(); expect(why).toBe("both are up"); expect(#sent).toBe(2)
  end)
  it("a third channel of his took the place of one: both go again at the next hunt, not in this fight", function()
    for _, l in ipairs({ ENDS, PITILESS }) do
      start(); ataxiaBasher_infernalStart(); up("relentless"); up("conqueror"); sent = {}; clock = clock + 6
      expect(CHANNEL:fire(l)).toBeTrue(); for _ = 1, 5 do advance(10) end; expect(#sent).toBe(0)
      expect(ataxiaBasher_infernalStart()).toBeTrue(); expect(out()).toBe(BOTH)
    end
  end)
  it("our own CONQUEROR pushes out an older RELENTLESS: it goes again in this hunt", function()
    start(); ataxiaBasher_infernalStart(); expect(CHANNEL:fire(ENDS)).toBeTrue(); up("conqueror"); sent = {}
    advance(11); expect(out()).toBe("hellforge channel relentless")
  end)
  it("not with a denizen here, in a tactic, with a step on its way, off balance or with an arm out", function()
    local E = ataxia.mnemosyne.explore
    for _, hold in ipairs({ { function() dens = 1 end, function() dens = 0 end }, { function() SW.state = "funnel" end, function() SW.state = "idle" end },
      { function() E.moving = true end, function() E.moving = nil end }, { function() ataxia.vitals.bal = false end, function() ataxia.vitals.bal = true end },
      { function() ataxia_selfArmOut = function() return true end end, function() ataxia_selfArmOut = function() return false end end } }) do
      start(); hold[1](); ataxiaBasher_infernalStart(); advance(2); advance(2); expect(#sent).toBe(0)
      hold[2](); advance(2); expect(n(BOTH)).toBe(1)
    end
    ataxia.vitals.bal, ataxia.vitals.eq = nil, nil
    start(); dens = 1; ataxiaBasher_infernalStart(); for _ = 1, 151 do advance(2) end; dens = 0; advance(2); expect(#sent).toBe(0) -- the wait has an end
  end)
  it("nobody else sends any: another player, another class, no hunt", function()
    start("Infernal", false); ataxiaBasher_infernalStart(); expect(#sent).toBe(0)
    start("Runewarden"); ataxiaBasher_infernalStart(); expect(#sent).toBe(0)
    start(); ataxiaBasher.enabled = nil; ataxiaBasher_infernalStart(); expect(#sent).toBe(0)
    start(); dens = 1; ataxiaBasher_infernalStart(); ataxiaBasher.enabled = nil; dens = 0; advance(2); expect(#sent).toBe(0)
  end)
  it("the hyena is called once after a class switch, in a quiet room; the whistle and the next start call no second one", function()
    start("Infernal", false); ataxiaTemp.hyenaAway = true; dens = 2; ataxiaBasher_infernalStart(); expect(#sent).toBe(0)
    dens = 0; advance(2); expect(n("hyena recall")).toBe(1); dofile(LEV .. "runie_dom/021_Pet_Recall_Redeploy.lua")
    clock = clock + 60; ataxiaBasher_infernalStart(); expect(n("hyena recall")).toBe(1)
    start("Infernal", false); ataxiaTemp.hyenaAway = true; ataxiaBasher_infernalStart(); clock = clock + 400; advance(1)
    local before2 = n("hyena recall"); ataxiaBasher_infernalStart(); expect(n("hyena recall")).toBe(before2) -- no answer: not at each start again
    start("Infernal", false); ataxiaTemp.hyenaAway = true; dofile(LEV .. "runie_dom/021_Pet_Recall_Redeploy.lua") -- the end of Dragonform calls her itself
    ataxiaBasher_infernalStart(); expect(n("hyena recall")).toBe(0)
  end)
  it("the hyena is still away when the hunt ended before a quiet room: the next one calls her", function()
    start("Infernal", false); ataxiaTemp.hyenaAway = true; dens = 1; ataxiaBasher_infernalStart()
    ataxiaBasher.enabled = nil; advance(2); expect(#sent).toBe(0)
    ataxiaBasher.enabled = true; dens = 0; clock = clock + 5; ataxiaBasher_infernalStart(); expect(n("hyena recall")).toBe(1)
  end)
  gmcp, ataxia_isMaintainer, ataxia_selfArmOut = oldGmcp, oldMaintainer, oldArm
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
