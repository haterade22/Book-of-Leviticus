--[[mudlet
type: script
name: Lag
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- LAG -- how long the game took to answer us, and how much of that was our own client.
--
-- The maintainer, 2026-12-15: a system that "factors in other variables like lag, latency". This file only MEASURES.
-- No rule reads it yet. It runs while the recorder (026) records a fight or a wade, and it sends nothing.
--
-- WHAT getNetworkLatency() MEANS (Mudlet 5.1.1, src/ctelnet.cpp:118-137, 1981-2042, 6022). The time from the first write
-- that still waits to the NEXT data of any kind from the game. Not the answer of a command: a write that the game does not
-- answer (a GMCP message, a keep-alive) is timed against the next line that happens to come, so an idle client read 1.869 s
-- minutes after 0.050 s. Mudlet drops a reading when its event loop stood still for more than 0.25 s, and gives up after
-- 10 s; the old number then stays, with no sign that it is old. And sysDataSendRequest comes BEFORE the write, so a
-- handler of that event reads the send before this one. So it is kept here as a note (`mud`) and never as the lag.
--
-- TWO TIMES FOR A SEND:
--   own  from the send to the line that answers THAT command ("queue add free ne" -> "[System]: Added NE to your free
--        queue."). This is the number that the statistics use. It holds the trip there and back, the game's own work,
--        and the wait behind our other sends (`burst` = sends in the BURST s before it).
--   any  from the oldest send that waits to the first line of a later packet. In a fight that line is mostly somebody
--        else's: in our fight logs 6,400 of 17,003 "first lines" came within 0.02 s, which no answer can do. A lower bound
--        in a fight, too long in an idle room. Kept beside `own`, never mixed with it.
--
-- WHEN IS AN `own` TIME THROWN AWAY? In each of these cases we cannot prove it, so it is a row ("L not ...") and no number:
--   twice     two commands with these words wait: the answer can belong to either. Both go.
--   busy      our own client was at work (below).
--   late      it took SPIKE s or more, and the game sent other lines in that time: the link was fine, the game was slow to
--             take this command. A link that stands still sends nothing, so a long time counts only after silence.
--   clock     less than 0 s, or more than GIVE_UP: the clock of the computer was set.
--   first     the first answer of its kind in a session: no beat ran yet, so nobody watched our client.
--
-- OUR CLIENT, APART FROM THE NETWORK (`busy`). Two clocks, and the larger one counts:
--   pass  from the first event of a packet that we see (its gmcp, or its first line) to the next turn of the event loop
--         (tempTimer 0): our handlers.
--   beat  a timer of BEAT s while a command waits. When it is more than SLACK s late, nothing in the client ran in that time.
-- A sample with more than SLACK s of a late beat, or more than STALL_OWN s of pass, says nothing about the network. What stays
-- unseen: a stall that is shorter than BEAT + SLACK (0.07 s) and falls between two beats. A time can be that much too long.
--
-- ataxiaLag (never saved; seconds; nil = not known yet):
--   last, at     the newest `own` time, and when the answer came
--   median, p95  of the last KEEP `own` samples; n = how many of them there are
--   spike        false, or { since, worst }: since the send whose answer took SPIKE s or more AND three times the median, with
--                silence. It is known when that answer comes, and not before: an unanswered command proves no lag.
--   any          { last, median, p95, n }: the same for `any`
--   stall        { last, worst, at, n }: the times that our own client took more than STALL s
--   thrown       how many answers we threw away
--   mudlet       getNetworkLatency() at the last sample, for comparison only
--
-- ROWS for the recorder (L.emit): "L own <ms> busy <ms> burst <n> mud <ms> | <command>", "L not <why> <ms> busy <ms> | <command>",
-- "L any <ms> n <sends>", "S <ms> pass|beat" for a stall, "L spike ..." and "L spike over ...".

ataxiaLag = type(ataxiaLag) == "table" and ataxiaLag or {}
ataxiaLagMeter = ataxiaLagMeter or {}
local L = ataxiaLagMeter

L.KEEP = 60        -- samples behind the median and the p95
L.STALL = 0.1      -- seconds of our own work that are a stall
L.STALL_OWN = 0.05 -- seconds of our own work that make a sample useless for the network
L.BEAT = 0.05      -- the period of the beat
L.SLACK = 0.02     -- a timer that is this late is on time
L.BURST = 0.15     -- sends within this many seconds before a send delay its answer (kb/curing/server-side-curing.md)
L.GIVE_UP = 10     -- a command with no answer after this long is dropped
L.MAX_WAIT = 60    -- commands that wait at most
L.SPIKE = 0.5      -- seconds; no shorter answer is a spike

local function now() return (getEpoch and getEpoch()) or os.time() end

local SHAPE = { wait = true, own = true, any = true, proven = true }
local function st()
  ataxiaTemp = ataxiaTemp or {}
  local m = ataxiaTemp.lagMeter
  if type(m) ~= "table" then m = {}; ataxiaTemp.lagMeter = m end
  for k in pairs(SHAPE) do m[k] = m[k] or {} end
  m.pass, m.busy, m.late = m.pass or 0, m.busy or 0, m.late or 0
  return m
end

-- A timer runs outside the recorder's pcall, so it takes the recorder's fault rule with it.
local function guarded(fn)
  return function()
    if ataxiaFight and ataxiaFight.safely then ataxiaFight.safely("lag", fn) else pcall(fn) end
  end
end

local function row(kind, text) if L.emit then L.emit(kind, text) end end
local function ms(sec) return string.format("%d", math.floor(sec * 1000 + 0.5)) end

-- The middle and the 95th percentile of a list that stays in its order.
local function spread(list)
  local s = {}
  for i = 1, #list do s[i] = list[i] end
  table.sort(s)
  local n = #s
  local mid = (n % 2 == 1) and s[(n + 1) / 2] or (s[n / 2] + s[n / 2 + 1]) / 2
  return mid, s[math.max(1, math.ceil(n * 0.95))], n
end

local function keep(list, v)
  list[#list + 1] = v
  if #list > L.KEEP then table.remove(list, 1) end
  return spread(list)
end

local function stall(sec, what)
  local s = ataxiaLag.stall or { n = 0, worst = 0 }
  s.last, s.at, s.n, s.worst = sec, now(), s.n + 1, math.max(s.worst, sec)
  ataxiaLag.stall = s
  row("S", ms(sec) .. " " .. what)
end

-- The pass: opened by the first event of a packet, closed by the next turn of the event loop.
local function openPass(m, t)
  if m.passAt or not tempTimer then return end
  m.passAt = t
  m.pass = m.pass + 1
  m.passT = tempTimer(0, guarded(function() L.closePass() end))
end

function L.closePass()
  local m = st()
  m.passT = nil
  if not m.passAt then return end
  local sec = now() - m.passAt
  m.passAt = nil
  if sec < 0 or sec > L.GIVE_UP then return end                        -- the clock was set
  m.busy = m.busy + sec
  if sec > L.STALL then stall(sec, "pass") end
end

-- How late the beat is at this moment: time in which nothing in the client ran. 0 when none is due.
local function overdue(m, t)
  local late = m.beatDue and t - m.beatDue or 0
  return late > L.SLACK and late <= L.GIVE_UP and late or 0
end

local function arm(m)
  if m.beatDue or not tempTimer then return end
  for i = #m.wait, 1, -1 do
    if m.proven[m.wait[i].kind] then                                   -- with CONFIG SHOWQUEUEALERTS OFF no answer ever comes
      m.beatDue = now() + L.BEAT
      m.beatT = tempTimer(L.BEAT, guarded(function() L.beat() end))
      return
    end
  end
end

-- Only from an answer. A command that is still unanswered proves nothing: the game can have refused it, and a quiet room is silent too.
local function spikeCheck(sec, at, t)
  local mid, sp = ataxiaLag.median, ataxiaLag.spike
  if sec >= L.SPIKE and (not mid or sec >= 3 * mid) then
    if sp then
      sp.worst = math.max(sp.worst, sec)
    else
      ataxiaLag.spike = { since = at, worst = sec }
      row("L", "spike " .. ms(sec) .. " median " .. (mid and ms(mid) or "?"))
    end
  elseif sp then
    ataxiaLag.spike = false
    row("L", string.format("spike over %.1f s worst %s", t - sp.since, ms(sp.worst)))
  end
end

-- Was the game silent since `at`? The packet that is open now does not count: the answer is in it.
local function silent(m, at) return not m.heard or m.heard <= at + L.SPIKE / 2 end

local function forget(m, t)
  while m.wait[1] and (t - m.wait[1].at > L.GIVE_UP or t < m.wait[1].at) do table.remove(m.wait, 1) end
  if m.anyAt and (t - m.anyAt > L.GIVE_UP or t < m.anyAt) then m.anyAt = nil end
end

function L.beat()
  local m = st()
  local t = now()
  local late = overdue(m, t)
  m.beatDue, m.beatT = nil, nil
  if late > 0 then
    m.late = m.late + late
    if late > L.STALL then stall(late, "beat") end
  end
  forget(m, t)
  arm(m)
end

-- The game's names of its queues; the short forms that we send. Another name is not compared.
local QUEUES = { free = "free", freestand = "freestand", eq = "equilibrium", equilibrium = "equilibrium", bal = "balance", balance = "balance" }

local function trim(s) return (s:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")) end

-- What we sent -> its kind, the words that its answer will carry, and the queue; nil for a command with no answer of its own.
local function expect(cmd)
  local low = trim(cmd)
  local queue, q = low:match("^queue add%S* (%S+) (.+)$")
  if q then return "queue", q, QUEUES[queue] end
  local a = low:match("^curing prioaff (%S+)$")
  if a and a ~= "none" then return "prioaff", a end
  local p, n = low:match("^curing priority (%S+) (%d+)$")
  if p then return "priority", p .. " " .. n end
  return nil
end
L.expect = expect

-- A game line -> the same three values. The first letter decides first: this runs on each line of a fight.
local function answer(text)
  local b = text:byte(1)
  if b == 91 then                                                     -- "["
    local q, queue = text:match("^%[System%]: Added (.+) to your (.-) queue%.")
    if q then return "queue", trim(q), QUEUES[trim(queue)] end
  elseif b == 78 then                                                 -- "N"
    local a = text:match("^Now prioritising the (%S+) affliction%.")
    if a then return "prioaff", a:lower() end
  elseif b == 89 then                                                 -- "Y"
    local p, n = text:match("^You have set the '(%S+)' affliction to the (%d+) priority%.")
    if p then return "priority", p:lower():gsub("%((%d+)%)", "%1") .. " " .. n end
  end
  return nil
end
L.answer = answer

function L.onSend(cmd)
  if type(cmd) ~= "string" then return end
  local m, t = st(), now()
  openPass(m, t)
  local burst = 0
  if m.lastSend and t >= m.lastSend and t - m.lastSend <= L.BURST then burst = (m.burst or 0) + 1 end
  m.lastSend, m.burst = t, burst
  forget(m, t)
  local busy, late = m.busy + (m.passAt and math.max(0, t - m.passAt) or 0), m.late + overdue(m, t)     -- what lies before the send is not its wait
  if not m.anyAt then m.anyAt, m.anyPass, m.anyN, m.anyBusy, m.anyLate = t, m.pass, 0, busy, late end
  m.anyN = m.anyN + 1
  local kind, words, queue = expect(cmd)
  if not kind then return end
  m.wait[#m.wait + 1] = { at = t, kind = kind, words = words, queue = queue, cmd = cmd, burst = burst, busy = busy, late = late }
  if #m.wait > L.MAX_WAIT then table.remove(m.wait, 1) end
  arm(m)
end

local function busySince(m, t, busy, late)
  local pass = m.busy + (m.passAt and t - m.passAt or 0) - busy
  return math.max(0, pass), math.max(0, m.late + overdue(m, t) - late)
end

local function sample(m, w, t, twice)
  local sec = t - w.at
  local pass, late = busySince(m, t, w.busy, w.late)
  local mud = getNetworkLatency and tonumber(getNetworkLatency())
  ataxiaLag.mudlet = mud
  local first = not m.proven[w.kind]
  m.proven[w.kind] = true
  local why = (sec < 0 or sec > L.GIVE_UP) and "clock" or twice and "twice" or (late > 0 or pass > L.STALL_OWN) and "busy"
    or (sec >= L.SPIKE and not silent(m, w.at)) and "late" or first and "first"
  local busy = " busy " .. ms(math.min(math.max(sec, 0), math.max(pass, late)))
  if why then
    ataxiaLag.thrown = (ataxiaLag.thrown or 0) + 1
    return row("L", "not " .. why .. " " .. ms(math.max(sec, 0)) .. busy .. " | " .. w.cmd:sub(1, 60))
  end
  row("L", "own " .. ms(sec) .. busy .. " burst " .. w.burst .. (mud and " mud " .. ms(mud) or "") .. " | " .. w.cmd:sub(1, 60))
  spikeCheck(sec, w.at, t)
  ataxiaLag.last, ataxiaLag.at = sec, t
  ataxiaLag.median, ataxiaLag.p95, ataxiaLag.n = keep(m.own, sec)
end

local function match(m, text, t)
  local kind, words, queue = answer(text)
  if not kind then return end
  local at, twice
  for i = 1, #m.wait do
    local w = m.wait[i]
    if w.kind == kind and w.words == words and (not w.queue or not queue or w.queue == queue) then
      if at then twice = true else at = i end
    end
  end
  if not at then return end
  local w = m.wait[at]
  if twice then
    for i = #m.wait, at, -1 do
      local x = m.wait[i]
      if x.kind == kind and x.words == words and (not x.queue or not queue or x.queue == queue) then table.remove(m.wait, i) end
    end
  else
    -- The game takes our commands in order: what was sent before this one got no answer of its own.
    for _ = 1, at do table.remove(m.wait, 1) end
  end
  return sample(m, w, t, twice)
end

function L.onLine(text)
  local m, t = st(), now()
  openPass(m, t)
  if m.heardPass ~= m.pass then m.heard, m.heardPass, m.hearing = m.hearing, m.pass, nil end           -- `heard`: the last line of the packets before
  if m.anyAt and m.pass > m.anyPass then
    local sec = t - m.anyAt
    local pass, late = busySince(m, t, m.anyBusy, m.anyLate)
    if sec >= 0 and late == 0 and pass <= L.STALL_OWN then
      row("L", "any " .. ms(sec) .. " n " .. m.anyN)
      local a = ataxiaLag.any or {}
      a.last = sec
      a.median, a.p95, a.n = keep(m.any, sec)
      ataxiaLag.any = a
    end
    m.anyAt = nil
  end
  if m.wait[1] then match(m, text, t) end
  m.hearing = t
end

-- GMCP of a packet comes before its text: the pass starts there.
function L.onEvent() openPass(st(), now()) end

-- The recorder's tick.
function L.onTick() forget(st(), now()) end

-- A recording starts, the link goes down, a reload: nothing that waited is measured across it.
function L.reset()
  local m = st()
  for _, k in ipairs({ "passT", "beatT" }) do
    if m[k] and killTimer then pcall(killTimer, m[k]) end
    m[k] = nil
  end
  m.wait, m.anyAt, m.passAt, m.beatDue, m.lastSend, m.heard, m.hearing, m.heardPass = {}, nil, nil, nil, nil, nil, nil, nil
  ataxiaLag.spike = false
end

ataxiaLag.spike = ataxiaLag.spike or false
L.reset()
