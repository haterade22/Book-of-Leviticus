-- test_press_echo_gate.lua -- the gate of "a quieter PvP press" (v4.7.702; the maintainer, 2026-12-16: apply it to the
-- whole system, and make sure it cannot be forgotten).
--
-- WHAT IT MEASURES, AND WHY (the maintainer, 2026-12-16): "the screen output is going to grow regardless if we press the
-- key or not, that is how it works". The game's own lines, prompts and other triggers' output grow by themselves, so
-- they are NOT measured. The gate counts ONLY the calls that OUR code makes to cecho, echo, decho, hecho, ataxiaEcho,
-- leviEcho and print DURING a press: those functions are stubbed here and the stub counts. The game state is held
-- unchanged, so presses 2-10 must make 0 such calls. Warnings and errors are excluded and listed in EXCLUDED below.
--
-- For EVERY (class, key) route of the PvP attack aliases (zz, xx, vv, cc, srr, sr) this file runs the REAL alias body
-- and the REAL class dispatcher ten times in an unchanged state, twice: presses 0.15 s apart (a spammed key), and
-- rounds 4 s apart (the balance is back and nothing changed). A line that reports a fault prints on every press and is
-- listed in EXCLUDED with its reason; a route may have a budget above 0 only with a `why`.
--
-- A NEW CLASS OR KEY: add a row to ROUTES. The last test reads the alias files and fails loudly when a
-- `gmcp.Char.Status.class == "X"` branch of a key alias has no row here, or when a script of a route fails to load.
-- One shared Lua state: every global this file replaces is restored at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realIo, realPrint = io, print
local savedContains = table.contains

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LS = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local DEBUG = os.getenv("PRESS_ECHO_DEBUG") ~= nil

local function slurp(p) local f = assert(realIo.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p)
  return assert((loadstring or load)(assert(slurp(p):match("%]%]%-%-\r?\n(.*)$"), "no header: " .. p), "=" .. p))
end
local ALIAS_FILE = {
  zz = "152_First_Attack_(All_Classes).lua",
  vv = "153_Fourth_Attack_(All_Classes).lua",
  sr = "154_Group_(All_Classes).lua",
  xx = "155_Second_Attack_(All_Classes).lua",
  cc = "156_Third_Attack_(All_Classes).lua",
  srr = "157_Scytherus_(All_Classes).lua",
}
local aliasFn = {}
for k, f in pairs(ALIAS_FILE) do aliasFn[k] = body(AL .. f) end

-- The screen: every way a script prints to the player.
local clock = 1764345600.25
local timers, screen, raw = {}, {}, {}
local function say(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  screen[#screen + 1] = table.concat(t, " ")
end
getEpoch = function() return clock end
tempTimer = function(d, fn) timers[#timers + 1] = { d = d, at = clock + (tonumber(d) or 0), fn = fn, live = true }; return #timers end
killTimer = function(id) if timers[id] then timers[id].live = false end end
tempTrigger = function() return 7 end
killTrigger = function() end
-- Event handlers are kept, so a "round" can raise the game's balance-back event (gmcp.Char.Vitals) as the game would.
local handlers = {}
registerAnonymousEventHandler = function(ev, fn)
  handlers[#handlers + 1] = { ev = ev, fn = type(fn) == "function" and fn or nil, live = true }
  return #handlers
end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].live = false end end
raiseEvent = function() end
local function raiseGame(ev)
  for _, h in ipairs(handlers) do
    if h.live and h.ev == ev and h.fn then pcall(h.fn, ev) end
  end
end
getMudletHomeDir = function() return "/home/levi" end
ataxiaEcho, cecho, echo, decho, hecho, leviEcho = say, say, say, say, say, function(_, m) say(m) end
print = say
expandAlias = function(a) raw[#raw + 1] = "ALIAS " .. tostring(a) end
deleteFull, deleteLine = function() end, function() end
sendGMCP = function() end
ataxiaVersion = "test"
lfs = nil
ataxia_saveSettings = function() end
table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
string.starts = string.starts or function(s, p) return s:sub(1, #p) == p end
io = setmetatable({
  open = function() return { write = function() end, close = function() end, read = function() return nil end } end,
  exists = function() return false end,
}, { __index = realIo })

-- The target's afflictions: haveAff / V3 probability / tAffs all read this table.
local HELD = {}
haveAff = function(a) return HELD[a] and true or false end
haveAffV3 = haveAff
getAffProbabilityV3 = function(a) return HELD[a] and (type(HELD[a]) == "number" and HELD[a] or 1) or 0 end
getStateProbabilityV3 = function() return 0 end
isAffCertainV3 = function(a) return HELD[a] and true or false end
checkAffList = function(list, n)
  local c = 0
  for _, a in ipairs(list) do if HELD[a] then c = c + 1 end end
  return c >= n
end
getLockingAffliction = function() return nil end
checkTargetLocks = function() end
affed = function(a) return ataxia.afflictions[a] end
canBals = function() return true end

ataxia = { settings = { separator = ";", use = {} }, vitals = { hpp = 90, mp = 4000, maxmp = 5000 }, afflictions = {},
  defences = {}, denizensHere = {}, parrying = {}, playersHere = { "Bob" } }
ataxiaTemp = {}
tAffs = {}
tBals = tBals or { tree = true, focus = true, plant = true, salve = true, timers = {}, passive = true } -- basher/001
Algedonic = Algedonic or {}
lb = {}
target = "Bob"
gmcp = { Char = { Status = { class = "Magi" }, Vitals = { eq = "1", bal = "1" } }, Room = { Info = { num = 1 } } }

ataxiaTables = ataxiaTables or {}
ataxiaTables.limbData = ataxiaTables.limbData or {}
ataxiaTables.limbData.dwcSlash = 12
ataxiaTables.limbData.bardRapier = 20

local loadErrors = {}
local function load(path)
  local ok, err = pcall(dofile, path)
  if not ok then loadErrors[#loadErrors + 1] = path .. ": " .. tostring(err) end
  return ok
end

load(SCR .. "misc_scripts/034_Decision_Log.lua")
load(SCR .. "ataxia/003_Queueing_Related.lua")
load(SCR .. "can(x)/001_Various__can_do__stuff.lua")
load(SCR .. "can(x)/003_Lock_breakers.lua")
local combatQueueReal = combatQueue
load(SCR .. "self_limb_tracking/002_Track_The_Damage.lua")
magi = nil
load(LS .. "mage/004_Magi_Offense.lua")
load(SCR .. "monk/004_Kai_And_Kata.lua")
load(LS .. "tekura/001_Tekura_Offense.lua")
load(LS .. "tekura/002_Tekura_6Limb_Offense.lua")
load(LS .. "blademaster/005_CC_BM_Ice.lua")
load(LS .. "psion/001_Levi_Psion_Logic.lua")
load(LS .. "psion/002_Psion_Group.lua")
load(LS .. "dwc/001_Infernal_DWC_Vivisect.lua")
load(LS .. "dwc/002_Infernal_DWC_Vivisect_2L.lua")
load(LS .. "dwc/002_Infernal_Group_Lock.lua")
load(SCR .. "class_things/008_Bisect_Threshold.lua") -- the Infernal asks its health reading (issue #179)
load(LS .. "dwb_runie/001_DWB_Runie_Logic.lua")
load(LS .. "rw_2h/001_RW_2H_Logic.lua")
load(LS .. "bard/001_LeviBard.lua")
load(LS .. "bard/002_Bard_Group.lua")
pariah = nil
load(SCR .. "ataxia/007_Pariah_things.lua")
load(LS .. "pariah/001_Pariah_Logic.lua")
load(LS .. "pariah/002_Pariah_Group.lua")
load(LS .. "apostate/015_CC_Apostate.lua")
-- The Apostate opener (pentagram and nightmare, phase 2) sends its own two rounds first; its echoes and bounds are
-- tested in test_apostate_phase2_2026_12_17.lua. Here the presses are the curse rounds.
apostate.config.opener = false
-- These presses run with no run line at all, so after 6 s the lapse would say once that queue lines are off (a real,
-- one-time notice, tested in test_apostate_phase2_2026_12_17.lua). This file is about the per-press echo budget.
apostate.LAPSE_S, apostate.LAPSE_MAX = 1e9, 1e9
load(LS .. "depthswalker/015_CC_Depthswalker.lua")
load(LS .. "depthswalker/016_DW_Group.lua")
load(LS .. "shaman/028_Shaman_Offense.lua")
load(SCR .. "class_things/006_Alchemist_Group.lua")
-- Wave B3: the Alchemist lock round (007) on the group truelock engine (012). The engine is put in place only for the
-- Alchemist routes (alchemistEngine, their setup): fresh() clears it, so every other route presses as it did before (they
-- ran without the engine here, and with it Serpent and Shaman print the engine's once-a-rest notice on press 4).
load(SCR .. "class_things/007_Alchemist_Lock.lua")
load(SCR .. "ataxia/012_Group_Lock_Engine.lua")
local GROUP_ENGINE = ataxiaGroupLock
ataxiaGroupLock = nil
local function alchemistEngine() ataxiaGroupLock = GROUP_ENGINE end
load(LS .. "dwc/003_Runewarden_Group_Lock.lua")
load(LS .. "dwc_runie/007_Runewarden_Dual_Cutting_Group.lua")
load(SCR .. "017_Affliction_Management.lua")
load(SCR .. "affliction_tracking_core/007_Branching_State_Tracker.lua")
load(SCR .. "affliction_tracking_core/008_V3_Integration.lua")
load(LS .. "algedonic_defense_1.0/001_Anti_Priorities.lua")
load(LS .. "serpent/002_Serpent_Offense.lua")
load(LS .. "dwc_runie/008_Runewarden_SnB_Decision.lua")
load(SCR .. "misc_scripts/038_Own_Items.lua")
load(LS .. "shikudo/006_CC_Shikudo_Dispatch.lua")
load(LS .. "shikudo/007_CC_Shikudo_Lock.lua")
load(LS .. "shikudo/011_Shikudo_Telepathy.lua")
load(LS .. "shikudo/013_Shikudo_Group_Damage.lua")

ataxia.getWeapon = ataxia.getWeapon or function(slot) return slot end

local function fire(d)
  for _, t in ipairs(timers) do
    if t.live and (d == nil or t.d == d) then t.live = false; t.fn() end
  end
end

local function loadWrapper()
  ataxia_sendWrapped, ataxia_rawSend = nil, nil
  ataxia_proneShieldFilter, ataxia_roundDeliver = nil, nil
  send = function(c) raw[#raw + 1] = tostring(c); return "raw-ret" end
  dofile(SCR .. "misc_scripts/031_Traits.lua")
  ataxiaTemp.traitGateSaid = true
end

local function fresh(class, knight)
  clock = clock + 100
  timers, screen, raw = {}, {}, {}
  ataxiaTemp = {}
  ataxiaGroupLock = nil
  ataxia.settings = { separator = ";", use = {} }
  ataxia.vitals = { hpp = 90, mp = 4000, maxmp = 5000, knight = knight }
  ataxia.afflictions, ataxia.defences, ataxia.parrying = {}, {}, {}
  ataxia.playersHere = { "Bob" }
  ataxia.denizensHere = {}
  ataxiagui = nil
  HELD, tAffs, lb = {}, {}, {}
  target = "Bob"
  gmcp.Char.Status.class = class
  gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
  tdeliverance, havebomb, jestercheese, myaeon, preventriftlock, stoplatency = nil, nil, nil, nil, nil, nil
  tChaseTimer, targetIshere, dir_left, engaged = nil, true, nil, true
  reboundHold = nil
  magi.resonance = { air = 0, fire = 0, water = 0, earth = 0 }
  get_resonance = nil
  combatQueue = combatQueueReal
  -- Flags an earlier route left behind (state outlives a route; a real fight starts from the game's lines).
  if dwbRunie and dwbRunie.state then dwbRunie.state.atkCooldown, dwbRunie.state.atkTimer = false, nil end
  if rw2h and rw2h.state then rw2h.state.awaiting = false end
  if blademaster and blademaster.state then blademaster.state.attackInFlight, blademaster.state.lastEchoTime = false, nil end
  if infernalDWC and infernalDWC.state then infernalDWC.state.attackInFlight = false end
  loadWrapper()
end

-- ROUTES: one row per (key, class, knight, extra setup). `budget` = lines allowed on each of presses 2-10 (default 0).
-- `why` is required for a budget above 0.
local ROUTES = {}
local function route(key, class, knight, setup, budget, why)
  local row = { key = key, class = class, knight = knight, setup = setup, budget = budget or 0, why = why }
  ROUTES[#ROUTES + 1] = row
  return row
end

-- A press. Time passes and the timers that are DUE run (a 0.3 s anti-spam timer runs between rounds, not between spammed
-- presses). In a ROUND (4 s apart: the balance is back, the game's lines have cleared the in-flight flags) the game's
-- balance-back event is raised too, counted with the press, so a held route attacks again as it does in a fight.
local function pressOnce(r, dt, round)
  clock = clock + (dt or tonumber(os.getenv("PRESS_DT")) or 0.15)
  -- Whatever the due timers and the balance event print belongs to this press: it is counted.
  screen = {}
  if r.between then r.between() end
  for _, t in ipairs(timers) do
    if t.live and t.at <= clock then t.live = false; t.fn() end
  end
  if round then
    gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
    ataxia.vitals.bal, ataxia.vitals.eq = true, true
    raiseGame("gmcp.Char.Vitals")
  end
  local ok, err = pcall(aliasFn[r.key])
  -- The game's answer to what the press asked (PERCEIVE), as its lines would arrive after the press.
  if ok and r.after then ok, err = pcall(r.after) end
  fire(0)
  return ok, err
end

-- Press 10 times; return the screen lines of each press, and how many commands each press sent.
local function runRoute(r, dt)
  fresh(r.class, r.knight)
  if r.setup then r.setup() end
  local per, sent = {}, {}
  local round = (dt or 0) >= 1
  for i = 1, 10 do
    local n0 = 0
    for _, l in ipairs(raw) do if not l:find("^ALIAS ") then n0 = n0 + 1 end end
    local ok, err = pressOnce(r, dt, round)
    if not ok then screen[#screen + 1] = "THROW: " .. tostring(err) end
    per[i] = screen
    local n1 = 0
    for _, l in ipairs(raw) do if not l:find("^ALIAS ") then n1 = n1 + 1 end end
    sent[i] = n1 - n0
  end
  return per, sent
end

local function stance() ataxia.vitals.stance = true end
local function form() ataxia.vitals.stance = false; ataxia.vitals.form = "Rebounding" end

-- zz
route("zz", "Monk", nil, stance).sub = "stance"
route("zz", "Monk", nil, form).sub = "form"
route("zz", "Runewarden", "Dual Blunt")
-- The game's PERCEIVE answer arrives between rounds (the harness has no game): clear the wait as the answer line would.
local function perceived()
  -- The answer's closing prompt: the real completion path (rw2h.onPerceiveDone) runs the decision.
  if rw2h.state.awaiting then rw2h.onPerceiveDone() end
end
-- Two Handed: a press sends PERCEIVE and the answer (after the press) runs the decision; both are in the press.
local function twoHanded(row) row.after = perceived end
twoHanded(route("zz", "Runewarden", "Two Handed"))
route("zz", "Infernal", "Dual Cutting")
route("zz", "Depthswalker")
route("zz", "Blademaster")
route("zz", "Apostate")
route("zz", "Serpent")
-- Shaman (wave B2): a weave is answered by the game's charge line (shaman/011, 012), which this harness never prints. With
-- no charge every round weaves, and after WEAVE_LAPSE s the weave's bound says once that no charge line came: a true
-- alarm here, not spam. So the Shaman routes start woven, as a fight does after its first weave (the bound and its
-- echo: test_shaman_wave_b2.lua).
local function shamanWoven() curseCharge = 16 end
route("zz", "Shaman", nil, shamanWoven)
route("zz", "Magi")
route("zz", "Alchemist", nil, alchemistEngine)
route("zz", "Psion")
route("zz", "Bard")
route("zz", "Pariah")
-- xx
route("xx", "Monk", nil, stance).sub = "stance"
route("xx", "Monk", nil, form).sub = "form"
route("xx", "Blademaster")
route("xx", "Runewarden", "Dual Blunt")
route("xx", "Depthswalker")
route("xx", "Infernal", "Dual Cutting")
route("xx", "Apostate")
route("xx", "Serpent")
route("xx", "Magi")
route("xx", "Psion")
route("xx", "Bard")
-- vv
route("vv", "Apostate")
route("vv", "Serpent")
route("vv", "Monk", nil, stance).sub = "stance"
route("vv", "Monk", nil, form).sub = "form"
route("vv", "Blademaster")
route("vv", "Runewarden", "Dual Blunt")
route("vv", "Magi")
route("vv", "Psion")
-- cc
route("cc", "Runewarden", "Dual Blunt")
route("cc", "Depthswalker")
route("cc", "Magi")
-- srr
route("srr", "Serpent")
route("srr", "Magi")
-- sr
route("sr", "Apostate")
route("sr", "Monk", nil, stance).sub = "stance"
route("sr", "Monk", nil, form).sub = "form"
route("sr", "Serpent")
route("sr", "Blademaster")
route("sr", "Runewarden", "Dual Blunt")
twoHanded(route("sr", "Runewarden", "Two Handed"))
route("sr", "Infernal", "Dual Cutting")
route("sr", "Shaman", nil, shamanWoven)
route("sr", "Alchemist", nil, alchemistEngine)
route("sr", "Psion")
route("sr", "Depthswalker")
route("sr", "Bard")
route("sr", "Pariah")
route("sr", "Runewarden", "Dual Cutting")
route("sr", "Runewarden", "Sword and Shield")
route("sr", "Magi")

-- WARNINGS AND ERRORS are not counted: a line that says something went wrong prints on every press, by design. Each
-- pattern below is such a line (plain text, matched with find(..., 1, true)), and each is listed with its reason.
-- Decided: Psion `[EXCISE!]` / `[LOW MANA]` are warnings (printed on every press while the mana is low). Tekura `PARRY:` is
-- NOT a warning: it is part of the status block, which reprints when the parried limb changes, so it is counted.
-- An ACTION line announces the attack that WAS sent ("You: Magma -> Bob"); it follows the send, so it is not a status line.
local EXCLUDED = {
  "No target set", "AEON - skipping", "is not loaded", "Group round held", "prone-shield hold",
  -- The Runewarden's faults (dwc_runie/007), each by its text: "group holds" alone also let a hold for lost balance through.
  "group holds: no target set", "group holds: class is", "group holds: requires", "group holds: in aeon",
  "group holds: a round command contains a separator", "group holds: required weapon",
  "spent no balance", "no round for", "RAZING SHIELD", "[EXCISE!]", "[LOW MANA]", "no PERCEIVE answer",
}
local ACTION = { "You: " }
local function counted(lines)
  local n, out = 0, {}
  for _, l in ipairs(lines) do
    local skip = false
    for _, pat in ipairs(EXCLUDED) do if l:find(pat, 1, true) then skip = true end end
    for _, pat in ipairs(ACTION) do if l:find(pat, 1, true) then skip = true end end
    if not skip then n = n + 1; out[#out + 1] = l end
  end
  return n, out
end

local function label(r) return r.key .. " " .. r.class .. (r.knight and (" " .. r.knight) or "") end

if DEBUG then
  realPrint("loadErrors: " .. #loadErrors)
  for _, e in ipairs(loadErrors) do realPrint("  " .. e) end
  for _, r in ipairs(ROUTES) do
    local per = runRoute(r)
    local c = {}
    for i = 1, 10 do c[i] = (counted(per[i])) end
    realPrint("== " .. label(r) .. ": " .. table.concat(c, ","))
    local _, lines = counted(per[2])
    for _, l in ipairs(lines) do realPrint("     2| " .. (l:gsub("\n", "\\n"))) end
  end
end

describe("press echo gate: the whole system (v4.7.702)", function()
  it("every class script of the routes loaded", function()
    expect(#loadErrors).toBe(0)
  end)

  for _, r in ipairs(ROUTES) do
    it(label(r) .. ": presses 2-10 of an unchanged state print nothing of ours", function()
      local per, sent = runRoute(r)
      if not r.nosend and sent[1] == 0 then
        error(label(r) .. " press 1 sent no command, so the gate tested nothing", 0)
      end
      for i = 1, 10 do
        for _, l in ipairs(per[i]) do
          expect(l:find("THROW:", 1, true)).toBeNil()
        end
      end
      for i = 2, 10 do
        local n, lines = counted(per[i])
        if n > r.budget then
          error(label(r) .. " press " .. i .. " printed " .. n .. " line(s) (budget " .. r.budget .. "), first: "
            .. tostring(lines[1]), 0)
        end
      end
    end)

    it(label(r) .. ": a new round every 4 s (balance back, state unchanged) prints nothing of ours either", function()
      local per, sent = runRoute(r, 4)
      -- A route that never sends proves nothing: its status lines are not printed because the round is held.
      if not r.nosend then
        for i = 1, 10 do
          if sent[i] == 0 then
            local why = ""
            if ataxiaWhy and ataxiaWhy._records then
              local rec = ataxiaWhy._records(nil, 1)[1]
              why = rec and (" last hold: " .. tostring(rec.hold or rec.dropped or "none")) or ""
            end
            error(label(r) .. " round " .. i .. " sent no command, so the gate tested nothing." .. why, 0)
          end
        end
      end
      for i = 2, 10 do
        local n, lines = counted(per[i])
        if n > r.budget then
          error(label(r) .. " round " .. i .. " printed " .. n .. " line(s), first: " .. tostring(lines[1]), 0)
        end
      end
    end)
  end

  -- THE LEAVE KEY'S HOLD (misc_scripts/055, the review of 2026-12-18) against the real round of every route, in raw
  -- delivery (loadWrapper takes the round shim out): the pieces that a round may still send while an order waits.
  local HARMLESS = { stand = true, parry = true, g = true, pt = true, curing = true, setalias = true }
  for _, r in ipairs(ROUTES) do
    it(label(r) .. ": while `pvpleave` waits the key builds no round; one that comes anyway sends no attack and no clear", function()
      fresh(r.class, r.knight)
      if r.setup then r.setup() end
      local S, L, B = ataxiaFightState, ataxiaLeave, ataxiaBasher
      ataxiaBasher = nil -- an earlier test file can leave it hunting, and then the key refuses
      ataxiaFightState, ataxiaLeave = nil, nil
      dofile(SCR .. "misc_scripts/054_Fight_State.lua")
      dofile(SCR .. "misc_scripts/055_Leave.lua")
      gmcp.Room.Info = { num = 1, exits = { n = 2 } }
      ataxiaLeave.press()
      expect(ataxia_leaving()).toBeTrue()
      raw = {}
      expect((pcall(aliasFn[r.key]))).toBeTrue()
      expect(#raw).toBe(0)
      -- The backstop: the same key with the gate away, and the dispatchers' lines as they would leave without the hold.
      local gate, filter, built = ataxia_pvpPress, ataxiaLeave.filter, 0
      ataxia_pvpPress = function() return false end
      ataxiaLeave.filter = function(c) built = built + 1; return filter(c) end
      local ok, err = pcall(aliasFn[r.key])
      if ok and r.after then r.after() end
      ataxia_pvpPress = gate
      if not ok then error(err, 0) end
      expect(built > 0).toBeTrue() -- the round was built: the filter had something to hold
      for _, line in ipairs(raw) do
        for piece in line:gmatch("[^;]+") do
          local low = piece:lower():gsub("^%s+", "")
          if low:find("^queue addclear") or low:find("^queue prepend") or low:find("^cq") or low:find("^clearqueue") then
            error("a clear went out: " .. line, 0)
          end
          local word = low:gsub("^queue add %S+ ", ""):match("^%S+")
          if not HARMLESS[word] or (low:find("bob", 1, true) and word ~= "pt") then error("an attack went out: " .. line, 0) end
        end
      end
      expect(ataxia_leaving()).toBeTrue()
      ataxiaFightState, ataxiaLeave, ataxia_leaving, ataxiaBasher = S, L, nil, B
      gmcp.Room.Info = { num = 1 }
    end)
  end

  it("ataxia_echoOnChange: a change prints, the same text does not, `full` and `force` always do, 60 s later again", function()
    fresh("Magi")
    local n = 0
    local function f() n = n + 1 end
    ataxia_echoOnChange("t:a", "x", f); ataxia_echoOnChange("t:a", "x", f)
    expect(n).toBe(1)
    ataxia_echoOnChange("t:a", "y", f)
    expect(n).toBe(2)
    ataxia_echoOnChange("t:a", "y", f, true)
    expect(n).toBe(3)
    clock = clock + 61
    ataxia_echoOnChange("t:a", "y", f)
    expect(n).toBe(4)
    ataxia.settings.pvpEcho = "full"
    ataxia_echoOnChange("t:a", "y", f); ataxia_echoOnChange("t:a", "y", f)
    expect(n).toBe(6)
  end)

  it("Two Handed reaches its decision on every press, prints it once, then stays quiet", function()
    local row
    for _, r in ipairs(ROUTES) do if r.key == "zz" and r.knight == "Two Handed" then row = r end end
    local per, sent = runRoute(row)
    local function decisions(lines)
      local n = 0
      for _, l in ipairs(lines) do if l:find("| SF ", 1, true) then n = n + 1 end end
      return n
    end
    expect(decisions(per[1])).toBe(1)
    for i = 2, 10 do expect(decisions(per[i])).toBe(0) end
    -- each press sent PERCEIVE and the decision's round
    for i = 1, 10 do expect(sent[i] >= 2).toBeTrue() end
  end)

  it("a new target prints the first line again (the memory is per target)", function()
    fresh("Magi")
    local n = 0
    local function f() n = n + 1 end
    target = "Bob"
    ataxia_echoOnChange("t:tar", "x", f); ataxia_echoOnChange("t:tar", "x", f)
    expect(n).toBe(1)
    target = "Carl"
    ataxia_echoOnChange("t:tar", "x", f)
    expect(n).toBe(2)
    -- and through a block
    local m = 0
    target = "Bob"
    local function blk() cecho("s"); m = m + 1 end
    screen = {}
    ataxia_echoBlock("t:tarb", blk); ataxia_echoBlock("t:tarb", blk)
    expect(#screen).toBe(1)
    target = "Carl"
    ataxia_echoBlock("t:tarb", blk)
    expect(#screen).toBe(2)
    target = "Bob"
  end)

  it("Psion mana warnings print on EVERY press while the mana is low, outside the quieted line", function()
    fresh("Psion")
    pm = 20
    local per = runRoute({ key = "zz", class = "Psion" })
    pm = 100
    for i = 1, 10 do
      local warn = 0
      for _, l in ipairs(per[i]) do if l:find("[EXCISE!]", 1, true) then warn = warn + 1 end end
      expect(warn).toBe(1)
    end
  end)

  it("ataxia_echoBlock: the block prints once, then only when its text changes, and returns what the block returns", function()
    fresh("Magi")
    local v = "a"
    local function blk() cecho("one "); echo(v); return "ret" end
    screen = {}
    expect(ataxia_echoBlock("t:b", blk)).toBe("ret")
    expect(#screen).toBe(2)
    screen = {}
    ataxia_echoBlock("t:b", blk)
    expect(#screen).toBe(0)
    v = "b"
    ataxia_echoBlock("t:b", blk)
    expect(#screen).toBe(2)
    local before = cecho
    local ok = pcall(ataxia_echoBlock, "t:c", function() error("boom") end)
    expect(ok).toBeFalse()
    expect(cecho == before).toBeTrue()
  end)

  it("a route with a budget above 0 says why", function()
    for _, r in ipairs(ROUTES) do
      if r.budget > 0 then expect(r.why ~= nil).toBeTrue() end
    end
  end)

  -- The alias files, read by a listing that works on Windows (`dir`) and elsewhere (`find`). An empty listing FAILS.
  local function listLua(dir)
    local out = {}
    local windows = package.config:sub(1, 1) == "\\"
    local cmds = windows
      and { 'dir /b /s "' .. dir:gsub("/", "\\") .. '*.lua" 2>nul', 'find "' .. dir .. '" -name "*.lua" 2>/dev/null' }
      or { 'find "' .. dir .. '" -name "*.lua" 2>/dev/null', 'ls -R "' .. dir .. '" 2>/dev/null' }
    for _, cmd in ipairs(cmds) do
      local p = realIo.popen(cmd)
      if p then
        for f in p:lines() do if f:find("%.lua%s*$") then out[#out + 1] = (f:gsub("%s+$", "")) end end
        p:close()
      end
      if #out > 0 then return out end
    end
    return out
  end

  it("the alias listing finds the attack aliases (an empty listing is a failure, not a pass)", function()
    local files = listLua("src_new/aliases/")
    expect(#files > 100).toBeTrue()
    local found = 0
    for _, f in ipairs(files) do if f:find("First_Attack", 1, true) then found = found + 1 end end
    expect(found).toBe(1)
  end)

  it("every (key, class, knight) branch of the attack aliases has a row in ROUTES", function()
    local have, haveSub = {}, {}
    for _, r in ipairs(ROUTES) do
      have[r.key .. "|" .. r.class .. "|" .. (r.knight or "")] = true
      if r.sub then haveSub[r.key .. "|" .. r.sub] = true end
    end
    local missing = {}
    local function need(k) missing[#missing + 1] = k end
    for key, file in pairs(ALIAS_FILE) do
      local text = slurp(AL .. file)
      -- A class or knight read into a local first, then compared.
      local classVars, knightVars = { ["gmcp.Char.Status.class"] = true }, { ["ataxia.vitals.knight"] = true }
      for v in text:gmatch("local%s+([%w_]+)%s*=%s*gmcp%.Char%.Status%.class") do classVars[v] = true end
      for v in text:gmatch("local%s+([%w_]+)%s*=%s*ataxia%.vitals%.knight") do knightVars[v] = true end
      for line in text:gmatch("[^\r\n]+") do
        if line:match("^%s*if%s") or line:match("^%s*elseif%s") then
          local class
          for var in pairs(classVars) do
            local c = line:match("%f[%w_.]" .. var:gsub("%.", "%%.") .. '%s*==%s*"([%w]+)"')
            if c then class = c end
          end
          if class then
            local knight
            for var in pairs(knightVars) do
              local k = line:match("%f[%w_.]" .. var:gsub("%.", "%%.") .. '%s*==%s*"([^"]+)"')
              if k then knight = k end
            end
            if not have[key .. "|" .. class .. "|" .. (knight or "")] then
              need(key .. " " .. class .. (knight and (" " .. knight) or ""))
            end
          end
        end
      end
      -- The Monk's two forms (Tekura stance, Shikudo form) are sub-branches of one class line.
      if text:find("vitals.stance", 1, true) then
        if not haveSub[key .. "|stance"] then need(key .. " Monk (Tekura stance)") end
        if not haveSub[key .. "|form"] then need(key .. " Monk (Shikudo form)") end
      end
    end
    table.sort(missing)
    if #missing > 0 then
      error("attack alias branch(es) with no row in test_press_echo_gate.lua ROUTES: " .. table.concat(missing, "; "), 0)
    end
  end)

  it("every alias folder: each alias that opens a press (ataxia_pvpPress) is a key of this file", function()
    local known = {}
    for k in pairs(ALIAS_FILE) do known[k] = true end
    local unknown = {}
    for _, f in ipairs(listLua("src_new/aliases/")) do
      for k in slurp(f):gmatch('ataxia_pvpPress%("(%w+)"%)') do
        if not known[k] then unknown[#unknown + 1] = k .. " in " .. f end
      end
    end
    if #unknown > 0 then error("an alias opens a press for a key with no ALIAS_FILE entry: " .. table.concat(unknown, "; "), 0) end
  end)
end)

io = realIo
print = realPrint
table.contains = savedContains
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
