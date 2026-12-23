-- test_forgeweaver_plate_2026_12_19.lua -- Forgeweaver: full plate before the descent
--
-- The maintainer, 2026-12-19: "When we pick forgeweaver, we need to identify what we are wearing, put in the correct
-- paragon to switch armour to fullplate and do it before we go D into the wade. We can only go it after they say GO as
-- that is when the boon takes effect."
-- Game lines: kb/raw/live/2026-12-19_forgeweaver_morph_fullplate.txt (the claim echo, GO!, the two morph lines and the
-- `ii armour` block) and kb/raw/live/2026-12-07_forgeweaver_fullplate.txt (the morphing paragon: "a nacreous deltahedral
-- paragon (paragon424404) morphing (level 3)"). A line below that is not in the raw file says so beside it.
--
-- REAL code: mnemosyne/004 (onBoonClaim, onBoonClaimConfirmed, onBoonClaimRefused, onGo), 008 (M._engageHold, the tick's
-- hold) and gear_system/002 (the whole Forgeweaver section, the probe reader, the temp trigger). One shared Lua state:
-- every global replaced here is put back at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realTime = os.time

local RAW = "kb/raw/live/2026-12-19_forgeweaver_morph_fullplate.txt"
local RAW07 = "kb/raw/live/2026-12-07_forgeweaver_fullplate.txt"
local function rawText(path)
  local f = assert(io.open(path, "rb"), "cannot open " .. path)
  local t = f:read("*a"); f:close()
  return t:gsub("\r\n", "\n")
end
local RAWTEXT = rawText(RAW)
-- A line quoted from the raw file; the test fails if the file does not hold it.
local function raw(l)
  assert(RAWTEXT:find(l, 1, true), "not in " .. RAW .. ": " .. l)
  return l
end

-- The confirmation line (trigger mnemosyne/077) is in kb/raw/live/boon_claim_refused_2026-12-03.txt:14; the test calls
-- M.onBoonClaimConfirmed, which that trigger calls.
local L_GO = raw("GO!")
local L_DRAW = raw("Drawing upon the power of the paragon, you morph a suit of leather armour into a shimmering suit of full plate armour.")
local L_NOW = raw("You are now wearing a shimmering suit of full plate armour.")
local L_WEARING = raw("You are wearing:")
local L_ROW_PLATE = raw("   fullplate440047     a shimmering suit of full plate armour")
local L_SHOWN = raw("1 items were shown.")
-- Not in the raw file: the same `ii armour` shape with the leather armour worn before the morph (the type is the id's letters).
local L_ROW_LEATHER = "   leather440047     a supple suit of leather armour"

local ICO, DELTA, CRUC, METAL = "paragon361796", "paragon424404", "paragon514466", "paragon500167"
local PROBE_FULL = { -- the three embrasures full, none morphing (ids of the maintainer's probe, 2026-12-19)
  "1: an auspicious icosagon paragon (paragon361796)     critical level increase chance",
  "2: a resonate metalliferous paragon (paragon500167)     shifting resistance",
  "3: a crucious paragon (paragon514466)     critical level gambling",
}
local PROBE_MORPH_IN = { -- embrasure 2 holds the nacreous deltahedral (the 2026-12-19 capture)
  "1: an auspicious icosagon paragon (paragon361796)     critical level increase chance",
  "2: a nacreous deltahedral paragon (paragon424404)     morphing (level 3)",
  "3: a crucious paragon (paragon514466)     critical level gambling",
}
local PROBE_FREE3 = {
  "1: an auspicious icosagon paragon (paragon361796)     critical level increase chance",
  "2: a resonate metalliferous paragon (paragon500167)     shifting resistance",
  "3: Empty.",
}

local sent, echoes, timers, trigs, ticks = {}, {}, {}, {}, {}
local clock = 1000
os.time = function() return clock end
getEpoch = function() return clock end
send = function(c) for piece in tostring(c):gmatch("[^;]+") do sent[#sent + 1] = piece end end
cecho = function(t) echoes[#echoes + 1] = tostring(t) end
tempTimer = function(d, fn) timers[#timers + 1] = { delay = d, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].done = true end end -- a killed timer never fires
tempRegexTrigger = function(p, fn) trigs[#trigs + 1] = { pattern = p, fn = fn, live = true }; return #trigs end
killTrigger = function(id) if trigs[id] then trigs[id].live = false end end
function ataxia_saveSettings() end
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100, bal = true, eq = true }, denizensHere = {} }
ataxiaTemp = {}
ataxiaBasher = { enabled = true, inMnemosyne = true }
gmcp = { Char = { Status = { class = "Bard" }, Vitals = { hp = "100", maxhp = "100" } }, Room = { Info = { num = 200, details = {} } } }
ataxiaWades, ataxiaCape, ataxiaAutoPick, ataxiaStones = nil, nil, nil, nil
ataxiaWhy = setmetatable({ on = function() return false end, live = function() return false end },
  { __index = function() return function() end end })
ataxia_decision = function() end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end

local function load(path)
  local ok, err = pcall(dofile, path)
  if not ok then error("failed to load " .. path .. ": " .. tostring(err), 0) end
end
local SCR = "src_new/scripts/levi_ataxia/levi/"
ataxia.mnemosyne = {
  map = { current = 200, rooms = {} }, run = { ripple = 17, lastOffered = { "Forgeweaver", "Abundance" } },
  history = { run = 41, claims = {} },
  explore = { on = true, lavaRooms = {}, lavaEdges = {} },
  _cfg = function() return { swarm = { enabled = true, threshold = 3 } } end,
  _scheduleTick = function(d) ticks[#ticks + 1] = d end,
  echo = function(m) echoes[#echoes + 1] = tostring(m) end,
  runHasAffix = function() return false end,
  _quiet = function() return false end,
  _inRun = function() return true end,
  _baseBoonName = function(n) return n and (n:gsub("^%(ECHO%)%s*", "")) end,
  decho = function() end,
  _recordClaim = function() end,
  reportBoonsSelected = function() end,
  endRun = function() end,
  _histBoonInfo = function() return nil, nil end,
}
load(SCR .. "levi_scripts/gear_system/002_Armour_Paragons.lua")
load(SCR .. "ataxia/mnemosyne/004_Parsers.lua")
load(SCR .. "ataxia/mnemosyne/008_Explorer.lua")
local M = ataxia.mnemosyne
local A = ataxia.armour
A.save = function() end
A.echo = function(m) echoes[#echoes + 1] = tostring(m) end
M._exploreEcho = function(m) echoes[#echoes + 1] = tostring(m) end
M._rerollReset = function() end
M._insideSeen = function() end
M._auto = function() return true end
M._scheduleTick = function(d) ticks[#ticks + 1] = d end

local function said(part)
  for _, e in ipairs(echoes) do if e:find(part, 1, true) then return true end end
  return false
end
-- The commands this feature sends: everything but the wave's own `wade status`.
local function cmds()
  local out = {}
  for _, c in ipairs(sent) do if c ~= "wade status" then out[#out + 1] = c end end
  return out
end
local function fireTimers(delay)
  local due = {}
  for _, t in ipairs(timers) do if t.delay == delay and not t.done then t.done = true; due[#due + 1] = t end end
  for _, t in ipairs(due) do t.fn() end
  return #due
end
-- The game sends a line; the live temp trigger (if any) reads it through `line`.
local function game(text)
  for _, t in ipairs(trigs) do
    if t.live then line = text; t.fn() end
  end
end
local function liveTrigs()
  local n = 0
  for _, t in ipairs(trigs) do if t.live then n = n + 1 end end
  return n
end
local function feedProbe(rows)
  A.onProbeHeader("3")
  for _, r in ipairs(rows) do A.onProbeLine(r) end
  fireTimers(0.5) -- PROBE_SETTLE
end
local function iiArmour(row)
  game(L_WEARING)
  game(row)
  game(L_SHOWN)
end

local function fresh(worn)
  sent, echoes, timers, trigs, ticks = {}, {}, {}, {}, {}
  clock = 1000
  ataxiaTemp = {}
  ataxiaBasher.inMnemosyne = true
  A.config.forgeweaver = nil
  A.config.forgeweaverPry = nil
  A.config.currentArmourType = "leather"
  A.config.lastMorphTime = 0
  A.config.morphParagonId = DELTA
  A.config.paragons = {
    [ICO] = "icosagon (20% crit)", [CRUC] = "crucious (crit multiplier)", [METAL] = "metalliferous (7.5% resist)",
    [DELTA] = "deltahedral (morph, 10min CD)",
  }
  A.config.paragonEffects = {}
  A.state = { swapping = false, currentSlots = {}, slotsKnown = false, probing = false, scanning = false }
  ataxiaTemp.mnemForgeWait = nil
  M.run.lastOffered = { "Forgeweaver", "Abundance" }
end

local function claimForgeweaver()
  M.onBoonClaim("Forgeweaver")
  M.onBoonClaimConfirmed()
end

describe("Forgeweaver: the claim, GO!, and the change to full plate", function()

  it("(i) leather worn, morphing paragon in the inventory, embrasures full: pry 2, insert, morph; the explorer is held until the game says so", function()
    fresh()
    claimForgeweaver()
    expect(ataxiaTemp.forgeweaverPlate.due).toBeTrue()          -- set on the CONFIRMED claim
    expect(ataxiaTemp.forgeweaverPlate.run).toBe(41)
    expect(#cmds()).toBe(0)                                     -- nothing is sent before GO!
    expect((M._engageHold())).toBe("forgeweaver")               -- the explorer is held from the claim
    M.onGo()
    expect(cmds()[1]).toBe("ii armour")
    expect(#cmds()).toBe(1)
    expect(liveTrigs()).toBe(1)                                 -- one temp trigger, only for this check
    iiArmour(L_ROW_LEATHER)
    expect(cmds()[2]).toBe("ii paragon")
    expect(cmds()[3]).toBe("probe armour")
    A.onInventoryParagon(DELTA, "a nacreous deltahedral paragon")  -- the `ii paragon` row (shape: armour/002 comments)
    feedProbe(PROBE_FULL)
    expect(cmds()[4]).toBe("pry armour embrasure 2")            -- the maintainer's own pry (2026-12-19)
    expect(cmds()[5]).toBe("insert " .. DELTA .. " into armour embrasure 2")
    expect(#cmds()).toBe(5)                                     -- no morph before the insert is confirmed
    expect((M._engageHold())).toBe("forgeweaver")
    fireTimers(1.5)                                             -- VERIFY_DELAY: probe again
    expect(cmds()[6]).toBe("probe armour")
    feedProbe(PROBE_MORPH_IN)
    -- The game refuses a morph of worn armour and leaves the morphed suit unworn (kb/raw/logs/ours/
    -- 2026-11-07_164635_Saibel.log:98-107): remove, morph, wear.
    expect(cmds()[7]).toBe("remove armour")
    expect(cmds()[8]).toBe("morpharmour armour into fullplate")
    expect(cmds()[9]).toBe("wear armour")
    expect(#cmds()).toBe(9)
    local h, why = M._engageHold()
    expect(h).toBe("forgeweaver")                              -- still held: the game has not answered
    expect(why).toBe("Forgeweaver: changing to full plate")
    game(L_DRAW)                                                -- the first line is not the end: the plate is not on yet
    expect(ataxiaTemp.forgeweaverPlate.busy).toBeTrue()
    expect((M._engageHold())).toBe("forgeweaver")
    game(L_NOW)
    expect(A.config.currentArmourType).toBe("fullplate")
    expect(A.config.lastMorphTime).toBe(1000)
    expect(ataxiaTemp.forgeweaverPlate.busy).toBeFalse()
    expect(liveTrigs()).toBe(0)
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
    expect(ticks[#ticks]).toBe(0.5)                             -- the explorer is woken at once
    -- once for each run: the next GO! does nothing
    local n = #cmds()
    M.onGo()
    expect(#cmds()).toBe(n)
  end)

  it("(i-b) the explorer's tick takes no step while it is held, and says why", function()
    fresh()
    claimForgeweaver()
    M.onGo()
    echoes = {}
    M._exploreTick()
    expect(said("Forgeweaver")).toBeTrue()
    expect(ticks[#ticks]).toBe(1)                               -- it re-checks by itself
    for _, c in ipairs(cmds()) do expect(c == "d" or c == "down").toBeFalse() end
  end)

  it("(i-c) a free embrasure: insert only, no pry", function()
    fresh()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    A.onInventoryParagon(DELTA, "a nacreous deltahedral paragon")
    feedProbe(PROBE_FREE3)
    expect(cmds()[4]).toBe("insert " .. DELTA .. " into armour embrasure 3")
    expect(#cmds()).toBe(4)
  end)

  it("(i-d) the morphing paragon is already in the armour: straight to the morph", function()
    fresh()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    feedProbe(PROBE_MORPH_IN)
    expect(cmds()[4]).toBe("remove armour")
    expect(cmds()[5]).toBe("morpharmour armour into fullplate")
    expect(cmds()[6]).toBe("wear armour")
    expect(#cmds()).toBe(6)
  end)

  it("(i-e) the pry setting names an embrasure or a type; a type that is not in the armour pries nothing", function()
    fresh()
    A.config.forgeweaverPry = "crucious"
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    A.onInventoryParagon(DELTA, "a nacreous deltahedral paragon")
    feedProbe(PROBE_FULL)
    expect(cmds()[4]).toBe("pry armour embrasure 3")
    fresh()
    A.config.forgeweaverPry = "aeneaous"
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    A.onInventoryParagon(DELTA, "a nacreous deltahedral paragon")
    feedProbe(PROBE_FULL)
    expect(#cmds()).toBe(3)                                     -- ii armour, ii paragon, probe armour: no pry
    expect(said("no 'aeneaous' paragon is in the armour to pry")).toBeTrue()
    expect(ataxiaTemp.forgeweaverPlate.busy).toBeFalse()
  end)

  it("(i-f) no morphing paragon anywhere: released with the reason, nothing pried", function()
    fresh()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    feedProbe(PROBE_FULL)
    expect(#cmds()).toBe(3)
    expect(said("no morphing paragon in the armour or in your inventory")).toBeTrue()
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("(ii) already full plate (the raw `ii armour` block): only `ii armour` is sent, then released", function()
    fresh()
    claimForgeweaver(); M.onGo()
    game("You are holding:")
    game("")
    iiArmour(L_ROW_PLATE)
    expect(#cmds()).toBe(1)
    expect(cmds()[1]).toBe("ii armour")
    expect(A.config.currentArmourType).toBe("fullplate")
    expect(said("already in full plate")).toBeTrue()
    expect(liveTrigs()).toBe(0)
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("(iii) no answer: the hold is released after the timeout, with a reason", function()
    fresh()
    claimForgeweaver(); M.onGo()
    expect((M._engageHold())).toBe("forgeweaver")
    expect(fireTimers(15)).toBe(1)
    expect(said("no answer from the game in 15s (ii armour)")).toBeTrue()
    expect(liveTrigs()).toBe(0)
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
    expect(#cmds()).toBe(1)
  end)

  it("(iii-b) a morph with no answer is released too, and a late answer changes nothing", function()
    fresh()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    feedProbe(PROBE_MORPH_IN)
    expect(cmds()[#cmds() - 1]).toBe("morpharmour armour into fullplate")
    local n = #cmds()
    fireTimers(15)
    expect(said("(remove / morpharmour / wear)")).toBeTrue()
    expect(#cmds()).toBe(n + 1)
    expect(cmds()[#cmds()]).toBe("wear armour")                 -- a failed change never leaves the armour off
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
    game(L_NOW)
    expect(A.config.currentArmourType).toBe("leather")
  end)

  it("(iii-c) the hold lets go by itself when GO! never comes", function()
    fresh()
    claimForgeweaver()
    expect((M._engageHold())).toBe("forgeweaver")
    clock = clock + 61
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
    expect(said("no GO! within 60s of the claim")).toBeTrue()
    expect(ataxiaTemp.forgeweaverPlate.due).toBeTrue()          -- still due: the change starts at the late GO!
    M.onGo()
    expect(cmds()[1]).toBe("ii armour")
  end)

  it("(iv) the setting off: nothing is sent and nothing is held", function()
    fresh()
    A.config.forgeweaver = false
    claimForgeweaver(); M.onGo()
    expect(#cmds()).toBe(0)
    expect(ataxiaTemp.forgeweaverPlate).toBeNil()
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
    expect(said("the armour change is off")).toBeTrue()
  end)

  it("(v) a refused claim sets nothing", function()
    fresh()
    M.onBoonClaim("Forgeweaver")
    M.onBoonClaimRefused()
    M.onGo()
    expect(ataxiaTemp.forgeweaverPlate).toBeNil()
    expect(#cmds()).toBe(0)
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("(v-b) another boon's claim sets nothing", function()
    fresh()
    M.onBoonClaim("Abundance"); M.onBoonClaimConfirmed(); M.onGo()
    expect(ataxiaTemp.forgeweaverPlate).toBeNil()
    expect(#cmds()).toBe(0)
  end)

  it("a new run or the end of the run drops a claim that was never used", function()
    fresh()
    claimForgeweaver()
    M.onRunEnd()
    expect(ataxiaTemp.forgeweaverPlate).toBeNil()
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("the `armour forgeweaver` command sets the switch and the pry choice", function()
    fresh()
    A.dispatch("forgeweaver off")
    expect(A.config.forgeweaver).toBeFalse()
    A.dispatch("forgeweaver on")
    expect(A.config.forgeweaver).toBeTrue()
    A.dispatch("forgeweaver pry 3")
    expect(A.config.forgeweaverPry).toBe(3)
    A.dispatch("forgeweaver pry crucious")
    expect(A.config.forgeweaverPry).toBe("crucious")
    A.dispatch("forgeweaver pry 9")
    expect(A.config.forgeweaverPry).toBe("crucious")           -- refused: unchanged
  end)

  -- Step 7 (the maintainer, 2026-12-19, "Yes."): back to the class armour (Bard: leather) on leaving the tower.
  local function morphs()
    local n = 0
    for _, c in ipairs(sent) do if c:find("^morpharmour") then n = n + 1 end end
    return n
  end
  local function lastMorph()
    local m
    for _, c in ipairs(sent) do if c:find("^morpharmour") then m = c end end
    return m
  end
  -- A sure leave: ataxiaBasher_mnemLeft clears inMnemosyne, then raises "mnemosyne left" with the reason.
  -- `on`: the basher still runs, as it does until ataxiaBasher_mnemLeftStop.
  local function leave(why, on)
    ataxiaBasher.inMnemosyne, ataxiaBasher.enabled = false, on == true
    A.onMnemosyneLeft(why or "wade ended")
  end
  local function completeChange()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_LEATHER)
    feedProbe(PROBE_MORPH_IN)
    game(L_NOW)
  end

  it("(vi) leaving after a completed change: ONE morph to the class armour", function()
    fresh()
    A.config.autoSwap, A.config.pvpProfile = false, nil
    completeChange()
    expect(morphs()).toBe(1)
    clock = 1000 + 700                                          -- the cooldown (600 s) is over
    leave()
    expect(morphs()).toBe(2)
    expect(lastMorph()).toBe("morpharmour armour into leather")
    expect(cmds()[#cmds()]).toBe("wear armour")
    expect(A.config.currentArmourType).toBe("leather")
    A.onMnemosyneLeft()                                         -- a second leave: nothing more
    expect(morphs()).toBe(2)
  end)

  it("(vi-b) the run's end first (the state is reset) does not lose the morph back", function()
    fresh()
    completeChange()
    M.onRunEnd()
    clock = 1000 + 700
    leave()
    expect(lastMorph()).toBe("morpharmour armour into leather")
  end)

  it("(vi-c) full plate found after the claim also morphs back", function()
    fresh()
    claimForgeweaver(); M.onGo(); iiArmour(L_ROW_PLATE)
    clock = 1000 + 700
    leave()
    expect(lastMorph()).toBe("morpharmour armour into leather")
  end)

  it("(vi-d) basher on at the leave: no morph before it goes off; then the pvp swap's own armour wins, and without one we morph back", function()
    local handlers, reg = {}, registerAnonymousEventHandler
    registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn; return 1 end
    A.registerEvents(); registerAnonymousEventHandler = reg
    local swapNow = A.swap
    for _, own in ipairs({ true, false }) do
      fresh()
      A.config.autoSwap, A.config.pvpProfile = true, "pvp"
      A.config.profiles = { pvp = { armourType = "cloth", slots = {} } }
      completeChange()
      clock = 1000 + 700
      leave(nil, true)
      expect(morphs()).toBe(1)
      ataxiaBasher.enabled = false
      local seen
      A.swap = function() seen = morphs(); if own then A.config.currentArmourType = "cloth" end end
      handlers["basher disabled"](); A.swap = swapNow
      expect(seen).toBe(1)
      expect(morphs()).toBe(own and 1 or 2)
      handlers["basher disabled"]()
      expect(morphs()).toBe(own and 1 or 2)
    end
    A.config.profiles = {}
    fresh(); completeChange(); clock = 1000 + 700                 -- a guess, and still inside: the plate stays
    ataxiaTemp.mnemLeaveGuess = 1; ataxiaBasher.inMnemosyne = false
    handlers["basher disabled"](); expect(morphs()).toBe(1)
    ataxiaTemp.mnemLeaveGuess = nil; ataxiaBasher.inMnemosyne = true
    handlers["basher disabled"](); expect(morphs()).toBe(1)
    A.config.autoSwap, A.config.pvpProfile, A.config.profiles = false, nil, {}
  end)

  it("(vi-e) a pvp profile and no basher: the leave itself morphs back", function()
    fresh()
    A.config.autoSwap, A.config.pvpProfile = true, "pvp"
    A.config.profiles = { pvp = { armourType = "cloth", slots = {} } }
    completeChange()
    clock = 1000 + 700
    leave()
    expect(morphs()).toBe(2)
    expect(lastMorph()).toBe("morpharmour armour into leather")
    A.config.autoSwap, A.config.pvpProfile, A.config.profiles = false, nil, {}
  end)

  it("(vii) leaving with no Forgeweaver this run: no morph", function()
    fresh()
    A.config.currentArmourType = "fullplate"                    -- worn for another reason
    leave()
    expect(#cmds()).toBe(0)
    expect(A.config.currentArmourType).toBe("fullplate")
  end)

  it("(viii) on cooldown: no morph now, ONE retry when it ends; a new wade cancels it", function()
    fresh()
    completeChange()
    clock = 1000 + 100                                          -- 600 s cooldown from the morph at 1000
    leave()
    expect(morphs()).toBe(1)
    expect(said("morph on cooldown; back to")).toBeTrue()
    expect(fireTimers(501)).toBe(1)                             -- remaining 500 s + 1
    expect(morphs()).toBe(1)                                    -- the timer ran before the clock moved: still on cooldown
    expect(said("morph on cooldown at the retry")).toBeTrue()
    fresh()
    completeChange()
    clock = 1000 + 100
    leave()
    clock = 1000 + 601
    expect(fireTimers(501)).toBe(1)
    expect(morphs()).toBe(2)
    expect(lastMorph()).toBe("morpharmour armour into leather")
    fresh()
    completeChange()
    clock = 1000 + 100
    leave()
    A.forgeweaverBackCancel()                                   -- what a new wade does (004 onRunStart)
    clock = 1000 + 601
    fireTimers(501)
    expect(morphs()).toBe(1)
  end)

  it("(viii-b) two leaves on cooldown keep ONE retry timer; a new wade cancels it", function()
    fresh()
    completeChange()
    clock = 1000 + 100
    leave(); leave()
    A.forgeweaverBackCancel()
    expect(fireTimers(501)).toBe(0)                             -- the first timer was killed, not leaked
  end)

  it("(ix) a guessed leave (no SURVEY reply) keeps the plate and the flag; the sure leave later morphs back", function()
    fresh()
    completeChange()
    clock = 1000 + 700
    leave("no SURVEY reply")
    expect(morphs()).toBe(1)
    expect(ataxiaTemp.forgeweaverBack).toBeTrue()
    leave("wade ended")
    expect(morphs()).toBe(2)
  end)

  it("(x) back in the tower (a retry that fires in the next wade): no morph out of the plate", function()
    fresh()
    completeChange()
    clock = 1000 + 700
    ataxiaBasher.inMnemosyne = true
    expect((A.forgeweaverBack(true))).toBeFalse()
    expect(morphs()).toBe(1)
  end)

  it("(xi) dead on the leave: no morph now, one retry in 60 s", function()
    fresh()
    completeChange()
    clock = 1000 + 700
    gmcp.Char.Vitals.hp = "0"
    leave()
    expect(morphs()).toBe(1)
    expect(said("we are dead; back to")).toBeTrue()
    gmcp.Char.Vitals.hp = "100"
    expect(fireTimers(60)).toBe(1)
    expect(morphs()).toBe(2)
  end)

  it("(xii) the morph on cooldown at GO!: nothing pried, released with the reason", function()
    fresh()
    A.config.lastMorphTime = 900                                -- 100 s ago: 500 s left
    claimForgeweaver(); M.onGo()
    expect(#cmds()).toBe(0)
    expect(said("the morph is on cooldown (500s)")).toBeTrue()
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("(xiii) a paragon swap running at GO!: released, the explorer is not held for 60 s", function()
    fresh()
    A.state.swapping, A.state.swapStartTime = true, 1000
    claimForgeweaver(); M.onGo()
    expect(#cmds()).toBe(0)
    expect(said("a paragon swap is running")).toBeTrue()
    expect((M._engageHold()) == "forgeweaver").toBeFalse()
  end)

  it("(xiv) another `ii` answering first with no armour row is not read as ours", function()
    fresh()
    claimForgeweaver(); M.onGo()
    game(L_WEARING)                                             -- modelled on the raw block: an `ii stone` with nothing worn
    game("No items were shown.")
    game(L_WEARING); game(L_SHOWN)
    expect(ataxiaTemp.forgeweaverPlate.busy).toBeTrue()
    iiArmour(L_ROW_PLATE)
    expect(said("already in full plate")).toBeTrue()
  end)

  it("(xv) `armour morph` sends remove, morph, wear", function()
    fresh()
    A.config.currentArmourType = "fullplate"
    A.morph("leather")
    expect(cmds()[1]).toBe("remove armour")
    expect(cmds()[2]).toBe("morpharmour armour into leather")
    expect(cmds()[3]).toBe("wear armour")
  end)

  it("the raw files hold the morphing paragon the test relies on", function()
    expect(rawText(RAW07):find("morphing (level 3)", 1, true) ~= nil).toBeTrue()
  end)
end)

os.time = realTime
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
