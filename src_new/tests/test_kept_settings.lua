-- test_kept_settings.lua -- v4.7.807: a class option that a player typed is still there after a restart of Mudlet and after an import of the
-- package. REAL aliases and the REAL misc_scripts/057. That each path names a real option of a real script: tools/check_import.py.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local L = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"

local said, saves, handlers, tempAliases
local function source(path)
  local f = assert(io.open(path, "rb")); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
  return src
end
local function alias(path, ...)
  matches = { "x", ... }
  assert((loadstring or load)(source(AL .. path):match("%]%]%-%-\n(.*)$"), "=" .. path))()
end
local function heard(what) return table.concat(said, "\n"):find(what, 1, true) ~= nil end

-- What the class scripts do at each load.
local function classScripts(new)
  serpent = { config = { hypnosisRider = true, killRoutes = true, adaptive = true, curareByModel = false, pairHerbs = true, autoEvade = true,
      engagedEvade = true, hypnoWaitStuck = true }, hypnosis = { stopRider = function() serpent.config.hypnosisRider = false end },
    evade = { NEEDED = 2, WINDOW = 4, BLOCKERS = { "paralysis" } } }
  for k, v in pairs(new or {}) do serpent.config[k] = v end
  depthswalker = { config = { assess = true, attuneEvery = true } }
  rw2h = { config = { overwhelmProne = "tendons" }, state = { mode = "impale" }, echo = function() end, setMode = function() end }
  magi = magi or { offense = { config = {}, compactOn = function() return magi.offense.config.compactEcho ~= false end } }
  local d = { glaciateKillAt = 100, adaptive = true, leash = true, leashBelow = 55, useArachnideye = false, useWebbomb = false, compactEcho = true }
  for k, v in pairs(d) do if magi.offense.config[k] == nil then magi.offense.config[k] = v end end
  magi.storm = magi.storm or { mode = "city", setMode = function(m) magi.storm.mode = m end }
  muteList = muteList or {}
  dofile(SCR .. "misc_scripts/057_Kept_Settings.lua")
end
local function fire(event)
  for _, h in pairs(handlers) do if h[1] == event then _G[h[2]](event, "Book_of_Leviticus") end end
end
-- A start of Mudlet: the scripts, then the saved settings, then the event.
local function start(settings, new)
  said, saves, handlers = {}, 0, {}
  local id = 0
  registerAnonymousEventHandler = function(e, f) id = id + 1; handlers[id] = { e, f }; return id end
  killAnonymousEventHandler = function(i) handlers[i] = nil return true end
  cecho = function(t) said[#said + 1] = tostring(t) end
  ataxiaEcho, ataxia_Echo = cecho, cecho
  ataxia_saveSettings = function(_, o) saves = saves + 1; assert(o and o.keepNdb, "a word of a class writes no name database") end
  magi, muteList, serpentRoutes, chasing_Targets, ataxiaTemp, ataxia = nil, nil, nil, nil, {}, {}
  classScripts(new)
  ataxia.settings = settings or {}
  ataxia.loaded = true
  fire("ataxia system loaded")
end
local function import(new) classScripts(new); fire("sysInstallPackage") end

-- Two functions of Mudlet that the mock does not have.
local split, index_of = string.split, table.index_of
string.split = split or function(s, _) local o = {} for w in s:gmatch("%S+") do o[#o + 1] = w end return o end
table.index_of = index_of or function(t, v) for i, x in ipairs(t) do if x == v then return i end end end

local ok, err = pcall(function()

describe("kept settings: a word is there after a restart and after an import", function()
  it("every command that sets a class option keeps it", function()
    start()
    alias("serpent/007_Auto_Evade.lua", "off")
    alias("serpent/007_Auto_Evade.lua", "engaged off")
    alias("serpent/008_Hypnosis_Rider.lua", "off")
    alias("serpent/008_Hypnosis_Rider.lua", "wait off")
    for _, w in ipairs({ "off", "adapt off", "curare model", "pair strict", "darkshade 26" }) do alias("serpent/009_Kill_Routes.lua", w) end
    alias("depthswalker/024_DW_Set_Scythe.lua", "scythe4411")
    alias("depthswalker/026_DW_Assess_Toggle.lua", "off")
    alias("depthswalker/027_DW_Attune_Toggle.lua", "off")
    alias("2h/007_RW2H_Mode.lua", "break")
    for _, w in ipairs({ "glaciate off", "adaptive off", "leash off", "arach", "web", "echo off", "storm" }) do alias("magi_things/006_Magi_Mode.lua", w) end
    alias("combat_aliases/001_Toggle_Target_Chasing.lua")
    local want = {
      ["serpent.config.autoEvade"] = false, ["serpent.config.engagedEvade"] = false, ["serpent.config.hypnosisRider"] = false,
      ["serpent.config.hypnoWaitStuck"] = false, ["serpent.config.killRoutes"] = false, ["serpent.config.adaptive"] = false,
      ["serpent.config.curareByModel"] = true, ["serpent.config.pairHerbs"] = "strict", ["serpent.config.darkshadeKill"] = 26,
      ["depthswalker.config.scytheId"] = "scythe4411", ["depthswalker.config.assess"] = false, ["depthswalker.config.attuneEvery"] = false,
      ["rw2h.config.overwhelmProne"] = "break", ["magi.offense.config.glaciateKillAt"] = false, ["magi.offense.config.adaptive"] = false,
      ["magi.offense.config.leash"] = false, ["magi.offense.config.useArachnideye"] = true, ["magi.offense.config.useWebbomb"] = true,
      ["magi.offense.config.compactEcho"] = false, ["magi.storm.mode"] = "all", ["chasing_Targets"] = true,
    }
    local function all(when)
      local n = 0
      for path, v in pairs(want) do
        n = n + 1
        local t = _G
        for part in path:gmatch("[^.]+") do t = t[part] end
        expect(when .. path .. "=" .. tostring(t)).toBe(when .. path .. "=" .. tostring(v))
        expect(ataxia.settings.kept[path]).toBe(v)
      end
      expect(n).toBe(21)
    end
    all("typed: ")
    expect(saves).toBe(21)
    import(); all("import: ")
    import(); all("second import: ")
    start(ataxia.settings); all("restart: ")
    expect(saves).toBe(0)
    expect(heard("srevade (autoEvade off)")).toBeTrue()
    expect(heard("dwscythe (scytheId scythe4411)")).toBeTrue()
  end)

  it("the default typed again keeps nothing, so a better default of a later version arrives", function()
    start()
    alias("serpent/009_Kill_Routes.lua", "curare model")
    alias("serpent/009_Kill_Routes.lua", "curare first")
    alias("serpent/009_Kill_Routes.lua", "darkshade 26")
    alias("serpent/009_Kill_Routes.lua", "darkshade auto")
    alias("depthswalker/024_DW_Set_Scythe.lua", "scythe4411")
    alias("depthswalker/024_DW_Set_Scythe.lua", "none")
    expect(next(ataxia.settings.kept)).toBeNil()
    expect(serpent.config.darkshadeKill).toBeNil()
    start(ataxia.settings, { curareByModel = true })
    expect(serpent.config.curareByModel).toBeTrue()
    expect(heard("Kept from before")).toBeFalse()
  end)

  it("an import with a new default: the default is read from the new script, not from the old one", function()
    start()
    alias("serpent/009_Kill_Routes.lua", "curare model")
    import({ curareByModel = true })
    alias("serpent/009_Kill_Routes.lua", "curare first")
    expect(ataxia.settings.kept["serpent.config.curareByModel"]).toBe(false)
  end)

  it("a script that keeps its table over an import: the typed value is not taken for the default", function()
    start()
    alias("magi_things/006_Magi_Mode.lua", "arach")
    import()
    expect(magi.offense.config.useArachnideye).toBeTrue()
    alias("magi_things/006_Magi_Mode.lua", "arach")
    expect(ataxia.settings.kept["magi.offense.config.useArachnideye"]).toBeNil()
    alias("magi_things/006_Magi_Mode.lua", "arach")
    expect(ataxia.settings.kept["magi.offense.config.useArachnideye"]).toBe(true)
  end)

  it("the first import over a version without this store: what was typed there is not taken for the default", function()
    start()
    magi.offense.config.adaptive, magi.storm.mode, chasing_Targets, muteList = false, "all", true, { Bob = true }
    ataxiaTemp, ataxia.settings = {}, {}
    import()
    expect(ataxia.settings.muted.Bob).toBeTrue()       -- said as kept, so saved
    alias("magi_things/006_Magi_Mode.lua", "adaptive off")
    expect(ataxia.settings.kept["magi.offense.config.adaptive"]).toBe(false)
    alias("magi_things/006_Magi_Mode.lua", "adaptive on")
    expect(ataxia.settings.kept["magi.offense.config.adaptive"]).toBeNil()
  end)

  it("a word that only asks saves nothing", function()
    start()
    alias("serpent/007_Auto_Evade.lua", ""); alias("serpent/008_Hypnosis_Rider.lua", ""); alias("serpent/009_Kill_Routes.lua", "")
    alias("depthswalker/026_DW_Assess_Toggle.lua", ""); alias("depthswalker/027_DW_Attune_Toggle.lua", "")
    alias("magi_things/006_Magi_Mode.lua", "glaciate"); alias("magi_things/006_Magi_Mode.lua", "adaptive"); alias("magi_things/006_Magi_Mode.lua", "leash")
    expect(saves).toBe(0)
  end)

  it("the install of another package changes nothing: what the session changed is not taken for the default", function()
    start()
    serpent.hypnosis.stopRider() -- the game refused a step: off for this session, nobody typed it
    fire("sysInstallPackage")
    expect(ataxia.settings.kept["serpent.config.hypnosisRider"]).toBeNil()
    alias("serpent/008_Hypnosis_Rider.lua", "off")
    expect(ataxia.settings.kept["serpent.config.hypnosisRider"]).toBe(false)
  end)

  it("before the login a word holds, is not saved, and says so", function()
    start(); ataxia.loaded = nil
    alias("serpent/007_Auto_Evade.lua", "off")
    expect(serpent.config.autoEvade).toBe(false)
    expect(saves).toBe(0)
    expect(heard("not loaded yet")).toBeTrue()
  end)

  it("each import kills the handlers of the one before", function()
    start(); import(); import()
    local n = 0
    for _ in pairs(handlers) do n = n + 1 end
    expect(n).toBe(2)
  end)
end)

describe("kept settings: the mutes", function()
  it("a mute holds over a restart, an unmute too", function()
    start()
    alias("173_Muting_people.lua", "mute", "bob")
    alias("173_Muting_people.lua", "mute", "eve")
    alias("173_Muting_people.lua", "unmute", "eve")
    start(ataxia.settings)
    expect(muteList.Bob).toBeTrue()
    expect(muteList.Eve).toBeNil()
    expect(heard("1 muted (mute show)")).toBeTrue()
    import()
    expect(muteList.Bob).toBeTrue()
  end)
end)

describe("kept settings: the words inside a script", function()
  local function calls(path) local _, n = source(path):gsub("ataxia_keepSetting%(", ""); return n end
  it("rbhold, bmretry, pariah sand and bardecho keep theirs", function()
    expect(calls(SCR .. "deffing/006_Rebound_Hold.lua")).toBe(1)
    expect(calls(L .. "blademaster/005_CC_BM_Ice.lua")).toBe(1)
    expect(calls(L .. "pariah/001_Pariah_Logic.lua")).toBe(1)
    expect(calls(L .. "bard/001_LeviBard.lua")).toBe(1)
  end)
  it("the Bard's saved choices are there right after the settings are read, not at the first round", function()
    local src = source(L .. "bard/001_LeviBard.lua")
    bard = { SAVED = { spec = function() return true end }, config = { spec = "sagas" }, _settingsPending = true }
    local names = {}
    registerAnonymousEventHandler = function(e, f) names[e] = f return 1 end
    ataxia = { settings = { bard = { spec = "woe" } } }
    assert((loadstring or load)(src:match("(function bard%.loadSettings%(%).-\nend\n)") .. src:match("(function bard%.onSettings%(%).-%)\n)%-%- The moves")))()
    expect(names["ataxia system loaded"]).toBe("bard.onSettings")
    bard.onSettings()
    expect(bard.config.spec).toBe("woe"); expect(bard._settingsPending).toBeFalse()
  end)
  it("`csd off` is in the saved config of the class detector, and its load switches it off", function()
    local file
    classDetect = { state = { enabled = true }, config = {}, echo = function() end, save = function() file = { enabled = classDetect.config.enabled } end }
    alias("200_Class_Detect.lua", "off")
    expect(classDetect.state.enabled).toBe(false); expect(file.enabled).toBe(false)
    classDetect = { state = { enabled = true }, config = {}, getSavePath = function() return "x" end }
    _ataxia_backup = { classDetect = { config = file } }
    io.exists = function() return false end
    assert((loadstring or load)(source(L .. "class_detect/001_Class_Detect_Engine.lua"):match("(function classDetect%.load%(%).-\nend\n)")))()
    classDetect.load(); expect(classDetect.state.enabled).toBe(false)
    _ataxia_backup = { classDetect = { config = {} } }; classDetect.config, classDetect.state.enabled = {}, true
    classDetect.load(); expect(classDetect.state.enabled).toBeTrue()
    io.exists = nil
  end)
end)

end)
string.split, table.index_of = split, index_of
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
