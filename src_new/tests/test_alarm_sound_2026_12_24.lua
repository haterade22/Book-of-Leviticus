-- test_alarm_sound_2026_12_24.lua -- T124: an alarm without its sound file. LEVI ships no .mp3, so until v4.7.856 none of the alarms could be heard, and nothing said so.
-- REAL code: misc_scripts/010 (ataxia_alarmSound) and the text of ataxiaBasher_alert out of scripts/_groups.yaml.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
local played, marked, home = {}, {}, (os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"):gsub("\\", "/")
ataxiaTemp = {}
dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/010_Uncategorised_Functions.lua")
getMudletHomeDir = function() return home end
playSoundFile = function(path) played[#played + 1] = path end
alert = function(...) marked[#marked + 1] = select("#", ...) end -- how many arguments: with a number the mark goes away by itself

describe("the sound of an alarm", function()
  it("no file: Mudlet marks the window, and no sound that is not there is asked for", function()
    expect(ataxia_alarmSound("No such alarm")).toBe("window")
    expect(#marked).toBe(1); expect(#played).toBe(0)
    expect(marked[1]).toBe(0)                                        -- no number: it stays until the player looks
    expect(ataxia_alarmFile("No such alarm")).toBeNil()
  end)

  it("the player's own file plays, and the window is left alone", function()
    local open = io.open
    marked = {}
    io.open = function(path, mode)
      if path == home .. "/Alerts/Normal.mp3" then return { close = function() end } end
      return open(path, mode)
    end
    local fine, did = pcall(ataxia_alarmSound, "Normal")
    io.open = open
    expect(fine).toBe(true); expect(did).toBe("sound"); expect(played[1]).toBe(home .. "/Alerts/Normal.mp3"); expect(#marked).toBe(0)
  end)

  it("a client without alert(): no error", function()
    local was = alert
    alert = nil
    local did = ataxia_alarmSound("No such alarm")
    alert = was
    expect(did).toBeNil()
  end)

  it("ataxiaBasher_alert goes through it: only without focus, and once in 3 seconds", function()
    local f = assert(io.open("src_new/scripts/_groups.yaml", "rb"))
    local text = f:read("*a"):gsub("\r", ""); f:close()
    -- The script is one quoted YAML line: a backslash at the end of a row joins it to the next one.
    local body = assert(text:match("function ataxiaBasher_alert.-\\nend"), "ataxiaBasher_alert is not in _groups.yaml")
    body = body:gsub("\\\n%s*", ""):gsub("\\ ", " "):gsub("\\n", "\n"):gsub("\\t", "\t"):gsub('\\"', '"')
    assert(loadstring(body))()
    local focus, asked = true, {}
    hasFocus = function() return focus end
    tempTimer = function() return 7 end
    local was = ataxia_alarmSound
    ataxia_alarmSound = function(name) asked[#asked + 1] = name end
    string.title = string.title or function(s) return (s:gsub("^%l", string.upper)) end
    ataxiaTemp.playedAlarm = nil
    ataxiaBasher_alert("normal"); expect(#asked).toBe(0)             -- we look at the window
    focus, ataxiaTemp.playedAlarm = false, nil
    ataxiaBasher_alert("normal"); ataxiaBasher_alert("normal")
    expect(#asked).toBe(1); expect(asked[1]).toBe("Normal")
    ataxia_alarmSound = was
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
