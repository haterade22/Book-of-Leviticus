-- test_boon_seed_2026_12_24.lua -- v4.7.847: the corrected boon texts reach a saved catalogue (010 M._boonSeedRetcon), what the player learned
-- stays, the settings file does not bring the old texts back at login (001), and "Your constitution is reduced by 7" costs points (014).
-- REAL code: 001_Save_Load_Settings, 004, 007, 010, 011, 014. The entry points: the load of 010 (each start of Mudlet), ataxia_saveSettings,
-- ataxia_loadSettings, M.scoreBoon.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local keepTable, keepIo = { save = table.save, load = table.load }, { open = io.open, exists = io.exists }

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local DIR = SCR .. "mnemosyne/"
ataxia = { settings = {}, mnemosyne = {} }
ataxiaTemp, ataxiaBasher, ataxiaWades = {}, {}, nil
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { maxhp = "20000", maxmp = "12000" } } }
cecho, ataxiaEcho, ataxia_Echo = function() end, function() end, function() end
registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() return true end
tempTimer = function() return 1 end
dofile(DIR .. "004_Parsers.lua"); dofile(DIR .. "007_History.lua")
local M = ataxia.mnemosyne
local saves = 0
M._historySave = function() saves = saves + 1 end
local function start(library, epoch) -- a start of Mudlet: 007 has read the saved catalogue, 010 runs
  M.history = { boonLibrary = library, boonSeedEpoch = epoch or "2026-09-01", offers = {}, claims = {} }
  saves = 0
  dofile(DIR .. "010_Boon_Seed.lua")
  return M.history.boonLibrary
end
local OLD_REND = "You may use the KAI ENFEEBLE ability on denizens, halving their health. It may be used once every 60 seconds."

describe("the corrected seed and a saved catalogue", function()
  it("a record that only holds an old seed's text is corrected, once, and saved", function()
    local lib = start({
      ["Spirit Rend"] = { description = OLD_REND },
      ["Fury of Ages"] = { description = "+8 strength", rarity = "rare", maxEchoes = 3 },
      ["Ultimate Wounding"] = { description = "Your constitution is reduced by 5.", rarity = "legendary", quote = "Q" },
      ["Bodybuilder"] = { description = "old", maxEchoes = 1, echoFloor = true },
    })
    expect(lib["Spirit Rend"].description).toBe(M.BOON_SEED["Spirit Rend"].description)
    expect(lib["Spirit Rend"].description:find("30 seconds", 1, true) ~= nil).toBeTrue()
    expect(lib["Fury of Ages"].description:find("+4 strength", 1, true) ~= nil or lib["Fury of Ages"].description:find("4 strength", 1, true) ~= nil).toBeTrue()
    expect(lib["Ultimate Wounding"].description:find("reduced by 7", 1, true) ~= nil).toBeTrue()
    expect(lib["Ultimate Wounding"].rarity).toBe("divine"); expect(lib["Ultimate Wounding"].quote).toBe("Q")
    expect(lib["Bodybuilder"].maxEchoes).toBe(0); expect(lib["Bodybuilder"].echoFloor).toBeNil()
    expect(M.history.boonSeedEpoch).toBe(M.BOON_SEED_EPOCH); expect(saves > 0).toBeTrue()
    -- The next start corrects nothing: what came in between is newer.
    lib["Spirit Rend"].description = "SEEN SINCE"
    expect(start(lib, M.history.boonSeedEpoch)["Spirit Rend"].description).toBe("SEEN SINCE")
  end)

  it("what the player learned stays: an offer screen, a CONTEMPLATE (new and old mark), the tracker's list", function()
    for mark, value in pairs({ gameText = true, contemplatedAt = 1797638400, comboChecked = 3, trackerText = true }) do
      local lib = start({ ["Spirit Rend"] = { description = "MINE", rarity = "epic", maxEchoes = 2, [mark] = value } })
      expect(mark .. " " .. lib["Spirit Rend"].description).toBe(mark .. " MINE")
      expect(lib["Spirit Rend"].rarity).toBe("epic"); expect(lib["Spirit Rend"].maxEchoes).toBe(2)
    end
  end)

  it("a learned echo count stays when the seed has none", function()
    local name
    for _, n in ipairs(M.BOON_RETCONNED) do if M.BOON_SEED[n] and M.BOON_SEED[n].maxEchoes == nil then name = n; break end end
    expect(name ~= nil).toBeTrue()
    local lib = start({ [name] = { description = "old", maxEchoes = 7 } })
    expect(lib[name].maxEchoes).toBe(7); expect(lib[name].description).toBe(M.BOON_SEED[name].description)
  end)

  it("a renamed boon goes: Thundercry is Thunderspark, also in the recipe", function()
    local lib = start({ ["Thundercry"] = { description = "x", contemplatedAt = 1 }, ["Flame of Sycaerunax"] = { description = "y", unlocksFrom = { "Thundercry" } } })
    expect(lib["Thundercry"]).toBeNil(); expect(lib["Thunderspark"].description:find("33%", 1, true) ~= nil).toBeTrue()
    local parts = table.concat(lib["Flame of Sycaerunax"].unlocksFrom, "|")
    expect(parts:find("Thunderspark", 1, true) ~= nil).toBeTrue(); expect(parts:find("Thundercry", 1, true)).toBeNil()
    expect(lib["Flame of Sycaerunax"].unlocksFrom == M.BOON_SEED["Flame of Sycaerunax"].unlocksFrom).toBe(false) -- its own list
  end)

  it("each corrected name is a row of the seed, and each row that names its class of boon has a text", function()
    for _, n in ipairs(M.BOON_RETCONNED) do expect(n .. tostring(M.BOON_SEED[n] ~= nil)).toBe(n .. "true") end
    for _, n in ipairs({ "Bounty of the Sea", "Mayhem", "Pacifist", "Garash Enchained", "Kkractle Enchained", "Sllshya Enchained", "Whiirh Enchained", "Ultimate Wounding" }) do
      expect(M.BOON_SEED[n].shrineBoon).toBe(true); expect(#M.BOON_SEED[n].description > 20).toBeTrue()
    end
  end)
end)

for _, f in ipairs({ "011_Bonuses", "014_Boon_Advisor" }) do dofile(DIR .. f .. ".lua") end
M.boonInfo = function(name) return M.BOON_SEED[name] end
M._heldBoons = function() return {} end
local W = M.BOON_WEIGHTS

-- `ataxia` is saved with every table on it, and at login the saved copy is merged over the code's. A name in capitals is ours (001 oursStays):
-- without that rule the old text, weight or number of seconds came back.
describe("the settings file and the tables of our code", function()
  it("a save made by an older version does not bring the old texts, weights and seconds back at login", function()
    local disk = {}
    getMudletHomeDir = function() return "/tmp/seed" end
    ataxiaNDB, ataxiaExtraction, ataxiaBasherPaths, _ataxia_backup = nil, nil, nil, {}
    table.save = function(path, t) disk[path] = t end
    table.load = function(_, t)
      t.mnemosyne = { BOON_SEED = { ["Spirit Rend"] = { description = OLD_REND }, ["Thundercry"] = { description = "gone" } },
        BOON_CLASS_SYNERGY = { ["Spirit Rend"] = { monk = { "strong", "every 60 s" } } },
        BOON_TOP_TIER = { Gravedigger = { value = "stack up to (%d+)%% of your health" } }, fromDisk = true,
        BOON_WEIGHTS = { constitutionLost = -999, goneWeight = 5 }, CLAIM_CONFIRM_WINDOW = 99, NEW_NUMBER = 7,
        BOON_CLASS_WEIGHTS = { bard = { category = { offence = 20 } } } }
    end
    io.exists = function() return true end
    ataxiaNDB_Install = function() ataxiaNDB = { players = {} } end
    deepcopy = function(t) return t end
    dofile(SCR .. "001_Save_Load_Settings.lua")
    local realLoadfile, lost, window = loadfile, W.constitutionLost, M.CLAIM_CONFIRM_WINDOW
    io.open = function(_, mode)
      if mode == "r" or mode == "rb" then return { read = function() return 'return {{["__version"]=1}}' end, close = function() end } end
      return { write = function() end, close = function() end }
    end
    loadfile = function() return function() return { { __version = 1 } } end end
    ataxia.loaded = nil
    local good, why = pcall(function() ataxia_loadSettings(); ataxia_saveSettings() end)
    io.open, io.exists, loadfile, table.save, table.load = keepIo.open, keepIo.exists, realLoadfile, keepTable.save, keepTable.load
    if not good then error(why) end
    expect(M.fromDisk).toBe(true) -- the save was read
    expect(M.BOON_SEED["Spirit Rend"].description:find("30 seconds", 1, true) ~= nil).toBeTrue()
    expect(M.BOON_SEED["Thundercry"]).toBeNil()
    expect(M.BOON_CLASS_SYNERGY["Spirit Rend"].monk[2]:find("30 s", 1, true) ~= nil).toBeTrue()
    expect(M.topNumber(M.BOON_TOP_TIER.Gravedigger, "Your death cape can now build up to +150% maximum health.")).toBe(150)
    expect(type(lost)).toBe("number"); expect(M.BOON_WEIGHTS.constitutionLost).toBe(lost); expect(M.BOON_WEIGHTS.goneWeight).toBeNil()
    expect(type(window)).toBe("number"); expect(M.CLAIM_CONFIRM_WINDOW).toBe(window)
    expect(M.NEW_NUMBER).toBe(7) -- a name that our code does not have comes back
    expect(M.BOON_CLASS_WEIGHTS.bard.category.offence).toBe(20) -- an empty table of ours is the player's place
    local main
    for path, t in pairs(disk) do if path:find("ataxia$") then main = t end end
    expect(main.mnemosyne.fromDisk).toBe(true); expect(main.mnemosyne.BOON_WEIGHTS.constitutionLost).toBe(lost)
  end)
end)

describe("a stat that a boon lowers in the passive voice costs points", function()
  local function ctx() return { class = "Runewarden", held = {}, immune = {}, cats = {}, resists = {}, permanent = {}, ripple = 26 } end
  local function lost(name, text)
    local pts
    for _, p in ipairs(M.scoreBoon(name, ctx(), W, text).parts) do if p.why:find("constitution", 1, true) and p.pts < 0 then pts = (pts or 0) + p.pts end end
    return pts
  end
  it("Ultimate Wounding loses 7 constitution, Elusive Foolery 1", function()
    expect(lost("Ultimate Wounding")).toBe(-7 * W.constitutionLost)
    expect(lost("Elusive Foolery")).toBe(-1 * W.constitutionLost)
  end)
  it("a percent, and a thing that is no stat of ours, cost none by this rule", function()
    for _, t in ipairs({ "Your constitution is reduced by 7%.", "Your damage is reduced by 7.", "Your opponent's constitution is reduced by 7." }) do
      expect(#M._costLosses(t)).toBe(0)
    end
    expect(M._costLosses("Your constitution is reduced by 7.")[1].amount).toBe(7)
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load, io.open, io.exists = keepTable.save, keepTable.load, keepIo.open, keepIo.exists
if not ok then describe("test_boon_seed_2026_12_24", function() it("loads", function() error(err) end) end) end
