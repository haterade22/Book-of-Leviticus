--[[mudlet
type: script
name: Wade Stones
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
    WADE STONES: WADE SKIP <stone> at the right screen, by itself (`mnem stones`)
    ============================================================================
    The maintainer, 2026-12-14: "On our first ripple we should also try and wade skip a wade stone of lessers
    to get death's demise on the first ripple to increase chances of maxing it out. We get to use one wade
    stone of legend. Research, conduct analysis and implement a system that we use stones when you judge
    useful and keep ongoing and automatic."

    The game's rules (HELP 14.12, kb/raw/live/wade_stones_2026-12-14.txt; kb/mechanics/wade-stones.md):
    WADE SKIP tailors the NEXT NON-BOSS offering; one tailoring pending at a time; not while choosing boons;
    a boss floor's offering does not consume it. Per run: Classes 3, Legend 1 (ripples 10+), Lessers 1.

    THE PLAN (the analysis with its numbers: kb/mechanics/wade-stones.md, "Our plan"):
      * Lessers  - the first screen we can tailor: after the claim of the starter screen, so the screen at
                   the end of ripple 1 offers Death's Demise (the pool is Strength of Lessers, Resilience of
                   Lessers and Death's Demise). Not beside Gravedigger (Death's Demise is dead beside it).
      * Legend   - the first non-boss screen from ripple 10 on: sent after the claim of the ripple 10 boss
                   screen, so it tailors the screen of ripple 11. Earlier is held longer; nothing is learned
                   by waiting, because the stone tailors a screen that we cannot see yet.
      * Classes  - the next non-boss screens, up to St.classUses(class) a run (3; 1 for a thin or unmeasured
                   class pool). A class whose stones look for ONE boon (St.CLASS_GOAL) stops when that boon is held.
      * Defence  - each other non-boss screen up to St.DEFENCE_TO (v4.7.840, the maintainer, 2026-12-23: "Do analysis on if there are
                   stones we should be throwing and when to maximize our wades"), while we hold some.
      * Offence, Utility - never: Offence is worth less than a normal screen at every depth, Utility on the first screens; later it gains little.
    The SEND MOMENT: after the last claim of a screen (St.SETTLE s, so "Claim another boon." has come), before
    GO!. Never while a screen is open, never in a wave (GO! to the next screen), never in a paused climb,
    never when the next ripple is a boss floor (we wait one screen instead of relying on the carry-over),
    never while a tailoring is pending. A stone is counted only on the game's line "You cast the wade stone
    across the river Mnemosyne"; no answer in St.CONFIRM_WAIT s = not counted, the lines that came are
    shown, and a kind is tried at most St.FAIL_MAX times a run. NOTHING here buys: no MEMSHOP BUY.

    WHO: ON for the maintainer only (the PM's decision, 2026-12-14: a stone costs 50-100 threads, and no other
    player asked for it). Every other player is told once, at a boon screen, that it exists and how to switch it
    on (`mnem stones on`); `ataxia.settings.wadeStones.on` is written only by `mnem stones on|off`.

    THE RIPPLE IS THE GAME'S: the ripple whose screen a stone tailors is the number of the first "You wade N
    ripples deep" after the screen opened (the screen's own WADE STATUS says the NEXT ripple), never a counter
    of ours. With no such line yet we ask (`wade status`) and decide when it comes. A screen is NEW only after a
    wave (GO!) or at a fresh wade's start: a reroll, a reprint and a resume's screen use no pending tailoring.

    State: the stock is session state (ataxiaTemp.wadeStones). The run's counts and the pending tailoring
    are on the run history (`M.history.stones`, saved to disk with it), keyed by the run number, and the
    climb record is opened with it, so a pause, a reload (reporting off too) and a restart keep them.
]]--

ataxiaStones = ataxiaStones or {}
local St = ataxiaStones

St.LIMIT = { Classes = 3, Legend = 1, Lessers = 1 }          -- per run, HELP 14.12
St.LEGEND_FROM = 10                                          -- "Legend - once, only in ripples 10+"
St.DEFENCE_TO = 19                                           -- past it 24 more stones gained 1% at most (kb/mechanics/wade-stones.md, 2026-12-23)
-- What a class's Classes stones are for, when it is one boon. Toxicologist: +71% damage (OURS, 2026-12-23).
St.CLASS_GOAL = { serpent = "Toxicologist" }
St.SHOP = {                                                   -- MEMSHOP LIST, 2026-12-14: { item, threads }
  Offence = { 97, 30 }, Defence = { 98, 30 }, Utility = { 99, 30 },
  Classes = { 100, 50 }, Legend = { 101, 100 }, Lessers = { 102, 75 },
}
-- Classes stones a run, by class. 3 where our wades show the class pool beats a normal screen and the pool has
-- 11+ boons (kb/mechanics/wade-stones.md, "Classes"); every other class 1: a thin pool (8-9 boons seen) gives
-- repeats, and a class with no measurement gets one test a run.
St.CLASS_USES = { runewarden = 3, blademaster = 3, monk = 3, serpent = 3, bard = 3, magi = 3, dragon = 3 }
St.CLASS_USES_DEFAULT = 1
St.SETTLE = 1.5        -- s after "A fulgent eddy falls still.": a second pick's line comes in the same breath
St.STOCK_WAIT = 1.5    -- s for the rows of `ii stone`
St.CONFIRM_WAIT = 5    -- s for "You cast the wade stone ..."
St.BLEED_AGAIN = 6     -- s to the second look when we bleed: a tick of it comes each 5.5 s
St.FAIL_MAX = 2        -- unanswered sends of one kind in one run
St.CAST_WRAP = 3       -- s: a "tailored to <X> Boons" row continues a cast line only this soon after it

local function now() return (getEpoch and getEpoch()) or os.time() end
local function MN() return ataxia and ataxia.mnemosyne end

-- Saved setting: unset = ON for the maintainer, OFF for every other player; written only by `mnem stones on|off`.
function St.cfg()
  ataxia = ataxia or {}
  ataxia.settings = ataxia.settings or {}
  local c = ataxia.settings.wadeStones
  if type(c) ~= "table" then c = {}; ataxia.settings.wadeStones = c end
  return c
end
function St.on()
  local on = St.cfg().on
  if on ~= nil then return on == true end
  return ataxia_isMaintainer ~= nil and ataxia_isMaintainer() == true
end

-- Another player (the setting unset, not the maintainer): one line, once, at a boon screen.
function St.tellOnce()
  local c = St.cfg()
  if c.on ~= nil or c.told or St.on() then return false end
  c.told = true
  if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
  local M = MN()
  local msg = "<gold>stones:<reset> wade stones (MEMSHOP) can be skipped by themselves: Lessers for Death's Demise on "
    .. "ripple 1, Classes, Legend on ripple 11, Defence up to ripple 19. It is off; <white>mnem stones on<reset> switches it on."
  if M and M.echo then M.echo(msg) elseif ataxiaEcho then ataxiaEcho(msg) end
  return true
end

-- Session state: never saved.
function St.S()
  ataxiaTemp = ataxiaTemp or {}
  local s = ataxiaTemp.wadeStones
  if type(s) ~= "table" then s = {}; ataxiaTemp.wadeStones = s end
  if type(s.stock) ~= "table" then s.stock = { ids = {} } end
  if type(s.stock.ids) ~= "table" then s.stock.ids = {} end
  return s
end

-- The run's record, on the run history (saved with it). A new run number starts a new one.
function St.rec()
  local M = MN()
  local h = M and M.history
  if type(h) ~= "table" then return nil end
  local r = h.stones
  if type(r) ~= "table" or r.run ~= h.run then
    r = { run = h.run, uses = {}, fails = {}, warned = {} }
    h.stones = r
  end
  r.uses, r.fails, r.warned = r.uses or {}, r.fails or {}, r.warned or {}
  return r
end

-- A use is written: the climb record must exist, or a reload before the first ripple line (reporting off: the
-- starter screen sends nothing) reads the climb as missing and starts a new run number (004 onRipple), which
-- would forget this record. Written directly, not through M._climbMark (that also marks the band trial).
local function keepClimb()
  local M = MN()
  if M and M._climbKeep then M._climbKeep() end
end

local function save()
  keepClimb()
  local M = MN()
  if M and M._historySaveSoon then pcall(M._historySaveSoon) end
end

local function say(text)
  local M = MN()
  local msg = "<gold>stones:<reset> " .. text
  if M and M.echo then M.echo(msg) elseif ataxiaEcho then ataxiaEcho(msg) end
end

local function row(action, why, facts)
  if ataxia_decision then ataxia_decision("stones", action, why, facts and { facts = facts } or nil) end
end

local function killTimer_(key)
  local s = St.S()
  if s[key] then pcall(killTimer, s[key]); s[key] = nil end
end

local function killAnswers()
  local s = St.S()
  if s.answerTrig then pcall(killTrigger, s.answerTrig); s.answerTrig = nil end
end

-- The kind of a stone from the game's words: "Classes", "Legend", "Legendary", "Lessers", "Starter",
-- "Class/Racial", "Offensive" ... (the tailored fragment names the POOL, not the stone).
function St.kindOf(text)
  local t = tostring(text or ""):lower()
  if t:find("legend", 1, true) then return "Legend" end
  if t:find("lesser", 1, true) or t:find("starter", 1, true) then return "Lessers" end
  if t:find("class", 1, true) or t:find("racial", 1, true) then return "Classes" end
  if t:find("offen", 1, true) then return "Offence" end
  if t:find("defen", 1, true) then return "Defence" end
  if t:find("utility", 1, true) then return "Utility" end
  return nil
end

-- A boss floor: every fifth ripple (our 207 wades: bosses at 5, 10, ... 45 and nowhere else), or the
-- objective of the ripple we stand in names one.
function St.isBoss(r)
  r = tonumber(r)
  if not r or r < 1 then return false end
  if r % 5 == 0 then return true end
  local M = MN()
  return M ~= nil and M.run ~= nil and M.run.boss ~= nil and tonumber(M.run.ripple) == r
end

function St.classUses(class)
  local c = type(class) == "string" and class:lower() or ""
  return math.min(St.LIMIT.Classes, St.CLASS_USES[c] or St.CLASS_USES_DEFAULT)
end

function St.count(kind)
  local ids = St.S().stock.ids[kind]
  return type(ids) == "table" and #ids or 0
end

-- The ripple whose end-screen the next WADE SKIP would tailor (before the boss rule): the number of the first
-- ripple line after the screen opened, or nil when the game has not said it yet.
function St.upcoming()
  return tonumber(St.S().nextRipple)
end

-- The maintainer, 2026-12-21: the first Death's Demise before ripple 15 or not at all (014, DEMISE_BEFORE: the same number).
St.DEMISE_BEFORE = 15

-- THE RULE, pure. c = { U, uses, fails, stock (count per kind), class, held (set of boon names), pending }.
-- Returns kind (or nil), why, short (kinds that are due but not held), skips ({ kind, why }).
function St.plan(c)
  local uses, fails, stock, held = c.uses or {}, c.fails or {}, c.stock or {}, c.held or {}
  local short, skips = {}, {}
  if c.pending then
    return nil, "a tailoring is pending (" .. tostring(c.pending.kind) .. "): one at a time", short, skips
  end
  local U = tonumber(c.U) or 0
  if U < 1 then return nil, "the ripple is not known yet", short, skips end
  if St.isBoss(U) then
    return nil, "ripple " .. U .. " is a boss floor: its screen is never tailored, the stone waits one screen", short, skips
  end
  local function tried(kind) return (tonumber(fails[kind]) or 0) >= St.FAIL_MAX end
  local function used(kind) return tonumber(uses[kind]) or 0 end
  -- Lessers: Death's Demise as early as we can.
  if used("Lessers") < St.LIMIT.Lessers and not tried("Lessers") then
    if held["Gravedigger"] then
      skips[#skips + 1] = { "Lessers", "Gravedigger is held: Death's Demise is dead beside it" }
    elseif U >= St.DEMISE_BEFORE and not held["Death's Demise"] then
      skips[#skips + 1] = { "Lessers", "ripple " .. U .. ": a first Death's Demise is good only before ripple " .. St.DEMISE_BEFORE }
    elseif (stock.Lessers or 0) > 0 then
      return "Lessers", "Death's Demise on the screen of ripple " .. U .. " (the Lessers pool: Strength of Lessers, "
        .. "Resilience of Lessers, Death's Demise)", short, skips
    else
      short[#short + 1] = "Lessers"
    end
  end
  -- Legend: the first non-boss screen from ripple 10.
  if used("Legend") < St.LIMIT.Legend and not tried("Legend") then
    if U < St.LEGEND_FROM then
      skips[#skips + 1] = { "Legend", "ripple " .. U .. ": the game allows it from ripple " .. St.LEGEND_FROM }
    elseif (stock.Legend or 0) > 0 then
      return "Legend", "a legendary on the screen of ripple " .. U .. ", the first non-boss screen from ripple "
        .. St.LEGEND_FROM .. ": held the longest", short, skips
    else
      short[#short + 1] = "Legend"
    end
  end
  -- Classes: the next screens, as many as the class pool is worth.
  local lim = St.classUses(c.class)
  local goal = St.CLASS_GOAL[type(c.class) == "string" and c.class:lower() or ""]
  if goal and held[goal] then
    skips[#skips + 1] = { "Classes", goal .. " is held: that is what they are for" }
  elseif used("Classes") < lim and not tried("Classes") then
    if (stock.Classes or 0) > 0 then
      return "Classes", "class boons on the screen of ripple " .. U .. " (" .. (used("Classes") + 1) .. " of "
        .. lim .. " for " .. tostring(c.class or "this class") .. ")", short, skips
    else
      short[#short + 1] = "Classes"
    end
  end
  -- Defence: the other screens while a boon is still held for long.
  if U > St.DEFENCE_TO then
    skips[#skips + 1] = { "Defence", "ripple " .. U .. ": worth it only up to ripple " .. St.DEFENCE_TO }
  elseif not tried("Defence") then
    if (stock.Defence or 0) > 0 then
      return "Defence", "defensive boons on the screen of ripple " .. U .. " (worth it up to ripple " .. St.DEFENCE_TO .. ")", short, skips
    end
    short[#short + 1] = "Defence"
  end
  return nil, "no stone is due", short, skips
end

-- About how many stones of a kind a wade from ripple 1 uses, for the shopping line. Defence: the non-boss screens up to
-- St.DEFENCE_TO that Lessers, Legend and Classes leave free (more when one of those is not thrown: 16 at most).
function St.perWade(kind, class)
  if kind == "Classes" then return St.classUses(class) end
  if kind ~= "Defence" then return St.LIMIT[kind] or 0 end
  local n = 0
  for r = 1, St.DEFENCE_TO do if r % 5 ~= 0 then n = n + 1 end end
  return n - St.LIMIT.Lessers - St.LIMIT.Legend - St.classUses(class)
end

local function stockCounts()
  local t = {}
  for kind in pairs(St.SHOP) do t[kind] = St.count(kind) end
  return t
end

local function ctxNow()
  local M, r = MN(), St.rec()
  local held = (M and M._heldBoons and M._heldBoons()) or {}
  return {
    U = St.upcoming(), uses = r and r.uses, fails = r and r.fails, stock = stockCounts(),
    class = M and M.boonClass and M.boonClass() or nil, held = held, pending = r and r.pending,
  }
end

-- ---------------------------------------------------------------------------
-- The stock: `ii stone` rows (trigger mnemosyne/142)
-- ---------------------------------------------------------------------------
--   "   stone607604         a wade stone of Classes"   (kb/raw/live/wade_stones_2026-12-14.txt)
function St.onStockRow(id, kindText)
  local kind = St.kindOf(kindText)
  if not (kind and id) then return false end
  local s = St.S()
  s.stock.ids[kind] = s.stock.ids[kind] or {}
  local key = "stone" .. tostring(id):gsub("^stone", "")
  for _, x in ipairs(s.stock.ids[kind]) do if x == key then return true end end
  table.insert(s.stock.ids[kind], key)
  s.stock.at = s.stock.at or now()
  return true
end

-- Ask the game. The rows that come replace what we knew.
function St.refresh()
  local s = St.S()
  s.stock = { ids = {}, at = now() }
  s.stale = nil
  send("ii stone", false)
end

local function dropId(kind, id)
  local ids = St.S().stock.ids[kind]
  if type(ids) ~= "table" then return end
  for i, x in ipairs(ids) do
    if x == id then table.remove(ids, i); return end
  end
end

-- ---------------------------------------------------------------------------
-- The run and the screen (hooks in 004)
-- ---------------------------------------------------------------------------
function St.onRunStart(resuming)
  local s = St.S()
  killTimer_("settleTimer"); killTimer_("stockTimer"); killTimer_("confirmTimer"); killAnswers()
  s.stale, s.screenOpen, s.inWave, s.another, s.sent = true, nil, nil, nil, nil
  s.nextRipple, s.waveRipple = nil, nil
  -- A fresh wade's first screen (the starter screen) is new; a resume's screen is not known to be.
  s.afterWave = not resuming
end

-- A pause or the end of the run. `ended`: the climb is over, and so is its tailoring.
function St.onRunEdge(why, ended)
  local s = St.S()
  killTimer_("settleTimer"); killTimer_("stockTimer"); killTimer_("confirmTimer"); killAnswers()
  s.screenOpen, s.inWave, s.another, s.sent, s.afterWave = nil, nil, nil, nil, nil
  s.nextRipple, s.waveRipple = nil, nil
  if ended then
    local r = St.rec()
    if r and r.pending then r.pending = nil; save() end
  end
end

-- The header line of a boon screen: it is open from here to the last claim. Only the first screen after a wave (or
-- a fresh wade's starter screen) is a new offering; its ripple is the wave's own ripple line.
function St.onScreenStart()
  local s, M = St.S(), MN()
  killTimer_("settleTimer")
  s.screenOpen, s.inWave, s.another = true, false, nil
  s.nextRipple = nil -- the next ripple line says it
  if s.afterWave then
    s.afterWave = false
    s.screenNew, s.screenAt = true, tonumber(s.waveRipple) or 0
    -- The wave's objective named a boss (004 onObjective; the screen comes before its own WADE STATUS clears it).
    s.screenBoss = (M and M.run and M.run.boss ~= nil) or St.isBoss(s.screenAt)
  else
    s.screenNew, s.screenBoss = false, false
  end
  St.tellOnce()
end

-- Each "You wade N ripples deep" (004 onRipple, from the top). In a wave it is the wave's ripple (and its
-- objective names a boss after it, so the boss is read at the screen); between a screen and GO! it is the next one.
function St.onRippleLine(n)
  local s = St.S()
  n = tonumber(n)
  if not n then return end
  if s.inWave then
    s.waveRipple = n
  else
    s.nextRipple = n
  end
end

-- The screen's options. A pending tailoring is used by the first non-boss screen.
function St.onScreen(list)
  local s, r = St.S(), St.rec()
  if not (r and r.pending) then return end
  local at = tonumber(s.screenAt) or 0
  if not s.screenNew then
    row("hold", "not a new offering (a reroll, a reprint or a resume): the " .. tostring(r.pending.kind) .. " tailoring stays pending")
    return
  end
  if s.screenBoss then
    row("hold", "boss screen (ripple " .. at .. "): the " .. tostring(r.pending.kind) .. " tailoring carries over")
    return
  end
  local p = r.pending
  r.pending = nil
  local names = {}
  for _, b in ipairs(list or {}) do names[#names + 1] = type(b) == "table" and b.name or tostring(b) end
  local shown = table.concat(names, ", ")
  local note = ""
  if p.kind == "Lessers" then
    local dd = shown:find("Death's Demise", 1, true) ~= nil
    p.deathsDemise = dd
    note = dd and " -- Death's Demise is on it" or " -- Death's Demise is NOT on it"
  end
  r.last = { kind = p.kind, at = at, offered = shown }
  save()
  say("the " .. tostring(p.kind) .. " stone tailored this screen" .. note .. ".")
  row("pick", "tailored screen (" .. tostring(p.kind) .. ", ripple " .. at .. "): " .. shown)
end

function St.onClaimed()
  local s = St.S()
  if not s.screenOpen then return false, "no boon screen is open" end
  s.another = false
  killTimer_("settleTimer")
  if type(tempTimer) == "function" then
    s.settleTimer = tempTimer(St.SETTLE, function()
      St.S().settleTimer = nil
      St.settle()
    end)
  end
end

function St.onAnotherPick() St.S().another = true end

-- GO!: the wave is on. Nothing is sent until the next screen is claimed.
function St.onGo()
  local s = St.S()
  s.inWave, s.screenOpen, s.afterWave = true, false, true
  s.waveRipple, s.nextRipple = s.nextRipple, nil -- the wave's own WADE STATUS confirms it; the next is not known
  killTimer_("settleTimer"); killTimer_("stockTimer")
end

function St.settle()
  local s = St.S()
  if s.another then return false, "another pick: the screen is still open" end
  s.screenOpen, s.bleedTried = false, nil
  return St.consider("after the claim")
end

-- ---------------------------------------------------------------------------
-- The decision and the send
-- ---------------------------------------------------------------------------
local function gate()
  local M, s = MN(), St.S()
  if not St.on() then return "mnem stones is off" end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return "not in the tower" end
  if not (M and M.run) then return "no run is tracked" end
  if M.run.paused then return "the climb is paused" end
  if not (M._heldRunOn and M._heldRunOn()) then return "no run is tracked" end -- 004: the reload gap counts too
  if s.screenOpen then return "a boon screen is open: the game refuses while we choose" end
  if s.inWave then return "a wave is on: only between the claim and GO!" end
  if s.sent and not s.sent.confirmed then return "a WADE SKIP waits for its answer" end
  -- Between a claim and GO! the next ripple has no denizens yet, so these are rare; gated anyway, because a send
  -- must never sit in front of an escape's command, and a lava room or a bleed is a fight still going on.
  if ataxia_escapeOwnsEq then
    local ok, owns, why = pcall(ataxia_escapeOwnsEq)
    if ok and owns then return "an escape owns the next command (" .. tostring(why) .. ")" end
  end
  if M.roomLava and M.roomLava() then return "lava is eating us" end
  local v = ataxia and ataxia.vitals
  -- The explorer's bar: the clot line of the game (008 M._bleedBars).
  if (tonumber(v and v.bleed) or 0) >= ((M._bleedBars and M._bleedBars()) or 30) then return "bleeding " .. tostring(v.bleed) .. ": curing first", true end
  return nil
end

function St.consider(why)
  local s = St.S()
  local stop, bleeds = gate()
  if stop then
    if St.on() then row("hold", stop) end
    -- A BLEEDING MUST NOT COST THE STONE (review 2026-12-15): one more look in the 13 s before GO!. At once when the game's clot line
    -- was not known (it is asked now), else after the next tick of the bleeding.
    if bleeds and not s.bleedTried and type(tempTimer) == "function" then
      s.bleedTried = true
      local M = MN()
      local asked = M._bleedAskLine and M._bleedAskLine()
      s.settleTimer = tempTimer(asked and St.STOCK_WAIT or St.BLEED_AGAIN, function()
        St.S().settleTimer = nil
        St.consider("after the bleeding")
      end)
    end
    return false, stop
  end
  -- The stock is read once a run, at its first safe moment (the wade itself is a 5 s channel that an
  -- action of ours can break: kb/mechanics/mnemosyne-entry.md).
  if s.stale or not s.stock.at or not St.upcoming() then
    if s.stockTimer then return false, "reading the stock and the ripple" end
    if s.stale or not s.stock.at then St.refresh() end
    if not St.upcoming() then send("wade status", false) end
    if type(tempTimer) == "function" then
      s.stockTimer = tempTimer(St.STOCK_WAIT, function()
        St.S().stockTimer = nil
        local t = St.S()
        t.stale = nil
        if not t.stock.at then t.stock.at = now() end
        if not St.upcoming() then
          row("hold", "the game did not say the next ripple: no WADE SKIP")
          return
        end
        St.consider("the stock and the ripple are read")
      end)
    end
    return false, "reading the stock and the ripple"
  end
  local c = ctxNow()
  local kind, reason, short, skips = St.plan(c)
  local r = St.rec()
  -- One line a run for a kind that the plan wants and we do not hold. Never a buy.
  for _, k in ipairs(short or {}) do
    if r and not r.warned[k] then
      r.warned[k] = true
      local shop = St.SHOP[k]
      say("<yellow>no wade stone of " .. k .. " is held<reset>: buy one with <white>MEMSHOP BUY " .. shop[1]
        .. "<reset> (" .. shop[2] .. " threads; a wade uses about " .. St.perWade(k, c.class) .. ") -- nothing is bought for you.")
      save()
    end
  end
  if not kind then
    row("hold", reason, "ripple " .. tostring(c.U) .. "; " .. tostring(why))
    return false, reason
  end
  return St.send(kind, reason, c, skips)
end

function St.send(kind, reason, c, skips)
  local s = St.S()
  local id = (s.stock.ids[kind] or {})[1]
  if not id then
    row("hold", "no " .. kind .. " stone id in the stock")
    return false, "no " .. kind .. " stone"
  end
  s.sent = { kind = kind, id = id, at = now(), U = c and c.U }
  s.answers = {}
  send("wade skip " .. id, false)
  say("<white>WADE SKIP " .. id .. "<reset> (" .. kind .. "): " .. tostring(reason) .. ".")
  if ataxia_decision then
    local sk = {}
    for _, x in ipairs(skips or {}) do sk[#sk + 1] = x end
    ataxia_decision("stones", "WADE SKIP " .. id .. " (" .. kind .. ")", reason, { skip = sk })
  end
  -- What the game says in the next seconds, for a refusal that we have never seen (kept for the report).
  killAnswers()
  if type(tempRegexTrigger) == "function" then
    s.answerTrig = tempRegexTrigger([[(?i)stone|tailor|skip|pending]], function()
      local a = St.S().answers
      if type(a) == "table" and #a < 6 and type(line) == "string" then a[#a + 1] = line end
    end)
  end
  killTimer_("confirmTimer")
  if type(tempTimer) == "function" then
    s.confirmTimer = tempTimer(St.CONFIRM_WAIT, function()
      St.S().confirmTimer = nil
      St.unanswered()
    end)
  end
  return true, kind
end

-- No "You cast the wade stone" in time: not counted, and the kind is tried at most FAIL_MAX times a run.
function St.unanswered()
  local s, r = St.S(), St.rec()
  local p = s.sent
  killAnswers()
  if not p or p.confirmed then return false end
  s.sent = nil
  if r then r.fails[p.kind] = (tonumber(r.fails[p.kind]) or 0) + 1; save() end
  -- The id may be spent (cast by hand, or decayed): the stock is read again before the next send.
  s.stale = true
  local heard = (type(s.answers) == "table" and #s.answers > 0) and table.concat(s.answers, " | ") or "nothing"
  ataxiaTemp.wadeStoneAnswers = ataxiaTemp.wadeStoneAnswers or {}
  table.insert(ataxiaTemp.wadeStoneAnswers, { at = now(), id = p.id, kind = p.kind, lines = s.answers })
  say("<indian_red>WADE SKIP " .. tostring(p.id) .. " was not confirmed<reset> -- not counted. The game said: " .. heard)
  row("hold", "WADE SKIP " .. tostring(p.id) .. " (" .. p.kind .. ") unconfirmed; the game said: " .. heard)
  return true
end

-- "You cast the wade stone across the river Mnemosyne, ... shall be tailored to <X> Boons." (trigger
-- highlighting/059). One line, or two rows when the line wraps: each row calls this once.
function St.onCastLine(text)
  text = tostring(text or "")
  local cast = text:find("You cast the wade stone", 1, true) ~= nil
  local pool = text:match("tailored to (.-) [Bb]oons")
  if not (cast or pool) then return false end
  local s, r = St.S(), St.rec()
  local p = s.sent
  local fresh = p and p.confirmed and (now() - (tonumber(p.confirmedAt) or 0)) <= St.CAST_WRAP
  -- Only the cast line counts. "tailored to <X> Boons" alone (WADE STATUS's pending row, a refusal, a re-read)
  -- is the second row of a cast only within CAST_WRAP s of it.
  if not cast and not fresh then return false end
  if fresh and not cast then
    -- The second row of a wrapped line: it names the pool.
    local k = pool and St.kindOf(pool)
    if k and p.kind == "?" and r then
      r.uses["?"] = math.max(0, (tonumber(r.uses["?"]) or 1) - 1)
      r.uses[k] = (tonumber(r.uses[k]) or 0) + 1
      p.kind = k
      if r.pending then r.pending.kind = k end
      save()
    end
    return true
  end
  -- A cast that we did not send (by hand) counts as well: the limits are the game's. An older confirmed send is
  -- not this one.
  if p and p.confirmed then p = nil end
  if not p then
    p = { kind = (pool and St.kindOf(pool)) or "?", manual = true, at = now() }
    s.sent = p
    s.stale = true -- which id went is unknown: read the stock again before a send
  end
  p.confirmed, p.confirmedAt = true, now()
  killTimer_("confirmTimer"); killAnswers()
  if r then
    r.uses[p.kind] = (tonumber(r.uses[p.kind]) or 0) + 1
    r.pending = { kind = p.kind, id = p.id, at = now(), ripple = p.U }
    save()
  end
  if p.id then dropId(p.kind, p.id) end
  say("the " .. p.kind .. " stone is cast: the next non-boss screen is tailored"
    .. (pool and (" to " .. pool .. " boons") or "") .. (p.manual and " (cast by hand: counted)" or "") .. ".")
  row("pick", "cast confirmed (" .. p.kind .. (p.id and (", " .. p.id) or "") .. ")")
  return true
end

-- ---------------------------------------------------------------------------
-- `mnem stones on|off|status|check`
-- ---------------------------------------------------------------------------
function St.status()
  local r, M = St.rec(), MN()
  local class = M and M.boonClass and M.boonClass() or nil
  say("automatic WADE SKIP is " .. (St.on() and "<green>ON" or "<indian_red>off") .. "<reset>"
    .. (St.S().stock.at and "" or " -- stock not read yet (<white>mnem stones check<reset>)"))
  local limits = { Lessers = St.LIMIT.Lessers, Legend = St.LIMIT.Legend, Classes = St.classUses(class) }
  for _, k in ipairs({ "Lessers", "Legend", "Classes", "Offence", "Defence", "Utility" }) do
    local used = r and tonumber(r.uses[k]) or 0
    cecho(string.format("\n  <white>%-8s<reset> held %d  used this run %d%s", k, St.count(k), used,
      limits[k] and (" of " .. limits[k]) or (k == "Defence" and ("  (up to ripple " .. St.DEFENCE_TO .. ")"))
        or "  (never used: a normal screen is as good or better)"))
  end
  if r and r.pending then cecho("\n  pending: <gold>" .. tostring(r.pending.kind) .. "<reset> (the next non-boss screen)") end
  local kind, why = St.plan(ctxNow())
  cecho("\n  next: " .. (kind and ("<gold>" .. kind .. "<reset> -- " .. why) or ("none now -- " .. tostring(why))))
  cecho("\n  rule: Lessers after the first claim (screen of ripple 1); Classes on the next non-boss screens; "
    .. "Legend on the screen of ripple 11 (the first non-boss one from ripple 10); Defence on the others up to ripple " .. St.DEFENCE_TO .. ".")
end

function St.command(arg)
  arg = tostring(arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local c = St.cfg()
  if arg == "on" then
    c.on = true
    if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
    say("automatic WADE SKIP <green>ON<reset>.")
  elseif arg == "off" then
    c.on = false
    if ataxia_saveSettings then pcall(ataxia_saveSettings, false) end
    say("automatic WADE SKIP <indian_red>off<reset>.")
  elseif arg == "check" then
    St.refresh()
    say("asked the game for the stones we hold (<white>ii stone<reset>).")
  else
    St.status()
  end
end
