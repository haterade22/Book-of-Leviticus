-- test_slain_id_2026_12_24.lua -- which denizen died: the id of the corpse, not our `target` (update_stuff/003, trigger 340, basher/023).
--
-- "You have slain <name>, retrieving the corpse." has no id. Our target stood in for it, and in 226 of 2,766 kills (OURS, 2026-12-21 to -24)
-- another denizen was the dead one: then a room that an escape left alive could rank as cleared, and the kill damage went to the wrong name.
-- REAL code: the GMCP handler, the trigger's pattern and body, the target priority. Every global is restored at the end.
local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local contains = table.contains

local ROOM = "src_new/scripts/levi_ataxia/levi/ataxia/update_stuff/003_ataxia_RoomContents_Update.lua"
local PRIO = "src_new/scripts/levi_ataxia/levi/ataxia/basher/023_Target_Priority.lua"
local SLAIN = "src_new/triggers/levi_ataxia/for_levi/leviticus/340_Slain.lua"
local TL = dofile("src_new/tests/trigger_lib.lua")
local clock, calls

local function world()
  mock.reset()
  clock, calls = 1000, {}
  table.contains = table.contains or function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
  getEpoch = function() return clock end
  ataxia = { denizensHere = {}, mnemosyne = { swarm = { onSlain = function(id, name, away, corpse) calls[#calls + 1] = { id = id, name = name, away = away, corpse = corpse } end } } }
  ataxiaTemp, ataxiaBasher = {}, { enabled = false }
  ataxiaBasher_invalidateStormhammer = function() end
  ataxiaBasher_isMount, ataxiaBasher_bloodshieldKill, ataxiaWades, ataxiaMobs = nil, nil, nil, nil
  item_Pickup, waterGuards, atempDenizens = {}, {}, {}
  gmcp = { Char = { Items = { List = { location = "room", items = {} } } } }
  dofile(ROOM)
  dofile(PRIO)
end
-- The rows of the raw record (kb/raw/live/2026-12-23_cataclysm_artemis.txt, 15:32:06.388): {"attrib":"mdt","icon":"deadbody","id":"374491","name":"the corpse of a royal guard of Zanzibaar"}
local function corpse(id, name, location, icon)
  gmcp.Char.Items.Remove = { location = location or "room", item = { attrib = "mdt", icon = icon or "deadbody", id = tostring(id), name = "the corpse of " .. name } }
  ataxia_RoomContents_Update("gmcp.Char.Items.Remove")
end
local function slain(name)
  local text = "You have slain " .. name .. ", retrieving the corpse."
  matches, line = assert(TL.captures(TL.patterns(SLAIN), text), text), text
  dofile(SLAIN)
end
local GUARD, TROLL = "a royal guard of Zanzibaar", "a ravenous troll inmate"

local ok, err = pcall(function()
describe("the denizen that died is the one the game names", function()
  it("another one than our target died: the swarm gets the corpse's id", function()
    world(); target = 455507
    corpse(374491, TROLL); clock = clock + 0.007
    slain(TROLL)
    expect(#calls).toBe(1)
    expect(calls[1].id).toBe(374491)
    expect(calls[1].name).toBe(TROLL)
    expect(calls[1].away).toBeNil()
    expect(calls[1].corpse).toBeTrue()
  end)

  it("two die in the same moment: each line has its own id, also with a capital in the name and with no target", function()
    world(); target = nil
    corpse(11, "An Undead Colonel"); corpse(12, GUARD); corpse(13, GUARD)
    slain(GUARD); slain("an undead colonel"); slain(GUARD)
    expect(calls[1].id).toBe(12)
    expect(calls[2].id).toBe(11)
    expect(calls[3].id).toBe(13)
    expect(#ataxiaTemp.corpses).toBe(0)
  end)

  it("the game named none for this line: our target stands in, as before", function()
    world(); target = 77
    slain(GUARD)
    expect(calls[1].id).toBe(77)
    expect(calls[1].corpse).toBeFalse()
    corpse(12, TROLL); slain(GUARD)                          -- another name
    expect(calls[2].id).toBe(77)
    corpse(13, GUARD); clock = clock + 1.1; slain(GUARD)     -- long ago
    expect(calls[3].id).toBe(77)
    corpse(14, GUARD, "inv"); slain(GUARD)                   -- we gave one away
    expect(calls[4].id).toBe(77)
    corpse(15, GUARD, nil, "humanoid"); slain(GUARD)
    expect(calls[5].id).toBe(77)
    corpse(16, GUARD); clock = clock - 10; slain(GUARD)      -- the computer's clock went back
    expect(calls[6].id).toBe(77)
    target = nil; slain(GUARD)
    expect(#calls).toBe(6)
  end)

  it("the list keeps only the last second", function()
    world()
    for i = 1, 5 do corpse(i, GUARD); clock = clock + 2 end
    expect(#ataxiaTemp.corpses).toBe(1)
    expect(ataxia_corpseId(nil)).toBeNil()                   -- the line of the acid names nobody
  end)
end)

describe("another one's death leaves our target's shield and health as they are", function()
  it("the shield and the health on the prompt go with the target's own death, or when the game named nobody", function()
    world()
    local said = {}
    bashConsoleEcho, deleteFull, bashStats = function(_, t) said[#said + 1] = t end, function() end, { slain = 0 }
    ataxiaBasher_addmob, ataxiaBasher_areaKey, ataxiaBasher_isOwnDenizen = function() end, function() return "" end, function() return false end
    ataxia_famineTopUp, ataxia_extispicyOnKill = nil, nil
    local function up() ataxiaBasher.enabled, ataxiaBasher.shielded, ataxiaTemp.mobhealth, target = true, true, 60, 77 end
    up(); corpse(12, GUARD); slain(GUARD)
    expect(ataxiaBasher.shielded).toBeTrue()
    expect(ataxiaTemp.mobhealth).toBe(60)
    expect(said[1]).toBe("12 slain!")
    expect(bashStats.slain).toBe(1)
    up(); corpse(77, GUARD); slain(GUARD)
    expect(ataxiaBasher.shielded).toBeFalse()
    expect(ataxiaTemp.mobhealth).toBe(0)
    up(); slain(GUARD)
    expect(ataxiaBasher.shielded).toBeFalse()
    expect(ataxiaTemp.mobhealth).toBe(0)
  end)
end)

describe("the kill damage belongs to the one that died", function()
  it("what we put into the dead one is forgotten: the game uses an id again", function()
    world()
    local P = ataxiaTargetPrio
    P.reset()
    target = 101; P.onDealt(1500)
    target = 103; corpse(101, GUARD); slain(GUARD)
    target = 101; P.onDealt(500); corpse(101, TROLL); slain(TROLL)
    expect(P.ehp(TROLL)).toBe(500)
  end)
  it("another one died: no sample for its name, and what we put into the target stays the target's", function()
    world()
    local P = ataxiaTargetPrio
    P.reset()
    target = 101; P.onDealt(1500)
    corpse(102, GUARD); slain(GUARD)
    expect(P.ehp(GUARD)).toBeNil()
    P.onDealt(500)
    corpse(101, TROLL); slain(TROLL)
    expect(P.ehp(TROLL)).toBe(2000)
  end)
end)
end)

table.contains = contains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
