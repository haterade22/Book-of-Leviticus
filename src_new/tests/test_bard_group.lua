-- Bard group round (`sr`) on the group truelock engine (wave B1, 2026-12-17; docs/plans/all-classes-adaptive.md).
-- The REAL scripts run here: the round shim (ataxia/003), haveAff (ataxia/017), the engine (ataxia/012), the solo
-- helpers (bard/001), the group round (bard/002), the run-line trigger (clean-up/001) and the installed sr alias.
-- V3's answer is stubbed (haveAffV3), so a V1 cache disagreement can be tested.
-- Each case names its break-back: the regression that must make it fail (each was reverted once and seen to fail).
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local GROUP = LEVI .. "levi_scripts/bard/002_Bard_Group.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/001_Queue_Scanning.lua"
local RD = 20 -- a rapier hit; the game value is learned live (limb/004), 20 is a fixture
local function read(path) local f = assert(io.open(path, "r"), path); local t = f:read("*a"); f:close(); return t end
local function bodyOf(path) return assert(loadstring(assert(read(path):match("%]%]%-%-\r?\n(.*)$")), "=" .. path)) end

local sent, raw, echoed, affs, reads, cqCalls, log, frame, clock
local function hitsAt(prepped)
  local h = {}
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    h[limb] = prepped[limb] and (100 - RD) or 0
  end
  return h
end

local function reset(opts)
  opts = opts or {}
  sent, raw, echoed, affs, reads, cqCalls, clock = {}, {}, {}, {}, {}, 0, 1000
  for k, v in pairs(opts.affs or {}) do affs[k] = v end
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp = "Bob", opts.tAffs or {}, {}
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob", "Ada" }, afflictions = {} }
  ataxiaBasher = { enabled = false }
  ataxiaTables = { limbData = { bardRapier = RD } }
  lb = opts.prepped and { Bob = { hits = hitsAt(opts.prepped) } } or nil
  gmcp = { Char = { Status = { class = "Bard" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxia_proneShieldHolding, ataxia_proneShieldHeldSay = nil, nil, nil
  ataxia_selfArmsOut = function() return false end
  ataxia_pvpPress, ataxia_pvpEnd, ataxia_pvpRoute, ataxia_pvpRefuse = nil, nil, nil, nil
  tdeliverance, bard, bard_groupDispatch, ataxiaGroupLock = nil, nil, nil, nil
  bladefinale, bardsunset, bardsunrise = false, false, false
  bardtempo, bardtemposequence, bardtempostance = opts.pos or "front", 0, "none"
  envenomList = { "old-venom" }
  ataxia_sendWrapped = nil
  send = function(cmd) sent[#sent + 1] = cmd end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  leviEcho = function(_, msg) echoed[#echoed + 1] = msg end
  ataxiaEcho = function(msg) echoed[#echoed + 1] = msg end
  cecho, killAlias = function() end, function() end
  tempAlias = function() return 1 end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  haveAffV3 = function(a) reads[a] = true; return affs[a] == true end
  getAffProbabilityV3, affConfigV3 = nil, nil
  getLockingAffliction = function() return opts.blocker end
  ataxiaNDB_getClass, ataxiaNDB_getCitizenship, ataxia_isFriend = nil, nil, nil
  ataxia_targetClass, ataxia_activeCureBlockers = nil, nil
  affed = function(a) return ataxia.afflictions[a] == true end
  queue_Scan, ataxiaBasher_bashRan = function() end, nil
  ataxiaWhy = nil
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() cqCalls = cqCalls + 1; return opts.prefix or "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  if not opts.noEngine then dofile(LEVI .. "ataxia/ataxia/012_Group_Lock_Engine.lua") end
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
  dofile(GROUP)
end
local function logging(pick)
  log, frame = { picks = {}, skips = {}, holds = {} }, { pick = pick }
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...)
      frame.pick, frame.pickWhy = name, string.format(fmt, ...)
      log.picks[#log.picks + 1] = { name, frame.pickWhy }
    end,
    skip = function(name, fmt, ...) log.skips[name] = string.format(fmt, ...) end,
    hold = function(fmt, ...) log.holds[#log.holds + 1] = string.format(fmt, ...) end,
  }
end
local PRE = "queue addclearfull freestand wield left lyre;wield right rapier;"
local function last() return sent[#sent] end
local function main() return ((sent[#sent] or ""):match("wield right rapier;(.*)$")) end
-- The game's run line through the REAL trigger body (its pattern 1, `^\[System\]\: Running queued [\w! ]+ command: (.+)`).
local function runLine(line)
  local m = line:match("^%[System%]: Running queued [%w! ]+ command: (.+)$")
  assert(m, "not a run line: " .. line)
  matches = { line, m }
  bodyOf(TRIG)()
end
local function streak(aff)
  local st = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
  return st and st.n or 0
end
local function count(list, needle)
  local n = 0
  for _, s in ipairs(list) do if tostring(s):find(needle, 1, true) then n = n + 1 end end
  return n
end

describe("bard group: the engine's pieces in the move and the refrain", function()
  -- Break-back: removing the new file or its public entry makes this fail first.
  it("loads a callable group entry and its piece table", function()
    reset()
    expect(type(bard_groupDispatch)).toBe("function")
    expect(bard.GROUP_SPEC.pieces.anorexia.kind).toBe("move")
    expect(bard.GROUP_SPEC.pieces.paralysis.cmd).toBe("paean")
    expect(bard.GROUP_SPEC.handaxe).toBeFalse()
  end)
  -- From the front no move gives a truelock piece (HIGHSUN front: clumsiness first; JAB torso front: nausea), so the
  -- refrain carries the engine's first piece and the move is the damage flick.
  -- Break-back: drop the engine (groupPlan returns nil) and the round is rung 4 with no charge.
  it("front, nothing held: flick with paean, paralysis is the engine's piece", function()
    reset(); logging("bard_groupDispatch")
    local ok, r = bard_groupDispatch()
    expect(ok).toBeTrue()
    expect(#sent).toBe(1)
    expect(last()).toBe(PRE .. "blade flick Bob paean")
    expect(r.rung).toBe("rung 3 lock")
    expect(table.concat(r.charges, ",")).toBe("paralysis")
    expect(frame.pick).toBe("rung 3 lock")
    expect(frame.pickWhy).toContain("missing impatience, paralysis, asthma, slickness, anorexia")
  end)
  -- JAB 3150: the torso from the back gives anorexia, which no refrain gives. Break-back: delete step 1 of
  -- bard.groupAssign (the move-only pick) and step 3 sends "blade highsun Bob head ode".
  it("back, nothing held: the torso jab gives anorexia, paean paralysis", function()
    reset({ pos = "back" })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade jab Bob torso paean")
    expect(table.concat(r.charges, ",")).toBe("anorexia,paralysis")
  end)
  -- HIGHSUN 3165: the head from the back gives paralysis first, so the refrain carries asthma: two pieces a round.
  -- Break-back: delete step 3 (a refrain piece by the move) and the round is "blade flick Bob paean".
  it("back, anorexia held: highsun head gives paralysis, ode asthma", function()
    reset({ pos = "back", affs = { anorexia = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade highsun Bob head ode")
    expect(table.concat(r.charges, ",")).toBe("paralysis,asthma")
  end)
  -- JAB 3150: the torso from the side gives asthma; the refrain carries slickness.
  it("side, paralysis held: torso jab asthma, ghazal slickness", function()
    reset({ pos = "side", affs = { paralysis = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade jab Bob torso ghazal")
    expect(table.concat(r.charges, ",")).toBe("asthma,slickness")
  end)
  -- SUNSET 3161: the head and an adjacent arm one hit from a break give impatience (the engine's first piece).
  -- Break-back: take impatience out of bard.GROUP_SPEC and the round is the flick.
  it("head and left arm prepped: the Sunset gives impatience, paean paralysis", function()
    reset({ prepped = { head = true, ["left arm"] = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade sunset Bob left paean")
    expect(table.concat(r.charges, ",")).toBe("impatience,paralysis")
  end)
  -- The class blocker (getLockingAffliction "name" = weariness against FITNESS): HIGHSUN arm from the front gives
  -- weariness once clumsiness is held. Break-back: drop weariness from bard.GROUP_SPEC.
  it("the class blocker goes in the move slot when a move gives it", function()
    reset({ blocker = "weariness", affs = { paralysis = true, asthma = true, slickness = true, anorexia = true,
                                            clumsiness = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade highsun Bob left arm elegy")
    expect(table.concat(r.charges, ",")).toBe("weariness")
  end)
  -- The blocker comes after the truelock pieces (the engine's order): from the back, two truelock pieces (highsun head
  -- paralysis, ode asthma) beat weariness by the back jab at an arm. Break-back: let the first move-only pick of any
  -- kind take the move (bard.groupAssign's step 1 before the review) and it sends "blade jab Bob left arm paean".
  it("a truelock pair goes before the class blocker", function()
    reset({ pos = "back", blocker = "weariness", affs = { anorexia = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade highsun Bob head ode")
    expect(table.concat(r.charges, ",")).toBe("paralysis,asthma")
  end)
  -- Only impatience missing and no Sunset: no piece left, so damage (the torso jab once earworm is tracked); the
  -- refrain picker skips the jab's own nausea. Break-back: none of the engine's pieces is charged.
  it("no piece we can give: rung 4 damage, nothing charged", function()
    reset({ affs = { paralysis = true, asthma = true, slickness = true, anorexia = true, earworm = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade jab Bob torso elegy")
    expect(r.rung).toBe("rung 4 damage")
    expect(#r.charges).toBe(0)
  end)
  it("a shield: punctuate with nomos, nothing charged", function()
    reset({ affs = { shield = true, rebounding = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade punctuate Bob nomos")
    expect(r.rung).toBe("rung 1 punctuate (shield)")
    expect(#r.charges).toBe(0)
  end)
  -- Rebounding alone: nomos rides the engine's move (REFRAIN 3172; Salisa's log B :671-676).
  it("rebounding alone, from the back: the anorexia jab carries nomos", function()
    reset({ pos = "back", affs = { rebounding = true } })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade jab Bob torso nomos")
    expect(r.rung).toBe("rung 2 nomos (rebounding)")
    expect(table.concat(r.charges, ",")).toBe("anorexia")
  end)
  for _, defence in ipairs({ "shield", "rebounding" }) do
    local d = defence
    -- Break-back: replacing the defence helper with V3 only misses the text/GMCP gap.
    it(d .. ": the solo helper's V1 fallback still counts", function()
      reset(); tAffs[d] = true
      bard_groupDispatch()
      expect(main()).toBe(d == "shield" and "blade punctuate Bob nomos" or "blade flick Bob nomos")
      expect(reads[d]).toBeTrue()
    end)
  end
  -- Break-back: drop the "not loaded" branch of groupPlan and the round throws.
  it("no engine: the damage round, said", function()
    reset({ noEngine = true })
    local _, r = bard_groupDispatch()
    expect(main()).toBe("blade flick Bob paean")
    expect(r.rung).toBe("rung 4 damage")
    expect(count(echoed, "the group lock engine is not loaded")).toBe(1)
  end)
end)

describe("bard group: one queue entry", function()
  -- Break-back: the old three sends (`queue addclearfull free wield left lyre`, then `queue add free ...`).
  it("the round becomes one server alias and one queue line", function()
    reset()
    bard_groupDispatch()
    expect(#sent).toBe(1)
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull freestand lvfreestand")
    expect(raw[#raw]).toBe("setalias lvfreestand wield left lyre/wield right rapier/blade flick Bob paean")
  end)
  -- Break-back: send combatQueue() whole again; the alias then starts "g body/g gold/stand".
  it("combatQueue's pickups stay out; stand goes first and the round moves to free", function()
    reset({ prefix = "g body;g gold;stand;" })
    bard_groupDispatch()
    expect(sent[1]).toBe("queue addclearfull freestand stand;" .. PRE:sub(30) .. "blade flick Bob paean")
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
  end)
  it("the player's separator joins the round", function()
    reset({ prefix = "stand::" }); ataxia.settings.separator = "::"
    bard_groupDispatch()
    expect(sent[1]).toBe("queue addclearfull freestand stand::wield left lyre::wield right rapier::blade flick Bob paean")
  end)
end)

describe("bard group: raw delivery (the review of 3c96cba22, F5)", function()
  -- `aconfig rounds raw` (or the basher on): no `;` chain, whose rest Mudlet would send raw. Break-back: send the one
  -- chained entry in raw mode too.
  it("raw: the prefix alone, then each part its own queue entry", function()
    reset({ prefix = "stand;" }); ataxia.settings.roundDelivery = { bard = "raw" }
    bard_groupDispatch()
    expect(table.concat(sent, "|")).toBe("stand|queue addclearfull free wield left lyre|queue add free wield right rapier"
      .. "|queue add free blade flick Bob paean")
  end)
  -- In raw mode the blade's own run line charges the pieces. Break-back: pend nothing in raw mode.
  it("raw: the blade's own run line charges its piece", function()
    reset(); ataxia.settings.roundDelivery = { bard = "raw" }
    bard_groupDispatch()
    runLine("[System]: Running queued free command: blade flick Bob paean")
    expect(streak("paralysis")).toBe(1)
  end)
  it("raw: the unran line names the raw delivery", function()
    reset(); ataxia.settings.roundDelivery = { bard = "raw" }
    local order = { "paralysis", "asthma", "slickness", "anorexia" }
    for i = 1, 4 do bard_groupDispatch(); affs[order[i]] = true; clock = clock + 2.5 end
    expect(count(echoed, "Round delivery is raw here")).toBe(1)
  end)
  -- Break-back: keep bardGroupRunSeen as one session flag, and the said-once line never comes on the next target.
  it("the run line seen on one target does not silence the next target's line", function()
    reset()
    bard_groupDispatch()
    ataxia_roundDeliver(sent[#sent])
    runLine("[System]: Running queued freestand command: lvfreestand")
    target = "Ada"
    local order = { "paralysis", "asthma", "slickness", "anorexia" }
    for i = 1, 4 do bard_groupDispatch(); affs[order[i]] = true; clock = clock + 2.5 end
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(1)
  end)
end)

describe("bard group: the finisher", function()
  local TRUELOCK = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true }
  -- Break-back: drop the bard.specialRound call and a truelocked target gets another blade round.
  it("a truelock: RECITE ENDBRINGER, one queue entry, nothing charged", function()
    reset({ affs = TRUELOCK })
    local _, r = bard_groupDispatch()
    expect(last()).toBe("queue addclearfull freestand recite endbringer Bob")
    expect(r.rung).toBe("rung 0 finisher")
    expect(ataxiaTemp.bardGroupPending).toBeNil()
  end)
  -- Break-back: drop the reciteHeld guard and the next press wipes the queued recital.
  it("the next press holds while the recital waits", function()
    reset({ affs = TRUELOCK })
    bard_groupDispatch()
    clock = clock + 0.43
    local ok, why = bard_groupDispatch()
    expect(ok).toBeNil(); expect(why).toContain("ENDBRINGER")
    expect(#sent).toBe(1)
  end)
end)

describe("bard group: the engine's pieces are charged on the game's run line", function()
  -- THE HELD KEY. Ten presses 0.43 s apart with balance up and no run line: every press sends (the repeat rule skips
  -- a round only off balance), and nothing is charged. Break-back: charge in pend() at the send, and paralysis
  -- reaches G.REPEAT_LIMIT (4) and rests.
  it("presses 0.43 s apart with no run line leave the counters at 0", function()
    reset()
    for _ = 1, 10 do bard_groupDispatch(); clock = clock + 0.43 end
    expect(#sent).toBe(10)
    expect(streak("paralysis")).toBe(0)
    expect(next(ataxiaTemp.groupLock.resting)).toBeNil()
    expect(ataxiaTemp.bardGroupPending.main).toBe("blade flick bob paean")
    -- Then the game runs it: one charge.
    ataxia_roundDeliver(sent[#sent])
    runLine("[System]: Running queued freestand command: lvfreestand")
    expect(streak("paralysis")).toBe(1)
    expect(ataxiaTemp.bardGroupPending).toBeNil()
    -- A second run line of the same alias charges nothing more.
    runLine("[System]: Running queued freestand command: lvfreestand")
    expect(streak("paralysis")).toBe(1)
  end)
  -- Break-back: match the alias NAME without its text, and a raw run of the first command charges.
  it("a run line that is not our round charges nothing", function()
    reset()
    bard_groupDispatch()
    runLine("[System]: Running queued freestand command: wield left lyre")
    runLine("[System]: Running queued eq command: recite haidar")
    expect(streak("paralysis")).toBe(0)
    expect(ataxiaTemp.bardGroupPending ~= nil).toBeTrue()
  end)
  -- The game's ADDCLEARFULL replaced the queued round: its pieces go uncharged. Break-back: keep the older pending.
  it("a newer round replaces the pending one; only the run one is charged", function()
    reset()
    bard_groupDispatch()                       -- paean (paralysis)
    affs.paralysis = true; clock = clock + 0.43
    bard_groupDispatch()                       -- ode (asthma)
    ataxia_roundDeliver(sent[#sent])
    runLine("[System]: Running queued freestand command: lvfreestand")
    expect(streak("paralysis")).toBe(0)
    expect(streak("asthma")).toBe(1)
  end)
  -- Break-back: drop the target check in bard.groupRan and Ada's streak takes Bob's piece.
  it("a run line after a target change charges nothing", function()
    reset()
    bard_groupDispatch()
    ataxia_roundDeliver(sent[#sent])
    target = "Ada"
    runLine("[System]: Running queued freestand command: lvfreestand")
    expect(streak("paralysis")).toBe(0)
  end)
  -- No run line ever (queue alerts off): said once. Break-back: drop the echo in pend() (silence), or say it each time.
  it("rounds that never ran: said once, with the game setting", function()
    reset()
    local order = { "paralysis", "asthma", "slickness", "anorexia" }
    for i = 1, 4 do
      bard_groupDispatch()
      affs[order[i]] = true
      clock = clock + 2.5
    end
    for _ = 1, 3 do bard_groupDispatch(); clock = clock + 2.5 end
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(1)
  end)
  it("with a run line seen, nothing is said", function()
    reset()
    bard_groupDispatch()
    ataxia_roundDeliver(sent[#sent])
    runLine("[System]: Running queued freestand command: lvfreestand")
    local order = { "paralysis", "asthma", "slickness" }
    for i = 1, 3 do affs[order[i]] = true; bard_groupDispatch(); clock = clock + 2.5 end
    expect(count(echoed, "CONFIG SHOWQUEUEALERTS ON")).toBe(0)
  end)
  -- The engine's bound: four runs of paean with no "tar afflicted" line: paralysis rests and the next round gives
  -- asthma. Break-back: never call ataxiaGroupLock.charge from bard.groupRan.
  it("a piece that ran four times and never landed rests; the round moves on", function()
    reset()
    for _ = 1, 4 do
      bard_groupDispatch()
      ataxia_roundDeliver(sent[#sent])
      runLine("[System]: Running queued freestand command: lvfreestand")
      clock = clock + 2.5
    end
    expect(count(echoed, "it rests 8 s on Bob")).toBe(1)
    bard_groupDispatch()
    expect(main()).toBe("blade flick Bob ode")
  end)
end)

describe("bard group: ordered guards", function()
  local guards = {
    { "class", function() gmcp.Char.Status.class = "Psion"; target = nil end, "class", 0 },
    { "missing GMCP", function() gmcp = nil end, "class", 0 },
    { "target", function() target = nil; ataxia.afflictions.aeon = true end, "target", 0 },
    { "empty target", function() target = "" end, "target", 0 },
    { "aeon", function() ataxia.afflictions.aeon = true; gmcp.Char.Vitals.bal = "0" end, "aeon", 0 },
    { "balance", function() gmcp.Char.Vitals.bal = "0"; ataxia.playersHere = {} end, "balance", 0 },
    { "equilibrium", function() gmcp.Char.Vitals.eq = "0" end, "equilibrium", 0 },
    { "missing vitals", function() gmcp.Char.Vitals = nil end, "balance", 0 },
    { "absent target", function()
        ataxia.playersHere = {}; reboundHold = { gate = function() error("too early") end }
      end, "not in", 0 },
    { "rebound hold", function()
        reboundHold = { gate = function(fn) expect(fn).toBe(bard_groupDispatch); return true end }
        ataxia_proneShieldHolding = function() error("too early") end
      end, "rebound hold", 0 },
    { "prone shield", function() ataxia_proneShieldHolding = function() return true end end, "prone-shield", 0 },
    { "Deliverance", function() tdeliverance = true end, "Deliverance", 1 },
    { "target changed by combatQueue", function()
        combatQueue = function() cqCalls = cqCalls + 1; target = "Ada"; return "stand;" end
      end, "target changed", 1 },
    { "paralysis after combatQueue", function() ataxia.afflictions.paralysis = true end, "paralysed", 1 },
    { "both arms out", function() ataxia_selfArmsOut = function() return true end end, "both arms", 1 },
  }
  for _, row in ipairs(guards) do
    local c = row
    -- Break-back: delete/move this guard and it sends, calls the next guard, or loses its reason.
    it(c[1] .. " holds before later work and gives a reason", function()
      reset(); logging(); c[2]()
      local marker = { held = true }; ataxiaTemp.bardGroup = marker
      local ok, reason = bard_groupDispatch()
      expect(ok).toBeNil(); expect(reason).toContain(c[3])
      expect(#sent).toBe(0); expect(cqCalls).toBe(c[4])
      expect(#log.holds).toBe(1); expect(log.holds[1]).toContain(c[3])
      expect(ataxiaTemp.bardGroup).toBe(marker)
      expect(bard.state.lastRefrain).toBeNil()
    end)
  end
  -- A held key off balance: the hold is said once, not on every press (v4.7.702). Break-back: echo every hold.
  it("a hold is said once while it does not change", function()
    reset(); gmcp.Char.Vitals.bal = "0"
    for _ = 1, 5 do bard_groupDispatch(); clock = clock + 0.43 end
    expect(count(echoed, "Group round held")).toBe(1)
  end)
  -- Break-back: dropping the prefix on paralysis loses combatQueue's pending defence.
  it("sends the combatQueue prefix alone before holding for paralysis", function()
    reset(); logging(); ataxia.afflictions.paralysis = true
    ataxia.settings.separator = "::"
    combatQueue = function()
      cqCalls = cqCalls + 1
      ataxiaWhy.pick("parry", "parry left leg")
      return "parry left leg::"
    end
    ataxiaWhy.hold = function(fmt, ...)
      expect(sent[1]).toBe("parry left leg")
      log.holds[#log.holds + 1] = string.format(fmt, ...)
    end
    local ok, why = bard_groupDispatch()
    expect(ok).toBeNil(); expect(why).toContain("paralysed")
    expect(cqCalls).toBe(1); expect(#sent).toBe(1)
    expect(#log.holds).toBe(1)
    expect(ataxiaTemp.bardGroup).toBeNil()
    expect(envenomList[1]).toBe("old-venom")
  end)
  -- Break-back: no arm guard queues the attack; a guard before combatQueue drops the prefix.
  it("checks both arms after combatQueue, sends the prefix alone, then holds", function()
    reset(); logging()
    combatQueue = function() cqCalls = cqCalls + 1; return "parry right leg;" end
    local checked = false
    ataxia_selfArmsOut = function()
      expect(cqCalls).toBe(1)
      checked = true
      return true
    end
    local ok, why = bard_groupDispatch()
    expect(checked).toBeTrue()
    expect(ok).toBeNil(); expect(why).toContain("both arms")
    expect(#sent).toBe(1); expect(sent[1]).toBe("parry right leg")
    expect(#log.holds).toBe(1)
    expect(envenomList[1]).toBe("old-venom")
  end)
  -- Break-back: omitting the shared reporter loses its remaining-time message.
  it("reports a prone-shield hold through the shared helper before returning", function()
    reset(); logging()
    ataxia_proneShieldHolding = function() return true end
    local said = {}
    ataxia_proneShieldHeldSay = function(what) said[#said + 1] = what end
    local ok, why = bard_groupDispatch()
    expect(ok).toBeNil(); expect(why).toContain("prone-shield")
    expect(#said).toBe(1); expect(said[1]).toBe("the bard group round")
    expect(#sent).toBe(0); expect(cqCalls).toBe(0)
  end)
  it("missing solo helpers hold with a reason", function()
    reset(); bard = nil
    local ok, why = bard_groupDispatch()
    expect(ok).toBeNil(); expect(why).toContain("bard/001")
    expect(#sent).toBe(0)
  end)
  it("missing combatQueue holds with a reason", function()
    reset(); combatQueue = nil
    local ok, why = bard_groupDispatch()
    expect(ok).toBeNil(); expect(why).toContain("combatQueue")
    expect(#sent).toBe(0)
  end)
end)

describe("bard group: decision log and tracking", function()
  -- Break-back: picking before combatQueue ignores a newly observed defence.
  it("combatQueue runs before the attack decision", function()
    reset(); combatQueue = function() affs.shield = true; return "" end
    bard_groupDispatch()
    expect(main()).toBe("blade punctuate Bob nomos")
  end)
  -- Break-back: recording an affliction at send time turns an unexecuted flick into a jab next press.
  it("repeat presses wait for tracking, and a new called target is used", function()
    reset(); bard_groupDispatch(); bard_groupDispatch()
    expect(main()).toBe("blade flick Bob paean")
    expect(tAffs.earworm).toBeNil()
    target = "Ada"; affs = { earworm = true }; bard_groupDispatch()
    expect(main()).toBe("blade jab Ada torso paean")
    expect(ataxiaTemp.bardGroup.target).toBe("Ada")
  end)
  it("clears solo venom metadata only on an accepted round", function()
    reset(); gmcp.Char.Vitals.eq = "0"; bard_groupDispatch()
    expect(envenomList[1]).toBe("old-venom")
    gmcp.Char.Vitals.eq = "1"; bard_groupDispatch()
    expect(#envenomList).toBe(0)
  end)
  it("combatQueue pick becomes TAKEN skip; the attack stays the round pick", function()
    reset(); logging()
    combatQueue = function() ataxiaWhy.pick("parry", "parry left leg"); return "" end
    bard_groupDispatch()
    expect(frame.pick).toBe("rung 3 lock")
    expect(log.skips.parry).toContain("TAKEN: parry left leg")
  end)
  -- Break-back: instrumentation that changes the action fails this equivalence check.
  it("logging on, off, absent, or faulty cannot change sends", function()
    reset(); bard_groupDispatch(); local wanted = table.concat(sent, "|")
    reset(); logging(); bard_groupDispatch()
    expect(table.concat(sent, "|")).toBe(wanted)
    reset(); logging(); ataxiaWhy.on = function() return false end; ataxiaWhy.live = function() return false end
    bard_groupDispatch(); expect(table.concat(sent, "|")).toBe(wanted)
    reset(); logging(); ataxiaWhy.state = function() error("log fault") end
    bard_groupDispatch(); expect(table.concat(sent, "|")).toBe(wanted)
  end)
  it("a callback with no alias frame opens a pvp frame", function()
    reset(); logging(); local live, opened = false, nil
    ataxiaWhy.live = function() return live end
    ataxiaWhy.open = function(kind) opened, live = kind, true end
    bard_groupDispatch()
    expect(opened).toBe("pvp"); expect(frame.pick).toBe("rung 3 lock")
  end)
end)

describe("bard group: real sr alias", function()
  local function aliasBody() return bodyOf(ALIAS) end
  -- Break-back: deleting the real Bard branch or changing its route fails this case.
  it("routes Bard through the installed alias and names the route", function()
    reset()
    local route, detail, pressed, ended, refused
    ataxia_pvpRoute = function(name, why) route, detail = name, why end
    ataxia_pvpPress = function(name) pressed = name end
    ataxia_pvpEnd = function(name) ended = name end
    ataxia_pvpRefuse = function(why) refused = why end
    aliasBody()()
    expect(route).toBe("bard_groupDispatch"); expect(detail).toBe("truelock first, then damage")
    expect(pressed).toBe("sr"); expect(ended).toBe("sr"); expect(refused).toBeNil()
    expect(last()).toBe(PRE .. "blade flick Bob paean")
  end)
  it("reports the exact refusal when the Bard dispatch function is nil", function()
    reset(); bard_groupDispatch = nil
    local route, refused
    ataxia_pvpRoute = function(name) route = name end
    ataxia_pvpRefuse = function(why) refused = why end
    aliasBody()()
    expect(route).toBeNil(); expect(#sent).toBe(0)
    expect(refused).toBe("sr: the Bard group script (bard/002) is not loaded")
    expect(count(echoed, "sr: the Bard group script (bard/002) is not loaded.")).toBe(1)
  end)
  it("does not route an unrelated class to Bard", function()
    reset(); gmcp.Char.Status.class = "Unknown"
    local called = false
    bard_groupDispatch = function() called = true end
    aliasBody()()
    expect(called).toBeFalse(); expect(#sent).toBe(0)
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_bard_group.lua stopped early: " .. tostring(fileErr)) end
