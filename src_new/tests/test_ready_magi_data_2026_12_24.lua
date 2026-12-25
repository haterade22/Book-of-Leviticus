--- test_ready_magi_data_2026_12_24.lua -- a Magi's figures: his attack costs equilibrium.
---   1. the class DPS row closes on "Equilibrium used" (basher/022, trigger curing_bals/014);
---   2. the wade log counts HELLFUMES, whose cost line stands before its damage (mnemosyne/020).
--- REAL code: basher/022, mnemosyne/020, triggers 350, curing_bals/014, magi_offense_tracking/019 and 020.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return (s:gsub("\r\n", "\n")) end
local function body(p) return assert((loadstring or load)(read(TRIG .. p):match("%]%]%-%-\n(.*)$"))) end

local ok, err = pcall(function()

local dealt, used = body("350_Damage_Dealt.lua"), body("curing_bals/014_Recovery_Used.lua")
local fumes, fireProc = body("magi_offense_tracking/019_Hellfumes_Cast.lua"), body("magi_offense_tracking/020_Evocation_Fire_Proc.lua")

local function feed(l)
  local n, kind = l:match("^Damage dealt: (%d+) %(([^)]+)%)%.$")
  if n then matches = { l, n, kind }; return dealt() end
  local what, sec = l:match("^(%a+) used: ([%d.]+)s%.$")
  if what then matches = { l, what, sec }; return used() end
  if l:find("^You coax an absolutely foul") then return fumes() end
  if l:find("^Elemental Fire manifests") then return fireProc() end
end

local function world(class)
  getEpoch = function() return 70000 end
  cecho = function() end
  selectCurrentLine, fg, resetFormat, deselect = function() end, function() end, function() end, function() end
  ataxiaEcho, leviHighlight = function() end, nil
  gmcp = { Char = { Status = { class = class }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = { num = 1 } } }
  ataxia = { settings = { separator = ";" }, vitals = {}, afflictions = {}, mnemosyne = {} }
  ataxiaTemp, ataxiaBasher = {}, { enabled = true, inMnemosyne = true }
  bashStats = { totalDamage = 0 }
  ataxia_noteRecovery, apostate, ataxiaBoonUse, ataxiaWades, ataxiaWhy, ataxiaTargetPrio = nil, nil, nil, nil, nil, nil
  ataxiaBasher_magiSurgeHit, ataxiaBasher_rageProbeHit, ataxiaBasher_bardBackHit, bashStats_recordDamage, bashStats_baseHit = nil, nil, nil, nil, nil
  ataxiaAttackDps = nil
  dofile(SCR .. "basher/022_Attack_DPS.lua")
end

local function row(name)
  for _, r in ipairs(ataxiaAttackDps.rows()) do
    if r[1] == name then return math.floor(r[2]), r[3] end
  end
  return "none"
end
local function hit(n) feed("Damage dealt: " .. n .. " (fire).") end

describe("the class DPS row of a Magi", function()
  it("his Equilibrium used closes the round; a Balance used drops the open one", function()
    world("Magi")
    hit(700); feed("Equilibrium used: 2.00s.")
    hit(900); feed("Balance used: 1.0s.")            -- a tumble
    hit(100); feed("Equilibrium used: 2.00s.")
    local dps, uses = row("Magi")
    expect(uses).toBe(2); expect(dps).toBe(200)      -- (700 + 100) / 4
  end)
  it("HELLFUMES: its damage and the next cast's, one cost line for both, are left out", function()
    world("Magi")
    hit(700); feed("Equilibrium used: 2.00s.")
    for _, l in ipairs({ "You coax an absolutely foul-smelling cloud of air from the bowels of the earth.", "Equilibrium used: 3.12s." }) do feed(l) end
    hit(6612); hit(700); feed("Equilibrium used: 1.56s.")
    hit(500); feed("Equilibrium used: 2.00s.")
    local dps, uses = row("Magi")
    expect(uses).toBe(2); expect(dps).toBe(300)      -- (700 + 500) / 4
  end)
  it("a named attack (claw) of a Magi costs balance", function()
    world("Magi")
    ataxiaAttackDps.onAttack("You rake your claws across a rat, tearing deeply.")
    hit(900); feed("Equilibrium used: 0.78s."); feed("Balance used: 1.8s.")
    local dps, uses = row("claw")
    expect(uses).toBe(1); expect(dps).toBe(500)
  end)
  it("another class is as before: Balance used closes once, Equilibrium used does nothing", function()
    world("Serpent")
    hit(900); feed("Equilibrium used: 0.78s."); hit(100); feed("Balance used: 2.0s.")
    local dps, uses = row("Serpent")
    expect(uses).toBe(1); expect(dps).toBe(500)
    expect(read(TRIG .. "825_Balance_Used.lua"):find("ataxiaAttackDps%.on")).toBeNil()   -- one caller
  end)
end)

describe("the wade log counts a Magi's HELLFUMES", function()
  local function run(first)
    world("Magi")
    dofile(SCR .. "mnemosyne/020_Wade_Log.lua")
    ataxiaWades.onUsed("Balance"); ataxiaWades.closePrompt()   -- the ripple is open before its first round
    ataxiaWades.onRound("hellfumes", "cast hellfumes")
    if first then feed(first) end
    local n = 0
    for l in (read("kb/raw/live/hellfumes_evocation_2026-11-27.txt") .. "\n"):gmatch("(.-)\n") do
      n = n + 1
      if n >= 12 and n <= 16 then feed(l) end
    end
    ataxiaWades.closePrompt()
    local o, pas = ataxiaTemp.wadeLog.rip.out, 0
    for _, v in pairs(o.pas) do pas = pas + v end
    return o, pas
  end
  it("in the order of the capture: one attack, nothing passive, its proc once", function()
    local o, pas = run()
    expect(o.atk).toBe(1); expect(o.eq).toBe(1); expect(pas).toBe(0); expect(o.pdmg).toBe(6678)
    expect(o.procs["Evocation of Fire"]).toBe(1); expect(o.pk.hellfumes[1]).toBe(1)
  end)
  it("with a battlerage hit before it in the same block: the same", function()
    local o, pas = run("Damage dealt: 300 (magical).")
    expect(o.atk).toBe(1); expect(pas).toBe(0); expect(o.pdmg).toBe(6978)
    expect(o.procs["Evocation of Fire"]).toBe(1)
  end)
  it("a quake's cost line stands behind its damage: unchanged", function()
    world("Magi")
    dofile(SCR .. "mnemosyne/020_Wade_Log.lua")
    ataxiaWades.onUsed("Balance"); ataxiaWades.closePrompt()
    ataxiaWades.onRound("quake", "cast quake")
    hit(4000); feed("Equilibrium used: 3.00s."); hit(50); ataxiaWades.closePrompt()
    local o = ataxiaTemp.wadeLog.rip.out
    expect(o.atk).toBe(1); expect(o.pdmg).toBe(4000); expect(o.pas.fire).toBe(50)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
