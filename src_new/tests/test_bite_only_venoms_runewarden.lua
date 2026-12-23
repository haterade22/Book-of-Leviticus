-- test_bite_only_venoms_runewarden.lua -- the Runewarden group lock (dwc/003) never envenoms a weapon with a class
-- blocker's WORD that is no weapon venom. getLockingAffliction(target) answers "haemophilia" for a Magi or Sylvan (only
-- notechis gives it, and it "can not be used to envenom a weapon", kb/raw/abadmin/venom_notechis_1299.txt) and
-- "confusion" for a Psion (no venom gives it). Both went to ENVENOM as the venom's name. The Serpent's half of the same
-- fault is in test_serpent_spar_fixes.lua ("a bite-only venom never rides a weapon").
-- Break-back: restore `return venomToAff[result] or "weariness", result` for every word (drop the NO_WEAPON_BLOCKER
-- line) and the Magi, Sylvan and Psion cases fail. The word itself is no venom either (the review of 2026-12-18): the
-- weariness word went to ENVENOM as "weariness" (the venom is vernalius), "plague" as "plague" (voyria), "stupid" and
-- "reckless" the same: break-back, return `result` as the venom again (LOCK_VENOM removed). Every global this file changes
-- is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local oldContains = table.contains

local ok, err = pcall(function()
  local ROOT = "src_new/scripts/levi_ataxia/levi/"
  local word
  local function reset(w, held)
    word = w
    target = "Bob"
    ataxia = { settings = { separator = ";" }, vitals = {}, playersHere = { "Bob" }, afflictions = {} }
    ataxiaTemp, tAffs = {}, {}
    for _, a in ipairs(held or {}) do tAffs[a] = true end
    affConfigV3, haveAffV3 = nil, nil
    -- The game's own function: the AFFLICTION for ("name"), the curse word for anything else (_groups.yaml, Offensive Things).
    local NAME = { plague = "voyria", stupid = "stupidity", reckless = "recklessness", paralyse = "paralysis" }
    getLockingAffliction = function(kind) if kind == "name" then return NAME[word] or word end return word end
    runeGroupLock = nil
    dofile(ROOT .. "levi_scripts/dwc/003_Runewarden_Group_Lock.lua")
    table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  end
  local CORE = { "asthma", "slickness", "anorexia", "paralysis" }
  local NOT_VENOM = { haemophilia = true, confusion = true, notechis = true, camus = true, sumac = true,
                      weariness = true, plague = true, stupid = true, reckless = true, paralyse = true }

  describe("Runewarden group lock: a blocker no weapon venom gives", function()
    for _, c in ipairs({ { "Magi", "haemophilia" }, { "Sylvan", "haemophilia" }, { "Psion", "confusion" } }) do
      it(c[1] .. ": the class venom is nil, the affliction is kept", function()
        reset(c[2], CORE)
        local aff, venom = runeGroupLock.getClassLockAff()
        expect(aff).toBe(c[2])
        expect(venom).toBeNil()
      end)

      it(c[1] .. ": no DSL pair and no RSL venom names a non-weapon venom, at every stage", function()
        for _, held in ipairs({ {}, { "asthma" }, CORE, { "asthma", "slickness", "anorexia", "paralysis", "voyria" } }) do
          reset(c[2], held)
          local v1, v2 = runeGroupLock.selectVenoms()
          expect(v1 ~= nil and not NOT_VENOM[v1]).toBeTrue()
          expect(v2 ~= nil and not NOT_VENOM[v2]).toBeTrue()
          local r = runeGroupLock.selectRSLVenom()
          expect(r ~= nil and not NOT_VENOM[r]).toBeTrue()
        end
      end)
    end

    it("the core held: voyria first, asthma reinforced on the second venom", function()
      reset("haemophilia", CORE)
      local v1, v2 = runeGroupLock.selectVenoms()
      expect(v1).toBe("voyria"); expect(v2).toBe("kalmia")
    end)

    it("a blocker a weapon venom gives still goes out: Occultist paralysis, a weariness class", function()
      reset("weariness", CORE)
      local aff, venom = runeGroupLock.getClassLockAff()
      expect(aff).toBe("weariness"); expect(venom).toBe("vernalius")
      local v1, v2 = runeGroupLock.selectVenoms()
      expect(v1).toBe("voyria"); expect(v2).toBe("vernalius")
    end)

    it("the venom is the class's venom, never the curse word: the string that goes out", function()
      local want = { weariness = { "weariness", "vernalius" }, plague = { "voyria", "voyria" }, stupid = { "stupidity", "aconite" },
                     reckless = { "recklessness", "eurypteria" }, paralyse = { "paralysis", "curare" } }
      for w, row in pairs(want) do
        reset(w, CORE)
        local aff, venom = runeGroupLock.getClassLockAff()
        expect(aff).toBe(row[1]); expect(venom).toBe(row[2])
        for _, held in ipairs({ CORE, { "asthma", "slickness", "anorexia", "paralysis", "voyria" } }) do
          reset(w, held)
          local v1, v2 = runeGroupLock.selectVenoms()
          expect(NOT_VENOM[v1] == nil and NOT_VENOM[v2] == nil).toBeTrue()
          expect(v1 ~= v2).toBeTrue()
        end
      end
      -- A target who is not in the database: until v4.7.747 _groups.yaml answered "paralyse" for ("name") too; the map stays a guard.
      reset("paralyse", CORE)
      getLockingAffliction = function() return "paralyse" end
      local aff, venom = runeGroupLock.getClassLockAff()
      expect(aff).toBe("paralysis"); expect(venom).toBe("curare")
      reset("weariness", CORE)
      local sent
      knightSendAttack = function(atk) sent = atk end
      cecho = function() end
      runeGroupLockAttack()
      expect(sent:find(";dsl Bob voyria vernalius;", 1, true) ~= nil).toBeTrue()
    end)
  end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = oldContains
if not ok then error("test_bite_only_venoms_runewarden.lua stopped early: " .. tostring(err)) end
