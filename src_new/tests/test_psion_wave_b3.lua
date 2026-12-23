--- test_psion_wave_b3.lua -- wave B3 (docs/plans/all-classes-adaptive.md): the Psion `sr` on the group truelock engine and
-- the solo round's delivery. The REAL engine (ataxia/012), the REAL piece table and run-line charge (psion/003), the REAL
-- group round (psion/002) through the REAL `sr` alias (154), the REAL solo round (psion/001) and the REAL run-line trigger
-- (clean-up/001) on the captured run-line form. Facts: .claude/classes/psion.md, "Kill routes (all)" and "Group round
-- (`sr`)". Each case names its break-back (each was reverted on 2026-12-17 and the case failed).
-- Every global this file changes is restored at the end; the file passes alone.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local RAN = "src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/001_Queue_Scanning.lua"
local now, sent, echoes = 1000, {}, {}
local TAFFS = {}
local function has(s, part) return s ~= nil and s:find(part, 1, true) ~= nil end
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local ok, err = pcall(function()

local function reset(held, opts)
  opts = opts or {}
  sent, echoes = {}, {}
  now = now + 100
  TAFFS = {}
  for _, a in ipairs(held or {}) do TAFFS[a] = true end
  target, tdeliverance, tprepare, lightbind, inverted, pm = "Bob", nil, nil, true, false, 100
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob" }, afflictions = {}, vitals = {} }
  ataxiaTemp = { sendSerial = 0, transcendence = opts.trans or 0 }
  -- A bleed given here is a FRESH estimate (its last hit now) unless opts.bleedAge says how old it is.
  tAffs = { bleed = opts.bleed or 0, bleedAt = opts.bleed and (now - (opts.bleedAge or 0)) or nil }
  gmcp = { Char = { Status = { class = "Psion" }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = { details = { "indoors" } } } }
  affConfigV3, haveAffV3, getAffProbabilityV3 = nil, nil, nil
  haveAff = function(a) return TAFFS[a] == true end
  checkAffList = function(list, n) local c = 0 for _, a in ipairs(list) do if TAFFS[a] then c = c + 1 end end return c >= n end
  getLockingAffliction = function(kind) if kind == "name" then return opts.blocker end end
  checkTargetLocks = function() end
  getEpoch = function() return now end
  send = function(s) sent[#sent + 1] = s; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1 end
  ataxiaEcho = function(s) echoes[#echoes + 1] = s end
  leviEcho = function(_, s) echoes[#echoes + 1] = s end
  cecho = function() end
  combatQueue = function() return opts.pre or "" end
  reboundHold, ataxia_proneShieldHolding, ataxiaWhy, ataxia_echoOnChange = nil, nil, nil, nil
  ataxia_selfArmsOut = function() return false end
  ataxia_assessFree, ataxia_contemplateFree = function() return false end, function() return false end
  ataxiaNDB_getClass = function(n) return (opts.allies or {})[n] end
  ataxiaNDB_getCitizenship = function() return "Unknown" end
  ataxia_isFriend = function(n) return (opts.allies or {})[n] ~= nil end
  for n in pairs(opts.allies or {}) do ataxia.playersHere[#ataxia.playersHere + 1] = n end
  tempTimer, tempAlias, killAlias = function() return 1 end, function() return 1 end, function() end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  ataxiaGroupLock, psion, psionGroup, psionGroupLock = nil, nil, nil, nil
  registerAnonymousEventHandler = nil
  -- ataxia/001 holds psion_bleedAdd and psion_bleedsEnough, the one bleeding rule (the review's F1).
  for _, f in ipairs({ "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua", "ataxia/ataxia/012_Group_Lock_Engine.lua",
    "levi_scripts/psion/001_Levi_Psion_Logic.lua", "levi_scripts/psion/002_Psion_Group.lua",
    "levi_scripts/psion/003_Psion_Group_Lock.lua" }) do dofile(LEVI .. f) end
  checkAffList = function(list, n) local c = 0 for _, a in ipairs(list) do if TAFFS[a] then c = c + 1 end end return c >= n end
  if opts.manaPct then ataxiaTemp.manaReading = { who = "bob", pct = opts.manaPct, at = now } end
end

local function sr() sent = {}; body(A)() end
local function entries()
  local out = {}
  for _, c in ipairs(sent) do
    local x = c:match("^queue addclearfull free (.+)$") or c:match("^queue addclear free (.+)$") or c:match("^queue add free (.+)$")
    out[#out + 1] = x or ("RAW " .. c)
  end
  return table.concat(out, " | ")
end
local function streak(aff)
  local st = ataxiaTemp.groupLock
  local s = st and st.streaks and st.streaks[aff]
  return s and s.n or 0
end
-- The game's run line through the REAL trigger (clean-up/001); its form is captured at
-- kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825 ("[System]: Running queued freestand command: DSL JAKIRO KALMIA CURARE").
local function runLine(cmd)
  line = "[System]: Running queued free command: " .. cmd
  matches = assert(TL.captures(TL.patterns(RAN), line), "the run-line pattern did not match")
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil, nil
  bard, apostate, pariah, rwGroupLock, blademaster = nil, nil, nil, nil, nil
  dofile(RAN)
end

describe("Psion sr on the group truelock engine", function()
  -- Break-back: psionGroupLock = nil (no engine): the old rung 5 sends OVERHAND.
  it("a standing target with nothing held: paralysis by DISRUPTION and asthma by DEATHBLOW (the preparation is taken)", function()
    reset()
    sr()
    expect(entries()).toBe("wield right shield | weave prepare disruption | weave deathblow Bob")
    expect(table.concat(ataxiaTemp.psionGroupPending.charges, ",")).toBe("paralysis,asthma")
    reset()
    psionGroupLock = nil
    sr()
    expect(entries()).toBe("wield right shield | weave prepare disruption | weave overhand Bob")
  end)

  -- Break-back: spec() without the setup branch: a standing target's impatience is a direct OVERHAND (cost 2.2) and
  -- goes first.
  it("a prone target: OVERHAND for impatience; standing, impatience is a first step and waits", function()
    reset({ "prone" })
    sr()
    expect(entries()).toBe("wield right shield | weave prepare disruption | weave overhand Bob")
    expect(table.concat(ataxiaTemp.psionGroupPending.charges, ",")).toBe("paralysis,impatience")
    reset({ "paralysis", "asthma" })
    sr()
    expect(has(entries(), "weave overhand Bob")).toBeTrue()          -- the first step (prone and stupidity)
    -- A first step charges no piece; it is charged under its own key (the review's F4), so it can rest.
    local c = ataxiaTemp.psionGroupPending.charges
    expect(#c).toBe(1)
    expect(c[1].key).toBe("setup:impatience")
  end)

  -- Break-back: charging in dispatch (a press) instead of psionGroupLock.ran: the held key's presses count.
  it("the pieces are charged on the game's run line of the weave, never on a press", function()
    reset()
    sr(); sr(); sr()
    expect(streak("paralysis")).toBe(0)
    runLine("WEAVE DEATHBLOW BOB")
    expect(streak("paralysis")).toBe(1)
    expect(streak("asthma")).toBe(1)
    runLine("WEAVE DEATHBLOW BOB")                                   -- one round, one charge
    expect(streak("paralysis")).toBe(1)
  end)

  -- Break-back: ran() without the main match, or without the target check.
  it("a replaced round, or a round on a target we left, charges nothing", function()
    reset()
    sr()                                                             -- deathblow
    TAFFS.prone = true
    sr()                                                             -- overhand replaces it
    runLine("WEAVE DEATHBLOW BOB")
    expect(streak("paralysis")).toBe(0)
    target = "Ada"
    runLine("WEAVE OVERHAND BOB")
    expect(streak("impatience")).toBe(0)
  end)

  -- Break-back: G.STANDS_IN = {} (bloodfire does not count as slickness); and (the review's F2) without the `with`:
  -- bloodfire alone counts. Record 2724: it lasts until the bleeding is clotted, and only haemophilia stops the clot.
  it("bloodfire stands in for slickness only with haemophilia, for every class's spec", function()
    reset({ "bloodfire", "haemophilia" })
    local view = ataxiaGroupLock.view({ pieces = {} })
    expect(view.held.slickness).toBe(1)
    reset({ "bloodfire" })
    expect(ataxiaGroupLock.view({ pieces = {} }).held.slickness).toBe(0)
    expect(ataxiaGroupLock.view({ class = "Serpent", pieces = { slickness = { cmd = "gecko" } } }).held.slickness).toBe(0)
    reset({ "paralysis", "asthma", "impatience", "anorexia", "bloodfire" })
    expect(ataxiaGroupLock.choose({ pieces = {} }, ataxiaGroupLock.view({ pieces = {} })).level).toBe("none")
    reset({ "paralysis", "asthma", "impatience", "anorexia", "bloodfire", "haemophilia" })
    expect(ataxiaGroupLock.choose({ pieces = {} }, ataxiaGroupLock.view({ pieces = {} })).level).toBe("truelock")
  end)

  -- Break-back: the engine's psionic not put in rider a (pickPsionic's blast/shatter goes).
  it("full transcendence on a target that bleeds: COMBUSTION (bloodfire) as the free psionic, EXSANGUINATE for anorexia", function()
    reset({ "paralysis", "asthma", "impatience", "prone" }, { trans = 100, bleed = 150 })
    sr()
    expect(entries()).toBe("wield right shield | psi transcend combustion Bob | weave prepare laceration | weave exsanguinate Bob")
    expect(table.concat(ataxiaTemp.psionGroupPending.charges, ",")).toBe("slickness,anorexia")
    -- A fresh reading below 30: the excise is a kill and goes first.
    reset({ "paralysis", "asthma", "impatience", "prone" }, { trans = 100, bleed = 150, manaPct = 20 })
    sr()
    expect(has(entries(), "psi transcend excise Bob")).toBeTrue()
    expect(has(entries(), "combustion")).toBeFalse()
  end)

  it("below full transcendence or without bleeding, no COMBUSTION; DEATHBLOW is the first step to anorexia", function()
    reset({ "paralysis", "asthma", "impatience", "prone" }, { trans = 40, bleed = 0 })
    sr()
    expect(has(entries(), "combustion")).toBeFalse()
    expect(has(entries(), "weave deathblow Bob")).toBeTrue()
  end)

  -- Break-back: finisherAction after the engine: the engine's deathblow goes into a shield.
  it("a shield: the cleave first, the engine's preparation rides on it", function()
    reset({ "shield" })
    sr()
    expect(entries()).toBe("wield right shield | weave prepare disruption | weave cleave Bob")
    expect(table.concat(ataxiaTemp.psionGroupPending.charges, ",")).toBe("paralysis")
  end)

  it("every truelock piece held: the damage ladder (the engine says so)", function()
    reset({ "paralysis", "asthma", "impatience", "anorexia", "slickness", "prone" })
    sr()
    expect(has(entries(), "weave deathblow Bob")).toBeTrue()
    expect(ataxiaTemp.psionGroupPending).toBeNil()
  end)

  it("the class row: a Psion gives impatience, weariness, anorexia and slickness (the last two slow)", function()
    reset()
    local row = ataxiaGroupLock.CLASS_GIVES.Psion
    local set = {}
    for _, a in ipairs(row.pieces) do set[a] = true end
    expect(set.impatience and set.weariness and set.anorexia and set.slickness and set.paralysis and set.asthma).toBeTrue()
    expect(row.slow.anorexia ~= nil and row.slow.slickness ~= nil).toBeTrue()
    expect(row.slow.impatience).toBeNil()
  end)
end)

describe("Psion wave B3 review fixes", function()
  local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
  -- Our exsanguinate line through the REAL trigger 524 (its pattern; the next line is the multiline's second row).
  local function exsanguinate(who)
    local text = "Stepping forward, you brutally drive a translucent sword into " .. who .. "'s guts, ripping it free in a spray of crimson."
    local m = TL.captures(TL.patterns(T .. "524_Exsanguinate.lua"), text)
    assert(m, "524 does not take: " .. text)
    local added = {}
    tarAffed = function(...) for _, a in ipairs({ ... }) do added[#added + 1] = a; TAFFS[a] = true end end
    isTargeted = function(w) return w == target end
    moveCursor, getLineNumber, moveCursorEnd = function() end, function() return 1 end, function() end
    multimatches = { { text, who }, { "1" }, { "Bob gasps." } }
    body(T .. "524_Exsanguinate.lua")()
    return table.concat(added, ",")
  end

  -- F1. Break-back: 524 back on `haveAff("bloodfire")` alone: bleed 150, fresh, no bloodfire gives no anorexia while the
  -- round picks EXSANGUINATE for it.
  it("F1: 524 and the round share one rule: a fresh bleed of 150 without bloodfire gives anorexia in both", function()
    reset({}, { bleed = 150 })
    expect((psionGroupLock.bleeds())).toBeTrue()
    expect(exsanguinate("Bob")).toBe("nausea,anorexia")
  end)

  -- F3. Break-back: psion_bleedsEnough without the freshness test: a stale 150 still counts.
  it("F3: a stale estimate (20 s, no haemophilia) counts for neither; haemophilia keeps it", function()
    reset({}, { bleed = 150, bleedAge = 20 })
    expect((psionGroupLock.bleeds())).toBeFalse()
    expect(exsanguinate("Bob")).toBe("nausea")
    reset({ "haemophilia" }, { bleed = 150, bleedAge = 20 })
    expect((psionGroupLock.bleeds())).toBeTrue()
    reset()
    expect(tAffs.bleedAt).toBeNil()
    psion_bleedAdd("150")
    expect(tAffs.bleedAt).toBe(now)
  end)

  -- F3 (the repeat). Break-back: the combustion charge left out of the round (no streak): it goes out every round.
  it("F3: COMBUSTION with no bloodfire line rests after the engine's REPEAT_LIMIT, then is not sent", function()
    reset({ "paralysis", "asthma", "impatience", "prone", "haemophilia" }, { trans = 100, bleed = 150 })
    for _ = 1, ataxiaGroupLock.REPEAT_LIMIT do
      sr()
      expect(has(entries(), "psi transcend combustion Bob")).toBeTrue()
      runLine((ataxiaTemp.psionGroupPending.main):upper())
      now = now + 2.3
      tAffs.bleedAt = now
    end
    sr()
    expect(has(entries(), "combustion")).toBeFalse()
    local said = false
    for _, e in ipairs(echoes) do if has(e, "slickness went out") then said = true end end
    expect(said).toBeTrue()
  end)

  -- F4. Break-back: assign without the setup key (a first step charges nothing): no rest, the overhand goes for ever.
  it("F4: a first OVERHAND with no prone or stupidity line rests after the REPEAT_LIMIT; a landing resets it", function()
    reset({ "paralysis", "asthma" })
    for _ = 1, ataxiaGroupLock.REPEAT_LIMIT do
      sr()
      expect(has(entries(), "weave overhand Bob")).toBeTrue()
      runLine("WEAVE OVERHAND BOB")
      now = now + 2.2
    end
    sr()
    expect(has(entries(), "weave overhand Bob")).toBeFalse()
    reset({ "paralysis", "asthma" })
    sr(); runLine("WEAVE OVERHAND BOB")
    ataxiaGroupLock.onAfflicted(nil, { "prone", "stupidity" })
    now = now + 2.2
    sr(); runLine("WEAVE OVERHAND BOB")
    expect(streak("setup:impatience")).toBe(1)
  end)

  -- F4. Break-back: 517's old pattern ("into the face of" only).
  it("F4: trigger 517 takes our overhand into the head as into the face (the captured form, Harkon.log:1258)", function()
    local pats = TL.patterns(T .. "517_Overhand.lua")
    expect(TL.captures(pats, "You bring a translucent mace around in a savage overhand strike, smashing it into the head of Aegoth.") ~= nil).toBeTrue()
    expect(TL.captures(pats, "You bring a translucent mace around in a savage overhand strike, smashing it into the face of Aegoth.") ~= nil).toBeTrue()
  end)

  -- F6. Break-back: onAfflicted without the stand-in map.
  it("F6: bloodfire landing is the slickness landing in the engine's streaks", function()
    reset()
    ataxiaGroupLock.onAfflicted(nil, { "bloodfire" })
    expect(ataxiaTemp.groupLock.landedAt.slickness).toBe(now)
  end)

  -- F5. Break-back: the solo dispatch's gate on balance only: a round off equilibrium is sent and stamps CONTEMPLATE.
  it("F5: the solo round off equilibrium sends nothing and stamps no reading", function()
    reset()
    gmcp.Char.Vitals.eq = "0"
    psion.dispatch()
    expect(#sent).toBe(0)
    expect((ataxiaTemp.psionGroup and ataxiaTemp.psionGroup.contemplateAt or {}).bob).toBeNil()
  end)

  -- F8. Break-back: roundLines without the shield test.
  it("F8: no LIGHTBIND into a shield (record 2740)", function()
    reset({ "shield" })
    lightbind = false
    psion.dispatch()
    expect(has(entries(), "weave cleave Bob")).toBeTrue()
    expect(has(entries(), "lightbind")).toBeFalse()
  end)

  -- F9. Break-back: no psionGroupLock.cleared call in clean-up/001's clear branch, or in the solo sendAttack.
  it("F9: a queue clear, or a solo round, drops the group round's pending charge", function()
    reset()
    sr()
    expect(ataxiaTemp.psionGroupPending ~= nil).toBeTrue()
    line = "[System]: Queued free commands cleared."
    matches = assert(TL.captures(TL.patterns(RAN), line))
    apostate, ataxia_attackQueueCleared = nil, nil
    dofile(RAN)
    expect(ataxiaTemp.psionGroupPending).toBeNil()
    sr()
    psion.dispatch()
    expect(ataxiaTemp.psionGroupPending).toBeNil()
    runLine("WEAVE DEATHBLOW BOB")
    expect(streak("paralysis")).toBe(0)
  end)
end)


describe("Psion solo round: one queue entry a command", function()
  -- Break-back: the old sendAttack (`queue addclear free wield right shield;...` in one line).
  it("each command its own free entry, the first ADDCLEAR; combatQueue's part raw; no separator inside an entry", function()
    reset({}, { pre = "stand;" })
    ataxia_contemplateFree = function() return true end
    psion.setMode("mind")
    psion.dispatch()
    expect(sent[1]).toBe("stand")
    expect(sent[2]).toBe("queue addclear free wield right shield")
    for i = 2, #sent do
      expect(has(sent[i], ";")).toBeFalse()
      expect(sent[i]:find("^queue add") ~= nil).toBeTrue()
    end
    expect(has(entries(), "contemplate Bob | weave prepare disruption | weave unweave Bob body")).toBeTrue()
  end)

  -- The game allows TEN queued commands across ALL queue types (kb/raw/help/4.6.1_queueing.txt:58): the worst case of
  -- each round stays at 7 or fewer, and ASSESS/CONTEMPLATE (they need balance and equilibrium, spend none with the trait)
  -- go before the spenders. combatQueue's part (stand, parry, a chase) goes raw: no queue slot.
  -- Break-back: put ASSESS/CONTEMPLATE after the weave in roundLines, or queue combatQueue's part.
  it("the worst case: at most 7 queue entries a round, the free riders before the spenders, the prefix raw", function()
    local function check()
      local q, assess, contemplate, spender = 0, nil, nil, nil
      for i, c in ipairs(sent) do
        if c:find("^queue add") then
          q = q + 1
          local x = c:match("^queue %a+ free (.+)$") or ""
          if x:find("^assess ") then assess = assess or i end
          if x:find("^contemplate ") then contemplate = contemplate or i end
          if x:find("^enact lightbind") or (x:find("^weave ") and not x:find("^weave prepare")) then spender = spender or i end
        end
      end
      expect(q <= 7).toBeTrue()
      expect(assess ~= nil and contemplate ~= nil and spender ~= nil).toBeTrue()
      expect(assess < spender and contemplate < spender).toBeTrue()
      return q
    end
    reset({}, { trans = 100, pre = "stand;parry head;" })
    lightbind = false
    ataxia_assessFree, ataxia_contemplateFree = function() return true end, function() return true end
    psion.setMode("mind")
    psion.dispatch()
    expect(sent[1]).toBe("stand;parry head")
    expect(check()).toBe(7)
    reset({}, { trans = 100, pre = "stand;parry head;" })
    ataxia_assessFree, ataxia_contemplateFree = function() return true end, function() return true end
    sr()
    expect(check()).toBe(6)
  end)

  -- Break-back: drop the raw CONTEMPLATE of sendAttack: no reading comes without the trait, and the excise starves.
  it("without the trait, CONTEMPLATE goes raw after the round, at most once per 4 s; with it, a queued entry", function()
    reset()
    psion.setMode("mind")
    psion.dispatch()
    expect(sent[#sent]).toBe("contemplate Bob")
    expect(has(table.concat(sent, "\n"), "queue add free contemplate")).toBeFalse()
    sent = {}
    psion.dispatch()
    expect(has(table.concat(sent, "\n"), "contemplate")).toBeFalse()
    now = now + 4
    sent = {}
    psion.dispatch()
    expect(sent[#sent]).toBe("contemplate Bob")
  end)

  -- Break-back: rider() sending `psi transcend` below 100 (the old round sent it every round).
  it("PSI TRANSCEND only at full transcendence (record 2723)", function()
    reset()
    psion.dispatch()
    expect(has(entries(), "psi transcend")).toBeFalse()
    reset({}, { trans = 100 })
    psion.dispatch()
    expect(has(entries(), "wield right shield | psi transcend muddle Bob | ")).toBeTrue()
  end)

  -- Break-back: prep() without the tprepare check.
  it("the preparation is not sent again while it is the game's last 'You prepare' line", function()
    reset()
    tprepare = "disruption"
    psion.dispatch()
    expect(has(entries(), "weave prepare")).toBeFalse()
  end)

  -- Break-back: psion.targetMana returning pm (any person's last reading).
  it("the excise reads the fresh reading of this target, strictly below 30 (record 2725), not pm", function()
    reset()
    pm = 20
    psion.dispatch()
    expect(has(entries(), "excise")).toBeFalse()
    reset({}, { manaPct = 30 })
    psion.dispatch()
    expect(has(entries(), "excise")).toBeFalse()
    reset({}, { manaPct = 29.5 })
    psion.dispatch()
    expect(has(entries(), "psi excise Bob")).toBeTrue()
  end)
end)

-- H1 (the B3 integration review): our own `queue addclearfull` is answered by "[System]: All queued commands cleared."
-- about 60 ms later (kb/mechanics/balance-and-queueing.md:269; kb/raw/live/2026-12-15_lesser_water_elementals.txt:65-66),
-- BEFORE the weave's run line. clean-up/001 called psionGroupLock.cleared on every clear line, so no piece was ever
-- charged live. This runs the REAL send wrapper (misc_scripts/031 + ataxia/003) and the REAL trigger.
-- Break-backs: (1) call psionGroupLock.cleared (not queueCleared) in clean-up/001: the first test fails;
-- (2) make ataxia_ownClearRecent return true always: the foreign-clear test fails.
describe("Psion sr: our own clear line does not wipe the pending charge", function()
  local function wrapped()
    reset()
    local base = {}
    ataxia_sendWrapped, ataxia_rawSend = nil, nil
    send = function(cmd) base[#base + 1] = cmd; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1 end
    ataxia_proneShieldFilter = function(out) return out end
    local cq = combatQueue
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    combatQueue = cq   -- 003 defines the real prefix (it needs the whole curing state); the stub keeps it out
    dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
    return base
  end
  local function clearLine()
    line = "[System]: All queued commands cleared."
    matches = assert(TL.captures(TL.patterns(RAN), line), "the clear-line pattern did not match")
    queue_Scan = function() end
    dofile(RAN)
  end
  it("sr, our clear line, then the run line: the streak is 1", function()
    local base = wrapped()
    sr()
    expect(#base > 0).toBeTrue()
    expect(has(base[1], "queue addclearfull")).toBeTrue()
    now = now + 0.06
    clearLine()
    expect(ataxiaTemp.psionGroupPending ~= nil).toBeTrue()
    runLine("WEAVE DEATHBLOW BOB")
    expect(streak("asthma")).toBe(1)
  end)
  it("a clear with no clearing send of ours in the last 3 s still wipes the pending record", function()
    local base = wrapped()
    sr()
    expect(ataxiaTemp.psionGroupPending ~= nil).toBeTrue()
    now = now + 5
    clearLine()
    expect(ataxiaTemp.psionGroupPending).toBeNil()
    runLine("WEAVE DEATHBLOW BOB")
    expect(streak("asthma")).toBe(0)
  end)
end)

end)

-- Restore every global this file changed or made, also after an early failure.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do
  if _G[k] ~= v then _G[k] = v end
end
table.contains = savedContains
if not ok then error("test_psion_wave_b3.lua stopped early: " .. tostring(err)) end
