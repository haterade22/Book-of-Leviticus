-- test_older_faults_2026_12_21.lua -- faults that earlier reviews saw beside their own subject and left: v4.7.802.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local said, saves, killed, made, timers = {}, 0, {}, 0, {}
ataxiaEcho = function(t) said[#said + 1] = tostring(t) end
send = function() end
killTrigger = function(id) killed[id] = true return true end
tempTrigger = function() made = made + 1; return made end
tempTimer = function(t, fn) timers[#timers + 1] = fn; return #timers end
registerAnonymousEventHandler = function() return 1 end
ataxia_saveSettings = function() saves = saves + 1 end
local realContains = table.contains -- `table` is shared by every test file: put back at the end
table.contains = function(t, v) -- as Mudlet has it: a value or a key, also in a table inside
  for k, x in pairs(t) do
    if x == v or k == v or (type(x) == "table" and table.contains(x, v)) then return true end
  end
  return false
end
color_table = { "red", "blue", red = { 255, 0, 0 }, blue = { 0, 0, 255 } }

local ok, err = pcall(function()
  dofile(SCR .. "ataxia_ndb/004_ataxiaNDB_Highlighting.lua")
  local function fresh()
    said, saves, killed, made, timers = {}, 0, {}, 0, {}
    ataxiaNDB = { highlightNames = true, highlightPriority = "enemies", cityEnemies = { "Bravo" }, special = { Zulu = "gold" },
      highlighting = { Rogues = "a_brown", Hashan = "orange", Enemies = "red" },
      players = { Alpha = { name = "Alpha", city = "Hashan", level = 20 }, Bravo = { name = "Bravo", city = "Hashan", level = 90 } } }
    ataxiaNDB_loadHighlights()
  end

  describe("the name highlights keep what the player chose", function()
    it("`anhl enemies blue` stores the colour and saves it", function()
      fresh()
      matches = { "", "enemies", "blue" }
      dofile(A .. "configs/002_Set_Colours_of_Orgs.lua")
      expect(ataxiaNDB.highlighting.Enemies).toBe("blue")
      expect(saves).toBe(1)
    end)

    it("`anhl rogues blue` colours the names without a city at once", function()
      fresh()
      dofile(SCR .. "ataxia_ndb/003_ataxiaNDB_API.lua")
      ataxiaNDB.players.Alpha.city = "None"
      ataxiaNDB_loadHighlights()
      local was = ataxiaNDB.highlightTriggers.Alpha
      ataxiaNDB_updateHighlights("Rogues", "blue")
      expect(killed[was]).toBeTrue()
      expect(ataxiaNDB.highlightTriggers.Alpha ~= was).toBeTrue()
    end)

    it("`anhl` off keeps the names of `highlight <name> <colour>`, as the next login does", function()
      fresh()
      dofile(A .. "configs/001_Highlight_Toggle.lua")
      expect(ataxiaNDB.highlightTriggers.Zulu ~= nil).toBeTrue()
      expect(ataxiaNDB.highlightTriggers.Alpha).toBeNil()
    end)

    it("`anhl` saves its choice, and the login keeps it", function()
      fresh()
      dofile(A .. "configs/001_Highlight_Toggle.lua")
      expect(ataxiaNDB.highlightNames).toBeFalse()
      expect(saves).toBe(1)
      local f = assert(io.open(SCR .. "login/001_Login_Function.lua", "rb"))
      local text = f:read("*a"):gsub("\r\n", "\n")
      f:close()
      local chunk = text:match("\n(tempTimer%(7, function%(%).-\nend%))")
      expect(chunk ~= nil).toBeTrue()
      for _, was in ipairs({ false, true }) do
        ataxiaNDB.highlightNames, timers = was, {}
        assert(loadstring(chunk))()
        timers[1]()
        expect(ataxiaNDB.highlightNames).toBe(was)
      end
      ataxiaNDB.highlightNames, timers = nil, {}
      assert(loadstring(chunk))()
      timers[1]()
      expect(ataxiaNDB.highlightNames).toBeTrue()
    end)

    it("`an remove level 50` takes the highlight off too and saves; a colour change after it does not stop on that name", function()
      fresh()
      local trig = ataxiaNDB.highlightTriggers.Alpha
      matches = { "", "level", "50" }
      dofile(A .. "184_Remove_Unranked_Retired.lua")
      expect(ataxiaNDB.players.Alpha).toBeNil()
      expect(killed[trig]).toBeTrue()
      expect(ataxiaNDB.highlightTriggers.Alpha).toBeNil()
      expect(saves).toBe(1)
      ataxiaNDB_highlightName("Zulu", "nil") -- a name of `special` that the database does not hold
      ataxiaNDB_updateHighlights("Hashan", "blue")
      expect(ataxiaNDB.highlighting.Hashan).toBe("blue")
    end)
  end)

  describe("a raze of another player says nothing about our target", function()
    -- The fault sat in ten triggers, and the first fix took three: this list is every trigger with a name in its line.
    it("the triggers of one defence clear it for our target only, and 282 calls the party for our target only", function()
      deleteFull = function() end
      cecho = function() end
      gmcp = { Char = { Vitals = { charstats = { "", "", "" } } } }
      ataxiaBasher = nil
      ataxia_partyCallAllowed = function() return true end
      for f, def in pairs({ ["122_NO_SHIELD.lua"] = "shield", ["166_Shield_Down.lua"] = "shield", ["227_Reb_Down.lua"] = "rebounding",
          ["228_Shield_Down_1.lua"] = "shield", ["247_Reb_Down_1.lua"] = "rebounding", ["282_Shield_Down_3.lua"] = "shield",
          ["blade_dance/003_Raze_Two.lua"] = "rebounding" }) do
        for _, who in ipairs({ "Alpha", "Bravo" }) do
          local gone, calls = {}, 0
          erAff = function(a) gone[a] = true end
          isTargeted = function(w) return w == "Alpha" end
          send = function() calls = calls + 1 end
          target, tAffs, targreb, targshield, bardtemposequence = "Alpha", { shield = true, rebounding = true }, true, true, 0
          matches = { "", who }
          dofile(T .. f)
          expect(gone[def] == true).toBe(who == "Alpha")
          expect(calls).toBe((f:find("^282") and who == "Alpha") and 1 or 0)
          if f:find("^blade") then expect(bardtemposequence).toBe(1) end
        end
      end
    end)

    it("the patterns of 282 and blade_dance/003 name the victim", function()
      for f, text in pairs({ ["282_Shield_Down_3.lua"] = { "down upon (\\w+).$", "in front of (\\w+), missing" }, ["blade_dance/003_Raze_Two.lua"] = { "aimed at (\\w+).$" } }) do
        local h = assert(io.open(T .. f, "rb"))
        local s = h:read("*a")
        h:close()
        for _, t in ipairs(text) do expect(s:find(t, 1, true) ~= nil).toBeTrue() end
      end
    end)

    it("223, 224 and 234 clear both defences for our target only", function()
      for _, f in ipairs({ "223_Strip_Shield_Reb.lua", "224_Hammer_raze.lua", "234_No_Shield_or_REB.lua" }) do
        local gone
        erAff = function(a) gone[a] = true end
        isTargeted = function(w) return w == "Alpha" end
        for _, who in ipairs({ "Alpha", "Bravo" }) do
          gone, tAffs, targreb, targshield = {}, { shield = true, rebounding = true }, true, true
          matches = { "", who }
          dofile(T .. f)
          local ours = who == "Alpha"
          expect(gone.shield == true).toBe(ours)
          expect(gone.rebounding == true).toBe(ours)
          expect(targreb).toBe(not ours)
        end
      end
    end)
  end)
end)

table.contains = realContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
