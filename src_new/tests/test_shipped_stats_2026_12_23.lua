-- test_shipped_stats_2026_12_23.lua -- the measured numbers that the package holds (levi-stats.json), for a player with no
-- analysis of their own (docs/plans/player-data-pipeline.md, step 1). The REAL 020 R.insights and the REAL 014 boon screen;
-- io.open and yajl are mocked: a file's text is a key into `docs`, and an unknown text does not parse.
-- One shared Lua state: every global this file creates or replaces is restored at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realIo = io

local ok, err = pcall(function()

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local OWN, SHIPPED = "/home/levi/wades/insights.json", "/home/levi/Book_of_Leviticus/levi-stats.json"
local files, docs, echoes, rows, clock = {}, {}, {}, {}, 1000

getEpoch = function() return clock end
getMudletHomeDir = function() return "/home/levi" end
tempTimer, killTimer = function() return 1 end, function() end
tempRegexTrigger, tempExactMatchTrigger, killTrigger = function() return 1 end, function() return 1 end, function() end
registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
raiseEvent = function() end
ataxiaEcho = function(m) echoes[#echoes + 1] = tostring(m) end
cecho, echo, decho = function() end, function() end, function() end
send = function() end
lfs = nil
ataxia_saveSettings = function() end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. why end
yajl = { to_value = function(text) if docs[text] == nil then error("bad json") end return docs[text] end,
         to_string = function() return "{}" end }
io = setmetatable({
  open = function(path, mode)
    if path:find("^src_new/") then return realIo.open(path, mode) end
    if mode == "a" or mode == "w" then return { write = function() end, close = function() end } end
    if not files[path] then return nil, "no such file" end
    return { read = function() return files[path] end, close = function() end }
  end,
}, { __index = realIo })

local function put(path, key, data) files[path] = key; docs[key] = data end

local function world()
  files, docs, echoes, rows, clock = {}, {}, {}, {}, clock + 10000
  ataxia = { settings = { mnemBandRank = false }, defences = {}, afflictions = {}, denizensHere = {}, vitals = {} }
  ataxiaTemp, ataxiaBasher, ataxiaWades = {}, { inMnemosyne = true, enabled = false, targetList = {} }, nil
  bashStats = { totalDamage = 0, combatTime = 0, baseDamage = 0, dpsSessionStart = 1 }
  ataxiaVersion, target = "9.9.9", nil
  gmcp = { Char = { Status = { class = "Magi", name = "Tester" }, Vitals = { hp = "6000", maxhp = "6000", maxmp = "5000" } },
           Room = { Info = { num = 1, name = "a dune" } } }
  for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "004_Parsers", "007_History", "011_Bonuses", "015_Boon_Combos",
                       "020_Wade_Log", "014_Boon_Advisor" }) do
    dofile(SCR .. "mnemosyne/" .. f .. ".lua")
  end
  return ataxiaWades, ataxia.mnemosyne
end

local function packaged(more)
  local t = { format = 1, made = "2026-12-23", wades = 215, ripples = 780, off = {},
    boon_usage = { Magi = { denial = { n = 40, atk = 60, hits = 90, interval = 2.4, held_n = 0 },
                            combo = { screens = 100, remaining = { ["5"] = 30 }, offers = {} } } },
    procs = { Magi = { ["Fae-Lapse"] = "Fae-Lapse: 3.2% of our attacks (2985)" } } }
  for k, v in pairs(more or {}) do t[k] = v end
  return t
end

local TEXT = {
  ["Fae-Lapse"] = "There is a 5% chance you give the denizen you are attacking amnesia. This may only occur every 5 seconds.",
  Negotiator = "Every fifth boon you select will grant you Prospero's Fortune, allowing you to choose a second one.",
}
-- The boon screen: all that is printed, and each boon's score.
local function screen(M)
  M.run.ripple = 5
  M.boonInfo = function(name) return TEXT[name] and { description = TEXT[name] } end
  local out, keep, score = {}, cecho, {}
  echoes = {}
  cecho = function(t) out[#out + 1] = tostring(t) end
  local okS, r = pcall(M.offerSummary, { { name = "Fae-Lapse" }, { name = "Negotiator" } })
  cecho = keep
  if not okS then error(r, 0) end
  for _, b in ipairs(r) do score[b.name] = b.score end
  return table.concat(out) .. "\n" .. table.concat(echoes, "\n"), score
end
local function count(s, part)
  local n, at = 0, 1
  while true do
    local a, b = s:find(part, at, true)
    if not a then return n end
    n, at = n + 1, b + 1
  end
end

describe("shipped stats: which file R.insights reads", function()
  it("the player's own analysis wins", function()
    local R = world()
    put(OWN, "own", { affn = 12 }); put(SHIPPED, "pack", packaged())
    expect(R.insights().affn).toBe(12)
    expect(R.insights().wades).toBeNil() -- nothing is merged
    expect(R.insightsSource()).toBe("own")
  end)
  -- 2026-12-24: the other computer's older tools replaced insights.json each day; they never touch insights-2.json (tools/wade_report.py).
  it("our analysis under its new name goes before the old name, and a broken one does not hide it", function()
    local NEW = "/home/levi/wades/insights-2.json"
    local R = world()
    put(OWN, "own", { affn = 12 }); put(NEW, "new", { affn = 13 }); put(SHIPPED, "pack", packaged())
    expect(R.insights().affn).toBe(13)
    expect(R.insightsSource()).toBe("own")
    for _, text in ipairs({ "{broken", "empty" }) do
      R = world()
      put(OWN, "own", { affn = 12 }); files[NEW], docs.empty = text, {}
      expect(R.insights().affn).toBe(12)
    end
  end)
  it("the packaged file is read when there is none of our own, and the cache holds for 300 s", function()
    local R = world()
    put(SHIPPED, "pack", packaged())
    expect(R.insights().wades).toBe(215)
    expect(R.insightsSource()).toBe("shipped")
    put(OWN, "own", { affn = 12 })
    clock = clock + 299
    expect(R.insightsSource()).toBe("shipped")
    clock = clock + 2
    expect(R.insightsSource()).toBe("own")
  end)
  it("a broken or empty own file falls to the packaged one", function()
    for _, text in ipairs({ "{broken", "empty" }) do
      local R = world()
      files[OWN], docs.empty = text, {}
      put(SHIPPED, "pack", packaged())
      expect(R.insightsSource()).toBe("shipped")
      expect(R.insights().wades).toBe(215)
    end
  end)
  it("with neither file there is no source", function()
    local R = world()
    expect(next(R.insights())).toBeNil()
    expect(R.insightsSource()).toBeNil()
    expect(#rows).toBe(0)
  end)
  it("another format, a broken file and a file of 2 MB are ignored with one decision row", function()
    for _, case in ipairs({ { "format is not 1", "pack", packaged({ format = 2 }) }, { "does not parse", "{broken" },
                            { "bytes", string.rep("x", 2 * 1024 * 1024), packaged() } }) do
      local R = world()
      files[SHIPPED] = case[2]
      if case[3] then docs[case[2]] = case[3] end
      expect(next(R.insights())).toBeNil()
      expect(R.insightsSource()).toBeNil()
      clock = clock + 301
      R.insights()
      expect(#rows).toBe(1)
      expect(rows[1]:find(case[1], 1, true) ~= nil).toBeTrue()
    end
  end)
end)

describe("shipped stats: the boon screen", function()
  local LINE = "numbers: 215 wades of the LEVI team"
  it("a boon that reads the usage numbers scores differently with the packaged file, and the screen says whose once", function()
    local _, M = world()
    local bare, none = screen(M)
    expect(count(bare, "numbers:")).toBe(0)
    local R, M2 = world()
    put(SHIPPED, "pack", packaged())
    local out, with = screen(M2)
    expect(with["Fae-Lapse"] ~= none["Fae-Lapse"]).toBeTrue()
    expect(with.Negotiator > none.Negotiator).toBeTrue()
    expect(count(out, "Fae-Lapse: 3.2% of our attacks (2985)")).toBe(1)
    expect(count(out, LINE)).toBe(1)
    expect(R.insightsSource()).toBe("shipped")
  end)
  it("with the player's own analysis the screen is the same with and without the packaged file", function()
    local own = packaged()
    own.format, own.made, own.wades, own.ripples = nil, 1798057803, nil, nil
    local _, M = world()
    put(OWN, "own", own)
    local alone = screen(M)
    local _, M2 = world()
    put(OWN, "own", own); put(SHIPPED, "pack", packaged())
    expect((screen(M2))).toBe(alone)
    expect(count(alone, "numbers:")).toBe(0)
  end)
  it("no line when no measured number is on the screen", function()
    local _, M = world()
    put(SHIPPED, "pack", { format = 1, wades = 215, affn = 5 })
    TEXT.Plain = "Gain 1 constitution."
    M.boonInfo = function() return { description = TEXT.Plain } end
    echoes = {}
    M.offerSummary({ { name = "Plain" } })
    expect(count(table.concat(echoes, "\n"), "numbers:")).toBe(0)
  end)
  it("a wrong type inside a file that parses costs its number, not the recommendation", function()
    TEXT["Fire Mastery"] = "Your fire damage dealt is increased by 15% and you gain 15% fire resistance."
    TEXT["Crimson Scales"] = "Gain 25% resistance to fire damage."
    local bad = { { 5 }, { { from = 1, n = 500, w = 50, share = { Fire = 0.5, Cold = "x" } } }, { { from = 1, n = "x", w = {}, share = { Fire = 0.5, Cold = "x" } } } }
    for i, damage in ipairs(bad) do
      local _, M = world()
      local p = packaged({ off = { Magi = { "x", 5 } } })
      p.boon_usage.Magi.damage = damage
      put(SHIPPED, "pack", p)
      M.boonInfo = function(name) return TEXT[name] and { description = TEXT[name] } end
      M.run.ripple = 5
      local fine, r = pcall(M.offerSummary, { { name = "Fire Mastery" }, { name = "Crimson Scales" }, { name = "Negotiator" } })
      if not fine then error(i .. ": " .. tostring(r), 0) end
      expect(#r).toBe(3)
    end
  end)
  it("wadelog says that the numbers are the team's, not that there is none", function()
    local R = world()
    put(SHIPPED, "pack", packaged())
    echoes = {}
    R.command("")
    expect(count(table.concat(echoes, "\n"), "LEVI team's numbers of 2026-12-23")).toBe(1)
  end)
end)

end)

io = realIo
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
