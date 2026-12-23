--- test_raid_fixes_2026_12_19.lua -- two defects of the raid logs of 2026-12-18 (OURS, v4.7.753)
--
-- 1. The pre-restore of the legs (defence/001) covered only a double break. A Tekura slammed us prone and broke ONE leg,
--    and one damaged leg keeps us down: kb/raw/logs/ours/2026-12-18_135613_Armali.log, rows 2092-2100, 2522-2527,
--    2830-3001. The REAL limb counter (self_limb_tracking/002) reads the game's rows; the REAL rule decides.
-- 2. Algedonic.AntiDepthswalker sent `cq all;shield` on each call under timeloop (3 times in 0.13 s, each clearing our
--    queue; `shield` is no command): kb/raw/logs/ours/2026-12-18_135810_Dunn.log, rows 1675-1710.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local mockSend = send

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local now, boxes

local function fresh(facing)
  mock.reset()
  send = mockSend
  now, boxes = 1000, {}
  target = "Dunn"
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {}, bals = { used = {} }, parrying = {} }
  ataxiaTemp, ataxiaBasher = {}, { enabled = false }
  ataxiaDanger, classDetect, zgui, ataxiaOpponent = nil, nil, nil, nil
  getEpoch = function() return now end
  cecho = function() end
  ataxiaEcho = function() end
  ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
  tempTimer, killTimer = function() return 1 end, function() return true end
  killAnonymousEventHandler = function() end
  registerAnonymousEventHandler = function() return 1 end
  raiseEvent = function() end
  affed = function(a) local v = ataxia.afflictions[a]; return v and v ~= 0 or false end
  ataxia_facingClass = function() return facing end
  ataxia_partyCallAllowed = function() return false end
  ataxia_updateSelfLimbWindow, partyrelay, ataxia_heartseedFake = function() end, false, function() end
  ataxia_shieldWaitsForLockBreak, ataxia_leaving, ataxiaBasher_tattoosDead, ataxiaBasher_queueShield = nil, nil, nil, nil
  selfLimbDamage = { config = { guiWindow = false, criticalAlerts = false, warningAlerts = false, bothArmsFlee = false } }
  Algedonic = { whatcures = { kelp = { "weariness", "asthma" } } }
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/002_Track_The_Damage.lua")
  dofile(LEVI .. "levi_scripts/defence/001_Pre_Apply.lua")
end

local function count(cmd)
  local n = 0
  for _, c in ipairs(mock.sent_commands) do if c == cmd then n = n + 1 end end
  return n
end

-- The game's row, verbatim from the Armali log (rows 2092, 2096, 2100, 2522, 2527).
local function row(at, pct, limb)
  now = at
  ataxia_parseLimbDamageLine("As Mizik's blow crunches into you, you perceive that he has dealt " .. pct
    .. "% damage to your " .. limb .. ".")
end
-- The seconds of the log (13:57:xx) on our clock: 13:57:00 = 1000.
local function armaliRightLeg()
  row(1024.220, "18.3", "right leg") -- snap kick
  row(1024.221, "14.8", "right leg") -- hammerfist
  row(1024.221, "14.8", "right leg") -- hammerfist
  row(1031.162, "18.3", "left leg")
  row(1031.163, "14.8", "left leg")
  row(1031.164, "14.8", "left leg")
  row(1035.356, "14.8", "right leg") -- the jumpkick slam's two hammerfists
  row(1035.357, "14.8", "right leg")
  mock.sent_commands = {}
end
local INSERT = "curing queue insert 1 restoration to legs"

local ok, err = pcall(function()

describe("one leg one attack from its break, and he works it: the restoration goes on (Armali log)", function()
  it("after the slam at 13:57:35 the right leg is at 77.5% and his attack does 29.6%: the salve goes on", function()
    fresh("Monk")
    armaliRightLeg()
    expect(math.abs(selfLimbDamage["right leg"].damage - 77.5) < 0.01).toBeTrue()
    expect(math.abs(ataxia_selfNextHit("right leg") - 29.6) < 0.01).toBeTrue()
    now = 1036.6 -- the stun ended at 36.319, we stood at 36.539 (rows 2561-2567)
    expect(ataxia_preRestore()).toBe(true)
    expect(count(INSERT)).toBe(1)
    expect(boxes[1]).toBe("A LEG ONE ATTACK FROM A BREAK, AND HE WORKS IT: RESTORATION GOES ON NOW")
  end)

  it("while stunned it waits (HOLD), and it goes the prompt after", function()
    fresh("Monk")
    armaliRightLeg()
    now = 1035.5
    ataxia.afflictions.stun = true
    expect(ataxia_preRestore()).toBe(false)
    ataxia.afflictions.stun = nil
    expect(ataxia_preRestore()).toBe(true)
  end)

  it("one hit of 14.8% per attack leaves 92.3%: it holds", function()
    fresh("Monk")
    row(1024.2, "18.3", "right leg"); row(1025.0, "14.8", "right leg"); row(1026.0, "14.8", "right leg")
    row(1028.0, "14.8", "right leg"); row(1030.0, "14.8", "right leg")
    now = 1030.5
    expect(ataxia_preRestore()).toBe(false)
    expect(ataxia_preRestoreHeld({ one = true, limbs = { "left leg", "right leg" } }))
      .toBe("no leg one attack from a break and worked now")
  end)

  it("a leg that nobody worked for 12 s does not count, also when another limb is hit now", function()
    fresh("Monk")
    armaliRightLeg()
    row(1046.0, "5.0", "left arm") -- a fresh hit somewhere else
    now = 1047.5                   -- the right leg's last hit is 12.1 s old
    expect(ataxia_preRestore()).toBe(false)
  end)

  it("it shares the clock of the plan for both legs: one salve in 8 s", function()
    fresh("Monk")
    armaliRightLeg()
    now = 1036.6
    ataxia_preRestore()
    ataxia_salveWentOn("legs")
    for _ = 1, 28 do now = now + 0.25; ataxia_preRestore() end -- 7 s
    expect(count(INSERT)).toBe(1)
  end)

  it("the both-legs plan, ready 1.4 s after the one-leg salve, waits for the same 8 s clock", function()
    fresh("Monk")
    armaliRightLeg()
    now = 1036.6
    ataxia_preRestore()
    ataxia_salveWentOn("legs")
    row(1038.0, "14.8", "left leg") -- now the left leg too is one attack (29.6%) from its break
    row(1038.001, "14.8", "left leg")
    mock.sent_commands = {}
    for _ = 1, 24 do now = now + 0.25; ataxia_preRestore() end -- to 1044.0, under 8 s after 1036.6
    expect(count(INSERT)).toBe(0)
    now = 1044.8
    ataxia_preRestore()
    expect(count(INSERT)).toBe(1)
  end)

  it("not while bashing, not without a player, not with the leg already damaged", function()
    for _, f in ipairs({
      function() ataxiaBasher.enabled = true end,
      function() ataxia_facingClass = function() return nil end end,
      function() ataxia.afflictions.damagedrightleg = true end,
    }) do
      fresh("Monk")
      armaliRightLeg()
      now = 1036.6
      f()
      expect(ataxia_preRestore()).toBe(false)
      expect(#mock.sent_commands).toBe(0)
    end
  end)
end)

describe("timeloop: one touch shield per few seconds, and no cq all (Dunn log)", function()
  local function timeloopTicks(n, step)
    for _ = 1, n do Algedonic.AntiDepthswalker(); now = now + step end
  end

  it("three calls in 0.13 s send one touch shield, no cq all and no bare shield", function()
    fresh("Depthswalker")
    ataxia.afflictions.timeloop = true
    timeloopTicks(3, 0.065)
    expect(count("touch shield")).toBe(1)
    expect(count("cq all")).toBe(0)
    expect(count("shield")).toBe(0)
  end)

  it("with the shield up nothing goes; still no shield 4 s later, it goes again", function()
    fresh("Depthswalker")
    ataxia.afflictions.timeloop = true
    ataxia.defences.shield = true
    timeloopTicks(2, 0.1)
    expect(count("touch shield")).toBe(0)
    ataxia.defences.shield = nil
    Algedonic.AntiDepthswalker()
    now = now + 3.9
    Algedonic.AntiDepthswalker()
    expect(count("touch shield")).toBe(1)
    now = now + 0.2
    Algedonic.AntiDepthswalker()
    expect(count("touch shield")).toBe(2)
  end)

  it("stunned nothing goes and nothing is stamped: the call after the stun sends it", function()
    fresh("Depthswalker")
    ataxia.afflictions.timeloop, ataxia.afflictions.stun = true, true
    expect(Algedonic.timeloopShield()).toBe("stun")
    ataxia.afflictions.stun = nil
    now = now + 0.5
    expect(Algedonic.timeloopShield()).toBe("sent")
    expect(count("touch shield")).toBe(1)
  end)

  it("paralysed or entangled nothing goes and nothing is stamped (tattoo record 1476: not useable)", function()
    for _, aff in ipairs({ "paralysis", "entangled" }) do
      fresh("Depthswalker")
      ataxia.afflictions.timeloop, ataxia.afflictions[aff] = true, true
      expect(Algedonic.timeloopShield()).toBe(aff)
      expect(count("touch shield")).toBe(0)
      ataxia.afflictions[aff] = nil
      now = now + 0.5
      expect(Algedonic.timeloopShield()).toBe("sent")
    end
  end)

  it("prone it goes through the basher's shield helper, without a flush, and not raw", function()
    fresh("Depthswalker")
    local flushes = {}
    ataxiaBasher_queueShield = function(flush) flushes[#flushes + 1] = flush; return true end
    ataxia.afflictions.timeloop, ataxia.afflictions.prone = true, true
    Algedonic.AntiDepthswalker()
    expect(#flushes).toBe(1)
    expect(flushes[1]).toBe(false)
    expect(count("touch shield")).toBe(0)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
