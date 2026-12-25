-- test_room_window_2026_12_22.lua -- v4.7.824: the Room window (mnemosyne/031) and the window places for each screen size (misc_scripts/058).
-- User, 2026-12-22, about the space between the chat and the wade map: "Identify the best use of this space and fill it in with tha
-- information for us"; and "implement for us to" to a chat about one layout for a small and one for a big screen.
-- REAL code: 031, 058, basher/001's CONSIDER reader (its lines are CAPTURED, OURS). One Lua state: every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local realSave, realLoad, realExists = table.save, table.load, io.exists

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local ok, err = pcall(function()
local clock, handlers, timers, echoes = 5000, {}, {}, {}
getEpoch = function() return clock end
registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn; return ev end
killAnonymousEventHandler = function() end
tempTimer = function(s, fn) timers[#timers + 1] = fn; return #timers end
killTimer = function(id) timers[id] = false end
leviEcho = function(tag, s) echoes[#echoes + 1] = tag .. "|" .. s end
ataxia_saveSettings = function() end
send = function() error("the window sends nothing", 0) end
matches, line, target, ataxiagui, zgui, tarc, main = nil, nil, nil, nil, nil, nil, nil
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = {} } }
ataxiaTemp, ataxiaBasher = {}, {}
ataxia = { settings = {}, vitals = {}, denizensHere = {}, afflictions = {}, mnemosyne = {} }
dofile(SCR .. "basher/001_Bashing_Functions.lua")
dofile(SCR .. "mnemosyne/031_Room_Window.lua")
local M = ataxia.mnemosyne
local P = M.roomPanel
local cfg, round = {}, {}
M._cfg = function() return cfg end
M.echo = function(s) echoes[#echoes + 1] = s end
ataxiaBasher_isOwnDenizen = function(n) return n:find("falcon") ~= nil end
ataxiaBasher_safeHp = function() return ataxia.vitals.hp end
ataxiaBasher_infoHp = function() return 25 end
ataxiaBasher_towerBoon = function(f) return f == true end
ataxiaBasher_breaksShields = function(n) return n:find("lich") ~= nil end
ataxiaBasher_bloodshieldIsUp = function() return ataxiaTemp.up == true end
ataxiaBasher_groundRunesHere = nil
mnemLycFury = nil

local function world()
  clock, echoes, cfg = clock + 1000, {}, {}
  ataxiaTemp = { denizenState = {}, layouts = ataxiaTemp.layouts }
  ataxiaBasher.denizenResist, ataxiaBasher.inMnemosyne = {}, true
  target = 501
  ataxia.vitals = { hp = 8000, maxhp = 10000, sipbal = true }
  ataxia.denizensHere = { [501] = "a muscular angelic razer", [502] = "a lich of Nemuritoaure", [7] = "a razor-beaked falcon" }
  round = { 2000, 2, 2 }
  local blows = { ["muscular angelic razer"] = 800, ["lich of nemuritoaure"] = 3600 }
  M.magiKite = { knownBlow = function(k) return blows[k], blows[k] and 40 end }
  M.swarm = { escapeLine = function() return 30 end, _roomRound = function() return unpack(round, 1, 4) end }
  M.run, M.map = { ripple = 40 }, { current = 9, shortDir = function(d) return d:sub(1, 1) end }
  M.mantleNext = function() return nil end
end
local function bare(s) return (s:gsub("<[%d,:]+>", ""):gsub("<r>", "")) end
-- No fills, and runs of spaces as one: the columns have their own test.
local function plain(w, rows) return (bare(table.concat((P.lines(w or 100, rows)), "\n")):gsub(" +", " ")) .. "\n" end
local function has(s, w) return s:find(w, 1, true) ~= nil end

describe("the Room window: the text (v4.7.824)", function()
  it("one round of theirs, and how many we can take before the escape line", function()
    world()
    expect(plain()).toContain(" ROOM 2 denizens 2.5 rounds to the escape line (30%) \n")
    expect(plain()).toContain(" HP 80% their round 2,000 = 20% \n")
    expect(plain(50)).toContain(" ROOM 2 denizens 2.5 rounds left \n")                    -- narrow: the short form, never cut
    round = { 2000, 2, 1 }; expect(plain()).toContain("their round about 2,000 = 20%")
    round = { nil, 2, 0, "not known" }; expect(plain()).toContain("a round of theirs: not known yet")
    round = { 2000, 2, 2 }; ataxia.vitals.hp = 2900; expect(plain()).toContain("UNDER THE ESCAPE LINE")
    world(); ataxiaBasher.inMnemosyne = false                     -- outside no blow is on record: health and traits only
    local s = plain(); expect(s).toContain(" ROOM 2 denizens \n"); expect(has(s, "BIGGEST HIT")).toBeFalse(); expect(has(s, "escape line")).toBeFalse(); expect(s).toContain("breaks shields")
  end)
  it("the target first with its health, then the hardest hitter; our falcon is no denizen", function()
    world(); local s = plain()
    expect(has(s, "falcon")).toBeFalse()
    local a, b = s:find(" >muscular angelic razer 25% 800 8%", 1, true), s:find(" lich of Nemuritoaure ?? 3,600 36% breaks shields", 1, true)
    expect(a ~= nil and b ~= nil and a < b).toBeTrue()
    M.run.ripple = 41; expect(plain()).toContain("~3,600 36%"); M.run.ripple = 40   -- a blow of an earlier ripple
    ataxiaTemp.denizenState[502] = { hpp = 61 }; expect(plain()).toContain("lich of Nemuritoaure 61% 3,600")
    expect(P.shortName("The pit demon is here.")).toBe("pit demon"); expect(P.shortName("An angelic razer stands here.")).toBe("angelic razer")
    ataxia.denizensHere[3] = "a rat"; s = plain()                  -- the lowest id, and no blow of it is known: last
    expect(s:find("lich of", 1, true) < s:find("rat ", 1, true)).toBeTrue()
  end)
  it("what CONSIDER said, from the game's own lines", function()
    world()
    local name = "a muscular angelic razer"
    for _, l in ipairs({ "It will track foes who flee.", "It will block those who attempt to flee.", "It can fly.", "It will enrage at low health.",
      "It cannot be dealt a critical strike.", "It is hardened against critical strikes.", "It will heal its wounds in the heat of battle.",
      "Physical cutting:         33%", "Physical blunt:           33%", "Fire:                     66%" }) do
      expect(ataxiaBasher_considerOther(name, l)).toBe("stored")
    end
    expect(table.concat(P.traits(name), ", ")).toBe("chases, blocks the door, no crits, hard to crit, enrages, heals itself, flies, resists 66%: fire, resists 33%: blunt cutting")
    expect(#P.traits("a thing we never asked about")).toBe(0)
    -- Under Prey the game says "It will track foes who flee." of every denizen (OURS, 9 of 9 blocks): not kept, the other lines are.
    local has = M.runHasAffix
    M.runHasAffix = function(n) return n == "Prey" end
    ataxiaBasher_considerOther("a barrow bat", "It will track foes who flee."); ataxiaBasher_considerOther("a barrow bat", "It can fly.")
    M.runHasAffix = has
    expect(table.concat(P.traits("a barrow bat"), ", ")).toBe("flies")
  end)
  it("a row never passes the window's width", function()
    world(); ataxiaBasher_considerOther("a muscular angelic razer", "It will track foes who flee.")
    for _, t in ipairs({ "Cold", "Fire", "Poison", "Psychic", "Magic", "Asphyxiation" }) do ataxiaBasher_considerOther("a muscular angelic razer", t .. ":     " .. #t .. "3%") end
    P.noteGlance(9, "north", 2, { "A towering angelic razer stands motionlessly here.", "A pit demon is here, dripping ichor." })
    P.noteGlance(9, "east", 3, { "A towering angelic razer stands motionlessly here.", "A pit demon is here, dripping ichor." })
    ataxiaTemp.bloodshieldKills, mnemLycFury, ataxiaTemp.lycFrenzyAt = 3, true, clock
    M.mantleNext = function() return 16.2 end
    ataxiaBasher_groundRunesHere = function() return { "dagaz", "sowulu", "uruz" } end
    for _, w in ipairs({ 50, 60, 70, 85, 100 }) do
      local ls, blank = P.lines(w)
      for _, l in ipairs(ls) do expect(#bare(l)).toBe(w) end            -- every row is filled to the width: one surface
      expect(#bare(blank)).toBe(w)
      expect(plain(w)).toContain("runes here: dagaz, sowulu, uruz")   -- a long READY goes on in the next row
    end
    mnemLycFury, ataxiaBasher_groundRunesHere = nil, nil
  end)
  it("next door: what a glance saw, by door, for this room and ripple, and not when it is old", function()
    world()
    P.noteGlance(9, "north", 2, { "A towering angelic razer stands motionlessly here.", "A pit demon is here, dripping ichor." })
    P.noteGlance(9, "east", 0, {}); P.noteGlance(8, "south", 5, {})
    local s = plain()
    expect(s).toContain(" NEXT DOOR \n N 2 towering angelic razer, pit demon 0s ago \n E empty 0s ago \n")   -- the fullest first
    ataxiagui = { style = { TEXT = { safe = "sf", plain = "pl" } } }; local keepCT = color_table; color_table = { sf = { 1, 2, 3 }, pl = { 4, 5, 6 } }
    expect(has(table.concat((P.lines(100))), "<1,2,3:16,16,22>empty")).toBeTrue()
    clock = clock + 12; expect(has(table.concat((P.lines(100))), "<4,5,6:16,16,22>empty")).toBeTrue(); clock = clock - 12; ataxiagui = nil; color_table = keepCT
    clock = clock + 61; expect(has(plain(), "NEXT DOOR")).toBeFalse()
    P.noteGlance(9, "north", 1, {}); M.run.ripple = 41; expect(has(plain(), "NEXT DOOR")).toBeFalse()
    P.noteGlance(9, "east", 3, {}); expect(plain()).toContain(" NEXT DOOR \n E 3 denizens 0s ago \n")
  end)
  it("what is ready, and in how many seconds the rest is", function()
    world(); ataxiaTemp.bloodshieldKills = 3; mnemLycFury = true; ataxiaTemp.lycFrenzyAt = clock - 18
    ataxiaBasher_groundRunesHere = function() return { "dagaz", "uruz" } end
    M.mantleNext = function() return 6.2 end
    expect(plain(130)).toContain(" READY \n bloodshield 3/5 kills frenzy 12s sip tree mantle cures in 7s runes here: dagaz, uruz \n")
    local ON, OFF = "<255,255,255:25,75,45> ", "<160,160,170:38,38,52> "                  -- the chips: ready, and not yet
    local raw = table.concat((P.lines(130)), "\n")
    expect(has(raw, OFF .. "frenzy 12s ")).toBeTrue(); expect(has(raw, ON .. "sip ")).toBeTrue()
    ataxiaTemp.bloodshieldReady, ataxiaTemp.usedTree, clock = true, true, clock + 20
    local s = table.concat((P.lines(100)), "\n")
    expect(has(s, ON .. "bloodshield ")).toBeTrue(); expect(has(s, "3/5")).toBeFalse(); expect(has(s, ON .. "frenzy ")).toBeTrue()
    expect(has(s, OFF .. "tree used ")).toBeTrue()                 -- the word says it, not the colour alone
    ataxiaTemp.usedTree = nil; expect(has(table.concat((P.lines(100))), ON .. "tree ")).toBeTrue()
    ataxia.vitals.sipbal = false; expect(has(table.concat((P.lines(100))), OFF .. "sip used ")).toBeTrue(); ataxia.vitals.sipbal = true
    ataxiaTemp.bloodshieldKillAt = clock - 200; expect(plain()).toContain("bloodshield 0/5 kills")   -- three minutes with no kill drain the cloak
    ataxiaTemp.bloodshieldKillAt = clock - 100; expect(has(plain(), "/5")).toBeFalse()
    ataxiaTemp.up = true; expect(plain()).toContain("bloodshield UP")
    mnemLycFury = nil; ataxiaBasher_groundRunesHere = nil
  end)
  it("reading the runes of the room changes nothing: a guessed leave for a second does not forget them", function()
    world(); local keepRoom = gmcp.Room
    gmcp.Room = { Info = { num = 9 } }
    local src = assert(io.open(SCR .. "basher/002_Class_Bashing.lua", "rb")); local t = src:read("*a"):gsub("\r\n", "\n"); src:close()
    local from = assert(t:find("local function runeHere()", 1, true)); local to = assert(t:find("-- The game's line \"You begin sketching an uruz", from, true))
    local a = assert(t:find("function ataxiaBasher_groundRunesHere()", 1, true)); local b = assert(t:find("\nend\n", a, true))
    local begun = "function ataxiaBasher_groundRuneBegun(rune) runeRoom().lies[rune] = true end\n"
    assert((loadstring or load)(t:sub(from, to - 1) .. begun .. t:sub(a, b + 4)))()
    ataxiaBasher_groundRuneBegun("uruz")
    expect(table.concat(ataxiaBasher_groundRunesHere())).toBe("uruz")
    ataxiaBasher.inMnemosyne = false; expect(#ataxiaBasher_groundRunesHere()).toBe(0)
    ataxiaBasher.inMnemosyne = true; expect(table.concat(ataxiaBasher_groundRunesHere())).toBe("uruz")
    gmcp.Room.Info.num = 10; expect(#ataxiaBasher_groundRunesHere()).toBe(0)
    ataxiaTemp.rwRunes = nil; expect(#ataxiaBasher_groundRunesHere()).toBe(0); expect(ataxiaTemp.rwRunes).toBeNil()
    gmcp.Room, ataxiaBasher_groundRunesHere, ataxiaBasher_groundRuneBegun = keepRoom, nil, nil
  end)
  it("nobody here, eight here, and no data at all: no error", function()
    world(); ataxia.denizensHere = {}; expect(plain()).toContain(" ROOM nobody here \n"); expect(has(plain(), "DENIZEN")).toBeFalse()
    for i = 1, 9 do ataxia.denizensHere[i] = "a rat" end; expect(plain()).toContain(" and 2 more \n")
    ataxia.vitals, M.swarm, M.magiKite, M.map, M.run, target = {}, nil, nil, nil, nil, "Bob"
    expect(plain()).toContain("9 denizens")
  end)
end)

describe("the Room window: the look (v4.7.830)", function()
  it("the columns stand under each other, and a trait goes on in the next row, never cut", function()
    world(); local keep = P.traits
    P.traits = function(n) return n:find("razer") and { "chases", "blocks the door", "resists 33%: blunt cutting asphyxiation electric", "weak 20%: cold" } or { "no crits" } end
    local ls = P.lines(88, 40)
    local rows = {}
    for i, l in ipairs(ls) do rows[i] = bare(l) end
    local h; for i, l in ipairs(rows) do if l:find("DENIZEN ", 1, true) then h = i end end
    local at = rows[h]:find("WATCH FOR", 1, true)
    expect(rows[h + 1]:find("chases", 1, true)).toBe(at)
    local all, i = "", h + 1
    while not rows[i]:find("lich", 1, true) do
      expect(rows[i]:sub(at - 1, at - 1)).toBe(" "); all = all .. " " .. rows[i]:sub(at):gsub(" +$", ""); i = i + 1
    end
    expect(all).toBe(" chases, blocks the door, resists 33%: blunt cutting asphyxiation electric, weak 20%: cold")
    expect(rows[i]:find("no crits", 1, true)).toBe(at)
    P.traits = keep
  end)
  it("a low window: the traits before the doors, and a list that was cut says how many words went", function()
    world(); local keep = P.traits
    P.traits = function(n) return n:find("razer") and { "chases", "blocks the door", "resists 33%: blunt cutting asphyxiation electric", "weak 20%: cold", "flies" } or { "no crits" } end
    P.noteGlance(9, "north", 2, {}); P.noteGlance(9, "east", 0, {})
    local cut, full
    for rows = 8, 24 do
      local s = plain(88, rows)
      expect(#P.lines(88, rows) <= rows).toBeTrue()
      if s:find(" %+%d+ ") then cut = true; expect(has(s, "NEXT DOOR")).toBeFalse() end    -- no door while a trait is missing
      if has(s, "NEXT DOOR") then full = true; expect(has(s, "flies")).toBeTrue() end
    end
    expect(cut).toBeTrue(); expect(full).toBeTrue()
    P.traits = keep
  end)
  it("our health: red under the escape line, amber for their next round, green for the rest", function()
    world(); ataxiagui = { style = { HUD = { empty = { 9, 9, 9 }, soft = { high = { 1, 1, 1 }, mid = { 2, 2, 2 }, low = { 3, 3, 3 } } } } }
    local function count(c) local n = 0; for _ in P.lines(88)[2]:gmatch("<255,255,255:" .. c .. "> ") do n = n + 1 end; return n end
    expect(count("3,3,3")).toBe(12); expect(count("1,1,1")).toBe(12); expect(count("2,2,2")).toBe(8); expect(count("9,9,9")).toBe(8)   -- 30, 30, 20, 20 of 100
    ataxiagui = nil
  end)
  it("a low window: the denizens and what is ready stand, the doors give way; no more rows than it has", function()
    world()
    for i = 1, 5 do ataxia.denizensHere[i] = "a rat" end
    P.noteGlance(9, "north", 2, {}); P.noteGlance(9, "east", 0, {})
    for rows = 8, 24 do
      local ls = P.lines(88, rows)
      expect(#ls <= rows).toBeTrue()
      local s = plain(88, rows); expect(s).toContain("READY"); expect(s).toContain("muscular angelic razer")
    end
    expect(has(plain(88, 13), "NEXT DOOR")).toBeFalse(); expect(has(plain(88, 24), "NEXT DOOR")).toBeTrue()
    expect(plain(88, 9)).toContain(" more ")
  end)
end)

describe("the Room window: the place and the drawing", function()
  local wins, shown, clears
  local function screen(chatBottom, mapTop)
    world(); shown, clears = {}, 0
    getMainWindowSize = function() return 2560, 1250 end
    local function box(y, h) return { get_x = function() return 1831 end, get_y = function() return y end, get_width = function() return 728 end,
      get_height = function() return h end } end
    ataxia.chat = { window = box(0, chatBottom) }; zgui = { map = { window = box(mapTop, 500) } }
    ataxiagui = { style = { CHROME = {}, TEXT = {} } }
    wins = {}
    Adjustable = { Container = { new = function(_, a) wins[#wins + 1] = a
      return { hidden = false, changeMenuStyle = function() end, show = function(w) w.hidden = false end, hide = function(w) w.hidden = true end, get_width = function() return 728 end } end } }
    Geyser = { MiniConsole = { new = function() return { clear = function() clears = clears + 1 end, decho = function(_, t) shown[#shown + 1] = t end } end } }
  end
  it("it takes the free space between the chat and the map", function()
    screen(460, 748); expect(P.show()).toBeTrue()
    expect(wins[1].x).toBe("71.52%"); expect(wins[1].y).toBe("36.80%"); expect(wins[1].width).toBe("28.44%"); expect(wins[1].height).toBe("23.04%")
  end)
  it("no free space: no window, unless the player asks for it", function()
    screen(700, 748); expect((P.show())).toBeFalse(); expect(#wins).toBe(0)
    P.toggle(true); expect(#wins).toBe(1)
  end)
  it("a drawing at most every 0.4 s and only for a new text", function()
    screen(460, 748); P.show(); expect(clears).toBe(1)
    handlers["gmcp.Char.Vitals"](); expect(clears).toBe(1)
    clock = clock + 1; handlers["gmcp.Char.Vitals"](); expect(clears).toBe(1)
    ataxia.vitals.hp = 5000; clock = clock + 1; handlers["gmcp.Char.Vitals"](); expect(clears).toBe(2)
    ataxia.vitals.hp = 4000; clock = clock + 0.1; handlers["gmcp.Char.Vitals"](); expect(clears).toBe(2)
  end)
  it("no free space, but the player placed it before: it comes back at the start", function()
    screen(700, 748)
    local seen
    getMudletHomeDir = function() return "/p" end
    io.exists = function(f) seen = f; return true end
    expect(P.show()).toBeTrue(); expect(seen).toBe("/p/AdjustableContainer/ataxia.mnemosyne.room.window.lua")
    io.exists = realExists
  end)
  it("off hides it and stays off", function()
    screen(460, 748); P.show(); cfg.roomWindow = false; expect(P.draw(true)).toBeFalse(); P.toggle(false)
    expect(ataxiagui.roomWindow.window.hidden).toBeTrue(); expect(cfg.roomWindow).toBeFalse()
    clock = clock + 60; ataxia.vitals.hp = 10; handlers["gmcp.Char.Vitals"](); expect(clears).toBe(1)
  end)
end)

describe("the window places for each screen size (levi layout)", function()
  local disk, w, h, all
  local function win(x) return { x = x, y = "1%", width = "20%", height = "30%", windowname = "main",
    move = function(c, a, b) c.x, c.y = a, b; c.moves = (c.moves or 0) + 1 end, resize = function(c, a, b) c.width, c.height = a, b end } end
  local function click(name) handlers["AdjustableContainerRepositionFinish"](nil, name, 1, 1, 1, 1) end
  local function drag(name) handlers["AdjustableContainerReposition"](nil, name, 1, 1, 1, 1, true); click(name) end
  local function start()
    world(); disk, w, h = nil, 2560, 1253
    all = { chat = win("71%"), map = win("74%") }
    Adjustable = { Container = { all = all } }
    getMainWindowSize = function() return w, h end
    getMudletHomeDir = function() return "/p" end
    io.exists = function() return disk ~= nil end
    table.save = function(_, t) disk = t end
    table.load = function(_, t) for k, v in pairs(disk) do t[k] = v end end
    ataxiaTemp = {}
    dofile(SCR .. "misc_scripts/058_Window_Layouts.lua")
  end
  local function resize(a, b) w, h = a, b; timers = {}; handlers["sysWindowResizeEvent"](); for _, f in ipairs(timers) do if f then f() end end end
  it("a small and a big screen: each gets its own places back", function()
    start(); clock = clock + 60
    resize(1920, 1000)                                     -- the big one is stored on the way out
    expect(disk.sizes["2560x1253"].windows.chat.x).toBe("71%")
    all.chat:move("60%", "5%"); all.chat:resize("35%", "44%"); clock = clock + 60          -- the player's place on the small screen
    resize(2560, 1253)
    expect(all.chat.x).toBe("71%"); expect(disk.sizes["1920x1000"].windows.chat.x).toBe("60%")
    clock = clock + 60; resize(1920, 1010)                  -- 10 pixels are no other screen
    expect(all.chat.x).toBe("60%"); expect(all.map.x).toBe("74%")
    expect(all.chat.width).toBe("35%"); expect(all.chat.height).toBe("44%")
  end)
  it("sizes that we only pass through are not stored, nor a minimised Mudlet", function()
    start(); resize(1500, 900); resize(1200, 800); expect(disk).toBeNil()
    clock = clock + 60; resize(200, 30); expect(disk).toBeNil()
  end)
  it("the exit stores the size, and the next start on that size loads it", function()
    start(); clock = clock + 60; handlers["sysExitEvent"]()
    expect(disk.sizes["2560x1253"] ~= nil).toBeTrue()
    all.chat.x = "10%"; ataxiaTemp = {}; timers = {}
    dofile(SCR .. "misc_scripts/058_Window_Layouts.lua")
    handlers["sysLoadEvent"](); for _, f in ipairs(timers) do f() end
    expect(all.chat.x).toBe("71%")
  end)
  local function run() local t = timers; timers = {}; for _, f in ipairs(t) do if f then f() end end end
  it("a window that is built after the login gets its place then, and the exit does not overwrite it before", function()
    start(); clock = clock + 60; handlers["sysExitEvent"]()                 -- the big screen's places are known
    local chat = all.chat; all.chat = nil
    ataxiaTemp = {}; timers = {}
    dofile(SCR .. "misc_scripts/058_Window_Layouts.lua")
    handlers["sysLoadEvent"](); run()
    chat.x = "10%"; all.chat = chat                                         -- the chat comes with the small screen's place
    clock = clock + 60; handlers["sysExitEvent"]()
    expect(disk.sizes["2560x1253"].windows.chat.x).toBe("71%")
    handlers["gmcp.Char.Name"](); run()
    expect(all.chat.x).toBe("71%")
    all.chat.x = "33%"; ataxiaLayouts.late(); expect(all.chat.x).toBe("33%") -- once for each size: the player's hand wins
    drag("chat"); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("33%")
    all.chat = win("10%")                                                   -- a relog builds the chat anew, at the other screen's place
    handlers["sysExitEvent"](); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("33%")
    handlers["gmcp.Char.Name"](); run(); expect(all.chat.x).toBe("33%")
    all.chat = win("10%"); timers = {}                                      -- and a reinstall (a click on it before that stores nothing wrong)
    dofile(SCR .. "misc_scripts/058_Window_Layouts.lua"); run(); expect(all.chat.x).toBe("33%")
    all.chat = win("10%"); click("chat")                                    -- a click is no move; nor is a step that our own code made
    handlers["AdjustableContainerReposition"](nil, "chat", 1, 1, 1, 1, false); click("chat")
    expect(disk.sizes["2560x1253"].windows.chat.x).toBe("33%")
    all.map = win("5%"); all.chat.x = "20%"; drag("chat")                   -- dragged before it was laid out: the player's place holds
    expect(all.chat.x).toBe("20%"); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("20%")
    expect(all.map.x).toBe("74%"); expect(disk.sizes["2560x1253"].windows.map.x).toBe("74%") -- and the others go to theirs
  end)
  it("the panel takes the room of the Bash Log that went, in each stored size and on the screen, once (v4.7.830)", function()
    start(); local gone, removed, keepRm = "zgui.bwindow.window", nil, os.remove
    local function sizes() return { ["2560x1253"] = { w = 2560, h = 1253, windows = { [gone] = { x = "0%", y = "0%", width = "12%", height = "12.5%" },
        ["tarc.window"] = { x = "0%", y = "12.7%", width = "11.7%", height = "87.3%" } } },
      ["1500x900"] = { w = 1500, h = 900, windows = { [gone] = { x = "50%", y = "0%", width = "12%", height = "12.5%" },   -- apart: no change
        ["tarc.window"] = { x = "0%", y = "12.7%", width = "11.7%", height = "80%" } } } } end
    disk = { sizes = sizes() }; ataxiaTemp.layouts = nil
    all["tarc.window"] = win("0%"); all["tarc.window"].y, all["tarc.window"].height = "12.7%", "87.3%"
    all[gone] = win("0%"); local hid = false
    zgui = { bwindow = { window = { hide = function() hid = true end } } }
    local place = { { x = "0.00000%", y = "0.00000%", width = "11.8%", height = "12.52194%" }, {} }
    table.load = function(f, t) for k, v in pairs(f:find("bwindow", 1, true) and place or disk) do t[k] = v end end
    os.remove = function(f) removed = f end
    expect(ataxiaLayouts.takeRoom()).toBeTrue()
    os.remove = keepRm
    expect(all["tarc.window"].y).toBe("0.00000%"); expect(all["tarc.window"].height).toBe("100.00000%")
    expect(removed).toBe("/p/AdjustableContainer/zgui.bwindow.window.lua")
    expect(hid).toBeTrue(); expect(zgui.bwindow).toBeNil(); expect(all[gone]).toBeNil()
    local a, b = disk.sizes["2560x1253"].windows, disk.sizes["1500x900"].windows
    expect(a["tarc.window"].y).toBe("0.00000%"); expect(a["tarc.window"].height).toBe("100.00000%"); expect(a[gone]).toBeNil()
    expect(b["tarc.window"].y).toBe("12.7%"); expect(b[gone]).toBeNil()
    io.exists = function() return false end
    expect(ataxiaLayouts.takeRoom()).toBeFalse(); expect(all["tarc.window"].y).toBe("0.00000%")    -- and nothing the second time
  end)
  it("a panel at a negative place takes the room too; a minimised panel keeps its chance", function()
    start(); local gone, removed, keepRm = "zgui.bwindow.window", nil, os.remove
    os.remove = function(f) removed = f end
    disk = { sizes = { ["2560x1253"] = { w = 2560, h = 1253, windows = { [gone] = { x = "0%", y = "0%", width = "12%", height = "12.5%" },
      ["tarc.window"] = { x = "0%", y = "-87.3%", width = "11.7%", height = "87.3%" } } } } }; ataxiaTemp.layouts = nil
    zgui = {}
    table.load = function(f, t) for k, v in pairs(f:find("bwindow", 1, true) and { { x = "0%", y = "0%", width = "11.8%", height = "12.5%" }, {} } or disk) do t[k] = v end end
    -- Minimised: Adjustable.Container.all holds it, the live windows of the layouts do not: the old place's file stays.
    all["tarc.window"] = win("0%"); all["tarc.window"].minimized = true
    ataxiaLayouts.takeRoom()
    expect(removed).toBeNil()
    local h = disk.sizes["2560x1253"].windows["tarc.window"]
    expect(h.y).toBe("0.00000%"); expect(h.height).toBe("100.00000%")
    os.remove = keepRm
  end)
  it("a window that a command puts back to its default loses its stored places", function()
    start(); ataxiaLayouts.command("save")
    expect(ataxiaLayouts.forgetWindow("map")).toBeTrue(); expect(disk.sizes["2560x1253"].windows.map).toBeNil()
    expect(disk.sizes["2560x1253"].windows.chat.x).toBe("71%"); expect(ataxiaLayouts.forgetWindow("map")).toBeFalse()
  end)
  it("a window moved by hand is stored at once, also in the first 30 s", function()
    start(); clock = clock + 2; all.chat.x = "50%"
    handlers["sysExitEvent"](); expect(disk).toBeNil()
    drag("chat"); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("50%")
  end)
  it("the size that we have now stays forgotten at the exit; a damaged file fails nothing", function()
    start(); ataxiaLayouts.command("save"); ataxiaLayouts.command("forget", "2560x1253"); clock = clock + 60
    handlers["sysExitEvent"](); expect(next(disk.sizes)).toBeNil()
    ataxiaLayouts.command("save"); expect(next(disk.sizes) ~= nil).toBeTrue(); all.chat.x = "44%"
    handlers["sysExitEvent"](); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("44%")   -- `save` ends the forgetting
    ataxiaLayouts.command("forget", "2560x1253"); click("chat"); handlers["sysExitEvent"](); expect(next(disk.sizes)).toBeNil()
    drag("chat"); all.chat.x = "45%"
    handlers["sysExitEvent"](); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("45%")   -- and so does a window that is moved
    all.chat = win("12%"); ataxiaLayouts.command("save"); expect(disk.sizes["2560x1253"].windows.chat.x).toBe("12%") -- `save` takes what stands
    disk = { sizes = { a = 5, b = { w = 2560, h = 1253 }, c = { windows = {} }, d = { w = 2560, h = 1253, windows = { chat = 3 } } } }
    ataxiaTemp.layouts = nil; clock = clock + 60
    expect(ataxiaLayouts.match(2560, 1253)).toBe("d"); expect(ataxiaLayouts.apply("d")).toBe(0)
  end)
  it("a minimised or attached window is left alone and keeps its stored place", function()
    start(); ataxiaLayouts.command("save"); all.map.minimized = true; all.map.x = "1%"
    ataxiaLayouts.command("save")
    expect(disk.sizes["2560x1253"].windows.map.x).toBe("74%")
    ataxiaLayouts.apply("2560x1253"); expect(all.map.x).toBe("1%")
  end)
  it("off does nothing, forget drops a size", function()
    start(); ataxiaLayouts.command("save"); ataxiaLayouts.command("forget", "2560x1253"); expect(next(disk.sizes)).toBeNil()
    ataxiaLayouts.command("off"); clock = clock + 60; resize(1920, 1000); expect(next(disk.sizes)).toBeNil()
    ataxiaLayouts.command("on"); ataxiaLayouts.command(); expect(echoes[#echoes]).toContain("stored: ")
  end)
end)
end)

table.save, table.load, io.exists = realSave, realLoad, realExists
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
