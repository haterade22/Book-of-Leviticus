--[[mudlet
type: script
name: Fight Log
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- FIGHT LOG -- record our fights in full, for analysis (v4.7.418).
--
-- User: "we should add a way to log the fights and save them somewhere that you can analyse".
-- Mystor's logs (2026-10-11) showed what makes a log worth analysing: every line, in order, with the
-- time it arrived. They also showed what a client log loses: his client gagged his own attack lines,
-- and nothing in a client log says what we SENT (a `send(cmd, false)` prints nothing) or what our
-- tracker BELIEVED. This records all of it to <profile>/fightlogs/<date>_<time>_<Opponent>.log; in
-- the repo, `python tools/fightlog_import.py` files the logs into kb/raw/logs/ours/.
--
-- One row per event: "<HH:MM:SS.mmm> <kind> <text>". Kinds:
--   |     a game line (the text as the game sent it, gagged or not)
--   P     a prompt
--   >     a command we sent (every send, echoed or not, from the sysDataSendRequest event)
--   +aff  -aff   an affliction we gained / lost (GMCP Char.Afflictions)
--   +def  -def   a defence we gained / lost (GMCP Char.Defences)
--   +tar  -tar   our tracker gives the target an affliction / takes one away
--   !tar  a block line stopped our attack: "<kind> <afflictions the block took back>" (ataxia/017 "tar blocked", 2026-12-18)
--   #     a note (header, start, stop)
--   L, S  lag and a stall of our own client (misc_scripts/011, "ROWS"; since v4.7.684)
--   C     <channel>  the row after it is a piece of a message that gmcp Comm.Channel.Text gave (a say, a tell, a party line):
--         NO words, only the channel. The row stays as it always was (the analysis tools read party calls there); misc_scripts/053
--         drops it from a shared copy. Placed by the same test as the wade record's (`belongs`), also back over the rows still in memory.
--   R     a round we did NOT send: the same round waits in the game's queue (ataxia/003 ataxia_roundRepeat, v4.7.700)
--   Share rows (misc_scripts/053): at the end "# result W|L|? | name <ours> | oppclass <class>" and, when the maintainer
--   clicks Keep, "# kept <time>". Both are notes; nothing else reads them but the Share script.
-- The header ends with "rounds raw" or "rounds alias", the delivery in force when the recording began
-- (`aconfig rounds`); a Serpent's has "serpent attackfirst on|off" just before it. With alias, the
-- `>` rows hold `setalias lvfree a/b/c` and `queue addclear free lvfree`, and we expect the game's
-- run line to name the alias, until the first alias fight confirms it.
--
-- When it records:
--   * Automatically (`fightlog auto on`, the default) when a player attacks us (the class detector's
--     "attacker class detected"), or when we send a queued command ("queue add...") or a raw attack
--     (dstab, flay, impulse, bite...) naming our target while that target is a PLAYER in the room. PvE
--     targets are numbers and denizens are not players, so bashing is never recorded.
--   * By hand: `fightlog on [name]`.
-- When it stops: TAIL seconds after a kill, a death or an arena verdict; after `fightlog idle`
-- seconds (default 60) with nothing naming the opponent (automatic recordings only: one started by
-- hand runs until `fightlog off`); at MAX_ROWS; or on disconnect. After an automatic stop the same
-- opponent cannot start a new recording for REARM seconds, so the last queued commands of a fight do
-- not open a second log.
--
-- Cost: the catch-all line trigger exists only while recording (the KB capture's pattern), and rows
-- are buffered and written every TICK seconds rather than one write per line.
--
-- THE WADE RECORD (the maintainer, 2026-12-15: "we collect data anyways so the system should be checking
-- for this automatically to answer it's own questions"). The same recorder with a second reason to run: a
-- whole wade, in its own file. ONE script and not two, because the line trigger, the clock, the buffer, the
-- timer and the event handlers are the same; only what starts it, what ends it and the extra rows differ.
-- Both can run at once (`fightlog on` in a wade): one trigger and one timer, two files.
--   Where     F.wade.dir(), NOT the Mudlet profile: that folder can be in OneDrive (the maintainer's is), so a
--             file there is uploaded, and uploaded again at each write in the fight. tools/wade_raw.py stores
--             the closed files, compressed, and deletes them here only after the stored copy reads back.
--   Starts    With the line that begins a wade (trigger mnemosyne/001): a new wade is always a new record. Else with
--             any line that only the tower prints ("mnemosyne confirmed"/"entered", basher/001).
--   Ends      With the end line of the wade, with a SURVEY that names another place, or when Mudlet closes.
--   LIMBO     Nothing from outside the tower may be in it, and ataxiaBasher.inMnemosyne can be old (it is saved, and
--             a logout does not clear it). So when only the flag says "tower" (a reload, a room), after a lost link,
--             and after a "left" that can be wrong (a SURVEY with no answer, in a fight on 2026-12-03), the rows wait
--             in memory. A line of the tower sends them to the file. Without one they are thrown away.
--   Switch    `wadelog raw on|off` (020); until that is typed: on for the maintainer, off for everybody else.
-- The rows above, and:
--   V  key=value ...       gmcp Char.Vitals: every key at the start of a part, then only the keys that changed
--   R  {json}              gmcp Room.Info, each one
--   I  list|add|remove|update {json}   gmcp Char.Items of the location "room" only
--   T  {json}              gmcp IRE.Target.Info when it changed: id, hpperc, short_desc
--   =aff, =def  names      what our tables hold at the start of a part
--   C  <channel>           somebody talked: the channel ("?" when gmcp did not name it), NOT the words, NOT the name
--   # state {json}         at the start of a part and after a reload: ripple, explorer, basher, target
-- CHAT IS LEFT OUT, ours too: the fight does not need it, and what may be kept has its own log with its own switch
-- (048, tells off). In doubt a line goes; the last row says how many went. A denizen's speech goes too: a masked
-- player has a name like one. Two ways find it, and either is enough:
--   1. gmcp Comm.Channel.Text holds the words. Each line that is a piece of them goes, wrapped or not, before or
--      after the message: rows wait HOLD s in memory for that. So does our command that holds them.
--   2. The line itself: any `(Channel): `, any quote that is not one of the fixed sentences in QUOTED, the rest of
--      an open quote. Everything for TALK_FOR s or more after a command that prints old talk (LISTS: messages, TELLS,
--      HISTORY, news, letters, books, logs), also when a queue or an alias runs it, and after MORE. Of a command
--      only its verb is kept, also inside a queue or an alias, and where the game repeats it.
-- What can still pass: an emote with no quote that gmcp does not name, and a tell of 2 to 4 words with no verb
-- (CONFIG NAMETELLS) to a name that we do not know, when the game's message comes later than HOLD; and a list whose
-- answer comes more than TALK_FOR s late in a fight.
--
-- THE FAULT RULE. Every entry runs in pcall, the fight, the wade and the lag each in their own. MAX_FAULTS faults
-- of one switch that one off for the session, and it says so once; the others go on.

ataxiaFight = ataxiaFight or {}
local F = ataxiaFight

F.IDLE = 60          -- default seconds with nothing naming the opponent before an automatic stop
F.TAIL = 3           -- seconds still recorded after a kill, death or arena verdict
F.TICK = 2           -- flush and idle-check period
F.REARM = 15         -- seconds after an automatic stop before the same opponent can start another
F.MAX_ROWS = 50000   -- safety cap per fight
F.MAX_FAULTS = 5     -- faults of one part in a session before it is off
F.MAX_BUF = 20000    -- rows kept while the disk refuses; after that they are lost, and counted

F.wade = F.wade or {}
local W = F.wade
W.PART_BYTES = 8 * 1024 * 1024     -- then the next part: the store takes closed parts during the wade
W.MAX_BYTES = 160 * 1024 * 1024    -- one wade; then it stops and says so
W.LEAVE_WAIT = 120                 -- after a "left" that can be wrong
W.HOLD = 3                         -- seconds that a row waits in memory: a message of gmcp can still take it out
W.TALK_FOR = 5                     -- seconds after a message of gmcp in which a line can belong to it; a list stays shut at least this long
W.LIST_MAX = 60                    -- a list with no row at all is given up after this long
W.MORE_FOR = 900                   -- MORE within this long after a list shows its next page
W.LIMBO_ROWS = 40000               -- rows kept while nothing says that we are in the tower
W.FLUSH_ROWS = 2000                -- a flood does not wait for the tick

local function cfg()
  ataxia = ataxia or {}
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.fightlog = ataxia.settings.fightlog or {}
  local c = ataxia.settings.fightlog
  if c.auto == nil then c.auto = true end
  return c
end

-- Transient state lives on ataxiaTemp, never under the saved ataxia namespace (a recording, a trigger
-- id or a timer id restored from disk would name things that no longer exist).
local function st()
  ataxiaTemp = ataxiaTemp or {}
  return ataxiaTemp.fightlog
end
local function wr()
  ataxiaTemp = ataxiaTemp or {}
  return ataxiaTemp.wadeRec
end

local function echo(msg)
  if ataxiaEcho then ataxiaEcho(msg) end
end

function F.now() return getEpoch() end
function F.dir() return getMudletHomeDir() .. "/fightlogs" end

-- Achaea prints a player's name capitalised ("Agathon"); a target may have been typed in any case.
function F.norm(name)
  if type(name) ~= "string" or name == "" then return nil end
  return name:sub(1, 1):upper() .. name:sub(2):lower()
end

-- os.date is the dear part of a row, and one second has many rows.
local stampSec, stampText
local function stampOf(t)
  local s = math.floor(t)
  local ms = math.floor((t - s) * 1000 + 0.5)
  if ms > 999 then ms = 999 end
  if s ~= stampSec then stampSec, stampText = s, os.date("%H:%M:%S", s) end
  return stampText .. string.format(".%03d", ms)
end

-- ---------------------------------------------------------------------------
-- The fault rule
-- ---------------------------------------------------------------------------
local function faults()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.recFaults = ataxiaTemp.recFaults or {}
  return ataxiaTemp.recFaults
end
function F.dead(part) local f = faults()[part]; return f and f.dead or nil end

local release   -- the shared trigger and timer, below
local NAMES = { fight = "The fight log", wade = "The wade record", lag = "The lag meter" }
local function fault(part, err)
  local all = faults()
  local f = all[part] or { n = 0 }
  all[part] = f
  f.n, f.last = f.n + 1, tostring(err)
  if f.dead or f.n < F.MAX_FAULTS then return end
  f.dead = f.last
  local s
  if part == "fight" then s, ataxiaTemp.fightlog = ataxiaTemp.fightlog, nil
  elseif part == "wade" then s, ataxiaTemp.wadeRec = ataxiaTemp.wadeRec, nil end
  if s and s.h then pcall(s.h.close, s.h) end
  if release then pcall(release) end
  pcall(echo, "<red>" .. NAMES[part] .. "<reset> is off for this session after " .. f.n .. " faults: " .. f.dead)
end

-- Run one part. Its fault is counted and never reaches the caller.
local function safely(part, fn, ...)
  if F.dead(part) then return nil, "off after faults" end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
  fault(part, a)
  return nil, "fault"
end
F.safely = safely

local function safeName(s)
  local n = tostring(s or ""):gsub("[^%w_%-]", "")
  return n ~= "" and n or "fight"
end

function F.isRecording() return st() ~= nil end

function F.write(kind, text)
  local s = st()
  if not s then return end
  if s.rows >= F.MAX_ROWS then
    if not s.endAt then s.endAt, s.endWhy = F.now(), "row cap (" .. F.MAX_ROWS .. ") reached" end
    return
  end
  s.rows = s.rows + 1
  s.buf[#s.buf + 1] = stampOf(F.now()) .. " " .. kind .. " " .. tostring(text)
  s.tm = s.tm or {}
  s.tm[#s.buf] = F.now()
end

-- THE FILE STAYS OPEN, and each tick ends in a flush. Opening and closing it at each tick was measured on the maintainer's
-- machine (2026-12-15, 500,000 writes each way, two disks): the middle is the same (under 0.1 ms), but the open and close had
-- pauses of 0.1 to 4.7 s (something scans a file when it closes), and the open handle never more than 0.081 s.
local function closeFile(s)
  if s.h then pcall(s.h.close, s.h) end
  s.h = nil
end

-- A disk that refuses is asked again after 4, 8 ... 64 s and not at each tick: each try opens and closes the file, in a fight.
-- HALF A BLOCK: a refused write can leave the beginning of it on the disk. The next one looks how long the file is and goes on at that
-- byte, so no row is there twice and none is cut. For that every byte is ours: both files are opened in binary mode, and the fight log
-- writes the line end of the system itself, as it did before.
local EOL = package.config:sub(1, 1) == "\\" and "\r\n" or "\n"
local function toFile(s, text, force)
  local t = F.now()
  if s.writeFailed and not force and t < s.retryAt and s.retryAt - t <= 120 then return false end
  if not s.wade and EOL ~= "\n" then text = text:gsub("\n", EOL) end
  local rest = text
  if not s.h then
    s.h = io.open(s.path, "ab")
    local size = s.h and s.torn and s.h:seek("end")
    local there = size and size - (s.bytes or 0)
    if there and there > 0 then
      rest = (text:sub(1, there) == s.torn:sub(1, there)) and text:sub(there + 1) or "\n" .. text
    end
  end
  if s.h and s.h:write(rest) and s.h:flush() then
    s.bytes = (s.torn and s.h:seek("end")) or (s.bytes or 0) + #rest
    s.writeFailed, s.torn, s.tries = nil, nil, nil
    return true
  end
  s.torn = s.torn and #s.torn > #text and s.torn or text
  closeFile(s)
  s.tries = math.min((s.tries or 0) + 1, 5)
  s.retryAt = t + F.TICK * 2 ^ s.tries
  if not s.writeFailed then
    s.writeFailed = true
    echo("<red>" .. (s.wade and "Wade record" or "Fight log") .. "<reset>: cannot write " .. s.path)
  end
  return false
end

function F.flush(force)
  local s = st()
  if not s or #s.buf == 0 then return end
  if toFile(s, table.concat(s.buf, "\n") .. "\n", force) then
    s.buf, s.tm = {}, {}
  elseif #s.buf >= F.MAX_BUF then
    s.lost = (s.lost or 0) + #s.buf
    s.buf, s.tm = { "# lost " .. s.lost .. " rows: the disk refused" }, {}
  end
end

-- The lines that end a fight (all four seen in Mystor's arena logs, 2026-10-11).
local function isEnd(s, text)
  if text:find("You have been slain by ", 1, true) == 1 then return "we died" end
  if text:find("You have been defeated and are thrown out of the Arena", 1, true) == 1 then return "we lost (arena)" end
  if text:find("You have been victorious and leave the Arena", 1, true) == 1 then return "we won (arena)" end
  if s.opp and text:find("You have slain " .. s.opp, 1, true) == 1 then return "we killed " .. s.opp end
  return nil
end

local function fightLine(text, prompt)
  local s = st()
  if not s then return end
  local channel = F.chatMatch and F.chatMatch(s, text, prompt)
  if channel then F.write("C", channel) end
  F.write(prompt and "P" or "|", text)
  if s.opp and text:find(s.opp, 1, true) then s.lastAt = F.now() end
  if not s.endAt then
    local why = isEnd(s, text)
    if why then s.endAt, s.endWhy = F.now() + F.TAIL, why end
  end
end

function F.onLine(text, prompt)
  if type(text) ~= "string" then return end
  if st() then safely("fight", fightLine, text, prompt) end
  if wr() then safely("wade", W.line, text, prompt) end
  if ataxiaLagMeter then safely("lag", ataxiaLagMeter.onLine, text) end   -- after the row: its L row names this line
end

-- A row of the lag meter, in every open recording. It repeats our command: in a wade with the talk cut. A fault counts for the
-- recording that has it, and not for the meter.
function F.emit(kind, text)
  if st() then safely("fight", F.write, kind, text) end
  if wr() then
    safely("wade", function()
      local a, cmd = text:match("^(.- | )(.*)$")
      W.write(kind, a and a .. W._scrub(cmd) or text)
    end)
  end
end

-- Is this name a player in our room? (ataxia.playersHere, from GMCP Room.Players; never us)
function F.playerHere(name)
  local n = F.norm(name)
  if not n or not (ataxia and type(ataxia.playersHere) == "table") then return false end
  for _, p in ipairs(ataxia.playersHere) do
    if F.norm(p) == n then return true end
  end
  return false
end

-- A round sent by alias names the alias in its queue line. The alias text names the target (ataxia/003).
local function sentText(cmd)
  return ataxia_roundSentText and ataxia_roundSentText(cmd) or cmd
end

-- The verbs that spend a Serpent's balance (ATTACK_VERBS, serpent/002_Serpent_Offense.lua). A Serpent
-- round queues only its first piece: in the default order that is `queue addclear freestand purge`,
-- which names nobody, and the attack goes raw after it (kb/raw/logs/ours/2026-11-07_164635_Saibel.log
-- rows 277-283: `> queue addclear freestand purge`, then `> flay Saibel rebounding curare`; its header
-- says "started by hand"). With attack-first on, the queued piece can be `wield shield dirk`. So a raw
-- attack piece naming the target starts one too.
local SPENDERS = { dstab = true, doublestab = true, flay = true, impulse = true, bite = true,
  behead = true, execute = true }

-- Should a command we send start a recording? A queued command, or a raw attack (SPENDERS), naming
-- our target, a player here. `st X`, `pt target: X`, `say ... X` and `order adder kill X` do not.
function F.isAttack(cmd)
  if type(cmd) ~= "string" or type(target) ~= "string" or target == "" or tonumber(target) then return false end
  local low = cmd:lower()
  if not (low:find("^%s*queue add") or SPENDERS[low:match("^%s*(%a+)") or ""]) then return false end
  if not sentText(cmd):lower():find(target:lower(), 1, true) then return false end
  return F.playerHere(target)
end

-- Not the same opponent again within REARM seconds of an automatic stop.
local function rearmed(opp)
  local last = ataxiaTemp and ataxiaTemp.fightlogStopped
  return not (last and last.opp == F.norm(opp) and F.now() - last.at < F.REARM)
end

local function fightSent(cmd)
  local s = st()
  if not s then
    if not (cfg().auto and F.isAttack(cmd) and rearmed(target)) then return end
    F.start(target, "our attack", true)
    s = st()
    if not s then return end
  end
  F.write(">", cmd)
  if s.opp and sentText(cmd):lower():find(s.opp:lower(), 1, true) then s.lastAt = F.now() end
end

function F.onSent(_, cmd)
  if type(cmd) ~= "string" then return end
  safely("fight", fightSent, cmd)
  if wr() then safely("wade", W.sent, cmd) end
  if ataxiaLagMeter and (st() or wr()) then safely("lag", ataxiaLagMeter.onSend, cmd) end
end

function F.onAttacker(_, who, class)
  if F.isRecording() or not cfg().auto or not F.norm(who) or not rearmed(who) then return end
  F.start(who, "attacked by " .. tostring(class or "?"), true)
end

-- GMCP Add carries { name = ... }; Remove carries a list of names.
local function both(kind, text)
  if st() then safely("fight", F.write, kind, text) end
  if wr() then safely("wade", W.write, kind, text) end
end
local function gmcpAdd(kind, t)
  if type(t) ~= "table" then return end
  if t.name then both(kind, t.name) end
end

local function gmcpRemove(kind, t)
  if type(t) ~= "table" or not (st() or wr()) then return end
  for _, n in ipairs(t) do both(kind, type(n) == "table" and n.name or n) end
end

function F.onAffAdd() gmcpAdd("+aff", gmcp and gmcp.Char and gmcp.Char.Afflictions and gmcp.Char.Afflictions.Add) end
function F.onAffRemove() gmcpRemove("-aff", gmcp and gmcp.Char and gmcp.Char.Afflictions and gmcp.Char.Afflictions.Remove) end
function F.onDefAdd() gmcpAdd("+def", gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Add) end
function F.onDefRemove() gmcpRemove("-def", gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Remove) end

-- The tracker's own events: "tar afflicted" carries a list, "target cured aff" one name.
function F.onTarAfflicted(_, affs)
  if type(affs) == "table" then
    if #affs > 0 then both("+tar", table.concat(affs, " ")) end
  elseif affs then
    both("+tar", affs)
  end
end

function F.onTarCured(_, aff)
  if aff then both("-tar", aff) end
end

function F.onTarBlocked(_, who, kind, took)
  -- Only our target's: a stamp on another name (a class trigger's person) is not this fight's row (review LOW).
  if type(who) == "string" and type(target) == "string" and who:lower() ~= target:lower() then return end
  local text = tostring(kind)
  if type(took) == "table" and #took > 0 then text = text .. " " .. table.concat(took, " ") end
  both("!tar", text)
end

-- ONE line trigger and ONE timer for both recordings. Their ids are on each open recording, so the last one
-- that closes takes them away.
-- One timer at a time, re-armed by each tick (the codebase's idiom). The next tick is armed BEFORE the
-- work, so an error in the work cannot stop the clock that ends the recording.
local function schedule()
  if not tempTimer or not (st() or wr()) then return end
  local id = tempTimer(F.TICK, function() F.tick() end)
  if st() then st().timer = id end
  if wr() then wr().timer = id end
  ataxiaTemp.recTimer = id
end

local function attach()
  if not ataxiaTemp.recTrig and tempRegexTrigger then
    ataxiaTemp.recTrig = tempRegexTrigger("^", function() F.onLine(line, isPrompt and isPrompt() or false) end)
    if ataxiaLagMeter then safely("lag", ataxiaLagMeter.reset) end
  end
  if ataxiaLagMeter then ataxiaLagMeter.emit = function(kind, text) F.emit(kind, text) end end      -- here, whichever script loaded first
  if st() then st().trig = ataxiaTemp.recTrig end
  if wr() then wr().trig = ataxiaTemp.recTrig end
  if ataxiaTemp.recTimer and killTimer then killTimer(ataxiaTemp.recTimer) end
  schedule()
end

release = function(always)
  if not always and (st() or wr()) then return end
  if ataxiaTemp.recTrig and killTrigger then killTrigger(ataxiaTemp.recTrig) end
  if ataxiaTemp.recTimer and killTimer then killTimer(ataxiaTemp.recTimer) end
  ataxiaTemp.recTrig, ataxiaTemp.recTimer = nil, nil
end

function F.tick()
  schedule()
  if ataxiaLagMeter and (st() or wr()) then safely("lag", ataxiaLagMeter.onTick) end   -- it only drops old commands
  if wr() then safely("wade", W.tick) end
  if st() then safely("fight", F.fightTick) end
end

function F.fightTick()
  local s = st()
  F.flush()
  local now = F.now()
  if s.endAt and now >= s.endAt then return F.stop(s.endWhy or "fight over") end
  if s.auto then
    local idle = tonumber(cfg().idle) or F.IDLE
    if now - (s.lastAt or s.startedAt) > idle then
      return F.stop("nothing naming " .. tostring(s.opp) .. " for " .. idle .. " s")
    end
  end
end

function F.start(opp, reason, auto)
  if st() then return st().path end
  if not auto then faults().fight = nil end   -- by hand: try again after faults
  opp = F.norm(opp)
  local dir = F.dir()
  if lfs and lfs.mkdir then pcall(lfs.mkdir, dir) end
  local t = F.now()
  local name = os.date("%Y-%m-%d_%H%M%S", math.floor(t)) .. "_" .. safeName(opp) .. ".log"
  ataxiaTemp.fightlog = { path = dir .. "/" .. name, name = name, opp = opp, auto = auto and true or false,
    startedAt = t, lastAt = t, buf = {}, rows = 0 }
  local s = st()
  s.oppClass = tostring(reason):match("^attacked by (.+)$")   -- the class detector names it (misc_scripts/053 titles a shared log with it)
  if s.oppClass == "?" then s.oppClass = nil end
  local ours = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  s.buf[1] = "# LEVI fight log | version " .. tostring(ataxiaVersion) .. " | started "
    .. os.date("%Y-%m-%d %H:%M:%S", math.floor(t)) .. " | opponent " .. tostring(opp)
    .. " | our class " .. tostring(ours) .. " | " .. tostring(reason)
    -- Serpent only: the attack-first setting changes the order inside a round (the A/B question
    -- in kb/sim/rules_hand.json attack.cost.own), so the log says which order it holds. It goes
    -- before the rounds field, which stays last.
    .. ((tostring(ours):lower() == "serpent")
      and (" | serpent attackfirst " .. ((ataxia.settings and ataxia.settings.serpentattackfirst) and "on" or "off"))
      or "")
    -- Last field: tools/fightlog_import.py reads "our class X | why" and keeps the rest with the why,
    -- and tools/kb_timing.py reads "| rounds raw|alias". The word tells a control fight (raw) from a
    -- test fight (alias).
    .. " | rounds " .. (ataxia_roundMode and ataxia_roundMode() or "raw")
  s.buf[2] = "# rows: <time> <kind> <text>. kinds: | line, P prompt, > we sent, +aff/-aff ours (GMCP),"
    .. " +def/-def ours (GMCP), +tar/-tar our tracker on the target, !tar a block took back a landing,"
    .. " L/S our client's lag and stall, C <channel> (the next row is a message), R a round not sent, # note"
  -- A queue row names the alias, and a `>` row shows its text only when the text changes, so a
  -- recording that starts on a queue line would otherwise never show what the first round was.
  local rounds = ataxiaTemp.roundSend
  if rounds then
    for name, a in pairs(rounds.aliases) do
      s.buf[#s.buf + 1] = "# alias " .. name .. " holds: " .. tostring(a.text)
    end
  end
  attach()
  echo("<cyan>Fight log<reset> recording: " .. name)
  return s.path
end

-- W, L or ? from the reason of a stop (the words of isEnd; a stop by idle, by hand or by a disconnect says nothing).
function F.resultOf(reason)
  reason = tostring(reason)
  if reason:find("^we killed ") or reason == "we won (arena)" then return "W" end
  if reason == "we died" or reason == "we lost (arena)" then return "L" end
  return "?"
end

local function plain(v) v = tostring(v or ""):gsub("[^%w ]", ""); return v ~= "" and v or "?" end

function F.stop(reason)
  local s = st()
  if not s then return nil end
  s.result = F.resultOf(reason)
  local oc = s.oppClass
  if not oc and ataxiaNDB_getClass and s.opp then
    local ok, c = pcall(ataxiaNDB_getClass, s.opp)
    if ok and c ~= "Unknown" then oc = c end
  end
  -- OUR NAME is the character's (GMCP Char.Name, the name the game sends), never the OS user, a profile name or a path.
  local who = gmcp and gmcp.Char and ((gmcp.Char.Name and gmcp.Char.Name.name) or (gmcp.Char.Status and gmcp.Char.Status.name))
  s.buf[#s.buf + 1] = "# result " .. s.result .. " | name " .. plain(who):gsub(" ", "") .. " | oppclass " .. plain(oc)
  s.buf[#s.buf + 1] = "# stopped: " .. tostring(reason) .. " | " .. s.rows .. " rows | "
    .. string.format("%.1f", F.now() - s.startedAt) .. " s"
  F.flush(true)
  closeFile(s)
  ataxiaTemp.fightlog = nil
  release()
  ataxiaTemp.fightlogLast = s.path
  if s.auto then
    ataxiaTemp.fightlogStopped = { opp = s.opp, at = F.now() }
    if traitPlans and traitPlans.onFightEnd and not tostring(reason):find("arena", 1, true) then pcall(traitPlans.onFightEnd) end
  end
  echo("<cyan>Fight log<reset> saved (" .. tostring(reason) .. "): " .. s.path)
  if ataxiaFightShare and ataxiaFightShare.offer then ataxiaFightShare.offer(s, reason) end   -- [Keep] [Delete] [Share]; never raises
  return s.path
end

-- ---------------------------------------------------------------------------
-- The wade record (the header: THE WADE RECORD)
-- ---------------------------------------------------------------------------
-- Outside the profile. %LOCALAPPDATA% is never in OneDrive. With no such variable (Linux, macOS) the profile it is.
function W.dir()
  local base = os.getenv("LOCALAPPDATA")
  local home = getMudletHomeDir()
  if not base or base == "" then return home .. "/wades/raw" end
  return (base:gsub("\\", "/")) .. "/LEVI/wades-raw/" .. (home:match("([^/\\]+)[/\\]*$") or "profile")
end

local function makeDir(dir)
  if not (lfs and lfs.mkdir) then return end
  local at = 1
  while true do                                   -- lfs.mkdir makes one level
    local cut = dir:find("/", at, true)
    if not cut then break end
    if cut > 1 then pcall(lfs.mkdir, dir:sub(1, cut - 1)) end
    at = cut + 1
  end
  pcall(lfs.mkdir, dir)
end

function W.wanted()
  local c = ataxia and ataxia.settings and ataxia.settings.wadelog
  if type(c) == "table" then
    if c.on == false then return false, "the wade log is off" end
    if c.raw ~= nil then return c.raw == true, "set by hand" end
  end
  local mine = ataxia_isMaintainer ~= nil and ataxia_isMaintainer() == true
  return mine, mine and "on by default" or "off by default"
end

local function inTower() return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true end

local function json(v)
  if not (ataxiaWades and ataxiaWades._enc) then return '"no encoder"' end
  return ataxiaWades._enc(v)
end

-- A row waits in memory with its time (`tm`): see HOLD and LIMBO in the header.
local function add(w, kind, text, t)
  t = t or F.now()
  w.rows = w.rows + 1
  local n = #w.buf + 1
  w.buf[n] = stampOf(t) .. " " .. kind .. " " .. tostring(text):gsub("[\r\n]", " ")
  w.tm[n] = t
end

function W.write(kind, text)
  local w = wr()
  if not w then return end
  add(w, kind, text)
  if w.writeFailed and #w.buf > F.MAX_BUF then return W.stop("the disk refused", true) end
  if #w.buf >= w.next then
    w.next = #w.buf + W.FLUSH_ROWS                                     -- held rows must not ask for a flush at each line
    W.flush()
  end
end

-- ---------------------------------------------------------------------------
-- What other people say, and what we say to them (the header: CHAT)
-- ---------------------------------------------------------------------------
-- Letters and figures only, in small letters: a wrap, a colour, a link and a full stop do not matter then.
local function bare(s)
  s = s:gsub("\27%][^\7\27]*\7", ""):gsub("\27%][^\7\27]*\27\\", ""):gsub("\27%[[0-?]*[ -/]*[@-~]", "")
  return (s:lower():gsub("[^%w\128-\255]", ""))
end
W._bare = bare

-- A command that says something (HELP 2.9, 3.2 to 3.14, 11.2.1, 21.2, 21.6). The name stays, the words go.
local function set(words) local t = {} for w in words:gmatch("%a+") do t[w] = true end return t end
local SPEAK = set([[tell reply retell rt say sayto sayn whisper shout yell scream mutter whine snarl ask exclaim emote em me pemote think ooc
  ct cta cto citytell ht hts hnt housetell gt gts gnt ot ordertell newbie market party pt partytell clan clantell cltell contell congregationtell
  armytell grouptell arenatell tellall msg message letter mail write writenews writelog ad]])
-- The same behind another word: ORDER ADDER SAY ..., PARTY TELL, CLAN LAMP TELL, QUEUE INSERT 1 FREE TELL ...
local SAYS = set("tell say sayto whisper shout yell emote reply partytell contell clantell cltell citytell housetell ordertell tellall")
-- It prints what somebody wrote or said, mostly with no quotes: messages, old tells, channel histories, news, letters, books, logs of an
-- organisation, notices. `msg` says something and reads something: its word decides nothing here.
local LISTS = set([[tells showtell history channelhistory msg msgs messages msglist showmsg readmsg rm rl read readnext readprevious readprev rn rna
  rnews rp news readnews nsum nsummary nlist nstat searchnews mail letters letterlist log readlog revlog readrevlog millog readmillog amblog readamblog
  shiplog favourlog diary journal notes board ads projects project]])
-- "house logs", "clan lamp history", "contell history": the second to the fourth word.
local OF_ORG = set("city house order clan congregation contell party ship guild")
local OLD = set("log logs news history tells messages letters notes board")
-- A first word that is a game command also with many words. CONFIG NAMETELLS makes "agathon meet me at the gate" a tell with no
-- verb, so any other command of LONG words or more is taken for one.
local LONG, LONG_OK = 5, {}
for w in ([[queue setalias curing curingset combo combination cast staffcast sketch trait race get put give insert remove wear wield order travel
  point boon wade ldeck weave psi blade shadow echo config touch dsl dstab razeslash overhand underhand carve slaughter battlefury alias
  truewrack outd envenom perform jab]]):gmatch("%a+") do LONG_OK[w] = true end

-- The first words of the commands that we sent in our fight logs. The player database has thousands of names: one of them can be such a
-- word, and "tumble sw" is then no tell to a Tumble.
local COMMON = {}
for w in ([[g l ab assess bite cq class clearqueue def drop down dragonform enact endure enemy engage epitomise evade flay fly focus follow
  fullsense glance hellforge impale impulse kai land leap mind more offer parry pinshot probe purge rsl scry settarget shield show smoke smudge
  snipe st stand summon swap transition tumble unally unenemy up walk wipe clot concentrate diagnose eat sip apply light kill reject dispel
  survey gallop mount dismount sleep wake sit kneel swim fill empty discern falcon hyena bisect disembowel impaled writhe step sprint]]):gmatch("%a+") do
  COMMON[w] = true
end

local function isPlayer(name)
  if #name < 3 then return false end
  if F.playerHere(name) then return true end
  return ataxiaNDB_Exists ~= nil and ataxiaNDB_Exists(F.norm(name)) and true or false
end

-- The command inside a queue or an alias: what is around it, and itself. INSERT has a place and a queue, in either order.
local function unwrap(piece)
  local head, rest = piece:match("^(%s*)(.*)$")
  while true do
    local low = rest:lower()
    local a = low:match("^queue insert %d+ %S+ ") or low:match("^queue insert %S+ %d+ ") or low:match("^queue %S+ %S+ ") or low:match("^setalias %S+ ")
    a = a or low:match("^%d+ ")                                        -- a place in a queue that the game or an alias left in front
    if not a then return head, rest end
    head, rest = head .. rest:sub(1, #a), rest:sub(#a + 1):gsub("^%s+", "")
  end
end

-- Is this ONE command talk? Returns what may be kept of it, or nil when it is no talk.
local function talkHead(piece)
  local head, rest = unwrap(piece)
  if rest == "" then return nil end
  if rest:find("^[\"']") then return head .. "say" end
  local low = rest:lower()
  local verb, more = low:match("^(%a+)%d*:?(.*)$")
  if not verb then return nil end
  if low:find("^say%s+%*?%a*%s*%*?duanathar[an]*%.?%s*$") then return nil end   -- the word that opens the wings (038): a move, no talk
  if SPEAK[verb] or LISTS[verb] or low:find("^clt%d*%s") or low:find("^clt%d*$") then       -- a list too: "tells zorvek" has a name
    if more:gsub("%s", "") == "" then return nil end
    return head .. verb
  end
  local n = 0
  for word in low:gmatch("%a+") do
    n = n + 1
    if n > 4 then break end
    if n > 1 and SAYS[word] then return head .. verb end
  end
  if (verb == "sing" or verb == "chant") and n >= 4 then return head .. verb end
  local _, words = rest:gsub("%S+", "")
  if words >= LONG and not LONG_OK[verb] then return head end
  if words >= 2 and not LONG_OK[verb] and not COMMON[verb] and isPlayer(verb) then return head end
  return nil
end

-- The next mark between two commands: Mudlet's `;`, the `/` of a server alias, `|`, or the separator that the player set in the game
-- (v4.7.847: "G BODY|PT words" was read as one command, and the words stayed). A separator with a letter or a space in it is no mark.
local function nextMark(text, at)
  local from, to = text:find("[;/|]", at)
  local sep = ataxia and ataxia.settings and ataxia.settings.separator
  if type(sep) == "string" and sep:find("^[^%w%s]+$") then
    local a, b = text:find(sep, at, true)
    if a and (not from or a <= from) then from, to = a, b end
  end
  return from, to
end

-- A command, or an alias body, or what the game repeats of one: cut at its first talk. A mark in the words is not known
-- from one between commands, so everything after the first talk goes too.
local function scrub(cmd)
  local at = 1
  while true do
    local cut, last = nextMark(cmd, at)
    local kept = talkHead(cmd:sub(at, cut and cut - 1 or nil))
    if kept then return cmd:sub(1, at - 1) .. kept .. (kept == "" and "" or " ") .. "(text left out)", true end
    if not cut then return cmd, false end
    at = last + 1
  end
end
W._scrub = scrub

-- Does a command, or one of the commands in it, print old talk? `w.lists` knows the aliases that we set with one in it.
local function listsIn(w, cmd)
  local low, at = cmd:lower(), 1
  while true do
    local cut, last = nextMark(low, at)
    local _, rest = unwrap(low:sub(at, cut and cut - 1 or nil))
    if w.lists[rest:match("^%S+") or ""] then return true end
    local n, first = 0, nil
    for word in rest:gmatch("%a+") do
      n = n + 1
      first = first or word
      if (n == 1 and LISTS[word]) or (n > 1 and n <= 4 and OF_ORG[first] and OLD[word]) then return true end
    end
    if not cut then return false end
    at = last + 1
  end
end

local function cut(w, channel)
  w.cut = w.cut + 1
  return W.write("C", channel or "?")
end

-- The only lines with a quote that stay, each a fixed sentence of the game. `fix` gives the row: what we typed comes back in some.
local QUOTED = {
  { "^I see no \".-\" to take%.$" }, { "^You hold no \".-\"%.$" }, { "^\"%a+%d+\"%s" },
  { "^You quickly utter \"Duanathar%a*\" and your wings " }, { "^\"[^\"]*\" you moan, holding your head in pain%.$" },
  { "^Alias \".-\" will now execute: \".*\"", fix = function(t)
      local a, b = t:match("^(Alias \".-\" will now execute: )\"(.*)$")
      return a .. "\"" .. scrub(b)
    end },
  { "^I cannot fathom the meaning of \"", fix = function() return "I cannot fathom the meaning of (text left out)" end },
  { "^I'm sorry, I don't know what \"", fix = function() return "I'm sorry, I don't know what (text left out) does." end },
}
-- The game repeats a command of ours in these, with no quote. Another sentence about a queue that has a word of talk in it: nil, true.
local function repeated(text)
  local a, cmd, b = text:match("^(%[System%]: %a+ )(.+)( to your .- queue%.)$")
  if not a then a, cmd, b = text:match("^(%[System%]: Running queued .- command: )(.+)()$") end
  if not a then a, cmd, b = text:match("^()(.+)( was added to your .- queue%.)$") end
  if not a then
    local front, tail = text:match("^(%[System%]: %a+ )(.+)$")         -- "Inserted ... at position 1 of your free queue."
    if front then
      local row, was = scrub(tail)
      if was then return front .. row end
    end
    if text:find("^%[System%]: ") or text:find(" queue%.$") then
      for word in text:lower():gmatch("%a+") do if SAYS[word] or (SPEAK[word] and #word > 2) then return nil, true end end
    end
    return nil
  end
  return (a == 1 and "" or a) .. scrub(cmd) .. (type(b) == "string" and b or "")
end

local function quotes(text) local _, n = text:gsub("\"", "") return n end

local VERBS = { says = true, say = true, tells = true, tell = true, shouts = true, shout = true, yells = true, yell = true, whispers = true,
  whisper = true, exclaims = true, exclaim = true, asks = true, ask = true, sings = true, sing = true, mutters = true, screams = true }
local function speaks(text)
  for word in text:gmatch("%a+") do if VERBS[word] then return true end end
  return false
end

-- Does this line belong to a message that gmcp gave us? b is bare().
local function belongs(m, b, short)
  if b == "" then return false end
  if #b < 3 and not short then return false end
  return m.all:find(b, 1, true) ~= nil or (#m.body >= 4 and b:find(m.body, 1, true) ~= nil)
end

-- Why a line is talk: the channel, or nil. `prompt`: a line that the game closed as a prompt gets the same look.
local function talkOf(w, text, prompt)
  local t = F.now()
  local after = w.lastRowCut                                           -- the row before this one was cut: a short last piece goes too
  if w.msgs[1] then
    for i = #w.msgs, 1, -1 do if t - w.msgs[i].t > W.TALK_FOR then table.remove(w.msgs, i) end end
    if w.msgs[1] then
      local b = bare(text)
      if not prompt or #b >= 12 then
        for _, m in ipairs(w.msgs) do if belongs(m, b, after) then return m.channel end end
      end
    end
  end
  if text:find("^%([^)]*%): ") then                                    -- "(Party): ...": a channel, with a quote or without
    w.open = quotes(text) % 2 == 1 and 8 or nil
    return "?"
  end
  if w.open and not prompt then                                        -- the quote of the line before is not closed yet
    w.open = (quotes(text) % 2 == 0 and w.open > 1) and w.open - 1 or nil
    return "?"
  end
  if text:find("\"", 1, true) then
    for _, q in ipairs(QUOTED) do if text:find(q[1]) then return nil, q.fix and q.fix(text) end end
    w.open = quotes(text) % 2 == 1 and 8 or nil
    return "?"
  end
  if text:find("^You tell ") or text:find(" tells? you[ ,.]") or (text:find(",$") and speaks(text)) then
    w.open = 8                                                         -- the words come on the next line
    return "?"
  end
  if not prompt then
    local ran = text:match("^%[System%]: Running queued .- command: (.+)$")
    if ran and listsIn(w, ran) then w.openList(t) end                  -- it prints now, and not when we sent it
    if w.list and not ran then
      w.listRows = w.listRows + 1
      return "history"
    end
  end
  local row, talk = repeated(text)
  if talk then return "?" end
  return nil, row
end

-- THE SAME LOOK FOR ANOTHER SCRIPT that keeps a few of the game's lines (v4.7.847, mnemosyne/019). `talk(text)`: this line is talk.
-- The second value is the row as this log writes it: a line in which the game repeats a command of ours can hold what we say ("Added tell X ... to
-- your eqbal queue"), so keep that one, not the text. `heard(rows)`: on gmcp Comm.Channel.Text; it takes the message's lines out of rows ({ text = }) that came before it.
function F.talkReader()
  local s = { msgs = {}, lists = {}, listRows = 0, openList = function() end }
  local R = {}
  function R.talk(text)
    local channel, fixed = talkOf(s, text)
    s.lastRowCut = channel ~= nil or nil
    return s.lastRowCut == true, fixed or text
  end
  function R.heard(rows)
    local m = gmcp and gmcp.Comm and gmcp.Comm.Channel and gmcp.Comm.Channel.Text
    if type(m) ~= "table" or type(m.text) ~= "string" then return end
    local msg = { t = F.now(), channel = "?", all = bare(m.text), body = bare(m.text:match("\"(.*)\"") or m.text:match("\"(.*)$") or "") }
    if msg.all == "" then return end
    s.msgs[#s.msgs + 1] = msg
    for i = #rows, 1, -1 do if belongs(msg, bare(rows[i].text)) then table.remove(rows, i) end end
  end
  return R
end

-- THE FIGHT LOG'S SHARE MARK. Does this row belong to a message of gmcp Comm.Channel.Text? Returns the channel, and the caller writes a
-- `C <channel>` row before it. The words of the message stay in memory (s.msgs, TALK_FOR s) and are never written.
function F.chatMatch(s, text, prompt)
  if not (s.msgs and s.msgs[1]) then s.lastChat = nil return nil end
  local t = F.now()
  for i = #s.msgs, 1, -1 do if t - s.msgs[i].t > W.TALK_FOR then table.remove(s.msgs, i) end end
  local b = bare(text)
  local hit
  if not prompt or #b >= 12 then
    for _, m in ipairs(s.msgs) do if belongs(m, b, s.lastChat) then hit = m.channel break end end
  end
  s.lastChat = hit and true or nil
  return hit
end

-- The message came AFTER its first rows (the order is not promised): mark the rows that are still in memory.
function F.onChat()
  local s = st()
  local m = gmcp and gmcp.Comm and gmcp.Comm.Channel and gmcp.Comm.Channel.Text
  if not s or type(m) ~= "table" or type(m.text) ~= "string" then return end
  local t = F.now()
  local channel = tostring(m.channel or "?"):match("^%a+%d*") or "?"
  local msg = { t = t, channel = channel, all = bare(m.text), body = bare(m.text:match("\"(.*)\"") or m.text:match("\"(.*)$") or "") }
  if msg.all == "" then return end
  s.msgs = s.msgs or {}
  s.msgs[#s.msgs + 1] = msg
  if #s.msgs > 40 then table.remove(s.msgs, 1) end
  s.tm = s.tm or {}
  local i, short = #s.buf, nil
  local marks = {}
  while i >= 1 do
    local tm = s.tm[i]
    if not tm or t - tm > W.HOLD then break end
    local at, kind, body = s.buf[i]:match("^(%S+) (%S+) (.*)$")
    if kind == "|" or kind == "P" then
      local b = bare(body)
      local before = s.buf[i - 1] and s.buf[i - 1]:match("^%S+ (%S+) ")
      if before ~= "C" and (kind == "|" or #b >= 12) and belongs(msg, b) then marks[#marks + 1] = { i, at, tm } end
    end
    i = i - 1
  end
  for _, mk in ipairs(marks) do                                       -- from the last row back: an insert does not move the earlier ones
    table.insert(s.buf, mk[1], mk[2] .. " C " .. channel)
    table.insert(s.tm, mk[1], mk[3])
    s.rows = s.rows + 1
  end
end

function W.line(text, prompt)
  local w = wr()
  if w.limbo and (text:find("^GO!%s*$") or text:find("^You wade %d+ ripples? deep")) then W.sure("a line of the tower") end
  local channel, fixed = talkOf(w, text, prompt)
  if channel then
    -- The speaker alone on the row before ("Dame X says in a distorted" / "voice, ..."): the wrap came before the quote.
    local i = w.lastLine
    local before = i and i == #w.buf and not prompt and w.buf[i]:match("^%S+ | (.*[%a,])$")
    if before and speaks(before) then
      w.buf[i] = w.buf[i]:match("^%S+") .. " C " .. channel
      w.cut = w.cut + 1
    end
    cut(w, channel)
    w.lastRowCut = true
    return
  end
  w.lastRowCut = nil
  if not prompt then w.lastLine = #w.buf + 1 end
  if prompt then
    w.open = nil
    -- A LIST ENDS at the first prompt that comes TALK_FOR s or more after the command, when a row came before it. Not at an earlier one: in a
    -- fight a blow and its prompt come before the answer of the game. What the fight says in that time goes too.
    local since = w.list and F.now() - w.list
    if since and ((since >= W.TALK_FOR and w.listRows > 0) or since >= W.LIST_MAX or since < 0) then w.list = nil end
  end
  W.write(prompt and "P" or "|", fixed or text)
end

-- gmcp Comm.Channel.Text. Every line that belongs to it goes: those that come (w.msgs, for TALK_FOR s) and those that came, which
-- are still in memory (HOLD). So does our own command that holds its words, whatever its verb was.
function W.onChat()
  local m = gmcp and gmcp.Comm and gmcp.Comm.Channel and gmcp.Comm.Channel.Text
  if type(m) ~= "table" or type(m.text) ~= "string" then return end
  local w, t = wr(), F.now()
  local channel = tostring(m.channel or "?"):match("^%a+%d*") or "?"   -- "tell Agathon" -> "tell"
  local said = m.text:match("\"(.*)\"") or m.text:match("\"(.*)$") or ""
  local msg = { t = t, channel = channel, all = bare(m.text), body = bare(said) }
  if msg.all == "" then return end
  w.msgs[#w.msgs + 1] = msg
  if #w.msgs > 40 then table.remove(w.msgs, 1) end
  for i = #w.buf, 1, -1 do
    if t - w.tm[i] > W.HOLD then break end
    local at, kind, body = w.buf[i]:match("^(%S+) (%S+) (.*)$")
    if kind == "|" or kind == "P" then
      local b = bare(body)
      if (kind == "|" or #b >= 12) and belongs(msg, b) then
        w.buf[i] = at .. " C " .. channel
        w.cut = w.cut + 1
      end
    elseif (kind == ">" or kind == "L") and #msg.body >= 3 and bare(body):find(msg.body, 1, true) then
      w.buf[i] = at .. " " .. kind .. " (text left out)"
      w.cut = w.cut + 1
    end
  end
end

function W.sent(cmd)
  local w = wr()
  local text, was = scrub(cmd)
  if was then w.cut = w.cut + 1 end
  local t, low = F.now(), cmd:lower()
  local name, body = low:match("^%s*setalias (%S+) (.+)$")
  if name then
    w.lists[name] = listsIn(w, body) or nil                            -- it prints when the alias runs
  elseif low:find("^%s*more%f[%A]") then
    if w.listed and t - w.listed <= W.MORE_FOR then w.openList(t) end  -- the next page of the last list
  elseif not low:find("^%s*queue ") and listsIn(w, cmd) then
    w.openList(t)
  end
  W.write(">", text)
end

-- ---------------------------------------------------------------------------
-- The gmcp rows
-- ---------------------------------------------------------------------------
local SKIP = { string = true, nl = true, vote = true }
local function vitals(w, all)
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(v) ~= "table" then return nil end
  local out = {}
  for k, x in pairs(v) do
    if not SKIP[k] then
      if type(x) == "table" then
        local parts = {}
        for i, p in ipairs(x) do parts[i] = tostring(p) end
        x = table.concat(parts, "/")
      end
      x = tostring(x):gsub("%s+", "")
      if all or w.vit[k] ~= x then w.vit[k] = x; out[#out + 1] = k .. "=" .. x end
    end
  end
  if not out[1] then return nil end
  table.sort(out)
  return table.concat(out, " ")
end

function W.onVitals()
  local text = vitals(wr(), false)
  if text then W.write("V", text) end
end

local function room()
  local r = gmcp and gmcp.Room and gmcp.Room.Info
  if type(r) ~= "table" then return nil end
  return json({ num = r.num, name = r.name, area = r.area, environment = r.environment, exits = r.exits, details = r.details })
end

local function itemsOf(what)
  local i = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items[what]
  if type(i) ~= "table" or i.location ~= "room" then return nil end
  return i.item or i.items or {}
end

function W.onItems(what)
  local i = itemsOf(what)
  if i then W.write("I", what:lower() .. " " .. json(i)) end
end

local function aim(w, all)
  local t = gmcp and gmcp.IRE and gmcp.IRE.Target and gmcp.IRE.Target.Info
  if type(t) ~= "table" then return nil end
  local text = json({ id = t.id, hpperc = t.hpperc, short_desc = t.short_desc })
  if not all and w.aim == text then return nil end
  w.aim = text
  return text
end
function W.onTarget()
  local text = aim(wr(), false)
  if text then W.write("T", text) end
end

local function names(t)
  local out = {}
  for k, v in pairs(type(t) == "table" and t or {}) do
    if v then out[#out + 1] = tostring(k) .. (type(v) == "number" and v > 1 and "(" .. v .. ")" or "") end
  end
  table.sort(out)
  return table.concat(out, " ")
end

local function state()
  local M = ataxia and ataxia.mnemosyne or {}
  local B = ataxiaBasher or {}
  return json({ ripple = M.run and M.run.ripple, explore = M.explore and M.explore.on and true or false,
    basher = B.enabled and true or false, manual = B.manual and true or false, inside = inTower(),
    target = target and tostring(target) or nil })
end

-- Where everything stands, so that a part can be read alone.
local function snapshot(w, t)
  w.vit = {}
  local function put(kind, text) if text then add(w, kind, text, t) end end
  put("#", "state " .. state())
  put("V", vitals(w, true))
  put("R", room())
  local i = itemsOf("List")
  if i then put("I", "list " .. json(i)) end
  put("=aff", names(ataxia and ataxia.afflictions))
  put("=def", names(ataxia and ataxia.defences))
  put("T", aim(w, true))
end
function W.snapshot() local w = wr() if w then snapshot(w) end end

local function head(w, why, t)
  t = t or F.now()
  local s = math.floor(t)
  local ours = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  for _, row in ipairs({
    "# LEVI wade record | version " .. tostring(ataxiaVersion) .. " | started " .. os.date("%Y-%m-%d %H:%M:%S", s)
      .. " | epoch " .. string.format("%.3f", t) .. " | our class " .. tostring(ours) .. " | part " .. w.part .. " | " .. tostring(why)
      .. " | rounds " .. (ataxia_roundMode and ataxia_roundMode() or "raw"),
    "# rows: <time> <kind> <text>. The kinds are in misc_scripts/026_Fight_Log.lua. Talk is left out (C). The day changes when the clock goes back." }) do
    w.buf[#w.buf + 1], w.tm[#w.tm + 1] = row, t
  end
  snapshot(w, t)
end

-- ---------------------------------------------------------------------------
-- To the disk
-- ---------------------------------------------------------------------------
-- Take the first n rows out of memory.
local function drop(w, n)
  if n <= 0 then return end
  local buf, tm = {}, {}
  for i = n + 1, #w.buf do buf[#buf + 1], tm[#tm + 1] = w.buf[i], w.tm[i] end
  w.buf, w.tm = buf, tm
  if w.limbo then w.limbo = math.max(1, w.limbo - n) end
end

-- How many rows may go: not the last HOLD seconds (`all`: those too), and nothing of which we do not know that it is the tower.
local function due(w, all)
  local n = #w.buf
  if w.limbo then n = w.limbo - 1 end
  if not all then
    local t = F.now() - W.HOLD
    while n > 0 and w.tm[n] > t do n = n - 1 end
  end
  return n
end

function W.flush(all)
  local w = wr()
  if not w then return end
  if w.limbo and #w.buf - w.limbo > W.LIMBO_ROWS then                  -- a long wait for a line of the tower: the oldest go
    local cutRows = math.floor(W.LIMBO_ROWS / 2)
    local buf, tm = {}, {}
    local from = (w.limbo == 1) and (w.headRows or 0) + 1 or w.limbo    -- the head of a record that is not on the disk yet stays
    for i = 1, #w.buf do
      if i < from or i >= from + cutRows then buf[#buf + 1], tm[#tm + 1] = w.buf[i], w.tm[i] end
    end
    w.buf, w.tm, w.limboCut = buf, tm, (w.limboCut or 0) + cutRows
  end
  local n = due(w, all)
  if n > 0 then
    if not toFile(w, table.concat(w.buf, "\n", 1, n) .. "\n", all) then return end
    drop(w, n)
    w.next = W.FLUSH_ROWS
  end
  if all or (w.bytes or 0) < W.PART_BYTES then return end
  if (w.total or 0) + w.bytes >= W.MAX_BYTES then
    return W.stop("size cap (" .. math.floor(W.MAX_BYTES / 1048576) .. " MB) reached", true)
  end
  -- The next part. Only when this one has its last row on the disk: a refusal leaves everything as it is, for the next tick.
  if not toFile(w, "# stopped: continues in part " .. (w.part + 1) .. "\n") then return end
  closeFile(w)
  w.total, w.bytes, w.part = (w.total or 0) + w.bytes, 0, w.part + 1
  w.name = w.stem .. "_part" .. w.part .. ".log"
  w.path = w.folder .. "/" .. w.name
  local buf, tm, limbo = w.buf, w.tm, w.limbo
  w.buf, w.tm = {}, {}
  head(w, "continued", tm[1])                                          -- before the rows that still wait, with their time
  local added = #w.buf
  for i = 1, #buf do w.buf[added + i], w.tm[added + i] = buf[i], tm[i] end
  if limbo then w.limbo = limbo + added end
end

-- ---------------------------------------------------------------------------
-- When it runs, and what it knows about where we are
-- ---------------------------------------------------------------------------
-- `sure`: a line of the tower said it. Without one the record starts in limbo, and no file is made before that line comes.
function W.start(why, sure)
  if wr() then return wr().path end
  if F.dead("wade") then return nil, "off after faults" end
  if ataxiaTemp.wadeRecFull then return nil, "this wade reached the size cap" end
  local folder = W.dir()
  makeDir(folder)
  local t = F.now()
  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  local stem = os.date("%Y-%m-%d_%H%M%S", math.floor(t)) .. "_" .. safeName(class or "unknown")
  if ataxiaTemp.wadeRecStem == stem then stem = stem .. "b" end        -- two wades in one second never share a file
  ataxiaTemp.wadeRecStem = stem
  ataxiaTemp.wadeRec = { wade = true, folder = folder, stem = stem, name = stem .. ".log", path = folder .. "/" .. stem .. ".log",
    part = 1, startedAt = t, buf = {}, tm = {}, rows = 0, bytes = 0, total = 0, vit = {}, msgs = {}, cut = 0, next = W.FLUSH_ROWS,
    lists = {}, listRows = 0, limbo = not sure and 1 or nil }
  local w = wr()
  w.openList = function(at) w.list, w.listed, w.listRows = at, at, 0 end
  head(wr(), why)
  wr().headRows = #wr().buf
  attach()
  return wr().path
end

function W.sure(why)
  local w = wr()
  if not w then return end
  w.endAt = nil
  if not w.limbo then return end
  w.limbo = nil
  add(w, "#", "in the tower: " .. tostring(why) .. (w.limboCut and " | " .. w.limboCut .. " older rows not kept" or ""))
  w.limboCut = nil
end

local function doubt(w) w.limbo = w.limbo or #w.buf + 1 end

-- Throw the rows away that wait for a line of the tower. Returns how many.
function W.forget()
  local w = wr()
  if not (w and w.limbo) then return 0 end
  local n = #w.buf - w.limbo + 1 + (w.limboCut or 0)
  for i = #w.buf, w.limbo, -1 do w.buf[i], w.tm[i] = nil, nil end
  w.limbo, w.limboCut = #w.buf + 1, nil
  return n
end

function W.stop(why, full)
  local w = wr()
  if not w then return nil end
  if full then ataxiaTemp.wadeRecFull = true end
  if w.limbo == 1 and not w.h and (w.bytes or 0) == 0 and (w.total or 0) == 0 then       -- never sure: nothing is written
    ataxiaTemp.wadeRec = nil
    release()
    return nil, "no line of the tower came"
  end
  local lost = W.forget()
  w.limbo = nil
  w.buf[#w.buf + 1] = "# stopped: " .. tostring(why) .. " | " .. w.rows .. " rows | " .. string.format("%.1f", F.now() - w.startedAt) .. " s | "
    .. w.cut .. " of talk left out" .. (lost > 0 and " | " .. lost .. " rows after the tower not kept" or "")
  w.tm[#w.tm + 1] = F.now()
  W.flush(true)
  closeFile(w)
  ataxiaTemp.wadeRec = nil
  ataxiaTemp.wadeRecLast = w.path
  release()
  if full then echo("<yellow>Wade record<reset>: " .. tostring(why) .. "; the rest of this wade is not recorded.") end
  return w.path
end

-- Should it run now? The setting is read here, so `wadelog raw off` works at once.
function W.ensure(why, sure)
  if wr() then
    if sure then W.sure(why) end
    return
  end
  if not inTower() then return nil, "not in the tower" end
  if not W.wanted() then return nil, "not wanted" end
  return W.start(why, sure)
end

-- "You begin to wade out ..." (trigger mnemosyne/001). A new wade is a new record, whatever the old one still waits for. A paused one goes on.
function W.newWade(paused)
  if paused and wr() and wr().limbo ~= 1 then                          -- the same wade: the same record
    W.forget()                                                         -- what waits is from before this line: from outside
    return W.ensure("the wade goes on", true)
  end
  if wr() then W.stop("a new wade began") end
  ataxiaTemp.wadeRecFull = nil
  return W.ensure("a new wade", true)
end

-- The end line of the wade, and a SURVEY that names another place, are sure. "no SURVEY reply" is not (2026-12-03: it came in the middle of a
-- fight): the rows wait in limbo for LEAVE_WAIT s, and go to the file only when a line of the tower comes.
function W.onLeft(why)
  local w = wr()
  if not w then ataxiaTemp.wadeRecFull = nil; return end
  why = tostring(why or "?")
  if why == "wade ended" then return W.stop("the wade ended") end
  if why:find("^SURVEY: ") or why == "the Mnemosyne let us go" then return W.stop("left the tower") end
  add(w, "#", "left? (" .. why .. ")")
  doubt(w)
  w.endAt = F.now() + W.LEAVE_WAIT
end

-- The link is down: we can come back in another place.
function W.onLink(up)
  local w = wr()
  if not w then return end
  add(w, "#", up and "link up" or "link down")
  if not up then w.msgs, w.open, w.list = {}, nil, nil; W.flush(true) end
  doubt(w)
end

function W.tick()
  W.flush()
  local w = wr()
  if w and w.endAt and F.now() >= w.endAt then return W.stop("left the tower") end
end

function W.status()
  local w = wr()
  local on, why = W.wanted()
  local dead = F.dead("wade")
  local lag = ataxiaLag or {}
  return "raw record: " .. (dead and "STOPPED: " .. dead or (on and "on" or "off") .. " (" .. why .. ")")
    .. (w and string.format(", recording %s (%d rows, %.1f MB%s)", w.name, w.rows, ((w.total or 0) + (w.bytes or 0)) / 1048576,
      w.limbo and "; it waits for a line of the tower" or "") or ", not recording now")
    .. ", folder " .. W.dir()
    .. (lag.median and string.format(". Answers of the game: median %d ms, p95 %d ms (last %d)", lag.median * 1000, lag.p95 * 1000, lag.n) or "")
end

-- `wadelog raw [on|off]` (020 saves the setting).
function W.switch(on)
  if on then
    faults().wade = nil
    return W.ensure("switched on by hand")
  end
  return W.stop("switched off by hand")
end

function F.status()
  local c, s = cfg(), st()
  echo("<cyan>Fight log<reset>: " .. (s and ("<green>recording<reset> " .. s.name .. " (" .. s.rows .. " rows, "
    .. (s.auto and "automatic" or "by hand") .. ")") or "not recording")
    .. " | auto " .. (c.auto and "on" or "off") .. " | idle stop " .. tostring(tonumber(c.idle) or F.IDLE) .. " s")
  echo("  folder: " .. F.dir() .. (ataxiaTemp and ataxiaTemp.fightlogLast and ("  last: " .. ataxiaTemp.fightlogLast) or ""))
  if ataxiaFightShare then ataxiaFightShare.status() end
end

function F.command(arg)
  arg = arg or ""
  local c = cfg()
  local w1, rest = arg:match("^(%S*)%s*(.-)$")
  if w1 == "" or w1 == "status" then return F.status() end
  if w1 == "on" then
    local who = rest ~= "" and rest or (type(target) == "string" and not tonumber(target) and target) or nil
    return F.start(who, "started by hand", false)
  end
  if w1 == "off" then return F.stop("stopped by hand") end
  if w1 == "auto" and (rest == "on" or rest == "off") then
    c.auto = (rest == "on")
    return echo("<cyan>Fight log<reset> auto: " .. rest)
  end
  if w1 == "idle" and tonumber(rest) and tonumber(rest) > 0 then
    c.idle = tonumber(rest)
    return echo("<cyan>Fight log<reset> idle stop: " .. c.idle .. " s")
  end
  if ataxiaFightShare and ataxiaFightShare.command(w1, rest) then return end
  echo("Usage: fightlog [status | on [name] | off | auto on|off | idle <seconds> | last | shared | prompt on|off | token [value|clear] | discord [paste | thread paste | on | off | clear]]")
end

-- Handlers live for the session. On a reload the old ones are killed first; their ids are kept on
-- ataxiaTemp, never saved.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.fightlogHandlers and killAnonymousEventHandler then
  for _, id in ipairs(ataxiaTemp.fightlogHandlers) do pcall(killAnonymousEventHandler, id) end
end
ataxiaTemp.fightlogHandlers = {}
if registerAnonymousEventHandler then
  local h = ataxiaTemp.fightlogHandlers
  local function on(event, fn) h[#h + 1] = registerAnonymousEventHandler(event, fn) end
  on("sysDataSendRequest", function(e, cmd) F.onSent(e, cmd) end)
  on("attacker class detected", function(e, who, class) safely("fight", F.onAttacker, e, who, class) end)
  -- With no recording each of these is two looks at a nil. The meter sees every one first: the pass of a packet starts with its gmcp.
  local function rec(event, fn, wade)
    on(event, function(e, ...)
      if not (st() or wr()) then return end
      if ataxiaLagMeter then safely("lag", ataxiaLagMeter.onEvent) end
      if not wade then fn(e, ...) elseif wr() then safely("wade", fn) end
    end)
  end
  rec("gmcp.Char.Afflictions.Add", function() F.onAffAdd() end)
  rec("gmcp.Char.Afflictions.Remove", function() F.onAffRemove() end)
  rec("gmcp.Char.Defences.Add", function() F.onDefAdd() end)
  rec("gmcp.Char.Defences.Remove", function() F.onDefRemove() end)
  on("tar afflicted", function(e, affs) F.onTarAfflicted(e, affs) end)
  on("target cured aff", function(e, aff) F.onTarCured(e, aff) end)
  on("tar blocked", function(e, who, kind, took) F.onTarBlocked(e, who, kind, took) end)
  rec("gmcp.Char.Vitals", function() W.onVitals() end, true)
  rec("gmcp.IRE.Target.Info", function() W.onTarget() end, true)
  rec("gmcp.Comm.Channel.Text", function() W.onChat() end, true)
  on("gmcp.Comm.Channel.Text", function() if st() then safely("fight", F.onChat) end end)
  for _, what in ipairs({ "List", "Add", "Remove", "Update" }) do
    rec("gmcp.Char.Items." .. what, function() W.onItems(what) end, true)
  end
  rec("gmcp.Room.Info", function() local r = room(); if r then W.write("R", r) end end, true)
  -- The flag ataxiaBasher.inMnemosyne is saved and can be old after a logout: a room alone starts a record in limbo only.
  on("gmcp.Room.Info", function() if not wr() then safely("wade", W.ensure, "inside, seen at a room") end end)
  -- basher/001 ataxiaBasher_mnemHere says both, with its reason. "explore ..." is our own command and no line of the tower.
  local function inside(_, why)
    why = tostring(why or "?")
    safely("wade", W.ensure, why, not why:find("^explore"))
  end
  on("mnemosyne confirmed", inside)
  on("mnemosyne entered", inside)
  on("mnemosyne left", function(_, why) safely("wade", W.onLeft, why) end)
  on("sysDisconnectionEvent", function()
    safely("fight", F.stop, "disconnected")
    safely("wade", W.onLink, false)
    if ataxiaLagMeter then safely("lag", ataxiaLagMeter.reset) end
  end)
  on("sysConnectionEvent", function() safely("wade", W.onLink, true) end)
  on("sysExitEvent", function()
    safely("fight", F.stop, "Mudlet closed")
    safely("wade", W.stop, "Mudlet closed")
  end)
end

-- A reload. An open recording goes on in its file, with the new code behind a new trigger and a new timer.
do
  ataxiaTemp.recFaults = nil
  release(true)
  local s = st()   -- a fight that a version before the shared trigger opened has ids of its own
  if s and s.trig and killTrigger then killTrigger(s.trig) end
  if s and s.timer and killTimer then killTimer(s.timer) end
  if st() or wr() then attach() end
  if wr() then
    safely("wade", W.write, "#", "reloaded, version " .. tostring(ataxiaVersion))
    safely("wade", W.snapshot)
  elseif tempTimer then
    tempTimer(0, function() safely("wade", W.ensure, "inside, seen at a reload") end)       -- after the scripts that come after this one
  end
end
