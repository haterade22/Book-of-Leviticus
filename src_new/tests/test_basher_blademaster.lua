--- test_basher_blademaster.lua — Blademaster bashing attack assembly
-- Verifies ataxiaBasher_blademasterBashing() swaps drawslash -> multislash while the
-- White Heaven's Shattered Star boon (bmShatteredStar) is active, and falls back to
-- drawslash otherwise. Loads the real basher/002_Class_Bashing.lua (function defs only).

require("mock_mudlet")
dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua") -- 002 calls it; before our own stubs

-- Globals the class-bashing file reads at call time.
target = "manticore"
ataxia = { settings = { separator = ";" }, vitals = { rage = 0 } }
ataxiaBasher = {
  shielded = false,
  rageraze = false,
  battlerage = { Blademaster = { raze = "raze " .. target } },
}
-- Battlerage assembly is exercised in test_basher_battlerage; stub to empty so we test
-- only the melee verb selection here.
function ataxiaBasher_assembleBattlerage() return "" end

dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/005_Tower_Boons.lua") -- the one boon gate
local file = "src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua"
local ok, err = pcall(dofile, file)
if not ok then error("Failed to load class-bashing file: " .. tostring(err)) end

local function has(cmd, needle) return cmd:find(needle, 1, true) ~= nil end

-- THE INFUSION IS A COMMAND OF ITS OWN AGAIN (v4.7.857): the game's queue drops the word `infuselightning` out of an attack that waits for balance.
-- Pass the element when the round should carry one, nil when it should not.
local function attack(verb, el)
  return (el and ("infuse " .. el .. ";") or "") .. verb .. " " .. target .. " sternum"
end
-- MULTISLASH takes the target and nothing else (2026-12-24, ABADMIN 251).
local MULTI = "infuse lightning;multislash " .. target
local function empty() ataxiaTemp = {} end -- the blade holds no charge

describe("ataxiaBasher_blademasterBashing — Shattered Star (multislash) boon", function()
  it("uses drawslash <t> sternum when the boon is OFF", function()
    empty()
    bmShatteredStar = false
    ataxiaBasher.shielded = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, attack("drawslash", "lightning"))).toBeTrue()
    expect(has(cmd, "multislash")).toBeFalse()
  end)

  it("swaps to multislash <t>, with no body part, when the boon is ON", function()
    empty()
    bmShatteredStar = true
    ataxiaBasher.shielded = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, MULTI)).toBeTrue()
    expect(has(cmd, "drawslash")).toBeFalse()
  end)

  it("keeps the infuse in the chain with multislash", function()
    empty()
    bmShatteredStar = true
    ataxiaBasher.shielded = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, MULTI)).toBeTrue()
  end)

  it("still swaps to multislash on the rageraze+shielded path", function()
    empty()
    bmShatteredStar = true
    ataxiaBasher.shielded = true
    ataxiaBasher.rageraze = true
    ataxia.vitals.rage = 20 -- >= 17 so the rageraze branch is taken
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, MULTI)).toBeTrue()
    expect(has(cmd, "drawslash")).toBeFalse()
  end)

  it("uses drawslash on the rageraze+shielded path when the boon is OFF", function()
    empty()
    bmShatteredStar = false
    ataxiaBasher.shielded = true
    ataxiaBasher.rageraze = true
    ataxia.vitals.rage = 20
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, attack("drawslash", "lightning"))).toBeTrue()
    expect(has(cmd, "multislash")).toBeFalse()
  end)

  it("does not inject a melee verb on the plain shielded raze path", function()
    bmShatteredStar = true
    ataxiaBasher.shielded = true
    ataxiaBasher.rageraze = false -- this branch is "raze <t> ; <battlerage>" only
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "multislash")).toBeFalse()
    expect(has(cmd, "drawslash")).toBeFalse()
  end)
end)

describe("ataxiaBasher_blademasterBashing — Bladed Reflexes (shin augment) boon", function()
  local function reset(shin)
    bmShatteredStar = false
    bmBladedReflexes = true
    ataxiaBasher.shielded = false
    ataxiaBasher.rageraze = false
    ataxiaTemp = {}
    ataxia.defences = {}
    -- Inject through the REAL accessor (the test_bm_infuse idiom). This used to set
    -- ataxia.vitals.class, which reached shin via a fallback branch PRODUCTION NEVER RAN --
    -- getShin returns 0 not nil, and 0 is truthy, so the `or` never fired. These tests were the
    -- only consumer of that dead branch (v4.7.269).
    blademaster = { getShin = function() return shin end }
  end

  it("prepends the configurable augment spend with the boon on and enough shin", function()
    reset(20)
    local cmd = ataxiaBasher_blademasterBashing()
    -- Default spend is 20, not 3: ONE SHIN IS ONE SECOND of the augment (user-confirmed), so the
    -- old default bought three seconds of a 20% damage reduction.
    expect(has(cmd, "shin augment 20")).toBeTrue()
    expect(cmd:find("shin augment 20", 1, true)).toBe(1) -- augment leads the chain
    expect(has(cmd, attack("drawslash", "lightning"))).toBeTrue() -- attack intact
    reset(5)
    ataxiaBasher.bmAugmentAmount = 5
    local cmd2 = ataxiaBasher_blademasterBashing()
    expect(has(cmd2, "shin augment 5")).toBeTrue()
    ataxiaBasher.bmAugmentAmount = nil
  end)

  it("does NOT augment below the spend amount (augment needs the shin)", function()
    reset(2) -- below the default spend of 3
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)

  it("does NOT augment while the bodyaugment defence is already up", function()
    reset(3)
    ataxia.defences.bodyaugment = true
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)

  it("does NOT re-send during the attempt-hold (channel wind-up)", function()
    reset(3)
    ataxiaTemp.bmAugmentAttempted = true
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)

  it("arms the attempt-hold when it sends, so the NEXT swing skips the augment", function()
    reset(20) -- must clear the DEFAULT spend, which is 20 as of v4.7.269 (1 shin = 1 second)
    local first = ataxiaBasher_blademasterBashing()
    expect(has(first, "shin augment 20")).toBeTrue()
    local second = ataxiaBasher_blademasterBashing()
    expect(has(second, "shin augment")).toBeFalse()
  end)

  it("does NOT augment when the boon is off", function()
    reset(3)
    bmBladedReflexes = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)
end)

-- ONE SHIN/EQUILIBRIUM SPENDER PER ROUND (v4.7.193, Codex adversarial review).
-- The `;`-chain is ONE queue entry, so every command in it executes back to back the
-- instant it fires. SHIN AUGMENT and SHIN THUNDERSTORM both want the equilibrium and both
-- draw on the same shin pool, so a round carrying both gets the second one REJECTED --
-- after ataxiaBasher_bmThunderstorm already stamped a 4s cooldown on send. The fix skips
-- the thunderstorm CALL (not just its result) whenever the augment claimed the round,
-- because the stamp lives inside the helper.
describe("ataxiaBasher_blademasterBashing -- augment and thunderstorm never share a round", function()
  local function reset(shin, denizens)
    bmShatteredStar, bmBladedReflexes, mnemDivineThunder = false, false, true
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaTemp = {}
    ataxia.defences = {}
    blademaster = { getShin = function() return shin end }
    ataxia.mnemosyne = { _denizenCount = function() return denizens or 4 end }
  end

  it("sends the storm alone when no augment is due", function()
    reset(40); bmBladedReflexes = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin thunderstorm")).toBeTrue()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)

  it("sends the augment alone and SUPPRESSES the storm when both would fire", function()
    reset(40); bmBladedReflexes = true -- 40 shin clears augment (3) AND storm (30) alone
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment 20")).toBeTrue()
    expect(has(cmd, "shin thunderstorm")).toBeFalse()
  end)

  it("does not burn the storm's 4s cooldown on the round it was suppressed", function()
    reset(40); bmBladedReflexes = true
    ataxiaBasher_blademasterBashing()
    -- The whole point: the stamp is inside the helper, so a suppressed round must not
    -- have called it at all. If bmShinStormAt were set here, the storm would be
    -- locked out for 4s having never gone out.
    expect(ataxiaTemp.bmShinStormAt).toBe(nil)
  end)

  it("lets the storm through on the NEXT round, once the augment attempt-hold is up", function()
    reset(40); bmBladedReflexes = true
    expect(has(ataxiaBasher_blademasterBashing(), "shin augment 20")).toBeTrue()
    -- The augment arms bmAugmentAttempted for 5s; with it held, the round is free again.
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment")).toBeFalse()
    expect(has(cmd, "shin thunderstorm")).toBeTrue()
  end)

  it("is inert without the Divine Thunder boon (no storm to collide with)", function()
    reset(40); bmBladedReflexes = true; mnemDivineThunder = false
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment 20")).toBeTrue()
    expect(has(cmd, "shin thunderstorm")).toBeFalse()
  end)
end)

-- MIDNIGHT SNOW'S ICY HEART (v4.7.195). SHIN BLIZZARD is the exact twin of SHIN
-- THUNDERSTORM -- AB 315 vs AB 314, both "Works on/against: Room", both 4.00s of
-- EQUILIBRIUM, both 30 Shin energy. Only the damage type differs (cold vs electric). So
-- they are ONE slot with a choice of type, not two riders: casting both would be 60 shin
-- and two equilibrium spends in one queued line, and the second would be rejected.
describe("shin storms -- one slot, two damage types", function()
  local nulled
  local function reset(shin, denizens)
    bmShatteredStar, bmBladedReflexes = false, false
    mnemDivineThunder, mnemIcyHeart = false, false
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.bmStormPrefs, ataxiaBasher.blizzardAt = nil, nil
    ataxiaTemp = {}
    ataxia.defences = {}
    blademaster = { getShin = function() return shin or 40 end }
    nulled = {}
    ataxia.mnemosyne = {
      _denizenCount = function() return denizens or 4 end,
      damageNulled = function(t) return nulled[t] == true end,
    }
  end

  it("casts nothing without either boon", function()
    reset()
    expect(ataxiaBasher_bmShinStorm(";")).toBe("")
  end)

  it("casts the thunderstorm when only Divine Thunder is held", function()
    reset(); mnemDivineThunder = true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin thunderstorm;")
  end)

  it("casts the blizzard when only Icy Heart is held", function()
    reset(); mnemIcyHeart = true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin blizzard;")
  end)

  it("casts exactly ONE of them when both are held", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    local cmd = ataxiaBasher_bmShinStorm(";")
    expect(cmd == "shin thunderstorm;" or cmd == "shin blizzard;").toBeTrue()
    -- the shared equilibrium slot is now stamped, so the round is spent
    expect(ataxiaBasher_bmShinStorm(";")).toBe("")
  end)

  it("prefers the thunderstorm by default, so Divine-Thunder-only users are unaffected", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin thunderstorm;")
  end)

  -- The payoff for owning both: the affix nulls a damage TYPE, and we have two.
  it("steps around ICEPROOF -- cold nulled, so it thunderstorms", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    nulled.cold = true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin thunderstorm;")
  end)

  it("steps around an ELECTRIC-nulling ripple -- so it blizzards", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    nulled.electricity = true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin blizzard;")
  end)

  it("still casts when BOTH types are nulled -- a 33% cut beats no AoE", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    nulled.cold, nulled.electricity = true, true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin thunderstorm;")
  end)

  it("falls through to the other type when the preferred boon is not held", function()
    reset(); mnemIcyHeart = true      -- no Divine Thunder
    nulled.electricity = true          -- and lightning is nulled anyway
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin blizzard;")
  end)

  it("honours an explicit preference order", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    ataxiaBasher.bmStormPrefs = { "ice", "lightning" }
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin blizzard;")
  end)

  it("respects the crowd gate and the shin floor, like its twin", function()
    reset(40, 2); mnemIcyHeart = true            -- only 2 denizens, gate is 3
    expect(ataxiaBasher_bmShinStorm(";")).toBe("")
    reset(29, 4); mnemIcyHeart = true            -- 29 shin, blizzard needs 30
    expect(ataxiaBasher_bmShinStorm(";")).toBe("")
  end)

  it("takes a separate blizzardAt when one is configured", function()
    reset(40, 2); mnemIcyHeart = true
    ataxiaBasher.blizzardAt = 2
    expect(ataxiaBasher_bmShinStorm(";")).toBe("shin blizzard;")
  end)

  it("breaks the shield first -- neither storm fires on a shielded round", function()
    reset(); mnemDivineThunder, mnemIcyHeart = true, true
    ataxiaBasher.shielded = true
    expect(ataxiaBasher_bmShinStorm(";")).toBe("")
    expect(ataxiaTemp.bmShinStormAt).toBe(nil) -- and stamps nothing
  end)

  it("waits while Ironbeard is our guest: neither storm, nothing is stamped, and the storm goes when he has gone", function()
    for _, c in ipairs({ { "mnemDivineThunder", "shin thunderstorm;" }, { "mnemIcyHeart", "shin blizzard;" } }) do
      reset(); _G[c[1]] = true
      ataxiaTemp.giftGiver = 315982
      local held, stamp = ataxiaBasher_bmShinStorm(";"), ataxiaTemp.bmShinStormAt
      ataxiaTemp.giftGiver = nil
      expect(held).toBe("")
      expect(stamp).toBe(nil)
      expect(ataxiaBasher_bmShinStorm(";")).toBe(c[2])
    end
  end)

  it("still yields the round to SHIN AUGMENT (the v4.7.193 rule)", function()
    reset(); mnemIcyHeart = true; bmBladedReflexes = true
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin augment 20")).toBeTrue()
    expect(has(cmd, "shin blizzard")).toBeFalse()
    expect(ataxiaTemp.bmShinStormAt).toBe(nil)
  end)

  it("rides the assembled round when nothing else claimed the shin", function()
    reset(); mnemIcyHeart = true
    expect(has(ataxiaBasher_blademasterBashing(), "shin blizzard")).toBeTrue()
  end)
end)

-- Restore shared state for whoever runs after us (files share one Lua state).
bmShatteredStar, bmBladedReflexes, mnemDivineThunder = false, false, false
mnemIcyHeart = false
ataxia.mnemosyne = nil
ataxiaTemp = {}

-- ---------------------------------------------------------------------------
-- The shin budget and SHIN PHOENIX (v4.7.269)
-- ---------------------------------------------------------------------------
describe("shin budget -- infuse yields to Phoenix", function()
  local function setup(shin, inTower)
    bmShatteredStar, bmBladedReflexes, mnemDivineThunder, mnemIcyHeart = false, false, false, false
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.inMnemosyne = inTower and true or false
    ataxiaBasher.bmInfuseAt, ataxiaBasher.phoenixAt = nil, nil
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxia.vitals = ataxia.vitals or {}
    ataxia.vitals.hpp = 100
    ataxia.vitals.rage = 0
    blademaster = { getShin = function() return shin end }
  end

  -- The whole point: infuse was the ONE shin spender with no arithmetic behind it, and it fired
  -- every single round.
  it("holds the infuse in the tower below 90 shin", function()
    setup(85, true)
    expect(has(ataxiaBasher_blademasterBashing(), "infuse")).toBeFalse()
  end)

  -- 90 is derived: Phoenix needs 80, so infusing only above 90 leaves >80 afterwards.
  it("infuses in the tower above 90 shin", function()
    setup(95, true)
    expect(has(ataxiaBasher_blademasterBashing(), "infuse lightning;")).toBeTrue()
  end)

  it("is unrestricted OUTSIDE the tower -- nothing is being saved for", function()
    setup(5, false)
    expect(has(ataxiaBasher_blademasterBashing(), "infuse lightning;")).toBeTrue()
  end)

  it("also holds it on the shielded rage-raze round", function()
    setup(85, true)
    ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    ataxia.vitals.rage = 50
    expect(has(ataxiaBasher_blademasterBashing(), "infuse")).toBeFalse()
    setup(95, true)
    ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    ataxia.vitals.rage = 50
    expect(has(ataxiaBasher_blademasterBashing(), "infuse lightning;")).toBeTrue()
  end)
end)

-- ---------------------------------------------------------------------------
-- THE CHARGE OF THE BLADE (v4.7.857): one infusion for each draw
-- ---------------------------------------------------------------------------
describe("the charge of the blade", function()
  local DRAW = "With expert precision, you draw Blazing Flames from its scabbard and unleash a vicious slash towards a buckawn swordsman."
  local TAP, HAS = "You tap into your reserves of Shin, channeling it into your blade.", "Your blade is already empowered with that infusion."
  local clock, realEpoch = 1000, getEpoch
  local trig = io.open("src_new/triggers/levi_ataxia/for_levi/leviticus/highlighting/091_Blade_Charge.lua"):read("*a")
  local body = trig:match("%]%]%-%-(.*)$")
  -- The line must fit a pattern of the file before its code runs. Break-back: a wrong letter in any of the three patterns.
  local rows = dofile("src_new/tests/trigger_lib.lua").patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/highlighting/091_Blade_Charge.lua")
  local function fits(text)
    for _, r in ipairs(rows) do
      if r.type == 3 and r.pat == text then return true end
      if r.type == 1 and r.pat == "you draw .+ from its (?:scabbard|sheath)" and (text:find("you draw .+ from its scabbard") or text:find("you draw .+ from its sheath")) then return true end
    end
    return false
  end
  local function says(text) expect(fits(text)).toBeTrue(); line = text; assert(loadstring(body))() end
  local function setup(shin, inTower)
    getEpoch = function() return clock end
    clock = clock + 100
    bmShatteredStar, bmBladedReflexes, mnemDivineThunder, mnemIcyHeart = false, false, false, false
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.inMnemosyne = inTower and true or false
    ataxiaBasher.bmInfuseAt = nil
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxia.vitals.hpp, ataxia.vitals.rage = 100, 0
    blademaster = { getShin = function() return shin end }
  end
  local function round(dt) clock = clock + (dt or 0.3); return (ataxiaBasher_blademasterBashing():gsub("^;+", "")) end

  -- Break-backs: the draw clears nothing -> the third swing has no infusion; the tap sets nothing -> the infusion goes again after 1 s off balance.
  it("goes once for each draw, off balance too, and not again while the blade is charged", function()
    setup(100, true)
    expect(round()).toBe(attack("drawslash", "lightning"))
    says(TAP); says(DRAW)                                        -- it ran at once: charged, drawn
    expect(round()).toBe(attack("drawslash", "lightning"))       -- off balance: this charge is for the next draw
    says(TAP)
    for _ = 1, 6 do expect(round()).toBe(attack("drawslash", nil)) end -- 1.8 s of rebuilt rounds
    says(DRAW)
    expect(round()).toBe(attack("drawslash", "lightning"))
    getEpoch = realEpoch
  end)

  it("a sent infusion that the game has not answered goes again after 1 s, not with each rebuilt round", function()
    setup(100, true)
    expect(has(round(), "infuse")).toBeTrue()
    expect(has(round(0.3), "infuse")).toBeFalse()
    expect(has(round(0.3), "infuse")).toBeFalse()
    expect(has(round(0.5), "infuse")).toBeTrue()
    getEpoch = realEpoch
  end)

  it("'already empowered' is a charge; and a draw that we did not read costs no more than 10 s", function()
    setup(100, true)
    says(HAS)
    expect(has(round(), "infuse")).toBeFalse()
    expect(has(round(9), "infuse")).toBeFalse()
    expect(has(round(1), "infuse")).toBeTrue()
    getEpoch = realEpoch
  end)

  it("blackout hides the draw: no memory of a charge then; a retaliation strike keeps the charge", function()
    setup(100, true)
    ataxia.afflictions = { blackout = true }
    expect(has(round(), "infuse")).toBeTrue()
    says(TAP)
    expect(has(round(), "infuse")).toBeFalse(); expect(has(round(1), "infuse")).toBeTrue() -- once a second
    ataxia.afflictions = nil
    says(TAP)
    says("With a swift turn, you draw your blade from its scabbard and unleash a retaliatory strike against Grulk.")
    expect(has(round(2), "infuse")).toBeFalse()
    getEpoch = realEpoch
  end)

  it("multislash, whose line nobody has captured: the memory is shorter than its balance", function()
    setup(100, true); bmShatteredStar = true
    says(TAP)
    expect(has(round(2.9), "infuse")).toBeFalse()
    expect(has(round(0.2), "infuse")).toBeTrue()
    bmShatteredStar = false
    getEpoch = realEpoch
  end)

  it("the round as an alias (aconfig bashround alias) keeps the infusion in its text until the game says that the blade is charged", function()
    local real = ataxiaBasher_bashMode
    setup(100, true)
    ataxiaBasher_bashMode = function() return "alias" end
    for _ = 1, 4 do expect(has(round(), "infuse lightning")).toBeTrue() end
    says(TAP)
    expect(has(round(), "infuse")).toBeFalse()
    ataxiaBasher_bashMode, getEpoch = real, realEpoch
  end)

  it("says once a ripple that cutting damage is suppressed while the shin is held for phoenix, and not with a charged blade", function()
    local savedM, savedAlert, said = ataxia.mnemosyne, ataxiaBasher_dsAlert, 0
    ataxiaBasher_dsAlert = function(t) if t:find("cutting damage is suppressed", 1, true) then said = said + 1 end end
    setup(95, true); ataxia.mnemosyne = { damageNulled = function(t) return t == "cutting" end }
    says(TAP); round(); expect(said).toBe(0)
    blademaster.getShin = function() return 85 end
    round(); round(); expect(said).toBe(1)
    ataxia.mnemosyne, ataxiaBasher_dsAlert, getEpoch = savedM, savedAlert, realEpoch
  end)

  it("the shin budget leaves a clean attack; a free raze is no swing and keeps the infusion for the round after it", function()
    setup(85, true)
    expect(round()).toBe(attack("drawslash", nil))
    setup(100, true); ataxiaBasher.shielded = true
    expect(has(round(), "infuse")).toBeFalse()
    ataxiaBasher.shielded = false
    expect(has(round(0.1), "infuse")).toBeTrue()
    getEpoch = realEpoch
  end)

  it("goes ahead of multislash, and rides the shielded rage-raze round", function()
    setup(95, false)
    bmShatteredStar = true
    ataxiaBasher.shielded, ataxiaBasher.rageraze = true, true
    ataxia.vitals.rage = 50
    expect(has(round(), MULTI)).toBeTrue()
    bmShatteredStar = false
    getEpoch = realEpoch
  end)

  it("the draw of a PvP slash empties the blade too", function()
    setup(100, true)
    says(TAP); expect(has(round(), "infuse")).toBeFalse()
    says("Spinning to the left as you draw Blazing Flames from its sheath, you unleash a precise slash across Grulk's arms.")
    expect(has(round(), "infuse")).toBeTrue()
    getEpoch = realEpoch
  end)
end)

describe("SHIN PHOENIX", function()
  local function setup(shin, hpp)
    bmShatteredStar, bmBladedReflexes, mnemDivineThunder, mnemIcyHeart = false, false, false, false
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.inMnemosyne = true
    ataxiaBasher.bmInfuseAt, ataxiaBasher.phoenixAt = nil, nil
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxia.vitals = ataxia.vitals or {}
    ataxia.vitals.hpp = hpp
    ataxia.vitals.rage = 0
    blademaster = { getShin = function() return shin end }
  end

  it("fires at 10% HP with 80 shin", function()
    local real, n = ataxia_fullHealSent, 0
    ataxia_fullHealSent = function() n = n + 1 end -- its full heal is no recklessness (basher/018 jumped)
    setup(80, 10)
    local cmd = ataxiaBasher_blademasterBashing()
    setup(80, 60); ataxiaBasher_blademasterBashing()
    ataxia_fullHealSent = real
    expect(has(cmd, "shin phoenix")).toBeTrue(); expect(n).toBe(1)
  end)

  it("does not fire above the threshold or below 80 shin", function()
    setup(80, 35)
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeFalse()
    setup(79, 10)
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeFalse()
  end)

  it("the line is 25% in the tower and 10% elsewhere; each has its setting, and the higher of the two counts in the tower", function()
    setup(80, 25)
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeTrue()
    setup(80, 26)
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeFalse()
    ataxiaBasher.phoenixTowerAt = 30
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeTrue()
    ataxiaBasher.phoenixTowerAt = 5
    expect(ataxiaBasher_bmPhoenixLine()).toBe(10)
    ataxiaBasher.phoenixAt = 40
    expect(ataxiaBasher_bmPhoenixLine()).toBe(40)
    ataxiaBasher.phoenixAt, ataxiaBasher.phoenixTowerAt = nil, nil
    ataxiaBasher.inMnemosyne = false
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeFalse()
    ataxia.vitals.hpp = 10
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeTrue()
  end)

  it("no infusion in the round of a phoenix, which spends all the shin; an augment does not stop it", function()
    setup(95, 20)
    expect(has(ataxiaBasher_blademasterBashing(), "infuse")).toBeFalse()
    setup(95, 60)
    expect(has(ataxiaBasher_blademasterBashing(), "infuse lightning;")).toBeTrue()
    setup(100, 60); bmBladedReflexes = true
    local cmd = ataxiaBasher_blademasterBashing()
    bmBladedReflexes = false
    expect(has(cmd, "shin augment")).toBeTrue()
    expect(has(cmd, "infuse lightning;")).toBeTrue()
  end)

  it("a pull's hit is DRAWSLASH also with Shattered Star: the step out waits for the balance of the swing", function()
    setup(80, 90); bmShatteredStar = true
    local saved, pull = ataxia.mnemosyne, true
    ataxia.mnemosyne = { swarm = { pullHitPending = function() return pull end } }
    local hit = ataxiaBasher_blademasterBashing()
    pull = false
    local plain = ataxiaBasher_blademasterBashing()
    ataxia.mnemosyne = saved; bmShatteredStar = false
    expect(has(hit, attack("drawslash", nil))).toBeTrue()
    expect(has(hit, "multislash")).toBeFalse()
    expect(has(plain, "multislash " .. target)).toBeTrue()
    expect(has(plain, "sternum")).toBeFalse()
  end)

  it("a kept hit leaves its infusion out at 90 shin or less in the tower", function()
    setup(90, 90)
    local savedChar = gmcp.Char
    gmcp.Char = { Status = { class = "Blademaster" } }
    local kept, bare = "infuse lightning;drawslash 477001 sternum", "drawslash 477001 sternum"
    local out, why, stamps = ataxiaBasher_refreshHit(kept, 0, 477001)
    expect(out).toBe(bare)
    expect(why:find("infuse lightning (the shin is held for phoenix)", 1, true) ~= nil).toBeTrue()
    expect((ataxiaBasher_refreshHit("infuse ice ;multislash 477001", 0, 477001))).toBe("multislash 477001")
    blademaster.getShin = function() return 91 end
    out, why, stamps = ataxiaBasher_refreshHit(kept, 0, 477001)
    expect(out).toBe(kept); expect(why == nil).toBeTrue()
    expect((ataxiaBasher_refreshHit(kept, 0, 477001))).toBe(kept)   -- asked twice, sent never: nothing is held back
    ataxiaBasher_hitRan(stamps)
    expect((ataxiaBasher_refreshHit(kept, 0, 477001))).toBe(bare)   -- it ran a moment ago
    ataxiaBasher_bmCharge(false)
    expect((ataxiaBasher_refreshHit(bare, 0, 477001))).toBe(kept)   -- kept from a round with a charged blade, and the blade is empty now
    expect((ataxiaBasher_refreshHit("multislash 477001", 0, 477001))).toBe("infuse lightning;multislash 477001")
    ataxiaBasher_bmCharge(true)
    out, why = ataxiaBasher_refreshHit(kept, 0, 477001)
    expect(out).toBe(bare); expect(why == nil).toBeTrue()           -- it has its charge: nothing is missing, so nothing is said
    blademaster.getShin = function() return 40 end
    ataxiaBasher.inMnemosyne = false; ataxiaBasher_bmCharge(false)
    expect((ataxiaBasher_refreshHit(kept, 0, 477001))).toBe(kept)
    gmcp.Char = savedChar
  end)

  -- hpp == 0 is BLACKOUT, not 10% -- the idiom ataxiaBasher_dangerLevel already uses. A bare
  -- `hpp <= 10` empties the whole shin pool every time we lose sight of our own health.
  it("does NOT fire on a zero HP reading (blackout, not nearly dead)", function()
    setup(100, 0)
    expect(has(ataxiaBasher_blademasterBashing(), "shin phoenix")).toBeFalse()
  end)

  -- It consumes the whole pool, so it cannot share a round: augment must yield.
  it("outranks the augment and suppresses it for that round", function()
    setup(100, 10)
    bmBladedReflexes = true
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin phoenix")).toBeTrue()
    expect(has(cmd, "shin augment")).toBeFalse()
  end)

  it("lets the augment through once HP recovers", function()
    setup(100, 100)
    bmBladedReflexes = true
    local cmd = ataxiaBasher_blademasterBashing()
    expect(has(cmd, "shin phoenix")).toBeFalse()
    expect(has(cmd, "shin augment 20")).toBeTrue()
  end)

  -- Leave the globals as we found them. A boon flag or a low hpp left set here rewrites what every
  -- later test FILE measures -- three separate leaks of exactly this kind were found in v4.7.268.
  it("leaves no state behind for the next suite", function()
    bmBladedReflexes = false
    ataxiaBasher.inMnemosyne = false
    ataxia.vitals.hpp = 100
    expect(bmBladedReflexes).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------
-- SHIN PHOENIX while no round goes (2026-12-24): an escape, the swarm hold, a last stand and the pauses each hold the class round
-- ---------------------------------------------------------------------------
describe("SHIN PHOENIX goes at once, also while an escape or a last stand owns the round", function()
  local sent, clock, rounds, S0
  local function setup(shin, hpp)
    sent, clock, rounds = {}, 1000, 0
    ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.paused = true, true, nil
    ataxiaBasher.phoenixAt, ataxiaBasher.phoenixTowerAt = nil, nil
    ataxiaTemp = {}
    ataxia.afflictions, ataxia.vitals.hpp = {}, hpp
    blademaster = { getShin = function() return shin end }
    gmcp.Char = { Status = { class = "Blademaster" }, Vitals = { bal = "1", eq = "1" } }
  end
  local function start()
    S0 = { send, getEpoch, ataxiaBasher_tryAttack, gmcp.Char, ataxiaBasher_syncLineTriggers, ataxia_fullHealSent, ataxia_decision, ataxiaBasher_dsAlert, mmp }
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/024_Rescues_Now.lua") -- genrunning/004 asks it, and it asks the phoenix
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/genrunning/004_Autobashing_Functions.lua")
    send = function(c) sent[#sent + 1] = c end
    getEpoch = function() return clock end
    ataxiaBasher_tryAttack = function() rounds = rounds + 1 end
    ataxiaBasher_syncLineTriggers = nil
    mmp = { speedWalkCounter = 0, paused = false }
  end
  local function finish()
    send, getEpoch, ataxiaBasher_tryAttack, gmcp.Char, ataxiaBasher_syncLineTriggers, ataxia_fullHealSent, ataxia_decision, ataxiaBasher_dsAlert, mmp =
      S0[1], S0[2], S0[3], S0[4], S0[5], S0[6], S0[7], S0[8], S0[9]
    ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.paused = nil, false, nil
    ataxia.vitals.hpp, ataxiaTemp = 100, {}
  end
  local function line() return table.concat(sent, "|") end

  it("on the next health reading, beside the queue, in escape mode, a swarm hold, a flee and a pause", function()
    start()
    for _, hold in ipairs({ "escapeMode", "swarmHold", "bashFlee", "fleeReturning" }) do
      setup(80, 25); ataxiaTemp[hold] = true
      ataxiaBasher_gmcpDispatch()
      expect(line()).toBe("shin phoenix")
    end
    setup(80, 25); ataxiaBasher.paused = true
    ataxiaBasher_gmcpDispatch()
    expect(line()).toBe("shin phoenix")
    expect(rounds).toBe(0)
    finish()
  end)

  it("on the prompt too, for the health can be written down after the reading's own handler ran", function()
    start(); setup(80, 60)
    ataxiaBasher_gmcpDispatch()
    expect(line()).toBe("")
    ataxia.vitals.hpp = 18
    ataxiaBasher_patterns()
    expect(line()).toBe("shin phoenix")
    finish()
  end)

  it("not above the line, under 80 shin, in a blackout, as another class or with the basher off", function()
    start()
    setup(80, 26); ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    setup(79, 20); ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    setup(80, 0); ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    setup(80, 20); gmcp.Char.Status.class = "Serpent"; ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    setup(80, 20); ataxiaBasher.enabled = false; ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    setup(80, 20); ataxiaBasher.inMnemosyne = false; ataxiaBasher_gmcpDispatch(); expect(line()).toBe("")
    finish()
  end)

  it("stands first when prone, for the game refuses it to a prone body", function()
    start(); setup(80, 20); ataxia.afflictions.prone = true
    ataxiaBasher_gmcpDispatch()
    expect(line()).toBe("stand|shin phoenix")
    finish()
  end)

  -- The review of v4.7.855: a stand without balance goes into the balance queue, one each 0.5 s, and ten entries fill the queues that hold the step out.
  it("prone and off balance (or off equilibrium): nothing until it is back, then both at once", function()
    start()
    for _, k in ipairs({ "bal", "eq" }) do
      setup(80, 20); ataxia.afflictions.prone = true
      gmcp.Char.Vitals[k] = "0"
      for _ = 1, 45 do ataxiaBasher_gmcpDispatch(); clock = clock + 0.1 end
      expect(line()).toBe("")
      gmcp.Char.Vitals[k] = "1"
      ataxiaBasher_gmcpDispatch()
      expect(line()).toBe("stand|shin phoenix")
    end
    finish()
  end)

  it("off balance on our feet: at once, and again only each 2 s, for the game would queue each one", function()
    start(); setup(80, 20); gmcp.Char.Vitals.bal = "0"
    for _ = 1, 39 do ataxiaBasher_gmcpDispatch(); clock = clock + 0.1 end
    expect(line()).toBe("shin phoenix|shin phoenix")
    finish()
  end)

  it("in aeon and prone the stand goes alone, and the phoenix with the next turn", function()
    start(); setup(80, 20); ataxia.afflictions = { prone = true, aeon = true }
    ataxiaBasher_gmcpDispatch()
    expect(line()).toBe("stand")
    ataxia.afflictions.prone = nil
    clock = clock + 1; ataxiaBasher_gmcpDispatch(); expect(line()).toBe("stand")
    clock = clock + 1; ataxiaBasher_gmcpDispatch(); expect(line()).toBe("stand|shin phoenix")
    finish()
  end)

  it("not while the player has paused the whole system", function()
    start(); setup(80, 20)
    local was = ataxia_paused
    ataxia_paused = function() return true end
    ataxiaBasher_gmcpDispatch(); ataxiaBasher_patterns()
    ataxia_paused = was
    expect(line()).toBe("")
    finish()
  end)

  it("again after 0.5 s until the shin or the low health is gone, slower after twelve and in aeon", function()
    start(); setup(80, 20)
    ataxiaBasher_gmcpDispatch(); ataxiaBasher_gmcpDispatch(); ataxiaBasher_patterns()
    expect(#sent).toBe(1)
    clock = clock + 0.4; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(1)
    clock = clock + 0.1; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(2)
    for _ = 1, 10 do clock = clock + 0.5; ataxiaBasher_gmcpDispatch() end
    expect(#sent).toBe(12)
    clock = clock + 0.5; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(12)
    clock = clock + 1.5; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(13)
    ataxia.vitals.hpp = 100; ataxiaBasher_gmcpDispatch()          -- it took: the count starts again
    ataxia.vitals.hpp = 20; clock = clock + 0.5; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(14)
    ataxia.afflictions.aeon = true
    clock = clock + 0.5; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(14)
    clock = clock + 1.5; ataxiaBasher_gmcpDispatch(); expect(#sent).toBe(15)
    finish()
  end)

  it("is a full heal that is no recklessness, and it is said and recorded once", function()
    start(); setup(80, 20)
    local heals, said, rows = 0, {}, {}
    ataxia_fullHealSent = function() heals = heals + 1 end
    ataxiaBasher_dsAlert = function(m) said[#said + 1] = m end
    ataxia_decision = function(_, action, why) rows[#rows + 1] = action .. ": " .. why end
    ataxiaBasher_gmcpDispatch(); clock = clock + 0.5; ataxiaBasher_gmcpDispatch()
    ataxiaBasher_blademasterBashing()                                -- the round's own copy says nothing again
    expect(heals).toBe(3)
    expect(#said).toBe(1); expect(#rows).toBe(1)
    expect(rows[1]).toBe("shin phoenix: health 20% is at or under the 25% line, shin 80")
    clock = clock + 5; ataxia.vitals.hpp = 100; ataxiaBasher_gmcpDispatch()
    ataxia.vitals.hpp = 20; ataxiaBasher_gmcpDispatch()
    expect(#said).toBe(2); expect(#rows).toBe(2)
    finish()
  end)
end)

-- ---------------------------------------------------------------------------
-- SHIN AUGMENT: the measured cooldown and the probe (v4.7.270)
-- ---------------------------------------------------------------------------
describe("shin augment cooldown is measured, not guessed", function()
  local function fresh()
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/012_Shin_Augment_Probe.lua")
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxiaBasher.shinProbe = { on = true, samples = {} }
  end

  -- "When it ends it goes on cooldown equal to the duration it was up for." That needs no
  -- knowledge of the duration curve -- the interval is observable.
  it("holds for exactly as long as the augment lasted", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()               -- cover starts
    local upAt = ataxiaTemp.bmAugmentUpAt
    expect(upAt ~= nil).toBeTrue()
    ataxia.defences.bodyaugment = true
    expect(ataxiaBasher_bmAugmentWatch()).toBe(0) -- still up: nothing to wait for
    -- ...it drops 30s later
    ataxiaTemp.bmAugmentUpAt = upAt - 30
    ataxia.defences.bodyaugment = nil
    local until_ = ataxiaBasher_bmAugmentWatch()
    expect(until_ > 0).toBeTrue()
    expect(math.abs((until_ - getEpoch()) - 30) < 2).toBeTrue() -- cooldown == duration
  end)

  it("records the (spend -> duration) pair for the curve", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()
    -- The poll must OBSERVE the cover before it is allowed to act on its absence (v4.7.280) --
    -- otherwise it closes a cycle the cover-starts LINE has only just opened.
    ataxia.defences.bodyaugment = true
    ataxiaBasher_bmAugmentWatch()
    ataxia.defences.bodyaugment = nil
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 30
    ataxiaBasher_bmAugmentWatch()
    local s = ataxiaBasher.shinProbe.samples
    expect(#s).toBe(1)
    expect(s[1].spend).toBe(20)
    expect(math.abs(s[1].dur - 30) < 2).toBeTrue()
  end)

  -- A hand-raised augment still tells us about the range, so it is kept rather than dropped.
  it("keeps a manual augment as an unattributed sample", function()
    fresh()
    ataxiaBasher_bmAugmentActive()               -- no bmAugmentSpent set
    -- The poll must OBSERVE the cover before it is allowed to act on its absence (v4.7.280) --
    -- otherwise it closes a cycle the cover-starts LINE has only just opened.
    ataxia.defences.bodyaugment = true
    ataxiaBasher_bmAugmentWatch()
    ataxia.defences.bodyaugment = nil
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 12
    ataxiaBasher_bmAugmentWatch()
    expect(ataxiaBasher.shinProbe.samples[1].spend).toBe(nil)
    expect(ataxiaBasher_shinProbeRows()[1].spend).toBe(0) -- reported as "manual"
  end)

  -- THE OBSERVED BUG: five refusals in 0.45s during one activation. `shin augment` costs no
  -- balance, so it executes on every re-queue; the game's refusal is the only reliable stop.
  it("arms the hold from the game's refusal, not just from our send", function()
    fresh()
    expect(ataxiaTemp.bmAugmentAttempted).toBe(nil)
    ataxiaBasher_bmAugmentRefused()
    expect(ataxiaTemp.bmAugmentAttempted).toBeTrue()
    expect(ataxiaBasher_bmAugmentWatch()).toBe(0)
  end)

  it("the activation line clears the attempt hold and starts the clock", function()
    fresh()
    ataxiaBasher_bmAugmentRefused()
    ataxiaBasher_bmAugmentActive()
    expect(ataxiaTemp.bmAugmentAttempted).toBe(nil)
    expect(ataxiaTemp.bmAugmentUpAt ~= nil).toBeTrue()
  end)

  it("groups samples by spend, sorted", function()
    fresh()
    ataxiaBasher_shinProbeRecord(20, 30)
    ataxiaBasher_shinProbeRecord(20, 34)
    ataxiaBasher_shinProbeRecord(5, 10)
    local rows = ataxiaBasher_shinProbeRows()
    expect(rows[1].spend).toBe(5)
    expect(rows[2].spend).toBe(20)
    expect(rows[2].n).toBe(2)
    expect(rows[2].mean).toBe(32)
  end)

  -- -------------------------------------------------------------------------
  -- The last two lines of the cycle (v4.7.271)
  -- -------------------------------------------------------------------------

  -- `The shin energy enhancing your body dissipates.` is the exact down edge; the poll was a
  -- prompt late, so every duration it measured read short and derived a short cooldown with it.
  it("the dissipate line closes the cycle without waiting for a prompt", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 25
    ataxia.defences.bodyaugment = true -- GMCP has not caught up, and must not have to
    ataxiaBasher_bmAugmentEnded()
    expect(#ataxiaBasher.shinProbe.samples).toBe(1)
    expect(math.abs(ataxiaBasher.shinProbe.samples[1].dur - 25) < 2).toBeTrue()
    expect(ataxiaTemp.bmAugmentUpAt).toBe(nil)
  end)

  -- THE LIVE BUG (v4.7.280). Captured:
  --
  --   You channel your accumulated shin energy into enhancing your defensive bladework.
  --   ...
  --   (BR): augment ended after 1.2s on 20 shin -- waiting for the ready line.
  --
  -- The cover-starts LINE opens the cycle; the very next assembled round polls the defence,
  -- GMCP has not reported it yet, and the poll "ends" the augment a second in -- recording a
  -- junk sample and stamping a junk cooldown. This is the v4.7.271 grace with the sign
  -- flipped, and the general rule stated once: A BACKSTOP MUST NOT OVERRULE THE THING IT
  -- BACKS UP.
  it("the poll does NOT close a cycle it has never seen open", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()               -- the LINE opens it
    ataxia.defences.bodyaugment = nil            -- GMCP has not caught up (or never will)
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 1.2
    ataxiaBasher_bmAugmentWatch()
    expect(#ataxiaBasher.shinProbe.samples).toBe(0)   -- no junk sample
    expect(ataxiaTemp.bmAugmentUpAt ~= nil).toBeTrue() -- cycle still open
    expect(ataxiaBasher_bmAugmentWatch()).toBe(0)      -- and no junk cooldown
  end)

  -- THE STALE-EVIDENCE PATH, and it is why bmAugmentActive clears the flag rather than relying
  -- on augmentCycleEnded having done it. Real sequence:
  --   1. 053 ends the cycle (flag cleared, grace stamped)
  --   2. GMCP still reports the defence for a prompt -- the grace correctly refuses to open a
  --      new cycle, but the poll has now SEEN it up
  --   3. 052 opens the next cycle
  --   4. GMCP has not caught up -> the poll closes the fresh cycle on last cycle's evidence
  -- i.e. the exact bug, one augment later.
  it("a new cycle does not inherit the previous cycle's evidence", function()
    fresh()
    ataxiaBasher_bmAugmentActive()
    ataxia.defences.bodyaugment = true
    ataxiaBasher_bmAugmentWatch()                 -- poll sees cycle 1
    ataxiaBasher_bmAugmentEnded()                 -- 053 ends it
    ataxiaBasher_bmAugmentWatch()                 -- trailing up-read: grace blocks the open...
    ataxiaBasher.shinProbe.samples = {}           -- ...discard cycle 1's legitimate sample

    ataxiaBasher_bmAugmentActive()                -- 052 opens cycle 2
    ataxia.defences.bodyaugment = nil             -- GMCP has not caught up
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 1.2
    ataxiaBasher_bmAugmentWatch()
    expect(#ataxiaBasher.shinProbe.samples).toBe(0)
    expect(ataxiaTemp.bmAugmentUpAt ~= nil).toBeTrue()
  end)

  -- ...and the dissipate LINE still closes it, which is the whole reason the poll can afford
  -- to be this conservative: 053 is captured, so nothing depends on the poll noticing.
  it("the dissipate line closes it even when the poll never saw the defence", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()
    ataxia.defences.bodyaugment = nil
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 30
    ataxiaBasher_bmAugmentEnded()
    expect(#ataxiaBasher.shinProbe.samples).toBe(1)
    expect(math.abs(ataxiaBasher.shinProbe.samples[1].dur - 30) < 2).toBeTrue()
  end)

  -- THE POINT OF 054: the cooldown END is an event, so we stop predicting it. The observed gap was
  -- 3.0s (10:25:09.886 -> 10:25:12.886) against a derived wait that can run 90s.
  it("the ready line releases the cooldown early, whatever we derived", function()
    fresh()
    ataxiaBasher_bmAugmentActive()
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 90
    ataxiaBasher_bmAugmentEnded()
    expect(ataxiaBasher_bmAugmentWatch() > getEpoch()).toBeTrue() -- 90s of derived wait
    ataxiaBasher_bmAugmentReady()
    expect(ataxiaBasher_bmAugmentWatch()).toBe(0)
    expect(ataxiaTemp.bmAugmentAttempted).toBe(nil)
  end)

  -- A flag cleared ONLY by a confirmation is a livelock the moment the confirmation cannot arrive,
  -- which is why the derived wait survives underneath rather than being deleted.
  it("still releases on the derived wait when the ready line never comes", function()
    fresh()
    ataxiaBasher_bmAugmentActive()
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 4
    ataxiaBasher_bmAugmentEnded()
    expect(ataxiaBasher_bmAugmentWatch() > getEpoch()).toBeTrue()
    ataxiaTemp.bmAugmentCdUntil = getEpoch() - 1 -- the wait elapses; no line ever fired
    -- An ELAPSED epoch releases exactly as `0` does: the round's gate is `now >= augCdUntil`, so
    -- the watcher is not obliged to nil a stamp that is already in the past.
    expect(ataxiaBasher_bmAugmentWatch() <= getEpoch()).toBeTrue()
  end)

  -- The grace. A trailing `bodyaugment` read after the dissipate line would otherwise open a
  -- phantom cycle, whose near-zero duration becomes a near-zero sample AND overwrites the real
  -- cooldown with a near-zero one -- i.e. the poll undoing the line that outranks it.
  it("a trailing GMCP defence read does not open a phantom cycle", function()
    fresh()
    ataxiaTemp.bmAugmentSpent = 20
    ataxiaBasher_bmAugmentActive()
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 25
    ataxiaBasher_bmAugmentEnded()
    local cd = ataxiaTemp.bmAugmentCdUntil
    ataxia.defences.bodyaugment = true -- the stale read arrives on the next prompt
    ataxiaBasher_bmAugmentWatch()
    expect(ataxiaTemp.bmAugmentUpAt).toBe(nil)
    expect(#ataxiaBasher.shinProbe.samples).toBe(1)
    expect(ataxiaTemp.bmAugmentCdUntil).toBe(cd)
  end)

  -- The dissipate line can also arrive with no cycle open (a missed 052, or one that started
  -- before the package loaded). It must still stamp the grace and must not record anything.
  it("tolerates a dissipate line with no cycle open", function()
    fresh()
    ataxiaBasher_bmAugmentEnded()
    expect(#ataxiaBasher.shinProbe.samples).toBe(0)
    expect(ataxiaTemp.bmAugmentEndedAt ~= nil).toBeTrue()
    expect(ataxiaBasher_bmAugmentWatch()).toBe(0)
  end)
end)

describe("the round honours the measured augment cooldown", function()
  -- The point of measuring it: `shin augment` costs no balance, so it executes on every re-queue.
  -- With a 7s attempt-hold against a cooldown that can run 90s, the basher would have re-sent a
  -- refused command a dozen times per cycle -- which is exactly what the live log showed.
  it("does not re-augment while the post-drop cooldown is live", function()
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/012_Shin_Augment_Probe.lua")
    bmShatteredStar, mnemDivineThunder, mnemIcyHeart = false, false, false
    bmBladedReflexes = true
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.inMnemosyne = false
    ataxiaBasher.bmAugmentAmount = nil
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxia.vitals = ataxia.vitals or {}
    ataxia.vitals.hpp, ataxia.vitals.rage = 100, 0
    blademaster = { getShin = function() return 100 end }

    -- Cover ran for 30s and just dropped -> 30s of cooldown.
    ataxiaBasher_bmAugmentActive()
    -- The poll must OBSERVE the cover before it is allowed to act on its absence (v4.7.280) --
    -- otherwise it closes a cycle the cover-starts LINE has only just opened.
    ataxia.defences.bodyaugment = true
    ataxiaBasher_bmAugmentWatch()
    ataxia.defences.bodyaugment = nil
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 30
    ataxiaBasher_bmAugmentWatch()
    ataxiaTemp.bmAugmentAttempted = nil -- only the COOLDOWN should be refusing now

    expect(has(ataxiaBasher_blademasterBashing(), "shin augment")).toBeFalse()

    -- ...and once it expires, the augment returns.
    ataxiaTemp.bmAugmentCdUntil = getEpoch() - 1
    expect(has(ataxiaBasher_blademasterBashing(), "shin augment 20")).toBeTrue()
    bmBladedReflexes = false
  end)

  -- End to end through the game's own two lines rather than the poll: the round must refuse while
  -- the cooldown holds and resume the moment 054 says it is over -- without the derived wait
  -- (30s here) having elapsed at all.
  it("resumes on the ready line, not on our arithmetic", function()
    dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/012_Shin_Augment_Probe.lua")
    bmShatteredStar, mnemDivineThunder, mnemIcyHeart = false, false, false
    bmBladedReflexes = true
    ataxiaBasher.shielded, ataxiaBasher.rageraze = false, false
    ataxiaBasher.inMnemosyne = false
    ataxiaBasher.bmAugmentAmount = nil
    ataxiaTemp = {}
    ataxia.defences = {}
    ataxia.vitals = ataxia.vitals or {}
    ataxia.vitals.hpp, ataxia.vitals.rage = 100, 0
    blademaster = { getShin = function() return 100 end }

    ataxiaBasher_bmAugmentActive()
    ataxiaTemp.bmAugmentUpAt = ataxiaTemp.bmAugmentUpAt - 30
    ataxiaBasher_bmAugmentEnded()               -- "The shin energy ... dissipates."
    local held = ataxiaBasher_blademasterBashing()
    ataxiaBasher_bmAugmentReady()               -- "You may augment yourself ... once again."
    local released = ataxiaBasher_blademasterBashing()
    -- Outside the tower, but not SURE of it (inMnemosyne false, no confirmed way out): the boon still holds, as above.
    -- Once the way out is confirmed (misc_scripts/005), the flag still up does nothing (2026-12-16).
    ataxiaTemp.mnemOutside, ataxiaTemp.bmAugmentAttempted = true, nil -- only the gate may refuse it now
    local outside = ataxiaBasher_blademasterBashing()
    ataxiaTemp.bmAugmentAttempted = nil
    local insideAgain = (function() ataxiaTemp.mnemOutside = nil; return ataxiaBasher_blademasterBashing() end)()
    ataxiaTemp.mnemOutside = nil

    -- Both rounds are collected BEFORE anything is asserted, and the boon flag is dropped here
    -- rather than on the last line: a failing expectation throws, which skips whatever teardown
    -- sits below it, and a leaked `bmBladedReflexes` puts a `shin augment` into every later
    -- suite's round. That is how one real failure became three in a break-back run.
    bmBladedReflexes = false
    expect(has(held, "shin augment")).toBeFalse()
    expect(has(released, "shin augment 20")).toBeTrue()
    expect(has(outside, "shin augment")).toBeFalse()
    expect(has(insideAgain, "shin augment 20")).toBeTrue()          -- the same round, the gate open again
  end)
end)
