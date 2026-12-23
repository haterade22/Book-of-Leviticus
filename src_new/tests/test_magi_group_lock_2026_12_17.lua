--- test_magi_group_lock_2026_12_17.lua -- wave B1 (docs/plans/all-classes-adaptive.md): the Magi `sr` on the group
-- truelock engine. The REAL engine (ataxia/012), the REAL Magi piece table (mage/008), the REAL 004, the V3 tracker and
-- the REAL `sr` alias (154) run here. Facts and the simulation: .claude/classes/magi.md "Group truelock (sr)". Each case
-- names its break-back (each was reverted on 2026-12-17 and the case failed). Every global this file changes is
-- restored at the end.

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local SR = "src_new/aliases/levi_ataxia/for_levi/levi_062424/154_Group_(All_Classes).lua"
local DIED = "src_new/triggers/levi_ataxia/for_levi/leviticus/401_Target_Has_Died.lua"
local OVL = "src_new/triggers/levi_ataxia/for_levi/leviticus/magi_offense_tracking/043_Our_Overload_Line.lua"
local NAME = "Aegoth"
local now, sent, echoes = 9000, {}, {}

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local ok, err = pcall(function()

magi, ataxiaGroupLock, magiGroupLock = nil, nil, nil
for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "tAffsV2", "tAffStacksV2", "getLockingAffliction" }) do _G[k] = nil end
ataxia = { afflictions = {}, settings = { separator = ";" }, vitals = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
ataxiaBasher = { enabled = false }
target, partyrelay, targetHealth, php, ataxiaWhy, vibes_inRoom = NAME, true, nil, nil, nil, {}
gmcp = { Char = { Status = { class = "Magi" }, Vitals = { bal = "1", eq = "1", charstats = {} } } }
getEpoch = function() return now end
-- The send wrapper's serial (misc_scripts/031): a line that leaves raises it. `drop` plays a round the repeat rule drops.
local drop = false
send = function(c)
  if drop then return end
  sent[#sent + 1] = c
  ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1
end
cecho = function(s) echoes[#echoes + 1] = s end
echo, ataxiaEcho, decho = cecho, cecho, cecho
raiseEvent, checkTargetLocks = function() end, function() end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
tempTimer = function() return 1 end
killTimer = function() end
ataxia_magiHands = function() return "staff569815", "shield45368" end
ataxia_targetClass = function() return "magi" end
ataxia_roundMode = nil
ataxia_echoOnChange = nil
isTargeted = function(n) return type(n) == "string" and type(target) == "string" and n:lower() == target:lower() end
tBals = { tree = true, focus = true, plant = true, timers = {} }
predictBal, selectString, fg, resetFormat = function() end, function() end, function() end, function() end
for _, f in ipairs({ "ataxia/017_Affliction_Management.lua", "ataxia/curing/002_Wide_Groups.lua",
  "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "ataxia/014_Balance_Timers.lua",
  "ataxia/ataxia/001_Miscellaneous_Aff_Tracking_Methods.lua",
  "ataxia/ataxia/012_Group_Lock_Engine.lua",
  "levi_scripts/mage/001_Resonance.lua", "levi_scripts/mage/004_Magi_Offense.lua",
  "levi_scripts/mage/008_Magi_Group_Lock.lua" }) do dofile(LEVI .. f) end
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
ataxia_partyCallAllowed = function() return true end
ataxia_isCalledAff = function() return false end
get_resonance = nil   -- the levels are written straight into magi.resonance here
local G, M = ataxiaGroupLock, magiGroupLock

local function affs(list)
  tAffs = {}
  resetStatesV3()
  for _, a in ipairs(list or {}) do
    if a == "frozen" then applyAffV3("shivering") end   -- freeze's ladder (as test_magi_adaptive)
    tAffs[a] = true
    applyAffV3(a)
  end
end
-- A fresh fight on Aegoth in `sr`'s mode.
local function world(o)
  o = o or {}
  now = now + 100
  target, sent, echoes = NAME, {}, {}
  magi.offense.reset()
  local st = magi.offense.state
  st.sentAt, st.mode, st.scalded, st.conflagrated = nil, "group", o.scalded or false, o.conflagrated or false
  st.burns, st.calcifiedTorso, st.shalestorm, st.groupLastSend = o.burns or 0, false, false, nil
  ataxiaTemp = { wieldedItems = { ["569815"] = "a primordial staff", ["45368"] = "a Shield of Absorption" },
    sendSerial = 0 }
  targetHealth, php = o.hp, nil
  if o.hp then ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = o.hp, NAME, now end
  gmcp.Char.Vitals.eq, gmcp.Char.Vitals.bal = "1", "1"
  magi.resonance = { air = 0, earth = 0, fire = 0, water = 0 }
  for k, v in pairs(o.reso or {}) do magi.resonance[k] = v end
  affs(o.affs)
end
-- One `sr` press through the real alias; the spell that went out (raw layout: wields, then the queued spell).
local function press()
  sent = {}
  magi.offense.state.sentAt = nil
  body(SR)()
  local c = sent[#sent]
  if not c then return nil end
  return (c:match("freestand (.-);assess") or c):gsub(" at " .. NAME, ""):gsub(" " .. NAME .. " ", " ")
end
local function streak(aff)
  local s = ataxiaTemp.groupLock and ataxiaTemp.groupLock.streaks[aff]
  return s and s.n or 0
end
-- A piece table read for one board (pure): r levels, held list.
local function specFor(r, held, extra)
  local h = {}
  for _, a in ipairs(held or {}) do h[a] = true end
  local s = { r = r, has = function(a) return h[a] or false end }
  for k, v in pairs(extra or {}) do s[k] = v end
  return M.spec(s), s
end
local function heldV(list)
  local t = {}
  for _, a in ipairs(list or {}) do t[a] = 1 end
  return t
end

describe("magi group lock: the piece table (mage/008, pure)", function()
  -- Break-back: GROW's earth level 2 -> 3: the mudslide at earth 1 no longer names paralysis.
  it("MUDSLIDE at earth 1 and water 2 gives slickness, paralysis and anorexia on one cast", function()
    local g = M.gives("mudslide", { r = { air = 0, earth = 1, fire = 0, water = 2 }, has = function() return false end })
    table.sort(g)
    expect(table.concat(g, ",")).toBe("anorexia,paralysis,slickness")
    -- earth 0 and water 0: slickness only (a limb and frostbite are no pieces)
    g = M.gives("mudslide", { r = { air = 0, earth = 0, fire = 0, water = 0 }, has = function() return false end })
    expect(table.concat(g, ",")).toBe("slickness")
  end)

  it("BOMBARD at air 0 and earth 1: asthma and paralysis; FULMINATE on fulminated + epilepsy: paralysis", function()
    local none = function() return false end
    local g = M.gives("bombard", { r = { air = 0, earth = 1, fire = 0, water = 0 }, has = none })
    expect(table.concat(g, ",")).toBe("asthma,paralysis")
    g = M.gives("fulminate", { r = { air = 1, earth = 0, fire = 0, water = 0 },
      has = function(a) return a == "fulminated" or a == "epilepsy" end })
    expect(table.concat(g, ",")).toBe("paralysis")
  end)

  -- Break-back: drop the dizzy rule of 3148 in M.gives.
  it("EMANATION air at air 3: paralysis, and asthma too on a dizzy target", function()
    local spec = specFor({ air = 3, earth = 2, fire = 0, water = 0 }, { "dizziness" })
    expect(spec.pieces.paralysis.cmd).toBe("emanation air")
    local c = spec.pieces.paralysis.covers
    table.sort(c)
    expect(table.concat(c, ",")).toBe("asthma,paralysis")
  end)

  it("a fresh target: asthma by FREEZE now (the cheapest air cast), slickness by MUDSLIDE, the rest first steps", function()
    local spec = specFor({ air = 0, earth = 0, fire = 0, water = 0 }, {})
    expect(spec.pieces.asthma.cmd).toBe("freeze")
    expect(spec.pieces.asthma.setup).toBeFalse()
    expect(spec.pieces.slickness.cmd).toBe("mudslide")
    expect(spec.pieces.paralysis.setup).toBeTrue()
    expect(spec.pieces.anorexia.setup).toBeTrue()
    expect(spec.pieces.impatience).toBeNil()          -- no Magi record gives it
  end)

  -- Break-back: castable() without the arms check: a mudslide goes out and the game refuses it ("Requires arms: 1").
  it("both our arms out: no mudslide, bombard or fulminate; freeze and the emanations still", function()
    local spec = specFor({ air = 0, earth = 1, fire = 0, water = 2 }, {}, { armsOut = true })
    expect(spec.pieces.slickness).toBeNil()
    expect(spec.pieces.asthma.cmd).toBe("freeze")
    expect(spec.pieces.anorexia.cmd).toBe("freeze")
  end)

  -- Break-back: the overload branch of M.route.
  it("OVERLOAD with a spare vibration: a piece that needs a chain is given at once (2.50 s)", function()
    local spec = specFor({ air = 0, earth = 0, fire = 0, water = 0 }, {}, { overload = function() return "lullaby" end })
    expect(spec.pieces.anorexia.cmd).toBe("overload anorexia")
    expect(M.command(spec.pieces.anorexia, NAME)).toBe("vibe destabilise lullaby Aegoth anorexia")
    expect(spec.pieces.slickness.cmd).toBe("mudslide")    -- a cast that gives it now is cheaper than the vibration
  end)

  -- Break-back: the stalled check at the end of M.route.
  it("a first step that moved nothing (stalled) is not offered again at these levels, and says why", function()
    local spec = specFor({ air = 0, earth = 0, fire = 0, water = 0 }, {}, { stalled = function() return true end })
    expect(spec.pieces.anorexia).toBeNil()
    expect(spec.notes.anorexia).toContain("stalled")
    expect(spec.pieces.slickness.cmd).toBe("mudslide")    -- a cast that gives its piece now is never a first step
  end)
end)

describe("magi group lock: the engine with a command that gives several pieces (ataxia/012)", function()
  -- Break-back: the sort by `cost` (not cost / n): FREEZE (2.20) for asthma goes before the three-piece MUDSLIDE.
  it("the three-piece mudslide is ONE pick, first, with covers; the pieces it gives are not picked again", function()
    local spec = specFor({ air = 0, earth = 1, fire = 0, water = 2 }, {})
    local plan = G.choose(spec, { held = {} })
    expect(plan.picks[1].entry.cmd).toBe("mudslide")
    local c = plan.picks[1].covers
    table.sort(c)
    expect(table.concat(c, ",")).toBe("anorexia,paralysis,slickness")
    for i = 2, #plan.picks do
      if plan.picks[i].aff == "paralysis" or plan.picks[i].aff == "anorexia" or plan.picks[i].aff == "slickness" then
        error("a piece of the mudslide picked again: " .. plan.picks[i].aff)
      end
    end
    expect(plan.skipped.paralysis or plan.skipped.anorexia or "").toContain("given by the same cast")
  end)

  -- Break-back: drop the `given` check before the blocker: weariness was named a second time (a second dehydrate).
  it("a blocker the same cast gives is not picked twice", function()
    local spec = { pieces = { anorexia = { cmd = "dehydrate", cost = 2.3, covers = { "anorexia", "weariness" } },
                              weariness = { cmd = "dehydrate", cost = 2.3, covers = { "anorexia", "weariness" } } } }
    local plan = G.choose(spec, { held = heldV({ "impatience", "paralysis", "asthma", "slickness" }), blocker = "weariness" })
    expect(#plan.picks).toBe(1)
    expect(plan.skipped.weariness).toContain("given by the same cast")
  end)

  it("entries with no covers keep the order of Serpent and Shaman (one piece each)", function()
    local spec = { pieces = { paralysis = { cmd = "P", cost = 2.2 }, asthma = { cmd = "A", cost = 2.2 },
      impatience = { cmd = "I", cost = 2.2 } } }
    local plan = G.choose(spec, { held = {} })
    expect(plan.picks[1].aff .. "," .. plan.picks[2].aff .. "," .. plan.picks[3].aff).toBe("impatience,paralysis,asthma")
    expect(#plan.picks[1].covers).toBe(1)
  end)
end)

describe("magi group lock: sr, the real alias and 004", function()
  -- Break-back: pickSpell's group branch back to the old damage tree (magma at a fresh target).
  it("a fresh target: the engine's piece (asthma by freeze), not the old damage round", function()
    world()
    expect(press()).toBe("cast freeze")
  end)

  it("earth 1, water 2: the mudslide; the sent round charges all three pieces it gives, once each", function()
    world({ reso = { earth = 1, water = 2 }, affs = { "asthma" } })
    expect(press()).toBe("cast mudslide")
    expect(streak("paralysis")).toBe(1)
    expect(streak("anorexia")).toBe(1)
    expect(streak("slickness")).toBe(1)
    expect(streak("asthma")).toBe(0)
  end)

  -- THE HELD-KEY TEST. Break-back: noteGroupSend without the serial check (a dropped round charges), or a charge in
  -- selectSpell (the press).
  it("held key: five presses with equilibrium down and five rounds the repeat rule drops charge nothing", function()
    world({ reso = { earth = 1, water = 2 } })
    gmcp.Char.Vitals.eq = "0"                   -- no recovery clock: dispatch holds every press
    for _ = 1, 5 do now = now + 0.5; press() end
    expect(#sent).toBe(0)
    expect(streak("slickness")).toBe(0)
    gmcp.Char.Vitals.eq = "1"
    drop = true
    for _ = 1, 5 do now = now + 2; press() end
    drop = false
    expect(streak("slickness")).toBe(0)
    expect(streak("paralysis")).toBe(0)
    now = now + 2
    expect(press()).toBe("cast mudslide")
    expect(streak("slickness")).toBe(1)
  end)

  -- The tier 1 review, state F2. Break-back: noteGroupSend commits an ahead round at once (no groupPending).
  it("an ahead mudslide replaced by freeze charges nothing for mudslide; the freeze that ran charges asthma", function()
    world({ reso = { earth = 1, water = 2 } })
    gmcp.Char.Vitals.eq = "0"
    ataxia_recoveryLeft = function() return 0.5 end
    expect(press()).toBe("cast mudslide")
    expect(streak("slickness")).toBe(0)           -- ahead: it waits in the queue, nothing charged yet
    affs({ "slickness", "paralysis", "anorexia" }) -- another's lines gave all three: the next press picks freeze
    now = now + 0.45
    expect(press()).toBe("cast freeze")            -- replaces the mudslide in the queue
    gmcp.Char.Vitals.eq = "1"
    ataxia_recoveryLeft = nil
    now = now + 2
    expect(press()).toBe("cast freeze")            -- equilibrium back: the queued freeze ran, and a new one goes
    expect(streak("slickness")).toBe(0)
    expect(streak("paralysis")).toBe(0)
    expect(streak("asthma")).toBe(2)               -- the queued freeze that ran, and this round's
  end)

  -- Break-back: noteCast without its groupCastLine call.
  it("our mudslide line commits a waiting ahead mudslide at once", function()
    world({ reso = { earth = 1, water = 2 } })
    gmcp.Char.Vitals.eq = "0"
    ataxia_recoveryLeft = function() return 0.5 end
    press()
    expect(streak("slickness")).toBe(0)
    magi.offense.noteCast("mudslide", NAME)         -- 021's mudslide line for our target
    expect(streak("slickness")).toBe(1)
    expect(streak("paralysis")).toBe(1)
    gmcp.Char.Vitals.eq = "1"
    ataxia_recoveryLeft = nil
  end)

  -- The tier 1 review, state F3. Break-back: a dedup of the same spell within a second (the old GROUP_SAME_ROUND).
  it("two real casts in a row (equilibrium up each time) count twice", function()
    world({ reso = { earth = 1, water = 2 } })
    press()
    now = now + 0.5
    press()
    expect(streak("slickness")).toBe(2)
  end)

  -- Break-back: the setup count in noteGroupSend (or the stalled hook in groupSpec): the first step goes out for ever.
  it("a first step sent three times with no resonance line rests, said once; a resonance change frees it", function()
    world({ reso = { air = 1, earth = 3, water = 3 }, affs = { "asthma", "slickness" } })
    local first = press()
    expect(first ~= nil).toBeTrue()
    local steps = { first }
    for _ = 1, 4 do now = now + 2.5; steps[#steps + 1] = press() end
    -- the first step went three times, then the next best (no resonance line came)
    expect(steps[1]).toBe(steps[2])
    expect(steps[2]).toBe(steps[3])
    expect(steps[4] ~= steps[1]).toBeTrue()
    expect(table.concat(echoes, "\n")).toContain("the resonance did not move")
    magi.resonance.air = 2                       -- a resonance line: the count starts again
    now = now + 2.5
    expect(press()).toBe(steps[1])
  end)

  -- The tier 1 review, state F7: the vibration goes on OUR overload line (trigger 043), not on the send, nor on a press
  -- that held. Break-back: noteOverloadLine without its vibes_inRoom removal, or a removal on the send.
  it("an overload's vibration goes on our overload line (043), not on the send or a held press", function()
    world({ reso = { air = 1, earth = 3, water = 3 }, affs = { "asthma", "slickness", "paralysis" } })
    ataxia.settings.magiOverload = true
    vibes_inRoom = { lullaby = true }
    gmcp.Char.Vitals.eq = "0"
    press()
    expect(vibes_inRoom.lullaby).toBeTrue()
    gmcp.Char.Vitals.eq = "1"
    now = now + 2
    expect(press()).toBe("vibe destabilise lullaby anorexia")
    expect(vibes_inRoom.lullaby).toBeTrue()
    -- The captured opening row (kb/raw/logs/2026-12-16_tabethys_magi-vs-magi_win_Xd6XzKWI.txt:451), with our vibration.
    line = "Turning your attention to a lullaby vibration, you observe the crystal resonance for a moment"
    matches = { line, "lullaby" }
    body(OVL)()
    expect(vibes_inRoom.lullaby).toBeNil()
    -- The refusal (:834) names none: the vibration our last overload named goes.
    vibes_inRoom = { lullaby = true }
    line = "There is no such vibe at this location for you to destabilise."
    matches = { line }
    body(OVL)()
    expect(vibes_inRoom.lullaby).toBeNil()
    ataxia.settings.magiOverload = nil
  end)

  it("every piece a Magi gives is held (impatience is an ally's): the frozen chain, then the old damage round", function()
    -- frozenFinisher: asthma, slickness and anorexia hold, so no caloric reaches them: glaciate (not hypothermia first)
    world({ hp = 70, reso = { air = 2, water = 2 }, affs = { "asthma", "slickness", "anorexia", "paralysis", "frozen" } })
    expect(press()).toBe("cast glaciate")
    world({ reso = { air = 2, water = 2 }, affs = { "asthma", "slickness", "anorexia", "paralysis" } })
    expect(press()).toBe("cast magma")           -- selectGroupSpell: not scalded
  end)

  -- The tier 1 review, commands F1/F2. Break-back: the ARMS_ONE checks in selectGroupLock's frozen chain and groupDamage.
  it("both our arms out: a frozen target gets no hypothermia, and the damage round a spell that needs no arm", function()
    local keep, keepLock = ataxia_selfArmsOut, magi.offense.lockReadyProb
    ataxia_selfArmsOut = function() return true end
    -- Everything the case changes is put back before any expect can throw (a failure must not leak arms-out).
    local ran, got = pcall(function()
      world({ hp = 70, reso = { air = 2, water = 2 }, affs = { "asthma", "slickness", "anorexia", "paralysis", "frozen" } })
      -- The frozen chain's hypothermia case: health 70 (over glaciateBelow, 60) and the joint lock of three not read.
      magi.offense.lockReadyProb = function() return 0 end
      local fin = magi.offense.frozenFinisher(false, "group")
      local first = press()
      magi.offense.lockReadyProb = keepLock
      world({ reso = { air = 2, water = 2 }, affs = { "asthma", "slickness", "anorexia", "paralysis" } })
      local second = press()
      return { fin = fin, first = first, second = second, echo = table.concat(echoes, "\n") }
    end)
    ataxia_selfArmsOut, magi.offense.lockReadyProb = keep, keepLock
    assert(ran, got)
    expect(got.fin).toBe("cast hypothermia at " .. NAME)
    expect(got.first).toBe("cast firelash")       -- no hypothermia (record 2044: an arm), and no magma
    expect(got.second).toBe("cast firelash")      -- the old tree's magma needs an arm (record 3145)
    expect(got.echo).toContain("both our arms are out: magma needs one")
  end)

  -- The review's data F1. Break-back: GROUP_PLAN_CACHE 0 (every prompt rebuilds the roster).
  it("the stage word reads one engine plan for 0.5 s; the sending press always builds its own", function()
    world({ reso = { earth = 1, water = 2 } })
    local views, keep = 0, G.view
    G.view = function(...) views = views + 1; return keep(...) end
    magi.offense.stageWord()
    magi.offense.stageWord()
    magi.offense.stageWord()
    expect(views).toBe(1)
    press()
    expect(views).toBe(2)
    now = now + 0.6
    magi.offense.stageWord()
    expect(views).toBe(3)
    G.view = keep
  end)

  it("a shield on the target: the strip first (P2), before any piece", function()
    world({ reso = { earth = 1, water = 2 }, affs = { "shield" } })
    local p = press()
    expect(p == "cast mudslide").toBeFalse()
    expect((p or ""):match("meteorite") ~= nil or (p or ""):match("erode") ~= nil).toBeTrue()
  end)

  -- Break-back: G.choose without the blocker: a FITNESS target gets no weariness.
  it("a FITNESS target (weariness its blocker): dehydrate after the pieces this class gives", function()
    getLockingAffliction = function() return "weariness" end
    world({ reso = { air = 1, earth = 2, water = 3 }, affs = { "asthma", "slickness", "anorexia", "paralysis" } })
    expect(press()).toBe("cast dehydrate")
    getLockingAffliction = nil
  end)
end)

describe("magi group lock: UNREACHABLE_DAMAGE (the PM's decision, 2026-12-17)", function()
  -- One ally in the room, a friend, of the class the player database names.
  local function ally(cls, name)
    ataxia.playersHere = { NAME, name or "Valkyri" }
    ataxia_isFriend = function(n) return n == (name or "Valkyri") end
    ataxiaNDB_getClass = function(n) return n == (name or "Valkyri") and cls or "Unknown" end
  end
  local function noAlly()
    ataxia.playersHere, ataxia_isFriend, ataxiaNDB_getClass = nil, nil, nil
  end
  local function said(text)
    local n = 0
    for _, e in ipairs(echoes) do if tostring(e):find(text, 1, true) then n = n + 1 end end
    return n
  end

  it("a fresh load: the rule is ON", function()
    expect(G.UNREACHABLE_DAMAGE).toBeTrue()
  end)

  -- Break-back: G.UNREACHABLE_DAMAGE false (or the unreachable branch of G.choose): the freeze for asthma goes out.
  it("an unreachable truelock (an Infernal ally: nobody gives impatience; a Psion gives it by OVERHAND since wave B3) gives the damage round, said once with the piece", function()
    world()
    ally("Infernal")
    expect(press()).toBe("cast magma")              -- selectGroupSpell: not scalded
    now = now + 2.5
    expect(press()).toBe("cast magma")
    -- the engine's own line (say: once a target); the plan line under "<gold>Group lock: <white>" is the sr echo
    expect(said("Group lock: the truelock is unreachable: no giver known for impatience")).toBe(1)
    local plan = G.choose(magi.offense.groupSpec(), G.view(magi.offense.groupSpec()))
    expect(plan.prefer).toBe("damage")
    expect(table.concat(plan.unreachable, ",")).toBe("impatience")
    noAlly()
  end)

  -- Break-back: G.giverOf without the CLASS_GIVES loop (a Shaman ally does not count), or without the `giving` loop.
  it("a giver of impatience arrives (a Shaman), or the Infernal is seen landing it: pieces again", function()
    world()
    ally("Infernal")
    expect(press()).toBe("cast magma")
    ally("Shaman", "Harkon")
    now = now + 2.5
    expect(press()).toBe("cast freeze")
    world()
    ally("Infernal")
    G.observe("Valkyri", "impatience", NAME)        -- "Aegoth hit with impatience." from Valkyri (trigger 426)
    expect(press()).toBe("cast freeze")
    noAlly()
  end)

  -- The tier 1 review, state F4. Break-back: giverOf without `ally.gave` (the call is past SEEN_FOR, 6 s).
  it("an ally's impatience call 10 s ago still makes him a giver: pieces, no flap to damage", function()
    world()
    ally("Infernal")
    G.observe("Valkyri", "impatience", NAME)
    now = now + 10
    expect(press()).toBe("cast freeze")
    noAlly()
  end)

  -- The tier 1 review, states F5 and F6. Break-back: sayUnreachable without plan.onDamage ("damage"), or 401 without
  -- G.forgetSaid (the line never comes again for a new fight).
  it("the line names what the class does, and is said again after the target dies (401)", function()
    world()
    ally("Infernal")
    press()
    expect(said("its finisher, then its damage round until a giver is known")).toBe(1)
    now = now + 2.5
    press()
    expect(said("Group lock: the truelock is unreachable")).toBe(1)
    -- Our target's death through the real 401 (its other branches stubbed and put back).
    local keep = {}
    for _, k in ipairs({ "resetStatesV3", "ataxia_resetTargetBals", "twohanded_resetFractures", "expandAlias", "shikudo",
      "ataxia_paused", "ataxiaToggle", "ataxia_isClass", "tAffs" }) do keep[k] = _G[k] end
    resetStatesV3, ataxia_resetTargetBals, twohanded_resetFractures = function() end, function() end, function() end
    expandAlias, shikudo, ataxiaToggle = function() end, nil, function() end
    ataxia_paused, ataxia_isClass = function() return false end, function() return false end
    line = "You have slain Aegoth."
    matches = { line, NAME }
    local ran, why = pcall(function() body(DIED)() end)
    for k, v in pairs(keep) do _G[k] = v end
    if not ran then error(why, 0) end
    -- The same session state (no world()): the next fight's line comes again.
    now = now + 2.5
    ally("Infernal")
    press()
    expect(said("Group lock: the truelock is unreachable")).toBe(2)
    noAlly()
  end)

  -- Break-back: the rule without its `view.group.count > 0` guard: alone, the truelock (no impatience) is unreachable too.
  it("no ally known: the solo order, unchanged (the piece, no unreachable line)", function()
    world()
    noAlly()
    expect(press()).toBe("cast freeze")
    expect(said("unreachable")).toBe(0)
    local plan = G.choose(magi.offense.groupSpec(), { held = {}, group = { count = 0, allies = {} } })
    expect(plan.unreachable).toBeNil()
    expect(plan.prefer).toBe("lock")
  end)
end)

-- 2026-12-17: the repeat rule (ataxia/003 ataxia_roundRepeat) compared only the queue line. On the alias path an ahead
-- mudslide and the freeze that replaced it both go as `queue addclear freestand lvfreestand`; the change rides in
-- `setalias`. So the freeze press was skipped as a repeat, the serial did not rise, groupPending kept the mudslide, and
-- the next round charged the mudslide the game never cast. The REAL 003 and 031 run here (last in this file: they
-- replace send and the round shim). Break-back: compare the line alone (drop `r.body == body` in ataxia_roundRepeat):
-- the freeze press is skipped (its queue line never goes), so groupPending keeps the mudslide.
describe("magi group lock: a changed alias body under the same queue line (the REAL 003 and 031)", function()
  it("presses 0.43 s apart off equilibrium: a repeat is skipped, the freeze replaces the pending mudslide", function()
    world({ reso = { earth = 1, water = 2 } })
    local game = {}
    ataxia_sendWrapped, ataxia_rawSend = nil, nil
    send = function(c) sent[#sent + 1] = c; game[#game + 1] = c end
    dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
    ataxia_proneShieldFilter = function(out) return out end
    ataxiaTemp.traitGateSaid = true
    dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
    ataxia_assessFree = function() return true end   -- the Health Inspector trait: the round keeps its ASSESS
    local function queueLines()
      local n = 0
      for _, l in ipairs(game) do if l:find("^queue addclear") then n = n + 1 end end
      return n
    end
    local function bodyNow()
      local rs = ataxiaTemp.roundSend
      local a = rs and rs.aliases and rs.aliases.lvfreestand
      return a and a.text or ""
    end
    gmcp.Char.Vitals.eq = "0"
    ataxia.vitals = { bal = true, eq = false }
    -- Equilibrium back 1.4 s after the first press; queueAhead (0.8 by default) widened so three presses 0.43 s apart
    -- all fall inside the ahead window, before the ahead round runs (noteGroupSend: runsAt + GROUP_RAN_AFTER).
    local due = now + 1.4
    ataxia_recoveryLeft = function() return due - now end
    local savedAhead = magi.offense.config.queueAhead
    magi.offense.config.queueAhead = 1.5
    press()
    expect(game[#game]).toBe("queue addclear freestand lvfreestand")
    expect(bodyNow():find("cast mudslide", 1, true) ~= nil).toBeTrue()
    expect(queueLines()).toBe(1)
    now = now + 0.43
    press()                                         -- the same board: the same body, not sent again
    expect(queueLines()).toBe(1)
    expect(ataxiaTemp.roundRepeat.skipped).toBe(1)
    affs({ "slickness", "paralysis", "anorexia" })  -- another's lines gave all three: the next press picks freeze
    now = now + 0.43
    press()
    expect(bodyNow():find("cast freeze", 1, true) ~= nil).toBeTrue()
    expect(game[#game]).toBe("queue addclear freestand lvfreestand")
    expect(queueLines()).toBe(2)                    -- the changed body went: the serial rose
    expect(magi.offense.state.groupPending.spell:find("freeze", 1, true) ~= nil).toBeTrue()
    gmcp.Char.Vitals.eq = "1"
    ataxia.vitals = { bal = true, eq = true }
    ataxia_recoveryLeft = nil
    now = now + 2
    press()                                         -- equilibrium back: the queued freeze ran, a new round goes
    expect(streak("slickness")).toBe(0)
    expect(streak("paralysis")).toBe(0)
    expect(streak("asthma")).toBe(2)
    magi.offense.config.queueAhead = savedAhead
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
