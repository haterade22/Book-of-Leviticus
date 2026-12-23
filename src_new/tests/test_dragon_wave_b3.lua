--- test_dragon_wave_b3.lua -- wave B3 (docs/plans/all-classes-adaptive.md): the Dragon PvP round, solo (`zz`) and group
-- (`sr`). The REAL route module (dragon/001), the REAL round (dragon/002), the REAL engine (ataxia/012), the REAL round
-- shim (ataxia/003), the REAL run-line trigger (clean-up/001) and the REAL Dragon triggers (555, 438, 556, 817, dragon/009)
-- on their patterns. Facts: .claude/classes/dragon.md, "Kill routes (all)" and "The PvP round". Each case names its
-- break-back (each was reverted on 2026-12-17 and the case failed). Every global this file changes is restored at the
-- end; the file passes alone.
require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local RAN = T .. "clean-up/001_Queue_Scanning.lua"
local now, sent, echoes, affed = 1000, {}, {}, {}
local function has(s, part) return s ~= nil and s:find(part, 1, true) ~= nil end
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end

local ok, err = pcall(function()

local function load()
  ataxiaGroupLock, dragonRoutes, dragonOffense = nil, nil, nil
  registerAnonymousEventHandler = nil
  for _, f in ipairs({ "ataxia/023_Darkshade_Clock.lua", "ataxia/ataxia/012_Group_Lock_Engine.lua",
    "levi_scripts/dragon/001_Dragon_Kill_Routes.lua",
    "levi_scripts/dragon/002_Dragon_Offense.lua" }) do dofile(LEVI .. f) end
end

-- A fresh fight on Bob. held: the target's afflictions (tAffs; V3 is off here). blocker: getLockingAffliction("name").
local function reset(held, opts)
  opts = opts or {}
  sent, echoes, affed = {}, {}, {}
  now = 1000
  target = "Bob"
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = { dragonbreath = true }, playersHere = { "Bob" } }
  ataxiaTemp, tAffs = { sendSerial = 0 }, {}
  for _, a in ipairs(held or {}) do tAffs[a] = true end
  gmcp = { Char = { Status = { class = opts.class or "Blue Dragon" } },
           Room = { Info = { details = opts.outdoors and {} or { "indoors" } } } }
  affConfigV3, haveAffV3, haveAff, getAffProbabilityV3 = nil, nil, nil, nil
  getLockingAffliction = function(kind) if kind == "name" then return opts.blocker end end
  checkTargetLocks = function() end
  getEpoch = function() return now end
  send = function(s) sent[#sent + 1] = s; ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1 end
  ataxiaEcho = function(s) echoes[#echoes + 1] = s end
  leviEcho = function(_, s) echoes[#echoes + 1] = s end
  cecho = ataxiaEcho
  isTargeted = function(n) return type(n) == "string" and n:lower() == "bob" end
  tarAffed = function(a) affed[#affed + 1] = a; tAffs[a] = true end
  confirmAffV2 = function() end
  getDragonBreath = function() return "ice" end
  ataxia_rawSend = function(s) sent[#sent + 1] = s end
  ataxia_roundMode, ataxia_echoOnChange, ataxia_sendWrapped, retardDropDetectionTimer = nil, nil, nil, nil
  ataxiaBasher = nil
  ataxiaNDB_getClass = function(n) return (opts.allies or {})[n] end
  ataxiaNDB_getCitizenship = function() return "Unknown" end
  ataxia_isFriend = function(n) return (opts.allies or {})[n] ~= nil end
  for n in pairs(opts.allies or {}) do ataxia.playersHere[#ataxia.playersHere + 1] = n end
  affTimers = {}
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  load()
end

-- The REAL round shim (ataxia/003) behind a send that acts as the wrapper of misc_scripts/031 does.
local function realShim(mode)
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() return "" end
  if mode then ataxia.settings.roundDelivery = { ["blue dragon"] = mode } end
  ataxia_sendWrapped = true
  -- The wrapper's order (misc_scripts/031): the round shim, then the repeat rule (ataxia_roundRepeat), which drops the
  -- same queue line while we are off balance (the review's H1).
  send = function(cmd)
    local out = ataxia_roundDeliver(cmd)
    if out == "" then return true end
    if ataxia_roundRepeat and ataxia_roundRepeat(out) then return true end
    sent[#sent + 1] = out
    ataxiaTemp.sendSerial = ataxiaTemp.sendSerial + 1
  end
end

-- The game's run line through the REAL trigger (clean-up/001); its form is captured at
-- kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:1825 ("[System]: Running queued freestand command: DSL JAKIRO ...").
local function runLine(cmd)
  line = "[System]: Running queued free command: " .. cmd
  matches = assert(TL.captures(TL.patterns(RAN), line), "the run-line pattern did not match")
  queue_Scan = function() end
  ataxia_attackQueueRan, ataxiaBasher_bashRan, ataxia_bardQueueRan, ataxiaWades, ataxiaBoonUse = nil, nil, nil, nil, nil
  bard, apostate, pariah, rwGroupLock, blademaster = nil, nil, nil, nil, nil
  dofile(RAN)
end

-- A REAL trigger on a line: its pattern must match, then its body runs with the captures.
local function fire(path, l)
  local caps = TL.captures(TL.patterns(path), l)
  assert(caps, "no pattern of " .. path .. " matches: " .. l)
  matches = caps
  line = l
  dofile(path)
end

local function aliasText()
  local rs = ataxiaTemp.roundSend
  for name, a in pairs(rs and rs.aliases or {}) do return a.text, name end
end

describe("Dragon routes (dragon/001): the solo order", function()
  -- Break-back: R.ORDER back to the engine's order (impatience, paralysis, ...): the first venom is curare, and the
  -- simulator's 0% in every cell (.claude/classes/dragon.md, "The simulation").
  it("an empty board: the curse gives impatience, the rend asthma; paralysis waits for last", function()
    reset()
    local r = dragonRoutes.round({ held = {}, curseReady = true })
    expect(r.main).toBe("rend")
    expect(r.curseAff).toBe("impatience")
    expect(r.venomAff).toBe("asthma")
    expect(dragonRoutes.VENOM[r.venomAff]).toBe("kalmia")
  end)
  -- Break-back: drop the gate of anorexia (R.GATES): slike goes before impatience is held.
  it("after asthma comes slickness; anorexia waits for impatience", function()
    reset()
    local r = dragonRoutes.round({ held = { impatience = true }, curseReady = false })
    expect(r.venomAff).toBe("asthma")
    r = dragonRoutes.round({ held = { impatience = true, asthma = true }, curseReady = false })
    expect(r.venomAff).toBe("slickness")
    r = dragonRoutes.round({ held = { asthma = true, slickness = true }, curseReady = false })
    expect(r.venomAff).toBe("paralysis")
  end)
  -- Break-back: R.level ignores the blocker: a monk without weariness is "truelock" and the round devours.
  it("the truelock and the blocker devour; without the blocker the curse gives it", function()
    reset()
    local five = { impatience = true, paralysis = true, asthma = true, slickness = true, anorexia = true }
    local r = dragonRoutes.round({ held = five, blocker = "weariness", curseReady = true })
    expect(r.main).toBe("rend")
    expect(r.curseAff == "weariness" or r.venomAff == "weariness").toBeTrue()
    five.weariness = true
    r = dragonRoutes.round({ held = five, blocker = "weariness", curseReady = true })
    expect(r.main).toBe("devour")
    expect(r.curseAff).toBe(nil) -- no curse on a devour round (the review's M3)
  end)
  -- Break-back: R.slots puts impatience in the venom slot (it has no venom): the curse loses it.
  it("impatience goes only to the curse; a venom piece takes the curse when the venom is taken", function()
    reset()
    local c, v = dragonRoutes.slots({ "impatience", "paralysis", "asthma" }, true)
    expect(c).toBe("impatience"); expect(v).toBe("paralysis")
    c, v = dragonRoutes.slots({ "impatience", "paralysis", "asthma" }, false)
    expect(c).toBe(nil); expect(v).toBe("paralysis")
    c, v = dragonRoutes.slots({ "paralysis", "asthma" }, true)
    expect(c).toBe("asthma"); expect(v).toBe("paralysis")
  end)
  it("outdoors an empty venom slot carries darkshade; indoors curare", function()
    reset()
    -- Impatience missing: the curse takes it, anorexia waits for it, so the venom slot is empty.
    local board = { paralysis = true, asthma = true, slickness = true }
    local r = dragonRoutes.round({ held = board, curseReady = true, outdoors = true })
    expect(r.curseAff).toBe("impatience")
    expect(r.venomAff).toBe("darkshade")
    r = dragonRoutes.round({ held = board, curseReady = true, outdoors = false })
    expect(r.venomAff).toBe("paralysis")
    local all = { impatience = true, paralysis = true, asthma = true, slickness = true, anorexia = true }
    r = dragonRoutes.round({ held = all, blocker = "voyria", curseReady = false, outdoors = true })
    expect(r.venomAff).toBe("voyria")
  end)
  -- Break-back: darkRoom without the lightwall (outdoors only): indoors with a wall the slot goes to curare.
  it("the darkshade clock (ataxia/023): a lightwall runs it indoors too; by day it is 60 s, with a wall 22 s", function()
    reset()
    local board = { paralysis = true, asthma = true, slickness = true }
    local r = dragonRoutes.round({ held = board, curseReady = true, outdoors = false, lightwall = true })
    expect(r.venomAff).toBe("darkshade")
    expect(dragonRoutes.DARKSHADE_KILL).toBe(nil)
    local _, _, dark = dragonRoutes.closest({ held = { darkshade = true }, outdoors = true, darkFor = 10 })
    expect(dark).toBe(50)
    _, _, dark = dragonRoutes.closest({ held = { darkshade = true }, outdoors = true, lightwall = true, darkFor = 10 })
    expect(dark).toBe(12)
    expect(dragonRoutes.closest({ held = { darkshade = true }, outdoors = true, lightwall = true, darkFor = 20 })).toBe("darkshade")
    expect(dragonRoutes.closest({ held = { darkshade = true }, outdoors = true, darkFor = 20 })).toBe("lock")
  end)
end)

describe("Dragon zz (dragon/002): one queue entry, charged on the game's lines", function()
  -- Break-back: drop the Dragon keys from ROUND_DEFAULT_ALIAS (ataxia/003): the line goes raw and Mudlet would queue only
  -- its first command.
  it("the round is one server alias: rend, curse, breathgust", function()
    reset()
    realShim()
    dragonOffense.dispatch("solo")
    local text = aliasText()
    expect(text).toBe("dragoncurse Bob impatience 1/rend Bob kalmia/breathgust Bob")
    expect(has(sent[#sent], "queue addclear free lvfree")).toBeTrue()
  end)
  -- Break-back: charge the curse run count in dispatch (the press): three presses rest the curse with nothing run.
  it("a held key (presses 0.43 s apart, no run line) moves no counter and lands nothing", function()
    reset()
    realShim()
    for _ = 1, 5 do dragonOffense.dispatch("solo"); now = now + 0.43 end
    expect(ataxiaTemp.dragonOff.curseRuns).toBe(0)
    expect(#affed).toBe(0)
    expect(ataxiaTemp.dragonOff.curseRestUntil).toBe(nil)
  end)
  -- Break-back: 817's body or dragonOffense.rendHit tarAffs the VENOM ("kalmia"), as 556 did with envenomList.
  it("the run line, then the rend line (REAL 817): asthma lands once", function()
    reset()
    realShim()
    dragonOffense.dispatch("solo")
    local _, name = aliasText()
    runLine(name)
    expect(ataxiaTemp.dragonOff.curseRuns).toBe(1)
    fire(T .. "817_Dragon_Rend_Hit.lua", "You rip into Bob with your massive, deadly claws.")
    expect(affed[1]).toBe("asthma")
    fire(T .. "817_Dragon_Rend_Hit.lua", "You rip into Bob with your massive, deadly claws.")
    expect(#affed).toBe(1)
  end)
  -- Break-back: 556 back to tarAffed(envenomList[1]).
  it("the limb rend line (REAL 556) lands the venom of the round that ran", function()
    reset()
    realShim()
    dragonOffense.dispatch("solo")
    local _, name = aliasText()
    runLine(name)
    envenomList = { "voyria" }
    lastLimbAttack, moveCursor, getLineNumber = nil, function() end, function() return 1 end
    multimatches = { { "x", "Bob", "left leg" }, { "y", "Bob", "12.5", "left leg" } }
    dofile(T .. "556_Dragon_Rend.lua")
    expect(affed[1]).toBe("asthma")
  end)
  -- Break-back: drop the curseRuns reset in dragonOffense.curseSet: the third run rests the curse though it was laid.
  it("the curse set line (REAL 555) resets the run count; the strike (REAL 438) frees the next curse", function()
    reset()
    realShim()
    ataxia_partyCallAllowed = function() return false end
    tempTimer = function() return 1 end
    for _ = 1, 3 do
      dragonOffense.dispatch("solo")
      local _, name = aliasText()
      runLine(name)
      fire(T .. "555_Dragoncurse_Set.lua",
        "You summon your ancient power and direct the curse of impatience to strike down Bob in 1 seconds.")
      expect(dragonOffense.curseReady()).toBeFalse()
      now = now + 1.6
      fire(T .. "438_Dragoncurse_Hit.lua", "Bob convulses under the influence of some invisible force.")
      expect(dragonOffense.curseReady()).toBeTrue()
      now = now + 1
    end
    expect(ataxiaTemp.dragonOff.curseRestUntil).toBe(nil)
  end)
  -- Break-back: no rest (CURSE_REST_AFTER huge): the curse goes in every round for ever with no curse line.
  it("a curse that ran three rounds with no curse line rests 10 s, said once; then it comes back", function()
    reset()
    realShim()
    for _ = 1, 3 do
      dragonOffense.dispatch("solo")
      local _, name = aliasText()
      runLine(name)
      now = now + 2.5
    end
    expect(dragonOffense.curseReady()).toBeFalse()
    local said = 0
    for _, e in ipairs(echoes) do if has(e, "rests 10 s") then said = said + 1 end end
    expect(said).toBe(1)
    dragonOffense.dispatch("solo")
    expect(has(aliasText(), "dragoncurse")).toBeFalse()
    now = now + 10.1
    dragonOffense.dispatch("solo")
    expect(has(aliasText(), "dragoncurse Bob")).toBeTrue()
  end)
  -- Break-back: drop the devour hold: a press during the devour sends a rend that breaks it.
  it("the devour line (REAL dragon/009) holds the round at most 12 s, said once", function()
    reset()
    ataxia_boxEcho = function() end
    fire(T .. "dragon/009_DEVOUR_START.lua", "Preparing for a deadly strike, you draw yourself up into a regal pose.")
    local n = #sent
    expect(dragonOffense.dispatch("solo")).toBeFalse()
    expect(dragonOffense.dispatch("solo")).toBeFalse()
    expect(#sent - n).toBe(0) -- only the `curing off` of 009 went
    local said = 0
    for _, e in ipairs(echoes) do if has(e, "devouring Bob") then said = said + 1 end end
    expect(said).toBe(1)
    now = now + 12.1
    expect(dragonOffense.dispatch("solo")).toBeTrue()
  end)
  -- Break-back: build the blast without the summon: a downed breath blasts nothing.
  it("a shield: summon (breath down), blast, then the rend; no breathgust", function()
    reset({ "shield" })
    ataxia.defences.dragonbreath = false
    realShim()
    dragonOffense.dispatch("solo")
    expect(aliasText()).toBe("dragoncurse Bob impatience 1/summon ice/blast Bob/rend Bob kalmia")
  end)
  -- Break-back: send every part as `queue add` with no ADDCLEAR, or keep the breathgust: more than RAW_MAX entries, and
  -- a held key piles them up past the game's ten (kb/raw/help/4.6.1_queueing.txt:58).
  it("raw delivery: one ADDCLEAR then at most RAW_MAX entries, no breathgust, said once", function()
    reset({ "shield" })
    ataxia.defences.dragonbreath = false
    ataxia.afflictions.prone = true
    realShim("raw")
    for _ = 1, 3 do dragonOffense.dispatch("solo") end
    local adds, clears = 0, 0
    for i = #sent, 1, -1 do
      if has(sent[i], "queue add free ") then adds = adds + 1 end
      if has(sent[i], "queue addclear free ") then clears = clears + 1; break end
    end
    expect(clears).toBe(1)
    expect(1 + adds <= dragonOffense.RAW_MAX).toBeTrue()
    expect(1 + adds).toBe(5) -- stand, summon, blast, rend, curse: the worst case
    -- No shield: the round would carry a breathgust; raw leaves it out and says so once.
    tAffs.shield = nil
    dragonOffense.dispatch("solo")
    dragonOffense.dispatch("solo")
    for _, s in ipairs(sent) do expect(has(s, "breathgust")).toBeFalse() end
    local said = 0
    for _, e in ipairs(echoes) do if has(e, "no breathgust") then said = said + 1 end end
    expect(said).toBe(1)
  end)
  it("not a Dragon, or no target: nothing is sent, and it says why", function()
    reset(nil, { class = "Serpent" })
    expect(dragonOffense.dispatch("solo")).toBeFalse()
    reset()
    target = nil
    expect(dragonOffense.dispatch("solo")).toBeFalse()
    expect(#sent).toBe(0)
    expect(#echoes > 0).toBeTrue()
  end)
end)

describe("Dragon sr on the engine", function()
  -- Break-back: groupRound ignores the engine (returns nil): the solo order sends asthma, not the engine's paralysis.
  it("an ally known: the engine's picks fill the slots (impatience to the curse, paralysis to the rend)", function()
    reset(nil, { allies = { Ann = "Serpent" } })
    realShim()
    dragonOffense.dispatch("group")
    expect(aliasText()).toBe("dragoncurse Bob impatience 1/rend Bob curare/breathgust Bob")
  end)
  -- Break-back: charge the engine in dispatch: presses with no run line build a streak.
  it("the engine is charged on the run line only", function()
    reset(nil, { allies = { Ann = "Serpent" } })
    realShim()
    -- Three presses: a fourth charge would rest the piece and clear its streak (G.REPEAT_LIMIT).
    for _ = 1, 3 do dragonOffense.dispatch("group"); now = now + 0.43 end
    local st = ataxiaTemp.groupLock
    expect((st and st.streaks and st.streaks.paralysis) == nil).toBeTrue()
    local _, name = aliasText()
    runLine(name)
    expect(ataxiaTemp.groupLock.streaks.paralysis.n).toBe(1)
    expect(ataxiaTemp.groupLock.streaks.impatience.n).toBe(1)
  end)
  it("a truelock (the five and the blocker) devours", function()
    reset({ "impatience", "paralysis", "asthma", "slickness", "anorexia", "weariness" },
      { allies = { Ann = "Serpent" }, blocker = "weariness" })
    realShim()
    dragonOffense.dispatch("group")
    -- One command, no curse (the review's M3): the shim leaves a single command as it is.
    expect(sent[#sent]).toBe("queue addclear free devour Bob")
  end)
  it("CLASS_GIVES has a Dragon row: an ally Dragon gives impatience", function()
    reset()
    local row = ataxiaGroupLock.CLASS_GIVES.Dragon
    expect(row ~= nil).toBeTrue()
    expect(table.contains(row.pieces, "impatience")).toBeTrue()
  end)
end)

describe("Dragon review fixes (2026-12-17)", function()
  -- Break-back (H1): D.ran reads the press-time round (the old `pending`): the run line lands the first round's asthma.
  it("H1: a held key with the board changing: the round that RAN is charged, not the first press", function()
    reset(nil, { allies = { Ann = "Serpent" } })
    ataxia.vitals = { bal = false, eq = true }
    realShim()
    dragonOffense.dispatch("solo")                      -- curse impatience, rend kalmia
    local n = #sent
    tAffs.asthma, tAffs.impatience = true, true          -- the board changes
    now = now + 0.43
    dragonOffense.dispatch("solo")                      -- rend gecko: the alias body is rewritten
    local text, name = aliasText()
    expect(has(text, "rend Bob gecko")).toBeTrue()
    local queued = 0
    for i = n + 1, #sent do if has(sent[i], "queue addclear free") then queued = queued + 1 end end
    -- Since the central repeat fix (003 ataxia_roundRepeat keys on the line AND the alias body, B3 integration) a changed
    -- body sends its queue line once; the charge still comes from the body that ran (below).
    expect(queued).toBe(1)
    runLine(name)
    fire(T .. "817_Dragon_Rend_Hit.lua", "You rip into Bob with your massive, deadly claws.")
    expect(affed[1]).toBe("slickness")
  end)
  -- Break-back (H1, group): charge the engine from the press: impatience is charged after the curse left the round.
  it("H1: in a group the engine charges what the alias body ran", function()
    reset(nil, { allies = { Ann = "Serpent" } })
    ataxia.vitals = { bal = false, eq = true }
    realShim()
    dragonOffense.dispatch("group")
    tAffs.impatience = true
    ataxiaTemp.dragonOff.curseUntil = now + 5             -- the curse awaits its strike: no curse in the next round
    ataxiaTemp.dragonOff.curseTarget = "bob"
    now = now + 0.43
    dragonOffense.dispatch("group")
    local text, name = aliasText()
    expect(has(text, "dragoncurse")).toBeFalse()
    runLine(name)
    local st = ataxiaTemp.groupLock
    expect(st.streaks.impatience == nil).toBeTrue()
    expect(st.streaks.paralysis.n).toBe(1)
  end)
  -- Break-back (H2): R.level waits for a blocker we cannot give: a Magi's hardlock never devours.
  it("H2: against haemophilia (Magi) the hardlock devours, and it says once that the blocker is not ours", function()
    reset({ "impatience", "paralysis", "asthma", "slickness", "anorexia" }, { blocker = "haemophilia" })
    realShim()
    dragonOffense.dispatch("solo")
    expect(sent[#sent]).toBe("queue addclear free devour Bob")
    dragonOffense.devourStop()
    dragonOffense.dispatch("solo")
    local said = 0
    for _, e in ipairs(echoes) do if has(e, "not ours to give") then said = said + 1 end end
    expect(said).toBe(1)
    reset({ "impatience", "paralysis", "asthma", "slickness", "anorexia" }, { blocker = "weariness" })
    local r = dragonRoutes.round(dragonOffense.liveView())
    expect(r.main).toBe("rend")
  end)
  -- Break-back (M1): the curse after the rend: a slowed round (the first command) sends the curse alone.
  it("M1: a slowed round sends the rend, not the curse", function()
    reset()
    realShim()
    ataxia.retardation, retardDropDetectionTimer = true, 1
    dragonOffense.dispatch("solo")
    local last = sent[#sent]
    local body = aliasText()
    expect(body == "rend Bob kalmia" or has(last, "rend Bob kalmia")).toBeTrue()
    expect(has(body or "", "dragoncurse")).toBeFalse()
  end)
  -- Break-back (M2): in raw delivery the curse is charged with the rend's run line (no run line of its own).
  it("M2: raw delivery charges the curse on its own run line only", function()
    reset()
    realShim("raw")
    dragonOffense.dispatch("solo")
    runLine("REND BOB KALMIA")
    expect(ataxiaTemp.dragonOff.curseRuns).toBe(0)
    runLine("DRAGONCURSE BOB IMPATIENCE 1")
    expect(ataxiaTemp.dragonOff.curseRuns).toBe(1)
  end)
  -- Break-back (M4): drop the reset in curseStruck: three rounds whose curse struck (438) and no 555 line rest it.
  it("M4: the strike line (REAL 438) resets the run count too", function()
    reset()
    realShim()
    for _ = 1, 3 do
      dragonOffense.dispatch("solo")
      local _, name = aliasText()
      runLine(name)
      fire(T .. "438_Dragoncurse_Hit.lua", "Bob convulses under the influence of some invisible force.")
      now = now + 2.5
    end
    expect(ataxiaTemp.dragonOff.curseRestUntil).toBe(nil)
  end)
  -- Break-back (M5): the hold ignores the target: a new target gets no round for 12 s.
  it("M5: a target change ends the devour hold and turns curing back on", function()
    reset()
    ataxia.settings.paused = true
    dragonOffense.devourStart()
    target = "Cal"
    isTargeted = function(n) return type(n) == "string" and n:lower() == "cal" end
    expect(dragonOffense.dispatch("solo")).toBeTrue()
    local on = 0
    for _, s in ipairs(sent) do if s == "curing on" then on = on + 1 end end
    expect(on).toBe(1)
  end)
  -- Break-back: no timer at the devour's start: the hold's time limit leaves curing off.
  it("the hold's time limit turns curing back on", function()
    reset()
    local fns = {}
    tempTimer = function(_, fn) fns[#fns + 1] = fn; return #fns end
    killTimer = function() end
    ataxia.settings.paused = true
    dragonOffense.devourStart()
    now = now + 12
    fns[#fns]()
    expect(sent[#sent]).toBe("curing on")
    expect(ataxiaTemp.dragonOff.devourAt).toBe(nil)
  end)
  -- Break-back: drop the devourStop call in 401: the hold stays on the dead target.
  it("the target's death (REAL 401) ends the hold; its paused block sends curing on", function()
    reset()
    ataxia.settings.paused = true
    ataxia.defences.deliverance = false
    dragonOffense.devourStart()
    cecho, expandAlias, twohanded_resetFractures, ataxia_resetTargetBals = function() end, function() end, function() end, function() end
    ataxiaToggle = function(o) send("curing " .. o) end
    ataxia_paused = function() return ataxia.settings.paused end
    ataxia_isClass = function() return false end
    fire(T .. "401_Target_Has_Died.lua", "You have slain Bob.")
    expect(ataxiaTemp.dragonOff.devourAt).toBe(nil)
    local on = 0
    for _, s in ipairs(sent) do if s == "curing on" then on = on + 1 end end
    expect(on).toBe(1)
  end)
  -- Break-back (M6): 554 back to tarAffed(envenomList[1]) and the nil party call.
  it("M6: the untargeted rend line (REAL 554) lands the venom of the round that ran; the party call names it", function()
    reset()
    realShim()
    dragonOffense.dispatch("solo")
    local _, name = aliasText()
    runLine(name)
    partyrelay = true
    ataxia_partyCallAllowed = function() return true end
    envenomList = {}
    fire(T .. "554_Untargeted_Rend.lua", "Lunging forward with long, flashing claws extended, you tear into Bob ruthlessly.")
    expect(affed[1]).toBe("asthma")
    expect(sent[#sent]).toBe("pt Bob: asthma")
    partyrelay = nil
  end)
end)

describe("Dragon: the keys and the doc", function()
  it("zz and sr call dragonOffense.dispatch", function()
    local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
    expect(has(read(AL .. "152_First_Attack_(All_Classes).lua"), 'dragonOffense.dispatch("solo")')).toBeTrue()
    expect(has(read(AL .. "154_Group_(All_Classes).lua"), 'dragonOffense.dispatch("group")')).toBeTrue()
  end)
  -- Break-back: the old copies (TAILSMASH alone on a shield, an error when every curse is on), or D.build without `limb`.
  it("a limb key: the solo round with the rend on that limb; a shield is BLASTed; a truelock is not devoured", function()
    local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
    for file, limb in pairs({ ["105_REND_RIGHT_LEG"] = "right leg", ["106_REND_LEFT_LEG"] = "left leg",
      ["107_REND_RIGHT_ARM"] = "right arm", ["108_REND_LEFT_ARM"] = "left arm", ["109_REND_HEAD"] = "head",
      ["110_REND_TORSO"] = "torso" }) do
      reset({ "shield" })
      dofile(AL .. file .. ".lua")
      expect(#sent).toBe(1)
      expect(has(sent[1], "blast Bob;rend Bob " .. limb .. " ")).toBeTrue()
      expect(has(sent[1], "tailsmash")).toBeFalse()
      reset({ "paralysis", "impatience", "asthma", "slickness", "anorexia", "stupidity", "weariness", "recklessness",
        "sensitivity" })
      dofile(AL .. file .. ".lua")
      expect(has(sent[1], "rend Bob " .. limb .. " ")).toBeTrue()
      expect(has(sent[1], "devour")).toBeFalse()
    end
  end)
  -- Break-back: the old pattern `^rend (%S+) (%S+)$`: the venom of a limb rend lands nothing.
  it("the run line of a limb rend names its venom", function()
    reset()
    for _, l in ipairs({ "left leg", "head" }) do
      local got = dragonOffense.parseRan("dragoncurse bob impatience 1/rend bob " .. l .. " kalmia", "bob")
      expect(got.rend).toBeTrue()
      expect(got.venomAff).toBe("asthma")
    end
  end)
  it("Kill routes (all) names every route", function()
    local doc = read(".claude/classes/dragon.md")
    local sec = assert(doc:match("## Kill routes %(all%)\r?\n(.-)\r?\n## "), "no Kill routes (all) section")
    for _, w in ipairs({ "truelock", "devour", "darkshade", "voyria", "bite", "limb" }) do
      expect(has(sec, w)).toBeTrue()
    end
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error("test_dragon_wave_b3.lua stopped early: " .. tostring(err)) end
