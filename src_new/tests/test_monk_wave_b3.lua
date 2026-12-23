--- test_monk_wave_b3.lua -- wave B3 (docs/plans/all-classes-adaptive.md): the Monk on the group truelock engine, and every
-- Monk round one queue entry. The REAL engine (ataxia/012), the REAL Monk piece tables and run-line charge (monk/005), the
-- REAL Shikudo lock (shikudo/006, 007), the REAL Tekura group round (tekura/002), the REAL `bb` alias (tekura/002_bbbt),
-- the REAL run-line trigger (clean-up/001) on a captured run line, and the REAL round shim (ataxia/003). Facts:
-- .claude/classes/monk.md, "Kill routes (all)" and "Group truelock on the engine (`sr`)". Each case names its break-back
-- (each was reverted on 2026-12-17 and the case failed). Every global this file changes is restored at the end; the file
-- passes alone.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local RAN = "src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/001_Queue_Scanning.lua"
local BB = "src_new/aliases/levi_ataxia/for_levi/levi_062424/tekura/002_bbbt.lua"
local now, sent, echoes, raw = 1000, {}, {}, {}
local function has(s, part) return s ~= nil and tostring(s):find(part, 1, true) ~= nil end
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local ok, err = pcall(function()

local function load()
  ataxiaGroupLock, monkGroupLock, shikudo, shikudoLock, tekura6 = nil, nil, nil, nil, nil
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  for _, f in ipairs({ "ataxia/monk/004_Kai_And_Kata.lua", "ataxia/ataxia/012_Group_Lock_Engine.lua",
    "ataxia/monk/005_Monk_Group_Lock.lua", "levi_scripts/shikudo/006_CC_Shikudo_Dispatch.lua",
    "levi_scripts/shikudo/007_CC_Shikudo_Lock.lua", "levi_scripts/shikudo/011_Shikudo_Telepathy.lua",
    "levi_scripts/shikudo/013_Shikudo_Group_Damage.lua", "levi_scripts/tekura/002_Tekura_6Limb_Offense.lua" }) do
    dofile(LEVI .. f)
  end
end

-- A fresh fight on Bob. held: the target's afflictions (tAffs: V3 is off here). opts.allies: names in the room that are
-- party friends, with their class. opts.form / opts.stance: Shikudo or Tekura. opts.blocker: getLockingAffliction("name").
local function reset(held, opts)
  opts = opts or {}
  sent, echoes, raw = {}, {}, {}
  now = 1000
  target = "Bob"
  ataxia = { settings = { separator = ";", shikudoStaff = "staff77" },
    vitals = { form = opts.form, stance = opts.stance, kata = opts.kata or 3, kai = opts.kai, mp = opts.mp,
               maxmp = opts.maxmp }, playersHere = { "Bob" }, afflictions = {}, balances = {} }
  ataxiaTemp = { sendSerial = 0, kaiAt = opts.kai and now or nil }
  tAffs, lb = {}, {}
  for _, a in ipairs(held or {}) do tAffs[a] = true end
  gmcp = { Char = { Status = { class = "Monk" }, Vitals = { bal = "1", eq = "1" } },
           Room = { Info = { details = { "indoors" } } } }
  affConfigV3, haveAffV3, getAffProbabilityV3 = nil, nil, nil
  haveAff = function(a) return tAffs[a] and true or false end
  getLockingAffliction = function(kind) if kind == "name" then return opts.blocker end end
  getEpoch = function() return now end
  send = function(s) sent[#sent + 1] = s; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1 end
  ataxia_rawSend = function(s) raw[#raw + 1] = s end
  ataxiaEcho = function(s) echoes[#echoes + 1] = s end
  leviEcho = function(_, s) echoes[#echoes + 1] = s end
  cecho = function(s) echoes[#echoes + 1] = s end
  combatQueue = function() return "" end
  ataxia_assessFree = function() return false end
  ataxia_needLockBreak, reboundHold, ataxiaWhy, ataxia_pvpRoute, tekura, tparrying = nil, nil, nil, nil, nil, nil
  -- The alias path, the Monk default (ataxia/003); realShim loads the real one. The engine runs only on it.
  ataxia_roundMode = function() return "alias" end
  ataxiaBasher = nil -- a basher left on by another test file forces raw delivery
  ataxia_sendWrapped, retardDropDetectionTimer, mindlocked = nil, nil, nil
  ataxiaNDB_getClass = function(n) return (opts.allies or {})[n] or "Unknown" end
  ataxiaNDB_getCitizenship = function() return "Unknown" end
  ataxia_isFriend = function(n) return (opts.allies or {})[n] ~= nil end
  for n in pairs(opts.allies or {}) do ataxia.playersHere[#ataxia.playersHere + 1] = n end
  tempTimer, tempRegexTrigger = function() return 1 end, function() return 1 end
  killTrigger, killTimer = function() end, function() end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  load()
  if opts.stance then
    local hits = {}
    for _, l in ipairs(tekura6.ALL_LIMBS) do hits[l] = 30 end
    lb.Bob = { hits = hits }
    tekura6.state.lastTarget, tekura6.state.groupKai, tekura6.state.groupKaiSent = "Bob", {}, nil
  end
end
local function last() return sent[#sent] end
-- The REAL round shim (ataxia/003) behind a send that acts as the wrapper of misc_scripts/031 does.
local function realShim()
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end
  ataxia_sendWrapped = true
  send = function(cmd)
    local out = ataxia_roundDeliver(cmd)
    if out == "" then return true end
    sent[#sent + 1] = out
    ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
  end
end
local function streak(aff)
  local st = ataxiaTemp.groupLock
  local s = st and st.streaks and st.streaks[aff]
  return s and s.n or 0
end
-- The game's run line through the REAL trigger (clean-up/001); its form is captured at
-- kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825, and an alias of ours runs as "LVFREE"
-- (kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1836).
local function runLine(cmd)
  line = "[System]: Running queued free command: " .. cmd
  matches = assert(TL.captures(TL.patterns(RAN), line), "the run-line pattern did not match")
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil, nil
  bard, apostate, pariah, rwGroupLock, blademaster = nil, nil, nil, nil, nil
  dofile(RAN)
end
local ALLY = { allies = { Ada = "Serpent" } }
-- Two afflictions stuck that are no truelock piece: MIND IMPATIENCE may go (the maintainer, 2026-11-02: impatience only with
-- two or more stuck, prone not counting; the PM's ruling of 2026-12-17: in a group too).
local STUCK = { "clumsiness", "dizziness" }
local function plus(list, more) local o = {}; for _, a in ipairs(list) do o[#o + 1] = a end; for _, a in ipairs(more or {}) do o[#o + 1] = a end; return o end
local function with(t, extra) local o = {}; for k, v in pairs(t) do o[k] = v end; for k, v in pairs(extra or {}) do o[k] = v end; return o end

describe("the Monk row of CLASS_GIVES and the piece tables (wave B3)", function()
  -- The PM's ruling (wave B3 review): an ally monk is credited with what BOTH specs give. Break-back: the six-piece row.
  it("the Monk row names the two pieces both specs give (MIND IMPATIENCE, MIND PARALYSE)", function()
    reset({})
    expect(table.concat(ataxiaGroupLock.CLASS_GIVES.Monk.pieces, ",")).toBe("paralysis,impatience")
  end)
  -- Break-back: drop `gives` from monkGroupLock.SHIKUDO_SPEC: a missing anorexia outside Willow reads "unreachable".
  it("our Shikudo spec still gives every piece by its other forms: anorexia in Oak is not unreachable", function()
    reset(plus(STUCK, { "impatience", "asthma", "slickness" }), { form = "Oak", allies = { Ada = "Psion" } })
    local plan, why = monkGroupLock.plan("shikudo", "Oak")
    expect(plan ~= nil).toBeTrue()
    expect(has(why, "unreachable")).toBeFalse()
    expect(plan.picks[1].entry.cmd).toBe("nervestrike")
  end)
  -- Break-back: give TEKURA_SPEC `class = "Monk"`: the row claims asthma for Tekura and nothing is unreachable.
  it("a Tekura spec names no class: with a Psion ally, slickness and anorexia have no giver (damage)", function()
    reset({}, { stance = "Horse", allies = { Ada = "Psion" } })
    local plan, why = monkGroupLock.plan("tekura")
    expect(plan).toBeNil()
    expect(has(why, "unreachable")).toBeTrue()
  end)
  it("each form's strikes are its record's attack list", function()
    local LISTS = { Oak = "shikudo_oak_2502", Rain = "shikudo_rain_2497", Willow = "shikudo_willow_2491",
                    Gaital = "shikudo_gaital_2506", Maelstrom = "shikudo_maelstrom_2510", Tykonos = "shikudo_tykonos_2487" }
    reset({})
    for form, file in pairs(LISTS) do
      local attacks = read("kb/raw/abadmin/" .. file .. ".txt"):match("Attacks: ([^\n]+)") or ""
      for _, strike in pairs(monkGroupLock.FORM_GIVES[form]) do
        local word = strike:match("^(%a+)"):upper()
        expect(form .. " " .. tostring(has(attacks, word))).toBe(form .. " true")
      end
    end
  end)
end)

describe("Shikudo sr on the engine (007 through monk/005)", function()
  -- Break-back: drop the monkGroupLock.shikudoRound call in 007 dispatch: the lock's own combo goes.
  it("an ally known, two afflictions stuck, Oak: MIND IMPATIENCE first (the engine's order)", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free mind impatience Bob")
  end)
  -- The maintainer's rule in a group (the PM's ruling, 2026-12-17). Break-back: give impatience `mindNeeds` instead of
  -- `impatienceNeeds` in monkGroupLock.spec: MIND IMPATIENCE goes with nothing stuck.
  it("fewer than two stuck (prone does not count): impatience waits, the engine's next pieces go", function()
    reset({}, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free wield staff77;combo Bob risingkick torso nervestrike livestrike")
    reset({ "prone", "clumsiness" }, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    expect(has(last(), "mind impatience")).toBeFalse()
    local plan = monkGroupLock.plan("shikudo", "Oak")
    expect(has(plan.skipped.impatience, "impatience waits for 2 afflictions stuck on the target (1 now)")).toBeTrue()
  end)
  -- The simulator's seat reads the literal's own count of the engine's view. Break-back: drop the `aff ~= "prone"` test
  -- in the literal: prone and one more pass.
  it("the literal's count (the simulator's seat): two held, prone not counting", function()
    reset({})
    local needs = monkGroupLock.SHIKUDO_SPEC.pieces.impatience.needs
    expect((needs({ held = { prone = 1, asthma = 1 } }))).toBeFalse()
    expect((needs({ held = { asthma = 1, slickness = 0.8 } }))).toBeTrue()
    expect((monkGroupLock.TEKURA_SPEC.pieces.impatience.needs({ held = { asthma = 1, slickness = 0.5 } }))).toBeFalse()
  end)
  it("an ally known, impatience held, Oak: the combo's staff strikes are NERVESTRIKE and LIVESTRIKE", function()
    reset({ "impatience" }, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free wield staff77;combo Bob risingkick torso nervestrike livestrike")
  end)
  it("Rain, impatience and paralysis held: RUKU TORSO for slickness, then the form's own strike", function()
    reset({ "impatience", "paralysis", "asthma" }, with(ALLY, { form = "Rain" }))
    shikudoLock.dispatch()
    expect(has(last(), "combo Bob frontkick ")).toBeTrue()
    expect(has(last(), " ruku torso ")).toBeTrue()
  end)
  -- Break-back: drop the `count > 0` check in monkGroupLock.plan: alone, sr sends MIND IMPATIENCE with nothing stuck.
  it("no ally known: the lock's own round, the same as with no engine loaded", function()
    reset({}, { form = "Oak" })
    shikudoLock.dispatch()
    local withEngine = last()
    reset({}, { form = "Oak" })
    monkGroupLock = nil
    shikudoLock.dispatch()
    expect(withEngine).toBe(last())
    expect(has(withEngine, "mind impatience")).toBeFalse()
  end)
  -- Break-back: drop `opts.mindOk` in shikudoRound: the third MIND round in a row goes out past 007's cap.
  it("at the MIND cap the engine's strikes go, and the MIND piece waits", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    shikudoLock.state.mindRun = shikudoLock.config.maxMindRounds
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free wield staff77;combo Bob risingkick torso nervestrike livestrike")
  end)
  -- Break-back: drop `e.needs = mindNeeds` in monkGroupLock.spec: the MIND command goes below the mana floor.
  it("below the mana floor no MIND command: the strikes", function()
    reset(STUCK, with(ALLY, { form = "Oak", mp = 300, maxmp = 1000 }))
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free wield staff77;combo Bob risingkick torso nervestrike livestrike")
  end)
  it("the class blocker after the pieces: KURO against FITNESS", function()
    reset({ "impatience", "paralysis", "asthma", "slickness", "anorexia" }, with(ALLY, { form = "Oak", blocker = "weariness" }))
    shikudoLock.dispatch()
    expect(has(last(), "combo Bob risingkick torso kuro ")).toBeTrue()
  end)
end)

describe("Monk group rounds: the engine is charged on the game's run line", function()
  -- Build rule 1: the maintainer holds the key. Break-back: charge in monkGroupLock.expect (on the send): the streak rises
  -- with no run line and impatience rests after four presses.
  it("held key: four presses 0.43 s apart with no run line charge nothing", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    for _ = 1, 4 do shikudoLock.dispatch(); now = now + 0.43 end
    expect(#sent).toBe(4)
    expect(streak("impatience")).toBe(0)
    expect(ataxiaTemp.groupLock.resting.impatience).toBeNil()
  end)
  -- Break-back: drop the monkGroupLock.ran call from clean-up/001: the run line charges nothing.
  it("the alias round's run line (the REAL shim, LVFREE) charges both strikes' pieces once", function()
    reset({ "impatience" }, with(ALLY, { form = "Oak" }))
    realShim()
    shikudoLock.dispatch()
    expect(last()).toBe("queue addclear free lvfree")
    expect(has(table.concat(raw, "|"), "setalias lvfree wield staff77/combo Bob risingkick torso nervestrike livestrike")).toBeTrue()
    runLine("LVFREE")
    expect(streak("paralysis")).toBe(1); expect(streak("asthma")).toBe(1)
    runLine("LVFREE") -- the record is spent
    expect(streak("paralysis")).toBe(1)
  end)
  -- Break-back: match the run line on "combo bob" alone: the replaced round is charged.
  it("a replaced round charges nothing; the one that runs charges its own", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()                 -- mind impatience Bob
    tAffs.impatience = true
    shikudoLock.dispatch()                 -- replaces it: the combo
    runLine("MIND IMPATIENCE BOB")
    expect(streak("impatience")).toBe(0)
    runLine("WIELD STAFF77")               -- the raw path prints only the first command: nothing is charged
    expect(streak("paralysis")).toBe(0)
  end)
  -- Break-back: drop the target check in monkGroupLock.ran: the old target's round charges the new target.
  it("a round that runs after a target change charges nothing", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    target = "Ada"
    runLine("MIND IMPATIENCE BOB")
    expect(streak("impatience")).toBe(0)
  end)
end)

describe("Tekura sr on the engine (tekura/002 runGroup through monk/005)", function()
  -- Break-back: drop the monkGroupLock.tekuraRound call in runGroup: KAI ENFEEBLE goes first.
  it("an ally known (a Serpent: its row gives the rest), prone, 70 kai: MIND IMPATIENCE before KAI ENFEEBLE", function()
    reset(plus({ "prone" }, STUCK), { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free mind impatience Bob")
    tAffs.impatience = true
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free mind paralyse Bob")
    tAffs.paralysis = true
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  it("Tekura, nothing stuck: MIND PARALYSE; with paralysis alone on, impatience waits and the kai ladder goes", function()
    reset({ "prone" }, { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free mind paralyse Bob")
    tAffs.paralysis = true
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  -- Break-back: drop `opts.damage` in runGroup (or the { damage = true } of shikudo/013): srd sends the MIND command.
  it("srd is damage only: KAI ENFEEBLE", function()
    reset({ "prone" }, { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    dofile(LEVI .. "levi_scripts/shikudo/013_Shikudo_Group_Damage.lua")
    shikudoDmg.group()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  it("no ally known: the kai ladder as before", function()
    reset({ "prone" }, { stance = "Horse", kai = 70 })
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  it("a kai ability sent and not yet answered keeps its place before the engine", function()
    reset({ "prone" }, { stance = "Horse", kai = 70 })
    tekura6.dispatch.runGroup()            -- kai enfeeble, no ally yet
    ataxia_isFriend = function(n) return n == "Ada" end
    ataxiaNDB_getClass = function(n) return n == "Ada" and "Serpent" or "Unknown" end
    ataxia.playersHere[#ataxia.playersHere + 1] = "Ada"
    now = now + 1
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  it("the MIND command is charged on its run line, and a zz round after it clears the record", function()
    reset(STUCK, { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    tekura6.dispatch.runGroup()
    runLine("MIND IMPATIENCE BOB")
    expect(streak("impatience")).toBe(1)
    tekura6.dispatch.runGroup()
    tekura6.sendAttack("combo Bob snk left spp left spp right") -- a zz round replaces the queued MIND command
    runLine("MIND IMPATIENCE BOB")
    expect(streak("impatience")).toBe(1)
  end)
end)

-- Build rule 2 (the Depthswalker review, 2026-12-17): the game holds TEN queued commands across all queues
-- (kb/raw/help/4.6.1_queueing.txt:58), so a round stays at 7 or fewer entries; and ASSESS, which needs balance without
-- spending it, goes BEFORE the spender (after it, it waits for the spent balance and the next press wipes it).
describe("Monk rounds with the REAL prefix: queue entries and the ASSESS rider", function()
  local function queueLines()
    local n = 0
    for _, s in ipairs(sent) do if s:find("^queue ") then n = n + 1 end end
    return n
  end
  local function aliasText()
    local rs = ataxiaTemp.roundSend
    return rs and rs.aliases and rs.aliases.lvfree and rs.aliases.lvfree.text or ""
  end
  -- Break-back: put the ASSESS after the line in shikudo.withAssess (006): the alias ends with it, after the combo.
  for _, case in ipairs({ { "Oak, the engine's combo", { "impatience" }, "combo Bob " },
                          { "Oak, the engine's MIND round", STUCK, "mind impatience Bob" } }) do
    it("Shikudo sr (" .. case[1] .. "): one queue entry, ASSESS before the spender", function()
      reset(case[2], with(ALLY, { form = "Oak" }))
      realShim()
      dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")   -- the REAL combatQueue prefix (g body, g gold, stand)
      ataxia_assessFree = function() return true end
      shikudoLock.dispatch()
      expect(queueLines()).toBe(1)
      local text = aliasText()
      expect(has(text, "g body/g gold")).toBeTrue()
      local a, s = text:find("assess Bob", 1, true), text:find(case[3], 1, true)
      expect(a ~= nil and s ~= nil and a < s).toBeTrue()
      expect(text:find("assess", s, true)).toBeNil()
    end)
  end
  it("Tekura sr and the raw bb path stay at 2 entries or fewer", function()
    reset({}, { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    realShim()
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    tekura6.dispatch.runGroup()
    expect(queueLines()).toBe(1)
    reset({ "prone" }, { stance = "Horse", kai = 40 })
    ataxia.settings.roundDelivery = { monk = "raw" }
    realShim()
    body(BB)()
    expect(queueLines()).toBe(2)
  end)
end)

-- The wave B3 review. MEDIUM: on the raw path the run line names only the first command (G BODY), so the engine's pieces
-- were never charged; a round over the alias limit goes raw too. LOW: any other Monk round clears the engine's record.
describe("Monk engine rounds: the raw path, the long round, and the record", function()
  -- Break-back: drop the ataxia_roundMode check in monkGroupLock.plan: the raw path sends the engine's MIND command.
  it("the raw path (`aconfig rounds raw`): no engine round, the class's own round", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    ataxia_roundMode = function() return "raw" end
    shikudoLock.dispatch()
    expect(has(last(), "mind impatience")).toBeFalse()
    reset(plus({ "prone" }, STUCK), { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    ataxia_roundMode = function() return "raw" end
    tekura6.dispatch.runGroup()
    expect(last()).toBe("queue addclear free kai enfeeble Bob")
  end)
  -- Break-back: drop the lastDelivered branch of monkGroupLock.expect: the long round is never charged.
  it("a round over the alias limit goes raw and is charged once when it leaves (chargeIfSent)", function()
    reset({ "impatience" }, with(ALLY, { form = "Oak" }))
    realShim()
    ataxia.settings.shikudoStaff = string.rep("x", 130)
    shikudoLock.dispatch()
    expect(has(last(), "queue addclear free wield " .. string.rep("x", 130))).toBeTrue()
    expect(streak("paralysis")).toBe(1); expect(streak("asthma")).toBe(1)
    expect(ataxiaTemp.monkGroupPending).toBeNil()
  end)
  -- v4.7.800: with nothing on the floor and the Monk standing the prefix is empty, so a MIND round is ONE command and goes
  -- raw in alias mode; its run line names it. Break-back: drop `rawFirst(delivered) ~= mainLow` in monkGroupLock.expect:
  -- each press charges, and after four impatience rests 8 s although the game ran nothing.
  for _, case in ipairs({
    { "Tekura", plus({ "prone" }, STUCK), { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } }, function() tekura6.dispatch.runGroup() end },
    { "Shikudo", STUCK, with(ALLY, { form = "Oak" }), function() shikudoLock.dispatch() end } }) do
    it(case[1] .. ": four presses of a one-command MIND round, no run line: nothing charged; its run line charges once", function()
      reset(case[2], case[3])
      realShim()
      dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")   -- the REAL combatQueue prefix
      ataxiaTemp.roomLoot = {}
      ataxia_assessFree = function() return false end   -- no ASSESS rider (it makes the Shikudo round two commands)
      shikudoLock.state.runLine = true   -- a run line was read before: 007 counts its MIND cap there, not at the press
      for _ = 1, 4 do
        case[4]()
        expect(last()).toBe("queue addclear free mind impatience Bob")
        expect(streak("impatience")).toBe(0)
        now = now + 0.2
      end
      expect(ataxiaTemp.groupLock.resting.impatience).toBeNil()
      runLine("MIND IMPATIENCE BOB")
      expect(streak("impatience")).toBe(1)
    end)
  end
  -- Break-back: drop the expect(nil) after 006's send (or in the bb alias): the engine's record stays and a later run line
  -- of that text charges it.
  it("a zz round (006) or a bb press after an engine round clears its record", function()
    reset(STUCK, with(ALLY, { form = "Oak" }))
    shikudoLock.dispatch()
    expect(ataxiaTemp.monkGroupPending ~= nil).toBeTrue()
    shikudo.dispatch()
    expect(ataxiaTemp.monkGroupPending).toBeNil()
    reset(plus({ "prone" }, STUCK), { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } })
    tekura6.dispatch.runGroup()
    expect(ataxiaTemp.monkGroupPending ~= nil).toBeTrue()
    body(BB)()
    expect(ataxiaTemp.monkGroupPending).toBeNil()
  end)
end)

-- The wave B3 review (HIGH): a slowed round (retardation) sends ONE command, picked by ataxia/003 roundSlowPick. Every
-- Monk round builder through the REAL shim: each sends its attack (or the step the attack needs first).
describe("a slowed Monk round sends its attack, for every builder", function()
  local function slowed(held, opts, press, want)
    reset(held, opts)
    realShim()
    ataxia.retardation, retardDropDetectionTimer = true, 1
    press()
    local text = ataxiaTemp.roundSend and ataxiaTemp.roundSend.aliases.lvfree and ataxiaTemp.roundSend.aliases.lvfree.text
    if not tostring(text):find(want) then error("slowed sent [" .. tostring(text) .. "] want " .. want .. " | sent " .. table.concat(sent, " | "), 2) end
  end
  -- Break-back: take `unwield` out of ROUND_SLOW_SKIP (ataxia/003): the Tekura rounds send `unwield all`.
  it("tekura/002: zz (TK6) sends its combo; sr's kai ladder its KAI ENFEEBLE; sr's engine its MIND command", function()
    slowed({}, { stance = "Horse", kai = 70 }, function() tekura6.dispatch.run() end, "^combo Bob ")
    slowed({ "prone" }, { stance = "Horse", kai = 70 }, function() tekura6.dispatch.runGroup() end, "^kai enfeeble Bob$")
    slowed(plus({ "prone" }, STUCK), { stance = "Horse", kai = 70, allies = { Ada = "Serpent" } },
      function() tekura6.dispatch.runGroup() end, "^mind impatience Bob$")
  end)
  it("shikudo 006, 007 (own and engine), 011 and 013 each send their attack", function()
    slowed({}, { form = "Oak" }, function() shikudo.dispatch() end, "^combo Bob ")
    slowed({}, { form = "Oak" }, function() shikudoLock.dispatch() end, "^combo Bob ")
    slowed({ "impatience" }, with(ALLY, { form = "Oak" }), function() shikudoLock.dispatch() end, "^combo Bob risingkick torso nervestrike livestrike$")
    slowed(STUCK, with(ALLY, { form = "Oak" }), function() shikudoLock.dispatch() end, "^mind impatience Bob$")
    slowed({ "asthma", "slickness" }, { form = "Oak" }, function() shikudo.dispatchMind() end, "^combo Bob ") -- 011 picks its combo here
    slowed({}, { form = "Rain", mp = 900, maxmp = 1000 }, function() shikudoDmg.group() end, "^mind crush Bob$")
  end)
  it("bb sends KAI TRANSITION BEAR first (the stance BBT needs), then the BBT once in Bear", function()
    slowed({ "prone" }, { stance = "Horse", kai = 40 }, function() body(BB)() end, "^kai transition bear$")
    slowed({ "prone" }, { stance = "Bear", kai = 40 }, function() body(BB)() end, "^bbt Bob$")
  end)
end)

describe("the bb alias: one queue entry (build rule 2)", function()
  local function bb() body(BB)() end
  -- Break-back: restore the old body (`send("queue addclear free kai transition bear;bbt " ..target)` on every path): on
  -- the raw path the mock splits the `;`, so the BBT goes as a bare command.
  it("raw path: the transition queued, then the BBT as its own entry after it", function()
    reset({ "prone" }, { stance = "Horse", kai = 40 })
    ataxia.settings.roundDelivery = { monk = "raw" }
    realShim()
    bb()
    expect(table.concat(sent, "|")).toBe("queue addclear free kai transition bear|queue add free bbt Bob")
  end)
  -- Break-back: take monk out of ROUND_DEFAULT_ALIAS (ataxia/003): the line goes raw and only the transition is queued.
  it("alias path (the Monk default): one server alias holds the transition and the BBT", function()
    reset({ "prone" }, { stance = "Horse", kai = 40 })
    realShim()
    bb()
    expect(table.concat(raw, "|")).toBe("setalias lvfree kai transition bear/bbt Bob")
    expect(table.concat(sent, "|")).toBe("queue addclear free lvfree")
  end)
  it("kai not read this session: the BBT alone, and the reason said", function()
    reset({ "prone" }, { stance = "Horse" })
    bb()
    expect(table.concat(sent, "|")).toBe("queue addclear free bbt Bob")
    expect(has(table.concat(echoes, "|"), "KAI TRANSITION needs 10 kai")).toBeTrue()
  end)
  it("in Bear stance: the BBT alone; no target: nothing sent, the reason said", function()
    reset({ "prone" }, { stance = "Bear", kai = 40 })
    bb()
    expect(table.concat(sent, "|")).toBe("queue addclear free bbt Bob")
    reset({}, { stance = "Bear", kai = 40 })
    target = nil
    bb()
    expect(#sent).toBe(0)
    expect(has(table.concat(echoes, "|"), "no target")).toBeTrue()
  end)
end)

end)

-- Restore the shared Lua state.
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
