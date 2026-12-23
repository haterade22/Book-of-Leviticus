-- Bard wave B3 (2026-12-18, the overnight class build; .claude/classes/bard.md "Kill routes (all)"): the solo refrain
-- order (asthma first, or the opponent model's own order while it is confident), the spec setting (board question
-- ach-16: Sagas ENDBRINGER or Woe SLITH), and the stall detector with its blocker switch (off by default).
-- Each case names its break-back: the regression that must make it fail (each was reverted once and seen to fail).
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local sent, raw, affs, clock, echoed, frame, rankCalls
local RD = 20 -- a rapier hit; the game value is learned live (limb/004), 20 is a fixture
local TRUELOCK = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true }

local function hitsAt(prepped)
  local h = {}
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    h[limb] = prepped[limb] and (100 - RD) or 0
  end
  return h
end

local function reset(opts)
  opts = opts or {}
  sent, raw, affs, clock, echoed, rankCalls = {}, {}, {}, 1000, {}, 0
  for k, v in pairs(opts.affs or {}) do affs[k] = v end
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp = "Bob", opts.tAffs or { crescendo = 1 }, {}
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob" }, afflictions = {} }
  ataxiaBasher = { enabled = false }
  ataxiaTables = { limbData = { bardRapier = RD } }
  lb = { Bob = { hits = hitsAt(opts.prepped or {}) } }
  gmcp = { Char = { Status = { class = "Bard" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxiaWhy, ataxia_proneShieldHolding = nil, nil, nil
  ataxiaOpponent, ataxiaOpponentData = opts.model, opts.data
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
  registerAnonymousEventHandler, raiseEvent = function() return 1 end, function() end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua")
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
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
local function skipped(name)
  for _, s in ipairs(frame.skips) do if s:find(name, 1, true) == 1 then return s end end
  return nil
end

-- A confident model whose learned order cures paralysis LAST (rank 9), slickness 5, asthma 2 (higher = cured later).
local function confidentModel(ranks)
  return {
    confident = function() return true, 0.7, "14.0 votes" end,
    rank = function(_, aff) rankCalls = rankCalls + 1; return ranks[aff], 0.7, "MODEL" end,
  }
end

describe("bard solo refrain order (wave B3)", function()
  -- Break-back: SOLO_LOCK_ORDER back to paralysis first, and the refrain is paean.
  it("no opponent model: the fixed order, asthma first (the default curing cures it last)", function()
    reset(); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm ode")
    expect(frame.pickWhy).toContain("order DEFAULT (no opponent model): asthma > paralysis > slickness")
  end)
  it("asthma held: paralysis next", function()
    reset({ affs = { asthma = true } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
  end)
  -- Break-back: drop the `soloOrder == "table"` branch, and the refrain stays ode.
  it("bard.config.soloOrder = table: paralysis first again", function()
    reset()
    bard.config.soloOrder = "table"
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
  end)
  -- Break-back: sort the ranks ascending (cured FIRST first), and the refrain is ode.
  it("a confident model: the piece he cures last goes first, and the decision row names the read", function()
    reset({ model = confidentModel({ paralysis = 9, slickness = 5, asthma = 2 }) }); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm paean")
    expect(frame.pickWhy).toContain("order source MODEL conf 0.70: he cures paralysis last")
  end)
  it("a confident model, paralysis held: slickness before asthma", function()
    reset({ affs = { paralysis = true }, model = confidentModel({ paralysis = 9, slickness = 5, asthma = 2 }) })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm ghazal")
  end)
  -- DEFAULT does not adapt (the overnight brief). Break-back: skip the confident() test, and the rank order wins (paean).
  it("a model that is not confident: the fixed order, and its rank is never read", function()
    local m = confidentModel({ paralysis = 9, slickness = 5, asthma = 2 })
    m.confident = function() return false, 0.25, "2.0 votes, 6 needed" end
    reset({ model = m }); logging()
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm ode")
    expect(rankCalls).toBe(0)
    expect(frame.pickWhy).toContain("model not confident: 2.0 votes, 6 needed")
  end)
  -- Break-back: call O.confident without pcall, and the round throws.
  it("a model that throws: the fixed order, the round still goes", function()
    reset({ model = { confident = function() error("boom") end, rank = function() error("boom") end } })
    bard.dispatchOne()
    expect(attack()).toBe("blade highsun Bob left arm ode")
  end)
  it("the group round keeps the table (paralysis first)", function()
    reset()
    expect(bard.selectRefrain(nil)).toBe("paean")
  end)
end)

describe("bard spec (board ach-16): ENDBRINGER for Sagas, SLITH for Woe", function()
  it("sagas (the default): recite endbringer", function()
    reset({ affs = TRUELOCK })
    bard.dispatchOne()
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
  -- Break-back: hard-code "recite endbringer" in specialRound or in ataxia_bardQueueRan.
  it("woe: recite slith; its run line starts a 16 s voice clock", function()
    reset({ affs = TRUELOCK })
    bard.config.spec = "woe"
    bard.dispatchOne()
    expect(sent[1]).toBe("queue addclearfull freestand recite slith Bob")
    expect(ataxia_bardQueueRan("FREESTAND RECITE SLITH BOB")).toBeTrue()
    expect(ataxiaTemp.bardVoiceAt).toBe(clock)
    clock = clock + 10
    expect(bard.voiceLeft()).toBe(6)
  end)
end)

describe("bard stall detector (wave B3)", function()
  local NEAR = { impatience = true, asthma = true, slickness = true } -- missing: paralysis, anorexia
  -- A clock of game state, not of presses. Break-back: a clock that does not wait (secs = 999), and the presses stall it.
  it("a held key: 30 presses in 10 s do not stall; 15 s after impatience was first seen it is stalled", function()
    reset({ affs = NEAR })
    for _ = 1, 30 do bard.dispatchOne(); clock = clock + 0.33 end
    expect((bard.stallState())).toBeFalse()
    clock = 1000 + bard.STALL_SECS
    local s, why = bard.stallState()
    expect(s).toBeTrue()
    expect(why).toContain("lacks paralysis, anorexia")
  end)
  it("no impatience seen: never stalled", function()
    reset({ affs = { asthma = true } })
    clock = clock + 100
    expect((bard.stallState())).toBeFalse()
  end)
  -- Break-back: drop bardVoiceAt from the clock's start.
  it("our recital ran: the clock starts again from its run line", function()
    reset({ affs = NEAR })
    bard.stallState()
    ataxiaTemp.bardVoiceAt = 1010
    clock = 1000 + bard.STALL_SECS + 1
    expect((bard.stallState())).toBeFalse()
    clock = 1010 + bard.STALL_SECS
    expect((bard.stallState())).toBeTrue()
  end)
  -- The review of 2e23a3895 (MEDIUM): the clock counts from the last round that saw the truelock stand. Break-back:
  -- drop S.lastLock from the clock's start, and the lost lock reads as stalled at once.
  it("the truelock stood and lost a piece: the clock starts again from that round", function()
    reset({ affs = NEAR })
    bard.stallState()
    clock = 1000 + 20
    for k in pairs(TRUELOCK) do affs[k] = true end
    expect((bard.stallState())).toBeFalse()             -- the lock stands: stamped
    affs.anorexia = nil                                   -- he ate... applied: one piece gone
    clock = clock + 1
    local s, why = bard.stallState()
    expect(s).toBeFalse()
    expect(why).toContain("1 of 15 s")
    clock = 1020 + bard.STALL_SECS
    expect((bard.stallState())).toBeTrue()
  end)
  -- Break-back: drop the bard.stallState() call before specialRound, and a recital round stamps nothing.
  it("a truelock round that sends the recital still stamps the standing lock", function()
    reset({ affs = TRUELOCK })
    bard.dispatchOne()
    expect(sent[1]).toContain("recite endbringer")
    expect(ataxiaTemp.bardStall.lastLock).toBe(1000)
  end)
  -- Break-back: keep S.since when impatience is gone, and the second impatience inherits the first one's clock.
  it("impatience cured: the next impatience starts a new clock", function()
    reset({ affs = NEAR })
    bard.stallState()
    clock = 1010
    affs.impatience = nil
    expect((bard.stallState())).toBeFalse()
    expect(ataxiaTemp.bardStall.since).toBeNil()
    clock = 1012
    affs.impatience = true
    bard.stallState()
    clock = 1012 + bard.STALL_SECS - 1
    expect((bard.stallState())).toBeFalse()
    clock = 1012 + bard.STALL_SECS
    expect((bard.stallState())).toBeTrue()
  end)
  -- Break-back: drop the clear in ataxia_bardFinaleClear, and a later fight on the same name starts stalled.
  it("the target died (or we did, or the target was reset): the clock is gone", function()
    reset({ affs = NEAR })
    bard.stallState()
    ataxia_bardFinaleClear("the target died")
    expect(ataxiaTemp.bardStall).toBeNil()
    clock = 1000 + bard.STALL_SECS + 5
    bard.stallState()                                      -- the next fight: its impatience is seen now
    expect((bard.stallState())).toBeFalse()
  end)
  it("a new target starts a new clock", function()
    reset({ affs = NEAR })
    bard.stallState()
    clock = 1000 + bard.STALL_SECS
    target = "Ada"
    expect((bard.stallState())).toBeFalse()
  end)

  local FIT = { classCures = { { name = "Fitness", kind = "active", blockMode = "any", blockers = { "weariness" } } } }
  local function seenFitness()
    return { confident = function() return false, 0, "x" end, rank = function() return nil end,
             habit = function(_, what) if what == "unused:Fitness" then return 0 end return nil end }
  end
  local function stalledRound(opts)
    reset(opts); logging()
    bard.stallState()
    clock = clock + bard.STALL_SECS
    bard.dispatchOne()
  end
  -- Off by default: the detector writes its state, the move is the chain's. Break-back: default stallBlock to true.
  it("stalled, Fitness seen, switch off: the chain's move, and the log says why", function()
    stalledRound({ pos = "side", affs = NEAR, model = seenFitness(), data = FIT })
    expect(frame.pickWhy:find("route saga_block", 1, true)).toBeNil()
    expect(skipped("route saga_block")).toContain("off: bard.config.stallBlock")
  end)
  -- HIGHSUN 3165: from the side an arm gives weariness first. Break-back: drop the `bard.config.stallBlock` test.
  it("stalled, Fitness seen, switch on: highsun an arm from the side (weariness shuts FITNESS)", function()
    reset({ pos = "side", affs = NEAR, model = seenFitness(), data = FIT })
    logging()
    bard.config.stallBlock = true
    bard.stallState()
    clock = clock + bard.STALL_SECS
    bard.dispatchOne()
    expect(attack()).toContain("blade highsun Bob left arm")
    expect(frame.pickWhy).toContain("source MODEL: he was seen using Fitness (habit unused:Fitness = 0)")
  end)
  -- Break-back: drop the prepped test, and the round breaks the prepped left arm outside a Sunset.
  it("switch on, the left arm prepped: the right arm", function()
    reset({ pos = "side", affs = NEAR, model = seenFitness(), data = FIT, prepped = { ["left arm"] = true } })
    bard.config.stallBlock = true
    bard.stallState()
    clock = clock + bard.STALL_SECS
    bard.dispatchOne()
    expect(attack()).toContain("blade highsun Bob right arm")
  end)
  it("switch on, weariness already held: no blocker move", function()
    local a = { weariness = true }
    for k, v in pairs(NEAR) do a[k] = v end
    reset({ pos = "side", affs = a, model = seenFitness(), data = FIT })
    bard.config.stallBlock = true
    bard.stallState()
    clock = clock + bard.STALL_SECS
    local blk, why = bard.stallBlockMove()
    expect(blk).toBeNil()
    expect(why).toContain("it is shut")
  end)
  it("switch on, Fitness never seen: no blocker move", function()
    local m = seenFitness()
    m.habit = function() return nil end
    reset({ pos = "side", affs = NEAR, model = m, data = FIT })
    bard.config.stallBlock = true
    bard.stallState()
    clock = clock + bard.STALL_SECS
    local blk, why = bard.stallBlockMove()
    expect(blk).toBeNil()
    expect(why).toContain("no class cure of his seen")
  end)
end)
describe("bard review of 2026-12-17: saved settings, xx's stall block, xx's Sunset refrain", function()
  local FIT = { classCures = { { name = "Fitness", kind = "active", blockMode = "any", blockers = { "weariness" } } } }
  local NEAR = { impatience = true, asthma = true, slickness = true }
  local function seenFitness()
    return { confident = function() return false, 0, "x" end, rank = function() return nil end,
             habit = function(_, what) if what == "unused:Fitness" then return 0 end return nil end }
  end
  -- Break-back: take the stall block out of dispatchTwo: the chain's move goes.
  it("dispatchTwo (xx) reads the stall block as dispatchOne does, switch on", function()
    reset({ pos = "side", affs = NEAR, model = seenFitness(), data = FIT }); logging()
    bard.config.stallBlock = true
    bard.stallState()
    clock = clock + bard.STALL_SECS
    bard.dispatchTwo()
    expect(attack()).toContain("blade highsun Bob left arm")
    expect(frame.pickWhy).toContain("route saga_block")
  end)
  it("dispatchTwo, switch off: the chain's move, and the log says why", function()
    reset({ pos = "side", affs = NEAR, model = seenFitness(), data = FIT }); logging()
    bard.stallState()
    clock = clock + bard.STALL_SECS
    bard.dispatchTwo()
    expect(skipped("route saga_block")).toContain("off: bard.config.stallBlock")
  end)
  -- Break-back: put `bard._refrainOverride or "bhajan"` back on the xx Sunset.
  it("xx's Sunset takes the solo lock order's refrain, not a hard-coded bhajan", function()
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "side" })
    bardtempostance, bardtemposequence = "Moderato", 1
    bard.dispatchTwo()
    expect(attack()).toBe("blade sunset Bob left ode")
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "side", affs = { asthma = true } })
    bardtempostance, bardtemposequence = "Moderato", 1
    bard.dispatchTwo()
    expect(attack()).toBe("blade sunset Bob left paean")
  end)
  -- Break-back: take the saved table out of bard.setting, or loadSettings out of the load.
  it("bard.setting saves the choice; a reload (a new start of Mudlet) reads it back", function()
    reset()
    local saved = 0
    ataxia_saveSettings = function() saved = saved + 1 end
    expect(bard.setting("spec", "woe")).toBeTrue()
    expect(bard.config.spec).toBe("woe")
    expect(ataxia.settings.bard.spec).toBe("woe")
    expect(saved).toBe(1)
    local ok, why = bard.setting("spec", "nonsense")
    expect(ok).toBeFalse()
    expect(why).toContain("not a valid value")
    expect(bard.setting("nothing", 1)).toBeFalse()
    expect(bard.setting("stallBlock", true)).toBeTrue()
    local keep = ataxia.settings.bard
    bard = nil
    ataxia.settings.bard = keep
    dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
    expect(bard.config.spec).toBe("woe")
    expect(bard.config.stallBlock).toBeTrue()
    expect(bard.killSpec().verb).toBe("slith")
    ataxia_saveSettings = nil
  end)
  it("a saved value that is not valid is ignored; settings that are not there at load are read at the first round", function()
    reset()
    bard = nil
    ataxia.settings.bard = { spec = "bogus", soloOrder = "table" }
    dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
    expect(bard.config.spec).toBe("sagas")
    expect(bard.config.soloOrder).toBe("table")
    bard = nil
    local settings = ataxia.settings
    ataxia.settings = nil
    dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
    expect(bard.config.spec).toBe("sagas")
    ataxia.settings = settings
    ataxia.settings.bard = { spec = "woe" }
    bard.preDispatch()
    expect(bard.config.spec).toBe("woe")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_bard_adaptive_2026_12_18.lua stopped early: " .. tostring(fileErr)) end
