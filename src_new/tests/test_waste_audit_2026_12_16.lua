--- test_waste_audit_2026_12_16.lua -- the waste audit of 2026-12-16 (v4.7.708).
--
-- Each describe is one item: (1) no malachite on a PvE prone, and the basher's stand no longer shadowed;
-- (2) the PvE keep-list (deffing/008): list writes, direct raises, the deaf/blind keeper; (3) no GET GOLD on the
-- Prosperian attractor's line; (4) METABOLISE in PvP only; (11) no ENDURE while the bash curing set is on;
-- (16) harrying, lifesteal and hawkstep take no priority. The counts behind each are OURS (the four wades of
-- 2026-12-15/16) and sit in the CHANGELOG entry of v4.7.708.

local mock = require("mock_mudlet")

table.contains = table.contains or function(t, val)
  for _, v in pairs(t) do if v == val then return true end end
  return false
end

-- Every global this file replaces, restored at the end (the suite shares one Lua state).
local NAMES = {
  "ataxia", "ataxiaTemp", "ataxiaBasher", "gmcp", "Algedonic", "ataxia_boxEcho", "ataxia_isClass", "retardationOn",
  "retardationOff", "getdirectionn", "random_direction", "ataxia_facingClass", "ataxia_decision", "ataxia_artefact",
  "ataxiaEcho", "isDefenceForCurrentClass", "checkSSCErrors", "getEpoch", "ataxia_sendCuringPriority",
  "ataxia_bashProfileActive", "ataxia_isMaintainer", "LEVITICUS", "line", "ataxia_saveSettings", "send", "cecho",
  "ataxia_lockBreak", "ataxiaNDB_getClass", "ataxia_tryVultureTalon", "expandAlias",
  "raiseEvent", "classDetect", "ataxiaTables", "ataxia_switchCuringsetSend", "ataxia_isFriend", "target",
  "ataxia_curingsetHas", "ataxiaPrioSets", "ataxia_prioBashReleased", "engaged", "ataxiaDanger", "matches",
  "ataxia_RoomContents_Update", "ataxia_Update_RoomContents", "mob_isHere", "ataxiaBasher_invalidateStormhammer",
  "ataxiaBasher_isMount", "atempDenizens", "waterGuards", "ataxia_permanentAff",
}
local saved = {}
for _, n in ipairs(NAMES) do saved[n] = _G[n] end

local sent, rows = {}, {}
send = function(c) sent[#sent + 1] = c end
cecho = function() end
ataxiaEcho = function() end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = tostring(sys) .. "|" .. tostring(action) .. "|" .. tostring(why) end
local NOW = 500000
getEpoch = function() return NOW end
ataxia_sendCuringPriority = function(c) sent[#sent + 1] = c end
ataxia_boxEcho, ataxia_isClass = function() end, function() return false end
retardationOn, retardationOff, getdirectionn, random_direction = function() end, function() end, function() end, "north"
ataxia_facingClass = function() return nil end
ataxia_lockBreak, ataxia_tryVultureTalon, expandAlias = function() end, function() end, function() end
ataxiaNDB_getClass = function() return "" end
Algedonic = { ApplySwaps = function() end, RestoreSwaps = function() end, Prioritize = function() end,
  Stack_My_Affs = function() end, Count_My_Affs = function() return 0 end, AffCount = 0,
  aeonUp = function() return false end }
local flying, attractor, bashSet, csKnown = true, true, false, true
ataxia_artefact = function(p)
  if p == "flying" and flying then return { name = "a ring of flying" } end
  if p == "gold_attractor" and attractor then return { name = "a Prosperian attractor" } end
  return nil
end
local csMissing = {}
ataxia_curingsetHas = function(n) if csMissing[n] then return false end return csKnown end -- the set list as read
ataxiaPrioSets, ataxia_prioBashReleased = nil, nil
ataxia_saveSettings = function() end

ataxia = { afflictions = {}, defences = {}, vitals = {}, settings = {} }
ataxiaTemp = {}
ataxiaBasher = { enabled = false, inMnemosyne = false }
gmcp = { Char = { Afflictions = { Add = { name = "" }, Remove = { "" }, List = {} }, Status = { class = "Bard" } } }

local S = "src_new/scripts/levi_ataxia/levi/ataxia/"
dofile(S .. "deffing/008_PvE_Defences.lua")
dofile(S .. "ataxia/008_Bash_Curing_Profile.lua") -- the real profile: ataxia_bashProfileActive, Off, Rearm
dofile(S .. "deffing/001_Defence_API.lua")
dofile(S .. "deffing/002_Deffing_Up.lua")
dofile(S .. "deffing/007_Sense_Keepers.lua")
dofile(S .. "004_Aff_gains_losses.lua")
dofile(S .. "misc_scripts/038_Own_Items.lua")
isDefenceForCurrentClass = function() return true end

local function reset(pve)
  sent, rows = {}, {}
  NOW = NOW + 100
  ataxia.afflictions, ataxia.defences = {}, {}
  ataxiaTemp = {}
  -- "bashset": in the tower with the bash curing set in force (the only set that holds the short list).
  ataxiaBasher.enabled, ataxiaBasher.inMnemosyne = pve == "basher", pve == "tower" or pve == "bashset"
  flying, attractor, bashSet, csKnown = true, true, pve == "bashset", true
  csMissing = {}
  ataxia.settings = {
    separator = ";",
    defences = {
      current = "bard",
      defup = { bard = { blindness = true, deafness = true, lifevision = true, shroud = true, deathsight = true,
        levitation = true, cloak = true, mindseye = true, insomnia = true, harrying = true } },
      keepup = { bard = {} },
    },
    have = {},
    bashcuring = { enabled = true, installed = true, prioRev = ataxiaBashProfile.PRIO_REV, setname = "bash", active = bashSet, restoreTo = "normal" }, -- prioRev: the current revision (008 PRIO_REV), so no migration runs here
  }
end

local function has(pat)
  for _, c in ipairs(sent) do if c:find(pat, 1, true) then return true end end
  return false
end

local function prone()
  gmcp.Char.Afflictions.Add = { name = "prone" }
  gotAff()
end

describe("waste 1: malachite on a prone in PvP only; the basher's stand is not shadowed", function()
  it("bashing: no malachite, the stand goes, one decision row", function()
    reset("basher")
    prone()
    expect(has("smoke malachite")).toBeFalse()
    expect(has("queue prepend eqbal stand")).toBeTrue()
    prone()
    local n = 0
    for _, r in ipairs(rows) do if r:find("skip malachite", 1, true) then n = n + 1 end end
    expect(n).toBe(1)
  end)

  it("in the tower with the basher off: no malachite and no stand", function()
    reset("tower")
    prone()
    expect(has("smoke malachite")).toBeFalse()
    expect(has("queue prepend eqbal stand")).toBeFalse()
  end)

  it("PvP: the malachite goes as before", function()
    reset(nil)
    prone()
    expect(has("smoke malachite")).toBeTrue()
    expect(has("queue prepend eqbal stand")).toBeFalse()
  end)

  -- Issue #182: SIT is "prone" in GMCP, and the smoke broke off a Shaman's communion.
  it("issue #182: a SIT of our own brings no malachite; a knockdown does, also right after one", function()
    for _, c in ipairs({ "sit", "SIT", "perform rite;sit;commune" }) do
      reset(nil)
      ataxia_sitSent(c); NOW = NOW + 0.3
      prone()
      expect(has("smoke malachite")).toBeFalse()
      ataxia.afflictions.prone = nil
      prone()                                   -- the mark is used up
      expect(has("smoke malachite")).toBeTrue()
    end
    reset(nil)
    ataxia_sitSent("sit"); NOW = NOW + 1.1      -- an old SIT (refused): this is a knockdown
    prone()
    expect(has("smoke malachite")).toBeTrue()
    for _, c in ipairs({ "sit;stand", "situation", "say sit", "commune", "queue add eqbal sit", "queue add free commune;sit" }) do
      reset(nil)
      ataxia_sitSent(c); prone()
      expect(has("smoke malachite")).toBeTrue()
    end
    reset(nil)
    ataxia.settings.separator = "||"
    ataxia_sitSent("||sit||commune"); prone()
    expect(has("smoke malachite")).toBeFalse()
  end)

  it("issue #182: a SIT while prone marks nothing; a prone under aeon uses the mark up; no ataxiaTemp is no error", function()
    reset(nil)
    ataxia.afflictions.prone = true
    ataxia_sitSent("sit")
    ataxia.afflictions.prone = nil               -- we stood up, and a knockdown comes
    prone()
    expect(has("smoke malachite")).toBeTrue()
    reset(nil)
    ataxia.afflictions.aeon = true
    ataxia_sitSent("sit"); prone()
    ataxia.afflictions.aeon, ataxia.afflictions.prone = nil, nil
    expect(has("smoke malachite")).toBeFalse()
    prone()
    expect(has("smoke malachite")).toBeTrue()
    reset(nil)
    ataxiaTemp = nil
    ataxia_sitSent("sit"); prone()
    expect(has("smoke malachite")).toBeFalse()
  end)

  -- v4.7.800: combatQueue sends its `stand` only when it knows of a need (ataxia/003, ataxia_idleNeeded). No line of KNEEL is
  -- captured, nor what GMCP says then.
  it("a KNEEL of ours asks for a stand; a queued one, a SIT and another word do not", function()
    for cmd, want in pairs({ ["kneel"] = true, ["Kneel;pray"] = true, ["queue add free kneel"] = false, ["sit"] = false,
                             ["say kneel"] = false }) do
      reset(nil)
      ataxiaTemp.mustStand = nil
      ataxia_sitSent(cmd)
      expect(ataxiaTemp.mustStand == true).toBe(want)
    end
    ataxiaTemp.mustStand = nil
  end)

  it("issue #182: the script registers the send event, and its handler takes the command as the second argument", function()
    local reg, kill = registerAnonymousEventHandler, killAnonymousEventHandler
    local got, n, killed = nil, 0, {}
    registerAnonymousEventHandler = function(ev, fn)
      if ev == "sysDataSendRequest" then got, n = fn, n + 1 end
      return "id-" .. ev
    end
    killAnonymousEventHandler = function(id) killed[#killed + 1] = id end
    reset(nil)
    local ok, err = pcall(function()
      dofile(S .. "004_Aff_gains_losses.lua")
      dofile(S .. "004_Aff_gains_losses.lua")    -- a reload leaves one handler
    end)
    registerAnonymousEventHandler, killAnonymousEventHandler = reg, kill
    if not ok then error(err, 0) end
    expect(n).toBe(2)
    expect(killed[1]).toBe("id-sysDataSendRequest"); expect(#killed).toBe(1)
    got("sysDataSendRequest", "sit")             -- Mudlet: the event's name, then the command
    prone()
    expect(has("smoke malachite")).toBeFalse()
  end)

  it("issue #182: the real communion's command marks the sit (shaman.commune, the send event)", function()
    local savedShaman, savedSep = shaman, cmd_sep
    reset(nil)
    ataxia.settings = ataxia.settings or {}
    ataxia.settings.separator = ";"
    local src = io.open("src_new/scripts/levi_ataxia/levi/ataxia/shaman_system/003_Binding_functions.lua"):read("*a")
    shaman = { settings = { precommune = "" }, spiritlore = {} }
    local ok, err = pcall(function()
      assert(loadstring(assert(src:match("\nfunction shaman%.commune%(%)\n.-\nend\n"))))()
      shaman.commune()
      ataxia_sitSent(sent[#sent])               -- sysDataSendRequest in the client
      prone()
    end)
    shaman, cmd_sep = savedShaman, savedSep
    if not ok then error(err, 0) end
    expect(sent[1]).toBe(";sit;commune")
    expect(has("smoke malachite")).toBeFalse()
  end)

  it("aeon: no malachite, and the basher still stands", function()
    reset(nil)
    ataxia.afflictions.aeon = true
    prone()
    expect(has("smoke malachite")).toBeFalse()
    reset("basher")
    ataxia.afflictions.aeon = true
    prone()
    expect(has("queue prepend eqbal stand")).toBeTrue()
  end)
end)

describe("waste 2: the PvE keep-list", function()
  it("a bash write leaves the six out and keeps cloak, mindseye and insomnia", function()
    reset("bashset")
    ataxia_reapplyDefencePriorities(true)
    local w = sent[#sent]
    for _, d in ipairs({ "blindness", "deafness", "lifevision", "shroud", "deathsight", "levitation" }) do
      expect(w:find(" " .. d .. " 25", 1, true) == nil).toBeTrue()
    end
    for _, d in ipairs({ "cloak", "mindseye", "insomnia" }) do
      expect(w:find(" " .. d .. " 25", 1, true) ~= nil).toBeTrue()
    end
    expect(#rows).toBe(1)
    ataxia_reapplyDefencePriorities(true)
    expect(#rows).toBe(1) -- once per change, not per write
  end)

  it("a PvP write keeps every one", function()
    reset(nil)
    ataxia_reapplyDefencePriorities(false)
    local w = sent[#sent]
    for _, d in ipairs({ "blindness", "deafness", "lifevision", "shroud", "deathsight", "levitation", "cloak" }) do
      expect(w:find(" " .. d .. " 25", 1, true) ~= nil).toBeTrue()
    end
    expect(#rows).toBe(0)
  end)

  it("levitation stays without a flying power", function()
    reset("bashset")
    flying = false
    ataxia_reapplyDefencePriorities(true)
    expect(sent[#sent]:find(" levitation 25", 1, true) ~= nil).toBeTrue()
  end)

  it("the switch off keeps them all", function()
    reset("bashset")
    ataxia_pveDefenceCommand("off")
    ataxia_reapplyDefencePriorities(true)
    expect(sent[#sent]:find(" blindness 25", 1, true) ~= nil).toBeTrue()
    ataxia_pveDefenceCommand("on")
    ataxia_pveDefenceCommand("add", "cloak")
    ataxia_reapplyDefencePriorities(true)
    expect(sent[#sent]:find(" cloak 25", 1, true) == nil).toBeTrue()
  end)

  it("a defup on the bash set writes the short list and raises no shroud, lifevision or deathsight", function()
    reset("bashset")
    systemDefup("bard")
    expect(has(" blindness 25")).toBeFalse()
    expect(has(" mindseye 25")).toBeTrue()
    sent = {}
    checkSSCErrors()
    expect(has("shroud")).toBeFalse()
    expect(has("lifevision")).toBeFalse()
    expect(has("deathsight")).toBeFalse()
    reset(nil)
    checkSSCErrors()
    expect(has("queue add free shroud")).toBeTrue()
    expect(has("deathsight")).toBeTrue()
  end)

  it("a Monk's deaf keeper rests on the bash set and works in PvP", function()
    reset("bashset")
    gmcp.Char.Status.class = "Monk"
    ataxia_senseKeepTick()
    expect(has("deaf")).toBeFalse()
    expect(has("blind")).toBeFalse()
    reset(nil)
    ataxia_senseKeepTick()
    expect(has("deaf")).toBeTrue()
    gmcp.Char.Status.class = "Bard"
  end)
end)

describe("waste 3: no GET GOLD on the attractor's line", function()
  local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/009_GET_GOLD.lua"
  local ATTR = "A large pile of sovereigns spills from the corpse, flying into your hands before they can reach the ground."

  it("the attractor's line sends only the put", function()
    reset("basher")
    LEVITICUS = nil
    ataxia_isMaintainer = function() return false end
    line = ATTR
    dofile(TRIG)
    expect(has("get gold")).toBeFalse()
    expect(has("put gold in")).toBeTrue()
    expect(rows[1]:find("gold|skip get gold", 1, true) ~= nil).toBeTrue()
  end)

  it("a plain spill still gets the gold", function()
    reset("basher")
    ataxia_isMaintainer = function() return false end
    line = "A large pile of sovereigns spills from the corpse."
    dofile(TRIG)
    expect(has("get gold")).toBeTrue()
  end)

  it("the attractor trigger clears the coin GMCP added in the same moment", function()
    reset("basher")
    ataxiaTemp.goldInRoom, ataxiaTemp.goldInRoomAt = true, NOW -- the coin of this same moment
    target = "x"
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/014_Prosperian_Attractor_Gold.lua")
    expect(ataxiaTemp.goldInRoom).toBeFalse()
    target = nil
  end)
end)

describe("waste 4: METABOLISE in PvP only", function()
  it("bashing, the tower and gowade send none; PvP and a typed one do", function()
    reset("basher")
    expect(ataxia_metabolise("defup")).toBeFalse()
    reset("tower")
    expect(ataxia_metabolise("login")).toBeFalse()
    reset(nil)
    ataxiaTemp.goWade = { stage = "defup" }
    expect(ataxia_metabolise("defup")).toBeFalse()
    expect(has("metabolise")).toBeFalse()
    reset(nil)
    expect(ataxia_metabolise("defup")).toBeTrue()
    reset("basher")
    expect(ataxia_metabolise("set")).toBeTrue()
  end)
end)

describe("waste 11: no ENDURE while the bash curing set is on", function()
  it("skips both halves with the set on, sends both without it", function()
    reset("bashset")
    gmcp.Char.Afflictions.Add = { name = "paralysis" }
    gotAff()
    gmcp.Char.Afflictions.Remove = { "paralysis" }
    lostAff()
    expect(has("endure")).toBeFalse()
    reset(nil)
    gmcp.Char.Afflictions.Add = { name = "paralysis" }
    gotAff()
    gmcp.Char.Afflictions.Remove = { "paralysis" }
    lostAff()
    expect(has("endure")).toBeTrue()
    expect(has("endure stop")).toBeTrue()
  end)
end)

describe("waste 16: no priority for a defence the game refuses one", function()
  it("harrying, lifesteal and hawkstep are left out of the write", function()
    expect(ataxia_defenceTakesPriority("harrying")).toBeFalse()
    expect(ataxia_defenceTakesPriority("lifesteal")).toBeFalse()
    expect(ataxia_defenceTakesPriority("hawkstep")).toBeFalse()
    expect(ataxia_defenceTakesPriority("cloak")).toBeTrue()
  end)
end)

describe("second review of v4.7.706: the short list lives only in the bash set", function()
  local function fullIn(w) return w:find(" blindness 25", 1, true) ~= nil and w:find(" lifevision 25", 1, true) ~= nil end
  local function anyFull() for _, c in ipairs(sent) do if fullIn(c) then return true end end return false end

  it("no bash set: a class-set switch, a defup and the keepers in the tower keep every defence", function()
    reset("tower")
    ataxiaBasher.enabled = true
    ataxia_reapplyDefencePriorities() -- classDetect's switchSend passes nothing
    expect(fullIn(sent[#sent])).toBeTrue()
    sent = {}
    systemDefup("bard")
    expect(has(" blindness 25")).toBeTrue()
    sent = {}
    checkSSCErrors()
    expect(has("lifevision")).toBeTrue()
    gmcp.Char.Status.class = "Monk"
    sent = {}
    ataxia_senseKeepTick()
    expect(has("deaf")).toBeTrue()
    gmcp.Char.Status.class = "Bard"
  end)

  it("`basher enabled` writes no list of its own", function()
    expect(ataxia_pveStarted).toBeNil()
    expect(ataxiaPveDefenceHandlers).toBeNil()
    expect(type(ataxiaTemp.pveDefenceHandlers) == "table" or ataxiaTemp.pveDefenceHandlers == nil).toBeTrue()
  end)

  it("the real order of a first hit: the switch writes the whole list, the event sends the owed METABOLISE", function()
    reset("basher")
    ataxia_metabolise("defup")
    expect(ataxiaTemp.metaboliseOwed).toBeTrue()
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect.state.enabled, classDetect.state.currentCuringset = true, "normal"
    classDetect.state.lastSwitchTime, classDetect.state.attackers = 0, {}
    classDetect.config.echoSwitches = false
    ataxia_switchCuringsetSend = function(to) sent[#sent + 1] = "curingset switch " .. to end
    ataxia_isFriend = function() return false end
    local events = {}
    raiseEvent = function(ev, ...)
      events[#events + 1] = ev
      if ev == "attacker class detected" then ataxia_pveAttacked() end
    end
    sent = {}
    local was = line
    line = "Arcturus slashes into you with a Scimitar of Eagles!" -- a blow names us; in a hunt a class line that does not is no attack (2026-12-24)
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    line = was
    expect(events[#events]).toBe("attacker class detected")
    expect(anyFull()).toBeTrue()
    expect(has("metabolise paralysis")).toBeTrue()
  end)

  it("the basher stops outside the tower: the owed METABOLISE once; inside the tower nothing", function()
    reset("tower")
    ataxiaTemp.metaboliseOwed = true
    ataxia_pveEnded()
    expect(#sent).toBe(0)
    reset("basher")
    ataxia_metabolise("defup")
    ataxiaBasher.enabled = false
    ataxia_pveEnded()
    expect(has("metabolise paralysis")).toBeTrue()
    sent = {}
    ataxia_pveEnded()
    expect(#sent).toBe(0)
  end)

  it("login: the whole list once for every class, never over the bash set", function()
    reset(nil)
    expect(ataxia_pveLoginList()).toBeTrue()
    expect(anyFull()).toBeTrue()
    sent = {}
    expect(ataxia_pveLoginList()).toBeFalse()
    expect(#sent).toBe(0)
    reset("bashset")
    expect(ataxia_pveLoginList()).toBeFalse()
    expect(#sent).toBe(0)
  end)
end)

describe("review of v4.7.706: the stand, astralvision, the gold and the tattoos", function()
  it("no stand while paralysed or on a bad leg (the shield's own leg test)", function()
    local realNo = ataxiaBasher_proneNoShield
    ataxiaBasher_proneNoShield = function() return ataxia.afflictions.damagedleftleg and "prone on a bad leg" or nil end
    reset("basher")
    ataxia.afflictions.damagedleftleg = true
    prone()
    expect(has("queue prepend eqbal stand")).toBeFalse()
    ataxiaBasher_proneNoShield = realNo
    reset("basher")
    ataxia.afflictions.paralysis = true
    prone()
    expect(has("queue prepend eqbal stand")).toBeFalse()
  end)

  it("an Occultist raises no astralvision on the bash set, and does in PvP", function()
    local realIs = ataxia_isClass
    ataxia_isClass = function(c) return c == "occultist" end
    reset("bashset")
    checkSSCErrors()
    expect(has("astralvision")).toBeFalse()
    reset(nil)
    checkSSCErrors()
    expect(has("astralvision")).toBeTrue()
    ataxia_isClass = realIs
  end)

  it("a groupmate's gold on the ground survives our attractor's line; the same moment's coin does not", function()
    local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/clean-up/014_Prosperian_Attractor_Gold.lua"
    reset("basher")
    target = "x"
    ataxiaTemp.goldInRoom, ataxiaTemp.goldInRoomAt = true, NOW - 5
    dofile(T)
    expect(ataxiaTemp.goldInRoom).toBeTrue()
    ataxiaTemp.goldInRoom, ataxiaTemp.goldInRoomAt = true, NOW
    dofile(T)
    expect(ataxiaTemp.goldInRoom).toBeFalse()
  end)

  it("an inventory coin neither sets nor clears the room's gold", function()
    reset("basher")
    ataxia.denizensHere, atempDenizens = {}, {}
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/update_stuff/003_ataxia_RoomContents_Update.lua")
    ataxia_Update_RoomContents = function() end
    ataxiaBasher_invalidateStormhammer, ataxiaBasher_isMount = function() end, function() return false end
    local coin = { id = "1", name = "some gold sovereigns", icon = "coin" }
    local function ev(kind, loc)
      gmcp.Char.Items = { List = { location = "room", items = {} }, [kind] = { location = loc, item = coin } }
      ataxia_RoomContents_Update("gmcp.Char.Items." .. kind)
    end
    ev("Add", "inv")
    expect(ataxiaTemp.goldInRoom == true).toBeFalse()
    ev("Add", "room")
    expect(ataxiaTemp.goldInRoom).toBeTrue()
    ev("Remove", "inv")
    expect(ataxiaTemp.goldInRoom).toBeTrue()
    ev("Remove", "room")
    expect(ataxiaTemp.goldInRoom).toBeFalse()
  end)

  it("the Rimewrought tattoo restore leaves a tattoo on the PvE list down", function()
    reset("bashset")
    ataxia.mnemosyne = {}
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua")
    local M = ataxia.mnemosyne
    M._quiet = function() return true end
    ataxiaTables = { classDefences = { tattoos = { mindseye = "mindseye", cloak = "cloak" } } }
    ataxia_pveDefenceCommand("add", "cloak")
    M._rimeTattoosOff = { "cloak", "mindseye" }
    sent = {}
    expect(M.restoreTattooKeepup()).toBeTrue()
    expect(has("mindseye 25")).toBeTrue()
    expect(has("cloak 25")).toBeFalse()
  end)
end)

describe("third review of v4.7.706: in force = active, not away, known; the attack takes his set", function()
  local function fullIn(w) return w:find(" blindness 25", 1, true) ~= nil and w:find(" lifevision 25", 1, true) ~= nil end
  local function shortIn(w) return w:find("curing priority defence ", 1, true) == 1 and w:find(" mindseye 25", 1, true) ~= nil
    and w:find(" blindness 25", 1, true) == nil end
  local function any(f) for _, c in ipairs(sent) do if f(c) then return true end end return false end

  it("away on normal (a reconnect, a two-attacker switch): every reader writes and raises the whole list", function()
    reset("bashset")
    ataxia.settings.bashcuring.away = "normal"
    expect(ataxia_pveListOn()).toBeFalse()
    systemDefup("bard")
    expect(has(" blindness 25")).toBeTrue()
    sent = {}
    ataxia_pveDefenceCommand("add", "cloak")
    expect(any(shortIn)).toBeFalse()
    sent = {}
    ataxia_reapplyDefencePriorities(true)
    expect(fullIn(sent[#sent])).toBeTrue()
    sent = {}
    checkSSCErrors()
    expect(has("lifevision")).toBeTrue()
  end)

  it("a bash set not known to exist gets no short list", function()
    reset("bashset")
    csKnown = nil
    ataxia_reapplyDefencePriorities(true)
    expect(fullIn(sent[#sent])).toBeTrue()
  end)

  it("a whole-list write while the bash set is in force stays whole", function()
    reset("bashset")
    ataxia_reapplyDefencePriorities(false)
    expect(fullIn(sent[#sent])).toBeTrue()
  end)

  local function loadDetect()
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect.state.enabled, classDetect.state.currentCuringset = true, "normal"
    classDetect.state.lastSwitchTime, classDetect.state.attackers = 0, {}
    classDetect.state.attackerName, classDetect.state.attackerClass = nil, nil
    classDetect.config.echoSwitches = false
    ataxia_switchCuringsetSend = function(to) sent[#sent + 1] = "curingset switch " .. to end
    ataxia_isFriend = function() return false end
    raiseEvent = function(ev, ...) if ev == "attacker class detected" then ataxia_pveAttacked() end end
  end

  it("the real order of a first hit on the bash set: the event releases it into his class set, whole, once", function()
    reset("bashset")
    loadDetect()
    local want = classDetect.setFor("Runewarden")
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    expect(ataxia.settings.bashcuring.active).toBeFalse()
    expect(has("curingset switch " .. want)).toBeTrue()
    expect(any(fullIn)).toBeTrue()
    expect(classDetect.state.currentCuringset).toBe(want)
    local n = #sent
    classDetect.setAttackerClass("Arcturus", "Runewarden") -- his next blow
    expect(#sent).toBe(n)
  end)

  it("the basher stops before the event: the release still goes to his class set", function()
    reset("bashset")
    loadDetect()
    classDetect.state.attackerName, classDetect.state.attackerClass = "Arcturus", "Runewarden"
    ataxia_bashProfileOff()
    expect(has("curingset switch " .. classDetect.setFor("Runewarden"))).toBeTrue()
    reset("bashset")
    loadDetect()
    ataxia_bashProfileOff() -- no attacker: the set of before the hunt
    expect(has("curingset switch normal")).toBeTrue()
  end)

end)

describe("fourth review of v4.7.706: the bash set comes back only on a safe signal", function()
  local function loadDetect()
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect.state.enabled, classDetect.state.currentCuringset = true, "normal"
    classDetect.state.lastSwitchTime, classDetect.state.attackers = 0, {}
    classDetect.state.attackerName, classDetect.state.attackerClass = nil, nil
    classDetect.config.echoSwitches = false
    ataxia_switchCuringsetSend = function(to) sent[#sent + 1] = "curingset switch " .. to end
    ataxia_isFriend = function() return false end
    raiseEvent = function(ev, ...) if ev == "attacker class detected" then ataxia_pveAttacked() end end
  end
  local function rowHas(p) for _, r in ipairs(rows) do if r:find(p, 1, true) then return true end end return false end

  it("a kiting invader: 30 s with no class line goes to normal; a wade line arms only 60 s after his blow", function()
    reset("bashset")
    loadDetect()
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    expect(ataxia.settings.bashcuring.active).toBeFalse()
    NOW = NOW + 31
    sent = {}
    classDetect.resetToNormal() -- classDetect's 30 s timer; he is still on us
    expect(has("curingset switch normal")).toBeTrue()
    expect(has("curingset switch bash")).toBeFalse()
    NOW = NOW + 4
    ataxia_bashProfileOn() -- a wade-progress line, 35 s after his blow
    expect(has("curingset switch bash")).toBeFalse()
    expect(rowHas("curing|hold|bash set not armed")).toBeTrue()
    NOW = NOW + 26 -- 61 s
    ataxia_bashProfileOn()
    expect(has("curingset switch bash")).toBeTrue()
    expect(rowHas("curing|arm bash")).toBeTrue()
  end)

  -- Until 2026-12-21 the room change itself sent `curingset switch normal`. Now his set stays 12 s (class_detect/001, "THE LEAVE
  -- HOLD"): he followed within 15 s in 31 of 75 cases. What this test guards is unchanged: a flee-walk never arms the bash set.
  it("one flee-walk room: his set for the hold, then normal, never the bash set", function()
    reset("bashset")
    loadDetect()
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    engaged = false
    classDetect.state.lastRoomNum = 1
    gmcp.Room = { Info = { num = 2 } }
    sent = {}
    classDetect.onRoomChanged()
    expect(has("curingset switch")).toBeFalse()
    classDetect.resetToNormal() -- what the hold's timer calls, 12 s later
    expect(has("curingset switch normal")).toBeTrue()
    expect(has("curingset switch bash")).toBeFalse()
    gmcp.Room = nil
  end)

  it("arming during a fight is refused, and a set armed anyway goes at his next blow", function()
    reset("basher")
    ataxia.settings.bashcuring.active = false
    loadDetect()
    local was = line
    line = "Arcturus slashes into you with a Scimitar of Eagles!"
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    line = was
    NOW = NOW + 5
    sent = {}
    ataxia_bashProfileOn() -- basher on, mid-fight
    expect(has("curingset switch bash")).toBeFalse()
    ataxia.settings.bashcuring.active, ataxia.settings.bashcuring.away = true, nil -- armed by an older build
    sent = {}
    classDetect.setAttackerClass("Arcturus", "Runewarden") -- the refresh branch
    expect(ataxia.settings.bashcuring.active).toBeFalse()
    expect(has("curingset switch " .. classDetect.setFor("Runewarden"))).toBeTrue()
  end)

  it("a missing class set: the release goes to normal with the whole list", function()
    reset("bashset")
    loadDetect()
    csMissing[classDetect.setFor("Runewarden")] = true
    classDetect.setAttackerClass("Arcturus", "Runewarden")
    expect(has("curingset switch normal")).toBeTrue()
    expect(has(" blindness 25")).toBeTrue()
  end)

  it("an away profile owns nothing, and a safe signal arms it again", function()
    reset("bashset")
    loadDetect()
    ataxia.settings.bashcuring.away = "normal"
    expect(classDetect.bashProfileOwnsCuringset()).toBeFalse()
    sent = {}
    ataxia_bashProfileOn()
    expect(has("curingset switch bash")).toBeTrue()
    expect(ataxia.settings.bashcuring.away).toBeNil()
  end)
end)

describe("fifth review of v4.7.706: every player hit, the login, and the confirmed switch", function()
  local TL = dofile("src_new/tests/trigger_lib.lua")
  local function loadDetect()
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/class_detect/001_Class_Detect_Engine.lua")
    classDetect.state.enabled, classDetect.state.currentCuringset = true, "normal"
    classDetect.state.lastSwitchTime, classDetect.state.attackers = 0, {}
    classDetect.state.attackerName, classDetect.state.attackerClass = nil, nil
    classDetect.config.echoSwitches = false
    ataxia_switchCuringsetSend = function(to) sent[#sent + 1] = "curingset switch " .. to end
    ataxia_isFriend = function() return false end
    raiseEvent = function(ev, ...) if ev == "attacker class detected" then ataxia_pveOnAttackerEvent(ev, ...) end end
  end
  local function rowHas(p) for _, r in ipairs(rows) do if r:find(p, 1, true) then return true end end return false end

  it("a 032 hit that names no class releases the bash set to normal and starts the 60 s clock", function()
    reset("bashset")
    loadDetect()
    ataxiaDanger = nil
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/036_Group_Danger.lua")
    gmcp.Char.Name = { name = "Leviticus" }
    matches = { "As Arcturus carves into you, you perceive that", "Arcturus" }
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/determine_class/032_Someone_Hit_Us.lua")
    expect(ataxia.settings.bashcuring.active).toBeFalse()
    expect(has("curingset switch normal")).toBeTrue()
    expect(has(" blindness 25")).toBeTrue()
    NOW = NOW + 30
    sent = {}
    ataxia_bashProfileOn()
    expect(has("curingset switch bash")).toBeFalse()
    gmcp.Char.Name = nil
  end)

  it("the first 60 s after a login count as a player's blow", function()
    reset("basher")
    ataxia.settings.bashcuring.active = false
    loadDetect()
    ataxiaTemp.pveLoginAt = NOW
    NOW = NOW + 10
    ataxia_bashProfileOn()
    expect(has("curingset switch bash")).toBeFalse()
    NOW = NOW + 51
    ataxia_bashProfileOn()
    expect(has("curingset switch bash")).toBeTrue()
  end)

  it("the release waits for the game's line: one retry, then the set is unknown and every defence is kept", function()
    local pats = TL.patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/815_Curing_Set_Switched.lua")
    expect(TL.anyMatches(pats, "You will now cure using the bash set.")).toBeTrue()
    reset("bashset")
    loadDetect()
    ataxia_bashProfileOff()
    expect(ataxia_bashSwitchSeen("normal")).toBeTrue() -- answered: nothing more
    expect(ataxia_bashSwitchSilent()).toBeFalse()
    reset("bashset")
    loadDetect()
    ataxia_bashProfileOff()
    expect(ataxia_bashSwitchSeen("knights")).toBeFalse() -- another set's line is no answer
    sent = {}
    expect(ataxia_bashSwitchSilent()).toBe("retry")
    expect(has("curingset switch normal")).toBeTrue()
    sent = {}
    expect(ataxia_bashSwitchSilent()).toBe("unknown")
    expect(ataxia.settings.bashcuring.setUnknown).toBeTrue()
    expect(ataxia_pveListOn()).toBeFalse()
    expect(rowHas("curing|hold|the game did not answer")).toBeTrue()
    for _, c in ipairs(sent) do expect(c:find("curing priority defence ", 1, true) == nil).toBeTrue() end
    -- unknown keeps the defences: a defup writes the whole list, the Monk's keeper raises DEAF
    systemDefup("bard")
    expect(has(" blindness 25")).toBeTrue()
    gmcp.Char.Status.class = "Monk"
    sent = {}
    ataxia_senseKeepTick()
    expect(has("deaf")).toBeTrue()
    gmcp.Char.Status.class = "Bard"
    -- the next 815 line settles it
    ataxia_bashSwitchSeen("normal")
    expect(ataxia.settings.bashcuring.setUnknown).toBeNil()
    expect(ataxia.settings.bashcuring.active).toBeFalse()
    ataxia.settings.bashcuring.setUnknown = true
    ataxia_bashSwitchSeen("bash")
    expect(ataxia.settings.bashcuring.active).toBeTrue()
    expect(ataxia_pveListOn()).toBeTrue()
  end)
end)

for _, n in ipairs(NAMES) do _G[n] = saved[n] end
target = nil
