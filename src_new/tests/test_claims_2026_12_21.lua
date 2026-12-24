-- test_claims_2026_12_21.lua -- v4.7.804: eleven places where a comment or a panel promised something the code did not do (the claims audit).
-- REAL code throughout; only the game's side (send, clock, timers, the save files) is made here. Every global goes back at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local keepContains, keepLoad, keepSave, keepExists = table.contains, table.load, table.save, io.exists
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"

local NOW, timers, nextId, sent, said
local function advance(to)
  while true do
    local first
    for id, t in pairs(timers) do if t.at <= to and (not first or t.at < timers[first].at) then first = id end end
    if not first then break end
    local t = timers[first]
    timers[first] = nil
    NOW = math.max(NOW, t.at)
    if type(t.fn) == "function" then t.fn() else assert((loadstring or load)(t.fn))() end
  end
  NOW = to
end
local function pending() local n = 0; for _ in pairs(timers) do n = n + 1 end return n end
local function count(what) local n = 0; for _, c in ipairs(sent) do if c == what then n = n + 1 end end return n end
local function anySent(part) for _, c in ipairs(sent) do if c:find(part, 1, true) then return true end end return false end

local function world(class)
  NOW, timers, nextId, sent, said = 5000, {}, 0, {}, {}
  getEpoch = function() return NOW end
  tempTimer = function(s, fn) nextId = nextId + 1; timers[nextId] = { at = NOW + s, fn = fn }; return nextId end
  killTimer = function(id) if id then timers[id] = nil end return true end
  send = function(c) sent[#sent + 1] = c end
  sendAll = function(...) for _, c in ipairs({ ... }) do if type(c) == "string" then sent[#sent + 1] = c end end end
  cecho = function(t) said[#said + 1] = tostring(t) end
  ataxiaEcho, ataxia_Echo, ataxia_boxEcho = cecho, cecho, cecho
  leviEcho = function(_, t) said[#said + 1] = tostring(t) end
  raiseEvent = function() end
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() return true end
  disableTimer, enableTimer = function() return true end, function() return true end
  table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
  ataxia = { settings = { separator = ";", defences = { current = "", defup = {}, keepup = {} } }, vitals = { rage = 0, hp = 5000, maxhp = 5000 },
    afflictions = {}, defences = {}, denizensHere = {}, playersHere = {} }
  ataxiaBasher = { enabled = false, inMnemosyne = false, battlerage = {} }
  ataxiaTemp = {}
  deffingFailsafe = nil
  target = 7
  mnemHaemophiliac = false
  gmcp = { Room = { Info = { num = 5, area = "" } }, IRE = { Target = { Info = {} } },
    Char = { Status = { class = class or "Runewarden", name = "Leviticus", level = "80" }, Vitals = { ep = 100, maxep = 100 } } }
end

local ok, err = pcall(function()

describe("the Culling Blade's reap stays in the round until it fired", function()
  local function setup(class)
    world(class)
    get_Battlerage = function() end
    dofile(SCR .. "basher/001_Bashing_Functions.lua")
    dofile(SCR .. "basher/002_Class_Bashing.lua")
    ataxiaBasher.cullingBlade = true
    ataxia.vitals.rage = 100
    ataxiaTemp.bladeCooldown = nil
  end
  for class, fn in pairs({ Runewarden = "ataxiaBasher_rwBattlerage", Depthswalker = "ataxiaBasher_dwBattlerage" }) do
    it(class .. ": four rebuilds, 0.3 s apart, all carry it", function()
      setup(class)
      for i = 0, 3 do NOW = 5000 + 0.3 * i; expect(_G[fn](";")).toBe("reap 7;") end
    end)
    it(class .. ": the hold ends when the blade fired, and at a new target", function()
      setup(class)
      expect(_G[fn](";")).toBe("reap 7;")
      NOW = NOW + 0.3; ataxiaTemp.bladeCooldown = true
      expect(_G[fn](";")).toBe("")
      setup(class)
      expect(_G[fn](";")).toBe("reap 7;")
      NOW = NOW + 0.3; target = 8
      expect(_G[fn](";")).toBe("")                 -- the shared second still runs
      NOW = NOW + 1; expect(_G[fn](";")).toBe("reap 8;")
    end)
    it(class .. ": the hold ends when a rage raze took the rage; a reap that a free charge pays stays", function()
      setup(class)
      expect(_G[fn](";")).toBe("reap 7;")
      NOW, ataxia.vitals.rage = NOW + 1.2, 23
      expect(_G[fn](";"):find("reap", 1, true)).toBeNil()
      setup(class); ataxia.vitals.rage = 10
      local free = ataxiaBasher_cullAfford
      ataxiaBasher_cullAfford = function() return true end
      expect(_G[fn](";")).toBe("reap 7;")
      ataxiaBasher_cullAfford = function() return false end -- spent at the send
      NOW = NOW + 0.6; expect(_G[fn](";")).toBe("reap 7;")
      ataxiaBasher_cullAfford = free
    end)
    it(class .. ": the hold ends when a second denizen makes the area hit bleed us (Haemophiliac)", function()
      setup(class)
      expect(_G[fn](";")).toBe("reap 7;")
      NOW = NOW + 0.3
      mnemHaemophiliac, ataxiaBasher.inMnemosyne = true, true
      ataxia.mnemosyne = { _denizenCount = function() return 2 end }
      expect(_G[fn](";"):find("reap", 1, true)).toBeNil()
    end)
  end
end)

describe("AVOID comes back with a defup", function()
  local function setup()
    world()
    ataxia.settings.defences = { current = "", defup = { rw = { avoid = true, fury = true }, plain = { fury = true } }, keepup = { rw = {}, plain = {} } }
    dofile(SCR .. "deffing/001_Defence_API.lua")
    dofile(SCR .. "deffing/002_Deffing_Up.lua")
    isDefenceForCurrentClass = function() return true end
    checkSSCErrors = function() end
    ataxia_pveSkipsDefence, ataxia_pveFilterDefences, ataxia_metabolise, ataxia_dropTattooDefences = nil, nil, nil, nil
    ataxia_pveListOn = nil
  end
  it("once per 30 s, not when it is up, and only for a profile that has it", function()
    setup(); systemDefup("rw")
    expect(count("queue add freestand avoid physical")).toBe(1)
    NOW = NOW + 29; systemDefup("rw")
    expect(count("queue add freestand avoid physical")).toBe(1)
    NOW = NOW + 2; systemDefup("rw")
    expect(count("queue add freestand avoid physical")).toBe(2)
    NOW = NOW + 60; ataxia.defences.avoid = true; systemDefup("rw")
    expect(count("queue add freestand avoid physical")).toBe(2)
    setup(); systemDefup("plain")
    expect(anySent("avoid")).toBeFalse()
  end)
  it("the player's own type is the one sent; the PvE keep-list is obeyed", function()
    setup(); ataxia.settings.avoidType = "arcane"; systemDefup("rw")
    expect(count("queue add freestand avoid arcane")).toBe(1)
    setup(); ataxia_pveSkipsDefence = function(d) return d == "avoid" end; systemDefup("rw")
    expect(anySent("queue add freestand avoid")).toBeFalse()
  end)
  it("denizens here and the basher on: it waits, since the round would wipe it, and goes when the room is empty", function()
    setup(); ataxiaBasher.enabled = true
    local here = 2
    ataxiaBasher_validTargets = function() return here end
    systemDefup("rw"); advance(NOW + 100)
    expect(anySent("queue add freestand avoid")).toBeFalse()
    here = 0; advance(NOW + 31)
    expect(count("queue add freestand avoid physical")).toBe(1)
    ataxia.defences.avoid = true; advance(NOW + 100)
    expect(count("queue add freestand avoid physical")).toBe(1)
    ataxiaBasher_validTargets = nil
  end)
  it("a new type goes out with the next defup although AVOID is up, once", function()
    setup(); ataxia.defences.avoid = true
    buildDefsTable = function() end
    setAvoidType("mental"); systemDefup("rw"); advance(NOW + 200)
    expect(count("queue add freestand avoid mental")).toBe(1)
  end)
  it("a send that a cleared queue lost is tried three times in all", function()
    setup(); systemDefup("rw"); advance(NOW + 400)
    expect(count("queue add freestand avoid physical")).toBe(3)
    expect(pending()).toBe(0)
  end)
  it("the 60 s failsafe leaves the list alone while the basher runs, and does its work after", function()
    setup(); systemDefup("plain"); ataxiaBasher.enabled = true; sent = {}
    advance(NOW + 179)
    expect(anySent("reset")).toBeFalse()
    expect(pending()).toBe(1)
    ataxiaBasher.enabled = false
    advance(NOW + 58)                     -- the release's list has a whole 60 s to raise what the hunt cost
    expect(anySent("fury reset")).toBeFalse()
    advance(NOW + 4)
    expect(anySent("fury reset")).toBeTrue()
    expect(pending()).toBe(0)
    expect(deffingFailsafe).toBeNil()
  end)
  it("a profile that is gone when the failsafe comes is no error", function()
    setup(); systemDefup("plain"); ataxia.settings.defences.defup = {}
    advance(NOW + 61)
    expect(pending()).toBe(0)
  end)
end)

describe("a defence list written under an icefist leaves the tattoos out", function()
  local function setup()
    world()
    ataxia.settings.defences = { current = "rw", defup = { rw = { mindseye = true, cloak = true, fury = true } }, keepup = { rw = { mindseye = true } } }
    dofile(SCR .. "deffing/001_Defence_API.lua")
    dofile(SCR .. "deffing/002_Deffing_Up.lua")
    dofile(SCR .. "deffing/007_Sense_Keepers.lua")
    isDefenceForCurrentClass, checkSSCErrors = function() return true end, function() end
    ataxia_metabolise, ataxia_pveFilterDefences, ataxia_pveSkipsDefence, ataxia_pveListOn = nil, nil, nil, nil
    ataxia_sendCuringPriority = function(c) sent[#sent + 1] = c end
    ice = true
    ataxiaBasher_tattoosDead = function() return ice end
  end
  for _, how in ipairs({ "defup", "set switch" }) do
    it("a " .. how .. ": neither goes on the list, both come back once with the thaw", function()
      setup()
      if how == "defup" then systemDefup("rw") else ataxia_reapplyDefencePriorities(false) end
      expect(anySent("fury 25")).toBeTrue()
      expect(anySent("mindseye 25")).toBeFalse()
      expect(anySent("cloak 25")).toBeFalse()
      expect(anySent("mindseye reset")).toBeTrue() -- a defup resets nothing: what stood on the server's list goes off
      expect(anySent("cloak reset")).toBeTrue()
      ataxia_tattooKeepupTick(); sent, ice = {}, false
      ataxia_tattooKeepupTick(); ataxia_tattooKeepupTick()
      expect(count("curing priority defence mindseye 25")).toBe(1)
      expect(count("curing priority defence cloak 25")).toBe(1)
    end)
  end
  it("a keepup that is not in the defup list goes off too, when the defup sees the ice before the tick does", function()
    setup(); ataxia.settings.defences.defup.rw = { fury = true }
    systemDefup("rw")
    expect(count("curing priority defence mindseye reset")).toBe(1)
    ice = false; ataxia_tattooKeepupTick()
    expect(count("curing priority defence mindseye 25")).toBe(1)
  end)
  it("`defup none` under the ice: the thaw and the end of Rimewrought put nothing back", function()
    setup(); systemDefup("rw")
    ataxia.mnemosyne = { _rimeTattoosOff = { "cloak" } }
    systemDefup("none"); sent = {}
    ataxia_tattooKeepupTick(); ice = false; ataxia_tattooKeepupTick()
    expect(anySent("25")).toBeFalse()
    expect(ataxia.mnemosyne._rimeTattoosOff).toBeNil()
  end)
  it("the names are the six of deffing/004, and the end of Rimewrought asks too", function()
    setup()
    ataxiaTables = ataxiaTables or {}
    local keepT = ataxiaTables.classDefences
    ataxiaTables.classDefences = { tattoos = { mindseye = "mindseye", cloak = "cloak", boartattoo = "boartattoo" } }
    ataxia.settings.defences.defup.rw.boartattoo = true
    systemDefup("rw")
    expect(anySent("boartattoo 25")).toBeFalse()
    dofile(SCR .. "mnemosyne/004_Parsers.lua")
    local M = ataxia.mnemosyne
    M.echo, M._quiet = function() end, function() return true end
    sent = {}; M._rimeTattoosOff = { "boartattoo", "cloak", "mindseye" }
    M.restoreTattooKeepup()
    expect(anySent("25")).toBeFalse()
    ice = false; ataxia_tattooKeepupTick()
    for _, d in ipairs({ "boartattoo", "cloak", "mindseye" }) do expect(count("curing priority defence " .. d .. " 25")).toBe(1) end
    ataxiaTables.classDefences = keepT
  end)
  it("with no ice the list is whole", function()
    setup(); ice = false; systemDefup("rw")
    expect(anySent("mindseye 25")).toBeTrue()
    expect(ataxiaTemp.tattooKeepupPaused).toBeNil()
  end)
  it("the string filter of the same subject (basher/001) is a different function", function()
    setup(); get_Battlerage = function() end
    dofile(SCR .. "basher/001_Bashing_Functions.lua")
    expect(ataxia_tattooFilter("fly")).toBe("fly")
  end)
end)

describe("levi setup sipping reaches the game", function()
  local function setup()
    world()
    ataxia_saveSettings = function() return true end
    ataxia.settings.sipping = { aeonhealth = 45, siphealth = 80, sipmana = 70, mosshealth = 70, mossmana = 60, manause = 30, transmuteat = 70, transmuteto = 99 }
    dofile(SCR .. "misc_scripts/004_Retardation_Management.lua")
    dofile(SCR .. "misc_scripts/020_Setup_Wizard.lua")
  end
  it("a line of the game's curing is sent and stays after a retardation", function()
    setup(); leviSetup.setupSipping("sipmana 65")
    expect(count("curing sipmana 65")).toBe(1)
    sent = {}; setNormalSip()
    expect(table.concat(sent, "|")).toBe("curing siphealth 80|curing sipmana 65|curing mosshealth 70|curing mossmana 70")
  end)
  it("v4.7.849: the mana line of CLOT and FOCUS is sent; with a priest's line up the higher of the two", function()
    setup(); leviSetup.setupSipping("manathreshold 30")
    expect(count("curing manathreshold 30")).toBe(1); expect(ataxia.settings.sipping.chosen.manathreshold).toBe(30)
    local M = ataxia.mnemosyne; local was = M and M.priest
    ataxia.mnemosyne = M or {}
    dofile(SCR .. "mnemosyne/032_Priest_Mana.lua")
    expect(ataxia_sipLine("manathreshold")).toBe(30)
    ataxia.mnemosyne.priest.may = function() return true end
    sent = {}; leviSetup.setupSipping("manathreshold 40"); expect(table.concat(sent, "|")).toBe("curing manathreshold 56")
    sent = {}; leviSetup.setupSipping("manathreshold 80"); expect(table.concat(sent, "|")).toBe("curing manathreshold 80")
    -- What goes out is marked as ours (basher/018 reads each command that is sent): 56 is not the player's own number.
    local real, marks = send, {}
    send = function(c) marks[#marks + 1] = c .. " " .. tostring(ataxiaTemp.statusSendingOurs) end
    leviSetup.setupSipping("manathreshold 40"); expect(ataxiaTemp.statusSendingOurs).toBeNil()
    leviSetup.setupSipping("siphealth 85"); send = real
    expect(table.concat(marks, "|")).toBe("curing manathreshold 56 true|curing siphealth 85 nil")
    if M then M.priest = was else ataxia.mnemosyne = nil end
  end)
  it("nobody chose: the literals as before, not the saved defaults 70 and 60", function()
    setup(); setNormalSip()
    expect(table.concat(sent, "|")).toBe("curing siphealth 80|curing sipmana 75|curing mosshealth 70|curing mossmana 70")
  end)
  it("while we are slowed it waits for the end", function()
    setup(); ataxia.retardation = true; leviSetup.setupSipping("siphealth 90")
    expect(#sent).toBe(0)
    ataxia.retardation = false; setNormalSip()
    expect(count("curing siphealth 90")).toBe(1)
  end)
  it("no percent, no reader, or our own mark: refused and not sent", function()
    setup()
    for _, r in ipairs({ "siphealth 140", "siphealth 70.5", "aeonhealth 40", "chosen 3", "transmuteRev 0" }) do leviSetup.setupSipping(r) end
    expect(#sent).toBe(0)
    expect(ataxia.settings.sipping.siphealth).toBe(80)
    expect(ataxia.settings.sipping.transmuteRev).toBeNil()
    expect(ataxia.settings.sipping.aeonhealth).toBe(45) -- an old save's key that nothing reads
  end)
  it("the panel shows what the game was told", function()
    setup(); utf8 = { char = function() return "-" end }; leviSetup.setupSipping("")
    local all = table.concat(said, "\n")
    expect(all:find("75%", 1, true) ~= nil).toBeTrue()
    expect(all:find("60%", 1, true)).toBeNil()
  end)

  it("atinstall resets first, so what it sends is what the panel then says", function()
    setup(); leviSetup.setupSipping("siphealth 85"); sent = {}
    dofile(SCR .. "003_Install_System.lua")
    ataxia_defaultSettings = function() ataxia.settings = { separator = ";", sipping = {} } end
    ataxia_precacheShow = function() end
    ataxia_installSystem()
    for _, k in ipairs({ "siphealth", "sipmana", "mosshealth", "mossmana" }) do expect(count("curing " .. k .. " " .. ataxia_sipLine(k))).toBe(1) end
    expect(count("curing siphealth 80")).toBe(1)
  end)
  it("a chosen transmute of 50 and 70 stays at the next login; the old defaults are raised once", function()
    setup()
    local src = assert(io.open(SCR .. "002_Check_For_Any_Missing_Variables.lua", "r")); local body = src:read("*a"); src:close()
    local block = assert(body:match("(    local old = not sip%.transmuteRev.-sip%.transmuteRev = 2\n)"))
    local run = assert((loadstring or load)("return function(sip)\n" .. block .. "end"))()
    local sip = ataxia.settings.sipping
    sip.transmuteat, sip.transmuteto = 50, 70
    run(sip)
    expect(sip.transmuteat).toBe(70); expect(sip.transmuteto).toBe(99)
    leviSetup.setupSipping("transmuteat 50"); leviSetup.setupSipping("transmuteto 70")
    run(sip)
    expect(sip.transmuteat).toBe(50); expect(sip.transmuteto).toBe(70)
    local fresh = { transmuteat = 60, transmuteto = 70 }
    ataxia.settings.sipping = fresh
    leviSetup.setupSipping("transmuteto 90"); run(fresh)
    expect(fresh.transmuteto).toBe(90)
  end)
end)

describe("a new target from the target list resets what a typed one resets", function()
  local function setup(class)
    world(class)
    tprio, tAffs, tBals, lb, magi, pariah, serpent = nil, {}, { timers = {} }, nil, nil, nil, nil
    dofile(SCR .. "016_Targeting_Functions.lua")
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/mage/006_Target_Priority.lua")
    ataxia_isClass = function(c) return gmcp.Char.Status.class:lower() == c end
    ataxia_partyCallAllowed = function() return false end
    ataxia_resetTargetBals, resetStatesV3, setafflictionstackslevi, targetresetafflictionslevi = function() end, function() end, function() end, function() end
    fractures, cleared = 3, {}
    twohanded_resetFractures = function() fractures = 0 end
    ataxia_roundTargetChanged = function(old, new) cleared[#cleared + 1] = tostring(old) .. ">" .. tostring(new) .. "@" .. #sent end
    target = "Froedine"
    ataxiaTemp.parriedLimb, ataxiaTemp.lastLimbHit = "head", "torso"
    affTimers = { asthma = 1 }
    tdeliverance, lightbind, falconattack, preventriftlock, taccelerates = true, true, true, true, 3
  end
  local function isClean()
    expect(target).toBe("Lauryyn")
    expect(ataxiaTemp.parriedLimb).toBe("none"); expect(ataxiaTemp.lastLimbHit).toBe("none")
    expect(next(affTimers)).toBeNil()
    expect(fractures).toBe(0)
    expect(tdeliverance or lightbind or falconattack or preventriftlock).toBeFalse()
    expect(taccelerates).toBe(0)
    expect(count("order falcon passive")).toBe(1)
  end
  it("tprio.switchTo", function()
    setup(); tprio.switchTo("lauryyn"); isClean()
    expect(cleared[1]).toBe("Froedine>Lauryyn@0") -- the round at the old target leaves the queue before anything else goes out
  end)
  it("switchTarget", function()
    setup(); matches = { "", "lauryyn" }; switchTarget("lauryyn"); isClean()
  end)
  it("no order for a falcon that attacks nobody (2026-12-22: 10 of them were refused by another player's falcon)", function()
    setup(); falconattack = false; matches = { "", "lauryyn" }; switchTarget("lauryyn")
    expect(target).toBe("Lauryyn"); expect(count("order falcon passive")).toBe(0)
  end)
  it("two switches while off balance: the held pet order does not keep the round at the first man", function()
    setup()
    dofile(SCR .. "ataxia/003_Queueing_Related.lua")
    for _, extra in ipairs({ "order falcon passive", "order hyena passive", "avoid physical" }) do
      target, falconattack = "Froedine", true
      ataxia_roundHeld(extra, "balance"); ataxia_roundHeld("underhand froedine", "balance")
      sent = {}; tprio.switchTo("lauryyn")
      expect(sent[1]).toBe("clearqueue all")
      expect(count("order falcon passive")).toBe(1)
    end
    target = "Froedine" -- another pet's order is the player's own: the queue is kept, as before
    ataxia_roundHeld("order entourage passive", "balance"); ataxia_roundHeld("underhand froedine", "balance")
    sent = {}; tprio.switchTo("lauryyn")
    expect(count("clearqueue all")).toBe(0)
  end)
  it("no GMCP status yet, no fracture code: no error", function()
    setup(); gmcp, twohanded_resetFractures = {}, nil
    ataxia_isClass = function() return false end
    ataxia_resetForNewTarget()
    expect(ataxiaTemp.parriedLimb).toBe("none")
  end)
end)

describe("a pet that was on cooldown when we logged off is ready at the next login", function()
  local HOME = "/tmp/claims_mudlet"
  local function loadWith(saved)
    world()
    local disk = saved
    getMudletHomeDir = function() return HOME end
    table.load = function(path, t) if path:find("asher", 1, true) then for k, v in pairs(disk) do t[k] = v end end end
    table.save = function() end
    io.exists = function() return true end
    local realOpen, realLoadfile = io.open, loadfile
    ataxiaNDB_Install = function() ataxiaNDB = { players = {} } end
    deepcopy = function(t) return t end
    _ataxia_backup = {}
    dofile(SCR .. "001_Save_Load_Settings.lua")
    io.open = function(_, mode)
      if mode == "r" or mode == "rb" then return { read = function() return 'return {{["__version"]=1}}' end, close = function() end } end
      return { write = function() end, close = function() end }
    end
    loadfile = function() return function() return { { __version = 1 } } end end
    local good, why = pcall(ataxia_loadSettings)
    io.open, loadfile = realOpen, realLoadfile
    if not good then error(why) end
  end
  local FLAGS = { "hyenaMaulReady", "falconRakeReady", "swarmDevourReady" }
  local function saved() return { hyenaMaulReady = false, falconRakeReady = false, swarmDevourReady = false, fromDisk = true } end
  it("all three", function()
    ataxiaBasher_hyenaMaulTimer, ataxiaBasher_falconRakeTimer = nil, nil
    loadWith(saved())
    expect(ataxiaBasher.fromDisk).toBeTrue()
    for _, f in ipairs(FLAGS) do expect(ataxiaBasher[f]).toBeTrue() end
  end)
  it("not while a timer of this session runs", function()
    ataxiaBasher_hyenaMaulTimer, ataxiaBasher_falconRakeTimer = 11, 12
    loadWith(saved())
    expect(ataxiaBasher.hyenaMaulReady).toBeFalse(); expect(ataxiaBasher.falconRakeReady).toBeFalse()
    expect(ataxiaBasher.swarmDevourReady).toBeTrue()
    ataxiaBasher_hyenaMaulTimer, ataxiaBasher_falconRakeTimer = nil, nil
  end)
end)

describe("guilt that ended without a Remove", function()
  local function setup()
    world()
    Algedonic = nil
    dofile(SCR .. "004_Aff_gains_losses.lua")
    zgui, Algedonic = nil, { ApplySwaps = function() end, Prioritize = function() end, mystack = {}, Count_My_Affs = function() return 0 end, Stack_My_Affs = function() end }
    ataxia_clotListed, ataxia_hiddenRemoved, ataxiaBasher_diagnoseAnswered = nil, nil, nil
    ataxia_lockBreak = ataxia_lockBreak or function() end
  end
  local function list(...)
    local l = {}
    for _, a in ipairs({ ... }) do l[#l + 1] = { name = a } end
    gmcp.Char.Afflictions = { List = l }
    afflictionList()
  end
  it("the first full list without it turns FOCUS on again, once; a list with it does not", function()
    setup(); gmcp.Char.Afflictions = { Add = { name = "guilt" } }; gotAff()
    expect(count("curing focus off")).toBe(1)
    list("guilt", "asthma"); expect(count("curing focus on")).toBe(0)
    ataxiaTemp = {}                       -- a new session: only the saved mark is left
    list("asthma"); expect(count("curing focus on")).toBe(1)
    list(); expect(count("curing focus on")).toBe(1)
  end)
  it("a list with no guilt before sends nothing", function()
    setup(); list("asthma"); expect(#sent).toBe(0)
  end)
end)

describe("the tower map: a walk by click, and a swap of targets that a pull cuts", function()
  local function setup()
    world()
    get_Battlerage = function() end
    ataxiaBasher.inMnemosyne = true
    for _, p in ipairs({ "ataxia/003_Queueing_Related.lua", "basher/001_Bashing_Functions.lua", "mnemosyne/005_Ripple_Map.lua",
      "mnemosyne/008_Explorer.lua", "mnemosyne/009_Swarm_Tactics.lua" }) do dofile(SCR .. p) end
    ataxia.mnemosyne.echo = function() end
    ataxia.mnemosyne._cfg = function() return { swarm = { enabled = true, threshold = 3 } } end
  end
  it("north then east: the first arrival is north, and the east door is still to be walked", function()
    setup()
    local MAP = ataxia.mnemosyne.map
    local src = assert(io.open(SCR .. "mnemosyne/006_Ripple_Map_Window.lua", "r")); local body = src:read("*a"); src:close()
    assert((loadstring or load)("local MAP = ataxia.mnemosyne.map\n" .. assert(body:match("(function MAP%.walkTo%(num%).-\nend)\n"))))()
    MAP.reset()
    MAP.onRoom(1, "A", { north = 2, east = 0 }, nil)
    MAP.onRoom(2, "B", { south = 1, east = 3 }, "north")
    MAP.onRoom(3, "C", { west = 2 }, "east")
    MAP.onRoom(2, "B", { south = 1, east = 3 }, "west")
    MAP.onRoom(1, "A", { north = 2, east = 0 }, "south")
    send = function(c) sent[#sent + 1] = c; MAP._captureSend(c) end
    MAP.walkTo(3)
    expect(#sent).toBe(2)
    expect(MAP._lastMoveDir).toBe("north")
    MAP.onRoom(2, "B", { south = 1, east = 3 }, MAP._lastMoveDir)
    local open = false
    for _, d in pairs(MAP.unexploredExits(1) or {}) do if d == "east" then open = true end end
    expect(open).toBeTrue()
  end)
  it("the pull drops the swap with its timer", function()
    setup()
    ataxiaTemp.retarget, ataxiaTemp.retargetsecond, ataxiaTemp.mobshieldtimer = 7, true, tempTimer(4, function() end)
    ataxia.mnemosyne.swarm._onPullSent()
    expect(ataxiaTemp.mobshieldtimer).toBeNil()
    expect(ataxiaTemp.retarget).toBeNil(); expect(ataxiaTemp.retargetsecond).toBeNil()
  end)
end)

end)

table.contains, table.load, table.save, io.exists = keepContains, keepLoad, keepSave, keepExists
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
