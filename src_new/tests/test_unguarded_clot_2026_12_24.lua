-- test_unguarded_clot_2026_12_24.lua -- one test for each rule of basher/018 that no test guarded (board q24, ledger T133): the clot line that corruption
-- takes and gives back, the answer to CURING STATUS, and the damage rate for the time in which our health is hidden.
-- How the list was made: test_unguarded_rules_2026_12_24.lua. REAL code: basher/018; the file, the timers and the sends are stubs.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realExists, realSave, realLoad = io.exists, table.save, table.load

local clock, sent, timers, deleted, files = 50000, {}, {}, 0, {}
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho, leviEcho = cecho, cecho
ataxia_decision = function() end
tempTimer = function(sec, fn) timers[#timers + 1] = { at = clock + sec, fn = fn }; return #timers end
killTimer = function(id) if timers[id] then timers[id].dead = true end return true end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() return true end
tempLineTrigger = function() return 7 end
killTrigger = function() end
deleteLine = function() deleted = deleted + 1 end
isPrompt = function() return false end
getMudletHomeDir = function() return "home" end
io.exists = function(p) return files[p] ~= nil end
table.save = function(p, t) files[p] = t end
table.load = function(p, t) for k, v in pairs(files[p] or {}) do t[k] = v end end
gmcp = { Char = { Vitals = {}, Status = {} }, Room = { Info = { num = 1, details = {} } } }
ataxia = { settings = { sipping = {} }, vitals = {}, afflictions = {}, defences = {} }
ataxiaBasher = { enabled = true, inMnemosyne = false }
ataxiaTemp = {}
mnemBravado, ataxiaBasher_bravado = nil, nil

local ok, err = pcall(function()
dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/018_Hidden_Health.lua")

local function world()
  clock = clock + 1000
  sent, timers, deleted, files = {}, {}, 0, {}
  ataxiaTemp = {}
  ataxia.afflictions = {}
end
-- The timers that are due within `sec`, in their order.
local function run(sec)
  local stop = clock + sec
  for _ = 1, 50 do
    local best
    for _, t in ipairs(timers) do if not t.dead and t.at <= stop and (not best or t.at < best.at) then best = t end end
    if not best then break end
    best.dead = true
    clock = math.max(clock, best.at)
    best.fn()
  end
  clock = stop
end
local function count(cmd) local n = 0 for _, c in ipairs(sent) do if c == cmd then n = n + 1 end end return n end
-- The game's answer to one CURING STATUS.
local function answer(n)
  ataxia_curingStatusRow("Curing Status:")
  ataxia_curingStatusRow("Clot at:                   " .. n .. " bleeding")
end
local function typed(cmd) ataxia_hiddenHpSent(cmd) end

describe("corruption takes the clot line and gives it back", function()
  it("a second hold keeps the number, and asks nothing", function()
    world()
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxia_clotHold()
    expect(count("curing clotat 9999")).toBe(2)
    expect(count("curing status")).toBe(0)
    ataxia_clotRestore()
    expect(sent[#sent]).toBe("curing clotat 400")
    world() -- the number is not known: the game is asked once, then our 9999 goes
    ataxia_clotHold()
    local waiting = #timers
    ataxia_clotHold()
    expect(#timers).toBe(waiting)
    run(30)
    expect(count("curing status")).toBe(1)
    expect(count("curing clotat 9999")).toBe(1)
    ataxia_clotHold()
    expect(count("curing status")).toBe(1)
    expect(count("curing clotat 9999")).toBe(2)
  end)
  it("nothing held: nothing goes back", function()
    world()
    expect((ataxia_clotRestore())).toBe(false)
    expect(#sent).toBe(0)
  end)
  it("the corruption ends before the answer: no 9999 goes out later", function()
    world()
    ataxia_clotHold()
    local late = timers[#timers].fn
    ataxia_clotRestore()
    late() -- the timer that was already due
    run(30)
    expect(count("curing clotat 9999")).toBe(0)
  end)
  it("the number that we gave back last is used when the next corruption finds none", function()
    world()
    ataxiaTemp.clotHeld, ataxiaTemp.clotFileRead = { before = 500, done = true }, true
    ataxia_clotHold()
    run(30) -- no answer
    expect(count("curing clotat 9999")).toBe(1)
    ataxia_clotRestore()
    run(30)
    expect(count("curing clotat 500")).toBe(1)
    expect(count("curing clotat 100")).toBe(0)
  end)
  it("is remembered as the last number when it went back", function()
    world()
    ataxiaTemp.clotHeld, ataxiaTemp.clotFileRead = { before = 500 }, true
    ataxia_clotRestore()
    expect(sent[#sent]).toBe("curing clotat 500")
    expect(ataxiaTemp.clotLast).toBe(500)
  end)
  it("the game is asked after it went back, until its answer confirms it", function()
    world()
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxia_clotRestore()
    run(30)
    local asked = count("curing status")
    expect(asked > 0).toBe(true)
    world()
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxia_clotRestore()
    local look = timers[#timers].fn
    ataxia_askCuringStatus(0, true)
    answer(400)
    expect(ataxiaTemp.clotHeld).toBeNil()
    asked = count("curing status")
    look()
    expect(count("curing status")).toBe(asked)
  end)
end)

describe("the clot line in the game's CURING STATUS", function()
  it("the player's word after the ask is newer than its answer", function()
    world()
    ataxia_askCuringStatus(0, true)
    typed("curing clotat 700")
    answer(500)
    expect((ataxia_clotLine())).toBe(700)
  end)
  it("our 9999 did not reach the game: its number is the one that goes back", function()
    world()
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxia.afflictions.corruption = true
    ataxia_askCuringStatus(0, true)
    answer(500)
    expect(ataxiaTemp.clotHeld.done).toBeNil()
    ataxia_clotRestore()
    expect(sent[#sent]).toBe("curing clotat 500")
  end)
  it("9999 while corruption is on us, and we hold nothing (a reload): it is ours, and its end gives the last number back", function()
    world()
    ataxiaTemp.clotLast = 500
    ataxia.afflictions.corruption = true
    ataxia_askCuringStatus(0, true)
    answer(9999)
    expect(count("curing clotat 500")).toBe(0)
    ataxia.afflictions.corruption = nil
    ataxia_clotRestore()
    expect(sent[#sent]).toBe("curing clotat 500")
    world() -- one that we hold already keeps its own number
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxiaTemp.clotLast = 777
    ataxia.afflictions.corruption = true
    ataxia_askCuringStatus(0, true)
    answer(9999)
    ataxia_clotRestore()
    expect(sent[#sent]).toBe("curing clotat 400")
  end)
  it("9999 that we hold, with the end of the corruption not told yet: we wait", function()
    world()
    typed("curing clotat 400")
    ataxia_clotHold()
    ataxia_askCuringStatus(0, true)
    answer(9999)
    expect(count("curing clotat 400")).toBe(0)
    expect(ataxiaTemp.clotHeld.before).toBe(400)
  end)
  it("the player's own 9999 stays", function()
    world()
    typed("curing clotat 9999")
    ataxia_askCuringStatus(0, true)
    answer(9999)
    run(30)
    expect(count("curing clotat 100")).toBe(0)
    expect(count("curing clotat 9999")).toBe(0) -- nor is it sent again
    expect((ataxia_clotLine())).toBe(9999)
  end)
end)

describe("the answer to our own CURING STATUS is not shown", function()
  it("within its time; an answer that comes late is", function()
    world()
    ataxia_askCuringStatus(0, true)
    ataxia_curingStatusRow("Curing Status:")
    expect(deleted).toBe(1)
    world()
    ataxia_askCuringStatus(0, true)
    clock = clock + 11
    ataxia_curingStatusRow("Curing Status:")
    expect(deleted).toBe(0)
    expect(ataxiaTemp.curingStatusGag).toBeNil()
  end)
  it("ends at the prompt, and takes no line when none is open", function()
    world()
    line = "Clot at:                   400 bleeding"
    ataxia_curingStatusGagLine()
    expect(deleted).toBe(0)
    ataxia_askCuringStatus(0, true)
    ataxia_curingStatusRow("Curing Status:")
    ataxia_curingStatusGagLine()
    expect(deleted).toBe(2)
    isPrompt = function() return true end
    ataxia_curingStatusGagLine()
    isPrompt = function() return false end
    expect(ataxiaTemp.curingStatusGag).toBeNil()
    expect(deleted).toBe(2)
  end)
end)

describe("the damage rate that we measure while our health is visible", function()
  local function tick(gap)
    clock = clock + gap
    bashStats.lastDamageAt = clock
    ataxia_hiddenHpTick()
    return ataxiaTemp.hiddenRate and ataxiaTemp.hiddenRate.sec or 0
  end
  local function fight()
    world()
    bashStats = {}
    gmcp.Char.Vitals = { hp = "8000", maxhp = "10000", mp = "5000", maxmp = "5000" }
    ataxia.vitals = { hp = 8000, maxhp = 10000, hpp = 80 }
    tick(0)
  end
  it("one step adds 5 s at most: a missed prompt is no combat", function()
    fight()
    expect(tick(2)).toBe(2)
    expect(tick(60)).toBe(7)
  end)
  it("remembers 180 s, and the damage shrinks with them", function()
    fight()
    ataxiaTemp.hiddenRate = { dmg = 18000, sec = 180 }
    expect(tick(5)).toBe(180)
    expect(ataxiaTemp.hiddenRate.dmg < 18000).toBe(true)
  end)
  it("a line with no damage in it changes nothing", function()
    fight()
    local asked = 0
    ataxia_famineHungerCheck = function() asked = asked + 1 end
    ataxia_hiddenHpTyped("0", "cutting")
    expect(asked).toBe(0)
    ataxia_hiddenHpTyped("10", "cutting")
    expect(asked).toBe(1)
    ataxia_famineHungerCheck = nil
  end)
end)

describe("the clot line: the last two rules", function()
  it("a corruption that can ask nobody sends its 9999 at once; behind a tumble it waits and asks again", function()
    world()
    ataxiaTemp.statusUnanswered = 99
    ataxia_clotHold()
    expect(count("curing status")).toBe(0)
    expect(count("curing clotat 9999")).toBe(1)
    world()
    local flying = true
    ataxia.mnemosyne = { swarm = { moveLocked = function() return flying end } }
    ataxia_clotHold()
    expect(count("curing clotat 9999")).toBe(0)
    flying = false
    run(3.1)
    expect(count("curing status")).toBe(1)
    expect(count("curing clotat 9999")).toBe(0)
    answer(400)
    expect(count("curing clotat 9999")).toBe(1)
    ataxia.mnemosyne = nil
  end)
  it("the player's own 9999, given back after a corruption: the game's answer ends our hold", function()
    world()
    typed("curing clotat 9999")
    ataxia_clotHold()
    ataxia_clotRestore()
    expect(ataxiaTemp.clotHeld ~= nil).toBe(true)
    clock = clock + 1
    ataxia_askCuringStatus(0, true)
    answer(9999)
    expect(ataxiaTemp.clotHeld).toBeNil()
  end)
end)

describe("the estimate while our health is hidden", function()
  local function hidden(old)
    world()
    bashStats = {}
    ataxiaBasher.inMnemosyne = true
    gmcp.Char.Vitals = { hp = "10000", maxhp = "10000", mp = "5000", maxmp = "5000" }
    ataxia.vitals = { hp = 10000, maxhp = 10000, hpp = 100 }
    ataxia.afflictions = { recklessness = true }
    ataxiaTemp.hpTrusted = old and { at = clock - old, hp = 3000, max = 10000 } or nil
    return ataxia_hiddenHpTick()
  end
  it("starts from the last reading, however old, and from 50% with none", function()
    expect(hidden(10).hp).toBe(3000)
    expect(hidden(600).hp).toBe(3000)
    expect(hidden().hp).toBe(5000)
  end)
  it("a tick of the inferno goes to the damage alarm too, and the estimate never goes under 1", function()
    hidden(10)
    local got = {}
    ataxiaBasher_recordIncoming = function(n) got[#got + 1] = n end
    ataxiaTemp.infernoHits = { 2000 }
    ataxia_hiddenHpInferno()
    expect(got[1]).toBe(2000)
    expect(ataxiaTemp.hiddenHp.hp).toBe(1000)
    ataxia_hiddenHpInferno()
    expect(ataxiaTemp.hiddenHp.hp).toBe(1)
    ataxiaBasher_recordIncoming = nil
    ataxiaBasher.inMnemosyne = false
  end)
end)

end)

io.exists, table.save, table.load = realExists, realSave, realLoad
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
