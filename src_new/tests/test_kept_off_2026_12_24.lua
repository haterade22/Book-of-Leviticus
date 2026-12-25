-- test_kept_off_2026_12_24.lua -- what a player takes off the target list with [R] stays off: the learning and a kill do not put it back,
-- `bash add` does, and in the Mnemosyne it comes back as before. And without the mapper package nothing says that it walks.
-- REAL code: the three list functions out of scripts/_groups.yaml, basher/001, genrunning/001, update_stuff/003, trigger 340, 038_Own_Items.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local fields = { { table, "contains", table.contains }, { table, "index_of", table.index_of } }
local R = "src_new/scripts/levi_ataxia/levi/ataxia/"
local AREA, MOB, RAT = "the Test Wood", "a stout shopkeeper", "a grey rat"
local said, typed, sent, timers, saves = {}, {}, {}, {}, 0

local function source(path)
  local f = assert(io.open(path, "rb"), path); local src = f:read("*a"):gsub("\r\n", "\n"); f:close(); return src
end
local function body(path) return assert((loadstring or load)(source(path):match("%]%]%-%-\n(.*)$"), "=" .. path)) end
-- An inline script is one quoted YAML scalar: a backslash at the end of a row joins it to the next one.
local function inline(first, last)
  local text = source("src_new/scripts/_groups.yaml")
  local from = assert(text:find("function " .. first .. "(", 1, true), first .. " is not in _groups.yaml")
  local to = assert(text:find("function " .. last .. "(", from, true), last .. " is not in _groups.yaml")
  text = text:sub(from, to - 1):gsub("\\\n%s*", ""):gsub("\\ ", " "):gsub("\\n", "\n"):gsub("\\t", "\t"):gsub('\\"', '"')
  return assert((loadstring or load)(text, "=" .. first))
end
local function heard(what) return table.concat(said, "\n"):find(what, 1, true) ~= nil end
local function has(list, what) for _, v in ipairs(list or {}) do if v == what then return true end end return false end

local function world()
  said, typed, sent, timers, saves = {}, {}, {}, {}, 0
  table.contains = function(t, v) for k, x in pairs(t or {}) do if x == v or k == v then return true end end return false end
  table.index_of = function(t, v) for i, x in pairs(t) do if x == v then return i end end end -- Mudlet's: nil when it is not there
  getEpoch = function() return 5000 end
  send = function(c) sent[#sent + 1] = c end
  cecho = function(a, b) said[#said + 1] = tostring(b or a) end
  echo, ataxiaEcho, ataxia_Echo, ataxia_boxEcho = cecho, cecho, cecho, cecho
  expandAlias = function(c) typed[#typed + 1] = c end
  tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
  killTimer = function() return true end
  raiseEvent = function() end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() return true end
  ataxia_saveSettings = function() saves = saves + 1 end
  target = 77
  gmcp = { Room = { Info = { num = 5, area = AREA, name = "A glade", exits = { north = 6 } } },
    Char = { Name = { name = "Somebody" }, Status = { name = "Somebody", class = "Sentinel", city = "Cyrene (2)" }, Vitals = {}, Items = {} } }
  ataxia = { settings = { separator = ";" }, vitals = { hp = 3000, maxhp = 3000, hpp = 100 }, afflictions = {}, defences = {}, denizensHere = {} }
  ataxiaTemp, ataxiaNDB = {}, { players = {} }
  ataxiaBasher = { targetList = { [AREA] = { RAT, MOB } }, enabled = true, manual = true, autoLearn = true, ownDenizens = {}, mobIgnore = {} }
  mmp = { pause = function() end, startup = function() end, speedWalkCounter = 0 }
  dofile(R .. "basher/001_Bashing_Functions.lua")
  dofile(R .. "misc_scripts/038_Own_Items.lua")
  inline("ataxiaBasher_elevatemob", "ataxiaBasher_ignoremob")()
  search_targets, whyDecide, ataxiagui_updateVitals = function() end, function() end, function() end
end
local function list() return ataxiaBasher.targetList[ataxiaBasher_areaKey()] or {} end

-- The learning: the block of update_stuff/003 that runs at the end of a room's list of items, in its real words.
local LEARN = assert(source(R .. "update_stuff/003_ataxia_RoomContents_Update.lua"):match(
  "\n(\t\tif ataxiaBasher%.enabled and ataxiaBasher%.autoLearn.-\n\t\tend)\n"), "the learning is not in update_stuff/003")
local function meet(...) ataxia.denizensHere = {}; for i, n in ipairs({ ... }) do ataxia.denizensHere[i] = n end; assert((loadstring or load)(LEARN))() end
-- The kill: the last block of trigger 340.
local KILL = assert(source("src_new/triggers/levi_ataxia/for_levi/leviticus/340_Slain.lua"):match("\n(if ataxiaBasher%.enabled and matches%[2%] then\n.*)$"), "the kill's block is not in 340")
local function kill(name) matches = { "You have slain " .. name .. ", retrieving the corpse.", name }; assert((loadstring or load)(KILL))() end

local ok, err = pcall(function()

describe("[R] in `bash room`", function()
  it("a denizen that the player took off is not learned again, in that area only", function()
    world()
    ataxiaBasher_remmob(MOB)
    expect(has(list(), MOB)).toBeFalse(); expect(heard("It stays off here; bash add puts it back.")).toBeTrue(); expect(saves).toBe(1)
    meet(MOB, "a brown bear")
    expect(has(list(), MOB)).toBeFalse(); expect(has(list(), "a brown bear")).toBeTrue()
    meet("A Stout Shopkeeper")                                  -- the game's capital letter is the same denizen
    expect(has(list(), "A Stout Shopkeeper")).toBeFalse()
    gmcp.Room.Info.area = "another wood"; meet(MOB)
    expect(has(list(), MOB)).toBeTrue()
  end)
  it("a kill of it (it attacked us) does not put it back either; another kill is learned", function()
    world(); ataxiaBasher_remmob(MOB)
    kill(MOB); expect(has(list(), MOB)).toBeFalse()
    kill("a brown bear"); expect(has(list(), "a brown bear")).toBeTrue()
  end)
  it("`bash add` puts it back, and from then on it is one like the others", function()
    world(); ataxiaBasher_remmob(MOB); ataxiaBasher_addmob(MOB)
    expect(has(list(), MOB)).toBeTrue(); expect(ataxiaBasher_keptOff(MOB)).toBeFalse()
    expect(next(ataxiaBasher.keptOff)).toBeNil()                -- nothing empty stays in the save
    ataxiaBasher.targetList[AREA] = {}; meet(MOB)
    expect(has(list(), MOB)).toBeTrue()
  end)
  it("in the Mnemosyne it comes back, and the answer says so: a ripple needs every denizen dead", function()
    world(); ataxiaBasher.inMnemosyne, ataxiaBasher.targetList[""] = true, { MOB }
    ataxiaBasher_remmob(MOB)
    expect(has(list(), MOB)).toBeFalse(); expect(heard("it comes back when you meet the next one")).toBeTrue()
    expect(ataxiaBasher.keptOff).toBeNil()
    meet(MOB); expect(has(list(), MOB)).toBeTrue()
    ataxiaBasher.inMnemosyne = nil                              -- and one that is off in an area does not hide its name in the tower
    ataxiaBasher_remmob(MOB); ataxiaBasher.inMnemosyne = true; ataxiaBasher.targetList[""] = {}
    meet(MOB); expect(has(list(), MOB)).toBeTrue()
  end)
  it("the hunt lets go of it: in the room, on the way back to it, and behind a shield swap", function()
    -- The REAL search_targets: a target that stands in the room was kept, on the list or not.
    local function hunt(here)
      world(); dofile(R .. "genrunning/002_search_targets.lua")
      need_roomCheck, autoHarvesting, autoExtracting, ataxiaBasher_skipRoom = nil, nil, nil, nil
      ataxiaBasher_setServerTarget, bashConsoleEcho, ataxiaTargetPrio, ataxiaWhy = function() end, function() end, nil, nil
      secondTarget, target = nil, nil; ataxia.denizensHere = here; ataxiaBasher.targetList[AREA] = { MOB }; search_targets()
    end
    hunt({ [501] = MOB }); expect(target).toBe(501)
    ataxiaBasher_remmob(MOB); expect(target).toBeNil(); expect(has(sent, "cq all")).toBeTrue()
    search_targets(); expect(found_target).toBeFalse()
    hunt({ [501] = MOB }); ataxia.denizensHere = {}; ataxiaBasher_remmob(MOB)   -- clicked one room further
    ataxia.denizensHere = { [501] = MOB }; search_targets(); expect(found_target).toBeFalse()
    hunt({ [501] = MOB }); ataxiaBasher.targetList[AREA] = { MOB, RAT }; ataxia.denizensHere = { [501] = MOB, [502] = RAT }
    ataxiaBasher_shieldedTarget(); expect(target).toBe(502); expect(ataxiaTemp.retarget).toBe(501)
    sent = {}; ataxiaBasher_remmob(MOB)
    expect(ataxiaTemp.retarget).toBeNil(); expect(ataxiaTemp.mobshieldtimer).toBeNil(); expect(target).toBe(502); expect(#sent).toBe(0)
  end)
  it("an area attack does not name it any more, also when another one is the target", function()
    world(); dofile(R .. "genrunning/002_search_targets.lua")
    ataxia.denizensHere = { [501] = MOB, [502] = RAT, [503] = RAT }; target, secondTarget = 502, RAT
    ataxiaBasher_invalidateStormhammer(); expect(ataxiaBasher_validTargets()).toBe(3)
    ataxiaBasher_remmob(MOB)
    expect(ataxiaBasher_validTargets()).toBe(2); expect(target).toBe(502)
    for _, id in ipairs(stormhammerTargets) do expect(tonumber(id) ~= 501).toBeTrue() end
  end)
  it("the target goes, but the queue stays while an escape, a flee or a queued shield owns it", function()
    for _, owner in ipairs({ { "bashFlee", true }, { "shieldQueuedAt", 4999 }, { "phialHold", true } }) do
      world(); target, ataxia.denizensHere, ataxiaTemp[owner[1]] = 501, { [501] = MOB }, owner[2]
      ataxiaBasher_remmob(MOB); expect(target).toBeNil(); expect(#sent).toBe(0)
    end
  end)
  it("the Bash key after [R]: no target, said once, and no Lua error; the wand still goes; the next target is attacked", function()
    local function pressed() sent, said = {}, {}; ataxiaBasher_attack(); return table.concat(sent, " "), select(2, table.concat(said, "\n"):gsub("we have no target", "")) end
    -- What earlier test files left (functions, damage samples) may hold a round or call a flee: only what this file loads runs here. The end of the file puts all back.
    for k, v in pairs(_G) do if type(k) == "string" and k:find("^ataxia") then _G[k] = nil end end
    local function hunting(id, name) -- the real round of a Sentinel, without the battlerage
      world(); dofile(R .. "misc_scripts/005_Tower_Boons.lua"); dofile(R .. "basher/002_Class_Bashing.lua")
      get_Battlerage, ataxiaBasher_assembleBattlerage = function() end, function() return "" end
      target, ataxia.denizensHere = id, { [id] = name }
    end
    hunting(501, MOB)
    expect(pressed():find("501", 1, true) ~= nil).toBeTrue()
    ataxiaBasher_remmob(MOB); expect(target).toBeNil()
    local out, n = pressed(); expect(out).toBe(""); expect(n).toBe(1)
    out, n = pressed(); expect(out).toBe(""); expect(n).toBe(0) -- once in 5 s
    ataxiaBasher.wandReflection, ataxiaBasher.wandId, ataxia.vitals.hp, ataxia.vitals.hpp = true, "wand77", 210, 7
    sent = {}; ataxiaBasher_assembleAttack(); expect(table.concat(sent, " "):find("point wand77 at me", 1, true) ~= nil).toBeTrue()
    hunting(502, RAT); ataxiaTemp.targetLetGo = true
    expect(pressed():find("502", 1, true) ~= nil).toBeTrue()
  end)
  it("another target stays: a denizen with another name, a player, and in the Mnemosyne the denizen itself", function()
    for _, t in ipairs({ { 7, { [7] = RAT, [501] = MOB }, MOB }, { "Bob", { [501] = MOB }, MOB }, { 501, { [501] = MOB }, MOB, true } }) do
      world(); ataxiaBasher.inMnemosyne, ataxiaBasher.targetList[""] = t[4], { MOB }
      target, ataxia.denizensHere, secondTarget, sent = t[1], t[2], t[3], {}
      ataxiaBasher_remmob(MOB); expect(target).toBe(t[1]); expect(#sent).toBe(0)
    end
    world(); ataxiaBasher.enabled, target, ataxia.denizensHere, sent = false, 501, { [501] = MOB }, {}
    ataxiaBasher_remmob(MOB); expect(target).toBeNil(); expect(#sent).toBe(0)   -- no hunt is on: there is no round of ours
  end)
  it("a save without the table, or with a broken one, learns as before; a name that is not on the list notes nothing", function()
    for _, broken in ipairs({ false, "x", { [AREA] = "x" } }) do
      world(); ataxiaBasher.keptOff = broken or nil
      meet("a brown bear"); expect(has(list(), "a brown bear")).toBeTrue()
      ataxiaBasher_remmob("a brown bear"); expect(ataxiaBasher_keptOff("a brown bear")).toBeTrue()
    end
    world(); ataxiaBasher_remmob("a stranger's cat")
    expect(heard("That mob is not on the list.")).toBeTrue(); expect(ataxiaBasher.keptOff).toBeNil()
  end)
  it("[E] of a line that is no longer on the list moves nothing: it took the last denizen off", function()
    world(); ataxiaBasher_remmob(MOB); ataxiaBasher_elevatemob(MOB)
    expect(table.concat(list(), ",")).toBe(RAT)
    ataxiaBasher.targetList[AREA] = { RAT, MOB }; ataxiaBasher_elevatemob(MOB)
    expect(table.concat(list(), ",")).toBe(MOB .. "," .. RAT)
  end)
end)

describe("without the mapper package", function()
  -- `goto` is an alias of the mapper: without it the word went to the game.
  local function bare() world(); mmp = nil; expect(ataxia_mapperStub()).toBeTrue() end
  it("ataxia_noMapper says when nothing can walk, also after the mapper came later", function()
    bare(); expect(ataxia_noMapper()).toBeTrue()
    mmp.startup = function() end; expect(ataxia_noMapper()).toBeFalse()
    world(); expect(ataxia_mapperStub()).toBeFalse(); expect(ataxia_noMapper()).toBeFalse()
    mmp = nil; expect(ataxia_noMapper()).toBeFalse()
  end)
  it("the flee takes an exit, also when the area has a safe room", function()
    bare(); dofile(R .. "genrunning/001_Bashing_API.lua"); ataxiaBasher_getAreaSafeRoom = function() return { room = 9 } end
    ataxiaBasher_executeFlee()
    expect(#typed).toBe(0); expect(has(sent, "north")).toBeTrue()
    world(); ataxiaBasher_getAreaSafeRoom = function() return { room = 9 } end
    ataxiaBasher_executeFlee()
    expect(typed[1]).toBe("goto 9"); expect(has(sent, "north")).toBeFalse()
  end)
  it("healed after a flee: it goes on here and says that the player walks back; with the mapper it walks", function()
    local function healed() ataxiaTemp.bashFlee, ataxiaBasher.paused, ataxiaTemp.fleeOriginRoom = true, true, 8; said, timers = {}, {}; ataxiaBasher_checkFleeRecovery() end
    bare(); healed()
    expect(#typed).toBe(0); expect(heard("walk yourself")).toBeTrue(); expect(#timers).toBe(0)
    expect(ataxiaBasher.paused).toBeFalse(); expect(ataxiaTemp.fleeReturning).toBeNil(); expect(ataxiaTemp.fleeOriginRoom).toBeNil()
    world(); healed()
    expect(typed[1]).toBe("goto 8"); expect(ataxiaTemp.fleeReturning).toBeTrue()
  end)
  it("a player attacks us in a hunt: it does not say that it flees home", function()
    bare(); dofile(R .. "genrunning/001_Bashing_API.lua"); ataxiaBasher_onAttacked(nil, "Bob", "Magi")
    expect(#typed).toBe(0); expect(heard("Without the mapper it cannot walk you home")).toBeTrue(); expect(heard("Fleeing to")).toBeFalse()
    expect(ataxiaBasher.enabled).toBeFalse()
    world(); dofile(R .. "genrunning/001_Bashing_API.lua"); ataxiaBasher_onAttacked(nil, "Bob", "Magi")
    expect(heard("Fleeing to")).toBeTrue(); expect(#typed).toBe(1)
  end)
  it("after our death it does not say that it walks to the safe room", function()
    local function died()
      dofile(R .. "genrunning/001_Bashing_API.lua"); ataxiaBasher_getAreaSafeRoom = function() return { room = 9 } end
      ataxiaBasher_onDeath(); local fns = timers; timers = {}
      for _, t in ipairs(fns) do if t.s == 2 and type(t.f) == "function" then t.f() end end
    end
    bare(); died(); expect(#typed).toBe(0); expect(heard("Moving to safe room")).toBeFalse()
    world(); died(); expect(typed[1]).toBe("goto 9"); expect(heard("Moving to safe room")).toBeTrue()
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
for _, f in ipairs(fields) do f[1][f[2]] = f[3] end
if not ok then error(err, 0) end
