--[[mudlet
type: script
name: Go Wade
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    GO WADE (v4.7.556): one command that prepares us and takes us into the tower
    ============================================================================
    `gowade` (or `go wade`), `gowade stop`, `gowade go`, `gowade status`, `gowade force`, `gowade here`,
    `gowade mode ascension [level]|off`, `gowade hoard on|off`.

    `gowade here` (2026-12-21) is the wade step alone, for when we already stand at the statue. The mode is saved in
    levi_gowade.lua and added to the wade command; off or unset sends `wade mnemosyne` (the game's Infinite mode). HELP 14.12
    (2026-12-23): WADE MNEMOSYNE [ASCENSION <level>]; it names no NORMAL. Since Changes 469 a wade with a mode needs CONFIRM
    behind it (ataxiaGoWade_wadeCommand).

    supplies ELIXSUM and IR: enough cures for one long wade (mnemosyne/025); `gowade force` wades anyway
    food     the food carried and in the horn (mnemosyne/025), then STAT: peckish or worse eats first (misc_scripts/022)
    check    astronomy (GMCP defence) and the three runes (LOOK ME)
    buff     class switch to Alchemist / Runewarden for what is missing, then back. A refusal that names
             its cause is no failure: no focus on the city's orrery, or a rune that is on us (v4.7.604)
    hoard    the dragon hoard's critical hits and experience, when DEF does not show them (blue dragons; a trip to the lair)
    defup    raise the class defences again: a switch drops them
    traits   the hunting traits, when they differ and the grimoire is ready (misc_scripts/060)
    coin     walk to a tavern, FLIP COIN (24 h cooldown, the bonus lasts 1 h)
    portal   walk to 21722, TOUCH PORTAL -> 1226, duanathar, west -> 68155
    wade     wait for quiet, curing off, WADE MNEMOSYNE, curing on at the boon screen

    One 0.5 s tick drives it. A step is done when the game's STATE says so (class, defence, room);
    a game line is used only where no state exists (a sketched rune, the coin, the wade itself).
    Every step reads what is already true, so a second `gowade` after a stop goes on from there.

    Why the quiet wait: the wade is a 5 s channel and any action of ours ends it ("You cease wading
    into the depths of the Mnemosyne."). On 2026-12-02 the fortify and bind that SIMULTANEITY queues
    (triggers general/012) ended one wade. Evidence: kb/raw/live/gowade_session_2026-12-02.txt.

    Session state is ataxiaTemp.goWade. The coin and the last defence profile of each class are in
    their own file, <profile>/levi_gowade.lua.
]]--

ataxiaGoWade = ataxiaGoWade or {}
local G = ataxiaGoWade

G.TICK           = 0.5
G.ROOM_PORTAL    = 21722    -- Sea Lion Cove
G.ROOM_RAGETEETH = 1226     -- the other side of the portal
G.ROOM_CLOUDS    = 51188    -- GMCP name "On the clouds (indoors)"; the statue is WEST of it
G.ROOM_STATUE    = 68155    -- "A shattered statue", not in the map
-- Tried in this order, after the one that worked last. The first is the maintainer's choice.
G.TAVERNS = {
  { 30417, "the Brass Lantern Inn" },
  { 1731,  "the Crystal Leaf Inn" },
  { 12497, "the Worm and Grub, Mhaldor" },
  { 20725, "the Ascendant's Choice, Tir Murann" },
}
G.COIN_COOLDOWN = 24 * 3600
G.COIN_BONUS    = 3600
G.COIN_RECHECK  = 2 * 3600 -- the game said "too soon" to a coin that our clock called ready
G.SWITCH_RETRY, G.SWITCH_LIMIT = 8, 100   -- the switch cooldown with our lorewarden stone is at most 1 min
-- HELP 4.4.6 (2026-12-15): "Class may not be switched within 8 minutes of any hostile action, both by you or to you." It was 300 s
-- of ours, so a run could stop 3 min too early. The slack is for the tries after it; a hit during the wait starts it again, up to the maximum.
G.AGGRESSIVE_WAIT, G.AGGRESSIVE_SLACK, G.AGGRESSIVE_MAX = 480, 20, 960
G.ACT_RETRY, G.ACT_TRIES       = 6, 4
G.WALK_LIMIT    = 150
G.QUIET         = 4         -- eq and balance up for this long: nothing of ours is still queued
G.QUIET_LIMIT   = 60
G.WADE_LIMIT    = 20        -- from the start line; the channel takes 5 s
G.WADE_TRIES    = 3
G.NO_FOCUS_HOLD = 2 * 3600 -- after the orrery's refusal: no switch to Alchemist only for astronomy

G.RUNES = {
  { "jera",    "rune shaped like a mighty oak" },
  { "algiz",   "rune resembling an elk" },
  { "berkana", "rune like a lion" },
}
-- Only classes with ONE defence profile. A Monk or a Runewarden has several: the last one used is
-- remembered, and with none remembered the run asks.
G.PROFILE = { alchemist = "alchemist", apostate = "apoo", depthswalker = "dw", infernal = "idwc", serpent = "serp" }

local function say(msg) if ataxiaEcho then ataxiaEcho("Go wade: " .. msg) end end
local function sayAggressive(msg)
  -- Go Wade's existing ataxiaEcho output has no subsystem tag. Keep that prefix with leviEcho.
  if leviEcho then leviEcho(nil, "gowade: " .. msg)
  elseif ataxiaEcho then ataxiaEcho("gowade: " .. msg) end
end
local function run() return ataxiaTemp and ataxiaTemp.goWade end
local function room()
  local i = gmcp and gmcp.Room and gmcp.Room.Info
  return i and tonumber(i.num), i and i.name
end
local function mins(s) return string.format("%d min", math.ceil(s / 60)) end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
local function file() return getMudletHomeDir() .. "/levi_gowade.lua" end

function ataxiaGoWade_load()
  local t = {}
  local ok = pcall(table.load, file(), t)
  G.data = (ok and type(t) == "table") and t or {}
  G.data.coin = G.data.coin or {}
  G.data.profiles = G.data.profiles or {}
  if G.data.mode == "normal" then G.data.mode = nil end -- v4.7.800 to 828 took the word; the game has no such mode
end

local function save() pcall(table.save, file(), G.data) end

if not G.data then ataxiaGoWade_load() end

---------------------------------------------------------------------------
-- The coin's clock
---------------------------------------------------------------------------
local RESULT = {
  xp = "+10% experience", crit = "+2% critical hits", both = "+10% experience and +2% critical hits",
  unknown = "a bonus we could not read",
}
local SIDE = { xp = "HEADS", crit = "TAILS", both = "ON ITS EDGE", unknown = "FLIPPED" }

-- Seconds left of the 1 h bonus, and of the 24 h cooldown. Zero when over.
function ataxiaGoWade_coinLeft()
  local c, now = G.data.coin, getEpoch()
  local at = tonumber(c.flippedAt)
  local ends = tonumber(c.endsAt) or (at and at + G.COIN_BONUS) or 0
  return math.max(0, ends - now), at and math.max(0, at + G.COIN_COOLDOWN - now) or 0
end

-- Seconds until a tavern is worth a try again, after the game said "too soon" to a coin that our clock called ready
-- (a flip that we did not see). The game's line names no time left (kb/raw/live/gowade_refusals_2026-12-04.txt).
function ataxiaGoWade_coinRecheckLeft()
  local at = tonumber(G.data.coin.coolSeenAt)
  return at and math.max(0, at + G.COIN_RECHECK - getEpoch()) or 0
end

-- Two reminders. Armed at the flip and again when this file loads, so a reload keeps them.
function ataxiaGoWade_armCoin()
  ataxiaTemp = ataxiaTemp or {}
  for _, id in ipairs(ataxiaTemp.goWadeCoinTimers or {}) do killTimer(id) end
  ataxiaTemp.goWadeCoinTimers = {}
  local left = ataxiaGoWade_coinLeft()
  if left <= 0 then return end
  local what = RESULT[G.data.coin.result] or RESULT.unknown
  local T = ataxiaTemp.goWadeCoinTimers
  if left > 600 then
    T[#T + 1] = tempTimer(left - 600, function() say("the coin (" .. what .. ") ends in 10 minutes.") end)
  end
  T[#T + 1] = tempTimer(left, function() say("the coin's hour is over (" .. what .. ").") end)
end

-- The side, from the game's words. Crown: captured 2026-12-02 (kb/raw/live/coin_flip_2026-12-02.txt).
-- Root and edge are the words of TALISMAN INFO RACLAWICE; their flip lines are not captured.
function ataxiaGoWade_readSide(text)
  local crown = text:find("Crown of Yggdrasil", 1, true)
  local root  = text:find("Root of the Underworld", 1, true)
  if (crown and root) or text:find("%f[%a]edge%f[%A]") then return "both" end
  return crown and "xp" or root and "crit" or "unknown"
end

local function paint()
  if selectString(line, 1) > -1 then setBold(true); fg("gold") end
  deselect()
  resetFormat()
end

-- Trigger mnemosyne/120, the first row of the flip line. It works for a flip by hand too. The server
-- wraps the line in the middle of the side's name, so the rows are joined up to the full stop.
function ataxiaGoWade_onFlip()
  local c = G.data.coin
  c.flippedAt, c.endsAt, c.result, c.reply = getEpoch(), nil, "unknown", nil
  c.coolSeenAt = nil
  c.room = room() or c.room
  save()
  local text, rows = "", 0
  local function take()
    paint()
    text = text .. (text == "" and "" or " ") .. line:gsub("%s+$", "")
    rows = rows + 1
    if not text:find("%.$") and rows < 4 then return tempLineTrigger(1, 1, take) end
    c.reply, c.result = text, ataxiaGoWade_readSide(text)
    save()
    ataxiaGoWade_armCoin()
    ataxiaEcho("<gold>COIN " .. SIDE[c.result] .. ": " .. RESULT[c.result] .. " for 1 hour.<NavajoWhite> Next flip in 24 hours.")
    if c.result == "unknown" then send("def", false) end        -- its coin row names the bonus
  end
  take()
end

-- Trigger mnemosyne/121, the line that follows heads.
function ataxiaGoWade_onCoinBonus() paint() end

-- Trigger mnemosyne/122, the DEF row "You have an experience bonus from a faceless coin lasting another
-- 59 minutes." It sets the clock for a flip that we did not see, and names a side that we could not read.
function ataxiaGoWade_onCoinDef(what, n, unit)
  local c, now = G.data.coin, getEpoch()
  local side = what:find("experience", 1, true) and "xp" or what:find("critical", 1, true) and "crit"
  if not side then return end
  local left = (tonumber(n) or 0) * (unit == "hour" and 3600 or unit == "second" and 1 or 60)
  local ours, cooldown = ataxiaGoWade_coinLeft()
  local was, moved = c.result, math.abs(ours - left) > 120      -- the row drops the seconds
  if ours <= 0 or not RESULT[was] or was == "unknown" then c.result = side
  elseif was ~= side then c.result = "both" end                 -- one row for each bonus
  if moved then
    c.endsAt = now + left
    if cooldown <= 0 then c.flippedAt = now + left - G.COIN_BONUS end
  end
  if not moved and c.result == was then return end
  save()
  ataxiaGoWade_armCoin()
  say("coin, from DEF: " .. RESULT[c.result] .. ", " .. mins(left) .. " left.")
end

---------------------------------------------------------------------------
-- What is true now
---------------------------------------------------------------------------
local function class()
  return (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) or ""
end
local function isClass(name) return class():lower() == name:lower() end
local function ready()
  local v = ataxia and ataxia.vitals
  return v and v.eq and v.bal and true or false
end

---------------------------------------------------------------------------
-- Run control
---------------------------------------------------------------------------
local function dropCollector(r)
  if r.colTrig then killTrigger(r.colTrig); r.colTrig = nil end
  if r.colTimer then killTimer(r.colTimer); r.colTimer = nil end
end

local function curingBack(r)
  if r.wePaused then
    r.wePaused = nil
    send("curing on", false)
  end
end

-- A change to Dragon turns the mapper's gallop off (update_stuff/004). After the hoard trip it goes back on, when we ride again.
local function gallopBack(r)
  local h = r.h
  if not (h and h.gallop) or class():find("Dragon") or (h.mounted and not ataxiaTemp.mounted) then return end
  h.gallop = nil
  if mmp and mmp.settings and mmp.settings.setOption then mmp.settings:setOption("gallop", true) end
end

-- THE GAME'S WORDS AT THE WADE (v4.7.847). gowade stopped at the statue on 2026-12-23 14:20:00 after three tries, and no record of ours held what the
-- game had answered: the wade record begins with the wade. So from the first wade command until the wade begins or the run ends, the game's lines and
-- our wade commands are kept, at most REC_ROWS in one run, and go into the decision log as `# gowade` rows. No talk: the fight log's own test
-- (misc_scripts/026 F.talkReader), and the write waits REC_LATE s for a gmcp message that comes after its line.
local REC_ROWS, REC_LATE = 40, 1
local function wadeRec(r, cmd)
  local c = r.rec
  if not c then
    local reader = ataxiaFight and ataxiaFight.talkReader and ataxiaFight.talkReader()
    if not (reader and ataxiaWhy and ataxiaWhy.note) then return end
    c = { rows = {}, over = 0 }
    c.add = function(text)
      if (r.recRows or 0) >= REC_ROWS then c.over = c.over + 1 return end
      r.recRows = (r.recRows or 0) + 1
      c.rows[#c.rows + 1] = { at = getEpoch(), text = text }
    end
    c.trig = tempRegexTrigger("^(.*)$", function()
      if isPrompt and isPrompt() then return end
      local text = line or ""
      if not text:find("%S") then return end
      local talk, clean = reader.talk(text)
      if not talk then c.add(clean) end
    end)
    c.chat = registerAnonymousEventHandler("gmcp.Comm.Channel.Text", function() reader.heard(c.rows) end)
    r.rec = c
  end
  c.add("> " .. cmd)
end
local function wadeRecEnd(r, how)
  local c = r.rec
  if not c then return end
  r.rec = nil
  killTrigger(c.trig)
  tempTimer(REC_LATE, function()
    killAnonymousEventHandler(c.chat)
    for _, row in ipairs(c.rows) do
      ataxiaWhy.note("gowade " .. os.date("%H:%M:%S", math.floor(row.at)) .. string.format(".%03d", math.floor(row.at % 1 * 1000)) .. " " .. row.text)
    end
    ataxiaWhy.note("gowade: " .. how .. (c.over > 0 and ("; " .. c.over .. " more lines not kept") or ""))
  end)
end

local function cleanup()
  local r = run()
  if not r then return end
  wadeRecEnd(r, "the run ended at '" .. tostring(r.stage) .. "'")
  gallopBack(r)
  dropCollector(r)
  if r.tick then killTimer(r.tick) end
  if r.failedHandler then killAnonymousEventHandler(r.failedHandler) end
  curingBack(r)
  ataxiaTemp.goWade = nil
end

local function stage(name)
  local r = run()
  r.stage, r.since = name, getEpoch()
  r.sentAt, r.tries, r.flag, r.pathFailed, r.walks = nil, 0, nil, nil, 0
end

function ataxiaGoWade_stop(reason)
  local r = run()
  if not r then return say("nothing is running.") end
  local at, walking, origin, final, here = r.stage, r.walking, r.origin, r.final, r.here
  cleanup()
  if walking and mmp and mmp.stop and mmp.autowalking then mmp.stop() end
  local again = final and "" or here and " Type gowade here to try again." or " Type gowade to go on from here."
  if class():find("Dragon") then
    again = (room() == G.ROOM_LAIR and " Type up, then" or " Type") .. " lesserform; gowade starts only from your own class."
  end
  say("stopped at '" .. at .. "': " .. (reason or "you asked") .. "." .. again)
  if not isClass(origin) then say("you are " .. class() .. " now; you started as " .. origin .. ".") end
end

-- Stop and ask: `gowade go` continues at `nextStage`.
local function hold(reason, nextStage)
  local r = run()
  r.resume = nextStage
  stage("held")
  say(reason .. " Type gowade go to continue, or gowade stop.")
end

-- Send an action when eq and balance are up, then again each `every` s, at most `tries` times.
-- False when the tries are used up.
local function attempt(r, cmd, every, tries)
  local now = getEpoch()
  if r.sentAt and now - r.sentAt < every then return true end
  if not ready() then return true end
  if r.tries >= tries then return false end
  r.tries, r.sentAt = r.tries + 1, now
  send(cmd)
  return true
end

-- Read the rows that follow a command for `seconds`, then hand them to cb as a list. `done` ends
-- it early. The game wraps a long line anywhere, so a reader joins the rows before it searches.
local function collect(r, seconds, cb, done)
  dropCollector(r)
  local rows = {}
  local function finish()
    dropCollector(r)
    if run() == r then cb(rows) end
  end
  r.colTrig = tempRegexTrigger("^(.*)$", function()
    if isPrompt and isPrompt() then return end
    rows[#rows + 1] = line or ""
    if done and done(rows) then finish() end
  end)
  r.colTimer = tempTimer(seconds, finish)
end
local function joined(rows) return (table.concat(rows, " "):gsub("%s+", " ")) end

---------------------------------------------------------------------------
-- The city's orrery (v4.7.604)
---------------------------------------------------------------------------
-- ASTRONOMY EMPOWER works only after three alchemists of our city focused its orrery (AB Alchemy 16,
-- kb/raw/abadmin/alchemy_astronomy_16.txt). Until then the game answers "Your city is not focusing upon an
-- astronomical body." (kb/raw/live/gowade_refusals_2026-12-04.txt). No retry changes that. The maintainer's
-- rule (2026-12-04): skip it and move on. So it is no failure, and the run does not stop to ask. The time is
-- saved: for G.NO_FOCUS_HOLD no run switches to Alchemist and back only to hear the same answer.
local function hours(s) return string.format("%g h", s / 3600) end

function ataxiaGoWade_noFocusLeft()
  local at = tonumber(G.data.noFocusAt)
  return at and math.max(0, at + G.NO_FOCUS_HOLD - getEpoch()) or 0
end

-- Trigger mnemosyne/127. An empower by hand counts too.
function ataxiaGoWade_onNoFocus()
  G.data.noFocusAt = getEpoch()
  save()
  local r = run()
  if not (r and r.job == "astronomy") then
    return say("noted: our city's orrery has no focus. gowade does not switch to Alchemist for astronomy for "
      .. hours(G.NO_FOCUS_HOLD) .. ".")
  end
  r.skip.astronomy = true
  say("astronomy skipped: our city's orrery has no focus. For " .. hours(G.NO_FOCUS_HOLD)
    .. " no run switches to Alchemist for it.")
end

-- GMCP gave us astronomy: the orrery is focused again, so the hold ends. An empower by hand counts too. Without this,
-- a run in the 2 h after a refusal skipped a buff that the game would give (review of v4.7.604, F1).
function ataxiaGoWade_onDefAdd()
  local add = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Add
  if add and tostring(add.name or ""):lower() == "astronomy" and G.data.noFocusAt then
    G.data.noFocusAt = nil
    save()
  end
end
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.goWadeDefAdd then killAnonymousEventHandler(ataxiaTemp.goWadeDefAdd) end
ataxiaTemp.goWadeDefAdd = registerAnonymousEventHandler("gmcp.Char.Defences.Add", "ataxiaGoWade_onDefAdd")

---------------------------------------------------------------------------
-- check: LOOK ME
---------------------------------------------------------------------------
-- The description ends at "He is wearing:", or at the second ruled row when we wear nothing.
local function lookDone(rows)
  if rows[#rows]:find("wearing:%s*$") then return true end
  local ruled = 0
  for _, l in ipairs(rows) do if l:find("^%-%-%-%-%-%-%-%-%-%-") then ruled = ruled + 1 end end
  return ruled >= 2
end

-- The runes on us, or nil when the rows are not a LOOK ME answer.
function ataxiaGoWade_readRunes(rows)
  local ruled = false
  for _, l in ipairs(rows) do if l:find("^%-%-%-%-%-%-%-%-%-%-") then ruled = true end end
  if not ruled then return nil end
  local text, found = joined(rows), {}
  for _, rune in ipairs(G.RUNES) do found[rune[1]] = text:find(rune[2], 1, true) ~= nil end
  return found
end

-- HELP 5.1.1: health regeneration counts 3 levels in all; a berkana rune is 1 level, and "None" on top of 3. AUDIT HEALTH (2026-12-16,
-- kb/raw/live/2026-12-16_audit-health-mana.txt) showed it: artefact +3 levels, berkana +1, "Regen Level 3 (1 level unused)". So when our
-- artefact table has a health_regen artefact of level 3 or more, a berkana rune only costs 3 yellow inks and a balance. Other players, and
-- anyone whose table has no such artefact, keep the rune (nil artefact = unknown = sketch).
function ataxiaGoWade_berkanaWasted()
  if not ataxia_artefact then return false end
  local ok, a = pcall(ataxia_artefact, "health_regen")
  return ok and type(a) == "table" and (tonumber(a.level) or 0) >= 3
end

-- The runes that we know are on us (true) or not on us (false), from LOOK ME and the sketch lines. The boon advisor (024) reads it: Berkana
-- Surround does nothing without the rune. Session state: ataxiaTemp, never saved.
function ataxiaGoWade_noteRune(name, on)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.runeOn = ataxiaTemp.runeOn or {}
  ataxiaTemp.runeOn[tostring(name):lower()] = on and true or false
end

local function missingRunes(r)
  local out = {}
  for _, rune in ipairs(G.RUNES) do
    if not r.runes[rune[1]] and not (rune[1] == "berkana" and ataxiaGoWade_berkanaWasted()) then out[#out + 1] = rune[1] end
  end
  return out
end

local S = {}

---------------------------------------------------------------------------
-- supplies: enough cures for one long wade? (mnemosyne/025, the maintainer 2026-12-16)
---------------------------------------------------------------------------
-- ELIXSUM and IR only ask. SUP.NEED is OUR use (Leviticus's wades), so only the maintainer's run stops below it
-- (or on a cure that was not read): `gowade force` wades anyway. Any other player gets the table as advice and goes on.
-- An answer that we cannot read also stops the maintainer's run: the check is the point of the step.
local function supplyStop(r, why)
  r.final = true                                   -- the stop text names gowade force, not "gowade to go on"
  return ataxiaGoWade_stop(why)
end

function S.supplies(r)
  if r.supplyAsked then
    -- Two answers, one after the other, SUP.WAIT s each, from the moment WE sent (a wait for another check is not
    -- counted). At the deadline the same rule as the other supply stops: only the maintainer's own run stops.
    local limit = 2 * ((ataxiaSupplies and ataxiaSupplies.WAIT) or 6) + 2
    if r.stage == "supplies" and getEpoch() - r.askedAt > limit then
      local why = "supplies: no answer from the check in " .. limit .. " s"
      if r.force or not r.ours then say(why .. "; going on."); return stage("food") end
      return supplyStop(r, why .. ". Type gowade force to wade anyway")
    end
    return
  end
  if not ataxiaSupplies_check then
    say("supplies not checked: the supply check (mnemosyne/025) is not loaded.")
    stage("food")
    return S.food(r)
  end
  if ataxiaSupplies_busy and ataxiaSupplies_busy() then return end      -- `levi supplies` is asking: the next tick tries
  r.supplyAsked, r.askedAt = true, getEpoch()
  local ours = ataxia_isMaintainer and ataxia_isMaintainer()
  r.ours = ours
  ataxiaSupplies_check(function(res)
    if run() ~= r or r.stage ~= "supplies" then return end      -- stopped, or gone on at the deadline
    if not res.read then
      if r.force or not ours then say("supplies not checked (" .. res.why .. "); going on."); return stage("food") end
      return supplyStop(r, "supplies not checked: " .. res.why .. ". Type gowade force to wade anyway")
    end
    local notRead = res.notRead or {}
    if #res.below > 0 or #notRead > 0 then
      ataxiaSupplies_print(res.rows, res.below, res.sum, res.source)
      local what = (#res.below > 0 and ("below one long wade of " .. table.concat(res.below, ", ")) or "")
        .. ((#res.below > 0 and #notRead > 0) and "; " or "")
        .. (#notRead > 0 and ("not read: " .. table.concat(notRead, ", ")) or "")
      if not ours then
        say("supplies: " .. what .. ". The table is advice: its need is the maintainer's use, not yours. Going on.")
      elseif not r.force then
        return supplyStop(r, what .. ". Restock, or type gowade force to wade anyway")
      else
        say("supplies: " .. what .. "; gowade force: going on.")
      end
    else
      local low = res.rows[1]
      say("supplies last one long wade (" .. #res.rows .. " cures; the tightest: " .. low.item .. " " .. low.have
        .. " of " .. low.need .. "). levi supplies shows the table.")
    end
    stage("food")
  end, function(err)
    if run() == r and r.stage == "supplies" then
      supplyStop(r, "supplies: an error: " .. err .. ". Type gowade force to wade anyway")
    end
  end)
end

---------------------------------------------------------------------------
-- food: enough food, and not hungry when we leave (the maintainer, 2026-12-16)
---------------------------------------------------------------------------
-- The wade of 2026-12-16 began "weak from hunger" and ended on six pass-outs with no food held
-- (kb/raw/live/2026-12-16_hunger-lines.txt). So: count the food (GMCP inventory and the horn), then STAT. The count stops
-- only below a small floor (025 SUP.FOOD_FLOOR, 10, UNVERIFIED: what one food restores is not measured); STAT is the rule. A hunger of
-- "feeling a bit peckish" or worse eats first (misc_scripts/022 ataxia_hungerStart: one food, STAT, again) until the row
-- says "not hungry" or better. The same rule as the supplies: only the maintainer's own run stops (on too little food,
-- on hunger that eating did not end, or on an answer that did not come); `gowade force` and any other player go on with
-- the reason as advice.
G.FOOD_LIMIT = 12        -- s for the food count (GMCP inventory 6 s + the horn 3 s + slack)
-- OFF for now (the maintainer, 2026-12-17: "We cant II FOOD yet so just comment out this and dont worry about food for
-- now"): GMCP sent no inventory in 6 s and every gowade stopped at 'food'. The stage is skipped with one line; set true to
-- bring it back once the food count can read the inventory.
G.FOOD_ON = false
G.STAT_LIMIT = 8         -- s for the STAT row
G.EAT_LIMIT  = 60        -- s for eating to "not hungry"

local function foodBlock(r, why)
  if r.force or not r.ours then
    say(why .. (r.ours and "; gowade force: going on." or ". The need is the maintainer's; going on."))
    return false
  end
  supplyStop(r, why .. ". Type gowade force to wade anyway")
  return true
end

local function askStat(r)
  r.statAt = getEpoch()
  send("stat", false)
end

function S.food(r)
  if not G.FOOD_ON then
    say("food not checked (off for now).")
    stage("check")
    return S.check(r)
  end
  if r.ours == nil then r.ours = ataxia_isMaintainer and ataxia_isMaintainer() or false end
  if not ataxiaSupplies_foodCheck then
    say("food not checked: the supply check (mnemosyne/025) is not loaded.")
    stage("check")
    return S.check(r)
  end
  local now = getEpoch()
  if not r.foodAskedAt then
    r.foodAskedAt = now
    ataxiaSupplies_foodCheck(function(f)
      if run() ~= r or r.stage ~= "food" or r.food then return end
      r.food = f
      if not f.read then
        if foodBlock(r, "food not counted: " .. tostring(f.why)) then return end
      elseif f.below then
        if foodBlock(r, ataxiaSupplies_foodText(f) .. "; levi restock buys food") then return end
      else
        say(ataxiaSupplies_foodText(f) .. ".")
      end
      askStat(r)
    end)
    return
  end
  if not r.food then
    if now - r.foodAskedAt > G.FOOD_LIMIT then
      r.food = { read = false, why = "no answer in " .. G.FOOD_LIMIT .. " s" }
      if foodBlock(r, "food not counted: no answer in " .. G.FOOD_LIMIT .. " s") then return end
      askStat(r)
    end
    return
  end
  if not r.statAt then return end
  local seen = tonumber(ataxiaTemp.hungerSeenAt)
  local state = ataxiaTemp.hungerState
  local rank = seen and seen >= r.statAt and ataxiaSupplies_hungerRank(state) or nil
  if not rank then
    if not r.eatingSince and now - r.statAt > G.STAT_LIMIT then
      if foodBlock(r, "hunger not read: STAT gave no hunger row in " .. G.STAT_LIMIT .. " s") then return end
      return stage("check")
    end
    if r.eatingSince and now - r.eatingSince > G.EAT_LIMIT then
      if foodBlock(r, "still hungry after " .. G.EAT_LIMIT .. " s of eating") then return end
      return stage("check")
    end
    return
  end
  if rank <= 2 then
    say("hunger: " .. state .. (r.eatingSince and " after eating." or "."))
    return stage("check")
  end
  -- Peckish or worse.
  if not r.eatingSince then
    local have = r.food.read and r.food.have or 0
    if r.food.read and have == 0 then
      if foodBlock(r, "hungry (" .. state .. ") and no food carried or in the horn; levi restock buys food") then return end
      return stage("check")
    end
    r.eatingSince = now
    say("hungry (" .. state .. "): eating first.")
    if ataxia_hungerStart then ataxia_hungerStart(rank - 2, "gowade: " .. state) end
    r.statAt = seen + 0.001  -- the episode asks STAT after each eat; a reading after this one counts
    return
  end
  -- An episode ended (or none could start) and the row still says hungry: the food did not reach "not hungry".
  if not (ataxiaTemp.hungerEp) and now - r.eatingSince > 2 * G.STAT_LIMIT then
    if foodBlock(r, "still " .. state .. " after eating") then return end
    return stage("check")
  end
  if now - r.eatingSince > G.EAT_LIMIT then
    if foodBlock(r, "still " .. state .. " after " .. G.EAT_LIMIT .. " s of eating") then return end
    return stage("check")
  end
end

function S.check(r)
  if r.colTrig then return end
  if r.tries >= 2 then return ataxiaGoWade_stop("LOOK ME gave no answer that we can read") end
  r.tries = r.tries + 1
  collect(r, 4, function(rows)
    r.runes = ataxiaGoWade_readRunes(rows)
    if not r.runes then return end            -- the next tick looks again
    for name, on in pairs(r.runes) do ataxiaGoWade_noteRune(name, on) end
    local need, astro = missingRunes(r), (ataxia.defences or {}).astronomy and "up" or "missing"
    -- The hold saves a switch. An Alchemist needs none, so it tries (review of v4.7.604, F2).
    local wait = (astro == "missing" and not isClass("Alchemist")) and ataxiaGoWade_noFocusLeft() or 0
    if wait > 0 then
      r.skip.astronomy = true
      astro = "missing (our city's orrery had no focus "
        .. string.format("%d min", math.floor((getEpoch() - G.data.noFocusAt) / 60))
        .. " ago: not tried for " .. mins(wait) .. " more)"
    end
    say("astronomy " .. astro .. ", runes "
      .. (#need == 0 and "up" or "missing: " .. table.concat(need, ", ")) .. ".")
    stage("buff")
  end, lookDone)
  send("look me", false)
end

---------------------------------------------------------------------------
-- buff: switch class for what is missing, then back
---------------------------------------------------------------------------
-- The last damage we saw, by us or to us (basher/003): the best clock we have of "any hostile action". nil: none this session.
-- Whether a hit on a DENIZEN counts for the game is not known, so this only tells the player how long; the game's refusal decides.
local function lastHostile()
  local b, at = bashStats or {}, nil
  for _, t in ipairs({ tonumber(b.lastDamageAt) or -1, tonumber(b.lastIncomingAt) or -1 }) do
    if t >= 0 and t <= getEpoch() and t > (at or -1) then at = t end
  end
  return at
end

-- Seconds until 8 minutes have passed since that damage; nil when it is not known, or over already.
local function aggressionLeft()
  local at = lastHostile()
  local left = at and at + G.AGGRESSIVE_WAIT - getEpoch()
  return left and left > 0 and left or nil
end
local function leftText()
  local left = aggressionLeft()
  return left and ("about " .. mins(left) .. " left, from the last damage we saw") or ("up to " .. mins(G.AGGRESSIVE_WAIT))
end

-- Trigger mnemosyne/131. Only the game's refusal starts this wait, never a last-combat clock.
-- Verbatim maintainer paste, 2026-12-09; kb/mechanics/mnemosyne-entry.md.
function ataxiaGoWade_onAggressive()
  local r = run()
  local target = r and r.stage == "buff" and r.job and r.job:match("^switch (.+)$")
  if not target or not r.sentAt or isClass(target) then
    local reason = "ignored aggression refusal: no class switch is waiting"
    local W = ataxiaWhy
    if W and W.open and W.hold and W.close then
      W.open("gowade"); W.hold("%s", reason); W.close("gowade")
    end
    return false, reason
  end
  if r.aggressiveWait and not r.aggressiveWait.switchedAt then
    return false, "already waiting on this aggression refusal; keep the first refusal time"
  end
  r.aggressiveWait = { since = getEpoch(), target = target, firstTry = r.tries }
  sayAggressive("aggressive too recently to switch class -- trying again every " .. G.SWITCH_RETRY
    .. " s (the game wants 8 min without a hostile action: " .. leftText() .. "). gowade stop ends it.")
end

local function needs(r)
  local out = {}
  if not (ataxia.defences or {}).astronomy and not r.skip.astronomy then out[#out + 1] = "Alchemist" end
  if #missingRunes(r) > 0 and not r.skip.runes then out[#out + 1] = "Runewarden" end
  return out
end

function S.buff(r)
  local wait, now = r.aggressiveWait, getEpoch()
  if wait and not wait.switchedAt then
    if isClass(wait.target) then
      wait.switchedAt = now
      -- Observed refusal to observed success, so less than the game's 8 minutes.
      -- Keep only the two timestamps on the run. The measured number goes only to this echo.
      sayAggressive("switched after " .. string.format("%.0f", now - wait.since) .. " s of aggression wait.")
    elseif now >= math.min(math.max(wait.since, lastHostile() or 0) + G.AGGRESSIVE_WAIT + G.AGGRESSIVE_SLACK, wait.since + G.AGGRESSIVE_MAX) then
      return ataxiaGoWade_stop("You have been aggressive too recently to switch class. Wait limit reached for " .. wait.target)
    else
      -- Keep this job even if a buff arrives meanwhile. Its normal timeout does not run during
      -- the aggression wait; after success the next job starts its own normal clock below.
      attempt(r, "class switch " .. wait.target:lower(), G.SWITCH_RETRY, math.huge)
      return true, "waiting for the class switch after the aggression refusal"
    end
  end
  local need = needs(r)
  local target = need[1] or r.origin
  -- Already in a class that has work to do: do that first and save a switch.
  for _, n in ipairs(need) do if isClass(n) then target = n end end

  -- One job at a time: the job changes when a buff lands or a class changes, and its tries restart.
  local job
  if not isClass(target) then job = "switch " .. target
  elseif #need == 0 then return stage("hoard")
  elseif target == "Alchemist" then job = "astronomy"
  else job = missingRunes(r)[1] end
  if r.job ~= job then
    r.job, r.sentAt, r.tries, r.since = job, nil, 0, getEpoch()
  end

  if job == "switch " .. target then
    if getEpoch() - r.since > G.SWITCH_LIMIT then
      if target == r.origin then return ataxiaGoWade_stop("could not switch back to " .. target) end
      r.skip[target == "Alchemist" and "astronomy" or "runes"] = true
      r.failed[#r.failed + 1] = "the switch to " .. target
      return
    end
    r.switched = true
    attempt(r, "class switch " .. target:lower(), G.SWITCH_RETRY, 99)
  elseif job == "astronomy" then
    if not attempt(r, "astronomy empower me", G.ACT_RETRY, G.ACT_TRIES) then
      r.skip.astronomy = true
      r.failed[#r.failed + 1] = "astronomy"
    end
  elseif not attempt(r, "sketch " .. job .. " on me", G.ACT_RETRY, G.ACT_TRIES) then
    r.skip.runes = true
    r.failed[#r.failed + 1] = "the " .. job .. " rune"
  end
end

-- Trigger mnemosyne/119: "With a flourish, you finish sketching a jera rune."
function ataxiaGoWade_onRune(name)
  local r = run()
  if r and r.runes then r.runes[name:lower()] = true end
  -- The finish line names no target (a sketch on a sword or an ally prints the same line,
  -- kb/raw/live/hugalaz_bisect_2026-12-15.txt:9-10), so only a sketch that this run sent "on me" counts as on us.
  if r and r.job and r.job:lower() == name:lower() then ataxiaGoWade_noteRune(name, true) end
end

-- Trigger mnemosyne/128: "There is no need to duplicate runes." (kb/raw/live/gowade_refusals_2026-12-04.txt).
-- The rune that this run sketches is on us already, and LOOK ME did not show it: it counts as on. Without
-- this the run sent the sketch four times and then stopped to ask. Outside a run the game's line says it all.
function ataxiaGoWade_onRuneThere()
  local r = run()
  if r and r.runes and r.job and r.runes[r.job] == false then
    r.runes[r.job] = true
    ataxiaGoWade_noteRune(r.job, true)
    say("the " .. r.job .. " rune is on us already.")
  end
end

---------------------------------------------------------------------------
-- Walking
---------------------------------------------------------------------------
-- True at the room, nil on the way, false when there is no way.
local function walkTo(r, dest)
  if room() == dest then r.walking = nil; return true end
  local now = getEpoch()
  if r.pathFailed or not (mmp and mmp.gotoRoom) or now - r.since > G.WALK_LIMIT or r.walks > 4 then
    if r.walking and mmp and mmp.autowalking then mmp.stop() end
    r.walking = nil
    return false
  end
  if mmp.autowalking then r.sentAt = now; return nil end
  if r.sentAt and now - r.sentAt < 4 then return nil end
  r.sentAt, r.walks, r.walking = now, r.walks + 1, true
  mmp.gotoRoom(dest)
  return nil
end

---------------------------------------------------------------------------
-- hoard: the two bonuses of the dragon hoard (the maintainer, 2026-12-23)
---------------------------------------------------------------------------
-- "before wading we should activate the hoard"; "Yes, gowade makes that trip before the inn process". The hoard is one pool of gold for all
-- blue dragons (kb/mechanics/dragon-hoard.md). HOARD works only in the lair and only as a Dragon: walk to the crater, DRAGONFORM BLUE, ROAR,
-- HOARD BOONS, invest, up, LESSERFORM. His order: runes, astronomy, hoard, inn; and before `defup`,
-- because a change of form empties the defence profile. The runes and the astronomy stay up through it (OURS, 2026-12-23).
-- Never Draconic will or fortitude ("those are a waste"), never a boon that the game lists as active, never the same boon twice in one run.
-- It never stops a run for the bonus: what does not work is said, and the wade goes on. The one stop is a run that cannot get out again.
G.HOARD_WANT  = { "Draconic fury", "Draconic intellect" }  -- +2% critical hits, +10% experience
G.HOARD_FORM  = "dragonform blue"
G.ROOM_CRATER = 38724    -- "Watery heart of the crater"; ROAR there opens the lair
G.ROOM_LAIR   = 55282    -- "Within the lair of the blue dragons", not in our map; `up` leads back
G.HOARD_FRESH = 3600     -- s that a list with both boons counts, when DEF does not show the hoard in lesser form

local function hoardOn()
  if G.data.hoardOn ~= nil then return G.data.hoardOn end
  return ataxia_isMaintainer and ataxia_isMaintainer() or false
end
local function isDragon() return class():find("Dragon") ~= nil end

-- The rows of DEF or HOARD BOONS: what is active, what is on offer (name -> price), and whether each list was there at all.
function ataxiaGoWade_readHoard(rows)
  local out, part = { active = {}, offered = {} }, nil
  for _, l in ipairs(rows) do
    if l:find("^Your glorious wealth would permit you to invest") then part, out.sawOffer = "offered", true
    elseif l:find("^Currently, we have invested our glorious wealth") then part, out.sawActive = "active", true
    else
      local name, price = l:match("^(Draconic %a+)%s*(%d*)")
      if name and part == "active" then out.active[name] = true
      elseif name and part == "offered" and price ~= "" then out.offered[name] = tonumber(price) end
    end
  end
  return out
end

local function hoardMissing(active)
  local out = {}
  for _, b in ipairs(G.HOARD_WANT) do if not (active or {})[b] then out[#out + 1] = b end end
  return out
end
local function names(set)
  local out = {}
  for b in pairs(set) do out[#out + 1] = b end
  table.sort(out)
  return table.concat(out, ", ")
end
-- What we say of the active boons: OURS by name, and that a will or fortitude which stands there was not bought by us (the maintainer read the
-- plain list as a purchase, 2026-12-23: "We ONLY want fury and intellect as the others waste gold!"). A boon holds for every blue dragon.
local function hoardText(active)
  local ours, other = {}, {}
  for b in pairs(active) do other[b] = true end
  for _, b in ipairs(G.HOARD_WANT) do ours[b], other[b] = active[b], nil end
  local text = next(ours) and names(ours) .. " active" or "neither of our two is active"
  return text .. (next(other) and " (" .. names(other) .. " too, not bought by LEVI)" or "")
end

-- Keeps what the game listed. HELP gives no duration, so the end of a boon that we bought is said with its age. `list` is the whole answer
-- of HOARD BOONS: a boon has ended when it is for sale again, or when the list of the active ones came without it.
function ataxiaGoWade_noteHoard(active, where, list)
  local tell = run() and say or function(m) if ataxiaEcho then ataxiaEcho(m) end end
  local d = G.data.hoard or { bought = {} }
  G.data.hoard = d
  if where == "def" and next(active) and not isDragon() then d.defShows = true end
  if where == "lair" or d.defShows then
    for b, at in pairs(d.bought) do
      if not active[b] and (not list or list.sawActive or list.offered[b]) then
        d.bought[b] = nil
        if d.at and d.at > at then
          tell(string.format("%s has ended. It lasted more than %.1f h and less than %.1f h.", b, (d.at - at) / 3600, (getEpoch() - at) / 3600))
        end
      end
    end
  elseif not next(active) then return end                 -- silence of a DEF that may not show the hoard: no news
  d.active, d.at = active, getEpoch()
  save()
end

-- Trigger mnemosyne/167, the header of the active boons, in DEF and in HOARD BOONS. LEVI hides the rows of DEF, so one line says them.
function ataxiaGoWade_onHoardHeader()
  local rows, lair = { line }, room() == G.ROOM_LAIR
  local function take()
    if line:find("^Draconic %a+") then
      rows[#rows + 1] = line
      if #rows < 9 then return tempLineTrigger(1, 1, take) end
    end
    local r = run()
    if r and r.stage == "hoard" then return end           -- the step reads the rows itself
    local h = ataxiaGoWade_readHoard(rows)
    if not next(h.active) then return end
    ataxiaGoWade_noteHoard(h.active, lair and "lair" or "def")
    if ataxiaEcho then ataxiaEcho("the dragon hoard: " .. hoardText(h.active) .. ".") end
  end
  tempLineTrigger(1, 1, take)
end

-- Trigger mnemosyne/168, the hoard took an investment. By hand only the words of the critical hits are known.
function ataxiaGoWade_onHoardInvested()
  local r, d = run(), G.data.hoard or { bought = {} }
  G.data.hoard = d
  local h = r and r.stage == "hoard" and r.h
  local boon = h and h.buying or line:find("critical focus", 1, true) and "Draconic fury" or nil
  if h then h.took = true end
  if not boon then return end
  d.bought[boon] = getEpoch()
  save()
  say(boon .. " is active for every dragon of our colour.")
end

local H = {}
G.HOARD_LIMIT = 60       -- s for one step, also when balance or equilibrium does not come back
local function hoardTry(r, cmd, every, tries) return getEpoch() - r.since <= G.HOARD_LIMIT and attempt(r, cmd, every, tries) end
local function hoardStep(r, name) stage("hoard"); r.h.step = name end
local function hoardOut(r, why)
  if why then say("the hoard: " .. why .. ".") end
  if room() == G.ROOM_LAIR then return hoardStep(r, "up") end
  if isDragon() then return hoardStep(r, "lesser") end
  stage("defup")
end

function H.def(r)
  if r.colTrig then return end
  local d = G.data.hoard or {}
  if d.at and not d.defShows and getEpoch() - d.at < G.HOARD_FRESH and #hoardMissing(d.active) == 0 then
    return hoardOut(r, "both bonuses were active " .. mins(getEpoch() - d.at) .. " ago")
  end
  if not ready() then
    if getEpoch() - r.since > 30 then hoardOut(r, "no balance or equilibrium for 30 s, so no trip") end
    return
  end
  collect(r, 2, function(rows)
    local h, answered = ataxiaGoWade_readHoard(rows), false
    for _, l in ipairs(rows) do
      if l:find("^You have the following defences") or l:find("^You are protected by %d") then answered = true end
    end
    if answered then ataxiaGoWade_noteHoard(h.active, "def")
    elseif r.tries < 1 then r.tries = r.tries + 1 return end   -- no answer is no news: ask once more
    r.h.def = h.active
    local missing = hoardMissing(h.active)
    if #missing == 0 then return hoardOut(r, hoardText(h.active) .. ": nothing to buy") end
    say("the hoard: DEF does not show " .. table.concat(missing, " and ") .. ". To the lair of the blue dragons first (gowade hoard off skips this).")
    hoardStep(r, "walk")
  end)
  send("def", false)
end

function H.walk(r)
  local there = walkTo(r, G.ROOM_CRATER)
  if there then return hoardStep(r, "form") end
  if there == false then hoardOut(r, "cannot walk to the crater (" .. G.ROOM_CRATER .. ") from here, so no bonus this time") end
end

function H.form(r)
  if isDragon() then return hoardStep(r, "roar") end
  if r.h.mounted == nil then
    r.h.mounted = ataxiaTemp.mounted == true
    r.h.gallop = mmp and mmp.settings and mmp.settings.gallop == true or nil
  end
  if not hoardTry(r, G.HOARD_FORM, 12, 3) then hoardOut(r, "Dragonform did not come") end
end

function H.roar(r)
  if room() == G.ROOM_LAIR then return hoardStep(r, "read") end
  if not hoardTry(r, "roar", 6, 3) then hoardOut(r, "the lair did not open") end
end

function H.read(r)
  if r.colTrig or not ready() then
    if not r.colTrig and getEpoch() - r.since > 30 then hoardOut(r, "no balance or equilibrium for 30 s") end
    return
  end
  if r.tries >= 2 then return hoardOut(r, "HOARD BOONS gave no answer that we can read") end
  r.tries = r.tries + 1
  collect(r, 2, function(rows)
    local h = ataxiaGoWade_readHoard(rows)
    if not (h.sawOffer or h.sawActive) then return end    -- the next tick asks again
    ataxiaGoWade_noteHoard(h.active, "lair", h)
    for b in pairs(h.active) do
      if not r.h.def[b] and not r.h.sent[b] and not G.data.hoard.defShows then r.h.blind = true end
    end
    for _, b in ipairs(hoardMissing(h.active)) do
      if h.offered[b] and not r.h.sent[b] then
        r.h.buying = b
        return hoardStep(r, "invest")
      end
    end
    local missing = hoardMissing(h.active)
    hoardOut(r, (next(h.active) and hoardText(h.active) or "no bonus active")
      .. (#missing > 0 and "; not given: " .. table.concat(missing, ", ") or "")
      .. (r.h.blind and ". DEF does not show the hoard in lesser form" or ""))
  end)
  send("hoard boons", false)
end

-- One command for each boon. No confirmation in 12 s: the list is read again, and the boon is not sent a second time.
function H.invest(r)
  local h = r.h
  if not h.sent[h.buying] then
    if not ready() then
      if getEpoch() - r.since > 30 then hoardOut(r, "no balance or equilibrium for 30 s") end
      return
    end
    h.sent[h.buying], h.took, r.sentAt = true, nil, getEpoch()
    return send("hoard invest " .. h.buying:lower())
  end
  if h.took or getEpoch() - r.sentAt > 12 then hoardStep(r, "read") end
end

function H.up(r)
  if room() ~= G.ROOM_LAIR then return hoardOut(r) end
  if not hoardTry(r, "up", 4, 5) then ataxiaGoWade_stop("could not leave the lair of the dragons with UP") end
end

function H.lesser(r)
  if not isDragon() then
    if not r.h.mounted then gallopBack(r) return stage("defup") end
    ataxiaTemp.mounted = false                              -- a Dragon does not ride; the vault line says when we do again
    return hoardStep(r, "mount")
  end
  if not hoardTry(r, "lesserform", 10, 4) then ataxiaGoWade_stop("LESSERFORM did not work; you are still a Dragon") end
end

-- The mount waits in the crater. Its number is known, or nothing is sent.
function H.mount(r)
  local id = ataxia.getMount and tonumber(ataxia.getMount())
  if not ataxiaTemp.mounted and id and hoardTry(r, "vault " .. id, 5, 2) then return end
  if not ataxiaTemp.mounted then say("not mounted again after the Dragonform; the wade goes on.") end
  gallopBack(r)
  stage("defup")
end

function S.hoard(r)
  if not r.h and room() == G.ROOM_LAIR and not isDragon() then   -- a run that was stopped there: the mapper knows no way out
    if not hoardTry(r, "up", 4, 5) then ataxiaGoWade_stop("could not leave the lair of the dragons with UP") end
    return
  end
  if not hoardOn() then stage("defup"); return S.defup(r) end
  r.h = r.h or { step = "def", sent = {}, def = {} }
  H[r.h.step](r)
end

-- `gowade hoard [on|off]`.
function ataxiaGoWade_hoard(word)
  if word == "on" or word == "off" then
    G.data.hoardOn = word == "on"
    save()
  elseif word then return say("usage: gowade hoard on|off.") end
  local d = G.data.hoard or {}
  say("the hoard step is " .. (hoardOn() and "ON: a missing " .. table.concat(G.HOARD_WANT, " or ") .. " is bought in the lair before the wade" or "OFF")
    .. "." .. (d.at and " Last seen " .. mins(getEpoch() - d.at) .. " ago: " .. (next(d.active) and names(d.active) or "nothing active") .. "." or ""))
end

---------------------------------------------------------------------------
-- defup
---------------------------------------------------------------------------
local function profileFor(cls)
  local d = ataxia.settings and ataxia.settings.defences and ataxia.settings.defences.defup or {}
  for _, p in ipairs({ G.data.profiles[cls] or false, G.PROFILE[cls:lower()] or false, cls:lower(), cls }) do
    if p and d[p] then return p end
  end
end

function S.defup(r)
  local def = ataxia.settings and ataxia.settings.defences
  -- A class change empties the profile on the next vitals (update_stuff/004), which would wipe a
  -- defup sent before it. ataxiaTemp.class is that handler's own mark.
  if ataxiaTemp.class ~= class() or getEpoch() - r.since < 2 or not ready() then
    if getEpoch() - r.since > 30 then return ataxiaGoWade_stop("no balance or equilibrium for 30 s") end
    return
  end
  local nextStage = "traits"
  if def and (def.current or "") == "" then   -- not empty: no switch, or the class's own trigger did it
    local p = profileFor(r.origin)
    if not p then
      return hold("no defence profile is known for " .. r.origin .. ". Raise it with defup <profile>.", nextStage)
    end
    systemDefup(p)
  end
  if #r.failed > 0 then
    return hold("this did not go up: " .. table.concat(r.failed, ", ") .. ".", nextStage)
  end
  stage(nextStage)
end

---------------------------------------------------------------------------
-- traits: the hunting set (misc_scripts/060), before the walk. It never stops the run: with no change it goes on at once.
---------------------------------------------------------------------------
function S.traits(r)
  local T = traitPlans
  if not (T and T.auto) then return stage("coin") end
  if not r.traitsAsked then
    if T.needs("hunt") and not ready() and getEpoch() - r.since < 20 then return end -- the defences just went up
    r.traitsAsked = getEpoch() -- a clock of its own: the wait for the balance is no part of the change
    if not T.auto("hunt", T.QUIET_HAND) then return stage("coin") end
    return
  end
  if not T.running() or getEpoch() - r.traitsAsked > 35 then stage("coin") end
end

---------------------------------------------------------------------------
-- coin
---------------------------------------------------------------------------
local function taverns()
  local out, good = {}, tonumber(G.data.coin.room)
  for _, t in ipairs(G.TAVERNS) do if t[1] == good then out[1] = t end end
  for _, t in ipairs(G.TAVERNS) do if t[1] ~= good then out[#out + 1] = t end end
  return out
end

function S.coin(r)
  local _, cooldown = ataxiaGoWade_coinLeft()
  if cooldown > 0 then
    say("the coin is ready again in " .. string.format("%.1f h", cooldown / 3600) .. ": no tavern.")
    return stage("portal")
  end
  local recheck = ataxiaGoWade_coinRecheckLeft()
  if recheck > 0 then
    say("the game said the coin is on its cooldown: no tavern for " .. mins(recheck) .. " more.")
    return stage("portal")
  end
  r.taverns = r.taverns or taverns()
  r.tavern = (r.tavern or 0) + 1
  local t = r.taverns[r.tavern]
  if not t then
    r.tavern, r.taverns = nil, nil
    return hold("no tavern took the coin.", "portal")
  end
  say("walking to " .. t[2] .. " for the coin.")
  stage("tavern")
end

function S.tavern(r)
  local there = walkTo(r, r.taverns[r.tavern][1])
  if there then return stage("flip") end
  if there == false then
    say("cannot walk to " .. r.taverns[r.tavern][2] .. " from here.")
    stage("coin")
  end
end

-- What a reply without the flip line means. The refusal and the cooldown are captured; anything else stops and asks.
-- The cooldown, 2026-12-04 (kb/raw/live/gowade_refusals_2026-12-04.txt): "Fate will not be tempted twice so soon, and
-- a faceless coin lies inert in your palm." The older guess at it (words such as "again") is gone: it also read a
-- bystander's say in the 2 s window, and since v4.7.604 the cooldown starts a 2 h hold (review of v4.7.604, F3).
function ataxiaGoWade_readNoFlip(reply)
  if reply:find("whose fortunes are worth the gamble", 1, true) then return "refused" end
  if reply:find("tempted twice so soon", 1, true) or reply:find("lies inert", 1, true) then return "cooldown" end
  return "failed"
end

-- Trigger mnemosyne/129, the cooldown line, with or without a run (a flip by hand too, review of v4.7.604, F4). When
-- our clock says that the coin is ready, we did not see the flip: for G.COIN_RECHECK no run walks to a tavern. When
-- our clock agrees, the line tells us nothing new, and the game's row says it all.
function ataxiaGoWade_onTooSoon()
  local _, cooldown = ataxiaGoWade_coinLeft()
  if cooldown > 0 then return end
  local fresh = ataxiaGoWade_coinRecheckLeft() == 0
  G.data.coin.coolSeenAt = getEpoch()
  save()
  if fresh and not run() then
    say("noted: the coin is on its cooldown, from a flip that we did not see. gowade walks to no tavern for "
      .. hours(G.COIN_RECHECK) .. ".")
  end
end

-- The flip line itself is read by ataxiaGoWade_onFlip, which stamps flippedAt.
function S.flip(r)
  if r.colTrig then return end
  if not ready() then
    if getEpoch() - r.since > 30 then ataxiaGoWade_stop("no balance or equilibrium for 30 s") end
    return
  end
  local sentAt = getEpoch()
  collect(r, 2, function(rows)
    if (tonumber(G.data.coin.flippedAt) or 0) >= sentAt then return stage("portal") end
    -- Channel talk "(Market): ..." is not the coin's answer.
    local own = {}
    for _, l in ipairs(rows) do if l ~= "" and not l:find("^%(") then own[#own + 1] = l end end
    local reply = joined(own)
    local result = ataxiaGoWade_readNoFlip(reply)
    if result == "refused" then
      say(r.taverns[r.tavern][2] .. " does not count for the coin.")
      return stage("coin")
    end
    if reply ~= "" then say("the coin's answer: " .. reply) end
    if result == "cooldown" then
      -- S.coin sent us here because our clock said the coin was ready, so trigger 129 started the hold.
      say("the coin is on its cooldown, from a flip that we did not see. No tavern for " .. hours(G.COIN_RECHECK) .. ".")
      return stage("portal")
    end
    hold("the coin flip did not work.", "portal")
  end)
  send("flip coin")
end

---------------------------------------------------------------------------
-- portal, clouds, statue
---------------------------------------------------------------------------
-- GMCP adds " (indoors)" to the name. An exact compare with "on the clouds" ended the first live run.
local function onClouds()
  local here, name = room()
  return here == G.ROOM_CLOUDS or (name or ""):lower():find("^on the clouds") ~= nil
end

function S.portal(r)
  local here = room()
  if here == G.ROOM_STATUE then return stage("wade") end
  if here == G.ROOM_CLOUDS then return stage("west") end    -- by number: 3885 over Sapience has the same name
  if here == G.ROOM_RAGETEETH then return stage("wings") end
  if not r.told then r.told = true; say("to the portal.") end
  local there = walkTo(r, G.ROOM_PORTAL)
  if there then return stage("touch") end
  if there == false then ataxiaGoWade_stop("cannot walk to the portal room " .. G.ROOM_PORTAL .. " from here") end
end

function S.touch(r)
  if room() == G.ROOM_RAGETEETH then return stage("wings") end
  if not attempt(r, "touch portal", 4, 4) then ataxiaGoWade_stop("the portal did not take us") end
end

function S.wings(r)
  local here, name = room()
  if here ~= G.ROOM_RAGETEETH then
    if onClouds() then return stage("west") end
    return ataxiaGoWade_stop("duanathar took us to '" .. tostring(name) .. "', not to the clouds")
  end
  if not attempt(r, "say duanathar", 5, 4) then ataxiaGoWade_stop("duanathar did not lift us") end
end

function S.west(r)
  local here, name = room()
  if here == G.ROOM_STATUE then return stage("wade") end
  if not onClouds() then
    return ataxiaGoWade_stop("west of the clouds is '" .. tostring(name) .. "', not the shattered statue")
  end
  if not attempt(r, "west", 4, 4) then ataxiaGoWade_stop("could not go west from the clouds") end
end

---------------------------------------------------------------------------
-- wade
---------------------------------------------------------------------------
-- WADE MNEMOSYNE <mode> NEEDS CONFIRM (Changes 469, 2026-12-23: "you will now be prompted what modes you are about to wade in and will need
-- to append CONFIRM to the command to begin your wade"). The prompt: trigger mnemosyne/169. Whether a wade without a mode asks too is not
-- known: so with a mode `confirm` goes at once, without one it does not, and an answer (or no start line in 5 s) turns it round. Once the game
-- ASKED, the word stays (v4.7.847): on 2026-12-23 14:19:55 the third try dropped it again, 5 s after the game had asked for it.
local function wadeConfirm(r)
  if r.confirm ~= nil then return r.confirm end
  return G.data.mode ~= nil
end

function S.wade(r)
  local now = getEpoch()
  if r.wadeAt then                                      -- the channel runs
    if now - r.wadeAt > G.WADE_LIMIT then ataxiaGoWade_stop("the wade began, but no boon screen came in " .. G.WADE_LIMIT .. " s") end
    return
  end
  if room() ~= G.ROOM_STATUE then return ataxiaGoWade_stop("we are no longer at the shattered statue") end
  if r.sentAt then
    if now - r.sentAt < 5 then return end
    r.sentAt = nil                                      -- no start line: one try is used
    if not r.asked then r.confirm = not wadeConfirm(r) end -- the other form next: which one the game wants here we may have wrong
  end
  if r.tries >= G.WADE_TRIES then return ataxiaGoWade_stop("the wade did not start or did not last, " .. r.tries .. " tries") end

  r.quietAt = ready() and (r.quietAt or now) or nil
  if not r.wePaused then
    if not r.flag then r.flag = true; say("at the statue; waiting for the defences to finish.") end
    if (r.quietAt and now - r.quietAt >= G.QUIET) or now - r.since > G.QUIET_LIMIT then
      r.wePaused, r.pausedAt = true, now
      send("curing off", false)
    end
    return
  end
  -- Paused. One more second of quiet, for a command that was on its way.
  if not ((ataxia.settings or {}).paused or now - r.pausedAt > 3) then return end
  if not r.quietAt or now - math.max(r.quietAt, r.pausedAt) < 1 then
    if now - r.pausedAt > 45 then ataxiaGoWade_stop("no balance or equilibrium for the wade") end
    return
  end
  r.tries, r.sentAt = r.tries + 1, now
  local cmd = ataxiaGoWade_wadeCommand(wadeConfirm(r))
  if G.data.mode then say("mode " .. G.data.mode:upper() .. ": sending " .. cmd .. ".") end
  wadeRec(r, cmd)
  send(cmd)
end

-- `wade mnemosyne`, plus the saved mode word, plus `confirm` (unset: with a mode).
function ataxiaGoWade_wadeCommand(confirm)
  if confirm == nil then confirm = G.data.mode ~= nil end
  return "wade mnemosyne" .. (G.data.mode and (" " .. G.data.mode) or "") .. (confirm and " confirm" or "")
end

-- Trigger mnemosyne/169: the game asks for CONFIRM. Our wade went without it: once more at once, with it, and the asked one is no try.
function ataxiaGoWade_onConfirmAsked()
  local r = run()
  if not r or r.stage ~= "wade" or not r.sentAt or r.wadeAt or getEpoch() - r.sentAt > 5 then return end
  r.asked = true                                        -- the form is known now: S.wade keeps it for the later tries
  if wadeConfirm(r) then return end                     -- it had one: the next try goes when this one is over
  r.confirm, r.sentAt = true, getEpoch()
  local cmd = ataxiaGoWade_wadeCommand(true)
  say("the game asks for CONFIRM: sending " .. cmd .. ".")
  wadeRec(r, cmd)
  send(cmd)
end

-- Trigger mnemosyne/172 (v4.7.833): "You currently walk in Divine Grace and may neither be harmed nor harm another. To leave this state of protection,
-- you must RENOUNCE GRACE." After a death that we embraced the game refuses the wade so (OURS, 2026-12-23 14:19:44: three tries, and gowade stopped).
-- The maintainer renounced it by hand and the wade began, so gowade does that once; it costs 5.05 s of equilibrium (OURS), and HELP 6.14 names no
-- penalty. The refused wade is no try, and the CONFIRM form stays as it was.
function ataxiaGoWade_onGrace()
  local r = run()
  if not r or r.stage ~= "wade" or not r.sentAt or r.wadeAt or getEpoch() - r.sentAt > 5 then return end
  if r.graceAt then return ataxiaGoWade_stop("Divine Grace still holds after RENOUNCE GRACE") end
  r.graceAt, r.pausedAt = getEpoch(), getEpoch()
  r.sentAt, r.quietAt, r.tries = nil, nil, math.max(0, r.tries - 1)
  say("Divine Grace refuses the wade: sending renounce grace, then the wade again.")
  wadeRec(r, "renounce grace")
  send("renounce grace")
end

-- `gowade mode [ascension [level]|off]`. The game has two modes (HELP 14.12, 2026-12-23): INFINITE, which a wade without a word is, and
-- ASCENSION <level>. `normal` was a guess of ours (v4.7.800): it means the default now.
local DEFAULT_MODE = { off = true, normal = true, infinite = true }
function ataxiaGoWade_mode(word)
  local level = word and word:match("^ascension%s*(%d*)$")
  if level then
    G.data.mode = "ascension" .. (level ~= "" and (" " .. level) or "")
    save()
  elseif DEFAULT_MODE[word or ""] then
    G.data.mode = nil
    save()
  elseif word then
    return say("usage: gowade mode ascension, gowade mode ascension <level>, or gowade mode off (the Infinite wade).")
  end
  say("wade mode " .. (G.data.mode and G.data.mode:upper() or "OFF") .. ": gowade sends " .. ataxiaGoWade_wadeCommand() .. ".")
end

-- Trigger mnemosyne/001, the start line. A wade by hand has no run and changes nothing.
function ataxiaGoWade_onWadeStart()
  local r = run()
  if r and r.stage == "wade" then r.wadeAt = getEpoch(); wadeRecEnd(r, "the wade began") end
end

-- Trigger mnemosyne/118: "You cease wading into the depths of the Mnemosyne."
function ataxiaGoWade_onWadeCeased()
  local r = run()
  if not r or r.stage ~= "wade" then return end
  r.wadeAt, r.sentAt, r.quietAt, r.pausedAt = nil, nil, nil, getEpoch()
  if r.tries < G.WADE_TRIES then say("the wade broke off; trying again.") end
end

-- Triggers mnemosyne/004 (the boon screen) and 006 (GO!), and a shrine's offer (mnemosyne/004 M.onShrineLine): we are in.
function ataxiaGoWade_onEntered()
  local r = run()
  if not r or r.stage ~= "wade" then return end
  cleanup()
  local left = ataxiaGoWade_coinLeft()
  say("in the Mnemosyne, curing is on again." .. (left > 0 and " The coin has " .. mins(left) .. " left." or ""))
end

-- Trigger mnemosyne/007.
function ataxiaGoWade_onDeath()
  if run() then ataxiaGoWade_stop("you were slain") end
end

---------------------------------------------------------------------------
-- The tick and the commands
---------------------------------------------------------------------------
function ataxiaGoWade_tick()
  local r = run()
  if not r then return end
  r.tick = nil
  local ok, err = pcall(S[r.stage] or function() end, r)
  if not ok then
    if run() then ataxiaGoWade_stop("an error: " .. tostring(err)) end
    return
  end
  if run() == r then r.tick = tempTimer(G.TICK, ataxiaGoWade_tick) end
end

-- `here`: only the wade step (`gowade here`), at the statue.
function ataxiaGoWade_start(force, here)
  ataxiaTemp = ataxiaTemp or {}
  local r = run()
  if r then return say(r.stage == "held" and "waiting for you: gowade go, or gowade stop." or "already running, at '" .. r.stage .. "'.") end
  if ataxiaBasher and ataxiaBasher.inMnemosyne then return say("not started: you are in the Mnemosyne.") end
  if ataxiaBasher and ataxiaBasher.enabled then return say("not started: autobash is on. Turn it off first.") end
  if ataxiaTemp.restock or ataxiaTemp.restockPending then
    return say("not started: levi restock is running (levi restock stop ends it).")
  end
  if not room() or class() == "" then return say("not started: no GMCP room or class yet.") end
  if class():find("Dragon") or class():find("Elemental") then
    return say("not started: leave " .. class() .. " form first.")
  end
  if here then
    local num, name = room()
    if num ~= G.ROOM_STATUE then
      return say("not started: you are not at the shattered statue (you are in " .. tostring(name or num)
        .. "). gowade takes you there.")
    end
    ataxiaTemp.goWade = { origin = class(), skip = {}, failed = {}, here = true }
    stage("wade")
    say("the wade step only. " .. (G.data.mode and ("Mode " .. G.data.mode:upper() .. ".") or ""))
    return ataxiaGoWade_tick()
  end
  if ataxia.settings and ataxia.settings.paused then
    say("curing was off; turning it on, or no defence goes up.")
    send("curing on", false)
  end
  local cur = ataxia.settings and ataxia.settings.defences and ataxia.settings.defences.current or ""
  if cur ~= "" and G.data.profiles[class()] ~= cur then
    G.data.profiles[class()] = cur
    save()
  end
  ataxiaTemp.goWade = { origin = class(), skip = {}, failed = {}, force = force and true or nil }
  ataxiaTemp.goWade.failedHandler = registerAnonymousEventHandler("mmapper failed path", "ataxiaGoWade_onPathFailed")
  stage("supplies")
  say("started as " .. class() .. "." .. (force and " gowade force: a supply shortfall does not stop it." or ""))
  ataxiaGoWade_tick()
end

function ataxiaGoWade_onPathFailed()
  local r = run()
  if r and r.walking then r.pathFailed = true end
end

function ataxiaGoWade_status()
  local r = run()
  say(r and ("at '" .. r.stage .. "'.") or "not running.")
  ataxiaGoWade_mode()
  if hoardOn() then ataxiaGoWade_hoard() end
  local aggression = r and r.aggressiveWait
  if aggression and not aggression.switchedAt then
    sayAggressive("aggression wait for " .. aggression.target .. " since epoch " .. tostring(aggression.since)
      .. " (" .. string.format("%.0f", getEpoch() - aggression.since) .. " s ago), "
      .. (r.tries - aggression.firstTry + 1) .. " tries including the first refusal; " .. leftText() .. ".")
  end
  local bonus, cooldown = ataxiaGoWade_coinLeft()
  if bonus > 0 then say("coin: " .. (RESULT[G.data.coin.result] or RESULT.unknown) .. ", " .. mins(bonus) .. " left.") end
  local recheck = ataxiaGoWade_coinRecheckLeft()
  say(cooldown > 0 and ("the coin can be flipped again in " .. string.format("%.1f h", cooldown / 3600) .. ".")
    or recheck > 0 and ("the game said the coin is on its cooldown, from a flip that we did not see; gowade tries a "
      .. "tavern again in " .. mins(recheck) .. ".")
    or "the coin is ready, as far as we know.")
  local wait = ataxiaGoWade_noFocusLeft()
  if wait > 0 then
    say("astronomy: our city's orrery had no focus; no switch to Alchemist for it for " .. mins(wait) .. " more.")
  end
end

-- Alias mnemosyne/003.
function ataxiaGoWade_command(arg)
  arg = arg and arg:lower()
  if arg == "here" then return ataxiaGoWade_start(false, true) end
  if arg and arg:find("^mode") then return ataxiaGoWade_mode(arg:match("^mode%s+(.-)%s*$")) end
  if arg and arg:find("^hoard") then return ataxiaGoWade_hoard(arg:match("^hoard%s+(%S+)$")) end
  if arg == "stop" then return ataxiaGoWade_stop() end
  if arg == "status" then return ataxiaGoWade_status() end
  if arg == "go" then
    local r = run()
    if not r or r.stage ~= "held" then return say("nothing waits for an answer.") end
    local nextStage = r.resume
    r.resume = nil
    return stage(nextStage)
  end
  ataxiaGoWade_start(arg == "force")
end

ataxiaGoWade_armCoin()
