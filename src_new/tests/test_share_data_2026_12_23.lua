-- `levi share` (misc_scripts/061): one cleaned file of the wade records. What may go is a list; everything else stays.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local shown, links, files, wrote, listing = {}, {}, {}, {}, {}
getMudletHomeDir = function() return "P" end
leviEcho = function(_, t) shown[#shown + 1] = t end
cecho = function() end
cechoLink = function(t, code) links[#links + 1] = { t = t, code = code } end
ataxiaVersion = "4.7.833"
gmcp = { Char = { Status = { name = "Leviticus (male human)" } } }
yajl = nil
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
tempTimer = function() return 1 end
ataxia = { settings = {}, mnemosyne = { knownBoon = function(n) return n == "Toxicologist" end } }
ataxiaMobs = { expect = function(n) return (n == "wisp" or n:find("^~")) and {} or nil end }
ataxiaTemp = {}
lfs = { attributes = function() return true end, mkdir = function() end,
        dir = function() local i = 0; return function() i = i + 1; return listing[i] end end }
local realIo = io
io = setmetatable({ open = function(p, m)
  if m == "rb" and files[p] then
    local rest = files[p]
    return { lines = function() return rest:gmatch("[^\n]+") end, close = function() end }
  elseif m == "wb" then return { write = function(_, s) wrote[#wrote + 1] = { p = p, s = s }; return true end, close = function() end } end
end }, { __index = realIo })
ataxiaFightShare, ataxiaShare = nil, nil
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/053_Fight_Share.lua")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/061_Share_Data.lua")
local D, enc = ataxiaShare, ataxiaFightShare.enc

local WHO = { class = "Serpent", race = "Human", lvl = 134.2, mhp = 11305, gold = 4735534 }
local DEATH = { e = "death", t = 100, n = 19, who = WHO, killer = "a fungal toad", room = "West Sabine Boulevard", log = "deaths/x.txt", lives = 3,
  den = { ["massive swamp python"] = 2, ["fungal toad"] = 1, agathon = 1, ["agathon's falcon"] = 1, wisp = 3 }, -- the recorder's shape (020 denAff)
  hits = { { -2, 2268, "unblockable", "fungal toad", "Agathon says, \"hello\"" }, { -1, 500, "physical cutting", "agathon", "x" } },
  tac = { { -25, "hit and run|", "HIT AND RUN -- Agathon is here", -25 } } }

local function make(rows, name)
  wrote, shown, links = {}, {}, {}
  listing = { ".", "..", "deaths", "report.html", name or "2026-12-23_094326.jsonl" }
  local out = {}
  for i, r in ipairs(rows) do out[i] = type(r) == "string" and r or enc(r) end
  files["P/wades/" .. (name or "2026-12-23_094326.jsonl")] = table.concat(out, "\n")
  D.command()
  return wrote[1] and wrote[1].s
end

describe("levi share: what is in the file", function()
  it("no name, gold, room, line text, reason, log file or other player", function()
    local s = make({ { e = "open", t = 1, ver = "x", name = "Leviticus", who = WHO }, { e = "start", t = 2, who = WHO }, DEATH,
      { e = "claim", t = 3, n = 5, b = "Leviticus wins" }, { e = "claim", t = 4, n = 6, b = "(ECHO) Toxicologist" },
      { e = "rip", t = 5, n = 6, sec = 9, kills = { agathon = 1, ["lava wyrm"] = 4 } }, { e = "status", t = 6, n = 7, affixes = { "Leviticus rules" } } })
    for _, no in ipairs({ "Leviticus", "leviticus", "4735534", "Sabine", "deaths/", "Agathon", "agathon", "wins", "hello", "HIT AND RUN" }) do
      expect(s:find(no, 1, true)).toBeNil()
    end
    for _, yes in ipairs({ "Serpent", "11305", "a fungal toad", '"massive swamp python":2', '"wisp":3', '"lava wyrm":4', "2268", "hit and run|", "(ECHO) Toxicologist", "me rules" }) do
      expect(s).toContain(yes)
    end
  end)
  it("a kind or a field that is not on the list stays out", function()
    local s = make({ { e = "start", t = 2, who = WHO }, { e = "status", t = 3, n = 4, lives = 3, secret = "x1" }, { e = "chat", t = 4, text = "x2" } })
    expect(s).toContain("\"lives\":3"); expect(s:find("x1", 1, true)).toBeNil(); expect(s:find("x2", 1, true)).toBeNil()
  end)
  it("a boss of one word stays, another single name does not", function()
    expect(D.source("Ramean", "Ramean")).toBe("Ramean"); expect(D.source("agathon", "Ramean")).toBe("?")
    expect(D.source("Terias, the Observer", "Terias, the Observer")).toBe("Terias, the Observer")
    local seen = D.denizens({ { den = { ["fire wyrm"] = 1, ["darius' falcon"] = 1, ["will-o'-the-wisp of fire"] = 2 } } }, {})
    expect(D.source("a fire wyrm", nil, seen)).toBe("a fire wyrm"); expect(D.source("Agathon Smith", nil, seen)).toBe("?")
    expect(D.source("darius' falcon", nil, seen)).toBe("?"); expect(D.source("will-o'-the-wisp of fire", nil, seen)).toBe("will-o'-the-wisp of fire")
  end)
  -- 2026-12-24: small letters were enough, and the recorder writes every source in small letters.
  it("another player's name of several words in small letters does not go; a denizen of another row or file does", function()
    local s = make({ { e = "death", t = 1, n = 6, killer = "agathon smith, the bold", hits = { { -1, 5, "cold", "agathon smith", "x" }, { -1, 6, "cold", "lava wyrm", "x" },
        { -1, 7, "cold", "chief inspector wavel", "x" } } },
      { e = "rip", t = 5, n = 6, boss = "Chief Inspector Wavel", hit = { { "smith agathon", "cold", 1, 5, 5 } }, kills = { ["lava wyrm"] = 1 } } })
    for _, no in ipairs({ "gathon", "smith", "bold" }) do expect(s:find(no, 1, true)).toBeNil() end
    for _, yes in ipairs({ '6,"cold","lava wyrm"', '"chief inspector wavel"', '5,"cold","?"' }) do expect(s).toContain(yes) end
    listing = { "2026-12-22_094326.jsonl", "2026-12-23_094326.jsonl" }
    files["P/wades/2026-12-23_094326.jsonl"] = enc({ e = "rip", t = 9, n = 6, kills = { ["ash wyrm"] = 1 } })
    files["P/wades/2026-12-22_094326.jsonl"] = enc({ e = "death", t = 1, n = 6, killer = "an ash wyrm" })
    wrote = {}; D.command(); files["P/wades/2026-12-22_094326.jsonl"] = nil
    expect(wrote[1].s).toContain('"killer":"an ash wyrm"')
  end)
  it("a denizen named after a player goes out in no field; a boss with 'the' keeps his hits", function()
    local s = make({ { e = "death", t = 1, n = 6, killer = "an effigy of Agathon", den = { ["an effigy of Agathon"] = 1, ["a soldier of Osterrych"] = 1 },
        hits = { { -1, 5, "cold", "effigy of agathon", "x" }, { -1, 6, "cold", "soldier of osterrych", "x" } } },
      { e = "death", t = 2, n = 7, boss = "the Great Mhunna", killer = "the Great Mhunna", den = { ["the Great Mhunna"] = 1 },
        hits = { { -1, 7, "cold", "great mhunna", "x" } } } })
    expect(s:find("gathon", 1, true)).toBeNil()
    expect(s:find("soldier", 1, true)).toBeNil() -- not in this test's table
    for _, yes in ipairs({ '7,"cold","great mhunna"', '"killer":"the Great Mhunna"' }) do expect(s).toContain(yes) end
    local was = ataxiaMobs.expect
    ataxiaMobs.expect = function(n) return n == "a soldier of Osterrych" and {} or nil end
    local seen = D.denizens({ { den = { ["a soldier of Osterrych"] = 1, ["The Fire Wyrm"] = 1 } } }, {})
    ataxiaMobs.expect = was
    expect(D.source("soldier of osterrych", nil, seen)).toBe("soldier of osterrych"); expect(D.source("fire wyrm", nil, seen)).toBe("?")
  end)
  it("a row without a known source holds the start of the game's line: it does not go out", function()
    local s = make({ { e = "rip", t = 5, n = 6, hit = { { "~Agathon slashes into you with a fine", "physical cutting", 3, 900, 400 }, { "lava wyrm", "asphyxiation", 1, 50, 50 } },
        kills = { ["~The wind of West Sabine"] = 1, ["lava wyrm"] = 1 } },
      { e = "death", t = 6, n = 6, killer = "~agathon looks at you", hits = { { -1, 5, "cold", "~agathon looks at you", "x" } } } })
    for _, no in ipairs({ "~", "gathon", "Sabine" }) do expect(s:find(no, 1, true)).toBeNil() end
    for _, yes in ipairs({ '"physical cutting"', '"asphyxiation"', '"lava wyrm"' }) do expect(s).toContain(yes) end
  end)
  it("a character's name that is also a field's name changes values only", function()
    local v = D.hideNames({ fire = 3, b = "Fire burns" }, { "fire" })
    expect(v.fire).toBe(3); expect(v.b).toBe("me burns")
    expect(D.hideNames({ kills = { ["effigy of leviticus"] = 2 } }, { "leviticus" }).kills["effigy of me"]).toBe(2)
  end)
  it("a broken row costs that row only", function()
    local s = make({ "{\"e\":\"start", { e = "status", t = 3, n = 7, lives = 2 } })
    expect(s).toContain("\"n\":7")
  end)
end)

describe("levi share: nothing is sent", function()
  it("it writes one file in its own folder, says so, and offers three links", function()
    make({ { e = "start", t = 2, who = WHO }, DEATH })
    expect(#wrote).toBe(1); expect(wrote[1].p).toBe("P/levi-share/levi-wades.txt")
    expect(table.concat(shown, " ")).toContain("Nothing was sent.")
    expect(#links).toBe(3)
    local src = realIo.open("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/061_Share_Data.lua"):read("*a")
    for _, no in ipairs({ "postHTTP", "putHTTP", "getHTTP", "downloadFile", "webhook" }) do expect(src:find(no, 1, true)).toBeNil() end
  end)
  it("it says that all recorded wades go in, with their times and the kinds of rows", function()
    make({ { e = "start", t = 2, who = WHO }, DEATH })
    local s = table.concat(shown, " ")
    for _, yes in ipairs({ "all your recorded wades", "the time of each", "afflictions", "defences", "deaths", "rewards", "what LEVI chose", "a random number that ties your files together", "The page is public" }) do
      expect(s).toContain(yes)
    end
  end)
  it("no record yet: it says so and writes nothing", function()
    make({}, "notes.txt")
    expect(#wrote).toBe(0); expect(shown[1]).toContain("no wade is recorded yet")
  end)
end)

describe("the question after a wade", function()
  local timers, saves, me, opts
  tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
  ataxia_saveSettings = function(_, o) saves = saves + 1; opts = o end
  ataxia_isMaintainer = function() return me end
  local function fresh(share)
    timers, saves, me, opts = {}, 0, false, nil
    ataxia.settings = { share = share }
    gmcp = { Char = { Status = { name = "Agathon (male human)" } } }
    ataxiaBasher = { inMnemosyne = false }
    files["P/wades/2026-12-23_094326.jsonl"] = enc(DEATH)
    listing = { "2026-12-23_094326.jsonl" }
    wrote, shown, links = {}, {}, {}
  end
  local function ends(n) timers = {}; local a, why = D.onWadeEnd(n); if timers[1] then timers[1].f() end; return a, why end
  local function press(t) for _, l in ipairs(links) do if l.t:find(t, 1, true) then return assert(loadstring(l.code))() end end error("no link " .. t) end

  it("asks three times at most, writes nothing without a yes, and never asks the maintainer", function()
    fresh()
    for i = 1, 3 do links = {}; expect(ends(12)).toBeTrue(); expect(#links).toBe(3); expect(ataxia.settings.share.asked).toBe(i) end
    links = {}
    local a, why = ends(12)
    expect(a).toBeNil(); expect(why).toBe("asked 3 times"); expect(#links).toBe(0); expect(#wrote).toBe(0); expect(saves).toBe(3)
    expect(opts.keepNdb).toBeTrue()
    fresh(); me = true; expect(ends(40)).toBeNil(); expect(#shown).toBe(0)
    fresh(); expect(ends(4)).toBeNil(); expect(ends(nil)).toBeNil(); expect(#shown).toBe(0)
  end)
  it("the question says what goes before the player answers, 15 s after the end", function()
    fresh(); D.onWadeEnd(12); expect(timers[1].s).toBe(15); expect(#shown).toBe(0)
    timers[1].f()
    for _, yes in ipairs({ "all your recorded wades", "public" }) do expect(table.concat(shown, " ")).toContain(yes) end
  end)
  it("a no inside the 15 seconds: no question", function()
    fresh(); D.onWadeEnd(12); D.answer("no"); shown = {}
    timers[1].f(); expect(#links).toBe(0); expect(#shown).toBe(0)
  end)
  it("whose wade it is is not known: no question", function()
    fresh(); gmcp = {}
    local a, why = ends(12)
    expect(a).toBeNil(); expect(why).toBe("no name yet"); expect(#links).toBe(0)
  end)
  it("settings not loaded: it says that the answer is not kept", function()
    fresh(); ataxia.settings = nil; D.answer("no")
    expect(#shown).toBe(1); expect(shown[1]).toContain("not loaded yet"); expect(saves).toBe(0)
    shown = {}; D.answer("yes"); expect(#shown).toBe(1); expect(#wrote).toBe(0)
  end)
  it("yes with the wade log off: it says that no link will come", function()
    fresh(); ataxia.settings.wadelog = { on = false }; D.answer("yes")
    expect(table.concat(shown, " ")).toContain("wade log is off")
    fresh(); D.answer("yes"); expect(table.concat(shown, " "):find("wade log is off", 1, true)).toBeNil()
  end)
  it("no is final until levi share on; after a yes each wade shows a link, and only the click writes", function()
    fresh(); ends(12); saves = 0; press("No")
    expect(ataxia.settings.share.answer).toBe("no"); expect(saves).toBe(1); shown = {}
    expect(ends(30)).toBeNil(); expect(#shown).toBe(0); expect(#wrote).toBe(0)
    D.command("on"); expect(#wrote).toBe(1)
    links = {}; ends(30); expect(#wrote).toBe(1); expect(#links).toBe(1); press("Write the file"); expect(#wrote).toBe(2)
    D.command("off"); links = {}; ends(30); expect(#wrote).toBe(2); expect(#links).toBe(0)
    fresh(); ends(12); saves = 0; press("Yes"); expect(ataxia.settings.share.answer).toBe("yes"); expect(saves).toBe(2); expect(#wrote).toBe(1)
    fresh(); ends(12); press("Show me the file"); expect(#wrote).toBe(1); expect(ataxia.settings.share.answer).toBeNil()
  end)
  it("one random number for all files of a player, forgotten by levi share off", function()
    local function id() D.command(); return wrote[#wrote].s:match('^[^\n]*"id":"(%x+)"') end
    fresh(); local one = id()
    expect(#one).toBe(12); expect(id()).toBe(one); expect(ataxia.settings.share.id).toBe(one)
    D.command("off"); expect(ataxia.settings.share.id).toBeNil()
    local two = id(); expect(#two).toBe(12); expect(two ~= one).toBe(true)
    ataxia.settings.share.id = "Agathon"; expect(id():find("^%x+$") ~= nil).toBe(true) -- a hand-edited setting does not go out
    ataxia.settings = nil; D.command(); expect(wrote[#wrote].s:match("^[^\n]*"):find('"id"', 1, true)).toBeNil()
  end)
  it("not inside the next wade, and that is no question asked", function()
    fresh(); ataxiaBasher.inMnemosyne = true
    ends(12); expect(#shown).toBe(0); expect((ataxia.settings.share or {}).asked).toBeNil()
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
