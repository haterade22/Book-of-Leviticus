-- test_box_echo.lua -- the alarm box (misc_scripts/003) and the two boxes of a target's departure.
--
-- The box printed its message twice on one row, so a long LEAVE alarm broke over two rows at a window of 120 columns
-- (the Proficy duel of 2026-12-18: 147 and 155 columns). 637 printed the "HAS LEFT" box twice.
-- Real files: 003_Box_Echo and trigger 637. Every global is restored at the end.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedSplit = string.split

local ok, err = pcall(function()

dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/003_Box_Echo.lua")
local boxEcho = ataxia_boxEcho

local out = {}
local function reset()
  out = {}
  echo = function(s) out[#out + 1] = s end
  fg, bg, resetFormat, deselect = function() end, function() end, function() end, function() end
  string.split = string.split or function(s, sep)
    local t = {}
    for piece in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = piece end
    return t
  end
end

local function rows()
  local r = {}
  for row in (table.concat(out) .. "\n"):gmatch("(.-)\n") do r[#r + 1] = row end
  return r
end
local function widest()
  local w = 0
  for _, r in ipairs(rows()) do w = math.max(w, #r) end
  return w
end
local function count(needle)
  local n, at = 0, 1
  local text = table.concat(out)
  while true do
    local i, j = text:find(needle, at, true)
    if not i then return n end
    n, at = n + 1, j + 1
  end
end

describe("ataxia_boxEcho: a long message is printed once", function()
  it("71 characters: no row over 110 columns, and the whole text is there", function()
    reset()
    local msg = "LEAVE: EVADE SOUTH - HIS PRISMATIC BUTCHERY IS READY (A FREE STRIKE IF)"
    msg = msg:sub(1, 71)
    boxEcho(msg, "white:red")
    expect(widest() <= 110).toBeTrue()
    expect(count(msg)).toBe(1)
  end)

  it("a short message is unchanged: twice on one row", function()
    reset()
    boxEcho("target is prone", "red")
    expect(table.concat(out)).toBe("\n " .. string.rep("-", 43) .. " \n|     TARGET IS PRONE | TARGET IS PRONE     |\n "
      .. string.rep("-", 43) .. " \n")
  end)
end)

describe("637: a departed target gets one box", function()
  it("the real trigger calls the box once", function()
    reset()
    local PATH = "src_new/triggers/levi_ataxia/for_levi/leviticus/637_Target_Left.lua"
    local text = "Agathon leaves to the north."
    expect(TL.anyMatches(TL.patterns(PATH), text)).toBeTrue()
    local fh = assert(io.open(PATH, "r"))
    local src = fh:read("*a"); fh:close()
    local run = assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
    local boxes = {}
    ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
    target, ataxiaTemp, chasing_Targets, ataxia_leaving = "Agathon", {}, false, nil
    isTargeted = function(n) return n == target end
    selectString, erAff, send, cecho = function() end, function() end, function() end, function() end
    enableTimer, killTimer = function() return true end, function() end
    line, matches = text, { text, "Agathon", "north" }
    run()
    expect(#boxes).toBe(1)
    expect(boxes[1]).toBe("Agathon HAS LEFT TO THE north")
  end)
end)

end)

string.split = savedSplit
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
