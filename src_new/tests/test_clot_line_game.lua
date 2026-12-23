--- test_clot_line_game.lua -- the player's clot line against a small simulated game (v4.7.682).
---
--- Corruption turns the game's clotting off (`curing clotat 9999`), and its end must give the player's own number back, whatever
--- happens in between. Each review of this code found a sequence that lost it, so this file makes the sequences: the real 018 and 004 play
--- against a game that holds ONE clot number and takes commands in order, with a delay each way (0 to 3 s), link drops that the client
--- notices late, restarts, reloads, corruptions that overlap, fights, tumbles, numbers that the player types and files that cannot be
--- deleted. The seed is fixed. After each sequence the world gets quiet for two minutes; then the game must hold the player's number,
--- or 100 with the message when this client never knew it. Never 9999: that is clotting off.
--- On the code of a1d5049d (before the confirmation, the link handler and the proof rule of the rows) it finds lost numbers at once.

require("mock_mudlet")

local SEQUENCES = 5000
local SEED = 20261215
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realSave, realLoad, realExists, realRemove, realContains = table.save, table.load, io.exists, os.remove, table.contains

local ok, err = pcall(function()

-- A generator of our own: math.random gives other numbers on another platform.
local x = SEED
local function rnd() x = (x * 16807) % 2147483647; return x / 2147483647 end
local function pick(list) return list[1 + math.floor(rnd() * #list)] end
local function between(a, b) return a + rnd() * (b - a) end

-- The time line: events sorted by time, then by the order in which they were made.
local clock, queue, made, trace
local function at(t, fn)
  made = made + 1
  local e = { t = t, i = made, fn = fn }
  local k = #queue
  while k > 0 and queue[k].t > t do k = k - 1 end
  table.insert(queue, k + 1, e)
  return e
end
local function note(...) trace[#trace + 1] = string.format("%7.2f ", clock - 1000) .. string.format(...) end

local G       -- the game: clot, player (the last number of his that it took), corrupted, link, upTo (arrival order, each way)
local C       -- the client: up, epoch, known (a number seen or typed since its start), typed (his last one), said;
              -- G.filed: the client that turned the clotting off knew the number
local files
local linkUp

local function delay() -- 0 to 3 s each way, and now and then far more
  local r = rnd()
  return r < 0.6 and between(0, 0.3) or r < 0.98 and between(0, 3) or between(3, 12)
end

local function toClient(fn)
  local link = G.link
  if not link then return end
  G.upTo.down = math.max(G.upTo.down, clock + delay())
  at(G.upTo.down, function() if G.link == link and C.up then fn() end end)
end

local BLOCK = { "Curing Status:", string.rep("-", 78), "Sipping:                   Yes", "Sip health at:             80%", false,
                "Clot to:                   0 bleeding", string.rep("-", 78) }
local function block(n)
  note("client reads Clot at: %d", n)
  if n ~= 9999 then C.known = true end
  for _, row in ipairs(BLOCK) do
    line = row or ("Clot at:                   " .. n .. " bleeding")
    ataxia_curingStatusRow(line)          -- trigger curing/003
    if ataxiaTemp.curingStatusGag and row ~= BLOCK[1] then ataxia_curingStatusGagLine() end
  end
end

local function arrives(cmd, typed, knew)
  local n = tonumber(cmd:match("^curing clotat (%d+)$"))
  if n then
    if n ~= 9999 then G.filed = nil elseif G.clot ~= 9999 then G.filed = knew end
    G.clot = n
    if typed or n == C.typed then G.player = n end        -- his own send, or ours that repeats one of his that a dead link took
    note("game: clotat %d%s", n, typed and " (the player)" or "")
  elseif cmd == "curing status" then
    local now = G.clot
    toClient(function() block(now) end)
  end
end
local typing = false
send = function(cmd)
  note("%s sends %s%s", typing and "player" or "client", cmd, G.link and "" or " (dead link)")
  local link, typed, knew = G.link, typing, C.known
  if link then
    G.upTo.up = math.max(G.upTo.up, clock + delay())
    at(G.upTo.up, function() if G.link == link or G.last == link then arrives(cmd, typed, knew) end end)
  end
  ataxia_hiddenHpSent(cmd)                -- Mudlet raises sysDataSendRequest inside send()
end

getEpoch = function() return clock end
tempTimer = function(sec, fn)
  local epoch, t = C.epoch, {}
  at(clock + sec, function() if not t.dead and C.up and C.epoch == epoch then fn() end end)
  return t
end
killTimer = function(t) if type(t) == "table" then t.dead = true end end
tempLineTrigger, killTrigger = function() return 1 end, function() end
deleteLine, isPrompt = function() end, function() return false end
ataxiaEcho = function(m)
  if tostring(m):find("the number before it is not known", 1, true) then
    C.said = true
    note("client says that it does not know the number")
    if C.known or G.filed then C.saidWrong = true end     -- this client knew it, or the one that sent the 9999 did: it is in the file
  end
end
for _, f in ipairs({ "cecho", "ataxia_boxEcho", "ataxia_lockBreak", "expandAlias" }) do _G[f] = function() end end
ataxia_stackAff = function() return nil end
raiseEvent = function() end
function table.contains(t, v)
  if type(t) ~= "table" then return false end
  for _, y in pairs(t) do if y == v then return true end end
  return false
end
table.save = function(p, t) local c = {}; for k, v in pairs(t) do c[k] = v end; files[p] = c end
table.load = function(p, t) for k, v in pairs(files[p]) do t[k] = v end end
io.exists = function(p) return files[p] ~= nil end
os.remove = function(p) if rnd() < 0.1 then return nil, "in use" end files[p] = nil; return true end
Algedonic = setmetatable({ mystack = {} }, { __index = function() return function() end end })
ataxiaNDB_getClass = function() return "" end
zgui, partyrelay, target = nil, nil, nil
gmcp = { Char = { Afflictions = {}, Vitals = {}, Status = { class = "Serpent" } } }
ataxiaTemp, bashStats = {}, {}
ataxiaBasher = { enabled = false }
ataxia = { settings = {}, vitals = {}, afflictions = {}, defences = {} }
ataxia.mnemosyne = { swarm = { moveLocked = function() return ataxiaTemp.tumbleDir ~= nil end } }

local load018 = assert(loadfile(SCR .. "basher/018_Hidden_Health.lua"))
dofile(SCR .. "004_Aff_gains_losses.lua")
load018()

-- What the game tells the client, through the real handlers of 004.
local function tellGain() note("client: corruption on us"); gmcp.Char.Afflictions = { Add = { name = "corruption" } }; gotAff() end
local function tellLoss() note("client: corruption gone"); gmcp.Char.Afflictions = { Remove = { "corruption" } }; lostAff() end
local function tellList(on)
  note("client: list %s corruption", on and "with" or "without")
  gmcp.Char.Afflictions = { List = on and { { name = "corruption" } } or {} }
  afflictionList()
end

local function connect()
  G.links = G.links + 1
  G.link, G.last = G.links, nil                            -- a new login ends the old one: no command of it comes after this
  G.upTo.up, G.upTo.down = clock, clock
  note("link up")
  if ataxia_clotLinkDown then ataxia_clotLinkDown() end    -- its handler of sysConnectionEvent
  local on = G.corrupted
  toClient(function() tellList(on) end)
end
linkUp = function(after)
  local epoch = C.epoch
  at(clock + after, function() if C.epoch == epoch and C.up and not G.link then connect() end end)
end

local ACT = {}
function ACT.gain() G.corrupted = true; toClient(tellGain) end
function ACT.loss() if G.corrupted then G.corrupted = false; toClient(tellLoss) end end
function ACT.flicker() ACT.gain(); at(clock + between(0, 2), ACT.loss); at(clock + between(0, 3), ACT.gain) end
function ACT.type()
  if not C.up then return end
  local n = pick({ 30, 60, 80, 100, 250, 12000 })
  C.typed, C.known, typing = n, true, true
  send("curing clotat " .. n)
  typing = false
end
function ACT.ask() if C.up then typing = true; send("curing status"); typing = false end end
function ACT.drop()
  if not (G.link and C.up) then return end
  note("link drops")
  G.link, G.last = nil, nil                                -- everything under way is lost, both ways
  local epoch = C.epoch
  at(clock + between(0, 3), function()                     -- the client notices later: what it sent meanwhile is lost
    if C.epoch ~= epoch or not C.up then return end
    note("client notices")
    if ataxia_clotLinkDown then ataxia_clotLinkDown() end  -- its handler of sysDisconnectionEvent
    linkUp(between(1, 15))
  end)
end
function ACT.restart()
  if not C.up then return end
  note("client restarts")
  G.last, G.link = (rnd() < 0.5) and G.link or nil, nil    -- its last commands can still arrive
  C.up, C.epoch, C.known = false, C.epoch + 1, false
  at(clock + between(2, 15), function()
    C.up = true
    ataxiaTemp, bashStats, ataxia.afflictions = {}, {}, {}
    load018()
    connect()
  end)
end
function ACT.reload() if C.up then note("reload"); load018() end end
function ACT.fight() bashStats.lastDamageAt = clock end
function ACT.tumble()
  if not C.up then return end
  ataxiaTemp.tumbleDir = "n"
  local epoch = C.epoch
  at(clock + 4, function() if C.epoch == epoch then ataxiaTemp.tumbleDir = nil end end)
end
function ACT.claim() if C.up then ataxia_curingStatusWanted() end end
local NAMES = { "gain", "gain", "gain", "loss", "loss", "loss", "flicker", "type", "type", "ask", "drop", "restart", "reload", "fight", "tumble",
                "claim", "claim" }

local function play(untilT)
  while queue[1] and queue[1].t <= untilT do
    local e = table.remove(queue, 1)
    clock = math.max(clock, e.t)
    e.fn()
  end
  clock = math.max(clock, untilT)
end

local function sequence()
  clock, queue, made, trace, files = 1000, {}, 0, {}, {}
  local n = pick({ 30, 60, 80, 100, 250, 12000 })
  G = { clot = n, player = n, corrupted = false, links = 0, upTo = { up = 0, down = 0 } }
  C = { up = true, epoch = 1, known = false }
  if rnd() < 0.05 then G.clot, G.player = 9999, nil end    -- an older client left its 9999, and nobody knows the number
  ataxiaTemp, bashStats, ataxia.afflictions = {}, {}, {}
  load018()
  note("the game holds %d", G.clot)
  connect()
  local t = clock
  for _ = 1, 4 + math.floor(rnd() * 12) do
    t = t + (rnd() < 0.6 and between(0, 4) or between(4, 40))
    local name = pick(NAMES)
    at(t, function() ACT[name]() end)
  end
  play(t + 30)
  ACT.loss()                                               -- then it gets quiet: no fault, no corruption, a claim now and then
  for k = 1, 8 do at(clock + 15 * k, ACT.claim) end
  play(clock + 125)
  local mine = G.clot ~= 9999 and (G.clot == G.player or G.clot == C.typed)
  if mine or (G.clot == 100 and C.said) then
    if C.saidWrong then return "it says that the number is not known, and it was" end
    local believed = ataxia_clotLine()                     -- what the tower's waits read
    if believed and believed ~= G.clot then return "the game holds " .. G.clot .. ", and the client believes " .. believed end
    if ataxiaTemp.clotHeld and not ataxiaTemp.clotHeld.done then return "the client still holds a number back" end
    return nil
  end
  return "the game holds " .. G.clot .. ", the player's number is " .. tostring(G.player)
end

describe("the player's clot line against a simulated game", function()
  it(SEQUENCES .. " sequences of corruption, link drops, restarts, typed numbers and delays: his number is there at the end", function()
    local bad, first = 0, nil
    for i = 1, SEQUENCES do
      local why = sequence()
      if why then
        bad = bad + 1
        if not first or #trace < first.n then first = { n = #trace, text = "sequence " .. i .. ": " .. why .. "\n" .. table.concat(trace, "\n") } end
      end
    end
    if bad > 0 then error(bad .. " of " .. SEQUENCES .. " sequences lose the number. The shortest:\n" .. first.text, 0) end
  end)
end)

end)

table.save, table.load, io.exists, os.remove, table.contains = realSave, realLoad, realExists, realRemove, realContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
