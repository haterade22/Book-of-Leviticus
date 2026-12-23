-- test_infernal_rounds_2026_12_18.lua -- the Infernal (and the Paladin and Unnamable on the knight keys) on round aliases.
--
-- Every Infernal round was a `;` chain behind `queue addclear freestand` (knightSendAttack, dwc/001), so Mudlet queued its
-- first command alone and the attack went raw. Loads the REAL dispatchers (dwc/001, 002_2L, 002_Group_Lock, 004), the REAL
-- `ff` key, the REAL send wrapper (misc_scripts/031) and the REAL round shim (ataxia/003). One shared Lua state: every
-- global replaced here is restored at the end.

require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local LS = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"

local ok, err = pcall(function()

local clock, HELD, sent, echoes = 5000, {}, {}, {}
getEpoch = function() return clock end
tempTimer, killTimer = function() return 1 end, function() end
registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() end
cecho, echo, decho, expandAlias = function() end, function() end, function() end, function() end
ataxiaEcho = function(s) echoes[#echoes + 1] = s end
ataxia_echoOnChange, ataxiaWhy, ataxiaGroupLock, ataxiaBasher = nil, nil, nil, { enabled = false }
table.contains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
haveAff = function(a) return HELD[a] and true or false end
haveAffV3 = haveAff
getAffProbabilityV3 = function(a) return HELD[a] and 1 or 0 end
getStateProbabilityV3 = function() return 0 end
checkAffList = function(l, n) local c = 0; for _, a in ipairs(l) do if HELD[a] then c = c + 1 end end return c >= n end
getLockingAffliction, checkTargetLocks = function() return nil end, function() end
affed, canBals = function() return false end, function() return true end
ataxia_selfLimbBroken = nil
ataxiaTables = { limbData = { dwcSlash = 12 } }
target = "Archaeon"
ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, playersHere = { "Archaeon" } }
ataxiaTemp, tAffs, lb = {}, {}, {}
gmcp = { Char = { Status = { class = "Infernal" }, Vitals = { bal = "1", eq = "1" } }, Room = {} }

ataxia_sendWrapped, ataxia_rawSend, ataxia_proneShieldFilter, ataxia_roundDeliver = nil, nil, nil, nil
-- The client's own send: it splits the separator as Mudlet does, so a raw chain shows as separate commands.
send = function(c) for p in tostring(c):gmatch("[^;]+") do sent[#sent + 1] = p end end
dofile(SCR .. "ataxia/003_Queueing_Related.lua")
dofile(SCR .. "misc_scripts/031_Traits.lua")
dofile(SCR .. "class_things/008_Bisect_Threshold.lua")
dofile(LS .. "dwc/001_Infernal_DWC_Vivisect.lua")
dofile(LS .. "dwc/002_Infernal_DWC_Vivisect_2L.lua")
dofile(LS .. "dwc/002_Infernal_Group_Lock.lua")
dofile(LS .. "dwc/004_Infernal_Prefarar.lua")

local W1, W2, AXE = "scimitar388157", "scimitar405320", "battleaxe507123"
local function fresh(opts)
  opts = opts or {}
  clock = clock + 100
  sent, echoes, HELD, tAffs = {}, {}, {}, {}
  for _, a in ipairs(opts.held or {}) do HELD[a] = true; tAffs[a] = true end
  target, engaged = "Archaeon", opts.engaged ~= false
  ataxia.settings = { separator = ";", roundDelivery = opts.raw and { infernal = "raw" } or nil,
    traits = { list = { ["health inspector"] = true } } } -- the ASSESS gate of 031 lets the reading through
  ataxia.vitals = { hpp = 90, eq = opts.eq ~= false, bal = true }
  ataxia.afflictions = opts.prone and { prone = true } or {}
  ataxia.playersHere = { "Archaeon" }
  ataxia.retardation, retardDropDetectionTimer = opts.slow or nil, opts.slow and 1 or nil
  gmcp.Char.Status.class = opts.class or "Infernal"
  ataxiaTemp = { traitGateSaid = true, lastAssess = opts.health or 90, lastAssessWho = "Archaeon", lastAssessAt = clock }
  ataxiaTemp.wieldedItems = { ["388157"] = "a scimitar", ["405320"] = "a scimitar" }
  if opts.hands then ataxiaTemp.wieldedItems = opts.hands end
  for _, d in ipairs({ infernalDWC, infernalDWC2L }) do
    d.state.attackInFlight, d.state.riftlockMode, d.state.executeStep = false, opts.riftlock or false, 0
    d.config.weapon1, d.config.weapon2, d.config.battleaxe = W1, W2, AXE
  end
  infernalGroupLock.config.weapon1, infernalGroupLock.config.weapon2 = W1, W2
  infernalPF.state.attackInFlight, infernalPF.state.initialized, infernalPF.state.lastTarget = false, true, target
  local l = opts.limbs or 10
  lb = { Archaeon = { hits = { ["left leg"] = l, ["right leg"] = l, ["left arm"] = l, ["right arm"] = l, head = 10, torso = 10 } } }
end
local function has(s, p) return tostring(s):find(p, 1, true) ~= nil end
local function all() return table.concat(sent, " | ") end

-- What may go out for one alias round: at most one setalias, one queue line that names the alias, and nothing raw.
local function aliasBody(where)
  local body, queue, other
  for _, c in ipairs(sent) do
    local b = c:match("^setalias lv%a+ (.+)$")
    if b then body = b
    elseif c:match("^queue addclear %a+ lv%a+$") then queue = c
    elseif not c:match("^clearqueue") then other = c end
  end
  if other or not body or not queue then error((where or "") .. ": not one alias round: " .. all(), 2) end
  return body, queue
end

local BUILDERS = {
  { "001 prep", infernalDWCVivisect, {}, "dsl " },
  { "001 rebounding", infernalDWCVivisect, { held = { "rebounding" } }, "rsl " },
  { "001 shield", infernalDWCVivisect, { held = { "shield" } }, "rsl " },
  { "001 damage kill", infernalDWCVivisect, { health = 30 }, "arc Archaeon" },
  { "001 vivisect", infernalDWCVivisect, { limbs = 120 }, "vivisect Archaeon" },
  { "001 riftlock", infernalDWCVivisect, { riftlock = true }, "dsl " },
  { "001 limbs prepped", infernalDWCVivisect, { limbs = 95 }, "Archaeon" },
  { "2L prep", infernalDWC2LVivisect, {}, "dsl " },
  { "2L shield", infernalDWC2LVivisect, { held = { "shield" } }, "rsl " },
  { "2L damage kill", infernalDWC2LVivisect, { health = 30 }, "arc Archaeon" },
  { "2L vivisect", infernalDWC2LVivisect, { limbs = 120 }, "vivisect Archaeon" },
  { "2L limbs prepped", infernalDWC2LVivisect, { limbs = 95 }, "Archaeon" },
  { "group lock", infernalGroupLockAttack, {}, "dsl " },
  { "group lock shield", infernalGroupLockAttack, { held = { "shield" } }, "rsl " },
  { "prefarar undeaf", infernalPFOffense, { held = { "deafness" } }, "dsl " },
  { "prefarar shield", infernalPFOffense, { held = { "shield" } }, "rsl " },
  { "prefarar kill", infernalPFOffense, { held = { "sensitivity" } }, "arc Archaeon prefarar" },
}
local function with(opts, extra)
  local o = {}
  for k, v in pairs(opts) do o[k] = v end
  for k, v in pairs(extra) do o[k] = v end
  return o
end

describe("Infernal rounds go as one alias", function()
  -- Break-back: take `infernal` out of ROUND_DEFAULT_ALIAS: every builder sends its chain raw.
  it("every round builder of every spec sends one alias and one queue line, engaged or not", function()
    for _, b in ipairs(BUILDERS) do
      for _, eng in ipairs({ true, false }) do
        fresh(with(b[3], { engaged = eng }))
        b[2]()
        local body, queue = aliasBody(b[1])
        if not has(body, b[4]) then error(b[1] .. ": no attack in " .. body, 0) end
        expect(#body <= ataxia_roundMaxText()).toBeTrue()
        expect(queue).toBe("queue addclear freestand lvfreestand")
        expect(has(body, "engage Archaeon")).toBe(not eng)
      end
    end
  end)

  it("`aconfig rounds raw` still sends the old line", function()
    fresh({ raw = true, health = 30 })
    infernalDWCVivisect()
    expect(sent[1]).toBe("queue addclear freestand quash Archaeon")
    expect(sent[2]).toBe("arc Archaeon")
    -- raw keeps the old order with equilibrium down too
    fresh({ raw = true, health = 30, eq = false })
    infernalDWCVivisect()
    expect(sent[1]).toBe("queue addclear freestand quash Archaeon")
    fresh({ raw = true, prone = true })
    infernalDWCVivisect()
    expect(has(all(), "stand |")).toBe(false)
  end)

  -- Break-back: drop the prone line of knightSendAttack: the alias waits on `freestand`, which never fires while prone.
  it("prone: the round stands us up first and waits on free", function()
    fresh({ prone = true })
    infernalDWCVivisect()
    local body, queue = aliasBody()
    expect(body:sub(1, 6)).toBe("stand/")
    expect(queue).toBe("queue addclear free lvfree")
  end)

  -- Break-back: infernalDWC.finisher returns the QUASH line always: the ARC waits for QUASH's equilibrium.
  it("the damage kill with equilibrium down: the ARC goes alone on the balance queue, not under a shield", function()
    for _, d in ipairs({ infernalDWCVivisect, infernalDWC2LVivisect }) do
      fresh({ health = 30, eq = false, engaged = false })
      d()
      local body, queue = aliasBody()
      expect(body:sub(1, 12)).toBe("arc Archaeon")
      expect(has(body, "quash")).toBe(false)
      expect(has(body, "engage")).toBe(false)
      expect(engaged).toBe(false)
      expect(queue).toBe("queue addclear bal lvbal")
      fresh({ health = 30, eq = false, held = { "shield" } })
      d()
      expect(has(aliasBody(), "quash Archaeon/arc Archaeon")).toBeTrue()
    end
  end)

  -- Break-back: drop arcBlocked(): on the balance queue the ARC goes while we are down or held, and is refused.
  it("prone or held with equilibrium down: the round waits on its usual queue", function()
    for _, aff in ipairs({ "prone", "paralysis", "webbed", "entangled", "transfixation" }) do
      fresh({ health = 30, eq = false })
      ataxia.afflictions[aff] = true
      infernalDWCVivisect()
      local body, queue = aliasBody(aff)
      expect(has(body, "quash Archaeon/arc Archaeon")).toBeTrue()
      expect(queue).toBe(aff == "prone" and "queue addclear free lvfree" or "queue addclear freestand lvfreestand")
    end
  end)
end)

describe("a slowed Infernal round sends its attack", function()
  -- Break-back: take `hellforge` out of ROUND_SLOW_SKIP (the undercut sends the invest), or ROUND_SLOW_EQ_OPENER.
  it("every builder: the one command is the attack, or the opener while its equilibrium is up", function()
    for _, b in ipairs(BUILDERS) do
      fresh(with(b[3], { slow = true, hands = { ["388157"] = "a", ["405320"] = "b", ["507123"] = "c" } }))
      b[2]()
      local body = aliasBody(b[1])
      local word = body:match("^%S+")
      local fine = { dsl = true, rsl = true, arc = true, vivisect = true, undercut = true, quash = true, battlecry = true }
      if has(body, "/") or not fine[word] then error(b[1] .. ": slowed round sends " .. body, 0) end
    end
  end)

  it("with equilibrium down the ARC goes, not the refused opener", function()
    fresh({ slow = true, eq = false, held = { "sensitivity" } })
    infernalPFOffense()
    expect(aliasBody()).toBe("arc Archaeon prefarar")
  end)

  -- Break-back: the old trailing-number pattern: `wield battleaxe507123 left` is passed over and the undercut is refused.
  it("the battleaxe is wielded first when it is not in hand", function()
    fresh({ slow = true, limbs = 95 })
    infernalDWC.state.focusLeg = "left"
    knightSendAttack("wield " .. AXE .. " left;hellforge invest exploit;undercut Archaeon left leg;assess Archaeon")
    expect(aliasBody()).toBe("wield " .. AXE .. " left")
  end)
end)

describe("a round over the cap is made shorter before it goes raw", function()
  local LONG = "wield right " .. W1 .. ";wield left " .. W2 .. ";wipe " .. W1 .. ";wipe " .. W2
    .. ";hellforge invest exploit;dsl Archaeon left arm exploit vernalius;assess Archaeon;engage Archaeon"

  -- Break-back: drop the roundFit call in roundPlan: the round goes raw.
  it("both weapons in hand: the wields go, the rest of the round stays as it is", function()
    fresh()
    send("queue addclear freestand " .. LONG)
    expect(aliasBody()).toBe("wipe 388157/wipe 405320/hellforge invest exploit/dsl Archaeon left arm exploit vernalius"
      .. "/assess Archaeon/engage Archaeon")
    expect(#echoes).toBe(0)
  end)

  -- Break-back: drop the held wields before the numbers: GMCP still names the scimitar that the axe took the place of.
  it("the numbers alone make it fit: the wields stay, also when both weapons read as in hand", function()
    fresh()
    knightSendAttack("wield right " .. W1 .. ";wield left " .. W2 .. ";wipe " .. W1 .. ";wipe " .. W2
      .. ";dsl Archaeon right arm epteth epseth;assess Archaeon")
    expect(aliasBody()).toBe("wield right 388157/wield left 405320/wipe 388157/wipe 405320/dsl Archaeon right arm epteth epseth"
      .. "/assess Archaeon")
  end)

  -- Break-back: leave the queue at `freestand`: the raw line's `stand` waits for us to stand.
  it("prone and still too long for an alias: the raw line stands up on `free`", function()
    fresh()
    ataxia.afflictions.prone = true
    knightSendAttack("dsl Archaeon " .. ("x"):rep(150))
    expect(has(table.concat(sent, "|"), "queue addclear free stand")).toBeTrue()
  end)

  it("a weapon not in hand: the wields stay, and the items go by number alone", function()
    fresh({ hands = { ["388157"] = "a scimitar" } })
    knightSendAttack("wield right " .. W1 .. ";wield left " .. W2 .. ";wipe " .. W1 .. ";wipe " .. W2
      .. ";dsl Archaeon left arm exploit curare;assess Archaeon")
    expect(aliasBody()).toBe("wield right 388157/wield left 405320/wipe 388157/wipe 405320/dsl Archaeon left arm exploit curare"
      .. "/assess Archaeon")
  end)

  it("still over: the ASSESS goes and the player is told once", function()
    for i = 1, 2 do
      if i == 1 then fresh({ hands = {} }) else sent = {} end
      knightSendAttack("wield right " .. W1 .. ";wield left " .. W2 .. ";wipe " .. W1 .. ";wipe " .. W2
        .. ";hellforge invest exploit;dsl Archaeon left arm exploit vernalius;assess Archaeon")
      if i == 1 then
        local body = aliasBody()
        expect(has(body, "assess")).toBe(false)
        expect(has(body, "dsl Archaeon left arm exploit vernalius")).toBeTrue()
      end
      expect(#echoes).toBe(1)
      expect(has(echoes[1], "without its ASSESS")).toBeTrue()
    end
  end)

  it("a round inside the cap is not changed", function()
    fresh()
    send("queue addclear free wield " .. W1 .. ";dsl Archaeon curare;assess Archaeon")
    expect(aliasBody()).toBe("wield " .. W1 .. "/dsl Archaeon curare/assess Archaeon")
  end)
end)

describe("the shared knight keys", function()
  local function key(file)
    local f = assert(io.open(AL .. file, "r")); local s = f:read("*a"); f:close()
    return assert((loadstring or load)(assert(s:match("%]%]%-%-\r?\n(.*)$")), file))
  end
  -- Break-back: take `paladin` and `unnamable` out of ROUND_DEFAULT_ALIAS, or put `queue addclear free;stand` back.
  it("ff: Paladin, Unnamable, Infernal and Runewarden send the combination in one alias, in every branch", function()
    local ff = key("snb/001_Slice_Combo_Bay_Bay.lua")
    snbsoftlock, shieldstrike = function() svenom1 = "curare" end, function() sstrike = "high" end
    ataxia_bisectReady = function() return false end
    for _, class in ipairs({ "Paladin", "Unnamable", "Infernal", "Runewarden" }) do
      for _, held in ipairs({ {}, { "asthma" }, { "asthma", "slickness" }, { "asthma", "slickness", "paralysis" }, { "rebounding" } }) do
        fresh({ class = class, held = held })
        ferocity_full = true
        ff()
        local body
        for _, c in ipairs(sent) do body = c:match("^setalias lvfree (.+)$") or body end
        if not body or not has(body, "combination Archaeon") then error(class .. ": " .. all(), 0) end
        expect(sent[#sent]).toBe("queue addclear free lvfree")
      end
    end
  end)

  -- Break-back: put one `free;stand` back, also in a branch that no state above reaches. The shim does not match it.
  it("no shared knight key sends a queue type with a `;` behind it", function()
    for _, file in ipairs({ "snb/001_Slice_Combo_Bay_Bay.lua", "snb/002_Target_Slice.lua" }) do
      local f = assert(io.open(AL .. file, "r")); local s = f:read("*a"); f:close()
      expect(s:find("queue addclear free stand;", 1, true) ~= nil).toBeTrue()
      expect(s:find("queue addclear%a* %a+;")).toBeNil()
    end
  end)
end)

end)
if not ok then it("the Infernal rounds suite loads", function() error(err, 0) end) end

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
