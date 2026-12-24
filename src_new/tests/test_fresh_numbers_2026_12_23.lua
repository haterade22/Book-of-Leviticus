-- `levi stats` (misc_scripts/062): newer numbers of the team from the public repository, for a player with no analysis of their own.
-- The REAL 020 (R.readStats, R.teamStats, R.insights) and 062; the files are a table, and a file's text is a key into `docs`.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local realIo, realOs = io, os

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local HOME = "/home/levi"
local OWN, SHIPPED, FRESH, PART = HOME .. "/wades/insights.json", HOME .. "/Book_of_Leviticus/levi-stats.json",
  HOME .. "/wades/levi-stats.json", HOME .. "/wades/levi-stats.part"
local files, docs, said, rows, asked, saves, day, timers, handlers = {}, {}, {}, {}, {}, 0, 0, {}, {}
local held, made = nil, nil -- a file that another program holds open; the folder that was made

getEpoch = function() return 1000 end
getMudletHomeDir = function() return HOME end
tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f } return #timers end
killTimer = function() end
tempRegexTrigger, tempExactMatchTrigger, killTrigger = function() return 1 end, function() return 1 end, function() end
registerAnonymousEventHandler = function(e, f) handlers[e] = f return e end
killAnonymousEventHandler, raiseEvent, send = function() end, function() end, function() end
leviEcho = function(_, t) said[#said + 1] = t end
cecho, echo, decho = function() end, function() end, function() end
lfs = nil
ataxia_saveSettings = function() saves = saves + 1 end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = sys .. "|" .. action .. "|" .. why end
downloadFile = function(path, url) asked[#asked + 1] = { path = path, url = url } end
yajl = { to_value = function(text) if docs[text] == nil then error("bad json") end return docs[text] end, to_string = function() return "{}" end }
io = setmetatable({ open = function(path, mode)
  if path:find("^src_new/") then return realIo.open(path, mode) end
  if mode == "a" or mode == "w" then return { write = function() end, close = function() end } end
  if not files[path] then return nil, "no such file" end
  return { read = function() return files[path] end, close = function() end }
end }, { __index = realIo })
os = setmetatable({ time = function() return 1798000000 + day * 86400 end,
  remove = function(p) files[p] = nil return true end,
  rename = function(a, b) -- as Windows: never over a file
    if files[b] then return nil, "File exists" end
    if held == a then return nil, "Permission denied" end
    if not files[a] then return nil, "no such file" end
    files[b], files[a] = files[a], nil
    return true
  end }, { __index = realOs })

local function put(path, made, more)
  local t = { format = 1, made = made, wades = 215 }
  for k, v in pairs(more or {}) do t[k] = v end
  local key = path .. tostring(made) .. tostring(more)
  files[path], docs[key] = key, t
end
local function world()
  files, docs, said, rows, asked, saves, timers, handlers = {}, {}, {}, {}, {}, 0, {}, {}
  day = day + 10
  ataxia = { settings = { stats = { told = true } }, defences = {}, afflictions = {}, denizensHere = {}, vitals = {}, mnemosyne = {} }
  ataxiaTemp, ataxiaBasher, ataxiaWades, ataxiaStats = {}, {}, nil, nil
  gmcp = { Char = { Status = {}, Vitals = {} } }
  dofile(SCR .. "mnemosyne/020_Wade_Log.lua")
  dofile(SCR .. "misc_scripts/062_Fresh_Numbers.lua")
  put(SHIPPED, "2026-12-23")
  return ataxiaStats, ataxiaWades
end
local function text() return table.concat(said, " ") end
local function arrives(made, more) put(PART, made, more); handlers.sysDownloadDone("sysDownloadDone", (PART:gsub("/", "\\"))) end

describe("levi stats: the question", function()
  it("the first time it says what it will read, and waits a minute so that off can come first", function()
    local D = world(); ataxia.settings = {}
    expect(D.check()).toBeNil(); expect(#asked).toBe(0); expect(#said).toBe(1)
    for _, yes in ipairs({ "public GitHub page", "sees your internet address", "levi stats off" }) do expect(text()).toContain(yes) end
    expect(timers[#timers].s).toBe(60)
    local go = timers[#timers].f
    go(); expect(#asked).toBe(1); expect(#said).toBe(1)
    D = world(); ataxia.settings = {}; D.check(); D.command("off"); timers[#timers].f(); expect(#asked).toBe(0)
    D = world(); ataxia.settings = {}; D.command("on"); expect(text()).toContain("internet address"); expect(#asked).toBe(1)
  end)
  it("a clock that went back looks again; the folder is made; a refused address is said", function()
    local D = world(); D.check(); day = day - 3; expect(D.check()).toBeTrue(); expect(#asked).toBe(2)
    lfs = { mkdir = function(p) made = p end }
    D = world(); D.check(); lfs = nil; expect(made).toBe(HOME .. "/wades")
    local d = downloadFile
    downloadFile = function() return nil, "bad address" end
    D = world(); D.command("now"); downloadFile = d
    expect(text()).toContain("nothing to do: bad address")
  end)
  it("a minute after the load, once a day, and nothing of the player in the address", function()
    local D = world()
    handlers["ataxia system loaded"]()
    expect(#asked).toBe(0); expect(timers[#timers].s).toBe(60)
    timers[#timers].f()
    expect(#asked).toBe(1); expect(asked[1].path).toBe(PART); expect(saves).toBe(1)
    expect(asked[1].url).toBe("https://raw.githubusercontent.com/haterade22/Book-of-Leviticus/main/data/levi-stats.json")
    expect(D.check()).toBeNil(); expect(#asked).toBe(1)
    day = day + 1; expect(D.check()).toBeTrue(); expect(#asked).toBe(2)
    expect(#said).toBe(0)
  end)
  it("not when it is off, not with an own analysis, not before the settings, not without the function", function()
    local D = world(); D.command("off"); expect(ataxia.settings.stats.on).toBe(false); expect(D.check()).toBeNil()
    D.command("on"); expect(ataxia.settings.stats.on).toBeNil(); expect(#asked).toBe(1)
    D = world(); files[OWN], docs.own = "own", { boons = {} }; expect(D.check()).toBeNil(); expect(D.check(true)).toBeNil()
    D = world(); ataxia.settings = nil; expect(D.check()).toBeNil(); D.command("off"); expect(text()).toContain("not loaded")
    D = world(); local d = downloadFile; downloadFile = nil; local r = D.check(); downloadFile = d; expect(r).toBeNil()
  end)
  it("typed: the day's wait does not count, and the answer is said", function()
    local D = world(); D.check(); D.command("now"); expect(#asked).toBe(2)
    said = {}; arrives("2026-12-23"); expect(text()).toContain("nothing newer"); expect(files[PART]).toBeNil()
    said = {}; D.command("now"); handlers.sysDownloadError("sysDownloadError", "server replied: Not Found", PART)
    expect(text()).toContain("not downloaded: server replied: Not Found")
    said = {}; D = world(); D.check(); files[PART] = "half"
    handlers.sysDownloadError("sysDownloadError", "no route", PART)
    expect(#said).toBe(0); expect(files[PART]).toBeNil(); expect(ataxia.settings.stats.at).toBeNil() -- the next start tries again
    D.command("now"); arrives("2026-12-23"); said = {}; arrives("2026-12-23"); expect(#said).toBe(0) -- one answer for one question
  end)
end)

describe("levi stats: the file that comes", function()
  it("a newer one takes the place of the one in use, twice, and the boon screen reads it at once", function()
    local D, R = world()
    expect(R.insights().made).toBe("2026-12-23")
    D.check(); arrives("2026-12-30", { wades = 400 })
    expect(R.insights().made).toBe("2026-12-30"); expect(R.insightsSource()).toBe("shipped")
    expect(text()).toContain("400 wades"); expect(files[PART]).toBeNil()
    arrives("2027-01-06"); expect(R.insights().made).toBe("2027-01-06"); expect(files[FRESH .. ".old"]).toBeNil()
    put(SHIPPED, "2027-02-01"); R.forgetInsights(); expect(R.insights().made).toBe("2027-02-01") -- a newer package goes first again
  end)
  it("an older one, a broken one, another format or no date changes nothing", function()
    for _, c in ipairs({ { "2026-12-01" }, { "2026-12-23" }, { "2027-01-01", { format = 2 } }, { "soon" }, { 5 } }) do
      local D, R = world(); D.check(); arrives(c[1], c[2])
      expect(R.insights().made).toBe("2026-12-23"); expect(files[FRESH]).toBeNil(); expect(files[PART]).toBeNil(); expect(#said).toBe(0)
    end
    local D, R = world(); D.check(); files[PART] = "<html>"; handlers.sysDownloadDone("sysDownloadDone", PART)
    expect(files[FRESH]).toBeNil(); expect(files[PART]).toBeNil(); expect(#rows).toBe(1); expect(R.insights().made).toBe("2026-12-23")
    files[PART] = ("x"):rep(R.SHIPPED_MAX); handlers.sysDownloadDone("sysDownloadDone", PART); expect(files[FRESH]).toBeNil()
  end)
  it("the swap fails: the good file stays in use", function()
    local D, R = world(); D.check(); arrives("2026-12-30")
    held, said = PART, {}
    D.command("now"); arrives("2027-01-06"); held = nil
    expect(text()).toContain("cannot write the file: Permission denied")
    R.forgetInsights(); expect(R.insights().made).toBe("2026-12-30")
    expect(files[FRESH .. ".old"]).toBeNil(); expect(files[PART]).toBeNil()
  end)
  it("switched off while the file comes: it is not taken", function()
    local D, R = world(); D.check(); D.command("off"); said = {}; arrives("2027-01-01")
    expect(R.insights().made).toBe("2026-12-23"); expect(files[PART]).toBeNil(); expect(#said).toBe(0)
    D.command("now"); arrives("2027-01-01"); expect(R.insights().made).toBe("2027-01-01") -- typed: he wants it
  end)
  it("another script's download is not ours", function()
    world(); put(PART, "2027-01-01")
    handlers.sysDownloadDone("sysDownloadDone", HOME .. "/ataxiaNDB/Online.json")
    handlers.sysDownloadError("sysDownloadError", "x", HOME .. "/ataxiaNDB/Online.json")
    expect(files[PART] ~= nil).toBeTrue(); expect(files[FRESH]).toBeNil()
  end)
  it("levi stats says whose numbers they are", function()
    local D = world(); D.command(); expect(text()).toContain("215 wades, 2026-12-23"); expect(text()).toContain("It sends nothing")
    files = {}; ataxiaWades.forgetInsights(); said = {}; D.command(); expect(text()).toContain("the rules alone")
    D = world(); files[OWN], docs.own = "own", { boons = {} }; D.command("on"); D.command()
    expect(text()).toContain("your own wades"); expect(text():find("once a day", 1, true)).toBeNil()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
