--- test_tekura_defence.lua -- our defence against a Tekura monk (the class build of 2026-12-17). Delays, not stops:
-- * restoration to the ARMS just before his upper break (defence/001, the arms plan): his torso wrench then finds one arm
--   whole, so it does not prone us with bruised ribs (records 861, 868). The legs rule of v4.7.562 keeps working, and
--   goes first.
-- * prone on a bad leg before a Tekura: the legs get the salve first (003_Kill_Alarms, Algedonic.AntiTekura), since a
--   backbreaker needs us prone (record 868) and the stand needs both legs (kb/afflictions/limb-damage.md).
-- The REAL limb counter (self_limb_tracking/002), its reactions (004), the priorities (algedonic 001), the kill alarms
-- (003) and the rule (defence/001) on the rows of our logs, as test_prerestore.lua. Each case names its break-back (each
-- was reverted on 2026-12-17 and the case failed). Every global this file changes is restored at the end.

local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local mockSend = send

local LEVI = "src_new/scripts/levi_ataxia/levi/"
local now, boxes, handler

local function fresh(facing, o)
  o = o or {}
  mock.reset()
  -- Our own capture: a file that ran before this one may have left `send` replaced (the unit run's LEAK list).
  send = function(cmd) mock.sent_commands[#mock.sent_commands + 1] = cmd end
  now, boxes, handler = 1000, {}, nil
  target = "Murray"
  ataxia = { settings = { separator = ";" }, afflictions = {}, defences = {}, bals = { used = {} }, parrying = {} }
  ataxiaTemp, ataxiaBasher = {}, { enabled = false }
  ataxiaDanger, zgui, shikudostance, ataxiaOpponent = nil, nil, nil, o.opponent
  classDetect = { state = { attackerClass = o.attackerClass or facing, attackerName = "Murray" } }
  getEpoch = function() return now end
  cecho = function() end
  ataxiaEcho = function() end
  ataxia_boxEcho = function(s) boxes[#boxes + 1] = s end
  tempTimer, killTimer = function() return 1 end, function() return true end
  killAnonymousEventHandler = function() end
  registerAnonymousEventHandler = function(e, f)
    if e == "self limb threshold" then handler = f end
    return 1
  end
  raiseEvent = function(e, ...)
    if e == "self limb threshold" and handler then handler(e, ...) end
  end
  affed = function(a) local v = ataxia.afflictions[a]; return v and v ~= 0 or false end
  ataxia_facingClass = function() return facing end
  ataxia_partyCallAllowed = function() return false end
  ataxia_updateSelfLimbWindow, partyrelay, ataxia_heartseedFake = function() end, false, function() end
  selfLimbDamage = { config = { guiWindow = false, criticalAlerts = false, warningAlerts = false, bothArmsFlee = false } }
  Algedonic = { whatcures = { kelp = { "weariness", "asthma" } } }
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
  dofile(LEVI .. "levi_scripts/algedonic_defense_1.0/003_Kill_Alarms.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/002_Track_The_Damage.lua")
  dofile(LEVI .. "ataxia/self_limb_tracking/004_Defensive_Reactions.lua")
  dofile(LEVI .. "levi_scripts/defence/001_Pre_Apply.lua")
end

-- Modelled on kb/raw/logs/2026-11-01_unknown_earthlord-vs-blademaster_loss_OwkA-G99.txt ("you perceive that").
local function hit(limb, pct)
  ataxia_parseLimbDamageLine("As Murray strikes you, you perceive that he has dealt " .. pct .. "% damage to your " .. limb .. ".")
end
local function both(a, b)
  for _ = 1, 5 do hit(a, "16.8"); hit(b, "16.8") end -- 84% each, and the next hit breaks
  mock.sent_commands = {}
end
local ARMS, LEGS = "curing queue insert 1 restoration to arms", "curing queue insert 1 restoration to legs"
local function count(cmd)
  local n = 0
  for _, c in ipairs(mock.sent_commands) do if c == cmd then n = n + 1 end end
  return n
end
local function prios()
  local out = {}
  for _, c in ipairs(mock.sent_commands) do out[#out + 1] = c:match("^curing prioaff (%w+)$") end
  return table.concat(out, ",")
end

local ok, err = pcall(function()

describe("restoration to the arms before a Tekura's upper break (defence/001, the arms plan)", function()
  -- Break-back: take the arms row out of PLANS: nothing goes on.
  it("a Monk, both arms one hit from a break: the arms restoration once, with its box", function()
    fresh("Monk")
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(true)
    expect(count(ARMS)).toBe(1)
    expect(boxes[1]:find("TEKURA", 1, true) ~= nil).toBeTrue()
    expect(ataxiaTemp.preRestore.where).toBe("arms")
  end)
  it("not against another class, and not against a Monk with a staff (Shikudo)", function()
    fresh("Blademaster")
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(false)
    fresh("Monk", { attackerClass = "Shikudo" })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(false)
    expect(count(ARMS)).toBe(0)
  end)
  -- Break-back: worksOn returning true always: the arms salve goes while he works on the legs.
  it("with the opponent model: only while he works on our arms (limbPace)", function()
    local pace = nil
    fresh("Monk", { opponent = { limbPace = function(_, limb) return limb:find("arm") and pace or nil end } })
    both("left arm", "right arm")
    expect(ataxia_preRestore()).toBe(false)
    expect(ataxia_preRestoreHeld(nil)).toBe("left leg holds") -- the legs rule's own reason is unchanged
    pace = 2.5
    expect(ataxia_preRestore()).toBe(true)
  end)
  it("both legs and both arms one hit away: the legs first, as before", function()
    fresh("Monk")
    for _ = 1, 5 do hit("left arm", "16.8"); hit("right arm", "16.8"); hit("left leg", "16.8"); hit("right leg", "16.8") end
    mock.sent_commands = {}
    expect(ataxia_preRestore()).toBe(true)
    expect(count(LEGS)).toBe(1)
    expect(count(ARMS)).toBe(0)
  end)
  -- Break-back: ataxia_salveWentOn comparing with "legs" only: our arms salve is taken out of the queue after 2 s.
  it("the arms salve went on: it is not taken out of the queue", function()
    fresh("Monk")
    both("left arm", "right arm")
    ataxia_preRestore()
    ataxia_salveWentOn("arms")
    for _ = 1, 12 do ataxia_preRestore(); now = now + 0.25 end
    expect(count("curing queue remove restoration to arms")).toBe(0)
  end)
end)

describe("prone on a bad leg before a Tekura: the legs first (Algedonic.AntiTekura)", function()
  -- Break-back: AntiShikudo without the AntiTekura call: no slot, no box.
  it("prone with a damaged leg: the slot for that leg and one box; standing gives it back", function()
    fresh("Monk")
    ataxia.afflictions.prone, ataxia.afflictions.damagedleftleg = true, true
    Algedonic.Prioritize()
    expect(prios()).toBe("damagedleftleg")
    expect(#boxes).toBe(1)
    expect(boxes[1]:find("BACKBREAKER", 1, true) ~= nil).toBeTrue()
    ataxia_onPrioSlot("damagedleftleg", true)
    ataxia.afflictions.prone = nil
    mock.sent_commands = {}
    Algedonic.Prioritize()
    expect(prios()).toBe("none")
  end)
  it("the worst leg first: mangled before damaged", function()
    fresh("Monk")
    ataxia.afflictions.prone, ataxia.afflictions.damagedleftleg, ataxia.afflictions.mangledrightleg = true, true, true
    Algedonic.Prioritize()
    expect(prios()).toBe("mangledrightleg")
  end)
  it("not against a Shikudo, and not standing", function()
    fresh("Monk", { attackerClass = "Shikudo" })
    ataxia.afflictions.prone, ataxia.afflictions.damagedleftleg = true, true
    Algedonic.Prioritize()
    expect(prios()).toBe("")
    fresh("Monk")
    ataxia.afflictions.damagedleftleg = true
    Algedonic.Prioritize()
    expect(prios()).toBe("")
    expect(#boxes).toBe(0)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
