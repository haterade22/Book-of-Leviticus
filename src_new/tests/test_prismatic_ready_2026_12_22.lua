-- test_prismatic_ready_2026_12_22.lua -- v4.7.817, the maintainer (2026-12-22): "You may weave another barrier of prismatic light about
-- your person. what is this and highlight and echo please". The real trigger 085 with its real pattern, and the real highlight (047).
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local TL = dofile("src_new/tests/trigger_lib.lua")
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/highlighting/085_Prismatic_Barrier_Ready.lua"
local TEXT = "You may weave another barrier of prismatic light about your person."
local colours, echoes = {}, {}

local ok, err = pcall(function()
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/047_Style.lua")
fg = function(c) colours[#colours + 1] = c end
leviEcho = function(tag, text) echoes[#echoes + 1] = tag .. "|" .. text end
selectCurrentLine, setBold, deselect, resetFormat = function() end, function() end, function() end, function() end

describe("the prismatic barrier is ready again (v4.7.817)", function()
  it("the line is an exact whole line, and no other barrier line matches", function()
    local pats = TL.patterns(TRIG)
    expect(TL.captures(pats, TEXT) ~= nil).toBeTrue()
    expect(TL.captures(pats, "Your prismatic barrier dissolves into nothing.")).toBeNil()
  end)
  it("our own defence's colour, and one echo that says READY", function()
    line = TEXT
    dofile(TRIG)
    expect(#colours).toBe(1); expect(colours[1]).toBe("DodgerBlue")
    expect(#echoes).toBe(1)
    expect(echoes[1]:find("def|", 1, true)).toBe(1)
    expect(echoes[1]:find("prismatic barrier", 1, true) ~= nil and echoes[1]:find("READY", 1, true) ~= nil).toBeTrue()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
