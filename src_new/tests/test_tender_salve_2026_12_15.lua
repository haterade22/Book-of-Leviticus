-- test_tender_salve_2026_12_15.lua -- burning under a permanent tenderskin (mnemosyne/024_Tender_Salve, the bash-set swap in 008).
-- The death of 2026-12-15 11:56:25 (ripple 52, Tenderised Flesh, robed dwarves; raw wade record 2026-12-15_105006_Runewarden):
-- every salve SSC applied printed "The pain of your burned skin meeting salve makes your head spin." and "Health lost: 920
-- (unblockable)."; burning was put out seven times in 16 s, and the eighth salve (692 at 692 health) killed us.
-- REAL code: ataxia/001, 002, 008, mnemosyne/024_Tender_Salve, and the triggers 151, 148, 351 and 719 through their own patterns. The game
-- is a small fake server: it keeps one priority table per set and answers each `curing priority` pair with its own line.
-- One shared Lua state: every global is restored at the end.

local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local ioExists = io.exists

local ok, err = pcall(function()

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local T151, T148 = TRG .. "mnemosyne/151_Tender_Salve_Pain.lua", TRG .. "mnemosyne/148_Burning_Tick.lua"
local T351, T719 = TRG .. "351_Health_Lost_By_Type.lua", TRG .. "719_Affliction_Set.lua"
local T150 = TRG .. "mnemosyne/150_Burning_Salved.lua"

local clock = 1000
local sent, rows, vitalsHandlers, lines = {}, {}, {}, {}
local game = { current = "bash", sets = { bash = {}, normal = {} } }

getEpoch = function() return clock end
tempTimer = function() return 1 end
killTimer = function() end
io.exists = function() return false end
registerAnonymousEventHandler = function(ev, fn)
  if ev == "gmcp.Char.Vitals" then vitalsHandlers[#vitalsHandlers + 1] = fn end
  return #vitalsHandlers
end
killAnonymousEventHandler = function() end
ataxiaEcho = function() end
cecho = function() end
ataxia_decision = function(sys, action, why) rows[#rows + 1] = { sys = sys, action = action, why = tostring(why) } end

-- The game: each command of a send in order (Mudlet splits on `;`).
send = function(cmd)
  sent[#sent + 1] = cmd
  for part in tostring(cmd):gmatch("[^;]+") do
    local to = part:match("^curingset switch (%S+)$")
    local rest = part:match("^curing priority (.+)$")
    if to then
      game.current = to
    elseif rest and not rest:match("^defence") then
      for aff, n in rest:gmatch("(%a+%d*) (%d+)") do
        game.sets[game.current][aff] = tonumber(n)
        lines[#lines + 1] = "You have set the '" .. aff .. "' affliction to the " .. n .. " priority."
      end
    end
  end
end

local function fire(path, text)
  local pats = TL.patterns(path)
  if not TL.anyMatches(pats, text) then return false end
  line, matches = text, TL.captures(pats, text)
  local okF, errF = pcall(dofile, path)
  line, matches = nil, nil
  if not okF then error(errF, 0) end
  return true
end
local function deliver(text)
  for _, p in ipairs({ T151, T148, T150, T351, T719 }) do fire(p, text) end
end
local function pump()
  while #lines > 0 do deliver(table.remove(lines, 1)) end
end

local perm = "Tenderised Flesh"
ataxia_permanentAff = function(a) return (a == "tenderskin" and perm) or nil end
local maxhp = 16467
local function prompt(hp, burningUp)
  ataxia.vitals.hp, ataxia.vitals.maxhp = hp, maxhp
  gmcp.Char.Vitals.hp, gmcp.Char.Vitals.maxhp = tostring(hp), tostring(maxhp)
  ataxia.afflictions.burning = burningUp and 1 or 0
  for _, fn in ipairs(vitalsHandlers) do fn("gmcp.Char.Vitals") end
end
local function lastSent() return sent[#sent] end
local function hasRow(part)
  for _, r in ipairs(rows) do if r.why:find(part, 1, true) or tostring(r.action):find(part, 1, true) then return true end end
  return false
end

ataxia = { settings = { bashcuring = { enabled = true, installed = true, active = true, setname = "bash", restoreTo = "normal" } },
           vitals = { hp = maxhp, maxhp = maxhp }, afflictions = {}, mnemosyne = {} }
ataxia.mnemosyne.swarm = { escapeLine = function() return 35 end }
ataxiaTemp = {}
gmcp = { Char = { Vitals = {} } }
classDetect = { state = { currentCuringset = "normal" } }
affed = function(what)
  local v = ataxia.afflictions[what]
  if type(v) == "number" then return v > 0 end
  return v ~= nil and v ~= false
end

for _, f in ipairs({ "ataxia/001_Default_Curing_Prios.lua", "ataxia/002_Prio_Management.lua",
                     "ataxia/008_Bash_Curing_Profile.lua", "mnemosyne/024_Tender_Salve.lua" }) do
  local okL, errL = pcall(dofile, SCR .. f)
  if not okL then error("failed to load " .. f .. ": " .. tostring(errL), 0) end
end
local T = ataxia.mnemosyne.tender
local PARK = "curing priority burning 26 burning2 26 burning3 26 burning4 26 burning5 26"
local BACK = "curing priority burning 9 burning2 9 burning3 9 burning4 9 burning5 9"
local function reset()
  ataxiaPrioSets.baseline.normal = {} -- the login read `normal`; no row in it differs from the package (2026-12-24)
  sent, rows, lines = {}, {}, {}
  ataxiaTemp.tenderSalve = nil
  ataxia.settings.bashcuring.swaps = {}
  ataxia.settings.bashcuring.active, ataxia.settings.bashcuring.away = true, nil
  ataxia.prioThrottle.commands, ataxia.prioThrottle.sentThisSecond, ataxia.prioThrottle.windowStart = {}, 0, 0
  game.current = "bash"
  perm = "Tenderised Flesh"
  clock = clock + 10
end

describe("the rule, on the death's own numbers (16,467 maximum, the escape line 35%)", function()
  local function f(t)
    local base = { perm = "Tenderised Flesh", hp = 16467, maxhp = 16467, escape = 35, painShare = T.PAIN_SHARE, burnCost = 0 }
    for k, v in pairs(t) do base[k] = v end
    return base
  end
  it("no permanent tenderskin: SSC cures burning as before", function()
    expect((T.decide(f({ perm = false })))).toBe(false)
  end)
  it("11:56:10.033, 15,618 health, the first tempest: burning stays (it has cost nothing yet)", function()
    local park, why = T.decide(f({ hp = 15618 }))
    expect(park).toBe(true)
    expect(why:find("burning has cost 0", 1, true) ~= nil).toBeTrue()
  end)
  it("11:56:25.719, 692 health: the salve would kill us (the killing blow), burning stays", function()
    local park, why = T.decide(f({ hp = 692, burnCost = 5000 }))
    expect(park).toBe(true)
    expect(why:find("would kill us", 1, true) ~= nil).toBeTrue()
  end)
  it("burning has cost one salve's pain (921 >= 921): cure it, at full health", function()
    expect((T.decide(f({ burnCost = 921 })))).toBe(false)
    expect((T.decide(f({ burnCost = 920 })))).toBe(true)
  end)
  it("the pain would take 6,000 health (36%) to 30%, below the escape line: burning stays", function()
    local park, why = T.decide(f({ hp = 6000, burnCost = 5000 }))
    expect(park).toBe(true)
    expect(why:find("below the escape line 35%", 1, true) ~= nil).toBeTrue()
  end)
  it("our health hidden, or our maximum unknown: burning stays", function()
    expect((T.decide(f({ hidden = true, burnCost = 5000 })))).toBe(true)
    expect((T.decide(f({ maxhp = 0, burnCost = 5000 })))).toBe(true)
  end)
end)

describe("on the bash set: the swap goes out, the game confirms it, and it comes back", function()
  it("the first prompt of the ripple parks every level of burning, in one write that only the bash door lets through", function()
    reset()
    prompt(16467, false)
    expect(lastSent()).toBe(PARK)
    expect(ataxia.settings.bashcuring.swaps.burning).toBe(26)
    pump()
    expect(game.sets.bash.burning5).toBe(26)
    expect(ataxiaTemp.tenderSalve.expect).toBeNil()
    expect(hasRow("burning stays")).toBeTrue()
    expect(hasRow("the game confirmed every burning level")).toBeTrue()
  end)
  it("the death's prompts (15,618 down to 692, burning up): burning is never given back, and nothing else is written", function()
    local n = #sent
    for _, hp in ipairs({ 15618, 14698, 13858, 11058, 10518, 9504, 8386, 7008, 2503, 1583, 671, 692 }) do
      clock = clock + 0.5
      prompt(hp, true)
      pump()
    end
    expect(#sent).toBe(n)
    expect(game.sets.bash.burning).toBe(26)
  end)
  it("the pain line and its row are read on the game's line: 920 of 16,467", function()
    deliver("The pain of your burned skin meeting salve makes your head spin.")
    deliver("Health lost: 920 (unblockable).")
    expect(ataxiaTemp.tenderSalve.pains).toBe(1)
    expect(math.floor(ataxiaTemp.tenderSalve.painShare * 10000)).toBe(558)
    -- an unblockable row with no pain line before it is a denizen's (the whistle)
    clock = clock + 1
    deliver("Health lost: 4508 (unblockable).")
    expect(ataxiaTemp.tenderSalve.pains).toBe(1)
  end)
  it("burning's ticks are counted on their line; when they have cost one salve, at full health, it is cured", function()
    local n0 = #sent
    for _ = 1, 19 do
      clock = clock + 10
      deliver("Flames lick around you - you are on fire!")
      deliver("Health lost: 46 (fire).")
      prompt(16467, true)
    end
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(874)
    expect(#sent).toBe(n0) -- 874 < 921: still parked, nothing new sent
    clock = clock + 10
    deliver("Flames lick around you - you are on fire!")
    deliver("Health lost: 47 (fire).")
    -- a denizen's fire row with no tick line before it does not count
    clock = clock + 1
    deliver("Health lost: 849 (fire).")
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(921)
    prompt(16467, true)
    expect(lastSent()).toBe(BACK)
    pump()
    expect(ataxia.settings.bashcuring.swaps.burning).toBeNil()
    expect(game.sets.bash.burning4).toBe(9)
    expect(hasRow("cure burning")).toBeTrue()
  end)
  it("SSC cured it: the count starts again and burning is parked again", function()
    clock = clock + 1
    prompt(15500, false)
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(0)
    expect(lastSent()).toBe(PARK)
    pump()
  end)
  it("the affix ends with the ripple: the set's own values go back", function()
    perm = nil
    clock = clock + 1
    prompt(16467, false)
    expect(lastSent()).toBe(BACK)
    pump()
    expect(#ataxia_bashSetSwapped()).toBe(0)
    local n = #sent
    clock = clock + 1
    prompt(16467, false)
    expect(#sent).toBe(n) -- nothing up, nothing waits: no write
  end)
end)

describe("one salve takes one stack (review M3; the raw wade record 2026-12-15_105006 at 11:25:03 to 11:25:05.791)", function()
  it("ticks paid for one salve; it took one of four stacks: burning stays parked and the count starts from what is left", function()
    reset()
    prompt(16467, true); pump()
    expect(lastSent()).toBe(PARK)
    for _ = 1, 20 do
      clock = clock + 10
      deliver("Flames lick around you - you are on fire!")
      deliver("Health lost: 47 (fire).")
    end
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(940)
    prompt(16467, true)
    expect(lastSent()).toBe(BACK) -- 940 >= 921: one salve is bought
    pump()
    -- the game: "-aff burning (4)", "+aff burning (3)", the salve, and its lines
    clock = clock + 0.2
    deliver("The fires consuming you diminish somewhat.")
    deliver("The pain of your burned skin meeting salve makes your head spin.")
    deliver("Health lost: 920 (unblockable).")
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(19)
    expect(hasRow("a salve took one stack of burning, not all")).toBeTrue()
    clock = clock + 0.3
    prompt(15547, true) -- three stacks are still up
    expect(lastSent()).toBe(PARK)
  end)
  it("the last stack goes out: the count is 0", function()
    ataxiaTemp.tenderSalve.burnCost = 500
    deliver("The raging fire about your skin goes out.")
    expect(ataxiaTemp.tenderSalve.burnCost).toBe(0)
  end)
end)

describe("the review's other points", function()
  it("H1: a login switch to normal while the bash profile holds shuts the door: no burning write lands in normal", function()
    reset()
    enableV3, sendGMCP, ataxiaToggle = function() end, function() end, function() end
    dofile(SCR .. "login/001_Login_Function.lua")
    ataxia_loginCuringsetNormal()
    expect(game.current).toBe("normal")
    local n = #sent
    prompt(16467, true); pump()
    for i = n + 1, #sent do expect(sent[i]:find("burning", 1, true)).toBeNil() end
    expect(game.sets.normal.burning4).toBeNil()
    expect(hasRow("the server is on the normal set")).toBeTrue()
  end)
  it("H2: the answers to the restore that goes out before the switch to a class set are not learnt as its own values", function()
    reset()
    prompt(16467, true); pump()
    game.sets.runewarden = { burning4 = 6 }
    ataxiaPrioSets.unknown = nil
    ataxiaPrioSets.baseline.runewarden = { burning4 = 6 }
    ataxia.settings.bashcuring.restoreTo = "runewarden"
    classDetect.state.currentCuringset = "runewarden"
    ataxia_bashProfileOff()
    pump()
    expect(game.sets.bash.burning4).toBe(9)
    expect(ataxiaPrioSets.baseline.runewarden.burning4).toBe(6)
    classDetect.state.currentCuringset = "normal"
    ataxia.settings.bashcuring.restoreTo = "normal"
  end)
  it("L8: a confirmation that names a stack with a space ends the swap", function()
    reset()
    ataxia.settings.bashcuring.swaps = { burning4 = 26 }
    ataxia_bashSetConfirmed("burning (4)", 9)
    expect(ataxia.settings.bashcuring.swaps.burning4).toBeNil()
  end)
  it("L9: a bash set cloned from a class set: its own value is that set's, and unknown means no swap", function()
    reset()
    ataxia.settings.bashcuring.clonedFrom = "runewarden"
    ataxiaPrioSets.baseline.runewarden = { burning = 7 }
    expect(ataxia_bashSetOwn("burning")).toBe(7)
    expect(ataxia_bashSetOwn("burning2")).toBe(7)
    expect(ataxia_bashSetOwn("burning4")).toBe(9) -- the delta was written over the clone
    ataxiaPrioSets.baseline.runewarden = nil
    local okS, why = ataxia_bashSetSwap(T.BURN_NAMES, 26)
    expect(okS).toBeNil()
    expect(why:find("no value of its own", 1, true) ~= nil).toBeTrue()
    ataxia.settings.bashcuring.clonedFrom = nil
  end)
  it("L10: a give-up ends with the permanent tenderskin (no run: it used to last the session)", function()
    reset()
    ataxiaTemp.tenderSalve = { gaveUp = true, burnCost = 0, ticks = 0 }
    perm = nil
    prompt(16467, false)
    expect(ataxiaTemp.tenderSalve.gaveUp).toBeNil()
  end)
end)

describe("the waits and the guards", function()
  it("a write the game does not confirm in 3 s goes out again, and stops after three tries", function()
    reset()
    prompt(16467, false)
    expect(lastSent()).toBe(PARK)
    lines = {} -- the game's lines are lost
    clock = clock + 1; prompt(16467, false)
    expect(#sent).toBe(1)
    clock = clock + 3; prompt(16467, false)
    clock = clock + 0.1; prompt(16467, false)
    expect(hasRow("sent again")).toBeTrue()
    expect(#sent).toBe(2)
    lines = {}
    clock = clock + 3.2; prompt(16467, false); clock = clock + 0.1; prompt(16467, false)
    lines = {}
    clock = clock + 3.2; prompt(16467, false); clock = clock + 0.1; prompt(16467, false)
    expect(hasRow("confirmed no burning write in 3 tries")).toBeTrue()
    local n = #sent
    clock = clock + 5; prompt(16467, false)
    expect(#sent).toBe(n)
  end)
  it("only the base confirmed (the stacked names' lines are not captured): the write stands, nothing is resent", function()
    reset()
    prompt(16467, false)
    pump()
    -- no wait was left: every level answered on the fake server; now drop the stacked lines on purpose
    perm = nil; clock = clock + 1; prompt(16467, false)
    for i = #lines, 1, -1 do if not lines[i]:find("'burning' ", 1, true) then table.remove(lines, i) end end
    pump()
    clock = clock + 3.5; prompt(16467, false)
    expect(hasRow("the base was confirmed, so the write stands")).toBeTrue()
  end)
  it("N1: the game answers only the base; one stack goes, and the park goes out on the very next prompt, not 3 s later", function()
    reset()
    local function baseOnly() for i = #lines, 1, -1 do if not lines[i]:find("'burning' ", 1, true) then table.remove(lines, i) end end end
    prompt(16467, true); baseOnly(); pump()
    expect(lastSent()).toBe(PARK)
    ataxiaTemp.tenderSalve.burnCost = 940 -- the ticks have paid for one salve
    clock = clock + 1; prompt(16467, true)
    expect(lastSent()).toBe(BACK)
    baseOnly(); pump()
    -- 11:25:04.618 in the raw wade record: the salve balance is back about 1 s after the last one
    clock = clock + 0.2
    deliver("The fires consuming you diminish somewhat.")
    deliver("The pain of your burned skin meeting salve makes your head spin.")
    deliver("Health lost: 920 (unblockable).")
    clock = clock + 0.3; prompt(15547, true)
    expect(lastSent()).toBe(PARK)
  end)
  it("N1: a write in the other direction does not wait for the answer to the last one", function()
    reset()
    prompt(16467, true)
    lines = {} -- no answer at all
    ataxiaTemp.tenderSalve.burnCost = 940
    clock = clock + 0.5; prompt(16467, true)
    expect(lastSent()).toBe(BACK)
  end)
  it("the throttle is full this second: nothing is queued on the bash set, the next prompt tries again", function()
    reset()
    ataxia.prioThrottle.windowStart, ataxia.prioThrottle.sentThisSecond = clock, 4
    prompt(16467, false)
    expect(#sent).toBe(0)
    expect(#ataxia.prioThrottle.commands).toBe(0)
    expect(hasRow("the priority throttle is full this second")).toBeTrue()
    clock = clock + 1.1
    prompt(16467, false)
    expect(lastSent()).toBe(PARK)
  end)
  it("the bash guard still drops every other stored write on the bash set, and the bash door is shut off it", function()
    reset()
    expect(ataxia_sendCuringPriority("curing priority burning 26")).toBeNil()
    ataxia.settings.bashcuring.active = false
    expect(ataxia_sendCuringPriority("curing priority burning 26", false, true)).toBeNil()
    expect(#sent).toBe(0)
  end)
  it("leaving the bash set puts our swaps back in the same send, before the switch", function()
    reset()
    prompt(16467, false)
    pump()
    ataxia_bashProfileOff()
    expect(sent[#sent - 1]).toBe(BACK .. ";curingset switch normal")
    expect(lastSent()).toBe("curing priority list") -- the release reads the set it goes to (2026-12-25)
    pump()
    expect(game.sets.bash.burning).toBe(9)
    expect(game.current).toBe("normal")
  end)
  it("coming back to the bash set puts back a swap the game never confirmed back (a restart mid-wade)", function()
    reset()
    ataxia.settings.bashcuring.active = false
    ataxia.settings.bashcuring.swaps = { burning = 26, burning5 = 26 }
    ataxia_bashProfileOn()
    expect(sent[1]).toBe("curingset switch bash;curing priority burning 9 burning5 9")
  end)
  it("a class switch while bashing: the swaps go back first, and no swap is written while we are away", function()
    reset()
    prompt(16467, false)
    pump()
    ataxiaPrioSets.unknown = nil
    ataxia_switchCuringsetSend("serpent", "normal")
    expect(lastSent()).toBe(BACK .. ";curingset switch serpent")
    local okS, why = ataxia_bashSetSwap(T.BURN_NAMES, 26)
    expect(okS).toBeNil()
    expect(why:find("serpent", 1, true) ~= nil).toBeTrue()
  end)
  it("the bash set's own value of a level with no row is its family's base, as SSC answers it", function()
    expect(ataxia_bashSetOwn("burning2")).toBe(9)
    expect(ataxia_bashSetOwn("burning5")).toBe(9)
    expect(ataxia_bashSetOwn("paralysis")).toBe(2)
  end)
end)

end)

io.exists = ioExists
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
