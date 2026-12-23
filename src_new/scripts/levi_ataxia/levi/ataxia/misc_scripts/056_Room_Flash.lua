--[[mudlet
type: script
name: Room Flash
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    THE ROOM FLASH (v4.7.770; the maintainer, 2026-12-19: "Would be cool to add"). A FARSEE answer
    ("You see that <name> is located at <room>.", trigger 826) blinks that room on the Mudlet mapper, so the
    eye finds it. The colour is the LOCATED role of the style guide (section 2): magenta, a room where a player
    was seen. Our own code; the room is found by its name through the mapper (mmp.searchRoomExact).

    leviFlashRoom(id, seconds)   blink one room id, half a second lit and half dark, for `seconds` (default 5)
    leviFlashRoomName(roomName)  find the room by its exact name and blink it; returns the count, or nil + why
    A new flash ends the one before. Session state on ataxiaTemp.roomFlash (timer ids), never saved.
]]--

ataxiaTemp = ataxiaTemp or {}

local FLASH_SECONDS = 5
local MAX_ROOMS = 5 -- a name shared by more rooms than this is not worth a blink (a street name)
-- The LOCATED role of the style guide, section 2 (and misc_scripts/047 S.ROLE.located).
local FLASH = {
  located = "#ff40ff", -- the lit blink: the role's border
}
local LIT = {tonumber(FLASH.located:sub(2, 3), 16), tonumber(FLASH.located:sub(4, 5), 16), tonumber(FLASH.located:sub(6, 7), 16)}
local DARK = {110, 20, 110} -- the role's fill, rgba(110,20,110,255)

local function clearFlash()
  local f = ataxiaTemp.roomFlash
  if not f then return end
  for _, t in ipairs(f.timers or {}) do pcall(killTimer, t) end
  for _, id in ipairs(f.rooms or {}) do pcall(unHighlightRoom, id) end
  ataxiaTemp.roomFlash = nil
end

local function lit(id)
  highlightRoom(id, LIT[1], LIT[2], LIT[3], DARK[1], DARK[2], DARK[3], 1, 255, 255)
end

function leviFlashRooms(ids, seconds)
  clearFlash()
  if type(ids) ~= "table" or #ids == 0 then return nil, "no room" end
  seconds = tonumber(seconds) or FLASH_SECONDS
  local f = {rooms = ids, timers = {}}
  ataxiaTemp.roomFlash = f
  for _, id in ipairs(ids) do lit(id) end
  for i = 0.5, seconds, 1 do
    f.timers[#f.timers + 1] = tempTimer(i, function() for _, id in ipairs(ids) do unHighlightRoom(id) end end)
    if i + 0.5 < seconds then
      f.timers[#f.timers + 1] = tempTimer(i + 0.5, function() for _, id in ipairs(ids) do lit(id) end end)
    end
  end
  f.timers[#f.timers + 1] = tempTimer(seconds + 0.1, clearFlash)
  return #ids
end

function leviFlashRoom(id, seconds)
  id = tonumber(id)
  if not id then return nil, "no room id" end
  return leviFlashRooms({id}, seconds)
end

function leviFlashRoomName(roomName)
  if type(roomName) ~= "string" or roomName == "" then return nil, "no room name" end
  if not (mmp and mmp.searchRoomExact) then return nil, "the mapper is not loaded" end
  local ok, found = pcall(mmp.searchRoomExact, roomName)
  if not ok or type(found) ~= "table" then return nil, "the mapper search failed" end
  local ids = {}
  for id in pairs(found) do ids[#ids + 1] = tonumber(id) end
  if #ids == 0 then return nil, "no mapped room is named " .. roomName end
  if #ids > MAX_ROOMS then return nil, #ids .. " rooms share the name " .. roomName end
  table.sort(ids)
  return leviFlashRooms(ids)
end
