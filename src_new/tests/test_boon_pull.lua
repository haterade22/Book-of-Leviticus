-- test_boon_pull.lua -- the run tracker's shared boon list into our catalogue (GET /boons/export, v4.7.780).
-- REAL code: mnemosyne/001, 002, 003, 004, 007, 028. The rows have the list's own form (read 2026-12-21). Globals put back at the end.
require("mock_mudlet")
local KEYS = { "ataxia", "ataxiaTemp", "ataxiaBasher", "ataxiaWades", "yajl", "postHTTP", "getHTTP", "tempTimer", "killTimer", "cecho",
  "registerAnonymousEventHandler", "killAnonymousEventHandler", "ataxia_saveSettings" }
local saved = {}
for _, k in ipairs(KEYS) do saved[k] = _G[k] end

local gets, handlers, timers, answer, out, echoes = {}, {}, {}, nil, {}, {}
ataxia, ataxiaTemp, ataxiaBasher, ataxiaWades = { settings = {} }, {}, {}, nil
yajl = { to_string = function() return "JSON" end, to_value = function() if answer == "bad" then error("no json") end return answer end }
postHTTP = function() end
getHTTP = function(u) gets[#gets + 1] = u end
tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
killTimer = function() end
cecho = function(m) out[#out + 1] = m end
registerAnonymousEventHandler = function(e, f) handlers[e] = handlers[e] or {}; table.insert(handlers[e], f); return #handlers[e] end
killAnonymousEventHandler = function() end
ataxia_saveSettings = function() end
local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "001_HTTP_Client", "002_Reporter_API", "003_Commands", "004_Parsers", "007_History", "028_Boon_Pull" }) do
  dofile(DIR .. f .. ".lua")
end
local M = ataxia.mnemosyne
M._historySave = function() end
M.echo = function(m) echoes[#echoes + 1] = m end
local START
for _, d in ipairs(M.seasonStarts()) do if d.season == 3 then START = d.at end end
local URL

local ahead = nil
local function reset(enabled)
  ataxia.settings = { reporting = { enabled = enabled, token = "T", url = M.DEFAULT_URL } }
  M.history.boonLibrary, M.history.trackerPullAt, M.history.seasonSet = {}, nil, nil
  M.seasonByDate = function(t) return t and ahead or 3 end -- with a time: the detector, a day ahead
  ataxiaTemp.boonPull.at, ataxiaTemp.boonPull.byHand = nil, nil
  gets, timers, out, echoes, answer = {}, {}, {}, {}, nil
  URL = M._baseUrl() .. "/boons/export"
end
local function fire(event, ...) for _, f in ipairs(handlers[event]) do f(event, ...) end end
local function row(name, t)
  local r = { name = name, description = "New text of " .. name .. ".", quote = "Q.", rarity = "rare", category = "Offence", unlocked_by = "",
    num_echoes_possible = 3, classes_seen = { "bard", "earth_elemental" }, races_seen = { "human" }, min_ripple = 2, max_ripple = 87,
    created_at = "2026-12-20T03:12:43.271438", updated_at = "2026-12-21T15:52:30.471663" }
  for k, v in pairs(t or {}) do r[k] = v end
  return r
end
local lib = function(n) return M.history.boonLibrary[n] end

describe("The tracker's boon list", function()
  it("a boon we do not have: stored whole, and not as seen by us", function()
    reset(true)
    local n = M.pull.apply({ row("Zz Test", { unlocked_by = "Aa One, Bb Two, and Cc Three", conflicts_with = { "Dd Four" } }) })
    local r = lib("Zz Test")
    expect(n.new).toBe(1)
    expect(r.description).toBe("New text of Zz Test."); expect(r.rarity).toBe("rare"); expect(r.category).toBe("Offence")
    expect(r.quote).toBe("Q."); expect(r.maxEchoes).toBe(3); expect(r.conflictsWith[1]).toBe("Dd Four")
    expect(table.concat(r.unlocksFrom, "|")).toBe("Aa One|Bb Two|Cc Three")
    expect(r.trackerMin).toBe(2); expect(r.trackerMax).toBe(87); expect(r.trackerClasses[2]).toBe("earth_elemental")
    expect(r.seenSeason).toBeNil(); expect(r.contemplatedAt).toBeNil(); expect(r.trackerText).toBe(true)
    expect(#echoes).toBe(0)                  -- one summary, not a row for each boon
  end)

  it("our text of the season before is replaced, and marked as changed", function()
    reset(true)
    M.history.boonLibrary["It All Ogre Now"] = { description = "Your critical strikes deal 100% more damage.", rarity = "rare", gameText = true, maxEchoes = 5 }
    local n = M.pull.apply({ row("It All Ogre Now", { description = "Your critical strikes deal 66% more damage." }) })
    local r = lib("It All Ogre Now")
    expect(n.updated).toBe(1); expect(n.new).toBe(0)
    expect(r.description).toBe("Your critical strikes deal 66% more damage."); expect(r.maxEchoes).toBe(3)
    expect(r.baseDescription).toBe("Your critical strikes deal 100% more damage."); expect(r.changedSeason).toBe(3)
  end)

  it("what we saw this season wins; only empty fields are filled", function()
    for _, mark in ipairs({ "seenSeason", "contemplatedAt" }) do
      reset(true)
      M.history.boonLibrary["Legacy"] = { description = "Ours.", rarity = "uncommon", maxEchoes = 1, [mark] = mark == "seenSeason" and 3 or START + 5 }
      local n = M.pull.apply({ row("Legacy") })
      local r = lib("Legacy")
      expect(n.filled).toBe(1); expect(n.updated).toBe(0)
      expect(r.description).toBe("Ours."); expect(r.rarity).toBe("uncommon"); expect(r.maxEchoes).toBe(1)
      expect(r.quote).toBe("Q."); expect(r.category).toBe("Offence"); expect(r.trackerText).toBeNil()
    end
  end)

  it("a conflict and a recipe that our contemplate did not name are not filled in (review)", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { description = "Ours.", contemplatedAt = START + 5 }
    M.history.boonLibrary["Atheist"] = { description = "Ours.", seenSeason = 3 }
    local t = { conflicts_with = { "Dd Four" }, unlocked_by = "Aa One" }
    M.pull.apply({ row("Legacy", t), row("Atheist", t) })
    expect(lib("Legacy").conflictsWith).toBeNil(); expect(lib("Legacy").unlocksFrom).toBeNil(); expect(lib("Legacy").quote).toBe("Q.")
    expect(lib("Atheist").conflictsWith[1]).toBe("Dd Four")   -- only an offer row seen: the list knows more
  end)

  it("a screen line glued to a text is peeled off (the list of 2026-09-18 had ten)", function()
    reset(true)
    M.pull.apply({ row("Zz Test", { description = "Combo Boon?:        Yes Real text." }) })
    expect(lib("Zz Test").description).toBe("Real text.")
  end)

  it("seed only: a wrong text of the list gives no CHANGED mark at our first own offer", function()
    reset(true)
    M.history.boonLibrary["Legacy of the Scrula"] = { description = "Seed.", rarity = "rare" }
    M.boonOfSeason2 = function(n) return n == "Legacy of the Scrula" end
    M.pull.apply({ row("Legacy of the Scrula", { description = "Parrying one." }) })
    expect(lib("Legacy of the Scrula").description).toBe("Parrying one.")
    M._learnBoon("Legacy of the Scrula", "Parrying a limb will now parry all limbs at once.", "rare")
    local r = lib("Legacy of the Scrula")
    expect(r.changedSeason).toBeNil(); expect(r.seenSeason).toBe(3); expect(r.trackerText).toBeNil()
    M.boonOfSeason2 = nil
  end)

  it("a 1 for echoes is a floor and replaces no count", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { description = "New text of Legacy.", rarity = "rare", maxEchoes = 5, gameText = true }
    local n = M.pull.apply({ row("Legacy", { num_echoes_possible = 1 }), row("Zz Test", { num_echoes_possible = 1 }) })
    expect(lib("Legacy").maxEchoes).toBe(5); expect(lib("Legacy").changedSeason).toBeNil(); expect(n.updated).toBe(0)
    expect(lib("Zz Test").echoFloor).toBe(true)
  end)

  it("a 1 that only fills is a floor too; the day before a season only empty fields are filled", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { description = "Ours.", seenSeason = 3 }
    M.history.boonLibrary["Atheist"] = { description = "Ours.", rarity = "rare", seenSeason = 3, maxEchoes = 4 }
    M.pull.apply({ row("Legacy", { num_echoes_possible = 1 }), row("Atheist", { num_echoes_possible = 1 }) })
    expect(lib("Legacy").echoFloor).toBe(true); expect(lib("Atheist").maxEchoes).toBe(4); expect(lib("Atheist").echoFloor).toBeNil()
    ahead = 4
    M.pull.apply({ row("Zz Test") })
    ahead = nil
    expect(lib("Zz Test").description).toBe("New text of Zz Test."); expect(lib("Zz Test").unknownSeason).toBeNil()
  end)

  it("a record of ours with a rarity only: no CHANGED mark without a difference", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { rarity = "common" }
    M.pull.apply({ row("Legacy") })
    expect(lib("Legacy").changedSeason).toBeNil()
  end)

  it("a recipe splits by the names of the whole list", function()
    reset(true)
    M.pull.apply({ row("Aa Reward", { unlocked_by = "Foo and Bar and Baz" }), row("Foo and Bar") })
    expect(table.concat(lib("Aa Reward").unlocksFrom, "|")).toBe("Foo and Bar|Baz")
  end)

  it("a season set by hand takes nothing, and says so", function()
    reset(true); M.history.seasonSet = 2
    M.pull.start(true); answer = { row("Zz Test") }
    fire("sysGetHttpDone", URL, "BODY")
    expect(lib("Zz Test")).toBeNil(); expect(echoes[1]).toContain("set by hand")
  end)

  it("a damaged record is replaced; an error gives our echo back; the combo index is told", function()
    reset(true)
    local gen = M._boonLibGen or 0
    M.history.boonLibrary["Eee"] = "x"
    M.pull.apply({ row("Eee"), row("Zz Test") })
    expect(lib("Eee").quote).toBe("Q."); expect(lib("Zz Test") ~= nil).toBe(true); expect(M._boonLibGen > gen + 2).toBe(true)
    local echo, merge = M.echo, M._boonDbMerge
    M._boonDbMerge = function() error("boom") end
    local _, err = M.pull.apply({ row("Yy") })
    M._boonDbMerge = merge
    expect(tostring(err)).toContain("boom"); expect(M.echo).toBe(echo)
  end)

  it("an answer above 4 MB is refused; the four fields go into the saved catalogue", function()
    reset(true)
    M.pull.start(true); answer = { row("Zz Test") }
    fire("sysGetHttpDone", URL, string.rep("x", 4000001))
    expect(lib("Zz Test")).toBeNil()
    local f = {}
    for _, k in ipairs(M.BOON_DB_FIELDS) do f[k] = true end
    expect(f.trackerClasses and f.trackerMin and f.trackerMax and f.trackerText).toBe(true)
  end)

  it("a row from before the season replaces nothing", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { description = "Ours." }
    M.pull.apply({ row("Legacy", { created_at = "2026-12-10T00:00:00" }) })
    expect(lib("Legacy").description).toBe("Ours."); expect(lib("Legacy").quote).toBe("Q.")
  end)

  it("a boon of ours with every field: only the ripples and classes are new, and it is not counted as filled", function()
    reset(true)
    M.history.boonLibrary["Legacy"] = { description = "Ours.", rarity = "rare", maxEchoes = 1, quote = "O.", category = "Offence", seenSeason = 3 }
    local n = M.pull.apply({ row("Legacy") })
    expect(n.filled).toBe(0); expect(lib("Legacy").trackerMax).toBe(87)
    M.pull.apply({ row("Legacy", { max_ripple = 90 }) })
    expect(lib("Legacy").trackerMax).toBe(90)
  end)

  it("the same list again changes nothing", function()
    reset(true)
    M.pull.apply({ row("Zz Test") })
    local n = M.pull.apply({ row("Zz Test") })
    expect(n.new + n.updated + n.filled).toBe(0); expect(n.total).toBe(1)
  end)

  it("bad values do not get in", function()
    reset(true)
    local n = M.pull.apply({ row("<red>Bad\27[31m Name", { description = "a <blink>b\nc", rarity = "mythic", category = "Unset", num_echoes_possible = 2.5,
        min_ripple = "2", classes_seen = { 5, "bard" }, conflicts_with = "x", quote = { "t" } }),
      "text", { name = 7 }, { name = string.rep("n", 61) }, row("(ECHO) Legacy"), row("Long", { description = string.rep("d", 2001) }) })
    expect(n.total).toBe(2)
    for name, r in pairs(M.history.boonLibrary) do
      expect(name:find("[<>%c]")).toBeNil(); expect((r.description or ""):find("[<>%c]")).toBeNil()
      if name ~= "Long" then
        expect(r.rarity).toBeNil(); expect(r.category).toBeNil(); expect(r.maxEchoes).toBeNil(); expect(r.trackerMin).toBeNil()
        expect(r.quote).toBeNil(); expect(r.conflictsWith).toBeNil(); expect(#r.trackerClasses).toBe(1)
      end
    end
    expect(lib("Long").description).toBeNil()
  end)

  it("at the load with reporting on: one request, and not again for 12 hours", function()
    reset(true)
    fire("sysLoadEvent")
    for _, t in ipairs(timers) do if t.s == 20 then t.f() end end
    expect(#gets).toBe(1); expect(gets[1]).toBe(URL)
    answer = { row("Zz Test") }
    fire("sysGetHttpDone", URL, "BODY")
    expect(lib("Zz Test") ~= nil).toBe(true); expect(#echoes).toBe(1); expect(echoes[1]).toContain("<green>1<reset> new")
    expect(M.pull.auto()).toBe(false); expect(#gets).toBe(1)
    M.history.trackerPullAt = os.time() - 12 * 3600 - 1
    expect(M.pull.auto()).toBe(true)
  end)

  -- A session that stays open for days never loads again: the start of a wade asks too (v4.7.846).
  it("at the start of a wade: one request 2 s later, not again for 12 hours, and none with reporting off", function()
    reset(true)
    fire("mnemosyne entered", "wade started")
    expect(#gets).toBe(0); expect(#timers).toBe(1); expect(timers[1].s).toBe(2)   -- nothing on the line itself
    timers[1].f(); expect(#gets).toBe(1); expect(gets[1]).toBe(URL)
    answer = { row("Zz Test") }; fire("sysGetHttpDone", URL, "BODY")
    expect(lib("Zz Test").description).toBe("New text of Zz Test.")
    fire("mnemosyne entered", "wade status"); timers[#timers].f(); expect(#gets).toBe(1)   -- the last one is fresh
    M.history.trackerPullAt = os.time() - 12 * 3600 - 1
    fire("mnemosyne entered", "wade started"); timers[#timers].f(); expect(#gets).toBe(2)
    reset(false)
    fire("mnemosyne entered", "wade started"); timers[1].f(); expect(#gets).toBe(0)
  end)

  it("each handler's id is kept, so that a second load of the script answers once", function()
    local s, killed = ataxiaTemp.boonPull, {}
    local ids = { s.hDone, s.hErr, s.hLoad, s.hEnter }
    expect(#ids).toBe(4)
    local old = killAnonymousEventHandler
    killAnonymousEventHandler = function(id) killed[#killed + 1] = id end
    local before, pull = {}, M.pull
    for e, l in pairs(handlers) do before[e] = #l end
    dofile(DIR .. "028_Boon_Pull.lua")
    killAnonymousEventHandler = old
    expect(#killed).toBe(4)
    for i, id in ipairs(ids) do expect(killed[i]).toBe(id) end
    for e, l in pairs(handlers) do while #l > before[e] do table.remove(l) end end   -- the mock kills nothing itself
    M.pull = pull
  end)

  -- Two rows of the list of 2026-12-24 are a PROBE of a gear piece (the text shortened here).
  local PROBE = "Cut from the abyssal silk. Status:                  unequipped Slot:                    chest Decay time:              73/73 months Restorations made:       0/3 Transformations made:    0/1 Effects:"
  it("a gear piece in the list is no boon", function()
    reset(true)
    local n = M.pull.apply({ row("A regal robe", { description = PROBE }), row("A keepsake", { description = "Worn. Restorations made:       0/3" }),
      row("Zz Test") })
    expect(n.total).toBe(1); expect(n.new).toBe(1)
    expect(lib("A regal robe")).toBeNil(); expect(lib("A keepsake")).toBeNil(); expect(lib("Zz Test").rarity).toBe("rare")
  end)

  it("a gear piece that is saved as a boon goes at the load, also with reporting off, and at a pull; a boon stays", function()
    for _, how in ipairs({ "load", "pull" }) do
      reset(how == "pull")
      local gen, saves = M._boonLibGen or 0, 0
      local soon = M._historySaveSoon
      M._historySaveSoon = function() saves = saves + 1 end
      M.history.boonLibrary["A regal robe"] = { description = PROBE:gsub("%s+", " "), rarity = "common", newSeason = 3, trackerText = true }
      M.history.boonLibrary["Legacy"] = { description = "Your set bonuses need less time.", seenSeason = 3 }
      M.history.boonLibrary["Broken"] = "no table"
      if how == "load" then
        fire("sysLoadEvent"); for _, t in ipairs(timers) do if t.s == 20 then t.f() end end
      else
        M.pull.apply({ row("Zz Test") })
      end
      expect(lib("A regal robe")).toBeNil(); expect(lib("Legacy").seenSeason).toBe(3)
      expect(M._boonLibGen > gen).toBe(true); expect(saves).toBe(1)
      expect(M.pull.clean()).toBe(0); expect(saves).toBe(1)   -- nothing left: no second save
      M._historySaveSoon = soon
    end
  end)

  it("reporting off: no request of its own, but `mnem boondb pull` asks", function()
    reset(false)
    expect(M.pull.auto()).toBe(false); expect(#gets).toBe(0)
    M.command("boondb pull"); expect(#gets).toBe(1)
    M.command("boondb pull"); expect(#gets).toBe(1)   -- one at a time
  end)

  it("no answer, or a wrong one: said by hand, quiet by itself, and the next one goes", function()
    for _, case in ipairs({ "bad", "error", "empty" }) do
      reset(true)
      M.pull.start(true)
      answer = case == "bad" and "bad" or {}
      if case == "error" then fire("sysGetHttpError", "host down", URL) else fire("sysGetHttpDone", URL, "BODY") end
      expect(#echoes).toBe(1); expect(echoes[1]).toContain("was not read"); expect(M.history.trackerPullAt).toBeNil()
      expect(M.pull.start(false)).toBe(true)
      if case == "error" then fire("sysGetHttpError", "host down", URL) else fire("sysGetHttpDone", URL, "BODY") end
      expect(#echoes).toBe(1)
    end
  end)

  it("an answer to another request is not ours", function()
    reset(true)
    M.pull.start(true); answer = { row("Zz Test") }
    fire("sysGetHttpDone", M._baseUrl() .. "/health", "BODY")
    expect(lib("Zz Test")).toBeNil()
  end)

  it("`mnem boondb` shows where others were offered it", function()
    reset(true)
    M.pull.apply({ row("Zz Test") }); out = {}
    M.command("boondb zz test")
    expect(table.concat(out)).toContain("offered to others at ripple 2 to 87: bard, earth elemental (text from the tracker)")
  end)
end)

for _, k in ipairs(KEYS) do _G[k] = saved[k] end
