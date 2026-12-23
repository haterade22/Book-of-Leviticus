--- test_magi_wave_2026_12_17.lua -- the Magi wave of 2026-12-17 (Tabethys's logs and Tabs's rules, via the maintainer)
--
-- 1. The leash (mage/004 leashPick): a target that left our room gets STAFFCAST HORRIPILATION (the Glacial waterbond).
-- 4. Thrown off the mount in a fight: STAND, then VAULT (basher/013 ataxia_thrownRemount, trigger 736).
-- 5/6. Tabs's curing rules against a Magi (algedonic 001 Algedonic.magiTabsRules): burning over frozen only while
--      conflagrated; focus with fulminated only while anorexia or stupidity stands; given back on every path.
-- The REAL scripts and trigger files run here. Every global this file changes is restored at the end.

local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIGS = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local NAME = "Belaziel"
local now, sent, echoes, handlers = 5000, {}, {}, {}

local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return (s:gsub("\r\n", "\n")) end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\n(.*)$"), "=" .. p)) end
local function row(file, text)
  local m = TL.captures(TL.patterns(TRIGS .. file), text)
  if not m then return false end
  line, matches = text, m
  body(TRIGS .. file)()
  return true
end
local function fire(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

local ok, err = pcall(function()

-- ---------------------------------------------------------------------------------------------------------------
-- The offense
-- ---------------------------------------------------------------------------------------------------------------
magi = nil
for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "tAffsV2", "tAffStacksV2" }) do _G[k] = nil end
ataxia = { afflictions = {}, settings = { roundDelivery = { magi = "raw" } }, vitals = {} }
ataxiaTemp, tAffs, affTimers = {}, {}, {}
ataxiaBasher = { enabled = false }
target, partyrelay, targetHealth, php, ataxiaWhy, vibes_inRoom, targetIshere, twaterbond = NAME, true, nil, nil, nil, {}, nil, nil
gmcp = { Char = { Status = { class = "Magi" }, Vitals = { bal = "1", eq = "1", charstats = {} } }, Room = {} }
getEpoch = function() return now end
send = function(c) sent[#sent + 1] = c end
cecho = function(s) echoes[#echoes + 1] = s end
echo, ataxiaEcho, decho = cecho, cecho, cecho
raiseEvent, checkTargetLocks = function() end, function() end
registerAnonymousEventHandler = function(event, fn)
  handlers[event] = handlers[event] or {}
  table.insert(handlers[event], fn)
  return #handlers[event]
end
killAnonymousEventHandler = function() end
tempTimer = function() return 1 end
killTimer = function() end
for _, f in ipairs({ "ataxia/017_Affliction_Management.lua",
  "ataxia/affliction_tracking_core/007_Branching_State_Tracker.lua",
  "ataxia/affliction_tracking_core/008_V3_Integration.lua",
  "ataxia/014_Balance_Timers.lua",
  "levi_scripts/mage/001_Resonance.lua", "levi_scripts/mage/004_Magi_Offense.lua" }) do dofile(LEVI .. f) end
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
ataxia_partyCallAllowed = function() return false end
ataxia_isCalledAff = function() return false end
get_resonance = nil

local function affs(list)
  tAffs = {}
  resetStatesV3()
  for _, a in ipairs(list or {}) do
    if a == "frozen" then applyAffV3("shivering") end
    tAffs[a] = true
    applyAffV3(a)
  end
end
local function world(o)
  now = now + 100
  target, sent, echoes, targetIshere, twaterbond = NAME, {}, {}, o.here, nil
  magi.offense.reset()
  local st = magi.offense.state
  st.sentAt, st.mode, st.scalded, st.conflagrated = nil, o.mode or "adaptive", false, false
  ataxiaTemp = {}
  targetHealth, php = o.hp, nil
  if o.hp then ataxiaTemp.lastAssess, ataxiaTemp.lastAssessWho, ataxiaTemp.lastAssessAt = o.hp, NAME, now end
  magi.resonance = { air = 0, earth = 0, fire = 0, water = 0 }
  for k, v in pairs(o.reso or {}) do magi.resonance[k] = v end
  affs(o.affs)
end
local function press()
  sent = {}
  magi.offense.state.sentAt = nil
  magi.offense.dispatch()
  return sent[#sent] and (sent[#sent]:match("freestand (.-);?:?:?assess") or sent[#sent]):gsub(" at " .. NAME, "") or nil
end
-- gmcp tells us a player left the room (the real handler of 004).
local function left(who)
  gmcp.Room.RemovePlayer = who
  if who == target then targetIshere = false end   -- update_stuff/001's own handler of the same event
  fire("gmcp.Room.RemovePlayer")
end

describe("the leash: a target that leaves gets the Glacial waterbond", function()
  it("never before the target has left our room (a duel that stays is unchanged)", function()
    world({ hp = 40 })
    expect(press()).toBe("cast magma")
  end)

  -- Break-back: the pickSpell hook removed, or the RemovePlayer handler gone: magma here.
  it("after the target left and came back: horripilation, in xx, cc, vv and sr", function()
    for _, mode in ipairs({ "adaptive", "lock", "water", "group", "fire" }) do
      world({ mode = mode, hp = 40 })
      left(NAME)
      targetIshere = true
      expect(press()).toBe("staffcast horripilation")
    end
  end)

  it("someone else leaving is no leave of our target", function()
    world({ hp = 40 })
    left("Ilsevar")
    expect(press()).toBe("cast magma")
  end)

  it("not in ww: the simulator showed it costs the route kills", function()
    world({ mode = "waterroute", hp = 40 })
    left(NAME)
    expect(press()).toBe("cast magma")
  end)

  it("not while gmcp says the target is gone, not while bound, not over the 55% line", function()
    world({ hp = 40 })
    left(NAME)
    expect(press()).toBe("cast magma")              -- targetIshere false: he is not here to bind
    world({ hp = 40, affs = { "waterbond" } })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast magma")
    world({ hp = 40 })
    left(NAME); targetIshere = true; twaterbond = true
    expect(press()).toBe("cast magma")
    world({ hp = 70 })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast magma")
    world({})                                       -- no reading of this target: the leash
    left(NAME); targetIshere = true
    expect(press()).toBe("staffcast horripilation")
  end)

  it("a kill that is ready goes first: destroy, the frozen finisher", function()
    world({ hp = 30, affs = { "burning" } })
    magi.offense.state.conflagrated = true
    left(NAME); targetIshere = true
    expect(press()).toBe("cast destroy")
    world({ mode = "lock", hp = 40, affs = { "frozen" }, reso = { water = 2, air = 2 } })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast glaciate")
  end)

  it("two horripilations with no bond: the leash rests on this target, and says why once", function()
    local STAFF = TRIGS .. "magi_offense_tracking/013_Staffcast_Freeze.lua"
    local CAST = "You point a bloodsteel staff at " .. NAME .. " and he screams in pain as his skin begins to freeze and crack."
    local function cast() line, matches = CAST, { CAST, NAME }; body(STAFF)() end
    world({ hp = 40 })
    left(NAME); targetIshere = true
    expect(press()).toBe("staffcast horripilation")
    cast()
    now = now + 2
    expect(press()).toBe("staffcast horripilation")
    cast()
    now = now + 2
    expect(press()).toBe("cast magma")
    expect(table.concat(echoes, "\n")).toContain("Glacial crystal")
    -- A bond seen starts the count again (staffcast/002 writes waterbond in V3).
    affs({ "waterbond" })
    now = now + 2
    press()
    affs({})
    now = now + 2
    expect(press()).toBe("staffcast horripilation")
  end)

  it("the leave is forgotten after leashMemory, a new target starts clean, and mm leash off turns it off", function()
    world({ hp = 40 })
    left(NAME); targetIshere = true
    now = now + magi.offense.config.leashMemory + 1
    expect(press()).toBe("cast magma")
    world({ hp = 40 })
    left(NAME); targetIshere = true
    fire("changed target")
    expect(magi.offense.state.leftWho).toBeNil()
    magi.offense.config.leash = false
    world({ hp = 40 })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast magma")
    magi.offense.config.leash = true
  end)

  -- Review 735 C1. Break-back: leashKill without the mode's waiting kills, or the leash ahead of the group piece.
  it("a kill that waits for this round goes first: the destroy probe, convergence, the freeze window, the torso kill", function()
    -- adaptive, conflagrated, no reading: the probe is due
    world({ affs = { "burning" } })
    magi.offense.state.conflagrated = true
    left(NAME); targetIshere = true
    expect(press()).toBe("cast destroy")
    -- adaptive, convergence ready
    local cr = magi.offense.convergeReady
    magi.offense.convergeReady = function() return true end
    world({ hp = 40, reso = { air = 2, earth = 2, fire = 2, water = 2 } })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast convergence")
    magi.offense.convergeReady = cr
    -- vv in the salve window
    local fw = magi.offense.freezeWindow
    magi.offense.freezeWindow = function() return true, "test" end
    world({ mode = "water", hp = 40 })
    left(NAME); targetIshere = true
    expect(press() ~= "staffcast horripilation").toBeTrue()
    magi.offense.freezeWindow = fw
    -- cc, earth 3 and a torso not cured
    local tk = magi.offense.torsoKillOk
    magi.offense.torsoKillOk = function() return true, "test" end
    world({ mode = "lock", hp = 40, reso = { earth = 3 } })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast emanation earth")
    magi.offense.torsoKillOk = tk
  end)

  it("sr: the truelock piece goes before the leash; the leash takes only the damage round", function()
    local G0, M0 = ataxiaGroupLock, magiGroupLock
    local picks = { { kind = "piece", aff = "paralysis", entry = { cmd = "fulminate", why = "test" }, covers = { "paralysis" } } }
    ataxiaGroupLock = { view = function() return {} end, choose = function() return { picks = picks, prefer = "lock", level = "test" } end }
    magiGroupLock = { spec = function() return {} end, command = function(e, t) return "cast " .. e.cmd .. " at " .. t end }
    world({ mode = "group", hp = 40 })
    left(NAME); targetIshere = true
    expect(press()).toBe("cast fulminate")
    picks = {}
    expect(press()).toBe("staffcast horripilation")
    ataxiaGroupLock, magiGroupLock = G0, M0
  end)

  -- Review 735 C3. Break-back: the count on the round's pick (selectSpell): the third press rests.
  it("the tries count our horripilation's game line, not the rounds we pick", function()
    local STAFF = TRIGS .. "magi_offense_tracking/013_Staffcast_Freeze.lua"
    local CAST = "You point a bloodsteel staff at " .. NAME .. " and he screams in pain as his skin begins to freeze and crack."
    world({ hp = 40 })
    left(NAME); targetIshere = true
    for _ = 1, 3 do
      now = now + 2
      expect(press()).toBe("staffcast horripilation")   -- no cast line: the round may never have gone
    end
    for _ = 1, 2 do line, matches = CAST, { CAST, NAME }; body(STAFF)() end
    now = now + 2
    expect(press()).toBe("cast magma")
    expect(table.concat(echoes, "\n")).toContain("Glacial crystal")
  end)

  it("the decision log says why the leash did not fire", function()
    world({ hp = 70 })
    left(NAME); targetIshere = true
    local spell, why = magi.offense.leashPick(nil, "adaptive")
    expect(spell).toBeNil()
    expect(why).toContain("over the leash line")
  end)
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Thrown off the mount
-- ---------------------------------------------------------------------------------------------------------------
describe("thrown off the mount in a fight: stand, then vault", function()
  local facing
  local function mounts(o)
    sent, echoes = {}, {}
    ataxia = { afflictions = {}, settings = { user = { mount = o.mount } }, mountid = o.mountid }
    ataxiaTemp = {}
    ataxiaBasher = { enabled = o.bashing or false, mountIds = {} }
    facing = o.facing
    ataxia_facingClass = function() return facing end
    ataxia.getMount = function()
      local u = ataxia.settings and ataxia.settings.user
      return (u and u.mount) or "mount"
    end
    dofile(LEVI .. "ataxia/basher/013_Mounts.lua")
  end

  -- Break-back: the call in 736 removed: nothing is sent.
  it("the throw line through trigger 736: STAND, then VAULT <id>", function()
    mounts({ facing = "Dragon", mount = "676991" })
    expect(row("736_Dismounted.lua", "You lose purchase on a phantom jaguar.")).toBeTrue()
    expect(table.concat(sent, "|")).toBe("stand|vault 676991")
  end)

  it("nothing when the server vaults for us, when we chose to step down, while bashing, or with no player", function()
    mounts({ facing = "Dragon", mount = "676991", mountid = 676991 })
    expect(ataxia_thrownRemount()).toBe("server vaults")
    mounts({ facing = "Dragon", mount = "676991" })
    row("736_Dismounted.lua", "You step down off of a phantom jaguar.")
    expect(#sent).toBe(0)
    mounts({ facing = "Dragon", mount = "676991", bashing = true })
    expect(ataxia_thrownRemount()).toBe("bashing")
    mounts({ mount = "676991" })
    expect(ataxia_thrownRemount()).toBe("no player fight")
  end)

  it("no mount id known: one line that says how, and no vault", function()
    mounts({ facing = "Dragon" })
    expect(ataxia_thrownRemount()).toBe("no mount id")
    expect(ataxia_thrownRemount()).toBe("no mount id")
    expect(#sent).toBe(0)
    expect(#echoes).toBe(1)
  end)
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Tabs's curing rules against a Magi
-- ---------------------------------------------------------------------------------------------------------------
describe("Tabs's rules: burning over frozen only while conflagrated; focus with fulminated only with anorexia or stupidity", function()
  local prio, defaults, writes, facing
  local function fresh(o)
    sent, echoes, writes, handlers = {}, {}, {}, {}
    facing = o.facing == nil and "Magi" or o.facing
    defaults = { burning = 9, burning4 = 5, burning5 = 4, frozen = 15, shivering = 15, dehydrated = 22 }
    prio = {}
    for k, v in pairs(defaults) do prio[k] = v end
    for k, v in pairs(o.prio or {}) do prio[k] = v end
    ataxia = { afflictions = o.affs or {}, settings = o.settings or {}, prioritySwaps = { magi = { active = o.swapOff == nil } },
               curingprio = prio, vitals = { bleed = 0 } }
    ataxiaTemp = o.temp or {}
    affed = function(a) local v = ataxia.afflictions[a]; return v ~= nil and v ~= false and v ~= 0 end
    ataxia_facingClass = function() return facing end
    ataxia_getPrio = function(a) return prio[a] or 0 end
    ataxia_defaultPrioAff = function(a) return defaults[a] end
    -- The game confirms at once here (trigger 719 writes ataxia.curingprio), unless o.late: then nothing is confirmed yet.
    ataxia_sendPrioSwap = function(cmd)
      writes[#writes + 1] = cmd
      if not o.late then
        for a, n in cmd:gmatch("curing priority (%a+%d*) (%d+)") do prio[a] = tonumber(n) end
      end
      return "sent"
    end
    -- As the real one (002_Prio_Management): nothing is sent when the CONFIRMED value is the set's own.
    ataxia_restorePrio = function(a)
      if prio[a] == defaults[a] then return end
      writes[#writes + 1] = "restore " .. a; prio[a] = defaults[a]
    end
    ataxia_setAffPrio = function(a, n) writes[#writes + 1] = "set " .. a .. " " .. n; prio[a] = n end
    ataxia_prioAff = function() return true end
    ataxia_tryVultureTalon = function() end
    ataxia_sendCuringPriority = function() return "sent" end
    Algedonic = { whatcures = {}, mystack = {} }
    dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
    writes = {}
  end
  local function burns() return prio.burning .. "/" .. prio.burning4 .. "/" .. prio.burning5 end
  -- Our focus orders only (AntiMagi's own prioaff sends go to the same `send`).
  local function focusSent()
    local out = {}
    for _, c in ipairs(sent) do if c:match("^curing focus") then out[#out + 1] = c end end
    return out
  end

  -- Break-back: magiBurnWant without the conflagration branch: the burns stay at 9/5/4, under frozen's 2.
  it("conflagrated: the burning family goes over frozen", function()
    fresh({ affs = { burning = 2, conflagration = true, frozen = true }, prio = { frozen = 2, shivering = 2 } })
    Algedonic.AntiMagi()
    expect(burns()).toBe("1/1/1")
  end)

  it("frozen with no conflagration: under frozen, also when the dehydrated swap put the burns at 1", function()
    fresh({ affs = { burning = 1, frozen = true, dehydrated = true }, prio = { frozen = 2, shivering = 2, burning = 1, burning4 = 1, burning5 = 1 } })
    Algedonic.AntiMagi()
    expect(burns()).toBe("3/3/3")
    -- The swap wrote the burns to 1 in THIS pass (a burning gained while dehydrated): the confirmed value is still 3,
    -- and ours goes out again at once.
    ataxiaTemp.gainedAt = { burning = now }
    Algedonic.AntiMagi()
    expect(writes[#writes]).toContain("burning 3")
  end)

  it("frozen, burns already under it: nothing is written", function()
    fresh({ affs = { burning = 1, frozen = true }, prio = { frozen = 2, shivering = 2 } })
    Algedonic.AntiMagi()
    expect(#writes).toBe(0)
  end)

  it("given back: the conflagration cured (the set's own value), or to the swap's 1 while dehydrated stands", function()
    fresh({ affs = { burning = 2, conflagration = true }, prio = { frozen = 2 } })
    Algedonic.AntiMagi()
    expect(burns()).toBe("1/1/1")
    ataxia.afflictions.conflagration = nil
    Algedonic.AntiMagi()
    expect(burns()).toBe("9/5/4")
    fresh({ affs = { burning = 2, conflagration = true, dehydrated = true }, prio = { frozen = 2 } })
    Algedonic.AntiMagi()
    ataxia.afflictions.conflagration = nil
    Algedonic.AntiMagi()
    expect(burns()).toBe("1/1/1")
    expect(ataxiaTemp.magiBurnOrder).toBeNil()
  end)

  it("given back on a new target, our death, a full list, and a cure while we face another class", function()
    for _, ev in ipairs({ "changed target", "player death", "gmcp.Char.Afflictions.List", "aff cured" }) do
      fresh({ affs = { burning = 2, conflagration = true, anorexia = true }, prio = { frozen = 2 } })
      Algedonic.AntiMagi()
      expect(burns()).toBe("1/1/1")
      expect(ataxia.settings.magiFocusOurs).toBeTrue()
      facing = "Serpent"
      fire(ev)
      expect(burns()).toBe("9/5/4")
      expect(ataxia.settings.magiFocusOurs).toBeNil()
      local f = focusSent()
      expect(f[#f]).toBe("curing focus withoutfulminated")
    end
  end)

  it("given back on a reload of the file (the saved focus flag outlives a restart)", function()
    fresh({ facing = "Serpent", settings = { magiFocusOurs = true } })
    expect(sent[#sent]).toBe("curing focus withoutfulminated")
    expect(ataxia.settings.magiFocusOurs).toBeNil()
  end)

  -- Break-back: magiFocusWant always false: no "with" is sent.
  it("focus: with fulminated while anorexia or stupidity stands, back without when neither, one send each way", function()
    fresh({ affs = { fulminated = true } })
    Algedonic.AntiMagi()
    expect(#focusSent()).toBe(0)
    ataxia.afflictions.anorexia = true
    Algedonic.AntiMagi()
    Algedonic.AntiMagi()
    expect(table.concat(focusSent(), "|")).toBe("curing focus withfulminated")
    ataxia.afflictions.anorexia = nil
    ataxia.afflictions.stupidity = true
    Algedonic.AntiMagi()
    expect(#focusSent()).toBe(1)
    ataxia.afflictions.stupidity = nil
    Algedonic.AntiMagi()
    expect(table.concat(focusSent(), "|")).toBe("curing focus withfulminated|curing focus withoutfulminated")
  end)

  it("the Magi swap switched off (aconfig prios): no new order, and what we set still goes back", function()
    fresh({ affs = { burning = 2, conflagration = true, anorexia = true }, prio = { frozen = 2 }, swapOff = true })
    Algedonic.AntiMagi()
    expect(burns()).toBe("9/5/4")
    expect(#focusSent()).toBe(0)
    fresh({ affs = {}, settings = { magiFocusOurs = true }, swapOff = true })
    Algedonic.AntiMagi()
    local f = focusSent()
    expect(f[#f]).toBe("curing focus withoutfulminated")
  end)

  -- Review 735 C2. Break-back: `g.burning == now` again: the gain 3 ms ago is not seen, no write.
  it("the swap's write in this pass is seen though the gain was stamped milliseconds before (no == on the clock)", function()
    fresh({ affs = { burning = 1, frozen = true, dehydrated = true }, prio = { frozen = 2, shivering = 2, burning = 3, burning4 = 3, burning5 = 3 } })
    ataxiaTemp.gainedAt = { burning = now - 0.003 }
    ataxiaTemp.magiBurnOrder = { kind = "below", value = 3 }
    Algedonic.AntiMagi()
    expect(writes[#writes] or "none").toContain("burning 3")
  end)

  -- Review 735 C4. Break-back: release by the confirmed value only: the target change finds 9/5/4 and sends nothing.
  it("a release within one round trip of our write still puts the set's value back", function()
    fresh({ affs = { burning = 2, conflagration = true }, prio = { frozen = 2 }, late = true })
    Algedonic.AntiMagi()
    expect(writes[#writes]).toContain("burning 1")
    expect(burns()).toBe("9/5/4")                  -- not confirmed yet
    writes = {}
    facing = "Serpent"
    fire("changed target")
    expect(table.concat(writes, "|")).toContain("burning")
    expect(ataxiaTemp.magiBurnOrder).toBeNil()
  end)

  -- Review 735 C5. Break-back: no "Focus with fulminated" pattern in trigger 003: the flag stays.
  it("CURING STATUS saying No clears our focus flag (a refused syntax does not block the next try)", function()
    fresh({ affs = { anorexia = true } })
    Algedonic.AntiMagi()
    expect(ataxia.settings.magiFocusOurs).toBeTrue()
    expect(row("curing/003_Curing_Status_Sip_Line.lua", "Focus with fulminated:     No")).toBeTrue()
    expect(ataxia.settings.magiFocusOurs).toBeNil()
    sent = {}
    Algedonic.AntiMagi()
    expect(table.concat(focusSent(), "|")).toBe("curing focus withfulminated")
    expect(row("curing/003_Curing_Status_Sip_Line.lua", "Focus with fulminated:     Yes")).toBeTrue()
    expect(ataxia.settings.magiFocusOurs).toBeTrue()
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
