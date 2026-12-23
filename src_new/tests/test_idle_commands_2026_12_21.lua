-- The three idle commands of combatQueue's prefix (ataxia/003): "g body", "g gold" and "stand" went in front of every round
-- of every class, and the game refused about three a round (OURS, 2026-12-21_135420_Titonus.log: 20 'I see no "body" to
-- take.', 21 'I see no "gold" to take.', 21 "You are not fallen or kneeling." in 20 combinations).
-- The items below are the game's own GMCP rows (OURS, the wade of 2026-12-21, its `I` rows); the player's corpse is
-- CONSTRUCTED (live check 651).
local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local QUEUEING = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/003_Queueing_Related.lua"
local FOOTING = "src_new/triggers/levi_ataxia/for_levi/leviticus/834_Standing_Or_Not.lua"
local GOLD = { attrib = "t", icon = "coin", id = "43075", name = "some gold sovereigns" }
local CORPSE = { attrib = "mdt", icon = "deadbody", id = "378776", name = "the corpse of a royal guard of Zanzibaar" }

ataxia = { settings = { separator = ";", use = {} }, afflictions = {}, parrying = {} }
ataxiaTemp = {}
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { bal = "1", eq = "1" } } }
local handlers = {}
registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn; return 1 end
killAnonymousEventHandler = function() end
getEpoch = function() return 1000 end
dofile(QUEUEING)

local function world()
  ataxia.settings = { separator = ";", use = {} }
  ataxia.afflictions, ataxia.parrying = {}, {}
  ataxiaTemp = { roomLoot = {} }   -- a room list came, with nothing of ours in it
  gmcp.Char.Items = {}
  tdeliverance, havebomb, jestercheese, myaeon, preventriftlock, stoplatency = nil, nil, nil, nil, nil, nil
  tChaseTimer, targetIshere, dir_left, target = nil, true, nil, "Titonus"
  haveAff = function() return false end
  attuningPerson = nil
end
local function items(key, payload)
  gmcp.Char.Items[key] = payload
  handlers["gmcp.Char.Items." .. key]("gmcp.Char.Items." .. key)
end
local function says(text)
  assert(TL.captures(TL.patterns(FOOTING), text), "trigger 834 has no pattern for: " .. text)
  local s = assert(io.open(FOOTING)):read("*a")
  line, matches = text, { text }
  assert((loadstring or load)(s:match("%]%]%-%-\r?\n(.*)$")))()
  line, matches = nil, nil
end

describe("the idle commands: each goes only when it can do something", function()
  it("standing in a room with nothing to take: the prefix is empty", function()
    world()
    items("List", { location = "room", items = { { attrib = "m", id = "7", name = "a razor-beaked falcon" } } })
    expect(combatQueue()).toBe("")
  end)

  it("prone keeps the stand, as true and as a count; a count of 0 is not prone", function()
    world()
    ataxia.afflictions.prone = true
    expect(combatQueue()).toBe("stand;")
    ataxia.afflictions.prone = 1
    expect(combatQueue()).toBe("stand;")
    ataxia.afflictions.prone = 0
    expect(combatQueue()).toBe("")
  end)

  it("gold and a corpse in the room list bring their own command, and go with the item", function()
    world()
    items("List", { location = "room", items = { GOLD, CORPSE } })
    expect(combatQueue()).toBe("g body;g gold;")
    items("Remove", { location = "room", item = GOLD })
    expect(combatQueue()).toBe("g body;")
    items("Remove", { location = "room", item = CORPSE })
    expect(combatQueue()).toBe("")
    items("Add", { location = "room", item = { attrib = "t", id = "9", name = "the corpse of Khalayx" } })
    expect(combatQueue()).toBe("g body;")
    items("List", { location = "room", items = {} })   -- the next room
    expect(combatQueue()).toBe("")
  end)

  it("our inventory, a container and a living denizen are no loot", function()
    world()
    items("Add", { location = "inv", item = GOLD })
    items("List", { location = "rep12", items = { GOLD, CORPSE } })
    items("Add", { location = "room", item = { attrib = "m", id = "5", name = "a walking corpse" } })
    expect(combatQueue()).toBe("")
  end)

  it("what we cannot know goes as before: no room list yet, no affliction list, a blackout", function()
    world()
    ataxiaTemp.roomLoot = nil
    items("Add", { location = "room", item = { attrib = "t", id = "1", name = "a sword" } })   -- one Add is no list
    expect(combatQueue()).toBe("g body;g gold;")
    ataxiaTemp.roomLoot = {}
    ataxia.afflictions.blackout = true
    expect(combatQueue()).toBe("stand;")
    ataxia.afflictions = nil
    expect(ataxia_idleNeeded("stand")).toBeNil()
  end)

  it("a lost connection forgets the room; the login after it does not", function()
    world()
    handlers["sysDisconnectionEvent"]()
    expect(combatQueue()).toBe("g body;g gold;")
    items("List", { location = "room", items = {} })
    handlers["logged in"]()
    expect(combatQueue()).toBe("")
  end)

  it("the game's line outranks GMCP: a refusal brings the stand until we stand", function()
    for _, up in ipairs({ "You stand up.", "You are not fallen or kneeling." }) do
      world()
      says("You must be standing first.")
      expect(combatQueue()).toBe("stand;")
      says(up)
      expect(combatQueue()).toBe("")
    end
  end)

  it("a parry behind an empty prefix is the first command, with no empty one before it", function()
    world()
    ataxia.settings.use.parry = true
    ataxia.parrying = { shouldparry = "left leg", limb = "torso" }
    local slc = selfLimbDamage
    selfLimbDamage = { config = { parryMode = "adaptive" } }
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/self_limb_tracking/003_Parrying.lua")
    expect(combatQueue()).toBe("parry left leg;")
    ataxia.parry = "manual"   -- the player's setting still switches it off
    expect(combatQueue()).toBe("")
    ataxia.parry = nil
    selfLimbDamage = slc
  end)

  it("the Depthswalker's own prefix keeps its stand: it is the one command his raw chain queues", function()
    world()
    expect(depthswalkerQueue()).toBe("stand;wield shield scythe;wipe scythe;")
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
