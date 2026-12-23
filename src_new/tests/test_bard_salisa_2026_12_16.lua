-- Bard PvP offense: what two spars against the Bard Salisa (2026-12-16) showed, for ANY opponent class.
-- Write-up: kb/combat/fights/2026-12-16_sprucebruce_vs-bard-salisa.md. Logs:
-- kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt (A) and ..._EP_u7Wfg.txt (B).
-- Each case names its break-back: the regression that must make it fail.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local sent, affs
local RD = 20 -- a rapier hit; the game value is learned live (limb/004), 20 is a fixture

local function hitsAt(prepped)
  -- prepped = { head = true, ... }: 80 (one hit from a break) or 0
  local h = {}
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    h[limb] = prepped[limb] and (100 - RD) or 0
  end
  return h
end

local function reset(opts)
  opts = opts or {}
  sent, affs = {}, opts.affs or {}
  target, tAffs, ataxiaTemp = "Bob", opts.tAffs or { crescendo = 1 }, {}
  ataxia = { settings = { separator = ";" }, playersHere = { "Bob" }, afflictions = {} }
  ataxiaTables = { limbData = { bardRapier = RD } }
  lb = { Bob = { hits = hitsAt(opts.prepped or {}) } }
  gmcp = { Char = { Status = { class = "Bard" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxiaWhy, ataxia_proneShieldHolding = nil, nil, nil
  ataxia_selfArmsOut = function() return false end
  tdeliverance, bard, bard_groupDispatch = nil, nil, nil
  bladefinale, bardsunset, bardsunrise = false, false, false
  bardtempo, bardtempostance, bardtemposequence = opts.pos, opts.stance or "none", opts.seq or 0
  envenomList = {}
  send = function(cmd) sent[#sent + 1] = cmd end
  cecho, leviEcho, ataxiaEcho = function() end, function() end, function() end
  killAlias, tempAlias = function() end, function() return 1 end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  haveAffV3 = function(a) return affs[a] == true end
  combatQueue = function() return "" end
  getLockingAffliction, checkTargetLocks = function() end, function() end
  checkAffList = function() return false end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
  -- These cases pin the MOVE; the refrain order of wave B3 (asthma first) has its own file,
  -- test_bard_adaptive_2026_12_18.lua. Here the old table order (paralysis first) stays.
  bard.config.soloOrder = "table"
  dofile(LEVI .. "levi_scripts/bard/002_Bard_Group.lua")
end

-- The blade part of the solo round: "queue addclearfull freestand wield left lyre;wield right rapier;<attack>".
local function soloAttack()
  local s = sent[#sent] or ""
  return s:match("wield right rapier;(.*)$") or s:match("^queue addclearfull freestand (.*)$") or s
end

-- A live decision-log frame, so a test can read the condition the round quoted.
local frame
local function logging()
  frame = {}
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...) frame.pick, frame.pickWhy = name, string.format(fmt, ...) end,
    skip = function() end, hold = function() end,
  }
end

-- Head and both arms broken, the torso broken (mild trauma): the state the review of 08fe4711 found.
local ALL_UP = { crescendo = 1, mildtrauma = true, damagedhead = true, damagedleftarm = true, damagedrightarm = true }

describe("bard: Sunset and Sunrise fire on the limbs their game records name", function()
  -- AB BLADEDANCE SUNSET (kb/raw/abadmin/bladedance_sunset_3161.txt): head + the adjacent arm, one hit from a
  -- break. Salisa did it with the head and left arm at four hits each and no torso or leg prep (log A :644-657,
  -- log B :622-635). Break-back: restore `tAffs.mildtramua and tAffs.damagedleftleg` in the condition and
  -- this round becomes a torso jab.
  it("dispatchOne: head and left arm prepped -> blade sunset left, no torso or leg needed", function()
    -- At the last side slot (bard.sunsetNow, wave B1 2026-12-17: the Sunset waits for its slot).
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "side", stance = "Moderato", seq = 1 })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade sunset Bob left paean")
  end)
  it("dispatchOne: head and right arm prepped -> blade sunset right", function()
    reset({ prepped = { head = true, ["right arm"] = true }, pos = "side", stance = "Moderato", seq = 1 })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade sunset Bob right paean")
  end)
  -- AB BLADEDANCE SUNRISE (3160): torso + the adjacent leg. Break-back: require ph and pla again and this
  -- round flicks or heelsnaps.
  it("dispatchOne: torso and left leg prepped -> blade sunrise left", function()
    reset({ prepped = { torso = true, ["left leg"] = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade sunrise Bob left paean")
  end)
  -- Since wave B1 (2026-12-17) a broken head (or both arms) sends the post-Sunset order (bard.postSunsetMove, the
  -- simulator's prep_sunset), so the leg preps of the old chain are not reached from that state. Break-back: drop the
  -- `elseif post` branch of dispatchOne and these rounds heelsnap the legs.
  it("dispatchOne: head and arms broken -> the post-Sunset order ends in the torso jab", function()
    reset({ tAffs = { crescendo = 1, mildtrauma = true, damagedhead = true, damagedleftarm = true,
      damagedrightarm = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade jab Bob torso paean")
  end)
  it("dispatchOne: the head broken, from the back with anorexia held -> highsun the left arm (paralysis)", function()
    reset({ pos = "back", affs = { anorexia = true }, tAffs = { crescendo = 1, damagedhead = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm ode")
  end)
  -- dispatchTwo times Sunset to the last side slot (Moderato side seq 1), the slot Salisa used both times. Its refrain is the solo lock order (bard.refrainFor), as dispatchOne gives; the hard-coded bhajan was removed 2026-12-17 (review).
  -- Its old condition also wanted the torso prepped; hers was at one hit. Break-back: put `pt` back.
  it("dispatchTwo: Sunset at its tempo slot without a prepped torso", function()
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "side", stance = "Moderato", seq = 1 })
    bard.dispatchTwo()
    expect(soloAttack()).toBe("blade sunset Bob left paean")
  end)
  it("dispatchTwo: outside the tempo slot the torso is jabbed (no Sunset)", function()
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "front", stance = "Moderato", seq = 0 })
    bard.dispatchTwo()
    expect(soloAttack()).toBe("blade jab Bob torso paean")
  end)
end)

describe("bard: nomos strips the defence on the same balance", function()
  -- AB COMPOSITION REFRAIN (3172): "Nomos: Breaks shield and lyre if either are present. If neither, breaks
  -- rebounding"; the refrain hits before the blade. Log B :13-16: nomos broke the shield, punctuate the aura,
  -- in one action. Break-back: use selectRefrain() on the punctuate again.
  it("dispatchOne: shield -> blade punctuate <t> nomos", function()
    reset({ affs = { shield = true, rebounding = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade punctuate Bob nomos")
  end)
  it("dispatchTwo: shield -> blade punctuate <t> nomos", function()
    reset({ affs = { shield = true } })
    bard.dispatchTwo()
    expect(soloAttack()).toBe("blade punctuate Bob nomos")
  end)
  -- Log B :671-676: nomos broke the aura and the torso jab landed in the same action. Break-back: send
  -- punctuate for rebounding alone and the balance deals no prep.
  it("dispatchOne: rebounding alone -> the chain's own attack, carrying nomos", function()
    reset({ affs = { rebounding = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm nomos") -- even preps: the arm first (wave B1)
  end)
  it("group: shield -> blade punctuate <t> nomos", function()
    reset({ affs = { shield = true, rebounding = true } })
    bard_groupDispatch()
    expect(soloAttack()).toBe("blade punctuate Bob nomos") -- one queue entry (the group round since wave B1)
  end)
  it("group: rebounding alone -> flick carrying nomos", function()
    reset({ affs = { rebounding = true } })
    bard_groupDispatch()
    expect(soloAttack()).toBe("blade flick Bob nomos")
    expect(ataxiaTemp.bardGroup.rung).toBe("rung 2 nomos (rebounding)")
  end)
end)

describe("bard: the refrain never repeats the blade's own affliction", function()
  -- AB BLADEDANCE HIGHSUN (3165): at the head from the back, the first missing of paralysis, generosity,
  -- diminished. Salisa paired that strike with ode or ghazal, never paean, all four times (A :366, :409;
  -- B :295, :342). Break-back: selectRefrain() without the blade's affliction sends paean.
  it("highsun head from the back gives paralysis, so the refrain is ode", function()
    reset({ pos = "back" })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm ode") -- even preps (wave B1): the arm from the back, paralysis too
  end)
  it("from the front the same strike gives clumsiness, so paean stays", function()
    reset({ pos = "front" })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm paean")
  end)
  it("bladeAff follows the first-missing rule", function()
    reset({ pos = "back", affs = { paralysis = true } })
    expect(bard.bladeAff("highsun", "head")).toBe("generosity")
    bardtempo = "side"
    expect(bard.bladeAff("jab", "torso")).toBe("asthma")
    expect(bard.bladeAff("highsun", "left arm")).toBe("weariness")
    bardtempo = nil -- the dance starts at the front (AB BLADEDANCE FOOTWORK)
    expect(bard.bladeAff("jab", "torso")).toBe("nausea")
    expect(bard.bladeAff("flick")).toBeNil()
  end)
  -- AB JAB (3150): torso from the side gives asthma, so ode is skipped. Break-back: drop the skip.
  it("group: torso jab from the side skips ode", function()
    reset({ pos = "side", affs = { earworm = true, paralysis = true } })
    bard_groupDispatch()
    expect(soloAttack()).toBe("blade jab Bob torso ghazal")
  end)
end)

describe("bard: review of 08fe4711, every round ends in an attack and each fix has its test", function()
  -- MEDIUM. Break-back: drop dispatchTwo's final else and only the wield prefix goes (the queue is wiped).
  it("dispatchTwo: head, arms and torso broken -> the torso jab, never the bare prefix", function()
    reset({ tAffs = ALL_UP }); logging()
    bard.dispatchTwo()
    expect(soloAttack()).toBe("blade jab Bob torso paean")
    expect(frame.pickWhy).toContain("nothing else fits")
  end)
  -- Break-back: restore the `mildtraumna` spelling at dispatchTwo's torso branch; it then picks that branch.
  it("dispatchTwo: a held mildtrauma skips the prep jab branch (spelled as the game spells it)", function()
    reset({ tAffs = ALL_UP }); logging()
    bard.dispatchTwo()
    expect(frame.pickWhy:find("not pt and not tAffs.mildtr", 1, true)).toBeNil()
  end)
  -- Break-back: drop dispatchOne's final else.
  it("dispatchOne: every part broken -> the torso jab", function()
    local t = { damagedleftleg = true, damagedrightleg = true }
    for k, v in pairs(ALL_UP) do t[k] = v end
    reset({ tAffs = t })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade jab Bob torso paean")
  end)
  -- Break-back: set dispatchTwo's override to nil and the highsun carries paean into the aura.
  it("dispatchTwo: rebounding alone -> the attack carries nomos", function()
    reset({ affs = { rebounding = true } })
    bard.dispatchTwo()
    expect(soloAttack()).toBe("blade highsun Bob left arm nomos") -- even preps: the arm first (wave B1)
  end)
  -- Break-back: `ph and not pla` again hits the broken left arm instead of readying the right one.
  it("dispatchOne: head prepped, left arm broken -> highsun the RIGHT arm", function()
    reset({ prepped = { head = true }, tAffs = { crescendo = 1, damagedleftarm = true } })
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob right arm paean")
  end)
  -- The `;finale` after the flick never landed (it went raw off balance); since the phase 2 build FINALE is its own
  -- round (test_bard_rounds_2026_12_16.lua), so bladefinale chains nothing. Under rebounding alone the chain's own
  -- attack carries nomos. Break-back: put the old `blade flick <t> nomos;finale <t>` branch back.
  it("dispatchOne: bladefinale chains no finale; under rebounding alone the attack carries nomos", function()
    reset({ affs = { rebounding = true } }); bladefinale = true
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm nomos") -- even preps: the arm first (wave B1)
  end)
  -- Wave B1 dropped the post-Sunset fang jab (no refrain, no dance step: the simulator kills more without it). The
  -- 2.5 s after a Sunset are a normal round. Break-back: put the fang branches back and this round is a fang or a
  -- punctuate.
  it("dispatchOne: right after a Sunset, under rebounding: the chain's move with nomos, no fang", function()
    reset({ affs = { rebounding = true } }); bardsunset = true
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm nomos")
    expect(sent[#sent]:find("fang", 1, true)).toBeNil()
  end)
  -- The press gate (test_press_echo_gate) found it: a target with no limb record and no measured rapier hit made
  -- calcPreps throw, so the first press of a fight sent nothing. Break-back: read lb[target].hits unguarded again.
  it("dispatchOne: a new target with no limb record and no rapier value still attacks", function()
    reset(); lb = {}; ataxiaTables = { limbData = {} }
    bard.dispatchOne()
    expect(soloAttack()).toBe("blade highsun Bob left arm paean")
    expect(lb.Bob.hits.torso).toBe(0)
  end)
  -- LOW (a). Break-back: the plain paean fallback repeats the move's own paralysis.
  it("selectRefrain: all held and the move gives paralysis -> ode, not paean", function()
    reset({ affs = { paralysis = true, asthma = true, slickness = true, lethargy = true, sensitivity = true,
      dizziness = true, addiction = true } })
    expect(bard.selectRefrain("paralysis")).toBe("ode")
    expect(bard.selectRefrain("asthma")).toBe("paean")
    expect(bard.selectRefrain()).toBe("paean")
  end)
end)
end)


-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_bard_salisa_2026_12_16.lua stopped early: " .. tostring(fileErr)) end
