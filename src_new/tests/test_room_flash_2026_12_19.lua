-- test_room_flash_2026_12_19.lua -- a FARSEE answer blinks its room on the mapper (misc_scripts/056, trigger 826).
-- The maintainer, 2026-12-19: "Would be cool to add" (a room flash on farsee). REAL code: the 056 script, the 826
-- pattern and body, run on a FARSEE line. Every global this file sets is put back at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/826_Farsee_Flash.lua"
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

local lit, dark, debugs
local rooms = {}
local function setup()
  lit, dark, debugs = {}, {}, {}
  for k in pairs(mock.active_timers) do mock.active_timers[k] = nil end
  ataxiaTemp = {}
  highlightRoom = function(id, r, g, b) lit[#lit + 1] = {id = id, r = r, g = g, b = b} end
  unHighlightRoom = function(id) dark[#dark + 1] = id end
  leviDebug = function(tag, text) debugs[#debugs + 1] = tag .. ": " .. text end
  mmp = {searchRoomExact = function(name) return rooms[name] or {} end}
  leviFlashRoom, leviFlashRooms, leviFlashRoomName = nil, nil, nil
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/056_Room_Flash.lua")
end
local function fire(text)
  local m = TL.captures(TL.patterns(TRIG), text)
  assert(m, "826 does not take: " .. text)
  line, matches = text, m
  body(TRIG)()
end
local function runTimers()
  local ts = {}
  for id, t in pairs(mock.active_timers) do ts[#ts + 1] = {id = id, t = t} end
  table.sort(ts, function(a, b) return a.t.delay < b.t.delay end)
  for _, e in ipairs(ts) do
    if mock.active_timers[e.id] then mock.active_timers[e.id] = nil; e.t.callback() end
  end
end

describe("the room flash on a FARSEE answer", function()
  it("the trigger is live and blinks the one room of that name in the LOCATED colour", function()
    expect((TL.isLive(TRIG))).toBe(true)
    setup()
    rooms["The Crossroads"] = {[1234] = "The Crossroads"}
    fire("You see that Bob is located at The Crossroads.")
    expect(#lit).toBe(1)
    expect(lit[1].id).toBe(1234)
    expect(lit[1].r).toBe(255); expect(lit[1].g).toBe(64); expect(lit[1].b).toBe(255)
    runTimers()
    expect(#lit).toBe(5)   -- lit at 0, 1, 2, 3, 4 s (OURS: the code's half-second rhythm over 5 s)
    expect(dark[#dark]).toBe(1234) -- it ends dark
    expect(ataxiaTemp.roomFlash).toBeNil()
  end)

  it("a new flash ends the one before", function()
    setup()
    rooms["A"] = {[1] = "A"}; rooms["B"] = {[2] = "B"}
    leviFlashRoomName("A")
    leviFlashRoomName("B")
    expect(dark[1]).toBe(1)
    expect(ataxiaTemp.roomFlash.rooms[1]).toBe(2)
  end)

  it("gives a reason, never silence, when the room is not mapped or the name is too common", function()
    setup()
    fire("You see that Bob is located at Somewhere Unmapped.")
    expect(#lit).toBe(0)
    expect(debugs[1]).toBe("locate: no flash: no mapped room is named Somewhere Unmapped")
    rooms["A road"] = {}
    for i = 1, 6 do rooms["A road"][i] = "A road" end
    local n, why = leviFlashRoomName("A road")
    expect(n).toBeNil()
    expect(why).toBe("6 rooms share the name A road")
    mmp = nil
    n, why = leviFlashRoomName("A road")
    expect(why).toBe("the mapper is not loaded")
  end)

  it("RL and ROOMLOOK send the command unchanged and blink our own room", function()
    local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/216_Room_Look.lua"
    local rx = read(ALIAS):match("regex: '([^']+)'")
    expect(rx).toBe("^(?i)(rl|roomlook)$")
    setup()
    local sentNow = {}
    send = function(c) sentNow[#sentNow + 1] = c end
    mmp.currentroom = 4321
    for _, typed in ipairs({"rl", "ROOMLOOK"}) do
      matches = {typed, typed}
      body(ALIAS)()
    end
    expect(sentNow[1]).toBe("rl"); expect(sentNow[2]).toBe("ROOMLOOK")
    expect(lit[#lit].id).toBe(4321)
    mmp.currentroom = nil
    matches = {"rl", "rl"}
    body(ALIAS)()
    expect(debugs[#debugs]).toBe("locate: no flash: the mapper does not know our room")
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
