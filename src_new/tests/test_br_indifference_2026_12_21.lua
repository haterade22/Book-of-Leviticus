--- test_br_indifference_2026_12_21.lua -- the game's "freerage" defence, and no battlerage under indifference.
---
--- Our wade of 2026-12-21: a Rage-Fuelled charge is booked as spent at the send, so a stun or a blade on cooldown lost
--- it, while the game's defence `freerage` still stood; and 17 REAPs went into "You feel so indifferent to the rages of
--- battle that you cannot use that ability." (the Apathetic ripple).

require("mock_mudlet")

local G = { "ataxia", "ataxiaBasher", "ataxiaTemp", "battleRage_Timers", "stormhammerTargets", "gmcp", "target",
  "getEpoch", "ataxiaBasher_validTargets", "ataxiaEcho", "bashConsoleEcho", "ataxiaBasher_infoHp", "line", "matches",
  "ataxiaBasher_areaHeld", "ataxiaBasher_dsSetAff" }
local saved = {}
for _, k in ipairs(G) do saved[k] = rawget(_G, k) end

local now = 1000
ataxia = { settings = { separator = ";" }, vitals = { rage = 100 }, afflictions = {}, defences = {} }
ataxiaBasher = { enabled = true, battlerage = {} }
ataxiaTemp, battleRage_Timers, stormhammerTargets = {}, {}, {}
gmcp = { Char = { Status = { class = "Serpent", level = "99 " }, Vitals = {} }, Room = { Info = { area = "" } },
  IRE = { Target = { Info = {} } } }
target = 1
getEpoch = function() return now end
ataxiaEcho, bashConsoleEcho = function() end, function() end

local B = "src_new/scripts/levi_ataxia/levi/ataxia/basher/"
dofile(B .. "001_Bashing_Functions.lua")
dofile(B .. "002_Class_Bashing.lua")
dofile(B .. "011_Battlerage_Ready_Lines.lua")
local areaHeld = ataxiaBasher_areaHeld

local function reset(class)
  now = now + 1000
  gmcp.Char.Status.class = class or "Serpent"
  ataxia.vitals.rage, ataxia.afflictions, ataxia.defences = 100, {}, {}
  ataxiaTemp, battleRage_Timers, stormhammerTargets, target = {}, {}, {}, 1
  ataxiaBasher.enabled, ataxiaBasher.shielded = true, false
  ataxiaBasher.cullingBlade, ataxiaBasher.floorCulling, ataxiaBasher.rageraze = false, nil, nil
  ataxiaBasher.rageFloor, ataxiaBasher.rageConserveThreshold = nil, nil
  ataxiaBasher.battlerage = {
    Serpent = { small = "thrash 1", large = "throatrip 1", raze = "excoriate 1", special = "obliviate 1" },
    Bard = { small = "moulinet 1", large = "howlslash 1", special = "play trill at 1" },
    Magi = { small = "cast windlash at 1", large = "cast squeeze 1", special = "cast dilation at 1", specialafflict = "cast stormbolt at 1" },
    Jester = { raze = "jesterraze 1" },
    ["Fire Elemental"] = { small = "s 1", large = "l 1", raze = "ragerazecmd 1", special = "x 1" },
  }
  ataxiaBasher_validTargets = function() return 1 end
  ataxiaBasher_infoHp = function() return 100 end
  ataxiaBasher.inMnemosyne, ataxiaBasher_areaHeld = false, areaHeld
end

local function trigger(file)
  local f = assert(io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/" .. file)); local src = f:read("*a"); f:close()
  assert(loadstring((src:match("%]%]%-%-(.*)$"))))()
end

describe("the freerage defence restores a lost Rage-Fuelled charge", function()
  it("a charge spent on a send that never fired is free again after 2 s", function()
    reset(); ataxiaTemp.brFreeCharge, ataxia.defences.freerage = true, true
    ataxiaBasher_brSent()
    now = now + 1.9
    expect(ataxiaBasher_brFree()).toBeFalse() -- the cast may still be landing
    now = now + 0.2
    expect(ataxiaBasher_brFree()).toBeTrue()
    expect(ataxiaBasher_rageAfford(0, 36)).toBeTrue()
  end)

  it("no defence: the charge stays spent", function()
    reset(); ataxiaTemp.brFreeCharge = true
    ataxiaBasher_brSent()
    now = now + 5
    expect(ataxiaBasher_brFree()).toBeFalse()
  end)

  it("a send on the defence alone is stamped too, so no second free pick follows at once", function()
    reset(); ataxia.defences.freerage = true
    expect(ataxiaBasher_brFree()).toBeTrue()
    ataxiaBasher_brSent()
    expect(ataxiaBasher_brFree()).toBeFalse()
  end)
end)

-- A review of 2026-12-21: with the defence standing the charge comes back every 2 s, so a free pick that the next
-- rebuild (0.3 s later) replaces is lost again and again, each time with one more cooldown stamped as used.
describe("a free pick stays in the round until it fires", function()
  local function magi()
    reset("Magi"); ataxia.vitals.rage, ataxiaBasher.inMnemosyne = 10, true
    ataxiaTemp.brFreeCharge, ataxia.defences.freerage = true, true
  end
  local DIL = "cast dilation at 1;"

  it("Magi: every rebuild sends the same command, and only one ability is stamped", function()
    magi()
    for _ = 1, 9 do
      expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
      now = now + 0.3
    end
    expect(ataxiaTemp.magiStormboltReadyAt).toBe(nil)
    now = now + 0.4 -- 3.1 s: it did not fire; the charge goes to the next ability
    expect(ataxiaBasher_assembleBattlerage()).toBe("cast stormbolt at 1;")
  end)

  it("the game removes the defence: it fired, so it is not sent again", function()
    magi(); ataxiaBasher_assembleBattlerage()
    now = now + 1.2; ataxia.defences.freerage = nil
    expect(ataxiaBasher_assembleBattlerage()).toBe("")
  end)

  it("a battlerage fire line, the refusal line, a new target and indifference each end it", function()
    for _, stop in ipairs({
      function() ataxiaBasher_brFired() end,
      function() trigger("329_Battlerage_Global_Cooldown.lua") end,
      function() target = 2 end,
      function() ataxia.afflictions.indifference = true end,
    }) do
      magi(); expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
      now = now + 0.3; stop()
      expect(ataxiaBasher_assembleBattlerage()).toBe("")
      target = 1
    end
  end)

  it("a held REAP is dropped when the blade may not hit the room", function()
    reset(); ataxia.vitals.rage, ataxiaBasher.cullingBlade, ataxiaTemp.brFreeCharge = 0, true, true
    expect(ataxiaBasher_assembleBattlerage()).toBe("reap 1;")
    now = now + 0.3
    expect(ataxiaBasher_assembleBattlerage()).toBe("reap 1;")
    ataxiaBasher_areaHeld = function() return true end
    expect(ataxiaBasher_assembleBattlerage()).toBe("")
  end)

  it("a second Rage-Fuelled line during the hold is the same charge: no false free cast after it fired", function()
    magi(); expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
    now = now + 0.3; ataxiaTemp.brFreeCharge = true
    expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
    now = now + 1; ataxia.defences.freerage = nil -- it fired; Dilation has no fire line that we read
    expect(ataxiaBasher_assembleBattlerage()).toBe("")
  end)

  it("another class ends it", function()
    magi(); expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
    now = now + 0.3; gmcp.Char.Status.class = "Serpent"
    expect(ataxiaBasher_assembleBattlerage():find("dilation", 1, true)).toBe(nil)
  end)

  it("a pick at a second denizen ends when that one is gone; the target's own pick does not ask", function()
    for _, r in ipairs({ { "Black Dragon", "dragonfear" }, { "Shaman", "invoke korkma" } }) do
      for _, key in ipairs({ 3, "3" }) do
        reset(r[1]); ataxia.vitals.rage, ataxiaTemp.brFreeCharge, ataxia.defences.freerage = 0, true, true
        ataxiaBasher.battlerage[r[1]] = {}
        ataxiaBasher_validTargets = function() return 3 end
        stormhammerTargets, ataxia.denizensHere = { "1", "2", "3" }, { [1] = "a", [2] = "b", [key] = "c" }
        local first = ataxiaBasher_assembleBattlerage()
        expect(first:find(r[2] .. " 3", 1, true) ~= nil).toBeTrue()
        now = now + 0.3
        expect(ataxiaBasher_assembleBattlerage()).toBe(first)
        ataxia.denizensHere[key] = nil; stormhammerTargets = { "1", "2" }
        ataxiaBasher_validTargets = function() return 2 end
        now = now + 0.3
        expect(ataxiaBasher_assembleBattlerage()).toBe("")
      end
    end
    magi(); ataxia.denizensHere = {}
    expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
    now = now + 0.3
    expect(ataxiaBasher_assembleBattlerage()).toBe(DIL)
    ataxia.denizensHere = nil
  end)

  it("a pick that we pay for is not held", function()
    reset("Magi"); ataxia.vitals.rage = 100
    expect(ataxiaBasher_assembleBattlerage() ~= "").toBeTrue()
    expect(ataxiaTemp.brFreePick).toBe(nil)
  end)
end)

describe("Bard: charm has a cooldown of its own", function()
  local function bard(rage)
    reset("Bard"); ataxia.vitals.rage = rage
    ataxiaBasher_validTargets = function() return 2 end
    stormhammerTargets = { 1, 2 }
  end
  local CHARM = "play charm at 2;"

  it("a charm that the game refuses takes one try of the free charge, not every one", function()
    bard(10); ataxia.defences.freerage = true
    local charms, others = 0, 0
    local last
    for _ = 1, 50 do -- 15 s; the defence stands because nothing fires
      local cmd = ataxiaBasher_assembleBattlerage()
      if cmd ~= last then
        if cmd == CHARM then charms = charms + 1 elseif cmd ~= "" then others = others + 1 end
      end
      last = cmd; now = now + 0.3
    end
    expect(charms).toBe(1)
    expect(others > 0).toBeTrue()
  end)

  it("a held charm is dropped while we stand behind the target with the doubled bonus", function()
    bard(10); ataxia.defences.freerage = true
    expect(ataxiaBasher_assembleBattlerage()).toBe(CHARM)
    local real = ataxiaBasher_bardDoubledBack
    ataxiaBasher_bardDoubledBack = function() return true end
    now = now + 0.3
    local cmd = ataxiaBasher_assembleBattlerage()
    ataxiaBasher_bardDoubledBack = real
    expect(cmd:find("play", 1, true)).toBe(nil)
  end)

  it("a paid charm stays in the round while it waits for the balance, then yields for 43 s", function()
    bard(60)
    expect(ataxiaBasher_bardBattlerage(";")).toBe(CHARM)
    now = now + 2.4
    expect(ataxiaBasher_bardBattlerage(";")).toBe(CHARM)
    now = now + 0.7
    expect(ataxiaBasher_bardBattlerage(";")).toBe("play trill at 1;")
    now = now + 39
    expect(ataxiaBasher_bardBattlerage(";")).toBe("play trill at 1;")
    now = now + 1
    expect(ataxiaBasher_bardBattlerage(";")).toBe(CHARM)
  end)

  it("the charm line ends the wait, and the ready line ends the cooldown", function()
    bard(60)
    expect(ataxiaBasher_bardBattlerage(";")).toBe(CHARM)
    ataxiaBasher_dsSetAff = function() end -- basher/008, not loaded here
    now = now + 1; trigger("denizen_attacks_misc_lines/011_Denizen_Charm_Applied.lua")
    expect(ataxiaBasher_bardBattlerage(";")).toBe("play trill at 1;")
    now = now + 20; ataxiaBasher_brReady("Charm")
    expect(ataxiaBasher_bardBattlerage(";")).toBe(CHARM)
  end)
end)

describe("indifference: no battlerage is sent", function()
  it("the shared path and the culling blade send nothing, also with a free charge; gone, they send again", function()
    reset(); ataxia.afflictions.indifference, ataxia.defences.freerage = true, true
    ataxiaTemp.brFreeCharge, ataxiaBasher.cullingBlade = true, true
    expect(ataxiaBasher_assembleBattlerage()).toBe("")
    expect(ataxiaBasher_cullAfford(100, 36)).toBeFalse()
    expect(ataxiaTemp.brFreeCharge).toBeTrue() -- not spent
    ataxia.afflictions.indifference = nil
    expect(ataxiaBasher_assembleBattlerage()).toBe("reap 1;")
  end)

  it("Runewarden: a held BULWARK is not replayed, and its cooldown is not counted as used", function()
    reset("Runewarden")
    expect(ataxiaBasher_rwBattlerage(";")).toBe("bulwark;")
    now = now + 1
    ataxia.afflictions.indifference = true
    expect(ataxiaBasher_rwBattlerage(";")).toBe("")
    now = now + 30
    ataxia.afflictions.indifference = nil
    expect(ataxiaBasher_rwBattlerage(";")).toBe("bulwark;")
  end)

  it("Runewarden: a confirmed BULWARK keeps its cooldown through indifference", function()
    reset("Runewarden")
    ataxiaBasher_rwBattlerage(";")
    ataxiaBasher_rwConfirm("bulwark")
    ataxia.afflictions.indifference = true
    ataxiaBasher_rwBattlerage(";")
    ataxia.afflictions.indifference = nil
    now = now + 5
    expect(ataxiaBasher_rwBattlerage(";") ~= "bulwark;").toBeTrue()
  end)

  for _, r in ipairs({
    { "Golden Dragon", "ataxiaBasher_goldenDragonBattlerage" },
    { "Depthswalker", "ataxiaBasher_dwBattlerage" },
    { "Psion", "ataxiaBasher_psionBattlerage" },
  }) do
    it(r[1] .. ": the held pick is not replayed", function()
      reset(r[1])
      expect(_G[r[2]](";") ~= "").toBeTrue()
      now = now + 1
      ataxia.afflictions.indifference = true
      expect(_G[r[2]](";")).toBe("")
      ataxia.afflictions.indifference = nil
      expect(_G[r[2]](";") ~= "").toBeTrue()
    end)
  end

  -- No fire line of these is read, so a pick still held may have fired: its cooldown stays counted.
  for _, r in ipairs({
    { "Psion", "ataxiaBasher_psionBattlerage", "psi devastate 1;" },
    { "Golden Dragon", "ataxiaBasher_goldenDragonBattlerage", "psiblast 1;", "gdragonBrAt", { "deaden", "psidaze" } },
    { "Depthswalker", "ataxiaBasher_dwBattlerage", "shadow lash 1;", "dwBrAt", { "curse" } },
  }) do
    it(r[1] .. ": an ability with no fire line keeps its cooldown through indifference", function()
      reset(r[1])
      if r[4] then ataxiaTemp[r[4]] = {}; for _, k in ipairs(r[5]) do ataxiaTemp[r[4]][k] = now end end
      expect(_G[r[2]](";")).toBe(r[3])
      now = now + 1.5; ataxia.afflictions.indifference = true
      expect(_G[r[2]](";")).toBe("")
      now = now + 3; ataxia.afflictions.indifference = nil
      local cmd = _G[r[2]](";")
      expect(cmd ~= "" and cmd ~= r[3]).toBeTrue()
    end)
  end

  it("the rage raze is not used on a shield", function()
    reset("Fire Elemental"); ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    expect(ataxiaBasher_fEleBashing():find("ragerazecmd", 1, true) ~= nil).toBeTrue()
    ataxia.afflictions.indifference = true
    local cmd = ataxiaBasher_fEleBashing()
    expect(cmd:find("ragerazecmd", 1, true)).toBe(nil)
    expect(cmd:find("manifest superheat", 1, true) ~= nil).toBeTrue()
  end)

  it("the Jester's fallback does not send it either", function()
    reset("Jester"); ataxiaBasher.shielded = true -- no joke here: the fallback branch
    local joke = ataxiaBasher_jesterBadjoke
    ataxiaBasher_jesterBadjoke = function() return "" end
    local with = ataxiaBasher_jesterBashing()
    ataxia.afflictions.indifference = true
    local without = ataxiaBasher_jesterBashing()
    ataxiaBasher_jesterBadjoke = joke
    expect(with:find("jesterraze", 1, true) ~= nil).toBeTrue()
    expect(without:find("jesterraze", 1, true)).toBe(nil)
  end)
end)

for _, k in ipairs(G) do rawset(_G, k, saved[k]) end
