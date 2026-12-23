-- test_commands_word_2026_12_22.lua -- v4.7.806: a command does what it says. The audit of every setup, config, basher and tower command
-- (2026-12-22) found about 40 that stored a value nobody read, read another one than the panel showed, or said "set" and changed nothing.
-- REAL aliases and REAL scripts; each world() is a new one.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local L = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"

local NOW, sent, said, saves, handlers
local function source(path)
  local f = assert(io.open(path, "rb")); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
  return src
end
local function body(path) return assert((loadstring or load)(source(path):match("%]%]%-%-\n(.*)$"), "=" .. path)) end
local function alias(path, ...) matches = { "x", ... }; body(AL .. path)() end
local function heard(what) return table.concat(said, "\n"):find(what, 1, true) ~= nil end
local function count(what) local n = 0; for _, c in ipairs(sent) do if c == what then n = n + 1 end end return n end

local function world(class)
  NOW, sent, said, saves, handlers = 5000, {}, {}, 0, {}
  getEpoch = function() return NOW end
  tempTimer, killTimer = function() return 1 end, function() return true end
  send = function(c) sent[#sent + 1] = c end
  cecho = function(a, b) said[#said + 1] = tostring(b or a) end
  echo, ataxiaEcho = cecho, cecho
  ataxia_Echo, ataxia_boxEcho, shecho = cecho, cecho, cecho
  leviEcho = function(_, t) said[#said + 1] = tostring(t) end
  queueWhy = function() end
  raiseEvent = function() end
  registerAnonymousEventHandler = function(e, fn) handlers[e] = fn; return 1 end
  killAnonymousEventHandler = function() return true end
  disableTrigger, enableTrigger = function() return true end, function() return true end
  table.contains = function(t, v) for k, x in pairs(t or {}) do if x == v or k == v then return true end end return false end
  ataxia_saveSettings = function() saves = saves + 1 end
  ataxia_isMaintainer = function() return false end
  ataxia_isClass = function(c) return c == (class or "Runewarden"):lower() end
  utf8 = { char = function() return "-" end }
  deepcopy = function(t) if type(t) ~= "table" then return t end local o = {}; for k, v in pairs(t) do o[k] = deepcopy(v) end return o end
  color_table = { red = {}, blue = {} }
  ataxia = { settings = { separator = ";", weapons = {}, use = { parry = true }, sipping = {}, defences = { current = "p", defup = { p = {} }, keepup = { p = {} } } },
    vitals = { hp = 5000, maxhp = 8000 }, afflictions = {}, defences = {}, bardStuff = {} }
  ataxiaBasher = { targetList = {} }
  ataxiaTemp = {}
  partyrelay = true
  infernalDWC, infernalGroupLock, infernalDWC2L = nil, nil, nil
  gmcp = { Room = { Info = { num = 5, area = "the Test Wood" } }, Char = { Status = { class = class or "Runewarden" }, Vitals = {} } }
end
local function slc(cfg)
  selfLimbDamage = { config = cfg or { enabled = true, autoParry = true, parryMode = "adaptive" }, gui = {} }
  dofile(SCR .. "self_limb_tracking/003_Parrying.lua")
  ataxia.parry, ataxia.parrying = "adaptive", { limb = "head", shouldparry = "left leg" }
end
local function wizard()
  dofile(SCR .. "misc_scripts/020_Setup_Wizard.lua")
  dofile(SCR .. "misc_scripts/023_Weapon_Detect.lua")
end

local ok, err = pcall(function()

describe("the automatic parry: one switch for the prompt and the rounds", function()
  it("`slc autoparry off`, `slc off`, a saved manual mode and `parryy none` each stop all three senders", function()
    world(); slc()
    expect(ataxia_autoParryOn()).toBeTrue()
    for _, off in ipairs({
      function() alias("slc/005_SLC_Toggle.lua", "autoparry off") end,
      function() alias("slc/005_SLC_Toggle.lua", "off") end,
      function() alias("slc/005_SLC_Toggle.lua", "parry manual") end,
      function() alias("combat_aliases/005_Set_Parry_Mode.lua", "none") end,
      function() ataxia.parrying = nil end,
      function() selfLimbDamage = nil end,
    }) do
      world(); slc(); off()
      expect(ataxia_autoParryOn()).toBeFalse()
    end
    local prompt, rounds = source(SCR .. "010_Prompt_Running.lua"), source(SCR .. "ataxia/003_Queueing_Related.lua")
    expect(select(2, prompt:gsub("if ataxia_autoParryOn", ""))).toBe(1); expect(select(2, rounds:gsub("if ataxia_autoParryOn", ""))).toBe(2)
  end)
  it("`slc autoparry on` after `parryy none` parries again, from the alias and from the wizard; it is saved", function()
    world(); slc()
    alias("combat_aliases/005_Set_Parry_Mode.lua", "none")
    expect(heard("until the next login")).toBeTrue()
    alias("slc/005_SLC_Toggle.lua", "autoparry on")
    expect(ataxia_autoParryOn()).toBeTrue()
    expect(saves).toBe(1)
    alias("combat_aliases/005_Set_Parry_Mode.lua", "none"); wizard()
    leviSetup.dispatch("slc autoParry on")
    expect(ataxia_autoParryOn()).toBeTrue()
  end)
  it("`slc autoparry on` and `parryy <mode>` turn on every switch, or say which one is off", function()
    world(); slc(); alias("slc/005_SLC_Toggle.lua", "autoparry off"); ataxia.parry = "manual"   -- `pll`
    alias("slc/005_SLC_Toggle.lua", "autoparry on"); expect(ataxia_autoParryOn()).toBeTrue(); expect(ataxia.parry).toBe("adaptive")
    alias("slc/005_SLC_Toggle.lua", "autoparry off"); alias("combat_aliases/005_Set_Parry_Mode.lua", "auto")
    expect(ataxia_autoParryOn()).toBeTrue(); expect(selfLimbDamage.config.autoParry).toBeTrue()
    alias("slc/005_SLC_Toggle.lua", "off"); alias("slc/005_SLC_Toggle.lua", "autoparry on")
    expect(ataxia_autoParryOn()).toBeFalse(); expect(heard("the limb counter is off")).toBeTrue()
    world(); slc(); selfLimbDamage.config.parryMode = "manual"; wizard(); leviSetup.dispatch("slc autoParry on")
    expect(ataxia_autoParryOn()).toBeFalse(); expect(heard("the parry mode is manual")).toBeTrue()
    world(); slc(); alias("slc/005_SLC_Toggle.lua", "autoparry off"); said = {}
    alias("slc/005_SLC_Toggle.lua", "parry stand"); expect(heard("slc autoparry on")).toBeTrue()
  end)
  it("a login keeps a saved manual mode", function()
    local src = source(SCR .. "login/001_Login_Function.lua")
    local line = src:match("\n(ataxia%.parry = [^\n]+)\n")
    world(); slc({ enabled = true, autoParry = true, parryMode = "manual" })
    assert((loadstring or load)(line))()
    expect(ataxia.parry).toBe("manual")
    selfLimbDamage = nil
    assert((loadstring or load)(line))()
    expect(ataxia.parry).toBe("adaptive")
  end)
end)

describe("the window of the limb counter", function()
  local function win()
    world(); slc()
    local real = source(SCR .. "self_limb_tracking/002_Track_The_Damage.lua")
    local part = real:match("(function ataxia_selfLimbWindowShown%(%).-\nfunction ataxia_toggleSelfLimbWindow%(%).-\nend\n)")
    assert((loadstring or load)(part))()
    ataxia_updateSelfLimbWindow = function() end
    ataxia_buildSelfLimbWindow = function()  -- Geyser's own two methods, and no isVisible (GeyserContainer.lua, 4.19.1 and 5.1.2)
      selfLimbDamage.gui.window = { hidden = false, hide = function(w) w.hidden = true end, show = function(w) w.hidden = false end }
    end
  end
  it("`slc gui` opens, closes and opens it: no Lua error at the second one", function()
    win()
    for _, want in ipairs({ true, false, true }) do
      alias("slc/005_SLC_Toggle.lua", "gui")
      expect(ataxia_selfLimbWindowShown()).toBe(want)
      expect(heard(want and "GUI Window: <green>ON" or "GUI Window: <red>OFF")).toBeTrue()
      said = {}
    end
  end)
  it("the wizard's guiWindow opens and closes the window, and shows the real state", function()
    win(); wizard()
    leviSetup.dispatch("slc guiWindow on")
    expect(ataxia_selfLimbWindowShown()).toBeTrue()
    selfLimbDamage.gui.window:hide()  -- its own close button
    said = {}; leviSetup.dispatch("slc guiWindow")
    expect(heard("GUI Window: <red>OFF")).toBeTrue()
    leviSetup.dispatch("slc guiWindow on"); leviSetup.dispatch("slc guiWindow off")
    expect(ataxia_selfLimbWindowShown()).toBeFalse()
  end)
end)

describe("levi setup basher: a number or a refusal", function()
  it("`fleepct 40%` is 40; rubbish and a wrong range store nothing and say so", function()
    world(); slc(); wizard()
    leviSetup.dispatch("basher fleepct 40%")
    expect(ataxiaBasher.fleeThresholdPct).toBe(40)
    expect(heard("%%")).toBeFalse()
    expect(heard("about 3200 health")).toBeTrue()
    leviSetup.dispatch("basher shieldpct 55 %"); leviSetup.dispatch("basher shieldtimer 2.5s")
    expect(ataxiaBasher.shieldThresholdPct).toBe(55); expect(ataxiaBasher.shieldTimerDefault).toBe(2.5)
    local n = saves
    for _, bad in ipairs({ "fleepct lots", "fleepct 0", "fleepct 400", "shieldpct -1", "shieldtimer 0", "flee none", "flee 0" }) do leviSetup.dispatch("basher " .. bad) end
    expect(ataxiaBasher.fleeThresholdPct).toBe(40); expect(ataxiaBasher.shieldThresholdPct).toBe(55); expect(ataxiaBasher.shieldTimerDefault).toBe(2.5)
    expect(saves).toBe(n)
  end)
  it("the two panels show the line that is read, not the health number of an older command", function()
    world(); slc(); wizard()
    ataxia_sipLine = function() return 80 end
    ataxia_selfLimbWindowShown, ataxia_relayChoice = function() return false end, function() return true end
    ataxiaBasher.fleeThreshold, ataxiaBasher.fleeThresholdPct = 1000, 40
    for _, page in ipairs({ "basher", "status" }) do
      said = {}; leviSetup.dispatch(page)
      expect(heard("40%") and heard("about 3200 health")).toBeTrue()
      expect(heard("1000")).toBeFalse()
    end
  end)
  it("`bash threshold 0` is refused", function()
    world(); local got = 0
    ataxiaBasher_setFleeHp = function() got = got + 1; return 30 end
    alias("configs/004_Set_Flee_Threshold.lua", "0"); expect(got).toBe(0)
    alias("configs/004_Set_Flee_Threshold.lua", "2400"); expect(got).toBe(1); expect(saves).toBe(1)
  end)
end)

describe("the party relay", function()
  local function relay() world(); setNormalSip = function() end; setRetardationSip = setNormalSip; retardationDownCheck = setNormalSip
    dofile(SCR .. "misc_scripts/004_Retardation_Management.lua") end
  it("`relay` off is stored and comes back with the settings", function()
    relay(); alias("movement/015_relay_off.lua")
    expect(partyrelay).toBeFalse(); expect(ataxia.settings.partyrelay).toBeFalse(); expect(saves).toBe(1)
    partyrelay = true   -- a restart of Mudlet
    handlers["ataxia system loaded"]()
    expect(partyrelay).toBeFalse()
  end)
  it("typed while we are slowed: the choice waits, and the end of the slow keeps it", function()
    relay(); retardationOn(); expect(partyrelay).toBeFalse()
    alias("movement/015_relay_off.lua")
    expect(ataxia_relayChoice()).toBeFalse()
    retardationOff(); expect(partyrelay).toBeFalse()
    retardationOn(); wizard(); leviSetup.dispatch("combat partyrelay on")
    expect(partyrelay).toBeFalse()
    retardationOff(); expect(partyrelay).toBeTrue()
  end)
  it("off: a trigger that asks the one gate stays quiet, and our kill is not called", function()
    local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
    local function calls(file, ...)
      sent = {}; line, target, matches = "x", "Bob", { ... }
      body(TRG .. file)()
      local n = 0; for _, c in ipairs(sent) do if c:find("^pt ") then n = n + 1 end end
      return n
    end
    world(); dofile(SCR .. "016_Targeting_Functions.lua")
    isTargeted = function(n) return n == target end
    ataxia.channels = { party = "party" }; ataxia.settings.pvePartyCalls = false; ataxiaBasher.enabled = false
    for _, on in ipairs({ true, false }) do
      partyrelay = on
      expect(ataxia_partyCallAllowed("Bob")).toBe(on)
      expect(calls("197_Morningstar_Parry_Left_Leg.lua", "x", "Bob")).toBe(on and 1 or 0)
    end
    partyrelay = nil; expect(ataxia_partyCallAllowed("Bob")).toBeTrue()
    local slain = source(TRG .. "401_Target_Has_Died.lua"):match("(\tif partyrelay ~= false [^\n]+)")
    for _, on in ipairs({ true, false }) do partyrelay, sent, name = on, {}, "Bob"; assert((loadstring or load)(slain))(); expect(#sent).toBe(on and 1 or 0) end
  end)
  it("off: no target call of ours goes to the party", function()
    for _, f in ipairs({ L .. "mage/006_Target_Priority.lua", SCR .. "016_Targeting_Functions.lua", SCR .. "genrunning/002_search_targets.lua" }) do
      for line in source(f):gmatch("[^\n]+") do
        if line:find('send("pt Target: ', 1, true) or line:find('send("pt SWITCHING', 1, true) then
          expect(line:find("partyrelay ~= false", 1, true) ~= nil).toBeTrue()
        end
      end
    end
  end)
end)

describe("levi setup weapons", function()
  it("swap: the saved IDs without a scan, the waiting ones after one; saved at once, and the Infernal copies follow", function()
    world(); slc(); wizard()
    infernalDWC = { config = {} }
    ataxia.settings.weapons = { weapon1 = "scimitar1", weapon2 = "scimitar2" }
    leviSetup.dispatch("weapons swap Weapon1 weapon2")
    expect(ataxia.settings.weapons.weapon1).toBe("scimitar2"); expect(ataxia.settings.weapons.weapon2).toBe("scimitar1")
    expect(infernalDWC.config.weapon1).toBe("scimitar2"); expect(saves).toBe(1)
    ataxiaTemp.weaponSuggested = { weapon1 = "scimitar7" }
    leviSetup.dispatch("weapons swap weapon1 weapon2")
    expect(ataxia.settings.weapons.weapon2).toBe("scimitar7")
    leviSetup.dispatch("weapons confirm")   -- does not put the old order back
    expect(ataxia.settings.weapons.weapon2).toBe("scimitar7")
    local n = saves
    ataxia.weaponDetect.suggested = { weapon1 = "old1", weapon2 = "old2" }   -- a scan of an earlier session, read back from the save
    leviSetup.dispatch("weapons confirm"); expect(ataxia.settings.weapons.weapon1).toBe("scimitar1"); expect(saves).toBe(n)
    leviSetup.dispatch("weapons swap mstar1 mstar2"); expect(heard("Nothing to swap")).toBeTrue(); expect(saves).toBe(n)
  end)
  it("set: any case, only a slot that some code reads, and a waiting scan does not undo it", function()
    world(); slc(); wizard()
    ataxiaTemp.weaponSuggested = { staff = "staff1" }
    leviSetup.dispatch("weapons set STAFF staff9"); expect(ataxia.settings.weapons.staff).toBe("staff9")
    leviSetup.dispatch("weapons confirm"); expect(ataxia.settings.weapons.staff).toBe("staff9")
    leviSetup.dispatch("weapons set baxe battleaxe4"); expect(ataxia.settings.weapons.battleaxe).toBe("battleaxe4")
    leviSetup.dispatch("weapons set rapier rapier5"); expect(ataxia.settings.weapons.rapier).toBeNil(); expect(heard("No slot")).toBeTrue()
  end)
end)

describe("levi setup ndb and class", function()
  it("a colour, the switch and the priority repaint the names at once; a wrong word stores nothing", function()
    world(); slc(); wizard()
    local painted = 0
    ataxiaNDB_loadHighlights = function() painted = painted + 1 end
    ataxiaNDB = { highlighting = { Mhaldor = "blue" }, highlightNames = true, highlightPriority = "city" }
    leviSetup.dispatch("ndb Mhaldor red"); leviSetup.dispatch("ndb highlight off"); leviSetup.dispatch("ndb priority Enemies")
    expect(painted).toBe(3); expect(ataxiaNDB.highlighting.Mhaldor).toBe("red"); expect(ataxiaNDB.highlightPriority).toBe("enemies")
    leviSetup.dispatch("ndb Mhaldor reddish"); leviSetup.dispatch("ndb priority foes")
    expect(painted).toBe(3); expect(ataxiaNDB.highlighting.Mhaldor).toBe("red"); expect(ataxiaNDB.highlightPriority).toBe("enemies")
  end)
  it("`highlight <name> none` gives the colour of the city back", function()
    world(); local got
    ataxiaNDB = { players = { Bob = { name = "Bob", city = "Mhaldor" } }, special = { Bob = "red" }, highlightTriggers = { Bob = 7 }, highlightNames = true }
    killTrigger = function() return true end
    ataxiaNDB_highlightName = function(n, c) got = n .. " " .. c end
    alias("configs/006_Highlight_Irrespective_of_NDB.lua", "bob", "none")
    expect(got).toBe("Bob Mhaldor"); expect(ataxiaNDB.special.Bob).toBeNil()
  end)
  it("the class page writes nothing", function()
    world("Monk"); slc(); wizard(); ataxiaTemp.class = "Monk"
    leviSetup.dispatch("class Infernal")
    expect(ataxiaTemp.class).toBe("Monk"); expect(ataxia.settings.class).toBeNil(); expect(heard("Monk")).toBeTrue()
  end)
end)

describe("the keep-up list", function()
  it("a defence that the game takes no priority for: said, in defup, not in keepup; the others as before", function()
    world(); trueDef = function(d) return d end
    dofile(SCR .. "deffing/002_Deffing_Up.lua"); dofile(SCR .. "deffing/001_Defence_API.lua")
    local wrote = {}
    ataxia_sendCuringPriority = function(c) wrote[#wrote + 1] = c end
    local D = ataxia.settings.defences
    addToKeepup("avoid")
    expect(D.keepup.p.avoid).toBeNil(); expect(D.defup.p.avoid).toBeTrue(); expect(heard("cannot keep avoid")).toBeTrue(); expect(#wrote).toBe(0)
    toggleKeepup("harrying"); toggleKeepup("harrying", true); expect(D.keepup.p.harrying).toBeNil()
    D.keepup.p.avoid = true; toggleKeepup("avoid"); expect(D.keepup.p.avoid).toBeNil()   -- an old one comes off
    -- What raises it is named, and only a defence that `defup` raises goes into the defup list.
    said = {}; addToKeepup("harrying"); addToDefup("harrying")
    expect(heard("DANCE HARRYING")).toBeTrue(); expect(heard("when you type")).toBeFalse(); expect(D.defup.p.harrying).toBeNil()
    D.keepup.old = { avoid = true, mass = true }; ataxia.settings.defences.current = "p"
    alias("configuration_commands/003_Add_Remove_Copy_Defence_to_Keepup_Profile.lua", "copy", "old")
    expect(D.keepup.p.avoid).toBeNil(); expect(D.keepup.p.mass).toBeTrue(); D.keepup.p.mass = nil
    addToKeepup("mass"); expect(D.keepup.p.mass).toBeTrue(); expect(#wrote).toBe(1)
  end)
end)

describe("the dragon's main attack", function()
  local function main() return ataxiaBasher.dragonIncant and "incant" or ataxiaBasher.jabBash and "jab" or ataxiaBasher.wotBash and "whip" or "gut" end
  it("the last one typed is the one that goes", function()
    world()
    alias("configs/009_Incantation_Bash.lua"); expect(main()).toBe("incant")
    alias("configs/002_Jab_instead_of_gut.lua"); expect(main()).toBe("jab")
    alias("configs/009_Incantation_Bash.lua"); alias("configs/007_WoT_instead_of_gut.lua"); expect(main()).toBe("whip")
    alias("configs/007_WoT_instead_of_gut.lua"); expect(main()).toBe("gut")
    alias("configs/007_WoT_instead_of_gut.lua"); alias("configs/009_Incantation_Bash.lua"); expect(main()).toBe("incant"); expect(ataxiaBasher.wotBash).toBeFalse()
    -- An old save that holds two of them keeps the one that the round took: the incantation.
    local fix = source(SCR .. "002_Check_For_Any_Missing_Variables.lua"):match("(\tif ataxiaBasher%.dragonIncant and .-\n\tend\n)")
    ataxiaBasher.wotBash = true; assert((loadstring or load)(fix))(); expect(ataxiaBasher.wotBash).toBeFalse(); expect(main()).toBe("incant")
    expect(heard("instead of the whip")).toBeTrue(); alias("configs/009_Incantation_Bash.lua"); expect(main()).toBe("gut")
  end)
  it("`rage` twice still jabs; `norage` gives back what was there, and without a `rage` it changes nothing", function()
    world(); ataxia_sipLine = function() return 80 end
    alias("configs/009_Incantation_Bash.lua")
    alias("rageblade/002_HUNTING.lua"); alias("rageblade/002_HUNTING.lua"); expect(main()).toBe("jab")
    alias("rageblade/003_NO_MORE_HUNTING.lua"); expect(main()).toBe("incant")
    alias("rageblade/003_NO_MORE_HUNTING.lua"); expect(main()).toBe("incant")
    -- A choice after `rage` is the player's own: `norage` keeps it.
    for _, own in ipairs({ { "configs/009_Incantation_Bash.lua", "incant" }, { "configs/007_WoT_instead_of_gut.lua", "whip" } }) do
      world(); ataxia_sipLine = function() return 80 end
      alias("rageblade/002_HUNTING.lua"); alias(own[1]); alias("rageblade/003_NO_MORE_HUNTING.lua"); expect(main()).toBe(own[2])
    end
    world(); ataxia_sipLine = function() return 80 end; ataxiaBasher.wotBash = true
    alias("rageblade/002_HUNTING.lua"); alias("configs/002_Jab_instead_of_gut.lua"); alias("rageblade/003_NO_MORE_HUNTING.lua"); expect(main()).toBe("gut")
  end)
end)

describe("top", function()
  it("walks, and calls to the party only with the relay on and while we are not slowed", function()
    world(); target = "Bob"; getRoomArea = function() return 1 end
    mmp = { pdb = { Bob = "a glade" }, getnums = function() return { 12 } end, gotoRoom = function() walked = (walked or 0) + 1 end, echo = function() end,
      cleanAreaName = function(a) return a end, areatabler = {} }
    walked = 0; matches = { "top" }; body(AL .. "052_GO_TO_TARGET.lua")()
    expect(count("pt going to Bob in 12")).toBe(1)
    partyrelay = false; body(AL .. "052_GO_TO_TARGET.lua")()
    partyrelay = true; ataxia.afflictions.aeon = true; body(AL .. "052_GO_TO_TARGET.lua")()
    expect(count("pt going to Bob in 12")).toBe(1); expect(walked).toBe(3)
  end)
end)

describe("extraction (abext, abextm)", function()
  local function mine(mineral)
    world(); dofile(SCR .. "harvesting_crafting/001_Harvester_Functions.lua"); dofile(SCR .. "harvesting_crafting/002_Toggling_Functions.lua")
    mmp = { speedWalkCounter = 0, paused = false, pause = function(x) mmp.paused = x ~= "off" and x or false end }
    speedWalkCounter, autoHarvest_rooms, ataxiaBasher_path = nil, {}, { 5, 6 }
    canBals = function() return true end
    ataxiaExtraction = { ["the Test Wood"] = mineral }
    walked = 0; ataxiaBasher_nextRoom = function() walked = walked + 1 end
    enable_extractorm(); ataxiaHarvester_manual_extracting = false
  end
  it("one EXTRACT for a room, asked again only without an answer, and three times at most", function()
    mine("ferrum")
    for _ = 1, 4 do ataxiaExtractor_check() end
    expect(count("extract ferrum")).toBe(1); expect(walked).toBe(0)
    ataxiaHarvester_harvested()   -- the game's line (triggers extraction/004, 005)
    expect(#ataxiaBasher_path).toBe(1)
    ataxiaExtractor_check(); expect(walked).toBe(1)
    mine("ferrum")
    for _ = 1, 5 do ataxiaExtractor_check(); NOW = NOW + 5 end
    expect(count("extract ferrum")).toBe(3); expect(walked).toBe(1)
  end)
  it("a walk stops in each room of the path that it crosses, once; `abext` after a hunt by hand walks", function()
    mine("ferrum")
    local block = source(SCR .. "update_stuff/002_ataxia_Room_Update.lua"):match("(\tif ataxiaBasher%.enabled and not ataxiaBasher%.manual then\n.-\n\tend\n)")
    local enter = assert((loadstring or load)(block))
    env_to_get, autoHarvesting = {}, false
    ataxiaBasher.manual, mmp.speedWalkCounter = false, 3
    enter(); expect(mmp.paused).toBe("on"); expect(#ataxiaBasher_path).toBe(1)
    ataxiaExtractor_check(); expect(count("extract ferrum")).toBe(1)
    ataxiaHarvester_harvested(); ataxiaExtractor_check(); expect(mmp.paused).toBeFalse()
    enter(); expect(mmp.paused).toBeFalse()                                     -- off the path now: the walk goes on
    gmcp.Room.Info.num = 99; enter(); expect(mmp.paused).toBeFalse()            -- no room of the path
    for _, start in ipairs({ "enable_extractor", "enable_harvester" }) do
      local manual; ataxiaBasher.manual = true
      ataxiaBasher_generatePath = function() manual = ataxiaBasher.manual end
      ataxiaHarvester_manual_harvesting, ataxiaHarvester_manual_extracting = true, true
      _G[start](); expect(manual).toBeFalse()
      expect(ataxiaHarvester_manual_harvesting).toBeFalse(); expect(ataxiaHarvester_manual_extracting).toBeFalse()
    end
  end)
  it("off balance nothing goes; no known mineral: it says so and stops", function()
    mine("ferrum"); canBals = function() return false end
    ataxiaExtractor_check(); expect(#sent).toBe(0)
    mine(nil); ataxiaExtractor_check()
    expect(heard("No mineral known")).toBeTrue(); expect(autoExtracting).toBeFalse(); expect(#sent).toBe(0)
  end)
end)

describe("settings that would not stay", function()
  it("`mnem use homebound off` and `seclusion off` store off, on clears it", function()
    world(); ataxia.mnemosyne = { echo = cecho }
    dofile(SCR .. "mnemosyne/024_Boon_Use.lua")
    local cmd = ataxia.mnemosyne.boonUse and ataxia.mnemosyne.boonUse.command or ataxiaBoonUse and ataxiaBoonUse.command
    for word, key in pairs({ homebound = "homeboundReturn", seclusion = "seclusionReturn" }) do
      cmd(word .. " off"); expect(ataxia.settings[key]).toBe(false)
      cmd(word .. " sketch"); expect(ataxia.settings[key]).toBe("sketch")
      cmd(word .. " on"); expect(ataxia.settings[key]).toBeNil()
    end
  end)
  it("`mnem swarm recoverat 75` stays 75 after the one-time move of the old default", function()
    local src = source(SCR .. "mnemosyne/009_Swarm_Tactics.lua")
    local part = src:match("(  if not s%.recoverAt95 then.-\n  end\n)")
    local fn = assert((loadstring or load)("local s = ...\n" .. part))
    local s = { recoverAt = 75 }; fn(s); expect(s.recoverAt).toBe(95)
    s.recoverAt = 75; fn(s); expect(s.recoverAt).toBe(75)
  end)
  it("`hseed` off holds through the next Sylvan", function()
    world(); ataxia_restorePrio = function() end
    local anti = source(L .. "algedonic_defense_1.0/001_Anti_Priorities.lua"):match("(function Algedonic%.AntiSylvan%(%).-\nend\n)")
    Algedonic = {}; assert((loadstring or load)(anti))()
    Algedonic.AntiSylvan(); expect(ataxiaTemp.heartseedMode).toBeTrue()
    alias("sylvan_things/004_Heartseed_Mode.lua"); Algedonic.AntiSylvan(); expect(ataxiaTemp.heartseedMode).toBeFalse()
    alias("sylvan_things/004_Heartseed_Mode.lua"); expect(ataxiaTemp.heartseedMode).toBeTrue()
  end)
  it("a Shaman's profile, bash curse and commune lines are saved; tether none is no spirit", function()
    world("Shaman"); local kept = 0
    shaman = { settings = {}, spiritlore = { profiles = {}, bindings = {}, attunements = {} } }
    dofile(SCR .. "shaman_system/003_Binding_functions.lua")
    shaman.checkSpirits = function(s) return s ~= "none" end
    shaman.save = function() kept = kept + 1 end
    string.split = string.split or function(s, sep) local o = {}; for w in s:gmatch("[^" .. sep .. "]+") do o[#o + 1] = w end return o end
    alias("shaman_system/004_Create_New.lua", "duel", "bear wolf", "hawk", "none"); expect(kept).toBe(1)
    expect(shaman.spiritlore.profiles.duel.tether).toBeNil()
    alias("shaman_system/005_Bashing_Type.lua", "jinx"); expect(kept).toBe(2)
    alias("shaman_system/003_Profile_Switcher.lua", "precommune", "stand"); alias("shaman_system/003_Profile_Switcher.lua", "postcommune", "stand"); expect(kept).toBe(4)
    shaman.spiritlore.profiles.old = { bindings = {}, attunements = {}, tether = "None" }
    shaman.loadprofilesettings("old"); expect(shaman.spiritlore.wanted_tether).toBeNil()
    shaman.deleteprofile("old"); expect(kept).toBe(5); shaman.deleteprofile("nobody"); expect(kept).toBe(5)
  end)
  it("`bins mandolin`: the harmonics wield that instrument", function()
    world("Bard"); ataxia.bardStuff = { instrument = "mandolin", harmsList = { "lament" } }
    dofile(SCR .. "019_Bard_Harmonics_Tracking.lua")
    alias("bard_things/004_Summon_Harmonics.lua")
    expect(sent[1]).toBe("wield rapier mandolin"); expect(sent[2]:find("wield mandolin", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("a toggle is stored, a deleted command leaves nothing", function()
  it("incantation, blast and the tree in blackout are saved at once", function()
    for _, a in ipairs({ "configs/009_Incantation_Bash.lua", "configs/010_Blast_Bash.lua", "configs/005_Tree-Blackout.lua" }) do
      world("Red Dragon"); alias(a); expect(saves).toBe(1)
    end
  end)
  it("a second run of the extractor asks for its first room again", function()
    world(); dofile(SCR .. "harvesting_crafting/002_Toggling_Functions.lua")
    ataxiaBasher_generatePath = function() ataxiaBasher_path = { 5, 6 } end
    mmp = { pause = function() end }
    for _, start in ipairs({ "enable_extractor", "enable_extractorm" }) do
      ataxiaTemp.extractAsk = { room = 5, n = 3 }
      _G[start](); expect(ataxiaTemp.extractAsk).toBeNil()
    end
  end)
  it("the load takes what the deleted commands left out of a save", function()
    world()
    local part = source(SCR .. "001_Save_Load_Settings.lua"):match("(\tataxia%.settings%.resetonlogin, .-bardStuff%.rapierLevel = nil, nil, nil end\n)")
    ataxia.settings.resetonlogin, ataxia.settings.relayingto = true, "clt2"
    ataxia.bardStuff = { ariaBash = true, bashHarms = true, rapierLevel = 3, instrument = "lyre" }
    assert((loadstring or load)(part))()
    expect(ataxia.settings.resetonlogin).toBeNil(); expect(ataxia.settings.relayingto).toBeNil()
    expect(ataxia.bardStuff.ariaBash).toBeNil(); expect(ataxia.bardStuff.rapierLevel).toBeNil(); expect(ataxia.bardStuff.instrument).toBe("lyre")
    ataxia.bardStuff = nil; assert((loadstring or load)(part))()
  end)
  it("a class defence of the limb counter follows the class of the game, not `settings.class`", function()
    world("Monk"); slc(); selfLimbDamage.config.classDefenses = { monk = { { toggle = true, ability = "test ability" } } }
    dofile(SCR .. "self_limb_tracking/004_Defensive_Reactions.lua")
    handlers["self limb threshold"]("self limb threshold", "head", "critical", 1)
    expect(count("test ability")).toBe(1)
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
