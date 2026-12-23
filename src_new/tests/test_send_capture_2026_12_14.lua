-- test_send_capture_2026_12_14.lua -- how the map learns the way we came in (mnemosyne/005), and whose
-- denizens the count reads (mnemosyne/008 M._denizenCount, update_stuff/003).
--
-- The death of 2026-12-14 (<profile>/wades/deaths/2026-12-14_103943.txt), seen live 2026-12-14:
--   10:39:06.019 You bunch your powerful muscles and launch yourself in a majestic leap westwards.
--   10:39:06.020 Belching lake of fire. (indoors)
--   10:39:06.695 (MNEM): [explore] [swarm] LOW HP (23%) -- retreating to recover -> w.
-- The way in was ONE alias, `setalias lvmove stand/leap w/<the hit>/stand/leap e` (009 S._hitRunEntry; the
-- alias text is built here as that function builds it, not quoted from a log: the decision log records only
-- "leap w, the hit, then leap e"). The send capture took the last word ("e"), so the leap west was recorded
-- as a move east, and "back the way we came" became west: an unexplored room.
--
-- REAL code: ataxia/003, misc_scripts/038, mnemosyne/005, 008, 009, update_stuff/003. One shared Lua state:
-- every global is restored at the end.
local before = {}
for k, v in pairs(_G) do before[k] = v end

local clock = 81000
getEpoch = function() return clock end
send = function() end
cecho = function() end
ataxiaEcho = cecho
ataxia_isMaintainer = function() return true end
ataxia_decision = function() end
tempTimer = function() return 1 end
killTimer = function() return true end
function get_Battlerage() end
gmcp = { Room = { Info = { num = 68509, details = { "indoors" } } },
         Char = { Vitals = { hp = 13192, maxhp = 13192, bal = "1", eq = "1" }, Defences = {} } }
ataxia = { settings = { separator = ";" }, vitals = { hpp = 100, hp = 13192, maxhp = 13192 },
           afflictions = {}, defences = {}, denizensHere = {} }
ataxiaBasher = { enabled = true, manual = true, inMnemosyne = true }
ataxiaTemp = {}

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local function load(path)
  local okL, errL = pcall(dofile, SCR .. path)
  if not okL then error("failed to load " .. path .. ": " .. tostring(errL), 0) end
end

local ok, err = pcall(function()
  load("ataxia/003_Queueing_Related.lua")
  load("misc_scripts/038_Own_Items.lua")
  load("mnemosyne/005_Ripple_Map.lua")
  load("mnemosyne/008_Explorer.lua")
  load("mnemosyne/009_Swarm_Tactics.lua")
  local M = ataxia.mnemosyne
  local MAP = M.map

  -- The funnel room of the death: "Path along a chasm." with exits northeast and west (10:39:02.977).
  local function funnel()
    MAP.reset()
    M.run = { ripple = 33 }
    MAP.onRoom(68509, "Path along a chasm.", { northeast = 0, west = 62057 }, nil)
    MAP._lastMoveDir = nil
  end
  local ENTRY = "setalias lvmove stand/leap w/stand/purge/secrete camus/bite 472162/stand/leap e"

  describe("the send capture: a chain alias names its first move", function()
    it("the way in of the death: the leap west, not the step out east", function()
      funnel()
      MAP._captureSend(ENTRY)
      expect(MAP._lastMoveDir).toBe("west")
      MAP._captureSend("queue addclear free lvmove") -- no direction: the capture stays
      expect(MAP._lastMoveDir).toBe("west")
    end)

    it("a pull's way out: the point at the wall is no move, the leap is", function()
      funnel()
      MAP._captureSend("setalias lvmove stand/point bracers417868 east/leap e")
      expect(MAP._lastMoveDir).toBe("east")
      MAP._lastMoveDir = nil
      MAP._captureSend("setalias lvmove stand/point bracers417868 east")
      expect(MAP._lastMoveDir).toBeNil()
    end)

    it("a plain step and a glance as before", function()
      funnel()
      MAP._captureSend("leap n")
      expect(MAP._lastMoveDir).toBe("north")
      MAP._captureSend("glance s")
      expect(MAP._lastMoveDir).toBe("north")
    end)

    it("the arrival is recorded as west, and back the way we came is east", function()
      funnel()
      MAP._captureSend(ENTRY)
      MAP.onRoom(62057, "Belching lake of fire.", { north = 0, east = 68509, west = 0 }, MAP._lastMoveDir)
      expect(MAP._lastArrival.dir).toBe("west")
      expect(MAP.rooms[62057].edges.east).toBe(68509)
      expect(MAP.rooms[62057].edges.west).toBeNil()
    end)
  end)

  describe("the arrival: a captured direction the room we left has no exit for is not how we came", function()
    it("east from a room with exits northeast and west: the forward lookup decides (west)", function()
      funnel()
      MAP.onRoom(62057, "Belching lake of fire.", { north = 0, east = 68509, west = 0 }, "east")
      expect(MAP._lastArrival.dir).toBe("west")
      expect(MAP.rooms[68509].edges.east).toBeNil()
    end)

    -- Gemini review of v4.7.669: in the tower a first arrival has no exit ids (0 both ways), so the lookups
    -- miss, and the captured send brought the rejected direction straight back.
    it("in the tower (exit ids 0): the rejected east is not taken back from the captured send", function()
      MAP.reset()
      M.run = { ripple = 33 }
      MAP.onRoom(68509, "Path along a chasm.", { northeast = 0, west = 0 }, nil)
      MAP._lastMoveDir = "east"
      MAP.onRoom(62057, "Belching lake of fire.", {}, MAP._lastMoveDir)
      expect(MAP.rooms[68509].edges.east).toBeNil()
      expect(MAP.rooms[62057].edges.west).toBeNil()
    end)

    it("LOW: a raw point at a door is no move", function()
      funnel()
      MAP._captureSend("point bracers417868 east")
      expect(MAP._lastMoveDir).toBeNil()
    end)
  end)

  describe("whose denizens the count reads", function()
    it("our own mount is no denizen (by id, as the List skips it)", function()
      local was = ataxiaBasher_isMount
      ataxiaBasher_isMount = function(id) return tonumber(id) == 5 end
      ataxia.denizensHere = { [5] = "a lean grizzly bear", [6] = "a lava wyrm" }
      local n = M._denizenCount()
      ataxiaBasher_isMount = was
      expect(n).toBe(1)
    end)

    it("update_stuff/003: the Add of our mount is skipped; a List stamps its room", function()
      load("update_stuff/003_ataxia_RoomContents_Update.lua")
      local wasI, wasM = ataxiaBasher_invalidateStormhammer, ataxiaBasher_isMount
      ataxiaBasher_invalidateStormhammer = function() end
      ataxiaBasher_isMount = function(id) return tonumber(id) == 5 end
      gmcp.Room.Info.num = 62057
      gmcp.Char.Items = { List = { location = "room", items = {
        { id = "6", name = "a lava wyrm", attrib = "m" } } } }
      ataxia_RoomContents_Update("gmcp.Char.Items.List")
      local stamp = ataxiaTemp.denizensRoom
      gmcp.Char.Items.Add = { location = "room", item = { id = "5", name = "a lean grizzly bear", attrib = "m" } }
      ataxia_RoomContents_Update("gmcp.Char.Items.Add")
      local mount = ataxia.denizensHere["5"]
      ataxiaBasher_invalidateStormhammer, ataxiaBasher_isMount = wasI, wasM
      expect(stamp).toBe(62057)
      expect(mount).toBeNil()
      expect(ataxia.denizensHere[6]).toBe("a lava wyrm")
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
