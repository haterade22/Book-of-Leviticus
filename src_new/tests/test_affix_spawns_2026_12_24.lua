-- test_affix_spawns_2026_12_24.lua -- the spawns of Deathmarked, Deathbound, Heretical and Thunderous go first, and which one of several (v4.7.846)
--
-- The affix rows and the names are verbatim from our raw wade records of 2026-12-22 (Deathbound: kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:13).
-- The two Stormshapers at 64% and 28%, with their ids, are the raw record of 2026-12-22, 16:42:17 (ripple 76). The other ids are test values.
-- REAL code: the WADE STATUS block (mnemosyne/004 onEffectsHeader), the room list (update_stuff/003 on gmcp.Char.Items), the target's health
-- (basher/023 on gmcp.IRE.Target.Info), genrunning/002 search_targets, mnemosyne/017, basher/001. One shared Lua state: every global is put back.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ROW = {
  Deathmarked = "Deathmarked:             Defeating a denizen has a high chance to summon an elite Quisalis assassin to slay you.",
  Deathbound = "Deathbound:              Defeating a denizen has a high chance to summon forth one or more elite Quisalis assassins to slay you.",
  Heretical = "Heretical:               Defeating a denizen has a high chance to manifest a corrupted priest from the memories of Tenwat.",
  Thunderous = "Thunderous:              Defeating a denizen has a high chance to summon forth an armoured Stormshaper from the memories of warring Arcadia.",
  Dreambound = "Dreambound:              Defeating a denizen has a chance to summon forth a nightmarish spirit from the Dreamrealm.",
}
local SPAWN = { Deathmarked = "an elite Quisalis assassin", Deathbound = "an elite Quisalis assassin", Heretical = "a corrupted priest",
  Thunderous = "an armoured Stormshaper", Dreambound = "a manifested nightmare" }
local STORM, RAZER = "an armoured Stormshaper", "a towering angelic razer"

local clock, echoes, handlers = 90000, {}, {}
getEpoch = function() return clock end
function ataxiaEcho(m) echoes[#echoes + 1] = tostring(m) end
function leviEcho(_, m) echoes[#echoes + 1] = tostring(m) end
cecho, send, sendGMCP, expandAlias = function() end, function() end, function() end, function() end
tempTimer = function(s, f) if s == 0 then f() end return 1 end
killTimer = function() end
registerAnonymousEventHandler = function(ev, f) handlers[ev] = f; return 1 end
killAnonymousEventHandler = function() end
raiseEvent = function(ev) if ev == "targets updated" then search_targets() end end
ataxia_decision = function() end
ataxiaWhy = setmetatable({ on = function() return false end, live = function() return false end }, { __index = function() return function() end end })
ataxia_Update_RoomContents = function() end
mmp = { speedWalkCounter = 0, paused = false, pause = function() end }
item_Pickup = {}
gmcp = { Room = { Info = { area = "", num = 300, details = { "indoors" } } },
         Char = { Status = { class = "Runewarden" }, Vitals = { hp = 33127, maxhp = 33127, bal = "1", eq = "1" }, Items = {} } }
ataxia = { settings = { separator = ";", reporting = { enabled = false } }, vitals = { hpp = 100, hp = 33127, maxhp = 33127 }, afflictions = {}, defences = {},
           denizensHere = {} }
yajl = { to_string = function() return "JSON" end, to_value = function() return nil end }
postHTTP, getHTTP = function() end, function() end
ataxiaBasher = { enabled = true, manual = false, inMnemosyne = true, targetList = {}, noShieldBreak = { mobs = {} } }
ataxiaTemp, bashStats, ataxiaMobs, ataxiaTargetPrio = {}, {}, nil, nil

local ok, err = pcall(function()
  local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
  for _, p in ipairs({ "basher/001_Bashing_Functions", "basher/023_Target_Priority", "genrunning/002_search_targets", "update_stuff/003_ataxia_RoomContents_Update",
    "mnemosyne/001_HTTP_Client", "mnemosyne/002_Reporter_API", "mnemosyne/003_Commands", "mnemosyne/004_Parsers", "mnemosyne/005_Ripple_Map",
    "mnemosyne/007_History", "mnemosyne/017_Affix_Registry" }) do dofile(SCR .. p .. ".lua") end
  local M, P = ataxia.mnemosyne, ataxiaTargetPrio
  M.echo = function(m) echoes[#echoes + 1] = tostring(m) end
  M.run = { ripple = 76 }

  -- WADE STATUS with this affix row, then the room as the game lists it: here = { { id, name }, ... }
  local function ripple(affix, here)
    clock, echoes, target, secondTarget = clock + 1000, {}, nil, nil
    ataxiaTemp, ataxiaBasher.targetPrio, ataxiaBasher.shielded = {}, nil, nil
    ataxia.vitals.hpp = 100
    ataxiaBasher.targetList = { [ataxiaBasher_areaKey()] = { RAZER, "a Quisalis assassin", STORM, "a corrupted priest", "an elite Quisalis assassin", "a manifested nightmare" } }
    M.affixReset(true)
    local cap = M._captureLines
    M._captureLines = function(opts) opts.onDone({ string.rep("-", 80), affix and ROW[affix] or "Impasse:                 All denizens will block your movements." }) end
    local fine, why = pcall(M.onEffectsHeader)
    M._captureLines = cap
    if not fine then error(why, 0) end
    local items = {}
    for i, d in ipairs(here) do items[i] = { id = tostring(d[1]), name = d[2], icon = "humanoid", attrib = "m" } end
    gmcp.Char.Items.List = { location = "room", items = items }
    ataxia_RoomContents_Update("gmcp.Char.Items.List")
  end
  local function comes(id, name)
    gmcp.Char.Items.Add = { location = "room", item = { id = tostring(id), name = name, icon = "humanoid", attrib = "m" } }
    ataxia_RoomContents_Update("gmcp.Char.Items.Add")
  end
  local function health(id, pct)
    gmcp.IRE = { Target = { Info = { id = tostring(id), hpperc = pct .. "%" } } }
    handlers["gmcp.IRE.Target.Info"]()
  end
  local function said(part)
    local n = 0
    for _, e in ipairs(echoes) do if e:find(part, 1, true) then n = n + 1 end end
    return n
  end

  describe("2026-12-24: the spawn of a spawn-on-kill affix goes before normal denizens", function()
    it("each of the five affixes: the spawn that comes in takes the target from a living normal denizen", function()
      for affix, name in pairs(SPAWN) do
        ripple(affix, { { 101, RAZER }, { 102, RAZER } })
        expect(target).toBe(101)
        comes(450544, name)
        expect(target).toBe(450544)
        expect(secondTarget).toBe(name)
        expect(said("SPAWN FIRST -- " .. name .. " (#450544): " .. affix .. ": a kill here can make another " .. name:gsub("^an? ", "")
          .. ", so the spawn goes before normal denizens (" .. RAZER .. " #101 waits).")).toBe(1)
        search_targets()
        expect(said("SPAWN FIRST")).toBe(1)
        expect(P.ours()).toBeTrue()
      end
    end)

    it("who walks in stands in denizensHere under a number, as the list writes it, and goes out again", function()
      ripple(nil, { { 101, RAZER } })
      comes(450544, STORM)
      expect(ataxia.denizensHere[450544]).toBe(STORM)
      expect(ataxia.denizensHere["450544"]).toBeNil()
      gmcp.Char.Items.Remove = { location = "room", item = { id = "450544", name = STORM, attrib = "m" } }
      ataxia_RoomContents_Update("gmcp.Char.Items.Remove")
      expect(ataxia.denizensHere[450544]).toBeNil()
      expect(ataxia.denizensHere[101]).toBe(RAZER)
    end)

    it("without its affix, and a normal Quisalis assassin under Deathmarked: no spawn", function()
      ripple(nil, { { 101, RAZER } }); comes(102, STORM); expect(target).toBe(101)
      ripple("Heretical", { { 101, RAZER } }); comes(102, STORM); expect(target).toBe(101)
      ripple("Deathmarked", { { 101, RAZER } }); comes(102, "a Quisalis assassin"); expect(target).toBe(101)
      expect(M.spawnHere()).toBeNil()
    end)

    it("two spawns, the higher id is the wounded one: it is taken, at a new pick and in the fight", function()
      ripple("Thunderous", { { 101, RAZER } })
      health(457096, 28)
      gmcp.Char.Items.List.items = { { id = "101", name = RAZER, attrib = "m" }, { id = "450544", name = STORM, attrib = "m" }, { id = "457096", name = STORM, attrib = "m" } }
      ataxia_RoomContents_Update("gmcp.Char.Items.List")
      expect(target).toBe(457096)
      expect(said("; of 2 here: most threat per kill: ")).toBe(1)
      expect(said("28% health left")).toBe(1)
      -- 16:42:17: on the one at 64%, the other one at 28%.
      ripple("Thunderous", { { 450544, STORM } })
      expect(target).toBe(450544)
      health(450544, 64)
      health(457096, 28)
      clock = clock + 5
      comes(457096, STORM)
      expect(target).toBe(457096)
      expect(said("TARGET " .. STORM .. " (#457096): 2.3 times as good as " .. STORM .. " (64% health left)")).toBe(1)
    end)

    it("two spawns, not twice as good, or a target that the player typed: it stays", function()
      ripple("Thunderous", { { 450544, STORM } })
      health(450544, 64); health(457096, 40); clock = clock + 5
      comes(457096, STORM)
      expect(target).toBe(450544)
      health(457096, 5); target = "450544"; clock = clock + 5
      search_targets()
      expect(target).toBe("450544"); expect(found_target).toBeTrue()
    end)

    it("two spawns and nothing known of them, or no basher/023: the older one, as before", function()
      ripple("Heretical", { { 101, RAZER }, { 900, "a corrupted priest" }, { 800, "a corrupted priest" } })
      expect(target).toBe(800); expect(said("; of 2 here")).toBe(0)
      ataxiaTargetPrio = nil
      local fine, why = pcall(function()
        ripple("Heretical", { { 101, RAZER }, { 900, "a corrupted priest" }, { 800, "a corrupted priest" } })
        expect(target).toBe(800)
        search_targets(); expect(target).toBe(800)
      end)
      ataxiaTargetPrio = P
      if not fine then error(why, 0) end
    end)

    it("a nearly dead normal target is finished first; at 26% the spawn goes first; from a spawn there is no way back to it", function()
      for _, affix in ipairs({ "Deathmarked", "Dreambound" }) do
        ripple(affix, { { 101, RAZER } })
        health(101, 25)
        comes(450544, SPAWN[affix])
        expect(target).toBe(101); expect(found_target).toBeTrue(); expect(said("SPAWN FIRST")).toBe(0)
        health(101, 26)
        search_targets()
        expect(target).toBe(450544)
        health(101, 3); clock = clock + 5
        search_targets()
        expect(target).toBe(450544)
      end
    end)

    it("with the target order switched off there is no finishing first; a boss at 25% is finished, his death ends the ripple", function()
      ripple("Deathmarked", { { 101, RAZER } })
      ataxiaBasher.targetPrio = false
      health(101, 20)
      comes(450544, SPAWN.Deathmarked)
      expect(target).toBe(450544)
      ripple("Deathmarked", { { 101, "Chief Inspector Wavel El-Mellon Cloussoi the Third" } })
      target = 101
      health(101, 25)
      comes(450544, SPAWN.Deathmarked)
      expect(target).toBe(101)
    end)

    it("the shield of the denizen that waits does not come with us", function()
      ripple("Deathmarked", { { 101, RAZER } })
      ataxiaBasher.shielded = true
      comes(450544, SPAWN.Deathmarked)
      expect(target).toBe(450544); expect(ataxiaBasher.shielded).toBeFalse()
    end)
  end)

  describe("2026-12-24: Thunderous and Volcanic in the registry, and two more shield breakers", function()
    it("Thunderous: the explorer waits for 90% health, and the line says what LEVI does", function()
      ripple("Thunderous", {})
      expect(said("Affix <cyan>Thunderous<reset>: an armoured Stormshaper is attacked before normal denizens")).toBe(1)
      ataxia.vitals.hpp = 60
      local hold, name = M._spawnHold()
      expect(hold).toBeTrue(); expect(name).toBe("Thunderous")
      ataxia.vitals.hpp = 90
      expect((M._spawnHold())).toBeFalse()
    end)

    it("each affix with a spawn has its short text for the panel; Volcanic has a response", function()
      for name, row in pairs(M.AFFIX_REGISTRY) do
        if row.spawnName then expect(type(M.AFFIX_BRIEF[name])).toBe("table"); expect(M.AFFIX_BRIEF[name][2] ~= nil).toBeTrue() end
      end
      expect(M.AFFIX_BRIEF.Volcanic[1]).toBe("fire burns every 5 s, falls hurt")
      expect(M.AFFIX_REGISTRY.Volcanic.does ~= nil).toBeTrue()
    end)

    -- T142: S._hitRunSlain (009) takes a dead one off the room's count only when nobody uncounted can have come for him.
    it("a kill calls somebody uncounted under each such affix but the nightmare's, and never the kill of a spawn", function()
      for affix in pairs(ROW) do
        ripple(affix, {})
        local got = M.killCallsUncounted("a cowled researcher")
        if got ~= (affix ~= "Dreambound" and affix or nil) then error(affix .. ": " .. tostring(got), 0) end
      end
      ripple(nil, {}); expect(M.killCallsUncounted("a cowled researcher")).toBeNil()
      M.AFFIX_REGISTRY["Impasse"] = { short = "a known affix that calls nobody" }
      local got = M.killCallsUncounted("a cowled researcher")
      M.AFFIX_REGISTRY["Impasse"] = M.AFFIX_REGISTRY["Suffering of Abbadon"]                -- a thornwall or gravehands, no denizen
      local got2 = M.killCallsUncounted("a cowled researcher")
      M.AFFIX_REGISTRY["Impasse"] = nil
      expect(got).toBeNil(); expect(got2).toBeNil()
      M.affixReset(true)                                                                     -- nothing read: after a restart of Mudlet
      local was = M.run
      M.run = { ripple = 60 }; got = M.killCallsUncounted("a cowled researcher")
      M.run = { ripple = 2 }; got2 = M.killCallsUncounted("a cowled researcher")
      M.run = was
      expect(got).toBe("an affix not read yet"); expect(got2).toBeNil()
      ripple("Heretical", {}); expect(M.killCallsUncounted("a corrupted priest")).toBeNil()
    end)
    it("the armoured Stormshaper and the elite assassin break shields, for every player", function()
      expect(ataxiaBasher_breaksShields(STORM)).toBeTrue()
      expect(ataxiaBasher_breaksShields("an elite Quisalis assassin")).toBeTrue()
      expect(ataxiaBasher_breaksShields("a Quisalis assassin")).toBeFalse()
      expect(ataxiaBasher_breaksShields("a corrupted priest")).toBeFalse()
    end)
  end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
