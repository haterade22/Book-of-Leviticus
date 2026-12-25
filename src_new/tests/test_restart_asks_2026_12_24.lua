--- test_restart_asks_2026_12_24.lua -- a hidden affliction alone holds the restart after a tower death: we ask with a DIAGNOSE.
--
-- OURS, the raw wade record of 2026-12-23 (Serpent, v4.7.829): slain 13:43:28.181, reborn .188, "You are confused as to the effects of the venom." .190.
-- LEVI counted one hidden affliction. The explorer and the basher are off after a death, so nobody asked (009 S._hiddenOwner): 300 s at full
-- health, then "the sweep does not start again: not ready in 300 s". It went on by hand 6 min 38 s after the end of the pause.
-- REAL code: basher/001, mnemosyne/009 and 023. The count itself and the answer to a DIAGNOSE: test_hidden_afflictions.lua.

require("mock_mudlet")

local G0 = {}
for k, v in pairs(_G) do G0[k] = v end
local savedContains = table.contains
local function restore()
  for k in pairs(_G) do if G0[k] == nil then _G[k] = nil end end
  for k, v in pairs(G0) do if rawget(_G, k) ~= v then _G[k] = v end end
  table.contains = savedContains
end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"

local ok, err = pcall(function()
  local clock, timers, nextId = 80000, {}, 0
  local sent, rows, said, starts = {}, {}, {}, 0
  local function advance(to)
    while true do
      local first
      for id, t in pairs(timers) do if t.at <= to and (not first or t.at < timers[first].at) then first = id end end
      if not first then break end
      local t = timers[first]
      timers[first] = nil
      clock = math.max(clock, t.at)
      if type(t.fn) == "function" then t.fn() end
    end
    clock = to
  end

  getEpoch = function() return clock end
  tempTimer = function(s, fn) nextId = nextId + 1; timers[nextId] = { at = clock + (tonumber(s) or 0), fn = fn }; return nextId end
  killTimer = function(id) timers[id or 0] = nil end
  send = function(c) sent[#sent + 1] = tostring(c) end
  cecho, raiseEvent, expandAlias, ataxiaEcho = function() end, function() end, function() end, function() end
  leviEcho = function(_, s) said[#said + 1] = tostring(s) end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
  ataxia_decision = function(sys, action, why) rows[#rows + 1] = tostring(sys) .. " " .. tostring(action) .. ": " .. tostring(why) end
  table.contains = function(t, v)
    if type(t) ~= "table" then return false end
    for _, x in pairs(t) do if x == v then return true end end
    return false
  end
  ataxia_boxEcho = function() end
  ataxia_paused = function() return false end
  gmcp = { Room = { Info = { num = 70932 } }, Char = { Status = { class = "Serpent" } } }
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {}, denizensHere = {}, vitals = {} }
  ataxia.mnemosyne = {
    map = { current = 200, rooms = {} }, run = { ripple = 24 }, explore = { on = true },
    _cfg = function() return { swarm = { enabled = true, threshold = 3, returnAt = 85, recoverAt = 95 } } end,
    _scheduleTick = function() end, _exploreEcho = function() end, echo = function() end,
    _denizenCount = function() return 0 end, roomLava = function() return false end,
    exploreOn = function() starts = starts + 1; ataxia.mnemosyne.explore.on = true end,
  }
  ataxiaBasher, ataxiaTemp = { enabled = true, inMnemosyne = true }, {}
  for _, f in ipairs({ "basher/001_Bashing_Functions.lua", "mnemosyne/009_Swarm_Tactics.lua", "mnemosyne/023_After_Death.lua" }) do
    local okF, errF = pcall(dofile, SCR .. f)
    if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
  end
  ataxia_escapeOwnsEq = function() return false end
  local S = ataxia.mnemosyne.swarm

  local function diags()
    local n = 0
    for _, c in ipairs(sent) do if c == "diagnose" then n = n + 1 end end
    return n
  end
  local function told(text) for _, s in ipairs(said) do if s:find(text, 1, true) then return true end end return false end

  -- Slain with the sweep on, reborn 7 ms later with full health; the sweep and the basher are off then (008 M.exploreOnDeath, genrunning/001).
  local BORN = 90000
  local function reborn(affs)
    clock, timers, sent, rows, said, starts = BORN, {}, {}, {}, {}, 0
    ataxiaTemp, ataxiaBasher.enabled, ataxia.afflictions = {}, true, {}
    ataxia.vitals = { hp = 11305, maxhp = 11305, hpp = 100, mp = 7974, maxmp = 7974, bleed = 0, bal = true, eq = true }
    ataxia.settings.mnemAfterDeath, ataxia.settings.mnemAfterDeathPause = nil, nil
    S._diagAt, S.recoverTarget = nil, nil
    ataxia.mnemosyne.explore.on = true
    expect(ataxia_afterDeathWatch("a fungal toad")).toBeTrue()
    ataxia.mnemosyne.explore.on, ataxiaBasher.enabled = false, false
    gmcp.Room.Info.num = 71055
    for k, v in pairs(affs) do ataxia.afflictions[k] = v end
  end
  describe("a hidden affliction alone holds the restart after a tower death", function()
    it("the rebirth of 2026-12-23 13:43:28: one DIAGNOSE within 3 s, and the sweep starts at the end of the pause", function()
      reborn({ unknown = 1 })
      advance(BORN + 3)
      expect(diags()).toBe(1)
      ataxia.afflictions.unknown = nil -- the answer named nothing hidden (022 ataxia_diagnoseAnswer)
      advance(BORN + 118)
      expect(starts).toBe(0)
      advance(BORN + 130)
      expect(starts).toBe(1)
      expect(diags()).toBe(1)
    end)

    it("no answer: it asks again, one per 10 s, and the end names what held it", function()
      reborn({ unknown = 1 })
      advance(BORN + 60)
      expect(diags() >= 5 and diags() <= 6).toBeTrue()
      expect((ataxia_afterDeathWaits() or ""):find("not cured: unknown(1)", 1, true) ~= nil).toBeTrue()
      advance(BORN + 310)
      expect(starts).toBe(0)
      expect(told("the sweep does not start again: not ready in 300 s (not cured: unknown(1))")).toBeTrue()
    end)

    it("an affliction that we know: server-side curing cures it, so no DIAGNOSE; the wait names it", function()
      reborn({ asthma = true, unknown = 1 })
      advance(BORN + 30)
      expect(diags()).toBe(0)
      expect(ataxia_afterDeathWaits():find("not cured: asthma, unknown(1)", 1, true) ~= nil).toBeTrue()
      ataxia.afflictions.asthma = nil
      advance(BORN + 32)
      expect(diags()).toBe(1)
    end)

    it("no equilibrium: it waits for it, and says so once", function()
      reborn({ unknown = 1 })
      ataxia.vitals.eq = false
      advance(BORN + 5)
      expect(diags()).toBe(0)
      local n = 0
      for _, r in ipairs(rows) do if r:find("hold the sweep after the death, but no equilibrium", 1, true) then n = n + 1 end end
      expect(n).toBe(1)
      ataxia.vitals.eq = true
      advance(BORN + 7)
      expect(diags()).toBe(1)
    end)

    it("health under the line is no affliction: the wait says health, and nothing is asked", function()
      reborn({ unknown = 1 })
      ataxia.vitals.hp, ataxia.vitals.hpp = 6000, 53
      ataxia.afflictions.unknown = nil
      advance(BORN + 10)
      expect(diags()).toBe(0)
      expect(ataxia_afterDeathWaits():find("health under the recovery's line, bleeding or mana", 1, true) ~= nil).toBeTrue()
    end)

    it("the recovery's own health line decides, not a fixed 95%: at 92% with `recoverAt` 90 it asks, at 88% not", function()
      local cfg = ataxia.mnemosyne._cfg
      ataxia.mnemosyne._cfg = function() local c = cfg(); c.swarm.recoverAt = 90; return c end
      reborn({ unknown = 1 })
      ataxia.vitals.hp, ataxia.vitals.hpp = 9949, 88
      advance(BORN + 5)
      expect(diags()).toBe(0)
      ataxia.vitals.hp, ataxia.vitals.hpp = 10401, 92
      advance(BORN + 7)
      ataxia.mnemosyne._cfg = cfg
      expect(diags()).toBe(1)
    end)

    it("the target of the recovery that the death ended (85%) counts, as in S._recoverHealed: at 88% it asks", function()
      reborn({ unknown = 1 })
      S.recoverTarget = 85
      ataxia.vitals.hp, ataxia.vitals.hpp = 9949, 88
      advance(BORN + 3)
      S.recoverTarget = nil
      expect(diags()).toBe(1)
    end)

    it("while the bleeding holds us too no answer lets us go: it asks when that hold is over", function()
      local M = ataxia.mnemosyne
      reborn({ unknown = 1 })
      M._bleeding = function() return 900, true, false end
      M._bleedHold = function() return true end
      advance(BORN + 20)
      local during = diags()
      M._bleeding, M._bleedHold = nil, nil
      advance(BORN + 23)
      expect(during).toBe(0)
      expect(diags()).toBe(1)
    end)

    it("two reasons that take turns write one row each, not one for each change", function()
      reborn({ unknown = 1 })
      ataxia_afterDeathCancel()
      rows = {}
      for i = 1, 8 do
        clock = clock + 1
        ataxia.vitals.bal, ataxia.vitals.eq = i % 2 == 0, i % 2 == 1
        S._askHidden("the sweep after the death", 95, true)
      end
      expect(#rows).toBe(2)
      clock = clock + 10
      S._askHidden("the sweep after the death", 95, true)
      expect(#rows).toBe(3)
      expect(diags()).toBe(0)
    end)

    it("played by hand with no restart that waits: still no DIAGNOSE of ours", function()
      reborn({ unknown = 1 })
      ataxia_afterDeathCancel() -- `mnem explore off`
      advance(BORN + 30)
      expect(diags()).toBe(0)
      local asked, why = S._askHidden("going back in", 85)
      expect(asked).toBeFalse()
      expect(why).toBe("played by hand: neither the explorer nor the basher runs in the tower")
    end)
  end)
end)

restore()
if not ok then error(err, 0) end
