-- LDECK LIST sync (PM task 2026-12-07, found by the card census of achaea-37).
--
-- The game's header row ends with 8 spaces. Trigger 003 was type 3 (the exact whole line) without them,
-- so ldm.deckStart() never ran, the row and stop triggers (004/005, off by default) were never enabled,
-- and ldm.deck kept old charge counts (Covenant, Maran, Matic, Morimbuul, Seasone and Xylthus at 0 while
-- the game showed them full). These rows are copied verbatim from the census
-- kb/raw/legenddeck/2026-12-07_ldeck_list.txt (lines 4, 5, 19, 37, 38, 40, 48, 60, 61 of commit b76b8d96,
-- branch card-database), trailing spaces included.

local TL = dofile("src_new/tests/trigger_lib.lua")
require("mock_mudlet")

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/legenddeck_cards/"
local T_START = TRIG .. "003_LDeck_List_Start.lua"
local T_LINE = TRIG .. "004_LDeck_List_Line.lua"
local T_STOP = TRIG .. "005_LDeck_List_Stop.lua"
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/legend_deck/"

local HEADER = "Name                 Charges    Max Charges     Charge Timer        "
local DASHES = "-------------------------------------------------------------------------------"
local ROWS = {
  "Covenant             3          3               0",
  "Maran                2          2               0",
  "Matic                3          3               0",
  "Morimbuul            3          3               0",
  "Seasone              3          3               0",
  "Ugrach               0          0               0",
  "Xylthus              3          3               0",
  "Zh'risia             3          3               0",
}

local realLdm, realLine, realMatches = ldm, line, matches
local realEnable, realDisable, realDelete = enableTrigger, disableTrigger, deleteLine
local enabled = {}

local ok, err = pcall(function()
  ldm = nil
  dofile(SCR .. "001_Legend_Deck_Init.lua")
  dofile(SCR .. "002_Legend_Deck_DB.lua")
  dofile(SCR .. "003_Legend_Deck_Functions.lua")

  local START_PATS, LINE_PATS = TL.patterns(T_START), TL.patterns(T_LINE)

  local function fire(path, text, m)
    line, matches = text, m or { text }
    dofile(path)
  end

  local function fresh()
    enabled = {}
    enableTrigger = function(name) enabled[name] = true; return true end
    disableTrigger = function(name) enabled[name] = false; return true end
    deleteLine = function() end
    ldm.save = function() end
    ldm.enabled = false
    ldm.state = { parsing = false, parsedCards = {} }
    ldm.deck = {
      Covenant = { charges = 0, max_charges = 3, charge_timer = 0 },
      Maran = { charges = 0, max_charges = 2, charge_timer = 0 },
      Seasone = { charges = 0, max_charges = 3, charge_timer = 0 },
    }
  end

  -- One LDECK LIST as the game sends it: the header, the dashes, the rows, the dashes, then the prompt.
  local function list(rows)
    if TL.anyMatches(START_PATS, HEADER) then fire(T_START, HEADER) end
    for _, row in ipairs(rows) do
      if enabled["LDM List Line"] then
        local m = TL.captures(LINE_PATS, row)
        if m then fire(T_LINE, row, m) end
      end
    end
    if enabled["LDM List Stop"] then fire(T_STOP, "") end
  end

  describe("LDECK LIST: the header row as the game sends it starts the sync", function()
    it("the header with its 8 trailing spaces matches trigger 003", function()
      expect(TL.anyMatches(START_PATS, HEADER)).toBe(true)
    end)
    it("the header without the trailing spaces still matches", function()
      expect(TL.anyMatches(START_PATS, "Name                 Charges    Max Charges     Charge Timer")).toBe(true)
    end)
    it("a card row and the dashes do not match the header trigger", function()
      expect(TL.anyMatches(START_PATS, ROWS[1])).toBe(false)
      expect(TL.anyMatches(START_PATS, DASHES)).toBe(false)
    end)
    it("the header enables the row and stop triggers", function()
      fresh()
      fire(T_START, HEADER)
      expect(enabled["LDM List Line"]).toBe(true)
      expect(enabled["LDM List Stop"]).toBe(true)
      expect(ldm.state.parsing).toBe(true)
    end)
  end)

  describe("LDECK LIST: the rows update ldm.deck", function()
    it("the six Mnemosyne cards read their charges from the game", function()
      fresh()
      list(ROWS)
      expect(ldm.state.parsing).toBe(false)
      expect(ldm.deck.Covenant.charges).toBe(3)
      expect(ldm.deck.Maran.charges).toBe(2)
      expect(ldm.deck.Matic.charges).toBe(3)
      expect(ldm.deck.Morimbuul.charges).toBe(3)
      expect(ldm.deck.Seasone.charges).toBe(3)
      expect(ldm.deck.Xylthus.charges).toBe(3)
      expect(ldm.deck.Maran.max_charges).toBe(2)
      expect(enabled["LDM List Line"]).toBe(false)
      expect(enabled["LDM List Stop"]).toBe(false)
    end)
    it("a name with an apostrophe is read", function()
      fresh()
      list(ROWS)
      expect(ldm.deck["Zh'risia"].charges).toBe(3)
    end)
    -- The game prints Ugrach as 0 / 0 / 0 (census line 57); the card has no charge limit (ldm.db max 99).
    it("Ugrach, printed with 0 charges, still has charges", function()
      fresh()
      list(ROWS)
      expect(ldm.hasCharges("Ugrach")).toBe(true)
      expect(ldm.deck.Ugrach.max_charges).toBe(99)
    end)
    it("the dashes row is not a card", function()
      expect(TL.captures(LINE_PATS, DASHES)).toBe(nil)
    end)
    -- No capture shows a running charge timer (every row of the census reads 0). A spent card is the
    -- row that has one, so the row must not depend on the timer being a bare number.
    it("a row whose timer is not a bare number still reads its charges (modelled on the census row of Maran)", function()
      fresh()
      list({ "Maran                1          2               1h 20m" })
      expect(ldm.deck.Maran.charges).toBe(1)
      expect(ldm.deck.Maran.max_charges).toBe(2)
    end)
  end)

  -- OUR OWN ASK (v4.7.789). The rows from kb/raw/live/2026-12-21_splendour-cards-mantle.txt, 11:53:20: the list is paged.
  describe("LDECK LIST: the pager, and our own hidden ask", function()
    local T_PAGE, T_DASH = TRIG .. "010_LDeck_List_Pager.lua", TRIG .. "007_LDeck_Gag_Dashes.lua"
    local PAGER, MORE = "[Type MORE if you wish to continue reading. (94% shown)]", "[File continued via MORE]"
    local realEpoch, realSend, realHandlerReg, realListed = getEpoch, send, registerAnonymousEventHandler, ataxiaBasher_ldeckListed
    local clock, sent, deleted, hook, listed, tables = 5000, {}, 0, nil, {}, 0

    -- The game's rows through the real triggers; a prompt after each page.
    local function feed(text)
      local t
      if TL.anyMatches(START_PATS, text) then t = T_START
      elseif TL.anyMatches(TL.patterns(T_PAGE), text) then t = T_PAGE
      elseif text == DASHES and enabled["LDM Gag Dashes"] then t = T_DASH
      elseif enabled["LDM List Line"] and TL.captures(LINE_PATS, text) then t = T_LINE end
      if t then fire(t, text, t == T_LINE and TL.captures(LINE_PATS, text) or nil) end
    end
    local function prompt() if enabled["LDM List Stop"] then fire(T_STOP, "") end end
    local function page1()
      for _, r in ipairs({ HEADER, DASHES, "Matic                1          3               1", "Xylthus              0          3               1", PAGER }) do feed(r) end
      prompt()
    end
    local function page2()
      for _, r in ipairs({ MORE, "Yuthka               4          4               0", "Zh'risia             3          3               0", DASHES }) do feed(r) end
      prompt()
    end
    local function setup()
      registerAnonymousEventHandler = function(_, fn) hook = fn; return 1 end
      dofile(SCR .. "003_Legend_Deck_Functions.lua")
      fresh()
      ldm.enabled = true
      ldm.displayDeck = function() tables = tables + 1 end
      sent, deleted, listed, tables = {}, 0, {}, 0
      deleteLine = function() deleted = deleted + 1 end
      getEpoch = function() return clock end
      send = function(c) sent[#sent + 1] = c; hook("sysDataSendRequest", c) end
      ataxiaBasher_ldeckListed = function(q) listed[#listed + 1] = q end
    end
    local function ownAsk() ldm.state.quietAt, ldm.state.asking = clock, true; send("ldeck list"); ldm.state.asking = nil end

    it("the pager asks for MORE once, and the prompt behind it does not end the list", function()
      setup()
      send("ldeck list"); page1()
      expect(table.concat(sent, "|")).toBe("ldeck list|more")
      expect(ldm.state.parsing).toBe(true)
      page2()
      expect(ldm.state.parsing).toBe(false)
      expect(ldm.deck.Matic.charges).toBe(1)
      expect(ldm.deck["Zh'risia"].charges).toBe(3)
    end)
    it("the player's own list: the table is drawn", function()
      setup()
      send("ldeck list"); page1(); page2()
      expect(listed[1]).toBe(false)
      expect(tables).toBe(1)
    end)
    it("our own ask: every row hidden, no table", function()
      setup()
      ldm.enabled = false
      ownAsk(); page1(); page2()
      -- the header, two lines of dashes, four cards, the pager's row and the head of page 2
      expect(deleted).toBe(9)
      expect(listed[1]).toBe(true)
      setup(); ownAsk(); page1(); page2()
      expect(tables).toBe(0)
    end)
    it("the player's own list keeps its pager row on the screen", function()
      setup()
      ldm.enabled = false -- then only the header and the dashes are hidden, as before
      send("ldeck list"); page1(); page2()
      expect(deleted).toBe(3)
    end)
    it("a second pager while the next page is awaited (another text's) sends no second MORE", function()
      setup()
      send("ldeck list"); page1()
      feed(PAGER)
      expect(table.concat(sent, "|")).toBe("ldeck list|more")
      page2()
      expect(ldm.deck["Zh'risia"].charges).toBe(3)
    end)
    it("a row that is no card is not counted, stays on the screen, and does not end the wait for the page", function()
      setup()
      ownAsk(); page1()
      local n = deleted
      feed("Goblins              4          4               0")
      expect(deleted).toBe(n)
      prompt()
      expect(ldm.state.parsing).toBe(true)
      page2()
      expect(ldm.deck.Goblins).toBe(nil)
      expect((ataxiaTemp.ldeckListed or {}).Goblins).toBe(nil)
    end)
    it("every card of the game's own list is in our table", function()
      local n = 0
      for l in io.lines("kb/raw/legenddeck/2026-12-07_ldeck_list.txt") do
        local m = TL.captures(LINE_PATS, l)
        if m then n = n + 1; expect(ldm.db[m[2]] ~= nil).toBe(true) end
      end
      expect(n).toBe(60)
    end)
    it("the player types LDECK LIST while ours is on its way: it is shown", function()
      setup()
      ownAsk(); send("LDECK LIST"); page1(); page2()
      expect(tables).toBe(1)
      expect(listed[1]).toBe(false)
    end)
    it("an ask with no answer hides nothing 10 s later", function()
      setup()
      ownAsk(); clock = clock + 11
      page1(); page2()
      expect(tables).toBe(1)
    end)
    it("a next page that never comes: the list ends at a prompt 3 s later, with what it has", function()
      setup()
      send("ldeck list"); page1()
      clock = clock + 2; prompt()
      expect(ldm.state.parsing).toBe(true)
      clock = clock + 1.1; prompt()
      expect(ldm.state.parsing).toBe(false)
      expect(ldm.deck.Xylthus.charges).toBe(0)
    end)
    it("a pager row of another text sends nothing", function()
      setup()
      feed(PAGER)
      expect(#sent).toBe(0)
    end)
    getEpoch, send, registerAnonymousEventHandler, ataxiaBasher_ldeckListed = realEpoch, realSend, realHandlerReg, realListed
  end)
end)

ldm, line, matches = realLdm, realLine, realMatches
enableTrigger, disableTrigger, deleteLine = realEnable, realDisable, realDelete
if not ok then error(err, 0) end
