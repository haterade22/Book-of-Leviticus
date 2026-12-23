-- test_shaman_wave_b2.lua -- Shaman wave B2 (2026-12-17): the class blocker read by its affliction, slickness first
-- in the invoke slot, the solo swiftcurse weave and its bound, the curse count on our curse line, the coagulation
-- refusal, slickness by COAGULATION on the group lock engine, and classlead #451's longer VODUN STATUS line.
--
-- Loads the REAL engine (ataxia/012), the REAL Shaman offense (shaman/028) and the REAL bodies of the triggers
-- shaman/001, shaman/012, 403 and ataxia/008. Each fix was chosen by the solo simulator (tools/sim/shaman, MODEL) or a
-- record, and each test names its break-back. Files share ONE Lua state: every global is restored at the end.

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
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local function readFile(path)
  local f = assert(io.open(path, "r")); local t = f:read("*a"); f:close()
  return t
end
-- A trigger's body: the Lua after its YAML header, as Mudlet runs it.
local function trigBody(path)
  local t = readFile(TRIG .. path)
  return assert(loadstring(assert(t:match("%]%]%-%-\r?\n(.*)$")), path))
end
-- A trigger's first pattern, as written in its header.
local function trigPattern(path)
  return readFile(TRIG .. path):match("%- pattern: ([^\n]*)")
end

local ok, err = pcall(function()

ataxiaGroupLock, shamanOffense = nil, nil
ataxiaTemp = {}
local clock = 100
getEpoch = function() return clock end
local echoes = {}
ataxiaEcho = function(s) echoes[#echoes + 1] = s end
registerAnonymousEventHandler = nil
assert(pcall(dofile, ENGINE))
local G = ataxiaGroupLock

local affs, bound, sent
local function setup(opts)
  opts = opts or {}
  shamanOffense = nil
  assert(pcall(dofile, SHAMAN))
  target = "Nikolais"
  affs = {}
  for _, a in ipairs(opts.affs or {}) do affs[a] = true end
  tAffs, tBals = { bleed = opts.bleed or 0 }, {}
  affConfigV3, haveAffV3, getAffProbabilityV3 = nil, nil, nil
  haveAff = function(a) return affs[a] and true or false end
  local word, name = opts.blockerWord or "weariness", opts.blockerName or "weariness"
  getLockingAffliction = function(kind) return kind == "name" and name or word end
  combatQueue = function() return "" end
  curseCharge = opts.charge
  ataxiaTemp = { canJinx = opts.jinx or false, coagulate = opts.coagulate or false, bloodlet = opts.bloodlet or false,
                 relapse = true }
  ataxia = { playersHere = { "Nikolais" }, settings = {}, afflictions = {} }
  gmcp = nil
  bound = {}
  for _, s in ipairs(opts.bound or {}) do bound[s] = true end
  shaman = { spiritisbound = function(s) return bound[s] and true or false end }
  shamanOffense.state.mode = opts.mode or "lock"
  shamanOffense.state.strategy = opts.mode or "lock"
  shamanOffense.state.dollTarget = "Nikolais"
  shamanOffense.state.swiftFired, shamanOffense.state.jinxUsedThisCycle = false, false
  -- the weave's attempt lives on ataxiaTemp (reset just above)
  ataxia_isFriend, ataxiaNDB_getClass, ataxiaNDB_getCitizenship = nil, nil, nil
  sent = {}
  -- A send that counts as the send wrapper does (misc_scripts/031 sendSerial).
  send = function(c) sent[#sent + 1] = c; ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  echoes = {}
end
local TRUELOCK = { "asthma", "anorexia", "slickness", "impatience", "paralysis" }
local function plus(list, extra)
  local out = {}
  for _, a in ipairs(list) do out[#out + 1] = a end
  for _, a in ipairs(extra or {}) do out[#out + 1] = a end
  return out
end

-- -------------------------------------------------------------------------------------------------------------
-- The class blocker is read by its AFFLICTION (fork "fixclass"). getLockingAffliction() is the curse word: hasAff
-- of "plague" (voyria), "stupid", "reckless" or "paralyse" is never true, so a truelock never reached "finish".
-- Break-back: computeStrategy with `getLockingAffliction()` in the hasAff test -> "classlock" forever.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: the class blocker by its affliction", function()
  it("an Apostate (plague -> voyria) with voyria held and the truelock: finish, not classlock", function()
    setup({ affs = plus(TRUELOCK, { "voyria" }), blockerWord = "plague", blockerName = "voyria" })
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("finish")
  end)
  it("an unknown target (no database: 'paralyse' for both) with the truelock held: finish", function()
    setup({ affs = TRUELOCK, blockerWord = "paralyse", blockerName = "paralyse" })
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("finish")
    local w, n = shamanOffense.classBlocker()
    expect(w).toBe("paralyse")
    expect(n).toBe("paralysis")
  end)
  it("voyria missing: classlock sends the curse WORD", function()
    setup({ affs = TRUELOCK, blockerWord = "plague", blockerName = "voyria", charge = 5 })
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("classlock")
    expect(shamanOffense.buildAttack()).toBe("swiftcurse Nikolais plague")
  end)
  it("the group round's blocker entry reads the affliction too (no endless 'paralyse' for an unknown target)", function()
    setup({ mode = "group", affs = { "impatience", "asthma", "paralysis", "weariness", "clumsiness" },
            blockerWord = "paralyse", blockerName = "paralyse" })
    shamanOffense.state.mode = "damage"   -- GROUP_PRIORITY's own order, no engine
    expect((shamanOffense.selectGroupCurses())).toBe("stupid")
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- SLICK_FIRST (fork "slick"): slickness comes ONLY from coagulation, which needs the bleed bloodlet starts. Once
-- manaleech or confusion was up, soulrend took every invoke. Break-back: SLICK_FIRST = false (or the old order in
-- selectInvoke) -> "invoke soulrend" with slickness missing.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: slickness first in the invoke slot", function()
  it("manaleech up, slickness missing: bloodlet, not soulrend", function()
    setup({ affs = { "manaleech", "asthma" }, bound = { "maligus", "teraile" } })
    expect(shamanOffense.canSoulrend()).toBeTrue()
    expect(shamanOffense.selectInvoke("paralysis")).toBe("invoke bloodlet Nikolais")
    expect(shamanOffense.selectBleedInvoke("paralysis")).toBe("invoke bloodlet Nikolais")
    expect(shamanOffense.canBreachRend()).toBeFalse()
  end)
  it("coagulation ready, confusion up, slickness missing: coagulation slickness", function()
    setup({ affs = { "confusion", "asthma", "haemophilia" }, bound = { "maligus", "aspar" }, bleed = 250 })
    expect(shamanOffense.selectInvoke("paralysis")).toBe("invoke coagulation slickness")
  end)
  -- The review's F9: held back only while THIS coagulation would give slickness (asthma up in solo). Break-back: the
  -- old gate (slickness missing alone) -> bloodlet.
  it("asthma missing (the coagulation would give impatience): soulrend is not held back", function()
    setup({ affs = { "confusion" }, bound = { "maligus", "teraile" } })
    expect(shamanOffense.selectCoagulationAff("paralysis")).toBe("impatience")
    expect(shamanOffense.selectInvoke("paralysis")).toBe("invoke soulrend")
  end)
  it("neither coagulation nor bloodlet ready: soulrend still goes", function()
    setup({ affs = { "manaleech" }, bound = { "maligus", "teraile" }, bloodlet = true })
    expect(shamanOffense.selectInvoke("paralysis")).toBe("invoke soulrend")
  end)
  it("slickness held: the shipped order (soulrend first, and the breach burst)", function()
    setup({ affs = { "manaleech", "asthma", "slickness" }, bound = { "maligus", "teraile" } })
    expect(shamanOffense.selectInvoke("paralysis")).toBe("invoke soulrend")
    expect(shamanOffense.canBreachRend()).toBeTrue()
  end)
  it("the switch off: the shipped order with slickness missing", function()
    setup({ affs = { "manaleech", "asthma" }, bound = { "maligus", "teraile" } })
    shamanOffense.SLICK_FIRST = false
    local inv = shamanOffense.selectInvoke("paralysis")
    shamanOffense.SLICK_FIRST = true
    expect(inv).toBe("invoke soulrend")
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- THE SEAL (the review's re-run, fork "seal"): asthma and impatience up, coagulation ready: anorexia carries the
-- coagulation's slickness. Break-back: SEAL = false -> the lock priority's next curse (clumsy), not anorexia.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: the seal (anorexia + coagulation slickness)", function()
  it("lock: curse Nikolais anorexia invoke coagulation slickness", function()
    setup({ affs = { "asthma", "impatience", "paralysis", "haemophilia" }, bound = { "aspar" }, bleed = 250, charge = 5 })
    expect(shamanOffense.buildAttack()).toBe("curse Nikolais anorexia invoke coagulation slickness")
  end)
  it("bleed mode the same", function()
    setup({ mode = "bleed", affs = { "asthma", "impatience", "paralysis", "haemophilia" }, bound = { "aspar" }, bleed = 250,
            charge = 5 })
    expect(shamanOffense.buildAttack()).toBe("curse Nikolais anorexia invoke coagulation slickness")
  end)
  it("coagulation not ready, or impatience missing: no seal", function()
    setup({ affs = { "asthma", "impatience", "paralysis", "haemophilia" }, bound = { "aspar" }, bleed = 150, charge = 5 })
    expect(shamanOffense.sealReady()).toBeFalse()
    setup({ affs = { "asthma", "paralysis", "haemophilia" }, bound = { "aspar" }, bleed = 250, charge = 5 })
    expect(shamanOffense.sealReady()).toBeFalse()
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- The solo weave (fork "weave"): a bare SWIFTCURSE speeds the next ten curses (record 1364). Bounded: two weaves
-- that LEFT with no charge line after them stop it, said once, until a charge line or a new target.
-- Break-backs: drop the solo weave block -> the first test gets a curse; drop weaveAllowed's limit -> the third
-- press weaves again; count the try at the build instead of the send -> the held round counts.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: the solo swiftcurse weave", function()
  it("lock, charge 0, no jinx: a bare swiftcurse", function()
    setup({ affs = { "paralysis" }, charge = 0 })
    expect(shamanOffense.buildAttack()).toBe("swiftcurse")
  end)
  it("each solo strategy weaves (bleed, damage, tzantza build) at charge 1", function()
    for _, mode in ipairs({ "bleed", "damage", "tzantza" }) do
      setup({ mode = mode, charge = 1 })
      getTzantzaAffs = function() return 0 end
      shamanOffense.computeStrategy()
      expect(shamanOffense.buildAttack()).toBe("swiftcurse")
    end
  end)
  it("a charged jinx goes first; charges left: no weave", function()
    setup({ affs = { "paralysis" }, charge = 0, jinx = true })
    expect(shamanOffense.buildAttack():find("^stand;jinx ") ~= nil).toBeTrue()
    setup({ affs = { "paralysis" }, charge = 5 })
    expect(shamanOffense.buildAttack():find("^curse Nikolais ") ~= nil).toBeTrue()
  end)
  it("a held key (presses 0.43 s apart, no line): the attempt starts at the FIRST send and does not move", function()
    setup({ affs = { "paralysis" }, charge = 0 })
    local shown = {}
    cecho = function(t) shown[#shown + 1] = t end
    local first = clock
    for _ = 1, 10 do
      shamanOffense.sendAttack(shamanOffense.buildAttack())
      clock = clock + 0.43
    end
    expect(ataxiaTemp.shamanWeaveAt).toBe(first)
    expect(sent[10]).toBe("queue addclear free swiftcurse")
    expect(table.concat(shown, "\n"):find("no charge line came", 1, true)).toBeNil()
  end)
  it("no charge line WEAVE_LAPSE s after the first send: the round curses, said once; a charge line ends it", function()
    setup({ affs = { "paralysis" }, charge = 0 })
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    clock = clock + shamanOffense.WEAVE_LAPSE
    local shown = {}
    cecho = function(t) shown[#shown + 1] = t end
    local next1 = shamanOffense.buildAttack()
    expect(next1 ~= "swiftcurse").toBeTrue()
    expect(next1:find("^curse Nikolais ") ~= nil).toBeTrue()
    expect(table.concat(shown, "\n")).toContain("no charge line came in 8 s")
    -- the game's count line (shaman/011 or 012) sets the count above 1: the attempt is over; at 1 again the weave goes
    curseCharge = 16
    shamanOffense.buildAttack()
    expect(ataxiaTemp.shamanWeaveAt).toBeNil()
    curseCharge = 1
    expect(shamanOffense.buildAttack()).toBe("swiftcurse")
  end)
  it("after the lapse, one new attempt may start WEAVE_RETRY s later (a stall heals, bounded)", function()
    setup({ affs = { "paralysis" }, charge = 0 })
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    clock = clock + shamanOffense.WEAVE_LAPSE + 1
    expect(shamanOffense.buildAttack() ~= "swiftcurse").toBeTrue()
    clock = clock + shamanOffense.WEAVE_RETRY
    expect(shamanOffense.buildAttack()).toBe("swiftcurse")
  end)
  it("a held round (target gone) starts nothing; a new target ends a stalled attempt (F8)", function()
    setup({ affs = { "paralysis" }, charge = 0 })
    ataxia.playersHere = { "Somebody" }
    for _ = 1, 3 do shamanOffense.sendAttack(shamanOffense.buildAttack()) end
    expect(#sent).toBe(0)
    expect(ataxiaTemp.shamanWeaveAt).toBeNil()
    ataxia.playersHere = { "Nikolais" }
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    clock = clock + shamanOffense.WEAVE_LAPSE
    expect(shamanOffense.buildAttack() ~= "swiftcurse").toBeTrue()
    target = "Bob"
    shamanOffense.state.dollTarget = "Bob"
    expect(shamanOffense.buildAttack()).toBe("swiftcurse")
  end)
  it("the group recharge (PRIORITY 4) has the same bound", function()
    setup({ mode = "group", affs = { "impatience" }, charge = 1 })
    shamanOffense.sendAttack(shamanOffense.buildAttack())
    clock = clock + shamanOffense.WEAVE_LAPSE
    expect(shamanOffense.buildAttack():find("^curse Nikolais ") ~= nil).toBeTrue()
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- The weave never goes before a kill step (the review's F2): the tzantza execute ("At six afflictions, death is
-- instantaneous") and the class blocker go out at a charge of 0 with no jinx. Break-back: the old condition
-- `strategy ~= "group"` -> a bare swiftcurse.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: no weave before a kill step", function()
  it("tzantza_execute at charge 0, no jinx: curse Nikolais tzantza", function()
    setup({ mode = "tzantza", charge = 0 })
    getTzantzaAffs = function() return 6 end
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("tzantza_execute")
    expect(shamanOffense.buildAttack()).toBe("curse Nikolais tzantza")
  end)
  it("classlock at charge 0, no jinx: the blocker's curse", function()
    setup({ affs = TRUELOCK, blockerWord = "plague", blockerName = "voyria", charge = 0 })
    shamanOffense.computeStrategy()
    expect(shamanOffense.state.strategy).toBe("classlock")
    expect(shamanOffense.buildAttack()).toBe("curse Nikolais plague")
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- The swiftcurse count is the game's (the review's F3): only SWIFTCURSE <target> <curse> spends a charge, and trigger
-- 012 reads what is left after each ("The swiftcurse is empowered with another 5 curses.", then a plain CURSE and its
-- invoke, then "another 4" at the next swiftcurse: kb/raw/logs/2026-11-14_zax_shaman-vs-nikolais_breach-soulrend_mtfwoA4F.txt
-- :188, :222, :308; ANOTHER PLAYER). Our curse line (shaman/001) leaves the count alone. Break-back: put the count-down
-- back in 001 -> 5 becomes 4 on a plain curse.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: the swiftcurse count is the game's", function()
  it("a plain curse line of ours leaves the count; trigger 012's real line sets it", function()
    setup({ charge = 5 })
    isTargeted = function(n) return n == target end
    tarAffed, erAff = function() end, function() end
    curseConvert = function(c) return c end
    partyrelay = nil
    expect(trigPattern("shaman/001_Curses.lua")).toBe("^You point an imperious finger at (\\w+), bringing the curse of (\\w+) down upon \\w+.$")
    matches = { "You point an imperious finger at Nikolais, bringing the curse of asthma down upon him.", "Nikolais", "asthma" }
    trigBody("shaman/001_Curses.lua")()
    expect(curseCharge).toBe(5)
    expect(trigPattern("shaman/012_Swiftcurse_Charges.lua")).toBe("^The swiftcurse is empowered with another (\\d+) curses.$")
    ataxiaBasher = { enabled = false }
    matches = { "The swiftcurse is empowered with another 4 curses.", "4" }
    trigBody("shaman/012_Swiftcurse_Charges.lua")()
    expect(curseCharge).toBe(4)
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- The coagulation refusal has ONE handler (the review's F5): trigger 403 (shaman/013, with the same pattern, ran first
-- in tree order and set the bleed under 140, so 403's erase of a missed haemophilia never fired; 013 is deleted).
-- Every trigger file with the refusal's pattern is found and run in tree order. Break-backs: an empty 403 body -> the
-- coagulation goes every round; drop the haemophilia erase -> haemophilia stays.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: the coagulation refusal (one handler)", function()
  local PAT = "^(\\w+) does not yet bleed enough for you to unleash the coagulation.$"
  -- Every trigger under src_new/triggers with this pattern, in path order (the tree order of one folder level).
  local function handlers()
    local out = {}
    local pipe = io.popen('git ls-files "src_new/triggers"')
    for path in pipe:lines() do
      if path:sub(-4) == ".lua" then
        local f = io.open(path, "r")
        if f then
          local src = f:read("*a"); f:close()
          if src:find("- pattern: " .. PAT, 1, true) then out[#out + 1] = path end
        end
      end
    end
    pipe:close()
    table.sort(out)
    return out
  end
  local function refuse(name)
    matches = { name .. " does not yet bleed enough for you to unleash the coagulation.", name }
    for _, path in ipairs(handlers()) do
      local t = readFile(path)
      assert(loadstring(assert(t:match("%]%]%-%-\r?\n(.*)$")), path))()
    end
  end
  it("exactly one trigger handles the line", function()
    local h = handlers()
    expect(#h).toBe(1)
    expect(h[1]).toBe(TRIG .. "403_Failsafe_Haemophilia.lua")
  end)
  it("one refusal at a believed 250 keeps haemophilia (group slickness stays reachable); a second within 60 s erases it", function()
    setup({ mode = "group", affs = { "impatience", "haemophilia" }, bound = { "aspar" }, bleed = 250, charge = 5 })
    expect(shamanOffense.buildAttack()).toContain("invoke coagulation slickness")
    isTargeted = function(n) return n == target end
    erAff = function(a) affs[a] = nil end
    ataxiaTemp.coagRefused = nil
    refuse("Nikolais")
    expect(affs.haemophilia).toBeTrue()
    expect(tAffs.bleed).toBe(99)
    expect(shamanOffense.groupSpec().cannot and shamanOffense.groupSpec().cannot.slickness).toBeNil()
    tAffs.bleed = 250                     -- the belief climbed back (teraile's +40 lines)
    refuse("Nikolais")
    expect(affs.haemophilia).toBeNil()
    expect(tAffs.bleed).toBe(0)
    expect(shamanOffense.buildAttack():find("coagulation", 1, true)).toBeNil()
  end)
  it("our bloodlet between two refusals makes the next one a first strike: haemophilia is kept", function()
    setup({ affs = { "haemophilia" }, bound = { "aspar" }, bleed = 250 })
    isTargeted = function(n) return n == target end
    erAff = function(a) affs[a] = nil end
    tarAffed = tarAffed or function(a) affs[a] = true end
    ataxiaTemp.coagRefused = nil
    refuse("Nikolais")
    expect(affs.haemophilia).toBeTrue()
    local b = readFile("src_new/triggers/levi_ataxia/for_levi/leviticus/shaman/004_Bloodlet.lua")
    local sendOld, ceOld = send, cecho
    send, cecho = function() end, function() end
    assert(loadstring(assert(b:match("%]%]%-%-\r?\n(.*)$"))))()
    send, cecho = sendOld, ceOld
    expect(ataxiaTemp.coagRefused).toBeNil()
    tAffs.bleed = 250
    refuse("Nikolais")
    expect(affs.haemophilia).toBeTrue()
  end)
  it("refused at a believed 120: haemophilia stays, the bleed falls to 99 (under the gate)", function()
    setup({ affs = { "haemophilia" }, bound = { "aspar" }, bleed = 120 })
    isTargeted = function(n) return n == target end
    erAff = function(a) affs[a] = nil end
    refuse("Nikolais")
    expect(affs.haemophilia).toBeTrue()
    expect(tAffs.bleed).toBe(99)
  end)
  it("another target's refusal changes nothing", function()
    setup({ affs = { "haemophilia" }, bound = { "aspar" }, bleed = 250 })
    isTargeted = function(n) return n == target end
    erAff = function(a) affs[a] = nil end
    refuse("Bob")
    expect(tAffs.bleed).toBe(250)
    expect(affs.haemophilia).toBeTrue()
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- Slickness by COAGULATION on the group lock engine (the reviewer's finding: the Shaman row lacked it, so a Shaman
-- group read "unreachable: slickness"). Aspar's record: "infect open wounds with disease ... impatience, paralysis,
-- asthma, slickness, anorexia, weariness, lethargy, and clumsiness" (kb/raw/abadmin/spiritlore_aspar_1934.txt).
-- Break-backs: drop slickness from groupSpec -> unreachable with a bleeding target; drop `cannot` -> reachable with
-- no aspar; drop the invoke charge -> slickness never streaks.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: slickness by coagulation on the group engine", function()
  local function allyOf(name, cls)
    ataxia.playersHere = { "Nikolais", name }
    ataxia_isFriend = function(n) return n == name end
    ataxiaNDB_getClass = function(n) return n == name and cls or "Unknown" end
  end
  it("the spec: no aspar, or no bleeding, says why; aspar and a bleeding target give the invoke", function()
    setup({ mode = "group" })
    expect(shamanOffense.groupSpec().cannot.slickness).toContain("aspar is not bound")
    setup({ mode = "group", bound = { "aspar" } })
    expect(shamanOffense.groupSpec().cannot.slickness).toContain("does not bleed")
    setup({ mode = "group", bound = { "aspar" }, affs = { "haemophilia" } })
    local spec = shamanOffense.groupSpec()
    expect(spec.cannot).toBeNil()
    expect(spec.pieces.slickness.invoke).toBeTrue()
    expect(shamanOffense.GROUP_SPEC.pieces.slickness).toBeNil()   -- the shared table is not changed
  end)
  it("a Monk ally (no slickness giver), the target bleeding, coagulation not ready yet: not unreachable; the engine curses", function()
    setup({ mode = "group", bound = { "aspar" }, affs = { "impatience", "haemophilia" }, bleed = 120, charge = 5 })
    allyOf("Brutus", "Monk")
    expect((shamanOffense.selectGroupCurses())).toBe("paralyse")
    local plan = shamanOffense.state.groupPlan
    expect(plan.unreachable).toBeNil()
    expect(plan.skipped.slickness).toContain("bleeding 120 (wants 200)")
  end)
  it("no aspar: still unreachable with that ally (GROUP_PRIORITY), as before", function()
    setup({ mode = "group", affs = { "impatience", "haemophilia" }, bleed = 250 })
    -- A Monk: a class with no slickness (the Blademaster's strikes give it since wave B2, a Psion's bloodfire since wave B3).
    allyOf("Brutus", "Monk")
    shamanOffense.selectGroupCurses()
    expect(table.concat(shamanOffense.state.groupPlan.unreachable or {}, ",")).toBe("slickness")
  end)
  -- Since 2026-12-17 the charge waits for the round's run line (shamanOffense.groupRan, clean-up/001).
  it("coagulation ready: the curse carries 'invoke coagulation slickness'; the round's run line charges both pieces", function()
    setup({ mode = "group", bound = { "aspar" }, affs = { "impatience", "haemophilia" }, bleed = 250, charge = 5 })
    allyOf("Brutus", "Monk")
    local atk = shamanOffense.buildAttack()
    expect(atk).toBe("curse Nikolais paralyse invoke coagulation slickness")
    shamanOffense.sendAttack(atk)
    expect((ataxiaTemp.groupLock.streaks.slickness or {}).n or 0).toBe(0)
    expect(shamanOffense.groupRan("CURSE NIKOLAIS PARALYSE INVOKE COAGULATION SLICKNESS")).toBeTrue()
    local st = ataxiaTemp.groupLock.streaks
    expect(st.slickness and st.slickness.n or 0).toBe(1)
    expect(st.paralysis and st.paralysis.n or 0).toBe(1)
  end)
  it("an ALLY Shaman is a slickness giver by its class row", function()
    expect(G.giverOf({ class = "Monk", pieces = {} }, { allies = { { name = "Agathon", class = "Shaman" } } },
      "slickness")).toBe("class Shaman")
    expect(G.giverOf({ class = "Shaman", pieces = {}, cannot = { slickness = "no aspar" } }, { allies = {} },
      "slickness")).toBeNil()
    expect(G.giverOf({ class = "Shaman", pieces = {} }, { allies = {} }, "slickness")).toBe("ours")
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- 2026-12-17: a changed round under the same queue line, and the charge on the game's run line. Prone, every Shaman
-- round is `queue addclear free lvfree` (combatQueue's `stand` makes it two pieces, ataxia_roundDeliver); the change
-- rides in `setalias`. The repeat rule (ataxia/003) compared the line alone, so the paralyse press was skipped and the
-- OLD asthma was charged at the send while the game ran paralyse. The REAL 003, the REAL send wrapper (031) and the REAL
-- pattern and body of clean-up/001 run here; the run line's shape: kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1836.
-- Break-backs: (a) compare the line alone in ataxia_roundRepeat (drop `r.body == body`): the paralyse press is skipped
-- and nothing is charged; (b) charge at the send again (shaman/028 before 2026-12-17): asthma, replaced before it ran,
-- is charged.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman: a changed round under the same queue line, charged on its run line (the REAL 003, 031, clean-up/001)", function()
  local QPATH = TRIG .. "clean-up/001_Queue_Scanning.lua"
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local QPATS = TL.patterns(QPATH)
  local queueTrig = trigBody("clean-up/001_Queue_Scanning.lua")
  local game
  local function wire()
    game = {}
    gmcp = { Char = { Status = { class = "Shaman" } } }
    ataxiaBasher = nil
    ataxia.settings = { separator = ";" }
    ataxia.vitals = { bal = false, eq = true }
    ataxia_sendWrapped, ataxia_rawSend = nil, nil
    send = function(c) game[#game + 1] = c end
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua"))
    ataxia_proneShieldFilter = function(out) return out end
    ataxiaTemp.traitGateSaid = true
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/031_Traits.lua")
    queue_Scan = function() end
    combatQueue = function() return "stand;" end   -- prone: the round is two pieces, so it goes by alias
  end
  local function runLine(cmd)
    matches = TL.captures(QPATS, "[System]: Running queued free command: " .. cmd)
    expect(matches ~= nil).toBeTrue()
    queueTrig()
  end
  local function queueLines()
    local n = 0
    for _, l in ipairs(game) do if l:find("^queue addclear") then n = n + 1 end end
    return n
  end
  local function streak(aff)
    local s = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
    return s and s.n or 0
  end
  local function press()
    shamanOffense.sendAttack(shamanOffense.buildAttack())
  end

  it("asthma, then paralyse 0.43 s later off balance: paralyse is sent; an identical press is not; LVFREE charges paralysis only", function()
    setup({ mode = "group", affs = { "impatience", "paralysis" } })
    wire()
    press()
    expect(game[#game]).toBe("queue addclear free lvfree")
    expect(ataxiaTemp.roundSend.aliases.lvfree.text).toBe("stand/curse Nikolais asthma")
    expect(streak("asthma")).toBe(0)               -- left, but not run: nothing charged yet
    affs.paralysis = nil                            -- paralysis cured: the engine's piece is paralysis again
    clock = clock + 0.43
    press()
    expect(ataxiaTemp.roundSend.aliases.lvfree.text).toBe("stand/curse Nikolais paralyse")
    expect(game[#game]).toBe("queue addclear free lvfree")
    expect(queueLines()).toBe(2)                    -- the changed body went: the serial rose
    clock = clock + 0.43
    press()                                         -- the same board: the same body, the repeat is not sent
    expect(queueLines()).toBe(2)
    expect(ataxiaTemp.roundRepeat.skipped).toBe(1)
    runLine("LVFREE")
    expect(streak("paralysis")).toBe(1)
    expect(streak("asthma")).toBe(0)               -- replaced in the queue before it ran: never charged
    runLine("LVFREE")                               -- no pending round any more: no second charge
    expect(streak("paralysis")).toBe(1)
  end)

  it("a held key: ten presses 0.43 s apart off balance, no run line, charge nothing; the one run line charges once", function()
    setup({ mode = "group", affs = { "impatience" } })
    wire()
    for _ = 1, 10 do press(); clock = clock + 0.43 end
    -- 4.3 s of presses: the same round goes again only after REPEAT_CAP (1.5 s, ataxia/003), the backstop for an unseen clear
    expect(queueLines()).toBe(3)
    expect(ataxiaTemp.roundRepeat.skipped).toBe(7)
    expect(streak("paralysis")).toBe(0)
    runLine("LVFREE")
    expect(streak("paralysis")).toBe(1)
  end)

  it("a run line on a target we left charges nothing; another command's run line leaves the pending round", function()
    setup({ mode = "group", affs = { "impatience" } })
    wire()
    press()
    runLine("EAT BLOODROOT")
    expect(ataxiaTemp.shamanGroupPending ~= nil).toBeTrue()
    target = "Bob"
    runLine("LVFREE")
    expect(streak("paralysis")).toBe(0)
    expect(ataxiaTemp.shamanGroupPending).toBeNil()
  end)
end)

-- -------------------------------------------------------------------------------------------------------------
-- Classlead #451 ("We'll give some bleed feedback on status, form tbd"): the VODUN STATUS line will grow. The pattern
-- (ataxia/008) ends after the mana, so a longer line still matches and the readout lives. No VODUN STATUS line is
-- captured in kb/raw: the old form is the pattern's own text, the new forms are guesses (live check 363).
-- Break-back: put back the `.$` end -> the longer forms do not match.
-- -------------------------------------------------------------------------------------------------------------
describe("Shaman wave B2: classlead #451, the longer VODUN STATUS line", function()
  local pat = trigPattern("ataxia/008_Vodun_Status.lua")
  -- PCRE -> Lua pattern for this one pattern: \w -> %w, \d -> %d (no other class in it).
  local lpat = pat and pat:gsub("\\w", "%%w"):gsub("\\d", "%%d")
  local function fire(line)
    local c = { line:match(lpat) }
    if #c == 0 then return false end
    -- Mudlet: matches[1] is what the pattern took (it ends at the mana); `line` is the whole line.
    matches = { line:match("^.-and a mana of %d+/%d+"), c[1], c[2], c[3], c[4] }
    _G.line = line
    trigBody("ataxia/008_Vodun_Status.lua")()
    return true
  end
  it("the pattern has no end anchor", function()
    expect(pat).toBe("^You gaze into the eyes of the doll and see that \\w+ has a health of (\\d+)/(\\d+) and a mana of (\\d+)/(\\d+)")
  end)
  it("today's line and the longer forms all match and give the mana", function()
    setup()
    deleteLine = function() end
    cecho = function() end
    local base = "You gaze into the eyes of the doll and see that Nikolais has a health of 3000/4000 and a mana of 2500/5000"
    for _, tail in ipairs({ ".", ", and is bleeding 230.", ". Nikolais is bleeding heavily.", " (bleeding: 230)." }) do
      manapercent = nil
      expect(fire(base .. tail)).toBeTrue()
      expect(manapercent).toBe(50)
    end
  end)
  -- The review's F6: deleteLine takes the whole line, so the text after the mana is shown after the readout. Break-back:
  -- drop the echo of the rest -> the bleed text is gone.
  it("the text after the mana is shown again; today's lone full stop shows nothing", function()
    setup()
    deleteLine = function() end
    local shown = {}
    cecho = function(t) shown[#shown + 1] = t end
    local base = "You gaze into the eyes of the doll and see that Nikolais has a health of 3000/4000 and a mana of 2500/5000"
    fire(base .. ", and is bleeding 230.")
    expect(#shown).toBe(2)
    expect(shown[2]).toContain("and is bleeding 230.")
    shown = {}
    fire(base .. ".")
    expect(#shown).toBe(1)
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
