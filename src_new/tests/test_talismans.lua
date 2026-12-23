--- test_talismans.lua -- `levi talismans`: what is missing to complete each talisman (2026-12-14)
--
-- The maintainer: "tells me what talisman pieces I am missing from completing the whole talisman", and "capture and
-- record what talisman I want to complete". The game text is verbatim from kb/raw/live/talisman_help_pieces_2026-12-14.txt
-- (HELP and TALISMAN PIECES) and kb/raw/live/talisman_list_info_2026-12-14.txt (TALISMAN LIST, INFO blackdragon, INFO
-- khalas, the invalid set line). The INFO of the four incomplete talismans of that list was NOT captured: those answers
-- below are SYNTHETIC, in the shape of the captured khalas answer, and so are their rows of PIECES.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/049_Talismans.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/206_Talismans.lua"
local TRIG807 = "src_new/triggers/levi_ataxia/for_levi/leviticus/807_Stocking_Talisman_Award.lua"

local ok, err = pcall(function()

-- The evidence files, without the log's own time stamps ("10:55:39:292 [8457] [99] ||[]").
local function readFile(path)
  local t = {}
  for l in io.lines(path) do
    l = l:gsub("\r$", "")
    if not l:find("^%d%d:%d%d:%d%d:%d%d%d ") then t[#t + 1] = l end
  end
  return t
end
local PIECES_RAW = readFile("kb/raw/live/talisman_help_pieces_2026-12-14.txt")
local LIST_RAW = readFile("kb/raw/live/talisman_list_info_2026-12-14.txt")

local PIECES, LIST, INFO_BD, INFO_KH, INVALID = {}, {}, {}, {}, nil
do
  local from
  for i, l in ipairs(PIECES_RAW) do if l:find("^Num%s+Name%s+Level") then from = i end end
  for i = from, #PIECES_RAW do PIECES[#PIECES + 1] = PIECES_RAW[i] end
  local mode = "list"
  for _, l in ipairs(LIST_RAW) do
    if l:find("^Name: a Black Dragon Talisman") then mode = "bd"
    elseif l:find("^Name: a crumpled map") then mode = "kh"
    elseif l == "That is not a valid set." then INVALID = l; mode = "none" end
    if mode == "list" then LIST[#LIST + 1] = l
    elseif mode == "bd" then INFO_BD[#INFO_BD + 1] = l
    elseif mode == "kh" then INFO_KH[#INFO_KH + 1] = l end
  end
end

-- ---------------------------------------------------------------------------------------------
-- The world
-- ---------------------------------------------------------------------------------------------

local sent, out, timers, triggers, ids, game

local function world()
  mock.reset()
  sent, out, timers, triggers, ids = {}, {}, {}, {}, 0
  game = { list = LIST, pieces = PIECES, info = {}, ended = false }
  ataxia = { vitals = { hpp = 100 }, denizensHere = {}, mnemosyne = { explore = { on = false } } }
  ataxiaBasher = { enabled = false }
  ataxiaTemp, ataxiaTalis, ataxia_saveSettings = {}, nil, nil
  leviEcho = function(tag, s) out[#out + 1] = "[" .. tag .. "] " .. s end
  cecho = function(s) out[#out + 1] = s end
  send = function(s) sent[#sent + 1] = s end
  tempTimer = function(t, f) timers[#timers + 1] = { t = t, f = f } return #timers end
  killTimer = function(id) if timers[id] then timers[id].dead = true end end
  tempRegexTrigger = function(_, f) ids = ids + 1; triggers[ids] = f return ids end
  killTrigger = function(id) triggers[id] = nil end
  dofile(SCRIPT)
end

local function liveTimers()
  local n = 0
  for _, x in ipairs(timers) do if not x.dead then n = n + 1 end end
  return n
end
local function liveTriggers()
  local n = 0
  for _ in pairs(triggers) do n = n + 1 end
  return n
end

-- One game line through the live temp trigger, as Mudlet does it.
local function gameLine(l)
  local fs = {}
  for _, f in pairs(triggers) do fs[#fs + 1] = f end
  for _, f in ipairs(fs) do line = l; f() end
end

-- Fire the timers that wait for the end of an answer.
local function idleOut()
  for _, x in ipairs(timers) do
    if not x.dead and x.t ~= 40 then x.dead = true; x.f() end
  end
end

-- INFO text in the shape of the captured khalas answer (SYNTHETIC for the talismans that were not captured).
local function info(name, kw, set, pieces)
  local t = { "Name: " .. name, "Keyword: " .. kw, "Brief: x", "Pieces:" }
  for _, p in ipairs(pieces) do t[#t + 1] = string.format("(%d) %s (%s), level %d", p[3] or 1, p[1], p[1], p[2]) end
  t[#t + 1] = "Set: " .. set
  t[#t + 1] = "Description: x"
  return t
end

-- The game: answers each command that was sent, until nothing new comes. A line with no end is `nil` in game.<cmd>.
local function play()
  local i = 0
  while i < #sent do
    i = i + 1
    local c = sent[i]
    local lines
    if c == "talisman list" then lines = game.list
    elseif c == "talisman pieces" then lines = game.pieces
    elseif c:find("^talisman info ") then lines = game.info[c:match("^talisman info (.+)$")]
    end
    for _, l in ipairs(lines or {}) do gameLine(l) end
  end
end

local function screen() return table.concat(out, "\n") end
local function said(s) return screen():find(s, 1, true) ~= nil end
local function at(s) return (screen():find(s, 1, true)) end
local function count(part)
  local n = 0
  for _, s in ipairs(sent) do if s == part or s:find(part, 1, true) == 1 then n = n + 1 end end
  return n
end
local function alias(arg) matches = { "", arg }; dofile(ALIAS) end

-- Four incomplete talismans of the captured LIST, with synthetic requirements and pieces.
local function four()
  game.info.brainjar = info("a jar of withered brains", "brainjar", "planes",
    { { "jarA", 1 }, { "jarB", 1 }, { "jarC", 1 }, { "jarD", 1 } })
  game.info.golemgateway = info("an iron gateway", "golemgateway", "planes", { { "gateA", 2 }, { "gateB", 2 } })
  game.info.aeyr = info("a spool of living mana", "aeyr", "fallenelders", { { "essence", 1 }, { "winding", 1 } })
  game.info.thoth = info("a desiccated willow branch", "thoth", "fallenelders",
    { { "bark", 1 }, { "silence", 1 }, { "wood", 1 } })
  local p = {}
  for _, l in ipairs(PIECES) do p[#p + 1] = l end
  local function row(n, name, lv, kw) p[#p + 1] = string.format("B %-3d %-33s %-5d %-10s %s", n, name, lv, "Planes", kw) end
  row(1, "a jar piece", 1, "jarA"); row(1, "a jar piece", 1, "jarB"); row(1, "a jar piece", 1, "jarC")
  row(2, "a gate piece", 1, "gateA"); row(1, "a gate piece", 2, "gateB")
  row(1, "a bark", 1, "bark"); row(1, "a silence", 1, "silence")
  p[#p + 1] = 'An unseen presence whispers in your ear, "There is no more, friend."'
  game.pieces = p
end

-- ---------------------------------------------------------------------------------------------
-- The parsers
-- ---------------------------------------------------------------------------------------------

describe("talismans: the evidence", function()
  it("has the PIECES table, the LIST tables and both INFO answers", function()
    world()
    expect(#PIECES > 60).toBeTrue()
    expect(INFO_BD[1]).toBe("Name: a Black Dragon Talisman")
    expect(#INFO_KH > 5).toBeTrue()
    expect(INVALID).toBe("That is not a valid set.")
  end)
end)

describe("talismans: TALISMAN PIECES rows", function()
  it("reads a row of the game, and nothing of the headings", function()
    world()
    local r = ataxiaTalis.pieceRow("B 3   a Black Dragon's claw             1     Dragon     blackdragonclaw")
    expect(r.key).toBe("blackdragonclaw")
    expect(r.level).toBe(1)
    expect(r.count).toBe(3)
    expect(r.name).toBe("a Black Dragon's claw")
    r = ataxiaTalis.pieceRow("B 30  Black Dragon leather              1     Dragon     blackdragonleather")
    expect(r.count).toBe(30)
    expect(ataxiaTalis.pieceRow("      blackdragonpieces")).toBeNil()
    expect(ataxiaTalis.pieceRow("Num   Name                              Level Set        Keyword")).toBeNil()
    expect(ataxiaTalis.pieceRow("[Type MORE if you wish to continue reading. (36% shown)]")).toBeNil()
    expect(ataxiaTalis.pieceRow("----------------------------------------------------------------------------------")).toBeNil()
  end)

  it("a whole answer: pieces of one keyword at two levels, and a MORE that is answered", function()
    world()
    alias("")
    play()
    -- The answer of the file stops at 36%: the capture is cut, so no end line comes. The idle timer ends it.
    idleOut()
    expect(count("MORE")).toBe(3)  -- two prompts of LIST, one of PIECES
  end)
end)

describe("talismans: parse of the whole PIECES capture", function()
  it("sums the rows by keyword and level", function()
    world()
    local q = { kind = "pieces", held = {}, rows = 0 }
    for _, l in ipairs(PIECES) do ataxiaTalis.parse(q, l) end
    expect(q.held.blackdragonclaw[1]).toBe(3)
    expect(q.held.blackdragonclaw[4]).toBe(1)
    expect(q.held.blackdragontooth[1]).toBe(48)
    expect(q.held.blackdragontooth[2]).toBe(10)
    expect(q.held.silverdragonbone[1]).toBe(52)
    expect(q.held.golddragonstem[1]).toBe(3)
    expect(q.rows > 50).toBeTrue()
  end)
end)

describe("talismans: TALISMAN LIST", function()
  local function parsed()
    local q = { kind = "list", complete = {}, incomplete = {}, sets = {} }
    for _, l in ipairs(LIST) do ataxiaTalis.parse(q, l) end
    return q
  end

  it("reads the completed talismans of both tables", function()
    world()
    local q = parsed()
    expect(q.complete.khalas).toBe("a crumpled map")
    expect(q.complete.blackdragon).toBe("a Black Dragon Talisman")
    expect(q.complete["suremekh'neina"]).toBe("suremekh'neina")
    expect(q.complete.deathcape).toBe("a sycophantic shoulder cape")
    expect(q.complete.elderdragon).toBe("an Elder Dragon Talisman")
  end)

  it("reads the sets, with the heads as the page gives them", function()
    world()
    local q = parsed()
    expect(#q.sets).toBe(30)
    expect(q.sets[1].name).toBe("Dragon")
    expect(q.sets[1].have).toBe(6)
    expect(q.sets[1].total).toBe(6)
    expect(q.sets[1].key).toBe("dragon")
    expect(q.sets[30].name).toBe("fallenelders")
    expect(q.sets[30].have).toBe(5)
    expect(q.sets[30].total).toBe(11)
  end)

  it("reads the four incomplete talismans, and the end line is not a row", function()
    world()
    local q = parsed()
    expect(q.incomplete.brainjar.have).toBe(1)
    expect(q.incomplete.brainjar.total).toBe(4)
    expect(q.incomplete.brainjar.name).toBe("a jar of withered brains")
    expect(q.incomplete.golemgateway.name).toBe("an iron gateway")
    expect(q.incomplete.aeyr.name).toBe("a spool of living mana")
    expect(q.incomplete.thoth.name).toBe("a desiccated willow branch")
    local n = 0
    for _ in pairs(q.incomplete) do n = n + 1 end
    expect(n).toBe(4)
    expect(q.sawIncomplete).toBeTrue()
  end)
end)

describe("talismans: TALISMAN INFO", function()
  local function parsed(lines)
    local q = { kind = "info", pieces = {} }
    for _, l in ipairs(lines) do ataxiaTalis.parse(q, l) end
    return q
  end

  it("the Black Dragon talisman: eight pieces, the sac at level 3, and where it is completed", function()
    world()
    local q = parsed(INFO_BD)
    expect(q.name).toBe("a Black Dragon Talisman")
    expect(q.keyword).toBe("blackdragon")
    expect(#q.pieces).toBe(8)
    expect(q.pieces[1].key).toBe("blackdragonclaw")
    expect(q.pieces[1].level).toBe(7)
    expect(q.pieces[1].count).toBe(1)
    expect(q.pieces[1].name).toBe("a Black Dragon's claw")
    expect(q.pieces[8].key).toBe("blackdragonsac")
    expect(q.pieces[8].level).toBe(3)
    expect(q.set).toBe("Dragon")
    expect(q.at).toBe("Within Ashaxei's Mirror")
    expect(q.done).toBeTrue()
  end)

  it("khalas: four pieces at level 1, and a Brief that wraps does not matter", function()
    world()
    local q = parsed(INFO_KH)
    expect(#q.pieces).toBe(4)
    expect(q.pieces[1].key).toBe("crumpledmapparchment")
    expect(q.pieces[4].key).toBe("crumpledmaproutes")
    expect(q.pieces[4].level).toBe(1)
    expect(q.set).toBe("fallenelders")
    expect(q.at).toBeNil()
    expect(q.done).toBeTrue()
  end)

  it("the invalid set line says nothing", function()
    world()
    local q = parsed({ INVALID })
    expect(q.done).toBeNil()
    expect(#q.pieces).toBe(0)
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- The maths
-- ---------------------------------------------------------------------------------------------

describe("talismans: combining", function()
  it("one level-7 piece from 64 level-1 pieces: 32, 16, 8, 4, 2, 1 combines, lowest level first", function()
    world()
    local p = ataxiaTalis.plan({ [1] = 64 }, 7, 1)
    expect(p.status).toBe("combine")
    local want = { 32, 16, 8, 4, 2, 1 }
    expect(#p.steps).toBe(6)
    for i, t in ipairs(want) do
      expect(p.steps[i].level).toBe(i)
      expect(p.steps[i].times).toBe(t)
    end
  end)

  it("one level-7 piece from 2 level-6 pieces: one combine at level 6", function()
    world()
    local p = ataxiaTalis.plan({ [6] = 2 }, 7, 1)
    expect(p.status).toBe("combine")
    expect(#p.steps).toBe(1)
    expect(p.steps[1].level).toBe(6)
    expect(p.steps[1].times).toBe(1)
  end)

  it("uses the pieces of the highest levels first: 1 of level 2 and 2 of level 1 make level 3", function()
    world()
    local p = ataxiaTalis.plan({ [1] = 2, [2] = 1 }, 3, 1)
    expect(p.status).toBe("combine")
    expect(#p.steps).toBe(2)
    expect(p.steps[1].level).toBe(1)
    expect(p.steps[1].times).toBe(1)
    expect(p.steps[2].level).toBe(2)
    expect(p.steps[2].times).toBe(1)
  end)

  it("a piece of the level is HAVE; none to spare means a count that is short", function()
    world()
    expect(ataxiaTalis.plan({ [1] = 3, [4] = 1 }, 4, 1).status).toBe("have")
    expect(ataxiaTalis.plan({ [4] = 1 }, 4, 2).status).toBe("missing")
    expect(ataxiaTalis.plan({ [4] = 1 }, 4, 2).short1).toBe(8)
  end)

  it("level 5 from 3 level-1 pieces and a level 4: five level-1 pieces short", function()
    world()
    local p = ataxiaTalis.plan({ [1] = 3 }, 5, 1)
    expect(p.status).toBe("missing")
    expect(p.short1).toBe(13)
    p = ataxiaTalis.plan({ [1] = 3, [4] = 1 }, 5, 1)
    expect(p.status).toBe("missing")
    expect(p.short1).toBe(5)
  end)

  it("a higher piece can be split down: SPLIT from the level it is, one step at a time", function()
    world()
    local p = ataxiaTalis.plan({ [8] = 1 }, 5, 1)
    expect(p.status).toBe("split")
    expect(p.from).toBe(8)
    expect(#p.steps).toBe(3)
    expect(p.steps[1].level).toBe(8)
    expect(p.steps[3].level).toBe(6)
    -- Two pieces from one level 8: three splits (8, 7, 6), whatever the count.
    p = ataxiaTalis.plan({ [8] = 1 }, 5, 2)
    expect(p.status).toBe("split")
    expect(#p.steps).toBe(3)
    expect(p.steps[1].level).toBe(8)
    expect(p.steps[1].times).toBe(1)
    expect(p.steps[3].level).toBe(6)
    expect(p.steps[3].times).toBe(1)
    -- One level 6 gives two level 5 with one split.
    p = ataxiaTalis.plan({ [6] = 1 }, 5, 2)
    expect(p.status).toBe("split")
    expect(#p.steps).toBe(1)
    expect(p.steps[1].level).toBe(6)
    expect(p.steps[1].verb).toBe("SPLIT")
    -- All eight level 5 pieces of a level 8: 1 + 2 + 4 splits.
    p = ataxiaTalis.plan({ [8] = 1 }, 5, 8)
    expect(p.steps[1].times).toBe(1)
    expect(p.steps[2].times).toBe(2)
    expect(p.steps[3].times).toBe(4)
    -- Nine are too many for it: sixteen level-1 pieces would be needed for the ninth.
    p = ataxiaTalis.plan({ [8] = 1 }, 5, 9)
    expect(p.status).toBe("missing")
    expect(p.short1).toBe(16)
    expect(p.higher).toBe(8)
  end)

  it("a split and a combine in one plan: the split first", function()
    world()
    local p = ataxiaTalis.plan({ [6] = 1, [4] = 2 }, 5, 3)
    expect(p.status).toBe("split")
    expect(p.steps[1].verb).toBe("SPLIT")
    expect(p.steps[1].level).toBe(6)
    expect(p.steps[2].verb).toBe("COMBINE")
    expect(p.steps[2].level).toBe(4)
    expect(p.steps[2].times).toBe(1)
  end)

  it("a talisman that needs only splits is SPLIT, never COMBINE", function()
    world()
    local a = ataxiaTalis.analyse({ pieces = { { key = "k", level = 2, count = 1 } } }, { k = { [3] = 1 } })
    expect(a.state).toBe("split")
    expect(a.combine).toBe(0)
    local rows = ataxiaTalis.rowLines(a.rows[1])
    expect(rows[1]:find("SPLIT", 1, true) ~= nil).toBeTrue()
    expect(rows[1]:find("COMBINE", 1, true)).toBeNil()
    expect(rows[2]:find("TALISMAN SPLIT k 3", 1, true) ~= nil).toBeTrue()
  end)
end)

-- ---------------------------------------------------------------------------------------------
-- The command
-- ---------------------------------------------------------------------------------------------

describe("levi talismans: the report", function()
  it("asks LIST, PIECES and each missing INFO, and sends nothing else", function()
    world(); four()
    alias("")
    play()
    expect(sent[1]).toBe("talisman list")
    expect(count("MORE")).toBe(3) -- the three prompts of the LIST capture
    local infos = {}
    for _, s in ipairs(sent) do local k = s:match("^talisman info (.+)$"); if k then infos[#infos + 1] = k end end
    table.sort(infos)
    expect(table.concat(infos, ",")).toBe("aeyr,brainjar,golemgateway,thoth")
    for _, s in ipairs(sent) do
      expect(s == "MORE" or s:find("^talisman list") ~= nil or s:find("^talisman pieces") ~= nil
        or s:find("^talisman info ") ~= nil).toBeTrue()
    end
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("summary, then the sets, the fewest missing pieces first", function()
    world(); four()
    alias("")
    play()
    expect(said("4 incomplete: 0 ready, 1 by combining, 2 one piece away")).toBeTrue()
    -- Sets by name; in a set, the talismans with the fewest missing first (the gateway is made by combining).
    expect(at("SET fallenelders 5/11") < at("SET planes 7/10")).toBeTrue()
    expect(at("an iron gateway") < at("a jar of withered brains")).toBeTrue()
    expect(said("COMBINE")).toBeTrue()
    expect(said("TALISMAN COMBINE gateA 1")).toBeTrue()
    expect(said("MISSING<reset> jarD L1: <white>1 level-1 piece<reset> more")).toBeTrue()
    expect(said("MISSING<reset> essence L1")).toBeTrue()
    expect(said("never combines, splits, trades or completes")).toBeTrue()
  end)

  it("the second run takes INFO from the saved cache", function()
    world(); four()
    alias("")
    play()
    local n = #sent
    alias("")
    play()
    local more = 0
    for i = n + 1, #sent do if sent[i]:find("^talisman info") then more = more + 1 end end
    expect(more).toBe(0)
    expect(ataxia.talismans.info.thoth.pieces[1].key).toBe("bark")
    -- `refresh` forgets it and asks again.
    n = #sent
    alias("refresh")
    play()
    more = 0
    for i = n + 1, #sent do if sent[i]:find("^talisman info") then more = more + 1 end end
    expect(more).toBe(4)
  end)

  it("a talisman or a set as the argument shows only that, in full", function()
    world(); four()
    alias("thoth")
    play()
    expect(said("a desiccated willow branch")).toBeTrue()
    expect(said("HAVE<reset>    bark L1")).toBeTrue()
    expect(said("an iron gateway")).toBeFalse()
    world(); four()
    alias("planes")
    play()
    expect(said("an iron gateway")).toBeTrue()
    expect(said("a spool of living mana")).toBeFalse()
    world(); four()
    alias("nonsense")
    play()
    expect(said("No talisman or set called `nonsense`")).toBeTrue()
    expect(said("an iron gateway")).toBeFalse()
  end)
end)

describe("levi talismans: the engine", function()
  it("a PIECES answer that stops at a MORE prompt ends by silence and says the list may be short", function()
    world(); four()
    game.pieces = PIECES  -- the capture ends at "[Type MORE ... (36% shown)]"
    alias("")
    play()
    idleOut()
    play()
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(said("TALISMAN PIECES ended without its last line")).toBeTrue()
    expect(said("TALISMANS --")).toBeTrue()
  end)

  it("a PIECES answer that ends with its table needs no end line and gives no warning", function()
    world(); four()
    local p = {}
    for i = 1, #PIECES - 1 do p[i] = PIECES[i] end  -- without the MORE prompt
    game.pieces = p
    alias("")
    play()
    idleOut()
    play()
    expect(said("TALISMANS --")).toBeTrue()
    expect(said("ended without its last line")).toBeFalse()
    expect(liveTriggers()).toBe(0)
  end)

  it("LIST ends at its last table: PIECES is asked at once, with no silence to wait for", function()
    world()
    alias("")
    local l2 = {}
    for _, l in ipairs(LIST) do if not l:find("There is no more", 1, true) then l2[#l2 + 1] = l end end
    for _, l in ipairs(l2) do gameLine(l) end
    expect(count("talisman pieces")).toBe(1)
  end)

  it("a LIST with no incomplete talisman ends after its sets table", function()
    world()
    local l2 = {}
    for _, l in ipairs(LIST) do
      if l:find("^Name%s+Pieces%s+Keyword") then break end
      l2[#l2 + 1] = l
    end
    game.list = l2
    alias("")
    play()
    idleOut()
    expect(said("did not end")).toBeFalse()
    expect(count("talisman pieces")).toBe(1)
  end)

  it("lines that are not part of the answer change nothing: no row, no end, no timer", function()
    world()
    alias("")
    local j = ataxiaTemp.talisJob
    for i = 1, 4 do gameLine(LIST[i]) end  -- the head, the rule, two rows of the first table
    local n = #timers
    gameLine("You see a goblin here")
    gameLine(string.rep("w", 50) .. " there")  -- two words at the end, but not in the columns of a row
    gameLine('Penwize says, "There is no more, friend."')
    gameLine("An unseen presence whispers in your ear, something else.")
    expect(#timers).toBe(n)
    expect(j.cur.complete.here).toBeNil()
    expect(j.cur.complete.there).toBeNil()
    expect(ataxiaTemp.talisJob).toBe(j)
    expect(count("talisman pieces")).toBe(0)
  end)

  it("an error in the reader ends the job and takes the trigger and the timers", function()
    world()
    alias("")
    ataxiaTalis.parse = function() error("boom") end
    gameLine("x")
    expect(said("broke the reader")).toBeTrue()
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("a fight that starts in the middle stops the next send, MORE included", function()
    world()
    alias("")
    ataxiaBasher.enabled = true
    ataxia.denizensHere = { [1] = "a goblin" }
    for _, l in ipairs(LIST) do gameLine(l) end
    expect(count("MORE")).toBe(0)
    expect(count("talisman pieces")).toBe(0)
    expect(said("Stopped before MORE, because the basher is on and a denizen is here")).toBeTrue()
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("a recording fight log is a fight: PIECES is not asked", function()
    world()
    alias("")
    ataxiaTemp.fightlog = { name = "x" }
    local l2 = {}
    for _, l in ipairs(LIST) do if not l:find("^%[Type MORE") then l2[#l2 + 1] = l end end
    for _, l in ipairs(l2) do gameLine(l) end
    expect(count("talisman pieces")).toBe(0)
    expect(said("fightlog")).toBeTrue()
    world()
    ataxiaTemp.fightlog = { name = "x" }
    alias("")
    expect(#sent).toBe(0)
  end)

  it("danger() does not crash when `ataxia` is missing", function()
    world()
    ataxia = nil
    ataxiaBasher.enabled = true
    local ok2 = pcall(alias, "")
    expect(ok2).toBeTrue()
    expect(sent[1]).toBe("talisman list")
  end)

  it("no answer at all: FAILED, the trigger and the timers are gone, nothing is changed", function()
    world()
    alias("")
    expect(sent[1]).toBe("talisman list")
    expect(liveTriggers()).toBe(1)
    idleOut()
    expect(said("FAILED")).toBeTrue()
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("a LIST that ends in the middle is no list", function()
    world()
    game.list = {}
    for i = 1, 20 do game.list[i] = LIST[i] end
    alias("")
    play()
    idleOut()
    expect(said("TALISMAN LIST did not end")).toBeTrue()
    expect(count("talisman pieces")).toBe(0)
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("the hard limit stops a query that never stops talking", function()
    world()
    alias("")
    gameLine("Name  Set  Keyword")
    local hard
    for _, x in ipairs(timers) do if not x.dead and x.t == 40 then hard = x end end
    expect(hard ~= nil).toBeTrue()
    hard.dead = true; hard.f()
    expect(said("took more than 40 seconds")).toBeTrue()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("sends nothing in a fight: the basher on with a denizen here, the explorer on, low health", function()
    world()
    ataxiaBasher.enabled = true
    ataxia.denizensHere = { [1] = "a goblin" }
    alias("")
    expect(#sent).toBe(0)
    expect(said("Not now, because the basher is on and a denizen is here")).toBeTrue()
    expect(ataxiaTemp.talisJob).toBeNil()
    expect(liveTriggers()).toBe(0)
    world()
    ataxia.mnemosyne.explore.on = true
    alias("")
    expect(#sent).toBe(0)
    expect(said("the explorer is on")).toBeTrue()
    world()
    ataxia.vitals.hpp = 40
    alias("want khalas")
    alias("")
    expect(#sent).toBe(0)
    expect(said("your health is below 90%")).toBeTrue()
  end)

  it("one query at a time: a second command waits", function()
    world()
    alias("")
    alias("")
    expect(count("talisman list")).toBe(1)
    expect(said("I wait for the game's answer")).toBeTrue()
  end)
end)

describe("levi talismans: the wanted list", function()
  it("adds a talisman that the last report knew, and removes it", function()
    world(); four()
    alias(""); play()
    alias("want brainjar")
    expect(ataxia.talismans.wanted.brainjar.name).toBe("a jar of withered brains")
    expect(said("wanted: a jar of withered brains (brainjar)")).toBeTrue()
    alias("want brainjar")
    expect(said("on your list already")).toBeTrue()
    alias("unwant brainjar")
    expect(ataxia.talismans.wanted.brainjar).toBeNil()
    expect(said("is off your wanted list")).toBeTrue()
    alias("unwant brainjar")
    expect(said("is not on your wanted list")).toBeTrue()
  end)

  it("refuses a talisman that is complete, and a word that is not a talisman", function()
    world(); four()
    alias(""); play()
    alias("want khalas")
    expect(ataxia.talismans.wanted.khalas).toBeNil()
    expect(said("a crumpled map is complete already")).toBeTrue()
    -- Not in LIST and not cached: the game is asked. The invalid text says nothing; the timer ends it.
    local n = #sent
    alias("want zzzz")
    expect(sent[n + 1]).toBe("talisman info zzzz")
    gameLine(INVALID)
    idleOut()
    expect(said("`zzzz` is not a talisman")).toBeTrue()
    expect(ataxia.talismans.wanted.zzzz).toBeNil()
    expect(liveTriggers()).toBe(0)
    expect(liveTimers()).toBe(0)
  end)

  it("accepts a talisman we hold no piece of, when the game knows it", function()
    world(); four()
    alias(""); play()
    local n = #sent
    alias("want fakeone")
    expect(sent[n + 1]).toBe("talisman info fakeone")
    for _, l in ipairs(info("a fake one", "fakeone", "planes", { { "fakeA", 1 } })) do gameLine(l) end
    expect(ataxia.talismans.wanted.fakeone.name).toBe("a fake one")
    expect(ataxia.talismans.info.fakeone ~= nil).toBeTrue()
    expect(liveTriggers()).toBe(0)
  end)

  it("the report puts the wanted talismans first, in full, and the rest by set", function()
    world(); four()
    alias(""); play()
    alias("want aeyr")
    alias("want thoth")
    out = {}
    alias(""); play()
    local w, a, t, plan = at("WANTED"), at("a spool of living mana"), at("a desiccated willow branch"), at("SET ")
    expect(w ~= nil and a ~= nil and t ~= nil and plan ~= nil).toBeTrue()
    expect(w < t and w < a).toBeTrue()
    -- Wanted first (thoth has one piece missing, aeyr two: thoth first), then the sets.
    expect(t < a).toBeTrue()
    expect(a < plan).toBeTrue()
    -- Full detail: the HAVE rows of the wanted talisman are there.
    expect(said("HAVE<reset>    bark L1")).toBeTrue()
    -- The wanted ones are not repeated under their set.
    local _, n = screen():gsub("a spool of living mana", "")
    expect(n).toBe(1)
  end)

  it("`wanted` shows only the wanted block", function()
    world(); four()
    alias(""); play()
    alias("want aeyr")
    out = {}
    alias("wanted"); play()
    expect(said("a spool of living mana")).toBeTrue()
    expect(said("an iron gateway")).toBeFalse()
  end)

  it("says once that a wanted talisman can be made by combining", function()
    world(); four()
    alias(""); play()
    alias("want golemgateway")
    out = {}
    alias(""); play()
    expect(said("wanted: an iron gateway can be made by combining now")).toBeTrue()
    expect(ataxia.talismans.wanted.golemgateway ~= nil).toBeTrue()  -- also in the completed table, still wanted
    expect(said("(owned: pieces for another)")).toBeTrue()
    out = {}
    alias(""); play()
    expect(said("can be made by combining now")).toBeFalse()
  end)

  it("a wanted talisman that is complete in TALISMAN LIST leaves the list with one echo", function()
    world(); four()
    alias(""); play()
    alias("want thoth")
    expect(ataxia.talismans.wanted.thoth ~= nil).toBeTrue()
    -- The next LIST has it in the completed table and not in the incomplete one.
    local l2 = {}
    for _, l in ipairs(LIST) do
      if not l:find("a desiccated willow branch", 1, true) then l2[#l2 + 1] = l end
      if l:find("a black diamond", 1, true) then l2[#l2 + 1] = string.format("%-46s%-10s%s", "a desiccated willow branch", "falleneld", "thoth") end
    end
    game.list = l2
    out = {}
    alias(""); play()
    expect(said("wanted: a desiccated willow branch is complete. It is off your list.")).toBeTrue()
    expect(ataxia.talismans.wanted.thoth).toBeNil()
    expect(ataxia.talismans.done.thoth ~= nil).toBeTrue()
    out = {}
    alias(""); play()
    expect(said("is complete. It is off your list")).toBeFalse()
  end)

  it("a stocking award line of a wanted talisman gives one short echo", function()
    world(); four()
    ataxia.talismans = { info = {}, seen = {}, wanted = { aeyr = { name = "a spool of living mana", added = 1 } } }
    dofile(SCRIPT)
    out = {}
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local pats = TL.patterns(TRIG807)
    ataxiaStockings_talisman = function() end
    local m = TL.captures(pats, "You have been awarded with the winding for a spool of living mana talisman piece!")
    expect(m ~= nil).toBeTrue()
    matches = m
    dofile(TRIG807)
    expect(said("wanted: a spool of living mana -- got winding")).toBeTrue()
    out = {}
    m = TL.captures(pats, "You have been awarded with the core for a black diamond talisman piece!")
    matches = m
    dofile(TRIG807)
    expect(#out).toBe(0)
  end)
end)

describe("levi talismans: the review of 00ae36fa", function()
  it("`want` refuses a keyword with anything but letters and digits: no command is injected", function()
    world(); four()
    alias(""); play()
    local n = #sent
    alias("want foo;talisman combine blackdragonclaw 1")
    expect(#sent).toBe(n)
    expect(said("REFUSED")).toBeTrue()
    expect(next(ataxia.talismans.wanted)).toBeNil()
    alias("want foo bar")
    expect(#sent).toBe(n)
  end)

  it("`refresh` that is refused keeps the saved INFO", function()
    world(); four()
    alias(""); play()
    expect(ataxia.talismans.info.thoth ~= nil).toBeTrue()
    ataxiaBasher.enabled = true
    ataxia.denizensHere = { [1] = "a goblin" }
    alias("refresh")
    expect(ataxia.talismans.info.thoth ~= nil).toBeTrue()
    expect(said("Not now")).toBeTrue()
  end)

  it("a set filter shows that set only, with its wanted talismans and every row", function()
    world(); four()
    alias(""); play()
    alias("want thoth")
    alias("want aeyr")
    out = {}
    alias("planes"); play()
    expect(said("an iron gateway")).toBeTrue()
    expect(said("HAVE<reset>    gateB L2")).toBeTrue()
    expect(said("a desiccated willow branch")).toBeFalse()
    expect(said("WANTED")).toBeFalse()
    out = {}
    alias("fallenelders"); play()
    expect(said("a desiccated willow branch")).toBeTrue()
    expect(said("HAVE<reset>    bark L1")).toBeTrue()
    expect(said("an iron gateway")).toBeFalse()
  end)

  it("one save for a whole report, and the last LIST is not saved", function()
    world(); four()
    local saves = 0
    ataxia_saveSettings = function() saves = saves + 1 end
    alias(""); play()
    expect(saves).toBe(1)
    expect(ataxia.talismans.seen).toBeNil()
    expect(ataxiaTemp.talisSeen.khalas.complete).toBeTrue()
  end)

  it("the report works without leviEcho (the style module not loaded)", function()
    world(); four()
    leviEcho = nil
    ataxiaEcho = function(s) out[#out + 1] = s end
    alias(""); play()
    expect(said("[talis] ")).toBeTrue()
  end)
end)

end)

mock.reset()
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
