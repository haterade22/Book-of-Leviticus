-- test_adaptive_parry_2026_12_18.lua: the parry mode "adaptive" (self_limb_tracking/006), its feed from 002 and 003, the class
-- rows (class_detect/003, generated), the one-shot change of the old default, and the commands that set the mode.
-- The chances are compared with tools/parry_sim.py (our_adaptive); the numbers here come from that function.

require("mock_mudlet")

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local SLT = LEVI .. "ataxia/self_limb_tracking/"
-- Every global as it was: the real 002, 003 and 006 are loaded here, and a later file must not find them.
local keep, realRandom, realContains = {}, math.random, table.contains
for k, v in pairs(_G) do keep[k] = v end

local clock, roll, said, decided, saves

local function fresh(class, spec, mode)
  clock, roll, said, decided, saves = 1000, 0, {}, {}, 0
  ataxia_saveSettings = function(shown) saves = saves + (shown == false and 1 or 100) end
  ataxiaBasher = nil
  getEpoch = function() return clock end
  math.random = function() return roll end
  table.contains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
  target = "Bob"; tAffs = {}; ataxiaWades = nil; ataxiaTemp = {}
  ataxia = { afflictions = {}, parry = "auto", parrying = { limb = "none", shouldparry = "right leg" }, settings = { use = { parry = true } } }
  ataxia_boxEcho = function() end
  ataxiaEcho = function(t) said[#said + 1] = t end
  cecho = function(a, b) said[#said + 1] = b or a end
  affed = function(a) return ataxia.afflictions[a] end
  ataxia_denizenParryObserve, ataxia_denizenParryPredict = nil, nil
  ataxia_decision = function(sys, pick, why) decided[#decided + 1] = sys .. " " .. pick .. " " .. why end
  classDetect = { state = { attackerClass = class, attackerSpec = spec } }
  ataxia_facingClass = function() return class end
  selfLimbDamage = { config = { parryMode = mode } }
  dofile(LEVI .. "levi_scripts/class_detect/003_Threat_Rows.lua")
  dofile(SLT .. "002_Track_The_Damage.lua")
  dofile(SLT .. "003_Parrying.lua")
  dofile(SLT .. "006_Adaptive_Parry.lua")
end

local function landed(limb, pct, blades)
  for _ = 1, blades or 1 do ataxia_raiseLimbDamage(limb, pct or 7.9) end
  clock = clock + 2
end
local function parried(limb)
  ataxia.parrying.limb = limb
  ataxia_parrySuccess(limb)
  clock = clock + 2
end
local function chances(route, swings, current) return (ataxia_parryChances(route, swings, current)) end
local function near(t, want)
  for l, v in pairs(want) do expect(math.abs((t[l] or 0) - v) < 0.0002).toBeTrue() end
  local n, m = 0, 0
  for _ in pairs(t) do n = n + 1 end
  for _ in pairs(want) do m = m + 1 end
  expect(n).toBe(m)
end
local DWC = { "head", "left leg", "right leg" }

describe("the chances equal tools/parry_sim.py our_adaptive", function()
  it("nothing seen: even over the route", function()
    fresh("Runewarden", "DWC")
    near(chances(DWC, {}), { head = 1/3, ["left leg"] = 1/3, ["right leg"] = 1/3 })
  end)
  it("his habit and the nearest break", function()
    fresh("Runewarden", "DWC")
    selfLimbDamage.head.damage, selfLimbDamage.head.lastHit = 47.4, 7.9
    local s = { { limb = "head", out = "hit" }, { limb = "head", out = "hit" }, { limb = "left leg", out = "parried" }, { limb = "head", out = "hit" } }
    -- the limbs he has not hit count 12.5% a hit in 002 and in pvp_scorecard.LimbState
    near(chances(DWC, s), { head = 0.5837, ["left leg"] = 0.3605, ["right leg"] = 0.0559 })
  end)
  it("a limb off the route joins when he aims at it, at half weight", function()
    fresh("Runewarden", "DWC")
    selfLimbDamage.torso.damage, selfLimbDamage.torso.lastHit = 31.6, 7.9
    near(chances(DWC, { { limb = "torso", out = "hit" }, { limb = "torso", out = "hit" } }),
      { head = 0.2037, ["left leg"] = 0.2037, ["right leg"] = 0.2037, torso = 0.3889 })
  end)
  it("two swings running into our parry: stay on that limb", function()
    fresh("Runewarden", "DWC")
    near(chances(DWC, { { limb = "head", out = "hit" }, { limb = "left leg", out = "parried" }, { limb = "left leg", out = "parried" } }),
      { head = 0.0206, ["left leg"] = 0.9777, ["right leg"] = 0.0017 })
  end)
  it("a kill of two limbs, one of them two hits from a break: a draw, not a hold", function()
    fresh("Priest")
    selfLimbDamage["left leg"].damage, selfLimbDamage["left leg"].lastHit = 94.8, 7.9
    selfLimbDamage["right leg"].damage, selfLimbDamage["right leg"].lastHit = 86.9, 7.9
    near(chances({ "left leg", "right leg" }, { { limb = "left leg", out = "hit" } }, "right leg"), { ["left leg"] = 0.653, ["right leg"] = 0.347 })
  end)
  it("a kill of two limbs, both one hit from a break: hold the one we have", function()
    fresh("Priest")
    for _, l in ipairs({ "left leg", "right leg" }) do selfLimbDamage[l].damage, selfLimbDamage[l].lastHit = 94.8, 7.9 end
    near(chances({ "left leg", "right leg" }, { { limb = "left leg", out = "hit" } }, "right leg"), { ["right leg"] = 1 })
  end)
  it("a broken limb is not covered while another is whole", function()
    fresh("Runewarden", "DWC")
    ataxia.afflictions.damagedhead = true
    expect(chances(DWC, {}).head).toBe(nil)
    ataxia.afflictions.damagedleftleg, ataxia.afflictions.damagedrightleg = true, true
    expect(chances(DWC, {}).head ~= nil).toBeTrue()
  end)
end)

describe("adaptive: from his blades to our parry", function()
  it("the class row gives the limbs, the spec's row first", function()
    fresh("Runewarden", "DWC")
    roll = 0; ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("head")
    expect(ataxiaTemp.parryMix.why:find("Runewarden/DWC, the limbs of his kill", 1, true) ~= nil).toBeTrue()
    expect(#decided).toBe(1)
    fresh("Infernal", "DWC")
    roll = 0; ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left arm") -- vivisect needs the four limbs
    fresh("Shikudo")
    roll = 0; ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("head")     -- the lookup Monk/Shikudo
    fresh(nil)
    roll = 0; ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left leg") -- no class: our legs
  end)
  it("a spec of another attacker is not used for this class", function()
    fresh("Infernal", "DWC")
    classDetect.state.attackerClass = "Runewarden"
    ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Infernal")
  end)
  it("one draw per swing, not per prompt", function()
    fresh("Runewarden", "DWC")
    roll = 0; ataxia_parryCheck()
    roll = 0.999; ataxia_parryCheck(); ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("head")
    landed("head"); ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("right leg")
  end)
  it("a break of the limb we parry draws again, once", function()
    fresh("Runewarden", "DWC")
    roll = 0; ataxia_parryCheck()
    ataxia.afflictions.damagedhead = true
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left leg")
    roll = 0.999; ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left leg")
  end)
  it("every limb of his kill broken, then one heals: the parry goes to it at once", function()
    fresh("Bard")
    ataxia.afflictions.damagedhead, ataxia.afflictions.damagedleftarm = true, true
    roll = 0; ataxia_parryCheck(); ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("head")
    expect(#decided).toBe(1)
    ataxia.afflictions.damagedleftarm = nil
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left arm")
  end)
  it("a Tekura of the older player database and the two Bard specs have their limbs", function()
    fresh("Tekura")
    expect(ataxiaThreat.row("Tekura").known).toBeTrue()
    for _, spec in ipairs({ "Woe", "Sagas" }) do
      expect(table.concat(ataxiaThreat.row("Bard", spec).parry, ",")).toBe("head,left arm")
    end
  end)
  it("the blades of one swing are one swing, and one landed blade makes it landed", function()
    fresh("Runewarden", "DWC")
    landed("head", 7.9, 2)
    landed("left leg", 7.9, 2)
    local s = ataxiaTemp.parryMix.swings
    expect(#s).toBe(2)
    ataxia.parrying.limb = "left leg"
    ataxia_parrySuccess("left leg")
    ataxia_raiseLimbDamage("left leg", 7.9)
    expect(#s).toBe(3)
    expect(s[3].out).toBe("hit")
  end)
  it("he hammers one limb through our parry: the parry stays", function()
    fresh("Runewarden", "DWC")
    parried("left leg"); parried("left leg")
    for _, r in ipairs({ 0.1, 0.5, 0.95 }) do
      roll = r; ataxiaTemp.parryMix.stale = true
      ataxia_parryCheck()
      expect(ataxia.parrying.shouldparry).toBe("left leg")
    end
    expect(ataxiaTemp.parryMix.why:find("he keeps hitting left leg into our parry", 1, true) ~= nil).toBeTrue()
  end)
  it("another opponent: the habits of the first one are gone", function()
    fresh("Runewarden", "DWC")
    classDetect.state.attackerName = "Ada"
    parried("left leg"); parried("left leg"); ataxia_parryCheck()
    classDetect.state.attackerName = "Rook"
    landed("head")
    local m = ataxiaTemp.parryMix
    expect(#m.swings).toBe(1)
    roll = 0; ataxia_parryCheck()
    expect(m.why:find("he keeps hitting", 1, true)).toBe(nil)
    classDetect.state.attackerName = nil -- two on us: no name, and the mix goes on
    landed("head")
    expect(#ataxiaTemp.parryMix.swings).toBe(2)
    classDetect.state.attackerName = "ROOK"
    landed("head")
    expect(#ataxiaTemp.parryMix.swings).toBe(3)
  end)
  it("the row of the last draw holds until his next swing; before his first swing a new class draws again", function()
    fresh("Bard")
    roll = 0; ataxia_parryCheck()
    ataxia_facingClass = function() return "Runewarden" end
    ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Runewarden")
    landed("head"); ataxia_parryCheck()
    local n = #decided
    ataxia_facingClass = function() return "Priest" end
    roll = 0.999; ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Runewarden")
    expect(#decided).toBe(n)
    landed("head"); ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Priest")
    ataxia_facingClass = function() return "Serpent" end -- no kill limb on file: the known row stays
    landed("head"); ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Priest")
    ataxia_facingClass = function() return nil end
    landed("head"); ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Priest")
  end)
  it("it keeps his newest 40 swings", function()
    fresh("Runewarden", "DWC")
    for i = 1, 45 do landed(i == 5 and "torso" or "head") end
    expect(#ataxiaTemp.parryMix.swings).toBe(40)
    expect(ataxiaTemp.parryMix.swings[1].limb).toBe("head")
  end)
  it("a denizen is our target and no player hits us: the old rule, no draw", function()
    fresh(nil)
    target = "123456"
    ataxia.parrying.limb = "left leg"
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left leg")
    expect(ataxiaTemp.parryMix).toBe(nil)
    ataxia_facingClass = function() return "Bard" end -- a player hits us there
    ataxia_parryCheck()
    expect(ataxiaTemp.parryMix.key).toBe("Bard")
  end)
  it("60 s with no swing: the next one opens a new fight", function()
    fresh("Runewarden", "DWC")
    landed("torso"); landed("torso")
    clock = clock + 61
    landed("head")
    expect(#ataxiaTemp.parryMix.swings).toBe(1)
  end)
  it("the last fight does not open the next one: 60 s or a reset of the limbs, before his first swing", function()
    for _, how in ipairs({ "time", "reset" }) do
      fresh("Runewarden", "DWC")
      parried("left leg"); parried("left leg"); ataxia_parryCheck()
      if how == "time" then clock = clock + 61 else ataxia_clearAllLimbDamage() end
      roll = 0; ataxia_parryCheck()
      expect(ataxia.parrying.shouldparry).toBe("head")
      expect(ataxiaTemp.parryMix.why:find("he keeps hitting", 1, true)).toBe(nil)
    end
  end)
  it("bashing: the PvE rule decides and no swing is recorded", function()
    fresh("Runewarden", "DWC")
    ataxia_bashingParryOn()
    landed("torso", 7.9, 2)
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("torso")
    expect(ataxiaTemp.parryMix).toBe(nil)
    ataxia_bashingParryOff()
    expect(selfLimbDamage.config.parryMode).toBe("adaptive")
  end)
  it("a pll while the basher runs ends at the next start of the basher", function()
    fresh("Runewarden", "DWC")
    ataxia_bashingParryOn()
    ataxia.parry = "manual"
    ataxia_bashingParryOn()
    expect(ataxia.parry).toBe("bashing")
    expect(selfLimbDamage.config.parryModeSaved).toBe("adaptive")
  end)
  it("the PvP parry line of the game feeds it (trigger 027)", function()
    fresh("Runewarden", "DWC")
    selectString, setBold, fg, deselect, resetFormat = function() end, function() end, function() end, function() end, function() end
    ataxia.parrying.limb = "head"
    matches = { "You parry the attack with a deft manoeuvre." }
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/highlighting/027_Parry_Success.lua")
    expect(ataxiaTemp.parryMix.swings[1].limb).toBe("head")
    expect(ataxiaTemp.parryMix.swings[1].out).toBe("parried")
  end)
end)

describe("the mode: default, one-shot change, commands", function()
  it("a new install has adaptive; a saved stand becomes adaptive once; another choice stays", function()
    fresh("Runewarden")
    expect(selfLimbDamage.config.parryMode).toBe("adaptive")
    expect(selfLimbDamage.config.parryAdaptive).toBeTrue()
    local old = { parryMode = "stand", parryModeSaved = "stand" }
    ataxia_parryMigrate(old)
    expect(old.parryMode).toBe("adaptive"); expect(old.parryModeSaved).toBe("adaptive")
    old.parryMode = "stand"                      -- his choice after the change
    ataxia_parryMigrate(old)
    expect(old.parryMode).toBe("stand")
    local auto = { parryMode = "defend" }
    ataxia_parryMigrate(auto)
    expect(auto.parryMode).toBe("defend")
  end)
  local function alias(path, arg)
    matches = { "", arg }
    dofile("src_new/aliases/levi_ataxia/for_levi/levi_062424/" .. path)
  end
  it("slc parry stand goes back to the old rule, and slc shows the limb and the reason", function()
    fresh("Runewarden", "DWC")
    ataxia_parryCheck()
    ataxia_showSelfLimbStatus()
    local text = table.concat(said, "|")
    expect(text:find("head now (head 33%, left leg 33%, right leg 33%). Runewarden/DWC", 1, true) ~= nil).toBeTrue()
    alias("slc/005_SLC_Toggle.lua", "parry stand")
    expect(selfLimbDamage.config.parryMode).toBe("stand")
    expect(saves).toBe(1)
    ataxia.parry = "manual"; said = {}; ataxia_showSelfLimbStatus()
    expect(table.concat(said, "|"):find("stand (manual for now)", 1, true) ~= nil).toBeTrue()
    alias("slc/005_SLC_Toggle.lua", "parry nonsense")
    expect(selfLimbDamage.config.parryMode).toBe("stand")
  end)
  it("parryy sets the mode that runs; auto is the automatic parry; manual is for the session", function()
    fresh("Runewarden", "DWC")
    alias("combat_aliases/005_Set_Parry_Mode.lua", "defend")
    expect(selfLimbDamage.config.parryMode).toBe("defend")
    expect(saves).toBe(1)
    alias("combat_aliases/005_Set_Parry_Mode.lua", "nonsense")
    expect(saves).toBe(1)
    alias("combat_aliases/005_Set_Parry_Mode.lua", "manual")
    expect(ataxia.parry).toBe("manual"); expect(selfLimbDamage.config.parryMode).toBe("defend")
    alias("combat_aliases/005_Set_Parry_Mode.lua", "auto")
    expect(selfLimbDamage.config.parryMode).toBe("adaptive"); expect(ataxia.parry ~= "manual").toBeTrue()
  end)
  it("a mode set while the basher runs waits for its end", function()
    fresh("Runewarden", "DWC", "stand")
    ataxiaBasher = { enabled = true }
    ataxia_bashingParryOn()
    ataxia.parry = "manual"
    alias("combat_aliases/005_Set_Parry_Mode.lua", "auto")
    expect(selfLimbDamage.config.parryMode).toBe("bashing"); expect(ataxia.parry).toBe("bashing")
    expect(said[#said]).toBe("Parrying method switched to adaptive, when the basher stops.")
    alias("slc/005_SLC_Toggle.lua", "parry bashing")
    expect(selfLimbDamage.config.parryModeSaved).toBe("adaptive")
    ataxiaBasher.enabled = false
    ataxia_bashingParryOff()
    expect(selfLimbDamage.config.parryMode).toBe("adaptive"); expect(ataxia.parry).toBe("adaptive")
    alias("slc/005_SLC_Toggle.lua", "parry bashing") -- by hand, with no basher: the next choice ends it at once
    alias("slc/005_SLC_Toggle.lua", "parry stand")
    expect(selfLimbDamage.config.parryMode).toBe("stand")
  end)
  it("auto reads the class row: a class with a known kill limb follows his focus", function()
    fresh("Druid", nil, "auto")
    selfLimbDamage.hitHistory = { "left arm", "right arm", "left arm" }
    roll = 1
    math.random = function(n) return n and 1 or 0 end
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left arm")
    fresh("Serpent", nil, "auto")
    selfLimbDamage.hitHistory = { "left arm", "right arm", "left arm" }
    math.random = function(n) return n and 1 or 0 end
    ataxia_parryCheck()
    expect(ataxia.parrying.shouldparry).toBe("left leg")
  end)
end)

describe("teardown", function()
  it("restores the globals", function()
    if selfLimbDamage.triggerId then killTrigger(selfLimbDamage.triggerId) end
    local now = {}
    for k in pairs(_G) do now[#now + 1] = k end
    for _, k in ipairs(now) do _G[k] = keep[k] end
    for k, v in pairs(keep) do _G[k] = v end
    math.random, table.contains = realRandom, realContains
    expect(math.random == realRandom).toBeTrue()
  end)
end)
