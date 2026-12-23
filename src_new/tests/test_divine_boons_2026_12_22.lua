-- The BOONS list after a restart in the middle of a wade (the maintainer, 2026-12-22: "why we not using lupus attacks?"):
-- the "divine" rows were not read, and nobody asked for the second page.
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/"
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local function putBack() -- every global, as the next test file needs it
  for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
  for k, v in pairs(before) do _G[k] = v end
end
ataxia, ataxiaTemp, ataxiaBasher, ataxiaWades = { settings = {}, mnemosyne = {} }, {}, { inMnemosyne = true }, nil
for _, f in ipairs({ "010_Boon_Seed", "004_Parsers", "007_History", "008_Explorer" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M, OURS = ataxia.mnemosyne, { ataxia = ataxia, ataxiaBasher = ataxiaBasher }
putBack()
local FLAGS = { ["Claws of Lycanthropy"] = "mnemLycClaws", ["Fury of Lycanthropy"] = "mnemLycFury", ["Fangs of Lycanthropy"] = "mnemLycFangs" }

local real = {}
local MF = { "_learnBoon", "onOwnedRow", "_historySaveSoon", "echo", "_quiet" }
local sent, timers, clock, badges, learned, said

local function setup()
  before = {}
  for k, v in pairs(_G) do before[k] = v end
  ataxia, ataxiaBasher = OURS.ataxia, OURS.ataxiaBasher
  for _, k in ipairs(MF) do real["M." .. k] = M[k] end
  sent, timers, clock, badges, learned, said = {}, {}, 1000, {}, {}, {}
  ataxiaTemp, ataxiaWades = {}, nil
  send = function(c) sent[#sent + 1] = c end
  tempTimer = function(s, f) timers[#timers + 1] = { at = clock + s, f = f }; return #timers end
  getEpoch = function() return clock end
  cecho, selectString, fg, resetFormat, moveCursor, moveCursorEnd = function() end, function() end, function() end, function() end, function() end, function() end
  getLineNumber = function() return 1 end
  cinsertText = function(t) badges[#badges + 1] = t end
  M._learnBoon = function(n, _, r) learned[n] = r or "none"; return {} end
  M.onOwnedRow, M._historySaveSoon, M._quiet = function() end, function() end, function() return true end
  M.echo = function(t) said[#said + 1] = t end
  ataxiaBasher.inMnemosyne = true
  mnemLycClaws, mnemLycFury, mnemLycFangs, mnemSplendour = false, false, false, false
end
local function restore()
  for _, k in ipairs(MF) do M[k] = real["M." .. k] end
  putBack()
end
local function case(name, fn)
  it(name, function()
    setup()
    local ok, err = pcall(fn)
    restore()
    if not ok then error(err, 0) end
  end)
end
local function pass(seconds)
  clock = clock + seconds
  local due = timers
  timers = {}
  for _, t in ipairs(due) do if t.at <= clock then t.f() else timers[#timers + 1] = t end end
end

-- The real pattern of the row trigger, on a row as the game sends it.
local PATTERN
do
  local h = assert(io.open(TRIG .. "013_Boons_List_Row.lua")); local s = h:read("*a"); h:close()
  PATTERN = s:match("%- pattern: ([^\r\n]+)")
end
local function row(text)
  local name, n, rarity = text:match("^(%S.-)%s%s+(%d+)%s%s+(%l+)%s*$") -- the same pattern as a Lua one
  if not name then return false end
  matches, line = { text, name, n, rarity }, text
  dofile(TRIG .. "013_Boons_List_Row.lua")
  return true
end
local function more() dofile(TRIG .. "161_Boons_List_More.lua") end

describe("the BOONS list: a shrine's boon reads divine", function()
  case("the pattern takes each rarity word of the game", function()
    expect(PATTERN).toBe("^(\\S.*?)\\s\\s+(\\d+)\\s\\s+([a-z]+)\\s*$")
  end)
  case("the three Lycanthropy rows switch CLAW, FRENZY and DEVOUR on, with a pink badge", function()
    for name, flag in pairs(FLAGS) do
      row(name .. string.rep(" ", 11) .. "1          divine")
      expect(_G[flag]).toBe(true)
      expect(learned[name]).toBe("none") -- the library keeps the "legendary" of the shrine's preview
    end
    expect(badges[1]).toBe("<b><black:hot_pink> DIVINE </b><reset>    ")
  end)
  case("a rarity word that is new to us still arms a boon that we know, and no other text counts", function()
    row("Splendour                      1          celestial")
    expect(mnemSplendour).toBe(true)
    row("Rope of the Nobody             1          celestial")
    expect(learned["Rope of the Nobody"]).toBeNil()
    mnemSplendour, ataxiaBasher.inMnemosyne = false, false
    row("Splendour                      1          celestial")
    expect(mnemSplendour).toBe(false)
  end)
  case("the seed says what each one does", function()
    for name in pairs(FLAGS) do expect(#(M.BOON_SEED[name].description) > 40).toBe(true) end
  end)
end)

describe("the BOONS list: the second page", function()
  local ROW = "Lucid Mind                     1          rare"
  case("after a restart MORE is asked for, and the last boons are armed", function()
    M._relatchBoons()
    row(ROW); more()
    expect(table.concat(sent, "|")).toBe("boon claimed|more")
    clock = clock + 0.1
    row("Splendour                      1          rare")
    expect(mnemSplendour).toBe(true)
    pass(3)
    expect(#sent).toBe(2)
  end)
  case("our MORE turned another text's page: the list is asked again, once, and then it says how many it read", function()
    M._relatchBoons()
    for _ = 1, 5 do row(ROW); more(); pass(2.5) end
    expect(table.concat(sent, "|")).toBe("boon claimed|more|boon claimed|more")
    expect(#said).toBe(1)
    expect(said[1]:find("1 read", 1, true) ~= nil).toBe(true)
    expect(ataxiaTemp.mnemBoonsAsk).toBeNil()
  end)
  case("a list of three pages: MORE twice, and nothing after", function()
    M._relatchBoons()
    row(ROW); more(); clock = clock + 0.1; row(ROW); more(); clock = clock + 0.1; row(ROW)
    pass(3)
    expect(table.concat(sent, "|")).toBe("boon claimed|more|more")
    expect(ataxiaTemp.mnemBoonsAsk).toBeNil()
  end)
  case("after a good read, or 15 s after the ask, a list of the player's gets no MORE", function()
    M._relatchBoons()
    row(ROW); more(); clock = clock + 0.1; row(ROW); pass(3)
    row(ROW); more()
    expect(table.concat(sent, "|")).toBe("boon claimed|more")
    ataxiaTemp = {}; sent = {}
    M._relatchBoons(); row(ROW); clock = clock + 16
    row(ROW); more()
    expect(table.concat(sent, "|")).toBe("boon claimed")
  end)
  case("a page of another text, or of a list that the player asked for, gets no MORE", function()
    row(ROW); more()
    expect(#sent).toBe(0)
    M._relatchBoons()
    row(ROW); clock = clock + 1; more()
    expect(table.concat(sent, "|")).toBe("boon claimed")
  end)
end)
