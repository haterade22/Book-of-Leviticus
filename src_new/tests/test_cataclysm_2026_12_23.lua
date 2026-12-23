-- test_cataclysm_2026_12_23.lua -- Cataclysm, the boon of a shrine to Artemis: its eruption is marked in the divine pink, with an echo.
-- The maintainer, 2026-12-23: "Highlight pink like the divine ... and echo". REAL trigger 173, mnemosyne/004 and the style module.
local before = {}
for k, v in pairs(_G) do before[k] = v end
local TL = dofile("src_new/tests/trigger_lib.lua")
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/173_Cataclysm_Erupts.lua"
local ROW
for l in io.lines("kb/raw/live/2026-12-23_cataclysm_artemis.txt") do ROW = ROW or l:match("| (Cataclysmic fire erupts.-)%s*$") end

local ok, err = pcall(function()
  ataxia, ataxiaTemp, ataxiaBasher, ataxiagui = { settings = {} }, {}, { inMnemosyne = true }, {}
  gmcp = { Char = { Status = {}, Vitals = {} }, Room = { Info = {} } }
  local said, colour, bold = {}, nil, nil
  cecho = function(t) said[#said + 1] = t end
  fg = function(c) colour = c end
  selectCurrentLine, deselect, resetFormat = function() end, function() end, function() end
  setBold = function(on) bold = on ~= false end
  dofile(SCR .. "misc_scripts/047_Style.lua")
  dofile(SCR .. "mnemosyne/004_Parsers.lua")
  local function erupt(here)
    said, colour, bold, ataxia.denizensHere = {}, nil, nil, here
    line, matches = ROW, { ROW }
    dofile(TRIG)
    return table.concat(said)
  end
  describe("Cataclysm erupts", function()
    it("the real line is matched, a quote of it is not", function()
      expect(TL.anyMatches(TL.patterns(TRIG), ROW)).toBeTrue()
      expect(TL.anyMatches(TL.patterns(TRIG), '(Party): Ann says, "' .. ROW .. '"')).toBeFalse()
    end)
    it("pink and bold, with the time to the next, one echo", function()
      local t = erupt({ [1] = "a robed dwarf" })
      expect(colour).toBe("hot_pink")
      expect(bold).toBeTrue()
      expect(t:find("<hot_pink>CATACLYSM<reset> erupts -- next in 25 s.", 1, true) ~= nil).toBeTrue()
      expect(#said).toBe(1)
    end)
    it("an eruption that slew the last denizen (off the list before the line) is not called empty", function()
      local whole = erupt({ [1] = "a robed dwarf" })
      expect(erupt({})).toBe(whole)
      expect(erupt(nil)).toBe(whole)
    end)
  end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
