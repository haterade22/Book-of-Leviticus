--- test_decision_log_stage4a.lua -- the decision log, Stage 4a (PvP, every class at once).
--
-- Runs the REAL bodies of the six attack aliases (zz xx cc vv sr srr), the REAL combatQueue() and the
-- REAL lock-breaker (can(x)/003), through the REAL send wrapper (031) and the REAL log (034). The
-- class dispatchers are spies that send one line, so the wrapper fills `sent`.
-- Pins: every press gives a `pvp` record naming the dispatcher and what went out (or that nothing
-- did); an alias that refuses gives its reason; combatQueue() opens its own frame and records its
-- four choices; a wrapper drop inside a pvp frame is recorded (Stage 1 deviation 10); and the
-- invariant: log on, log off and log not loaded send the same lines and return the same values.
-- One shared Lua state: every global this file replaces is restored at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realIo = io

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local ALIAS = {
  zz = AL .. "152_First_Attack_(All_Classes).lua",
  xx = AL .. "155_Second_Attack_(All_Classes).lua",
  cc = AL .. "156_Third_Attack_(All_Classes).lua",
  vv = AL .. "153_Fourth_Attack_(All_Classes).lua",
  sr = AL .. "154_Group_(All_Classes).lua",
  srr = AL .. "157_Scytherus_(All_Classes).lua",
}

local function slurp(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return s end
local function body(p)
  return assert((loadstring or load)(assert(slurp(p):match("%]%]%-%-\r?\n(.*)$"), "no header: " .. p), "=" .. p))
end
local aliasFn = {}
for k, p in pairs(ALIAS) do aliasFn[k] = body(p) end
local shieldAlias = body(AL .. "combat_aliases/004_shielding_cward.lua") -- cwd, ts

-- Clock, timers (fired by hand), echoes, files.
local clock = 1764345600.25
local timers, echoes, raw = {}, {}, {}
getEpoch = function() return clock end
tempTimer = function(d, fn) timers[#timers + 1] = { d = d, fn = fn, live = true }; return #timers end
killTimer = function(id) if timers[id] then timers[id].live = false end end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
getMudletHomeDir = function() return "/home/levi" end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
cecho = function(m) echoes[#echoes + 1] = tostring(m) end
echo = function(m) echoes[#echoes + 1] = tostring(m) end
expandAlias = function() end
ataxiaVersion = "test"
lfs = nil
ataxia_saveSettings = function() end
io = setmetatable({
  open = function() return { write = function() end, close = function() end } end,
}, { __index = realIo })

ataxia = { settings = { separator = ";", use = {} }, vitals = { hpp = 90, mp = 4000, maxmp = 5000 },
  defences = {}, afflictions = {}, denizensHere = {}, parrying = {} }
ataxiaTemp = {}
target = "Bob"
gmcp = { Char = { Status = { class = "Magi" }, Vitals = { eq = "1", bal = "1" } }, Room = { Info = { num = 1 } } }
function affed(what) return ataxia.afflictions[what] end

assert(pcall(dofile, SCR .. "misc_scripts/034_Decision_Log.lua"))
assert(pcall(dofile, SCR .. "ataxia/003_Queueing_Related.lua"))
selfLimbDamage = { config = {} }
assert(pcall(dofile, SCR .. "self_limb_tracking/003_Parrying.lua")) -- ataxia_autoParryOn: no parry without it
local W = ataxiaWhy
local okCan = pcall(dofile, SCR .. "can(x)/001_Various__can_do__stuff.lua")
assert(okCan, "can(x)/001")
assert(pcall(dofile, SCR .. "can(x)/003_Lock_breakers.lua"))
-- The real senders that mark their round (issue #181). `stubs` replaces their class tables; the functions are kept here.
local LS = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
wait = function() end
for _, f in ipairs({ "dwc/001_Infernal_DWC_Vivisect.lua", "dwb_runie/001_DWB_Runie_Logic.lua", "blademaster/005_CC_BM_Ice.lua" }) do
  local okF, errF = pcall(dofile, LS .. f)
  assert(okF, errF)
end
local REAL = { infernalDWC = infernalDWC, dwbRunie = dwbRunie, blademaster = blademaster, knight = knightSendAttack }

local function fire(d)
  for _, t in ipairs(timers) do
    if t.live and (d == nil or t.d == d) then t.live = false; t.fn() end
  end
end
local function pass() fire(0) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

-- The real wrapper over a recording raw send.
local function loadWrapper()
  ataxia_sendWrapped, ataxia_rawSend = nil, nil
  ataxia_proneShieldFilter, ataxia_roundDeliver = nil, nil
  send = function(c, e) raw[#raw + 1] = tostring(c) .. "|" .. tostring(e); return "raw-ret" end
  dofile(SCR .. "misc_scripts/031_Traits.lua")
  ataxiaTemp.traitGateSaid = true
end

-- A dispatcher spy: it sends one line named after itself, as a class round would.
local sentBy
local function spy(name) return function() sentBy[#sentBy + 1] = name; send("queue addclearfull freestand " .. name) end end
local function silent(name) return function() sentBy[#sentBy + 1] = name end end

local function stubs(overrides)
  sentBy = {}
  local m = overrides or {}
  tekura6 = { config = {}, dispatch = { run = m.tekura6 or spy("tekura6.dispatch.run"),
    runGroup = m.tekura6group or spy("tekura6.dispatch.runGroup") } }
  tekura = { dispatch = { run = spy("tekura.dispatch.run") } }
  shikudo = { dispatch = spy("shikudo.dispatch") }
  shikudoLock = { dispatch = spy("shikudoLock.dispatch") }
  dwbRunie = { setMode = function() end, dispatch = spy("dwbRunie.dispatch") }
  rw2h = { dispatch = spy("rw2h.dispatch") }
  infernalDWCVivisect = spy("infernalDWCVivisect")
  infernalDWC2LVivisect = spy("infernalDWC2LVivisect")
  infernalGroupLockAttack = spy("infernalGroupLockAttack")
  depthswalker = { dispatch = spy("depthswalker.dispatch") }
  bmd, bmdq, bmbs, bmsr = spy("bmd"), spy("bmdq"), spy("bmbs"), spy("bmsr")
  apostate = { setMode = function() end, dispatch = spy("apostate.dispatch") }
  serp_setmode_lock, serp_setmode_darkshade, serp_setmode_group = function() end, function() end, function() end
  -- The real hypnolock setter ends with the round itself (serpent/002).
  serp_setmode_hypnolock, serp_setmode_scytherus = function() serp_ekanelia_offense() end, function() end
  serp_ekanelia_offense = spy("serp_ekanelia_offense")
  shamanOffense = { setMode = function() end, dispatch = spy("shamanOffense.dispatch") }
  magi = { offense = { setMode = function() end, dispatch = m.magi or spy("magi.offense.dispatch") },
    storm = { selectTargets = function() end, fire = spy("magi.storm.fire") } }
  psion = { setMode = function() end, dispatch = spy("psion.dispatch") }
end

local function fresh(class, knight, form, stance)
  clock = 1764345600.25
  timers, echoes, raw = {}, {}, {}
  ataxiaTemp = {}
  ataxia.settings = { separator = ";", use = {} }
  ataxia.vitals = { hpp = 90, mp = 4000, maxmp = 5000, knight = knight, form = form, stance = stance }
  ataxia.afflictions = {}
  ataxia.parrying = {}
  ataxiagui = nil
  gmcp.Char.Status.class = class or "Magi"
  tdeliverance, havebomb, jestercheese, myaeon, preventriftlock, stoplatency = nil, nil, nil, nil, nil, nil
  tChaseTimer, targetIshere, dir_left = nil, true, nil
  ataxia_proneShieldFilter, ataxia_roundDeliver = nil, nil
  loadWrapper()
  stubs()
  return W.state()
end

local function press(key)
  local ok, err = pcall(aliasFn[key])
  if not ok then error(key .. " threw: " .. tostring(err), 2) end
  pass()
end
local function rec() return W._records(nil, 1)[1] end
local function lockRec(r) return r.sys == "lockbreak" end

local ok, err = pcall(function()

describe("stage 4a: each alias opens a pvp frame and names its dispatcher", function()
  -- key, class, knight, form, the dispatcher the pick names, and the spy that must have run
  local CASES = {
    { "zz", "Magi", nil, nil, "magi.offense.dispatch", "mode salve" },
    { "zz", "Psion", nil, nil, "psion.dispatch", "mode mind" },
    { "zz", "Depthswalker", nil, nil, "depthswalker.dispatch" },
    { "zz", "Blademaster", nil, nil, "bmd" },
    { "zz", "Serpent", nil, nil, "serp_ekanelia_offense", "mode lock" },
    { "zz", "Runewarden", "Two Handed", nil, "rw2h.dispatch" },
    { "zz", "Infernal", "Dual Cutting", nil, "infernalDWCVivisect" },
    { "xx", "Blademaster", nil, nil, "bmdq" },
    { "xx", "Apostate", nil, nil, "apostate.dispatch", "mode mental" },
    { "xx", "Serpent", nil, nil, "serp_ekanelia_offense", "mode hypnolock" },
    { "xx", "Runewarden", "Dual Blunt", nil, "dwbRunie.dispatch", "mode pulp" },
    { "cc", "Magi", nil, nil, "magi.offense.dispatch", "mode lock" },
    { "cc", "Depthswalker", nil, nil, "depthswalker.dispatch" },
    { "vv", "Blademaster", nil, nil, "bmbs" },
    { "vv", "Serpent", nil, nil, "serp_ekanelia_offense", "mode darkshade" },
    { "vv", "Monk", nil, nil, "shikudo.dispatch" },
    { "sr", "Shaman", nil, nil, "shamanOffense.dispatch", "mode group" },
    { "sr", "Serpent", nil, nil, "serp_ekanelia_offense", "mode group, group press" },
    { "sr", "Infernal", "Dual Cutting", nil, "infernalGroupLockAttack" },
    { "sr", "Runewarden", "Two Handed", nil, "rw2h.dispatch", "mode group" },
    { "sr", "Monk", nil, "Tiger", "shikudoLock.dispatch" },
    { "sr", "Monk", nil, nil, "tekura6.dispatch.runGroup", "Tekura stance: the Tekura group round", "Scorpion" },
    { "sr", "Blademaster", nil, nil, "bmsr", "mode groupdmg" },
    { "srr", "Serpent", nil, nil, "serp_ekanelia_offense", "mode scytherus" },
    { "srr", "Magi", nil, nil, "magi.storm.fire", "storm" },
  }
  for _, c in ipairs(CASES) do
    local key, class, knight, form, disp, mode, stance = c[1], c[2], c[3], c[4], c[5], c[6], c[7]
    it(key .. " on a " .. class .. ": pick " .. disp .. ", the round it sent", function()
      local w = fresh(class, knight, form, stance)
      press(key)
      expect(w.records).toBe(1)
      local r = rec()
      expect(r.sys).toBe("pvp")
      expect(r.pick).toBe(disp)
      expect(has(r.pickWhy, "pressed " .. key .. ", class " .. class)).toBeTrue()
      if mode then expect(has(r.pickWhy, mode)).toBeTrue() end
      expect(has(r.pickWhy, "-> sent queue addclearfull freestand")).toBeTrue()
      expect(has(r.sent, "queue addclearfull freestand")).toBeTrue()
      expect(has(r.facts, "press=" .. key)).toBeTrue()
    end)
  end

  it("a dispatcher that returns in silence: the record says nothing was sent and no reason was given", function()
    local w = fresh("Magi")
    stubs({ magi = silent("magi.offense.dispatch") })
    press("zz")
    local r = rec()
    expect(w.records).toBe(1)
    expect(r.sent).toBeNil()
    expect(has(r.hold, "nothing was sent and no reason was given")).toBeTrue()
    expect(has(r.pickWhy, "-> nothing was sent and no reason was given")).toBeTrue()
    local line = W._liveBody(r)
    print("TAB LINE 1: " .. W._dRow(r))
    print("TAB LINE 2: " .. line)
  end)

  it("a class the alias has no route for: the hold names the key, the class and the knight", function()
    local w = fresh("Druid") -- Bard had no zz route until 2026-12-16; the Druid still has none
    press("zz")
    local r = rec()
    expect(r.pick).toBeNil()
    expect(has(r.hold, "zz has no route for class Druid")).toBeTrue()
    expect(#sentBy).toBe(0)
    w = fresh("Runewarden", "Two Handed")
    press("cc")
    expect(has(rec().hold, "cc has no route for class Runewarden (knight Two Handed)")).toBeTrue()
  end)

  it("an alias refusal gives its own reason: sr on a Monk with a Tekura stance and no Tekura script", function()
    fresh("Monk", nil, nil, "Scorpion")
    tekura6.dispatch.runGroup = nil
    press("sr")
    expect(has(rec().hold, "Tekura stance read, and the Tekura script (tekura/002) is not loaded")).toBeTrue()
    expect(#sentBy).toBe(0)
  end)

  it("an alias refusal gives its own reason: sr on a Monk with no stance and no form read yet", function()
    fresh("Monk")
    press("sr")
    expect(has(rec().hold, "no Tekura stance and no Shikudo form read yet")).toBeTrue()
    expect(#sentBy).toBe(0)
  end)

  it("an alias refusal gives its own reason: sr on a Blademaster with no Blademaster script", function()
    fresh("Blademaster")
    bmsr = nil
    press("sr")
    expect(has(rec().hold, "the Blademaster script (blademaster/005) is not loaded")).toBeTrue()
    expect(#sentBy).toBe(0)
  end)

  it("a wrapper drop inside the pvp frame is recorded (Stage 1 deviation 10 is closed for PvP)", function()
    local w = fresh("Magi")
    ataxia_proneShieldFilter = function() return "" end
    press("zz")
    local r = rec()
    expect(r.sent).toBeNil()
    expect(has(r.dropped, "prone-shield hold")).toBeTrue()
    expect(has(r.pickWhy, "-> dropped by prone-shield hold")).toBeTrue()
    expect(#raw).toBe(0)
    expect(w.records).toBe(1)
  end)

  it("with the log off no frame opens, no timer is set and nothing is recorded", function()
    local w = fresh("Magi")
    ataxia.settings.why = { on = false }
    press("zz")
    expect(w.records).toBe(0)
    expect(w.nOpen).toBe(0)
    expect(#sentBy).toBe(1)
  end)
end)

describe("stage 4a: combatQueue() opens its own frame and records its four choices", function()
  it("with no frame open it opens `pvp` (press=other); a send in the same pass lands in it", function()
    local w = fresh("Magi")
    local t = combatQueue()
    expect(t).toBe("g body;g gold;")   -- standing, and no room list seen
    expect(w.nOpen).toBe(1)
    send("queue addclear free " .. t .. "bite")
    pass()
    local r = rec()
    expect(r.sys).toBe("pvp")
    expect(has(r.facts, "press=other")).toBeTrue()
    expect(has(r.sent, "bite")).toBeTrue()
  end)

  it("inside an alias frame it opens no second frame", function()
    local w = fresh("Magi")
    stubs({ magi = function() combatQueue(); send("queue addclear free x") end })
    press("zz")
    expect(w.records).toBe(1)
    expect(rec().sys).toBe("pvp")
  end)

  it("Deliverance: the choice is recorded with its reason", function()
    fresh("Magi")
    tdeliverance = true
    combatQueue()
    pass()
    local r = rec()
    expect(r.pick).toBe("deliverance")
    expect(has(r.pickWhy, "has Deliverance")).toBeTrue()
    expect(has(r.sent, "cq all")).toBeTrue()
  end)

  it("the cheese shield: taken, and refused by the 4 s throttle with the seconds", function()
    fresh("Magi")
    myaeon = true
    combatQueue(); pass()
    expect(rec().pick).toBe("cheese")
    expect(has(rec().sent, "cq all;cast reflection at me")).toBeTrue()
    fresh("Magi")
    myaeon = true
    ataxiaTemp.cheeseAt = clock - 2
    combatQueue(); pass()
    local r = rec()
    expect(r.pick).toBeNil()
    expect(has(r.sw[1], "the shield went 2 s ago")).toBeTrue()
    expect(r.sn[1]).toBe("cheese")
  end)

  -- Issue #181: our own attack drops our shield (kb/CONFLICTS.md #79) and our reflections (kb/raw/live/reflection_attack_
  -- 2026-11-28.txt), so the round that the dispatcher queued in the same press lost the shield at the next balance.
  describe("issue #181: the press that raises the cheese shield queues no attack", function()
    local savedClass, savedDead, savedHere, savedEngaged = ataxia_isClass, ataxiaBasher_tattoosDead, ataxia.playersHere, engaged
    local savedContains = table.contains
    table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
    local savedBal, savedEq = gmcp.Char.Vitals and gmcp.Char.Vitals.bal, gmcp.Char.Vitals and gmcp.Char.Vitals.eq
    gmcp.Char.Vitals = gmcp.Char.Vitals or {}
    -- The stub of Mudlet's send writes "<command>|<echo>": the commands alone, one per line.
    local function sentLines()
      local t = {}
      for i, l in ipairs(raw) do t[i] = l:match("^(.*)|[^|]*$") or l end
      return table.concat(t, "\n")
    end
    local function round(class, flag, opt)
      opt = opt or {}
      fresh(class)
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = opt.bal or "1", opt.eq or "1"
      ataxia.afflictions.prone = opt.prone
      if flag then preventriftlock = true end
      combatQueue()
      send(opt.line or "queue addclearfull freestand stand;strike Bob")
      send("queue add free weave sever BOB")
      local out = sentLines()
      pass()
      return out, rec()
    end
    it("the shield goes and both queue lines are held, with the reason", function()
      local out, r = round("Runewarden", true)
      expect(out).toBe("cq all;touch shield")
      expect(r.pick).toBe("cheese")
      expect(has(r.dropped, "cheese shield: the shield went up in this press")).toBeTrue()
    end)
    it("a Magi's reflections the same", function()
      expect((round("Magi", true))).toBe("cq all;cast reflection at me")
    end)
    it("no flag: the round goes; the press after the shield attacks again (the 4 s throttle)", function()
      expect(has(round("Runewarden", false), "strike Bob\nqueue add free weave sever BOB")).toBeTrue()
      round("Runewarden", true)
      raw = {}
      combatQueue()
      send("queue addclearfull freestand strike Bob")
      expect(sentLines()).toBe("queue addclearfull freestand strike Bob")
    end)
    it("off balance, off equilibrium or prone the game refuses the shield: the round is not held", function()
      for _, o in ipairs({ { bal = "0" }, { eq = "0" }, { prone = true } }) do
        expect(has(round("Runewarden", true, o), "strike Bob")).toBeTrue()
      end
      expect(round("Runewarden", true, { prone = 0 })).toBe("cq all;touch shield")   -- a count of 0 is not prone
    end)
    it("only an attack is held: each line that does not name the target goes, and so does a shield of the round's own", function()
      for _, l in ipairs({ "queue addclear freestand stand;touch shield", "queue addclear freestand north", "queue add free stand",
        "queue addclearfull freestand stand;curseward", "queue addclear freestand stand;angel aura", "queue add free touch tree",
        "queue addclear freestand cast reflection at me", "queue addclear class recite haidar", "queue addclear free fly",
        "queue addclear free say Bobby", "cq all" }) do
        expect(has(round("Runewarden", true, { line = l }), "touch shield\n" .. l)).toBeTrue()
      end
    end)
    it("an attack is held also behind the chase step, behind a raw wield, and with the name in other letters", function()
      for _, l in ipairs({ "queue addclearfull freestand g body;g gold;stand;east;dsl bob", "QUEUE ADD eqbal jab BOB",
        "wield left staff;wield right shield;queue addclearfull freestand cast lightning at Bob;assess Bob" }) do
        expect(round("Runewarden", true, { line = l })).toBe("cq all;touch shield")
      end
    end)
    it("the typed shield keys go: `cwd` of each class and a Priest's `ts` (the real alias)", function()
      for _, c in ipairs({ { "Runewarden", "cwd", "curseward" }, { "Magi", "cwd", "curseward" }, { "Priest", "ts", "angel aura" } }) do
        fresh(c[1])
        gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
        ataxia_isClass = function(x) return x == c[1]:lower() end
        preventriftlock = true
        matches = { c[2], c[2] }
        shieldAlias()
        matches = nil
        expect(has(sentLines(), "cq all")).toBeTrue()
        expect(has(sentLines(), "\nqueue addclear freestand g body;g gold;" .. c[3])).toBeTrue()
      end
    end)
    it("dead tattoos: no shield goes up, so the round goes; a Magi's reflections need no tattoo", function()
      ataxiaBasher_tattoosDead = function() return true end
      local knight, magiOut = round("Runewarden", true), round("Magi", true)
      ataxiaBasher_tattoosDead = savedDead
      expect(has(knight, "cq all\nqueue addclearfull freestand stand;strike Bob")).toBeTrue()
      expect(magiOut).toBe("cq all;cast reflection at me")
    end)
    it("the player reads it once a press, not once a line", function()
      for _ = 1, 2 do
        round("Runewarden", true)                  -- two lines held
        local n = 0
        for _, e in ipairs(echoes) do if has(e, "Attack held for this press") then n = n + 1 end end
        expect(n).toBe(1)
      end
    end)
    it("a held round marks nothing: the next press still sends ENGAGE and waits for no balance (the real senders)", function()
      local SENDERS = {
        { "Infernal", function() infernalDWC.state.attackInFlight = true; REAL.knight("dsl Bob") end, "infernalDWC" },
        { "Runewarden", function() dwbRunie.sendAttack("doublewhirl Bob") end, "dwbRunie" },
        { "Blademaster", function() blademaster.sendAttack("legslash Bob") end, "blademaster" },
      }
      for _, s in ipairs(SENDERS) do
        fresh(s[1])
        _G[s[3]] = REAL[s[3]]
        _G[s[3]].state.attackInFlight = false
        ataxia.playersHere = { "Bob" }
        gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
        engaged, preventriftlock = false, true
        combatQueue(); s[2](); pass()
        expect(sentLines()).toBe("cq all;touch shield")
        expect(engaged).toBe(false)
        expect(_G[s[3]].state.attackInFlight).toBe(false)
        raw = {}
        combatQueue(); s[2](); pass()              -- the next press, inside the 4 s
        expect(has(sentLines(), ";engage Bob")).toBeTrue()
        expect(engaged).toBe(false)                -- only the game's line sets it (trigger 137, 2026-12-22)
      end
    end)
    it("a press with no held line sets nothing back", function()
      fresh("Runewarden")
      engaged, preventriftlock = false, true
      combatQueue()
      engaged = true                               -- the game's ENGAGED line
      send("queue addclear freestand stand;curseward")
      pass()
      expect(engaged).toBe(true)
      engaged = savedEngaged
    end)
    it("a Serpent's opener and DISPEL are not used up by a held round", function()
      fresh("Serpent")
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
      serpent = { state = { firstAttack = true, dispelSent = false, attackInFlight = false } }
      preventriftlock = true
      combatQueue()
      serpent.state.firstAttack, serpent.state.dispelSent = false, true   -- buildRound
      send("queue addclear freestand dispel Bob;dstab Bob curare kalmia")
      serpent.state.attackInFlight = true                                 -- serp_sendAttack
      pass()
      local s = serpent.state
      expect(tostring(s.firstAttack) .. " " .. tostring(s.dispelSent) .. " " .. tostring(s.attackInFlight)).toBe("true false false")
      serpent = nil
    end)
    it("a timer of 0 s that never came does not hold the next second", function()
      round("Runewarden", true)
      gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = "1", "1"
      ataxiaTemp.cheeseAt, preventriftlock, timers = nil, true, {}
      combatQueue()                                -- its timer is never fired
      clock, raw = clock + 1, {}
      send("queue addclear free strike Bob")
      expect(sentLines()).toBe("queue addclear free strike Bob")
      expect(ataxiaTemp.cheeseHold).toBeNil()
    end)
    -- Not in a test: it runs also when one above failed.
    ataxia_isClass, ataxiaBasher_tattoosDead, matches = savedClass, savedDead, nil
    ataxia.playersHere, engaged, table.contains = savedHere, savedEngaged, savedContains
    gmcp.Char.Vitals.bal, gmcp.Char.Vitals.eq = savedBal, savedEq
  end)

  it("a choice taken under an alias frame is a TAKEN skip, the alias's pick stays", function()
    local w = fresh("Magi")
    ataxia.settings.use.parry = true
    ataxia.parrying = { shouldparry = "head", limb = "torso" }
    stubs({ magi = function() combatQueue(); send("queue addclear free x") end })
    press("zz")
    local r = rec()
    expect(r.pick).toBe("magi.offense.dispatch")
    expect(r.sn[1]).toBe("parry")
    expect(has(r.sw[1], "TAKEN: parry head")).toBeTrue()
  end)

  it("parry already right and the chase step: both recorded", function()
    fresh("Magi")
    ataxia.settings.use.parry = true
    ataxia.parrying = { shouldparry = "head", limb = "head" }
    tChaseTimer, targetIshere, dir_left = true, false, "north"
    local t = combatQueue(); pass()
    expect(t).toBe("g body;g gold;north;")
    local r = rec()
    expect(r.pick).toBe("chase")
    expect(r.sn[1]).toBe("parry")
    expect(has(r.sw[1], "already parrying head")).toBeTrue()
  end)

  it("the chase step with no direction is a skip with its reason", function()
    fresh("Magi")
    tChaseTimer, targetIshere, dir_left = true, false, nil
    combatQueue(); pass()
    local r = rec()
    expect(r.sn[1]).toBe("chase")
    expect(has(r.sw[1], "dir_left is unknown")).toBeTrue()
  end)
end)

describe("stage 4a: the lock-breakers", function()
  it("a due lock-break records the pick, the command and the stand; a blocked one records its blocker", function()
    local w = fresh("Blademaster")
    ataxiaTemp.class = "Blademaster"
    attemptedLockBreak = nil
    ataxia.afflictions = { asthma = true, slickness = true, anorexia = true }
    ataxia_lockBreak()
    local r = W._records(lockRec, 1)[1]
    expect(r.pick).toBe("break")
    expect(has(r.pickWhy, "breaking the lock with fitness")).toBeTrue()
    attemptedLockBreak = nil
    ataxia.afflictions = { asthma = true, slickness = true, anorexia = true, weariness = true }
    ataxia_lockBreak()
    r = W._records(lockRec, 1)[1]
    expect(has(r.hold, "blocked by weariness")).toBeTrue()
    attemptedLockBreak = nil
  end)

  it("no lock: nothing is recorded; cooldown and equilibrium holds are", function()
    local w = fresh("Serpent")
    ataxiaTemp.class = "Serpent"
    attemptedLockBreak = nil
    ataxia_lockBreak()
    expect(w.records).toBe(0)
    ataxia.afflictions = { asthma = true, slickness = true, anorexia = true }
    ataxiaTemp.activeCureUsed = true
    ataxia_lockBreak()
    expect(has(W._records(lockRec, 1)[1].hold, "cooldown")).toBeTrue()
    ataxiaTemp.activeCureUsed = nil
    ataxia.vitals.eq = false
    ataxia_lockBreak()
    expect(has(W._records(lockRec, 1)[1].hold, "shrugging waits for equilibrium")).toBeTrue()
    attemptedLockBreak = nil
  end)
end)

describe("stage 4a: the invariant (log on, off, not loaded: the same sends and the same returns)", function()
  local function run()
    local out = {}
    local classes = { { "Magi" }, { "Serpent" }, { "Blademaster" }, { "Runewarden", "Dual Blunt" }, { "Bard" } }
    for _, c in ipairs(classes) do
      for _, key in ipairs({ "zz", "xx", "cc", "vv", "sr", "srr" }) do
        fresh(c[1], c[2])
        myaeon = true
        ataxia.settings.use.parry = true
        ataxia.parrying = { shouldparry = "head", limb = "torso" }
        stubs({ magi = function() out[#out + 1] = "rq:" .. combatQueue() .. "|" .. tostring(send("queue addclear free go", false)) end })
        raw = {}
        local ok, e = pcall(aliasFn[key])
        pass()
        out[#out + 1] = c[1] .. key .. ":" .. tostring(ok) .. ":" .. table.concat(raw, "/")
      end
    end
    fresh("Blademaster"); ataxiaTemp.class = "Blademaster"; attemptedLockBreak = nil
    ataxia.afflictions = { asthma = true, slickness = true, anorexia = true }
    raw = {}
    out[#out + 1] = tostring((ataxia_lockBreak())) .. ":" .. table.concat(raw, "/")
    attemptedLockBreak = nil
    return table.concat(out, "\n")
  end

  it("is byte for byte the same with the log on, off and not loaded", function()
    local on = run()
    ataxia.settings.why = { on = false }
    local savedFresh = fresh
    fresh = function(...) local w = savedFresh(...); ataxia.settings.why = { on = false }; return w end
    local off = run()
    local saved = ataxiaWhy
    ataxiaWhy, ataxia_decision = nil, nil
    fresh = function(...) local w = savedFresh(...); return w end
    local none = run()
    ataxiaWhy = saved
    ataxia_decision = saved.decision
    fresh = savedFresh
    expect(off).toBe(on)
    expect(none).toBe(on)
    expect(has(on, "rq:g body;g gold;")).toBeTrue()
    expect(has(on, "Magizz:true:")).toBeTrue()
  end)

  it("a fault in the log never reaches the round", function()
    local w = fresh("Magi")
    w.frames = nil
    press("zz")
    expect(#sentBy).toBe(1)
    expect(raw[1]).toBe("queue addclearfull freestand magi.offense.dispatch|nil")
  end)
end)

end)
if not ok then
  it("stage 4a suite loads", function() error(err, 0) end)
end

-- Restore the shared Lua state.
io = realIo
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
