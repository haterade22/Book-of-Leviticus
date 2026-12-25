-- test_wait_sip_2026_12_21.lua -- v4.7.796, the maintainer (2026-12-21): "I think the system waits for X but doesnt check for X that
-- often ... it should just do the math"; under Haemophiliac: "it doesnt hurt here to wait until we are at like 95 percent mana to move".
--   1. the sip in a wait for health or mana (mnemosyne/030), each guard of it, and the waits that ask for it (008, 009);
--   2. the balance: APPLY HEALTH takes it too (trigger balances/002), and the balance line asks again (balances/003);
--   3. the early way back in behind our wall (009 S._funnelEarly, S._funnelLook, the funnel branch of S.onTick).
-- REAL code: basher/018, mnemosyne/005, 008, 009, 030 and the three triggers. Only the world (vitals, sends, timers) is stubbed.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local clock, sent, rows, timers, handlers = 50000, {}, {}, {}, {}

getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho, leviEcho, bashConsoleLine, deleteFull, expandAlias = cecho, cecho, cecho, cecho, cecho
ataxia_decision = function(sys, act, why) rows[#rows + 1] = { sys = sys, act = act, why = tostring(why) } end
ataxiaWhy = setmetatable({ on = function() return true end, live = function() return false end },
  { __index = function() return function() end end })
tempTimer = function(t, fn) timers[#timers + 1] = { at = clock + t, t = t, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
registerAnonymousEventHandler = function(ev, fn) handlers[#handlers + 1] = { ev = ev, fn = fn }; return #handlers end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].dead = true end return true end
affed = function(a) local v = ataxia.afflictions[a]; return v ~= nil and v ~= false and v ~= 0 end
ataxiaBasher_isOwnDenizen = function() return false end
ataxiaBasher_mobKey = function(n) return (n:lower():gsub("^an? ", "")) end
ataxiaBasher_biggestHitHere, ataxiaBasher_safeHpp, ataxiaBasher_safeHp, ataxiaBasher_isDamageRateExtreme = nil, nil, nil, nil
ataxiaBasher_isMount, ataxiaBasher_queueOwnedWhy, ataxiaBoonUse, ataxiaWades, ataxiaSupplies = nil, nil, nil, nil, nil
ataxiaCureWatch, retardDropDetectionTimer, mnemRollHide, mnemDeathsDemise = nil, nil, nil, nil
target = nil

gmcp = { Room = { Info = { area = "", num = 301, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = {}, Defences = {}, Items = {} } }
ataxia = { settings = { separator = ";", sipping = {}, reporting = {}, defences = { current = "" } }, vitals = {}, afflictions = {},
           defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true, targetList = {} }
ataxiaTemp = {}
mnemHaemophiliac, mnemLastWord = false, false

local ok, err = pcall(function()

for _, p in ipairs({ "basher/018_Hidden_Health.lua", "mnemosyne/005_Ripple_Map.lua", "mnemosyne/008_Explorer.lua",
                     "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/030_Wait_Sip.lua" }) do dofile(SCR .. p) end
local M = ataxia.mnemosyne
local S, MAP = M.swarm, M.map
M.echo = function() end
M._exploreEcho, S._echo = function() end, function() end
local cfg = { swarm = { enabled = true, threshold = 3 } }
M._cfg = function() return cfg end
local affix = {}
M.runHasAffix = function(n) return affix[n] == true end
local blow = 1000
M.magiKite = { knownBlow = function(k) if blow and k ~= "stranger" then return blow, 40 end end }

local function vit(hp, mp)
  gmcp.Char.Vitals = { hp = hp * 100, maxhp = 10000, mp = (mp or 100) * 100, maxmp = 10000, bal = "1", eq = "1" }
  local v = ataxia.vitals
  v.hp, v.maxhp, v.hpp, v.mp, v.maxmp, v.bleed = hp * 100, 10000, hp, (mp or 100) * 100, 10000, 0
end
-- The timers that are due within `sec`, in their order.
local function run(sec)
  local stop = clock + sec
  while true do
    local best
    for _, t in ipairs(timers) do if not t.dead and t.at <= stop and (not best or t.at < best.at) then best = t end end
    if not best then break end
    best.dead = true
    clock = math.max(clock, best.at)
    best.fn()
  end
  clock = stop
end
local function event()
  for _, h in ipairs(handlers) do if h.ev == "gmcp.Char.Vitals" and not h.dead then h.fn() end end
end
local function game(path, text) line = text; matches = { text }; dofile(TRIG .. path) end
local USED, GAINED = "balances/002_Sip_Used.lua", "balances/003_Sip_Gained.lua"
local function sips() local n = {} for _, c in ipairs(sent) do if c:find("^sip ") then n[#n + 1] = c end end return table.concat(n, ",") end
local function row(act) for i = #rows, 1, -1 do if rows[i].act == act then return rows[i] end end end

local function world()
  clock = clock + 1000
  sent, rows, timers = {}, {}, {}
  ataxiaTemp = { sipLine = { pct = 80 }, sipManaLine = { pct = 75 }, mnemWaitSipH = ataxiaTemp.mnemWaitSipH }
  ataxia.afflictions, ataxia.denizensHere, ataxia.settings.paused, ataxia.retardation = {}, {}, nil, nil
  ataxia.vitals = { sipbal = true }
  vit(85)
  affix, blow = {}, 1000
  mnemHaemophiliac, mnemLastWord, ataxiaCureWatch = false, false, nil
  M.run = { ripple = 40, active = true, lives = 3 }
  M.explore.on, M.explore.moving, M.explore.settling, M._explTickT = true, false, false, nil
  M.explore.sweptPause, M.explore.pausedAtBoon = nil, nil
  gmcp.Room.Info.num, MAP.current = 301, 301
  S.state, S.mode, S._hitRun, S.swarmRoom, S.funnelRoom, S.recoverGround, S.recoverTarget = "idle", nil, nil, 300, 301, nil, nil
  S._pendingFree, S._retreat, S.pursuedAt, S.flying, S.entrySnap, S.wallRaised, S.peakFollowers = nil, nil, nil, nil, {}, {}, 0
  S._dyingFastAt, S._escapeStartedAt, S._lastEmergencyAt = nil, nil, nil
end
local function hold(name) world(); ataxiaTemp.mnemHoldOn = name end

describe("a wait in a quiet room asks for fresh vitals (v4.7.813; the maintainer, 2026-12-22: it didnt QL to update its stats)", function()
  local function qls() local n = 0 for _, c in ipairs(sent) do if c == "ql" then n = n + 1 end end return n end
  -- The hold looks again each 1.5 s, as its tick does; no vitals event comes.
  local function look(name, times) for _ = 1, times do clock = clock + 1.5; M._holdWait(name) end end

  it("each hold: no ql while the vitals are fresh, one after 1.5 s of silence, and never two within 1.6 s (v4.7.831)", function()
    for _, name in ipairs({ "haemo", "bleed", "lastword", "spawn" }) do
      hold(name); vit(100, 85); event()
      M._holdWait(name); expect(qls()).toBe(0)
      clock = clock + 1.3; M._holdWait(name); expect(qls()).toBe(0)
      clock = clock + 0.2; M._holdWait(name); expect(qls()).toBe(1)
      expect(row("ql").why).toBe("no health and mana from the game for 1.5 s in a wait")
      clock = clock + 0.5; M._holdWait(name); expect(qls()).toBe(1)
      clock = clock + 1.5; M._holdWait(name); expect(qls()).toBe(2)
      -- The answer comes after 0.1 s, the tick 0.15 s after it, the next look 1.5 s later: 1.75 s after the ql it asks again.
      clock = clock + 1.5; M._holdWait(name); expect(qls()).toBe(2)
      clock = clock + 0.25; M._holdWait(name); expect(qls()).toBe(3)
    end
  end)
  it("vitals that come keep it silent", function()
    hold("haemo"); vit(100, 85); event()
    for _ = 1, 6 do clock = clock + 1; event(); M._holdWait("haemo") end
    expect(qls()).toBe(0)
  end)
  it("with no stamp the clock starts at the first look", function()
    hold("haemo"); vit(100, 85); M._holdWait("haemo"); expect(qls()).toBe(0)
    look("haemo", 1); expect(qls()).toBe(1)
  end)
  it("the recovery on the ground asks, the hover does not", function()
    world(); event(); S.state, S.recoverTarget, S.recoverGround = "recovering", 95, true
    clock = clock + 2; S._armRecoverHold(); expect(qls()).toBe(1)
    world(); event(); S.state, S.recoverTarget, S.recoverGround = "recovering", 95, nil
    clock = clock + 2; S._armRecoverHold(); expect(qls()).toBe(0)
  end)
  it("the wait next door asks", function()
    world(); event(); S.state = "funnel"
    clock = clock + 2; S._sipWait("the hit and run's wait next door", 90); expect(qls()).toBe(1)
  end)
  it("the answer as the game sends it (List, Room.Info, Vitals): the step comes 0.5 s after the ql", function()
    hold("haemo"); mnemHaemophiliac = true; vit(100, 85); event()
    local tick, ticks, onSend = M._exploreTick, {}, send
    M._exploreTick = function() ticks[#ticks + 1] = clock; if not M._holdMet("haemo") then M._holdWait("haemo") end end
    send = function(c)
      onSend(c)
      if c == "ql" then tempTimer(0.05, function() M._onExploreRoom(); vit(100, 97); event() end) end
    end
    local t0 = clock
    M._holdWait("haemo"); run(2.2)
    M._exploreTick, send = tick, onSend
    expect(qls()).toBe(1)
    expect(#ticks).toBe(2)
    expect(ticks[2] - t0 < 2.1).toBeTrue()
  end)
  it("under dementia: one ql in 5 s, none while a look would count as our step, and no step while the look is on its way", function()
    local dr, step = MAP.drActive, MAP.lookWouldStep
    local ok2, err2 = pcall(function()
      MAP.drActive = function() return true end
      hold("lastword"); vit(80); event(); look("lastword", 5) -- 7.5 s: the asks at 1.5 and 7.5
      expect(qls()).toBe(2)
      ataxiaTemp.mnemHoldOn = "lastword"; vit(100); timers = {}
      clock = clock + 0.1; M._holdOnVitals(); expect(#timers).toBe(0)
      clock = clock + 0.6; M._holdOnVitals(); expect(#timers).toBe(1)
      MAP.lookWouldStep = function() return true end
      hold("lastword"); event(); look("lastword", 3); expect(qls()).toBe(0)
    end)
    MAP.drActive, MAP.lookWouldStep = dr, step
    if not ok2 then error(err2, 0) end
  end)
  it("never with a move on its way, a tumble, lava, aeon, no wait, the explorer off, or out of the tower", function()
    local function none(set)
      hold("haemo"); event(); clock = clock + 2; set()
      local did, why = M._askVitals()
      expect(did).toBeFalse(); expect(type(why)).toBe("string"); expect(qls()).toBe(0)
    end
    local lava = M.roomLava
    none(function() M.explore.moving = true end)
    none(function() ataxiaTemp.tumbleDir = "n" end)
    none(function() M.roomLava = function() return true end end); M.roomLava = lava
    none(function() ataxia.afflictions.aeon = true end)
    none(function() ataxiaTemp.mnemHoldOn = nil end)
    none(function() M.explore.on = false end)
    none(function() ataxiaBasher.inMnemosyne = false end); ataxiaBasher.inMnemosyne = true
  end)
end)

describe("the sip in the wait (mnemosyne/030)", function()
  it("Last Word at 85%: one sip health, with a row that says the wait, the health and the bar", function()
    hold("lastword")
    expect(M._waitSip()).toBeTrue()
    expect(sips()).toBe("sip health")
    expect(row("sip health").why).toBe("the Last Word wait: health 85%, the bar is 90%")
  end)
  it("M._holdWait asks at once, and the next vitals event 0.05 s later when it could not", function()
    world()
    M._holdWait("spawn")
    expect(sips()).toBe("sip health")
    hold("spawn")
    event()
    expect(sips()).toBe("")                      -- the text of the packet comes first
    run(0.06)
    expect(sips()).toBe("sip health")
  end)
  it("the server's own mana sip shows in the vitals before its line: no second sip", function()
    hold("haemo"); vit(95, 93)
    event()
    game(USED, "Your mind feels stronger and more alert.")
    run(0.06)
    expect(sips()).toBe("")
  end)
  it("Haemophiliac: health first, then mana to 95%, and nothing at 95%", function()
    hold("haemo"); vit(85, 80)
    M._waitSip(); expect(sips()).toBe("sip health")
    hold("haemo"); vit(90, 80)
    M._waitSip(); expect(sips()).toBe("sip mana")
    hold("haemo"); vit(90, 94)
    M._waitSip(); expect(sips()).toBe("sip mana")
    hold("haemo"); vit(90, 95)
    expect(M._waitSip()).toBeFalse()
    expect(sips()).toBe("")
  end)
  it("mana has no bar in the other waits", function()
    hold("lastword"); vit(90, 80)
    M._waitSip(); expect(sips()).toBe("")
  end)
  it("no wait: no sip; another scheduled tick ends the wait", function()
    world()
    expect(M._waitSip()).toBeFalse()
    hold("lastword")
    M._scheduleTick(0.5)
    M._waitSip()
    expect(sips()).toBe("")
  end)
  it("the bleed hold and the fracture hold wait for something else", function()
    for _, h in ipairs({ "bleed", "fracture" }) do hold(h); M._waitSip(); expect(sips()).toBe("") end
  end)
  it("the lava's door: up to the health of its gate", function()
    hold("lava")
    local real = M._lavaCrossNeed
    M._lavaCrossNeed = function() return 97, "" end
    vit(94); M._waitSip()
    M._lavaCrossNeed = real
    expect(sips()).toBe("sip health")
  end)
end)

describe("the ground recovery and next door (mnemosyne/009)", function()
  it("S._recoverHere sips toward the way back's bar at once; at the bar it does not", function()
    world(); vit(82); S._recoverHere("test")
    expect(S.state).toBe("recovering")
    expect(sips()).toBe("sip health")
    world(); vit(85); S._recoverHere("test")
    expect(sips()).toBe("")
  end)
  it("never in the hover", function()
    world(); vit(82)
    S.state, S.recoverTarget, S.recoverGround = "recovering", 95, nil
    M._waitSip(); expect(sips()).toBe("")
  end)
  it("a swarm state left behind with the explorer off is no wait", function()
    world(); vit(82)
    S.state, S.recoverTarget, S.recoverGround, M.explore.on = "recovering", 85, true, false
    M._waitSip(); expect(sips()).toBe("")
  end)
  it("the hit and run's wait for one heal sips under 90%, and the heal ends the wait", function()
    world(); vit(84)
    S.state, S.funnelAt = "funnel", clock - 2.2
    S._hitRun = { room = 300, kinds = { "iron malagma" }, count = 1, landedAt = clock - 2.2 }
    S._beginReenter()
    expect(sips()).toBe("sip health")
    expect(S._hitRunReady()).toBeFalse()
    game(USED, "The elixir heals and soothes you.")
    expect(S._hitRunReady()).toBeTrue()
  end)
  it("at 90% or more it is today's clock; the round's need raises the bar", function()
    world(); vit(91)
    S.state, S.funnelAt = "funnel", clock - 2.2
    S._hitRun = { room = 300, kinds = { "iron malagma" }, count = 1, landedAt = clock - 2.2 }
    S._beginReenter()
    expect(sips()).toBe("")
    ataxiaTemp.mnemRoundNeed = { room = 300, ripple = 40, pct = 96 }
    S._beginReenter()
    expect(sips()).toBe("sip health")
  end)
  it("the funnel's first seconds are no wait of ours, and an old stamp is none", function()
    world(); S.state = "funnel"
    M._waitSip(); expect(sips()).toBe("")
    ataxiaTemp.mnemSipWait = { room = 301, at = clock - 1.5, site = "x", bar = 90 }
    M._waitSip(); expect(sips()).toBe("")
    ataxiaTemp.mnemSipWait = { room = 300, at = clock, site = "x", bar = 90 }
    M._waitSip(); expect(sips()).toBe("")
  end)
end)

describe("each guard of the sip", function()
  local function refused(name, set, want)
    it(name, function()
      hold("lastword")
      set()
      local went, why = M._waitSip()
      expect(went).toBeFalse()
      expect(sips()).toBe("")
      if not tostring(why):find(want, 1, true) then error("the reason is: " .. tostring(why), 0) end
    end)
  end
  local function aff(a, v) return function() ataxia.afflictions[a] = v or true end end
  refused("a denizen here", function() ataxia.denizensHere = { [7] = "a rat" } end, "a denizen is here")
  refused("outside the tower", function() ataxiaBasher.inMnemosyne = false end, "not in the tower")
  ataxiaBasher.inMnemosyne = true
  refused("a move of the sweep", function() ataxiaBasher.inMnemosyne = true; M.explore.moving = true end, "a move is on its way")
  refused("lava", function() ataxiaTemp.mnemLavaAt = clock end, "lava")
  refused("an escape parked until we are free", function() S._pendingFree = { dir = "n" } end, "parked")
  refused("escape mode in this room", function() ataxiaTemp.escapeMode, ataxiaTemp.escapeRoom = true, 301 end, "escape mode")
  refused("a tumble in flight", function() ataxiaTemp.tumbleDir, ataxiaTemp.tumbleFrom = "n", 301 end, "tumble")
  refused("a retreat that is queued", function() S._retreat = { at = clock, from = 301 } end, "retreat")
  refused("the Magi kite", function() M.magiKite.active = function() return true end end, "kite")
  M.magiKite.active = nil
  refused("a nightmare that formed here", function()
    M.magiKite.active = nil
    ataxiaTemp.mnemSpawnFormed = { room = 301, ripple = 40, at = clock, how = "formed" }
  end, "nightmare")
  refused("curing is paused", function() ataxia.settings.paused = true end, "paused")
  refused("the player switched sipping off", function() ataxia_hiddenHpSent("curing sipping off") end, "sipping is off")
  for _, a in ipairs({ "anorexia", "aeon", "stun", "unconsciousness" }) do refused(a, aff(a), a) end
  refused("retardation", function() ataxia.retardation, retardDropDetectionTimer = true, 1 end, "retardation")
  refused("kkractlebrand: trigger 003 sips by itself", aff("kkractlebrand", 2), "kkractlebrand")
  refused("a fracture takes the same elixir and balance", aff("crackedribs", 1), "fractures")
  refused("hidden health", function() ataxiaTemp.mnemHoldOn = "haemo"; vit(100, 80); ataxia.afflictions.recklessness = true end, "hidden")
  refused("sip balance down", function() ataxia.vitals.sipbal, ataxiaTemp.sipUsedAt = false, clock - 4 end, "sip balance")
  it("a sip balance nobody has seen yet (nil after a login) is no refusal", function()
    hold("lastword"); ataxia.vitals.sipbal = nil
    expect(M._waitSip()).toBeTrue()
    expect(sips()).toBe("sip health")
  end)
  it("Stone Stomach: no sip, and the reason goes out once", function()
    hold("lastword")
    local real = M._heldBoons
    M._heldBoons = function() return { ["Stone Stomach"] = true } end
    local okS, e = pcall(function()
      local went, why = M._waitSip()
      expect(went).toBeFalse()
      expect(why:find("Stone Stomach", 1, true) ~= nil).toBeTrue()
      M._waitSip()
      expect(#rows).toBe(1)
    end)
    M._heldBoons = real
    if not okS then error(e, 0) end
    expect(sips()).toBe("")
  end)
  it("a mana line nobody named is the game's 75%, not 80%", function()
    hold("haemo"); ataxiaTemp.sipManaLine = nil; vit(90, 77)
    expect(M._waitSip()).toBeTrue()
    expect(sips()).toBe("sip mana")
    local real = ataxia_sipLine                                    -- no word of the game, but LEVI set 90 (Font of Creation): the server sips at 77
    ataxia_sipLine = function(key) return key == "sipmana" and 90 or 80 end
    hold("haemo"); ataxiaTemp.sipManaLine = nil; vit(90, 77)
    local before = #sent
    M._waitSip("haemo")
    expect(#sent).toBe(before)
    ataxia_sipLine = real
    hold("haemo"); ataxiaTemp.sipManaLine = nil; vit(90, 74)
    expect(M._waitSip()).toBeFalse()
  end)
  refused("no health elixir is left", function() ataxiaCureWatch = { out = function(f) return f == "health" end } end, "no health elixir")
  refused("under the server's health line", function() vit(79) end, "the server sips health itself")
  refused("under the server's mana line", function() vit(85, 74) end, "the server sips mana itself")

  it("a stack that is cured (0) stops nothing, and an unknown vial count is no reason", function()
    hold("lastword")
    ataxia.afflictions = { kkractlebrand = 0, crackedribs = 0, latched = 0 }
    ataxiaCureWatch = { out = function() return nil end }
    expect(M._waitSip()).toBeTrue()
  end)
  it("with no mana elixir left the server cannot take the balance: health is sipped", function()
    hold("lastword"); vit(85, 60)
    ataxiaCureWatch = { out = function(f) return f == "mana" end }
    expect(M._waitSip()).toBeTrue()
  end)
  it("a line that nobody named is 80%", function()
    hold("lastword"); ataxiaTemp.sipLine = nil
    expect(M._waitSip()).toBeTrue()
    hold("lastword"); ataxiaTemp.sipLine = nil; vit(78)
    expect(M._waitSip()).toBeFalse()
  end)
  it("a refusal is one row, not one for each look; the balance's clock is no row", function()
    hold("lastword"); ataxia.afflictions.crackedribs = 1
    M._waitSip(); M._waitSip()
    expect(#rows).toBe(1)
    expect(rows[1].act).toBe("hold")
    hold("lastword"); ataxia.vitals.sipbal, ataxiaTemp.sipUsedAt = false, clock
    M._waitSip()
    expect(#rows).toBe(0)
  end)
  it("one send in 1.5 s; after two that nothing answered it rests for 30 s", function()
    hold("lastword")
    M._waitSip(); clock = clock + 1.4; M._waitSip()
    expect(#sent).toBe(1)
    clock = clock + 0.2; M._waitSip()                -- the first had no answer
    clock = clock + 1.6; M._waitSip()                -- nor had the second
    expect(#sent).toBe(3)
    clock = clock + 1.6
    local _, why = M._waitSip()
    expect(#sent).toBe(3)
    expect(why).toBe("2 sips had no answer from the game")
    clock = clock + 30; M._waitSip()
    expect(#sent).toBe(4)
  end)
  it("an answered sip counts nothing", function()
    hold("lastword")
    for i = 1, 4 do
      M._waitSip()
      expect(#sent).toBe(i)
      game(USED, "The elixir heals and soothes you.")
      clock = clock + 4.4
      game(GAINED, "You may drink another health or mana elixir.")
      timers = {}; ataxiaTemp.mnemWaitSipT = nil
    end
  end)
  it("it never sends a CURING command", function()
    hold("haemo"); M._waitSip(); clock = clock + 2; vit(95, 80); M._waitSip()
    for _, c in ipairs(sent) do expect(c:find("curing", 1, true)).toBeNil() end
    expect(#sent).toBe(2)
  end)
end)

describe("the sip balance is the game's (triggers balances/002, 003, curing/003)", function()
  local function patterns(path)
    local f = assert(io.open(TRIG .. path)); local s = f:read("*a"); f:close()
    return s:match("patterns:\n(.-)%]%]")
  end
  it("an applied elixir takes the balance, and its line stays on the screen", function()
    hold("lastword")
    target = 7
    local gone = 0
    deleteFull = function() gone = gone + 1 end
    ataxiaBasher.manual = false
    game(USED, "You take some elixir from a stone vial and rub it into your torso.")
    ataxiaBasher.manual, target = true, nil
    expect(gone).toBe(0)
    expect(ataxia.vitals.sipbal).toBe(false)
    expect(ataxiaTemp.healthSipAt).toBeNil()
    expect(M._waitSip()).toBeFalse()
    expect(patterns(USED):find("^You take some elixir from .+ and rub it into your .+\\.$", 1, true) ~= nil).toBeTrue()
  end)
  it("the balance line asks for the next sip: a quiet room sends no vitals", function()
    hold("lastword"); ataxia.vitals.sipbal, ataxiaTemp.sipUsedAt = false, clock - 4.4
    game(GAINED, "You may drink another health or mana elixir.")
    run(0.06)
    expect(sips()).toBe("sip health")
  end)
  it("with a brand on us trigger 003 sips, and the wait does not add one", function()
    hold("lastword"); ataxia.afflictions.kkractlebrand = 1
    game(GAINED, "You may drink another health or mana elixir.")
    run(0.06)
    expect(sips()).toBe("sip health")
  end)
  it("an immunity drink takes the flag down with no balance line: 7 s later it is no reason", function()
    hold("lastword")
    game(USED, "You take a drink from a stygian vial.")
    clock = clock + 6.9; expect(M._waitSip()).toBeFalse()
    clock = clock + 0.2; expect(M._waitSip()).toBeTrue()
  end)
  it("the mana line comes from CURING STATUS and from a command", function()
    world()
    game("curing/003_Curing_Status_Sip_Line.lua", "Sip mana at:               72%")
    expect(ataxiaTemp.sipManaLine.pct).toBe(72)
    ataxia_hiddenHpSent("curing sipmana 45")
    expect(ataxiaTemp.sipManaLine.pct).toBe(45)
    expect(ataxiaTemp.sipLine.pct).toBe(80)
    expect(patterns("curing/003_Curing_Status_Sip_Line.lua"):find("^Sip mana at:\\s+(\\d+)%\\s*$", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("the early way back in behind our wall (009 S._funnelEarly)", function()
  -- A pull of three behind our wall, `sec` s after we landed.
  local function wall(sec, hp)
    world(); vit(hp or 95)
    S.state, S.mode, S.funnelAt, S.wallRaised[300] = "funnel", "wall", clock - sec, true
    S.entrySnap[300] = { n = 3, kinds = { "iron malagma", "pit demon", "pit demon" } }
  end
  local real, went = S._beginReenter, 0
  local function tick() went = 0; S._beginReenter = function() went = went + 1; return true end
    local okT, e = pcall(S.onTick); S._beginReenter = real; if not okT then error(e, 0) end end

  it("from 2 s on with nobody here: back in, with one row that shows the sum", function()
    wall(2.1); tick()
    expect(went).toBe(1)
    local r = row("back in early")
    expect(r.why:find("nobody followed in 2.1 s; 95% health, and one round in there (~3000)", 1, true) ~= nil).toBeTrue()
    local n = #rows
    tick()                                               -- a hit and run asks again while it waits for its heal
    expect(#rows).toBe(n)
  end)
  it("not before 2 s, and the timer looks at 2 s, then each half second", function()
    wall(1); tick()
    expect(went).toBe(0)
    expect(math.abs(timers[#timers].t - 1.1) < 0.01).toBeTrue()
    wall(3); gmcp.Char.Vitals.bal = "0"; tick()
    expect(went).toBe(0)
    expect(math.abs(timers[#timers].t - 0.5) < 0.01).toBeTrue()
  end)
  it("after 8 s it is today's way back", function()
    wall(8.1, 60); tick()
    expect(went).toBe(1)
    expect(row("back in early")).toBeNil()
  end)
  it("the landing arms the first look at 2 s; with Haemophiliac at the window's end", function()
    wall(0); S._enterFunnel()
    expect(math.abs(timers[#timers].t - 2.1) < 0.01).toBeTrue()
    wall(0); affix.Haemophiliac = true; S._enterFunnel()
    expect(math.abs(timers[#timers].t - 8.1) < 0.01).toBeTrue()
  end)
  it("health: at least 85%, and one round above the escape line; what is missing is sipped", function()
    wall(3, 84); tick()
    expect(went).toBe(0)
    expect(sips()).toBe("sip health")
    wall(3, 85); tick(); expect(went).toBe(1)
    wall(3, 94); blow = 2000                             -- 3 x 2000 = 60% + the line of 35%
    local what, need = S._funnelEarly()
    expect(what).toBe("health"); expect(need).toBe(S.escapeLine() + 60)
    vit(96); expect((S._funnelEarly())).toBe("go")
  end)
  it("the need of the way back in is the one _beginReenter applies: the room's round bar and a tumble's price", function()
    wall(3, 88); ataxiaTemp.mnemRoundNeed = { room = S.swarmRoom, ripple = 40, pct = 94 }
    local what, need = S._funnelEarly()
    expect(what).toBe("health"); expect(need).toBe(94)
    tick(); expect(went).toBe(0)
    vit(95); expect((S._funnelEarly())).toBe("go")
    wall(3, 88); ataxiaTemp.mnemRoundNeed = nil
    expect((S._funnelEarly())).toBe("go")
    local realI, realP = S._icyHere, S._tumbleInPrice
    S._icyHere, S._tumbleInPrice = function() return true end, function() return true, false, 96 end
    local okT, e = pcall(function()
      what, need = S._funnelEarly()
      expect(what).toBe("health"); expect(need).toBe(96)
    end)
    S._icyHere, S._tumbleInPrice = realI, realP
    if not okT then error(e, 0) end
  end)
  local function whole(name, set, want)
    it("the whole window: " .. name, function()
      wall(4); set(); tick()
      expect(went).toBe(0)
      expect(sips()).toBe("")
      local _, why = S._funnelEarly()
      if not tostring(why):find(want, 1, true) then error("the reason is: " .. tostring(why), 0) end
    end)
  end
  whole("no balance", function() gmcp.Char.Vitals.bal = "0" end, "balance")
  whole("no equilibrium", function() gmcp.Char.Vitals.eq = "0" end, "equilibrium")
  whole("the affix Haemophiliac", function() affix.Haemophiliac = true end, "Haemophiliac")
  whole("Haemophiliac by its flag", function() mnemHaemophiliac = true end, "Haemophiliac")
  whole("Dreambound", function() affix.Dreambound = true end, "nightmare")
  whole("Dreamcursed", function() affix.Dreamcursed = true end, "nightmare")
  whole("our last life", function() M.run.lives = 1 end, "last life")
  whole("lives we do not know", function() M.run.lives = nil end, "lives are not known")
  whole("a kind that is known to chase", function() S.entrySnap[300].kinds[2] = "manifested nightmare" end, "manifested nightmare")
  whole("a blow in there is not known", function() S.entrySnap[300].kinds[2] = "stranger" end, "not known")
  whole("the kinds are not known", function() S.entrySnap[300].kinds = nil end, "not known")
  whole("the swarm follows", function() S.pursuedAt = clock end, "follows")
  whole("hidden health", function() vit(100); ataxia.afflictions.recklessness = true end, "hidden")
  whole("still afflicted", function() ataxia.afflictions.paralysis = true end, "not cured")
  whole("bleeding", function() ataxia.vitals.bleed = 900 end, "bleeding")
  whole("a nightmare formed here", function() ataxiaTemp.mnemSpawnFormed = { room = 301, ripple = 40, at = clock, how = "formed" } end, "nightmare")

  it("a denizen that came is fought", function()
    wall(4); ataxia.denizensHere = { [9] = "a rat" }; tick()
    expect(went).toBe(0)
    expect(S.funnelAt).toBe(clock)
  end)
  it("the short windows: 2 s with no wall under the return bar, 1.5 s at it (2026-12-21; max of 1.2 and the chase judging), 1.5 s when every kind stays", function()
    wall(1.9, 80); S.mode = "pull"; tick(); expect(went).toBe(0)
    expect((S._funnelWindow())).toBe(2)
    expect((S._funnelWholeWhy())).toBe("a short window already")
    wall(1.4); S.mode = "pull"; tick(); expect(went).toBe(0)
    expect((S._funnelWindow())).toBe(1.5)
    wall(1.6); S.mode = "pull"; tick(); expect(went).toBe(1)
    expect(row("back in early")).toBeNil()
    wall(1); S._hitRun = { room = 300, kinds = { "iron malagma" }, countOnly = true }
    expect((S._funnelWindow())).toBe(1.5)
    expect(S._funnelLook(0.5)).toBe(0.5)
  end)
  it("a hit and run raises the bloodshield in the wait next door, a plain pull does not (v4.7.821)", function()
    local raised = {}
    ataxiaBasher_bloodshieldQuiet = function(site) raised[#raised + 1] = site end
    wall(1); S.mode = "pull"; S._hitRun = nil; tick(); expect(#raised).toBe(0)
    wall(1); S._hitRun = { room = 300, kinds = { "iron malagma" }, countOnly = true }; tick()
    ataxiaBasher_bloodshieldQuiet = nil
    expect(raised[1]).toBe("the wait next door")
  end)
  it("S._beginPull notes the kinds of the room", function()
    world(); MAP.current = 300
    ataxia.denizensHere = { [1] = "an iron malagma", [2] = "a pit demon" }
    M.explore.fromRoom = 301
    S.pulls = {}
    S._beginPull("s", "south", "n", 2, "wall")
    expect(table.concat(S.entrySnap[300].kinds, "|")).toBe("iron malagma|pit demon")
  end)
end)

-- The boon screen of 2026-12-22 15:52:30 gave it; the line is CAPTURED (OURS, 15:52 to 16:25, 52 times).
describe("Physical Stimulant: a health sip cures (v4.7.822)", function()
  local CURED = "The health elixir drives afflictions from your body."
  local heldBefore, n = M._heldBoons, 0
  local function stim(afflictions, denizens)
    world(); n = afflictions
    M._heldBoons = function() return { ["Physical Stimulant"] = true } end
    ataxia_randomCurableCount = function() return n end
    M.explore.on = false                         -- no wait of the explorer: the boon asks by itself
    ataxia.denizensHere = denizens and { [1] = "a pit demon" } or {}
    vit(95)
  end
  it("in a fight at two afflictions, in an empty room at one", function()
    stim(2, true); event(); run(0.5); expect(sips()).toBe("sip health")
    expect(row("sip health").why:find("Physical Stimulant", 1, true) ~= nil).toBeTrue()
    stim(1, true); event(); run(0.5); expect(sips()).toBe("")
    stim(1, false); event(); run(0.5); expect(sips()).toBe("sip health")
    stim(0, false); event(); run(0.5); expect(sips()).toBe("")
  end)
  it("not again for 10 s after the game's line, then again", function()
    stim(2, true); event(); run(0.5); expect(sips()).toBe("sip health")
    dofile(TRIG .. "mnemosyne/165_Physical_Stimulant_Cure.lua")
    ataxiaTemp.sipUsedAt = clock
    run(9); expect(select(2, M._stimSip())).toBe("it cured less than 10 s ago")
    event(); run(0.5); expect(sips()).toBe("sip health")
    run(1); event(); run(0.5); expect(sips()).toBe("sip health,sip health")
  end)
  it("a sip that brought no line is not tried again for 10 s", function()
    stim(2, true); event(); run(0.5); expect(sips()).toBe("sip health")
    ataxiaTemp.sipUsedAt = clock
    run(8); event(); run(0.5); expect(sips()).toBe("sip health")
    run(2); event(); run(0.5); expect(sips()).toBe("sip health,sip health")
  end)
  it("the server's sips go first: under its lines we send nothing", function()
    stim(2, true); vit(79); event(); run(0.5); expect(sips()).toBe("")
    stim(2, true); vit(95, 74); event(); run(0.5); expect(sips()).toBe("")
  end)
  it("not without the boon, off balance, or with the automatic use off", function()
    stim(3, true); M._heldBoons = function() return {} end; event(); run(0.5); expect(sips()).toBe("")
    stim(3, true); ataxia.vitals.sipbal = false; event(); run(0.5); expect(sips()).toBe("")
    stim(3, true); ataxiaBoonUse = { on = function() return false end }; event(); run(0.5); ataxiaBoonUse = nil; expect(sips()).toBe("")
  end)
  it("the trigger's pattern is the whole line of the game", function()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local pats = TL.patterns(TRIG .. "mnemosyne/165_Physical_Stimulant_Cure.lua")
    expect(TL.anyMatches(pats, CURED)).toBeTrue(); expect(TL.anyMatches(pats, "The elixir heals and soothes you.")).toBeFalse()
  end)
  M._heldBoons = heldBefore
end)

-- T105, v4.7.853. OURS, nine wades 2026-12-21 to 24: 72 idle sip balances under a recklessness that the game had not told, 0 sips of the server; the
-- death of 2026-12-24 14:58:43 had the sip free for its last 2.3 s.
describe("health that recklessness hides from the server (mnemosyne/030 M._hiddenSip, basher/018, 004)", function()
  local real = { ataxiaBasher_towerBoon, bashStats, M.priest, M._heldBoons, M._fractureStacks, ataxiaBasher.enabled, ataxia_prioAff, ataxia_permanentAff }
  ataxiaBasher_towerBoon, ataxia_prioAff, ataxia_permanentAff = function() return false end, nil, nil
  dofile(SCR .. "004_Aff_gains_losses.lua")
  local function full() vit(100, 100) end
  -- A fight: real health `hp` and mana `mp`, then the prompt reads full, and a hidden affliction comes (trigger 715).
  local function hidden(hp, mp)
    world(); ataxia.denizensHere = { [5] = "a lava wyrm" }; M.priest, M._heldBoons, M._fractureStacks, bashStats = nil, nil, nil, nil
    ataxiaBasher.enabled = true
    vit(hp, mp); ataxia_hiddenHpTick(); clock = clock + 0.5
    full(); ataxia_hiddenHpTick(); sent = {}; timers = {}
    gotUnknownAff(); run(0.1)
  end
  it("the 10 s after a cure of Physical Stimulant do not stop it", function()
    ataxiaTemp.mnemStimAt = nil; hidden(90); expect(sips()).toBe("")
    ataxiaTemp.mnemStimAt = clock - 1; ataxiaTemp.hiddenHp.hp = 5000; event(); run(0.1); expect(sips()).toBe("sip health"); ataxiaTemp.mnemStimAt = nil
  end)
  it("a predicted one: we sip by the estimate, again at the next balance, and never two", function()
    hidden(60); expect(sips()).toBe("sip health")
    expect(row("sip health").why).toBe("a recklessness that the server does not know hides our health: the estimate is 60%")
    event(); run(1); expect(sips()).toBe("sip health")
    game(USED, "The elixir heals and soothes you."); event(); run(1); expect(sips()).toBe("sip health")  -- 72%
    clock = clock + 2.5; game(GAINED, "You may drink another health or mana elixir."); run(0.1); expect(sips()).toBe("sip health,sip health")
    game(USED, "The elixir heals and soothes you."); clock = clock + 4.4; ataxiaTemp.recklessPredictedAt = clock
    game(GAINED, "You may drink another health or mana elixir."); run(0.1); expect(sips()).toBe("sip health,sip health") -- 84%: over the line
  end)
  it("one that the game told, Bravado, and health that we see: the server's own", function()
    hidden(60); world(); vit(60); ataxia_hiddenHpTick(); full(); ataxia.afflictions.recklessness = true
    expect((M._hiddenSip())).toBeFalse(); event(); run(0.2); expect(sips()).toBe("")
    world(); full(); ataxiaBasher_bravado = function() return true end; expect(ataxia_recklessTold()).toBeTrue(); expect((M._hiddenSip())).toBeFalse()
    ataxiaBasher_bravado = nil; world(); vit(60); expect((M._hiddenSip())).toBeFalse(); expect(ataxia_recklessTold()).toBeFalse()
    ataxia.afflictions.recklessness = 0; expect(ataxia_recklessTold()).toBeFalse()
  end)
  it("over the server's line nothing goes until the fight has taken the estimate under it", function()
    hidden(90); expect(sips()).toBe("")
    bashStats = { lastDamageAt = clock }
    for _ = 1, 3 do run(1); event(); run(0.1) end
    expect(sips()).toBe("sip health"); expect(row("sip health").why).toContain("the estimate is 7")
  end)
  it("in a tumble and in an escape it goes, as the server's own does", function()
    hidden(60); sent, ataxiaTemp.mnemWaitSip = {}, nil
    ataxiaTemp.tumbleDir = "n"; S._pendingFree = true; M.explore.moving = true
    expect(M._hiddenSip()).toBeTrue()
  end)
  it("not while something stops the drink, and the row says what", function()
    for _, c in ipairs({ { "stun", function() ataxia.afflictions.stun = true end }, { "anorexia", function() ataxia.afflictions.anorexia = true end },
      { "aeon", function() ataxia.afflictions.aeon = true end }, { "curing is paused", function() ataxia.settings.paused = true end },
      { "sipping is off", function() ataxiaTemp.sipping = { on = false, src = "typed" } end },
      { "Stone Stomach", function() M._heldBoons = function() return { ["Stone Stomach"] = true } end end },
      { "the fractures need the elixir balance", function() M._fractureStacks = function() return 2, "skull" end end } }) do
      hidden(60); sent, rows, ataxiaTemp.mnemWaitSip = {}, {}, nil; c[2]()
      expect((M._hiddenSip())).toBeFalse(); expect(sips()).toBe(""); expect(row("hold").why).toContain(c[1])
      local n = #rows; M._hiddenSip(); expect(#rows).toBe(n)
    end
    hidden(45); sent, ataxiaTemp.mnemWaitSip = {}, nil; M._fractureStacks = function() return 2, "skull" end
    expect(M._hiddenSip()).toBeTrue()                                                                     -- under half: health before the fractures
    hidden(60); sent, ataxiaTemp.mnemWaitSip = {}, nil; ataxiaTemp.sipUsedAt = clock; ataxia.vitals.sipbal = false; expect((M._hiddenSip())).toBeFalse()
    hidden(60); sent, ataxiaTemp.mnemWaitSip = {}, nil; ataxiaCureWatch = { out = function(f) return f == "health" end }; expect((M._hiddenSip())).toBeFalse()
    hidden(60); sent, ataxiaTemp.mnemWaitSip = {}, nil; ataxiaBasher.inMnemosyne = false; expect((M._hiddenSip())).toBeFalse(); ataxiaBasher.inMnemosyne = true
  end)
  it("mana by its last real reading, once a stretch: after health, but first where a corrupted priest can come and it is under 60%", function()
    hidden(90, 70); expect(sips()).toBe("sip mana"); expect(row("sip mana").why).toContain("the estimate is 90%, mana was 70%")
    hidden(90, 90); ataxiaTemp.mpBelowMax = { at = clock - 61, mp = 7000, max = 10000 }; expect((M._hiddenSip())).toBeFalse()  -- a reading of a minute ago
    ataxiaTemp.mpBelowMax.at = clock - 59; expect((M._hiddenSip())).toBeTrue()
    ataxiaTemp.mnemWaitSip = nil; expect((M._hiddenSip())).toBeFalse()
    hidden(60, 70); expect(sips()).toBe("sip health")
    local function priest(hp, mp)
      hidden(hp, mp); sent, ataxiaTemp.mnemWaitSip, ataxiaTemp.hiddenManaSip = {}, nil, nil
      M.priest = { holds = function() return true end }; M._hiddenSip(); return sips()
    end
    expect(priest(60, 55)).toBe("sip mana"); expect(priest(45, 55)).toBe("sip health"); expect(priest(60, 62)).toBe("sip health")
  end)
  it("an idle sip balance proves nothing then: the estimate is not lifted to the line; with a told one it is, unless something stops the sip", function()
    local function floor(set) hidden(60); full(); ataxia.vitals.sipbal, ataxiaTemp.sipBalAt = true, clock - 5; set(); return (ataxia_hiddenHpProvenPct()) end
    expect(floor(function() end)).toBeNil(); expect(ataxia_hiddenHpp()).toBe(60)
    expect(floor(function() ataxia.afflictions.recklessness = true end)).toBe(80)
    for _, k in ipairs({ "stun", "aeon", "anorexia" }) do
      expect(floor(function() ataxia.afflictions.recklessness = true; ataxia.afflictions[k] = true end)).toBeNil()
    end
  end)
  local function jump(hp, mp, o)
    o = o or {}
    world(); ataxia.denizensHere = { [5] = "a lava wyrm" }; ataxiaBasher.enabled = true
    if o.out then ataxiaBasher.inMnemosyne = false end
    vit(hp, mp); ataxia_hiddenHpTick(); clock = clock + (o.age or 0.4)
    vit(o.hp or 100, o.mp or 100); ataxia_hiddenHpTick()
    if o.text then o.text() end
    run(0.2); ataxiaBasher.inMnemosyne = true
    return table.concat(sent, "|"):find("curing predict recklessness", 1, true) ~= nil
  end
  it("a jump to exactly full health and mana with no heal: nobody named it, we do, and the sip follows", function()
    expect(jump(55, 80)).toBeTrue(); expect(ataxia_healthHidden()).toBe("recklessness"); expect(ataxia_hiddenHpp()).toBe(55); run(0.1); expect(sips()).toBe("sip health")
    expect(jump(95, 75)).toBeTrue()                                                                       -- the mana alone
    expect(jump(82, 85)).toBeFalse(); expect(jump(55, 80, { hp = 99 })).toBeFalse(); expect(jump(55, 80, { hp = 140 })).toBeFalse(); expect(jump(55, 80, { mp = 99 })).toBeFalse()
    expect(jump(55, 80, { age = 6 })).toBeFalse(); expect(jump(55, 80, { out = true })).toBeFalse()
    expect(jump(55, 80, { text = function() game(USED, "The elixir heals and soothes you.") end })).toBeFalse()
    expect(jump(55, 80, { text = function() game("balances/004_Potash_Moss_Used.lua", "You feel your health and mana replenished.") end })).toBeFalse()
    expect(jump(55, 80, { text = function() ataxia_hiddenHpReset("we died"); vit(100, 100); ataxia_hiddenHpTick() end })).toBeFalse()
    expect(ataxiaTemp.mpTrusted.mp).toBe(ataxiaTemp.mpTrusted.max); expect(ataxiaTemp.mpBelowMax).toBeNil()  -- nor is our mana from before the death known now
    expect(jump(55, 80, { text = function() ataxia_fullHealSent() end })).toBeFalse()                       -- a Blademaster's SHIN PHOENIX
    expect(jump(55, 80, { text = function() ataxia_fullHealSent(); ataxiaTemp.fullHealAt = clock - 6 end })).toBeTrue()
    local realShin, shin = ataxiaBasher_shinNow, 80
    ataxiaBasher_shinNow = function() return shin end
    local refused = jump(55, 80, { text = function() ataxia_fullHealSent() end })                                 -- the shin is still there: the game refused it
    shin = 0
    local worked = jump(55, 80, { text = function() ataxia_fullHealSent() end })
    ataxiaBasher_shinNow = realShin
    expect(refused).toBeTrue(); expect(worked).toBeFalse()
    expect(jump(55, 80, { text = function() vit(60, 100) end })).toBeFalse()                               -- not full any more 0.05 s later
    expect(jump(55, 80, { text = function() ataxia.afflictions.recklessness = true end })).toBeFalse()     -- the game told it in the same packet
  end)
  it("the death of 2026-12-24 14:58:43: 2.3 s with a free sip, and now it goes", function()
    hidden(47, 80); expect(sips()).toBe("sip health"); expect(ataxiaTemp.mnemWaitSip.at - ataxiaTemp.recklessPredictedAt < 0.1).toBeTrue()
  end)
  ataxiaBasher_towerBoon, bashStats, M.priest, M._heldBoons, M._fractureStacks = real[1], real[2], real[3], real[4], real[5]
  ataxiaBasher.enabled, ataxia_prioAff, ataxia_permanentAff = real[6], real[7], real[8]
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
