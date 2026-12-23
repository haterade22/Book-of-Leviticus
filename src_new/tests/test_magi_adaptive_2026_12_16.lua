--- test_magi_adaptive_2026_12_16.lua -- the Magi phase 2 of the adaptive offense (2026-12-16): xx runs the decision
-- model of the simulator's fork F7 (tools/sim/magi/pickers/fork_adaptive.lua), the round is one queue entry, OVERLOAD
-- gives all five afflictions of its record, and the target's dissonance stage is counted from the game's hum line.
-- Facts, grades and the simulation: .claude/classes/magi.md "Adaptive forks". The REAL 004, V3 tracker, trigger 042,
-- the mm alias and the round shim (ataxia/003) run here. Each case names its break-back. Every global this file
-- changes is restored at the end.

local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/magi_offense_tracking/"
local MM = "src_new/aliases/levi_ataxia/for_levi/levi_062424/magi_things/006_Magi_Mode.lua"
local XX = "src_new/aliases/levi_ataxia/for_levi/levi_062424/155_Second_Attack_(All_Classes).lua"
local NAME = "Aegoth"
local now, sent, raw, echoes, frame = 5000, {}, {}, {}, nil

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

-- One physical row of the game through one real trigger. false when no pattern matches it.
local function rowAt(path, text)
  local m = TL.captures(TL.patterns(path), text)
  if not m then return false end
  line, matches = text, m
  body(path)()
  return true
end
local function row(file, text) return rowAt(TRIG .. file, text) end
local HERB002 = "src_new/triggers/levi_ataxia/for_levi/leviticus/herbs/002_Goldenseal_(Madness).lua"
local DIED = "src_new/triggers/levi_ataxia/for_levi/leviticus/401_Target_Has_Died.lua"
-- The death line through the real 401, with the stubs its other branches need, all put back (as test_magi_pharaus).
local function died(text)
  local keep = {}
  local names = { "resetStatesV3", "ataxia_resetTargetBals", "twohanded_resetFractures", "expandAlias", "shikudo",
    "ataxia_paused", "ataxiaToggle", "ataxia_isClass", "tAffs", "php", "targetHealth" }
  for _, k in ipairs(names) do keep[k] = _G[k] end
  resetStatesV3, ataxia_resetTargetBals, twohanded_resetFractures = function() end, function() end, function() end
  expandAlias, shikudo, ataxiaToggle = function() end, nil, function() end
  ataxia_paused, ataxia_isClass = function() return false end, function() return false end
  local ran, why = pcall(rowAt, DIED, text)
  for _, k in ipairs(names) do _G[k] = keep[k] end
  if not ran then error(why, 0) end
  return why
end

local ok, err = pcall(function()

magi = nil
for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "tAffsV2", "tAffStacksV2" }) do _G[k] = nil end
ataxia = { afflictions = {}, settings = { separator = ";" }, vitals = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
ataxiaBasher = { enabled = false }
target, partyrelay, targetHealth, php, ataxiaWhy, vibes_inRoom = NAME, true, nil, nil, nil, {}
gmcp = { Char = { Status = { class = "Magi" }, Vitals = { bal = "1", eq = "1", charstats = {} } } }
getEpoch = function() return now end
send = function(c) sent[#sent + 1] = c end
cecho = function(s) echoes[#echoes + 1] = s end
echo, ataxiaEcho, decho = cecho, cecho, cecho
raiseEvent, checkTargetLocks = function() end, function() end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
tempTimer = function() return 1 end
killTimer = function() end
ataxia_magiHands = function() return "staff569815", "shield45368" end
ataxia_targetClass = function() return "monk" end
ataxia_roundMode = nil
-- What the real herbs/002 trigger calls that the loaded files do not give.
isTargeted = function(n) return type(n) == "string" and type(target) == "string" and n:lower() == target:lower() end
tBals = { tree = true, focus = true, plant = true, timers = {} }
predictBal, selectString, fg, resetFormat = function() end, function() end, function() end, function() end
tdeliverance, anorexiaFailsafe, passiveFailsafe, lastFocus = nil, nil, nil, nil
for _, f in ipairs({ "ataxia/017_Affliction_Management.lua", "ataxia/curing/002_Wide_Groups.lua",
  "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "ataxia/014_Balance_Timers.lua",
  "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua",
  "levi_scripts/mage/001_Resonance.lua", "levi_scripts/mage/004_Magi_Offense.lua" }) do dofile(LEVI .. f) end
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
ataxia_partyCallAllowed = function() return true end
ataxia_isCalledAff = function() return false end
get_resonance = nil   -- the levels are written straight into magi.resonance here

local function affs(list)
  tAffs = {}
  resetStatesV3()
  for _, a in ipairs(list or {}) do
    if a == "frozen" then applyAffV3("shivering") end
    tAffs[a] = true
    applyAffV3(a)
  end
end
-- A fresh fight on Aegoth in mode adaptive. o.hp: our reading of him, just now (none: no HEALTH INSPECTOR).
local function world(o)
  o = o or {}
  now = now + 100
  target, sent, raw, echoes = NAME, {}, {}, {}
  magi.offense.reset()
  local st = magi.offense.state
  st.sentAt, st.mode, st.scalded, st.conflagrated = nil, o.mode or "adaptive", o.scalded or false, o.conflagrated or false
  st.burns, st.calcifiedTorso, st.partyrelay = o.burns or 0, false, true
  st.adaptSig, st.adaptSent, st.probeAt, st.probeWho, st.convergeAt = nil, nil, nil, nil, nil
  ataxiaTemp = { wieldedItems = { ["569815"] = "a primordial staff", ["45368"] = "a Shield of Absorption" } }
  targetHealth, php = o.hp, nil
  if o.hp then ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = o.hp, NAME, now end
  gmcp.Char.Vitals.eq = "1"
  magi.resonance = { air = 0, earth = 0, fire = 0, water = 0 }
  for k, v in pairs(o.reso or {}) do magi.resonance[k] = v end
  affs(o.affs)
end
-- The spell of one press, out of the command that went to the server (raw layout: wields, then the queued spell).
local function press()
  sent = {}
  magi.offense.state.sentAt = nil
  magi.offense.dispatch()
  local c = sent[#sent]
  if not c then return nil end
  return (c:match("freestand (.-);assess") or c):gsub(" at " .. NAME, "")
end
local function mm(arg) matches = { "mm " .. arg, arg }; body(MM)() end
local function logging()
  frame = { skips = {}, picks = 0 }
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...) frame.pick, frame.pickWhy, frame.picks = name, string.format(fmt, ...), frame.picks + 1 end,
    skip = function(name, fmt, ...) frame.skips[#frame.skips + 1] = name .. ": " .. string.format(fmt, ...) end,
    hold = function(fmt, ...) frame.hold = string.format(fmt, ...) end,
  }
end

-- The captured lines (kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt:5905 and :5879).
local HUM = "A dissonant hum rises from the body of Aegoth."
local PLUMBUM = "Aegoth eats a plumbum flake."

describe("magi adaptive: the fire build and the kills (fork F7)", function()
  -- Break-back for each: delete its add(...) line in selectAdaptive.
  it("a fresh target: magma; scalded: dehydrate to water 2; then the mudslide at water 2", function()
    world()
    expect(press()).toBe("cast magma")
    world({ scalded = true })
    expect(press()).toBe("cast dehydrate")
    world({ scalded = true, reso = { water = 2 } })
    expect(press()).toBe("cast mudslide")
    world({ scalded = true, reso = { water = 2 }, affs = { "slickness" } })
    expect(press()).toBe("cast firelash")
  end)

  -- Break-back: the shalestorm rung (the sim's S4, a shield raised again after each strip: 7-27% kills without it).
  it("earth 2 and no storm running: shalestorm, before the firelash; with a storm up: firelash", function()
    world({ scalded = true, reso = { earth = 2, water = 2 }, affs = { "slickness" } })
    expect(press()).toBe("cast shalestorm")
    world({ scalded = true, reso = { earth = 2, water = 2 }, affs = { "slickness" } })
    magi.offense.state.shalestorm = true
    expect(press()).toBe("cast firelash")
  end)

  -- MEDIUM 4 of the review. Break-back: the ARMS_ONE skip: magma ("Requires arms: 1", record 3145) goes out and the
  -- game refuses it.
  it("both our arms out: the arms-1 spells are skipped (magma, dehydrate), firelash goes", function()
    world()
    local keep = ataxia_selfArmsOut
    ataxia_selfArmsOut = function() return true end
    expect(press()).toBe("cast firelash")
    ataxia_selfArmsOut = keep
    expect(press()).toBe("cast magma")
  end)

  it("two burns and fire 2: conflagrate; fire 3 after it: emanation fire", function()
    world({ scalded = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast conflagrate")
    world({ hp = 60, scalded = true, conflagrated = true, burns = 2, reso = { fire = 3, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast emanation fire")
  end)

  -- Break-back: drop the probe (rung 2); with no reading the old route never destroys (the sim's S9: 67-90%).
  it("no health reading: a DESTROY probe while conflagrated, once in 6 s", function()
    world({ scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast destroy")
    now = now + 2
    expect(press()).toBe("cast firelash")
    now = now + 4.1
    expect(press()).toBe("cast destroy")
  end)

  -- Break-back: reset() without the adaptive stamps (the simulator found every later probe held back).
  it("a new target (reset) starts clean: the probe is due again at once", function()
    world({ scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast destroy")
    magi.offense.reset()
    local st = magi.offense.state
    st.scalded, st.conflagrated, st.burns = true, true, 2
    expect(press()).toBe("cast destroy")
  end)

  it("a reading over 40%: no destroy and no probe; at 38% from this round's ASSESS: destroy (P1)", function()
    world({ hp = 45, scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast firelash")
    world({ hp = 38, scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning", "slickness" } })
    expect(press()).toBe("cast destroy")
  end)

  -- Break-back: the adaptive branch of P2 (the probe waits behind the shield).
  it("a shield with the probe due: erode maintain; with nothing waiting: a meteorite", function()
    world({ scalded = true, conflagrated = true, burns = 2, reso = { fire = 2 }, affs = { "burning", "shield" } })
    expect(press()).toBe("cast erode maintain")
    world({ scalded = true, reso = { fire = 1 }, affs = { "shield" } })
    expect(press()).toBe("cast meteorite flaming 4")
  end)

  it("frozen: the frozen chain (freeze to water and air 2, then hypothermia)", function()
    world({ scalded = true, reso = { water = 1, air = 2 }, affs = { "frozen" } })
    expect(press()).toBe("cast freeze")
    world({ scalded = true, reso = { water = 2, air = 2 }, affs = { "frozen" } })
    expect(press()).toBe("cast hypothermia")
  end)

  -- The rungs the review found untested. Break-back for each: delete its add(...) in selectAdaptive.
  it("the torso kill: earth 3 and a calcified torso they did not cure 10 s on: emanation earth", function()
    world({ scalded = true, reso = { earth = 3, water = 2 }, affs = { "slickness" } })
    local st = magi.offense.state
    st.calcifiedTorso, st.calcifyAt, st.calcifyWho, st.torsoKills = true, now - 11, NAME, 0
    expect(press()).toBe("cast emanation earth")
  end)

  it("overload inside adaptive: the focus lock on, asthma missing, a spare vibration: overload asthma", function()
    ataxia.settings.magiOverload = true
    world({ scalded = true, reso = { water = 2 }, affs = { "paralysis", "slickness", "anorexia" } })
    vibes_inRoom = { lullaby = true }
    expect(press()).toBe("vibe destabilise lullaby Aegoth asthma")
    ataxia.settings.magiOverload, vibes_inRoom = nil, {}
  end)

  it("weary at water under 3: dehydrate (a burn); not weary: firelash", function()
    world({ scalded = true, reso = { water = 2 }, affs = { "slickness", "weariness" } })
    expect(press()).toBe("cast dehydrate")
    world({ scalded = true, reso = { water = 2 }, affs = { "slickness" } })
    expect(press()).toBe("cast firelash")
  end)

  it("a filler: firelash sent three times with no change, then the first filler (dehydrate)", function()
    world({ scalded = true, reso = { water = 2 }, affs = { "slickness" } })
    for _ = 1, 3 do expect(press()).toBe("cast firelash"); now = now + 1.9 end
    expect(press()).toBe("cast dehydrate")
  end)

  -- The intended behaviour: STRIP FIRST. A ready convergence or the frozen chain behind a shield gets ERODE MAINTAIN
  -- (P2), then the kill. Break-back: the convergence or frozen term of P2's adaptive branch.
  it("convergence ready behind a shield: erode maintain, then convergence", function()
    world({ scalded = true, reso = { air = 2, earth = 2, fire = 2, water = 2 }, affs = { "shield" } })
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    expect(press()).toBe("cast erode maintain")
    affs({})
    now = now + 2
    expect(press()).toBe("cast convergence")
  end)

  -- The fix review, LOW. Break-back: P2's convergence term without the arms test: an erode for a convergence that
  -- cannot follow ("Requires arms: 1", record 3149).
  it("both our arms out, a shield, the count at 4: the strip is a meteorite, not the erode for a convergence", function()
    world({ scalded = true, reso = { air = 2, earth = 2, fire = 2, water = 2 }, affs = { "shield" } })
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    local keep = ataxia_selfArmsOut
    ataxia_selfArmsOut = function() return true end
    local got = press()
    ataxia_selfArmsOut = keep
    expect(got:match("^cast meteorite ") ~= nil).toBeTrue()
  end)

  it("the frozen chain behind a shield: erode maintain", function()
    world({ scalded = true, reso = { water = 2, air = 2 }, affs = { "frozen", "shield" } })
    expect(press()).toBe("cast erode maintain")
  end)

  -- LOW of the review. Break-back: P2's probe term without the stamp: an erode at the shield 2 s after a probe.
  it("a probe 2 s ago: a shield gets a meteorite, not the erode for a probe", function()
    world({ scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning" } })
    expect(press()).toBe("cast destroy")
    affs({ "burning", "shield" })
    now = now + 2
    expect(press()).toBe("cast meteorite flaming 4")
    now = now + 4.1
    expect(press()).toBe("cast erode maintain")
  end)

  it("every pick writes one decision-log row with its reason", function()
    logging()
    world()
    press()
    expect(frame.picks).toBe(1)
    expect(frame.pick).toBe("magma")
    expect(frame.pickWhy).toContain("adaptive fire build: not scalded")
    expect(table.concat(frame.skips, "\n")).toContain("convergence: needs stage 4")
    ataxiaWhy = nil
  end)
end)

describe("magi adaptive: the target's dissonance stage and CONVERGENCE", function()
  -- Break-back: trigger 042 not calling noteHum, or dissStage not read by rung 1.
  it("four hums through trigger 042 and every plane at 2: convergence, then one try in 30 s", function()
    world({ scalded = true, reso = { air = 2, earth = 2, fire = 2, water = 2 } })
    for _ = 1, 3 do expect(row("042_Dissonant_Hum.lua", HUM)).toBeTrue() end
    expect(magi.offense.dissStage(NAME)).toBe(3)
    expect(press() ~= "cast convergence").toBeTrue()
    expect(row("042_Dissonant_Hum.lua", HUM)).toBeTrue()
    expect(press()).toBe("cast convergence")
    now = now + 3
    expect(press() ~= "cast convergence").toBeTrue()
  end)

  it("a plumbum eat ends the count only when no other goldenseal affliction is on him; 90 s with no hum ends it", function()
    world({ affs = { "epilepsy" } })
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    expect(row("042_Dissonant_Hum.lua", PLUMBUM)).toBeTrue()
    expect(magi.offense.dissStage(NAME)).toBe(4)
    affs({})
    row("042_Dissonant_Hum.lua", PLUMBUM)
    expect(magi.offense.dissStage(NAME)).toBe(0)
    for _ = 1, 2 do row("042_Dissonant_Hum.lua", HUM) end
    now = now + 91
    expect(magi.offense.dissStage(NAME)).toBe(0)
  end)

  -- MEDIUM 5 of the review. Break-back: dissStale 30 again: the count expires between hums 55-60 s apart.
  it("hums about 60 s apart, as on Aegoth in the drill (29 and 32 recoveries between them), still count to 4", function()
    world()
    for _ = 1, 4 do
      row("042_Dissonant_Hum.lua", HUM)
      now = now + 60
    end
    now = now - 60
    expect(magi.offense.dissStage(NAME)).toBe(4)
  end)

  -- HIGH 1 of the review. Break-back: noteGoldenseal reading V3 as it is AFTER herbs/002 (the eat already took the
  -- epilepsy out, so the count was wiped though the dissonance stays).
  it("one plumbum row through the real herbs/002 and then 042: the eat cured his only other goldenseal affliction", function()
    world({ affs = { "epilepsy" } })
    expect(getAffProbabilityV3("epilepsy")).toBe(1)
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    expect(rowAt(HERB002, PLUMBUM)).toBeTrue()
    expect(getAffProbabilityV3("epilepsy") < 0.5).toBeTrue()     -- 002 took it out first
    expect(row("042_Dissonant_Hum.lua", PLUMBUM)).toBeTrue()
    expect(magi.offense.dissStage(NAME)).toBe(4)
  end)

  -- Break-back: GOLDENSEAL_OTHERS without V3's unweavingmind, shadowmadness and mycalium (007 :142).
  it("mycalium, shadowmadness or unweavingmind on him: a plumbum eat keeps the count", function()
    for _, a in ipairs({ "mycalium", "shadowmadness", "unweavingmind" }) do
      world({ affs = { a } })
      for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
      row("042_Dissonant_Hum.lua", PLUMBUM)
      expect(magi.offense.dissStage(NAME)).toBe(4)
    end
  end)

  -- The fix review, MEDIUM. Break-back: each goldenseal affliction judged on its own share: after two eats V3 holds
  -- three branches of one affliction each (0.33), and the third eat wiped the count though dissonance remains.
  it("stupidity, epilepsy and dizziness: three plumbum eats through herbs/002 and 042 keep the count at 4", function()
    world({ affs = { "stupidity", "epilepsy", "dizziness" } })
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    for _ = 1, 3 do
      expect(rowAt(HERB002, PLUMBUM)).toBeTrue()
      expect(row("042_Dissonant_Hum.lua", PLUMBUM)).toBeTrue()
      now = now + 2
    end
    expect(magi.offense.dissStage(NAME)).toBe(4)
  end)

  -- The same on the V3 fallback (no record of the eat: 042 alone). Break-back: the fallback judging each affliction on
  -- its own reading.
  it("the fallback: after two eats V3 holds three one-affliction branches; a plumbum eat with no record keeps 4", function()
    world({ affs = { "stupidity", "epilepsy", "dizziness" } })
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    for _ = 1, 2 do rowAt(HERB002, PLUMBUM); now = now + 2 end
    expect(getAffProbabilityV3("epilepsy") < 0.5).toBeTrue()
    ataxiaTemp.lastRandomCure = nil
    expect(row("042_Dissonant_Hum.lua", PLUMBUM)).toBeTrue()
    expect(magi.offense.dissStage(NAME)).toBe(4)
  end)

  -- The fix review, LOW. Break-back: 401 without forgetDissonance: the count outlives the death.
  -- The choice: the death line (401) clears it, not reset(), which a target change runs too.
  it("our target's death line (401) ends his count; a target change (reset) does not", function()
    world()
    for _ = 1, 4 do row("042_Dissonant_Hum.lua", HUM) end
    magi.offense.reset()
    expect(magi.offense.dissStage(NAME)).toBe(4)
    -- kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt:5977
    expect(died("You have slain Aegoth.")).toBeTrue()
    expect(magi.offense.dissStage(NAME)).toBe(0)
  end)

  it("another person's hum is not our target's stage", function()
    world()
    row("042_Dissonant_Hum.lua", "A dissonant hum rises from the body of Sprucebruce.")
    expect(magi.offense.dissStage(NAME)).toBe(0)
    expect(magi.offense.dissStage("Sprucebruce")).toBe(1)
  end)
end)

describe("OVERLOAD gives the five afflictions of its record (3289)", function()
  -- Break-back: the asthma / stupidity cases of overloadPick.
  it("the focus lock on: asthma; all four on against an Alchemist: stupidity; against a Monk: nothing", function()
    ataxia.settings.magiOverload = true
    world({ affs = { "paralysis", "slickness", "anorexia" } })
    vibes_inRoom = { lullaby = true }
    expect((magi.offense.overloadPick())).toBe("lullaby")
    expect(select(2, magi.offense.overloadPick())).toBe("asthma")
    world({ affs = { "paralysis", "slickness", "anorexia", "asthma" } })
    vibes_inRoom = { lullaby = true }
    expect(magi.offense.overloadPick()).toBeNil()
    ataxia_targetClass = function() return "Alchemist" end
    expect(select(2, magi.offense.overloadPick())).toBe("stupidity")
    ataxia_targetClass = function() return "monk" end
    ataxia.settings.magiOverload = nil
    vibes_inRoom = {}
  end)
end)

describe("magi adaptive: the keys", function()
  -- Break-back: the xx alias setting "fire" again.
  it("xx runs mode adaptive; mm adaptive off gives xx the fire path; on again", function()
    world({ mode = "fire" })
    matches = { "xx" }
    body(XX)()
    expect(magi.offense.state.mode).toBe("adaptive")
    mm("adaptive off")
    body(XX)()
    expect(magi.offense.state.mode).toBe("fire")
    mm("adaptive on")
    body(XX)()
    expect(magi.offense.state.mode).toBe("adaptive")
    expect(table.concat(echoes, "\n"):find("[\128-\255]")).toBeNil()
  end)
end)

describe("magi adaptive: the stress review (no game line at all)", function()
  -- One press every 1.5 s for 120 s with no game line. Before the first hold no command goes out more than
  -- adaptiveTries (3) times; after it, rounds go out (no stall) but never two within adaptiveHoldFor (6) s (no loop).
  -- Break-back: drop the bound (adaptTries): the same round at every press; drop the hold limit: nothing after it.
  local function stress(o, beforePress)
    world(o)
    local counts, sends, firstHoldAt = {}, {}, nil
    local stop = now + 120
    while now < stop do
      if beforePress then beforePress() end
      local c = press()
      if c then
        sends[#sends + 1] = now
        if not firstHoldAt then counts[c] = (counts[c] or 0) + 1 end
      elseif not firstHoldAt then
        firstHoldAt = now
      end
      now = now + 1.5
    end
    for cmd, n in pairs(counts) do
      if n > 3 then error("stress: '" .. cmd .. "' sent " .. n .. " times before the hold, with no game line") end
    end
    expect(firstHoldAt ~= nil).toBeTrue()
    local after = {}
    for _, t in ipairs(sends) do if t > firstHoldAt then after[#after + 1] = t end end
    expect(#after >= 10).toBeTrue()                         -- 120 s after a hold of 6 s: rounds still go out
    for k = 2, #after do
      if after[k] - after[k - 1] < 6 then error("stress: two rounds " .. (after[k] - after[k - 1]) .. " s apart in the hold") end
    end
    -- A line that changes what we see (a resonance level) sends a round at once.
    now = now + 0.5
    magi.resonance.earth = (magi.resonance.earth + 1) % 4
    expect(press() ~= nil).toBeTrue()
    return sends
  end

  it("presses every 1.5 s for 120 s: bounded before the hold, one round each 6 s after it", function()
    for _, o in ipairs({ {}, { scalded = true, conflagrated = true, burns = 2, reso = { fire = 2, water = 2 }, affs = { "burning" } },
                         { scalded = true, reso = { fire = 3, water = 3, air = 3, earth = 3 }, affs = { "frozen" } } }) do
      stress(o)
    end
  end)

  -- MEDIUM 3 of the review. Break-back: the signature with lastAssessAt again: each ASSESS answer resets the counts,
  -- so with Health Inspector the same round goes out at every press.
  it("with every ASSESS answered at the same health (Health Inspector), the bound still applies", function()
    stress({ hp = 80 }, function()
      ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = 80, NAME, now
    end)
  end)

  -- HIGH 2 of the review. Break-back: the hold limit gone (the reviewer's run: 0 rounds in 300 s after the hold).
  it("held: 30 s of presses with nothing changed send a round, and the hold is said once", function()
    world()
    local said = {}
    local keepEcho = leviEcho
    leviEcho = function(tag, text) said[#said + 1] = tag .. ": " .. text end
    local c = press()
    while c do now = now + 1.5; c = press() end
    expect(#said).toBe(1)
    expect(said[1]).toContain("magi: xx holds")
    local got
    for _ = 1, 20 do
      now = now + 1.5
      got = got or press()
    end
    expect(got ~= nil).toBeTrue()
    expect(#said).toBe(1)          -- its one round re-arms the same hold: still said once
    leviEcho = keepEcho
  end)

  it("after the hold, a line that changes what we see (a resonance level) lets the round go again at once", function()
    world()
    for _ = 1, 40 do press(); now = now + 0.5 end
    expect(press()).toBeNil()
    magi.resonance.fire = 1
    expect(press()).toBe("cast magma")
  end)
end)

describe("magi rounds: one queue entry (the round shim, ataxia_roundDeliver)", function()
  it("the wields, the spell and ASSESS become one server alias; raw keeps the old line", function()
    world()
    ataxia_rawSend = function(c) raw[#raw + 1] = c end
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    -- Break-back: magi out of ROUND_DEFAULT_ALIAS (ataxia/003): roundMode is "raw" and the old line goes out.
    expect(ataxia_roundMode()).toBe("alias")
    ataxiaTemp.wieldedItems = {}
    sent = {}
    magi.offense.state.sentAt = nil
    magi.offense.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand wield left staff569815;wield right shield45368;cast magma at Aegoth;assess Aegoth")
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull freestand lvfreestand")
    expect(raw[#raw]).toBe("setalias lvfreestand wield left staff569815/wield right shield45368/cast magma at Aegoth/assess Aegoth")
    -- In hand (GMCP): no wields.
    ataxiaTemp.wieldedItems = { ["569815"] = "a primordial staff", ["45368"] = "a Shield of Absorption" }
    sent = {}
    magi.offense.state.sentAt = nil
    magi.offense.dispatch()
    expect(sent[1]).toBe("queue addclearfull freestand cast magma at Aegoth;assess Aegoth")
    -- LOW of the review. Break-back: no length test in buildRound: the alias-shaped line goes raw and only
    -- "arachnideye trample ..." is queued. A body of 195 characters (over 138) takes the raw layout.
    local LONG = "Aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
    target = LONG
    ataxiaTemp.wieldedItems = {}
    magi.offense.config.useArachnideye = true
    expect(magi.offense.buildRound("cast magma at " .. LONG)).toBe("arachnideye trample " .. LONG
      .. ";wield left staff569815;wield right shield45368;queue addclearfull freestand cast magma at " .. LONG .. ";assess " .. LONG)
    ataxia.afflictions.prone = true
    expect(magi.offense.buildRound("cast magma at " .. LONG)).toBe("arachnideye trample " .. LONG
      .. ";wield left staff569815;wield right shield45368;queue addclearfull free stand;queue add freestand cast magma at "
      .. LONG .. ";assess " .. LONG)
    ataxia.afflictions.prone = nil
    magi.offense.config.useArachnideye = false
    target = NAME
    ataxiaTemp.wieldedItems = { ["569815"] = "a primordial staff", ["45368"] = "a Shield of Absorption" }
    -- LOW of the review: the refusal names the classes the alias serves. Break-back: the old text "Monk and Bard only".
    gmcp.Char.Status.class = "Serpent"
    echoes = {}
    ataxia_roundCommand("alias")
    expect(table.concat(echoes, "\n")).toContain("Monk, Bard, Magi")
    gmcp.Char.Status.class = "Magi"
    -- DESTABILISE needs balance and equilibrium (classleads post 178). Break-back: the wields back in an overload
    -- round: a wield that spends balance would leave the destabilise in the same alias without it.
    ataxiaTemp.wieldedItems = {}
    expect(magi.offense.buildRound("vibe destabilise lullaby Aegoth asthma")).toBe(
      "queue addclearfull freestand vibe destabilise lullaby Aegoth asthma;assess Aegoth")
    ataxiaTemp.wieldedItems = { ["569815"] = "a primordial staff", ["45368"] = "a Shield of Absorption" }
    -- aconfig rounds raw: the old layout, where the spell is the queue entry.
    ataxia.settings.roundDelivery = { magi = "raw" }
    sent = {}
    magi.offense.state.sentAt = nil
    magi.offense.dispatch()
    expect(sent[1]).toBe("wield left staff569815;wield right shield45368;queue addclearfull freestand cast magma at Aegoth;assess Aegoth")
    ataxia.settings.roundDelivery = nil
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
