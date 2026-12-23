--- test_arena_challenger.lua -- the Oniar Estate gong: ALERT highlight and one [arena] echo, once per 10 s
--- (misc_alerts/012_Arena_Challenger.lua). The maintainer, 2026-12-17. The line is captured:
--- kb/raw/logs/2026-12-17_miz_runewarden-vs-apostate_win_zG-BBsqE.txt:11-12 (wrapped after "a new "). trigger_lib runs the real pattern.

local L = dofile("src_new/tests/trigger_lib.lua")
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/misc_alerts/012_Arena_Challenger.lua"
local GONG = "The tolling of an enormous gong from within the Oniar Estate resounds as the solemn herald of a new challenger!"
local ROW1 = "The tolling of an enormous gong from within the Oniar Estate resounds as the solemn herald of a new "
local ECHO = "[arena] A new challenger is in the combat queue (Oniar Estate)."

local SAVED = {}
for _, f in ipairs({ "leviHighlight", "leviEcho", "getEpoch", "send", "ataxiaTemp", "line" }) do SAVED[f] = { v = _G[f] } end
local calls, clock
leviHighlight = function(family) calls[#calls + 1] = "highlight " .. family return true end
leviEcho = function(tag, text) calls[#calls + 1] = "[" .. tag .. "] " .. text end
getEpoch = function() return clock end
send = function(c) calls[#calls + 1] = "SEND " .. c end

local function hits(row)
  for _, p in ipairs(L.patterns(TRIG)) do
    if L.matches(p.pat, p.type, row) then return true end
  end
  return false
end
local function run(text)
  calls = {}
  line = text
  dofile(TRIG)
  line = nil
  return table.concat(calls, " | ")
end

describe("the arena gong", function()
  it("matches the whole line and the wrapped first row, and not a resonant gong", function()
    expect(hits(GONG)).toBeTrue()
    expect(hits(ROW1)).toBeTrue()
    expect(hits("A resonant gong sounds as a verdant blade of sharpened jade blazes bright")).toBeFalse()
  end)

  it("highlights and echoes once, then nothing within 10 s, then again", function()
    ataxiaTemp = {}
    clock = 1000
    expect(run(GONG)).toBe("highlight alert | " .. ECHO)
    clock = 1009
    expect(run(GONG)).toBe("highlight alert")
    clock = 1010
    expect(run(GONG)).toBe("highlight alert | " .. ECHO)
  end)
end)

for f, s in pairs(SAVED) do _G[f] = s.v end
