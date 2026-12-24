-- test_go_wade.lua -- `gowade` (mnemosyne/019_Go_Wade.lua): buffs, coin, portal, wade.
--
-- A small game answers each command the way the captured session did
-- (kb/raw/live/gowade_session_2026-12-02.txt, coin_flip_2026-12-02.txt). Lines reach the script through the REAL trigger
-- patterns and bodies. Time is a hand-moved clock. One shared Lua state: every global is restored.

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realSave, realLoad = table.save, table.load

local ok, err = pcall(function()

local TL = dofile("src_new/tests/trigger_lib.lua")
local DIR = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/"
local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/019_Go_Wade.lua"
local RULE = string.rep("-", 80)

local W          -- the game
local sent, echoes, timers, handlers, now, nextId, disk, reasons

local function has(list, text)
  for _, s in ipairs(list) do if s:find(text, 1, true) then return true end end
  return false
end
local function count(list, text)
  local n = 0
  for _, s in ipairs(list) do if s == text then n = n + 1 end end
  return n
end
local function at(list, text) for i, s in ipairs(list) do if s == text then return i end end end

getEpoch = function() return now end
getMudletHomeDir = function() return "/profile" end
ataxiaEcho = function(m) echoes[#echoes + 1] = m end
leviEcho = function(tag, m)
  echoes[#echoes + 1] = m
  W.leviMessages[#W.leviMessages + 1] = m
  expect(tag).toBe(nil) -- Existing Go Wade output has no subsystem tag.
end
isPrompt = function() return false end
tempTimer = function(d, fn) nextId = nextId + 1; timers[nextId] = { at = now + d, fn = fn }; return nextId end
killTimer = function(id) timers[id] = nil end
tempRegexTrigger = function(_, fn) nextId = nextId + 1; W.trigs[nextId] = fn; return nextId end
killTrigger = function(id) W.trigs[id] = nil end
registerAnonymousEventHandler = function(ev, fn) nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId end
killAnonymousEventHandler = function(id) handlers[id] = nil end
tempLineTrigger = function(_, _, fn) nextId = nextId + 1; W.next[#W.next + 1] = fn; return nextId end
selectString = function(t) W.sel = t; return 0 end
setBold = function() end
fg = function(c) W.painted[#W.painted + 1] = c .. ": " .. W.sel end
deselect = function() end
resetFormat = function() end
raiseEvent = function(ev)
  for _, h in pairs(handlers) do if h.ev == ev then _G[h.fn](ev) end end
end
table.save = function(_, t) disk = t end
table.load = function() error("no file") end

local function after(d, fn) tempTimer(d, fn) end
local function advance(sec)
  local stop = now + sec
  while true do
    local id, best
    for i, t in pairs(timers) do
      if t.at <= stop and (not best or t.at < best.at or (t.at == best.at and i < id)) then id, best = i, t end
    end
    if not id then break end
    timers[id] = nil
    if best.at > now then now = best.at end
    best.fn()
  end
  now = stop
end

-- trigger_lib reads anchored patterns only. The boon screen's is a regex with no anchor (`aide?`, v4.7.664):
-- a leading `.*` anchors it without changing what it matches.
local function fires(f, text)
  local pats = TL.patterns(DIR .. f .. ".lua")
  if f == "004_Boons_Offered" then return TL.matches("^.*" .. pats[1].pat, 1, text) end
  -- nor a lazy quantifier; whether the line matches does not depend on it.
  for _, p in ipairs(pats) do p.pat = p.pat:gsub("%+%?", "+") end
  return TL.anyMatches(pats, text)
end

-- One game row: our permanent triggers first, then the temporary ones.
local HOOKED = { "001_Run_Start", "004_Boons_Offered", "006_Go", "007_Death", "118_Wade_Ceased", "119_Rune_Sketched",
  "120_Coin_Flipped", "121_Coin_Experience", "122_Coin_In_Def", "127_Astronomy_No_Focus", "128_Rune_Already_On",
  "129_Coin_Too_Soon", "131_Class_Switch_Aggressive", "167_Dragon_Hoard_Boons", "168_Dragon_Hoard_Invested", "169_Wade_Confirm_Asked", "172_Wade_Refused_By_Grace" }
local function row(text)
  line = text
  local waiting = W.next            -- a line trigger armed by this row waits for the next one
  W.next = {}
  for _, fn in ipairs(waiting) do fn() end
  for _, f in ipairs(HOOKED) do
    if fires(f, text) then
      matches = { text, text:match("sketching an? (%w+) rune") or text:match("slain by (.-)%.?$") }
      local what, n, unit = text:match("^You have an? (.+) bonus from a faceless coin lasting another (%d+) (%a-)s?%f[%A]")
      if what then matches = { text, what, n, unit } end
      dofile(DIR .. f .. ".lua")
    end
  end
  local now_ = {}
  for id, fn in pairs(W.trigs) do now_[#now_ + 1] = { id, fn } end
  for _, t in ipairs(now_) do if W.trigs[t[1]] then t[2]() end end
end

local function use(which, sec)
  ataxia.vitals[which] = false
  after(sec, function() ataxia.vitals[which] = true end)
end
local function setRoom(num, name) gmcp.Room.Info = { num = num, name = name } end
local function setClass(c)
  gmcp.Char.Status.class = c
  after(W.vitalsLag or 0.1, function()     -- the vitals handler (update_stuff/004)
    if ataxiaTemp.class ~= c then ataxia.settings.defences.current = ""; ataxiaTemp.class = c end
  end)
end

-- Verbatim, kb/raw/live/gowade_refusals_2026-12-04.txt. Neither uses equilibrium or balance there.
local NO_FOCUS = "Your city is not focusing upon an astronomical body."
local NO_DUPLICATE = "There is no need to duplicate runes."
local TOO_SOON = "Fate will not be tempted twice so soon, and a faceless coin lies inert in your palm."
-- Verbatim maintainer paste, 2026-12-09. The durations below are test inputs, not game facts.
local AGGRESSIVE = "You have been aggressive too recently to switch class."
local AGGRESSIVE_NOTICE = "gowade: aggressive too recently to switch class -- trying again every 8 s "
  .. "(the game wants 8 min without a hostile action: up to 8 min). gowade stop ends it."

local PHRASE = { jera = "shaped like a mighty oak", algiz = "resembling an elk", berkana = "like a lion" }
local function lookMe()
  local text = "He is an insectoid horkval. " .. string.rep("Broad shoulders, armored and imposing. ", W.pad)
  for _, r in ipairs({ "jera", "algiz", "berkana" }) do
    if W.runes[r] and not (W.hidden or {})[r] then text = text .. "A rune " .. PHRASE[r] .. " has been sketched onto him. " end
  end
  row(RULE)
  for _, l in ipairs(TL.wrap(text .. "Vivid crimson warpaint is brushed over his cheek.", 119)) do row(l) end
  row("")
  row("He is wearing:")
end

-- NOT a captured line: Changes 469 (2026-12-23) says only that the game asks and wants CONFIRM behind the command.
local ASKS = "You are about to wade the Mnemosyne in Infinite mode. Append CONFIRM to the command to begin."

send = function(cmd)
  sent[#sent + 1] = cmd
  if cmd == "look me" then after(0.1, lookMe)
  elseif cmd:find("^class switch ") then
    W.switchSends[#W.switchSends + 1] = { at = now, cmd = cmd }
    if W.aggressive and W.aggressive(cmd) then
      return after(0.1, function() row(AGGRESSIVE) end)
    end
    if W.noSwitch and W.noSwitch(cmd) then return end
    use("bal", 4)
    local c = cmd:match("^class switch (%w+)")
    setClass(c:sub(1, 1):upper() .. c:sub(2))
  elseif cmd == "astronomy empower me" then
    if W.noFocus and gmcp.Char.Status.class == "Alchemist" then return after(0.1, function() row(NO_FOCUS) end) end
    use("eq", 3.1)
    if W.orrery and gmcp.Char.Status.class == "Alchemist" then ataxia.defences.astronomy = true end
  elseif cmd:find("^sketch ") then
    if gmcp.Char.Status.class ~= "Runewarden" then return end
    local r = cmd:match("^sketch (%w+) on me$")
    if W.runes[r] then return after(0.2, function() row(NO_DUPLICATE) end) end
    use("bal", 1.8)
    after(0.2, function()
      W.runes[r] = true
      row("With a flourish, you finish sketching " .. (r == "algiz" and "an " or "a ") .. r .. " rune.")
    end)
  elseif cmd == "def" then
    after(0.1, function()
      if (W.defSilent or 0) > 0 then W.defSilent = W.defSilent - 1 return end
      row("You have the following defences:")
      row("You are benefitting from a 13% bonus to critical hits.")
      if W.hoard then row("You are protected by 31 defences.") end
      for _, l in ipairs(W.coinDef or {}) do row(l) end
      if W.hoard and (W.hoard.inDef or gmcp.Char.Status.class:find("Dragon")) then W.hoardActive() end
    end)
  elseif W.hoard and W.hoardGame(cmd) then return
  elseif cmd == "flip coin" then
    after(0.1, function()
      local here = gmcp.Room.Info.num
      if not W.gossip[here] then
        row("There is nobody here whose fortunes are worth the gamble. Seek out somewhere gossip flows freely before flipping a ")
        row("faceless coin.")
      else
        for _, l in ipairs(W.flip) do row(l) end
      end
    end)
  elseif cmd == "touch portal" then after(0.2, function() setRoom(1226, "Rageteeth Beach") end)
  elseif cmd == "say duanathar" then after(0.2, function() setRoom(51188, "On the clouds (indoors)") end)
  elseif cmd == "west" then after(0.2, function() setRoom(68155, "A shattered statue") end)
  elseif cmd == "curing off" then
    W.busyAtPause = W.busyUntil > now
    after(0.1, function() ataxia.settings.paused = true end)
  elseif cmd == "curing on" then after(0.1, function() ataxia.settings.paused = false end)
  elseif cmd == "wade mnemosyne" or cmd:find("^wade mnemosyne ") then
    if W.noWade or W.refuse and W.refuse(cmd) then return end
    if W.asks and not cmd:find(" confirm$") then return after(0.1, function() row(ASKS) end) end
    W.wades = W.wades + 1
    W.busyAtWade = W.busyUntil > now
    W.pausedAtWade = ataxia.settings.paused
    after(0.1, function()
      row("You begin to wade out into the depths of the Mnemosyne, Creation shivering around you as that which was and that which ")
      use("bal", 3)
    end)
    if W.wades <= W.breaks then
      after(1, function() row("You cease wading into the depths of the Mnemosyne.") end)
    elseif not W.noBoon then
      after(5, function()
        setRoom(71017, "Wading the Mnemosyne")
        row("As the Mnemosyne stretches ever on into the tides of Memory, you see flickers of power that may aide you in the trials ")
      end)
    end
  end
end

-- Verbatim, kb/raw/live/coin_flip_2026-12-02.txt.
local HEADS = { "You flip a faceless coin high into the air, its blank faces winking as it spins and lands showing the Crown of ",
  "Yggdrasil.", "A sense of destiny settles upon you: your deeds will teach you more than they otherwise might.",
  "Balance used: 2.0s." }
local COIN_DEF = "You have an experience bonus from a faceless coin lasting another 59 minutes.14:38:36:650 [9224] [100] "

local function reset(opts)
  sent, echoes, timers, handlers, now, nextId, disk = {}, {}, {}, {}, 1000000, 0, nil
  reasons = {}
  ataxiaWhy = { open = function() end, close = function() end,
    hold = function(fmt, reason) reasons[#reasons + 1] = string.format(fmt, reason) end }
  W = { trigs = {}, runes = {}, pad = 9, orrery = true, flip = HEADS, next = {}, painted = {},
        gossip = { [30417] = true }, wades = 0, breaks = 0, busyUntil = 0, noPath = {}, switchSends = {}, leviMessages = {} }
  for k, v in pairs(opts or {}) do W[k] = v end
  gmcp = { Room = { Info = { num = 9559, name = "Before a carved tunnel" } }, Char = { Status = { class = "Magi" } } }
  ataxia = {
    vitals = { eq = true, bal = true }, defences = {},
    settings = { paused = false, defences = { current = "magi", defup = { magi = {}, apoo = {}, shi = {}, tek = {} } } },
    mnemosyne = { onRunStart = function() end, onBoonsOffered = function() end, onGo = function() end,
                  _inRun = function() return false end },
  }
  ataxiaTemp = { class = "Magi" }
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  ataxiaBasher_mnemHere = nil
  -- The hoard of the blue dragons, as on 2026-12-23 (kb/raw/live/2026-12-23_dragon_hoard.txt). W.hoard = { active = {}, inDef = , ... }
  W.hoardActive = function()
    if not next(W.hoard.active) then return end
    row("Currently, we have invested our glorious wealth to obtain the following boons:")
    for _, b in ipairs({ "Draconic will", "Draconic fortitude", "Draconic intellect", "Draconic fury" }) do if W.hoard.active[b] then row(b) end end
  end
  W.hoardGame = function(cmd)
    local h, cls, inLair = W.hoard, gmcp.Char.Status.class, gmcp.Room.Info.num == 55282
    if cmd == "vault 370833" then
      use("bal", 2); after(0.1, function() if not h.noVault then ataxiaTemp.mounted = true end end)
    elseif cmd == "dragonform blue" then
      if h.noForm then return true end
      use("eq", 3.4); use("bal", 3.7)
      after(4, function() h.was = cls; setClass("Blue Dragon") end)
    elseif cmd == "lesserform" then
      if h.noLesser then return true end
      use("eq", 4.25); use("bal", 4.6)
      after(0.1, function() setClass(h.was) end)
    elseif cmd == "roar" then
      if cls:find("Dragon") and gmcp.Room.Info.num == 38724 and not h.closed then
        after(0.2, function() setRoom(55282, "Within the lair of the blue dragons (indoors)") end)
      end
    elseif cmd == "up" then
      if inLair and not h.stuck then after(0.2, function() setRoom(38724, "Watery heart of the crater (indoors)") end) end
    elseif cmd == "hoard boons" then
      after(0.1, function()
        if not (inLair and cls:find("Dragon")) or h.mute then return row('I cannot fathom the meaning of "hoard".') end
        local offer = {}
        for _, b in ipairs({ { "will", "        50000" }, { "fortitude", "   50000" }, { "intellect", "   100000" }, { "fury", "        100000" } }) do
          if not h.active["Draconic " .. b[1]] and not (h.poor and b[1] == h.poor) then offer[#offer + 1] = "Draconic " .. b[1] .. b[2] end
        end
        if #offer > 0 then
          row("Your glorious wealth would permit you to invest in the following boons:")
          row("Boon                 Cost                ")
          row(RULE)
          for _, l in ipairs(offer) do row(l) end
          row(RULE); row("")
        end
        W.hoardActive()
      end)
    elseif cmd:find("^hoard invest ") then
      h.gold = (h.gold or 0) + 1
      if h.deaf then return true end
      use("eq", 8.5)
      after(0.1, function()
        h.active["Draconic " .. cmd:match("draconic (%a+)$")] = true
        row("An image of the blue dragon hoard overwhelms you, and when it fades, you feel empowered with a sense of critical focus.")
      end)
    else return false end
    return true
  end
  systemDefup = function(p)
    W.defup = p
    ataxia.settings.defences.current = p
    -- simultaneity, then the fortify and the bind its line queues
    W.busyUntil = now + 9
    use("eq", 3); after(3.6, function() use("eq", 2.4) end); after(6.6, function() use("eq", 2.4) end)
  end
  mmp = { autowalking = false, stops = 0 }
  mmp.gotoRoom = function(r)
    W.walks = (W.walks or 0) + 1
    if W.noPath[r] then return raiseEvent("mmapper failed path") end
    mmp.autowalking = true
    after(12, function() if mmp.autowalking then mmp.autowalking = false; setRoom(r, "room " .. r) end end)
  end
  mmp.stop = function() mmp.autowalking = false; mmp.stops = mmp.stops + 1 end
  ataxiaGoWade = nil
  dofile(SCRIPT)
end

local function aliasFires(text)
  local src = io.open("src_new/aliases/levi_ataxia/for_levi/levi_062424/mnemosyne/003_Go_Wade.lua"):read("*a")
  local pat = src:match("regex: '(.-)'\r?\n")
  return TL.matches(pat, 1, text)
end

describe("gowade and the hunting traits (misc_scripts/060)", function()
  local function trip(starts, seconds, offBalance)
    reset()
    local since
    local T = { QUIET_HAND = 10, asked = 0 }
    T.needs = function()
      since = since or now
      if offBalance then ataxia.vitals.bal = now - since >= offBalance end
      return true
    end
    T.auto = function(act) T.asked, T.act, T.balance, T.at = T.asked + 1, act, ataxia.vitals.eq and ataxia.vitals.bal, now; return starts end
    T.running = function() return starts and now - T.at < seconds end
    traitPlans = T
    ataxiaGoWade_command(nil)
    local first
    for _ = 1, 400 do advance(0.5); if not first and has(echoes, "for the coin") then first = now end end
    traitPlans = nil
    return T, first
  end
  it("asks once, with the balance back, and waits for the change before the walk", function()
    local T, coin = trip(true, 9)
    expect(T.asked).toBe(1); expect(T.act).toBe("hunt"); expect(T.balance).toBeTrue()
    expect(coin - T.at >= 9).toBeTrue(); expect(has(sent, "wade mnemosyne")).toBeTrue()
  end)
  it("a long wait for the balance takes nothing from the time of the change", function()
    local T, coin = trip(true, 22, 15); expect(T.balance).toBeTrue(); expect(coin - T.at >= 22).toBeTrue()
  end)
  it("no change, or one that never ends: the run goes on", function()
    local T, coin = trip(false, 0); expect(T.asked).toBe(1); expect(coin - T.at < 2).toBeTrue()
    T, coin = trip(true, 9999); expect(coin - T.at < 40).toBeTrue(); expect(has(sent, "wade mnemosyne")).toBeTrue()
  end)
end)

describe("gowade, the whole trip", function()
  it("raises both buffs, goes back to Magi, flips, travels, wades paused and unpauses", function()
    reset()
    ataxiaGoWade_command(nil)
    advance(200)
    expect(ataxiaTemp.goWade).toBe(nil)
    expect(ataxia.defences.astronomy).toBe(true)
    for _, r in ipairs({ "jera", "algiz", "berkana" }) do
      expect(W.runes[r]).toBe(true)
      expect(count(sent, "sketch " .. r .. " on me")).toBe(1)
    end
    expect(count(sent, "class switch alchemist")).toBe(1)
    expect(count(sent, "class switch runewarden")).toBe(1)
    expect(count(sent, "class switch magi")).toBe(1)
    expect(gmcp.Char.Status.class).toBe("Magi")
    expect(W.defup).toBe("magi")
    expect(ataxia.settings.defences.current).toBe("magi")
    expect(count(sent, "flip coin")).toBe(1)
    expect(at(sent, "class switch magi") < at(sent, "flip coin")).toBe(true)
    expect(at(sent, "flip coin") < at(sent, "touch portal")).toBe(true)
    expect(at(sent, "curing off") < at(sent, "wade mnemosyne")).toBe(true)
    expect(W.pausedAtWade).toBe(true)
    expect(W.busyAtWade).toBe(false)
    expect(ataxia.settings.paused).toBe(false)
    expect(has(echoes, "curing is on again")).toBe(true)
    for _, h in pairs(handlers) do expect(h.ev).toBe("gmcp.Char.Defences.Add") end   -- the script's own, not the run's
    expect(next(W.trigs)).toBe(nil)
  end)

  it("switches for nothing when the buffs are up, and keeps the defences", function()
    reset({ runes = { jera = true, algiz = true, berkana = true } })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(120)
    expect(has(sent, "class switch")).toBe(false)
    expect(W.defup).toBe(nil)
    expect(W.wades).toBe(1)
  end)

  it("a slow vitals packet after the switch does not wipe the defence profile", function()
    reset({ vitalsLag = 5 })
    ataxiaGoWade_start()
    advance(60)
    expect(W.defup).toBe("magi")
    expect(ataxia.settings.defences.current).toBe("magi")
  end)

  it("skips berkana when the health artefact is level 3 (AUDIT HEALTH 2026-12-16), and keeps it otherwise", function()
    reset({ runes = { jera = true, algiz = true } })
    ataxia.defences.astronomy = true
    ataxia_artefact = function(p) return p == "health_regen" and { level = 3, from = "scan" } or nil end
    ataxiaGoWade_start()
    advance(40)
    expect(has(sent, "sketch berkana on me")).toBe(false)
    expect(ataxiaTemp.runeOn.berkana).toBe(false)     -- the boon advisor (024) reads it
    expect(ataxiaTemp.runeOn.jera).toBe(true)
    reset({ runes = { jera = true, algiz = true } })
    ataxia.defences.astronomy = true
    ataxia_artefact = function(p) return p == "health_regen" and { level = 2, from = "scan" } or nil end
    ataxiaGoWade_start()
    advance(40)
    expect(count(sent, "sketch berkana on me")).toBe(1)
    expect(ataxiaTemp.runeOn.berkana).toBe(true)      -- sketched by this run
    reset({ runes = { jera = true, algiz = true } })
    ataxia.defences.astronomy = true
    ataxia_artefact = function() return nil end
    ataxiaGoWade_start()
    advance(40)
    expect(count(sent, "sketch berkana on me")).toBe(1)
  end)

  it("a finished berkana sketch outside a gowade run (on an ally or a sword) does not mark the rune as on us", function()
    -- The finish line names no target (kb/raw/live/hugalaz_bisect_2026-12-15.txt:9-10).
    ataxiaTemp.goWade = nil
    ataxiaTemp.runeOn = { berkana = false }
    ataxiaGoWade_onRune("berkana")
    expect(ataxiaTemp.runeOn.berkana).toBe(false)
  end)

  it("sketches only the missing rune", function()
    reset({ runes = { jera = true, berkana = true } })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(40)
    expect(count(sent, "sketch algiz on me")).toBe(1)
    expect(has(sent, "sketch jera")).toBe(false)
    expect(has(sent, "alchemist")).toBe(false)
  end)

  it("a Runewarden sketches first and needs two switches, not three", function()
    reset()
    setClass("Runewarden"); ataxiaTemp.class = "Runewarden"
    ataxia.settings.defences.defup.runewarden = {}
    ataxiaGoWade_start()
    advance(60)
    expect(at(sent, "sketch jera on me") < at(sent, "class switch alchemist")).toBe(true)
    expect(count(sent, "class switch runewarden")).toBe(1)
  end)

  it("finds the runes wherever the server wraps the description", function()
    for pad = 1, 40 do
      reset({ runes = { jera = true, algiz = true, berkana = true }, pad = pad })
      ataxia.defences.astronomy = true
      ataxiaGoWade_start()
      advance(1)
      expect(has(echoes, "runes up")).toBe(true)
    end
  end)
end)

describe("gowade, aggression blocks a class switch", function()
  -- Break-back: apply SWITCH_LIMIT even while aggressiveWait is active. The first test must fail.
  local function blocked(target)
    reset({ runes = { jera = true, algiz = true, berkana = true },
      aggressive = function(cmd) return cmd == "class switch " .. target end })
    ataxiaGoWade_start()
    advance(target == "magi" and 10 or 1)
    expect(ataxiaTemp.goWade.job).toBe("switch " .. (target == "magi" and "Magi" or "Alchemist"))
  end

  it("keeps the same switch alive past 100 s, retries every 8 s, and echoes once", function()
    blocked("alchemist")
    local r = ataxiaTemp.goWade
    local first = W.switchSends[1].at + 0.1 -- The model delivers the refusal after the send.
    advance(120)
    expect(ataxiaTemp.goWade).toBe(r)
    expect(r.stage).toBe("buff")
    expect(r.job).toBe("switch Alchemist")
    expect(r.skip.astronomy).toBe(nil)
    expect(#W.switchSends > 1).toBe(true)
    for i = 2, #W.switchSends do
      expect(W.switchSends[i].at - W.switchSends[i - 1].at).toBe(8)
    end
    expect(r.aggressiveWait.since).toBe(first)
    expect(count(echoes, AGGRESSIVE_NOTICE)).toBe(1)
    expect(count(W.leviMessages, AGGRESSIVE_NOTICE)).toBe(1)
    expect(W.wades).toBe(0)
    ataxiaGoWade_command("status")
    expect(has(echoes, "aggression wait for Alchemist since epoch " .. tostring(first))).toBe(true)
    expect(has(echoes, tostring(#W.switchSends) .. " tries")).toBe(true)
  end)

  it("records success and echoes the measured wait once, including the final return to our class", function()
    for _, target in ipairs({ "alchemist", "magi" }) do
      blocked(target)
      local r, first = ataxiaTemp.goWade, ataxiaTemp.goWade.aggressiveWait.since
      advance(120)
      W.aggressive = nil
      local observedAt = math.ceil((r.sentAt + 8) * 2) / 2 + 0.5
      advance(observedAt - now)
      expect(r.aggressiveWait.switchedAt).toBe(observedAt)
      local msg = "gowade: switched after " .. string.format("%.0f", observedAt - first) .. " s of aggression wait."
      expect(count(echoes, msg)).toBe(1)
      advance(120)
      expect(count(echoes, msg)).toBe(1)
      expect(W.wades).toBe(1)
      expect(gmcp.Char.Status.class).toBe("Magi")
      expect(disk.aggressiveWait).toBe(nil)
      expect(ataxia.goWade).toBe(nil)
    end
  end)

  -- HELP 4.4.6: "Class may not be switched within 8 minutes of any hostile action, both by you or to you."
  it("a switch that the game allows after 8 minutes goes through: the wait does not end at 5", function()
    blocked("alchemist")
    local since = ataxiaTemp.goWade.aggressiveWait.since
    advance(since + 479 - now)
    expect(ataxiaTemp.goWade ~= nil).toBe(true)
    W.aggressive = nil                       -- the 8 minutes are over
    advance(10)
    expect(ataxiaTemp.goWade.aggressiveWait.switchedAt ~= nil).toBe(true)
    expect(has(echoes, "s of aggression wait.")).toBe(true)
  end)

  it("says the time left from the last damage we saw, and a hit during the wait starts the 8 minutes again", function()
    reset({ runes = { jera = true, algiz = true, berkana = true },
      aggressive = function(cmd) return cmd == "class switch alchemist" end })
    local realStats = bashStats
    local okT, errT = pcall(function()
      dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/003_Bash_Stats_Functions.lua")
      bashStats = { lastDamageAt = now - 400, lastIncomingAt = now - 200 }  -- the later one counts: 280 s left
      ataxiaGoWade_start()
      advance(1)
      expect(has(echoes, "(the game wants 8 min without a hostile action: about 5 min left, from the last damage we saw)")).toBe(true)
      local r = ataxiaTemp.goWade
      local since = r.aggressiveWait.since
      advance(300)
      bashStats_recordIncoming(44, "raw")                                    -- our own bleeding is no one's action
      expect(bashStats.lastIncomingAt < now - 400).toBe(true)
      bashStats_recordIncoming(641, "physical cutting")                      -- "Health lost: 641 (physical cutting).": something hits us
      ataxiaGoWade_command("status")
      expect(has(echoes, "about 8 min left, from the last damage we saw.")).toBe(true)
      advance(since + 501 - now)
      expect(ataxiaTemp.goWade).toBe(r)                                      -- not at 480 + 20 from the first refusal
      advance(bashStats.lastIncomingAt + 501 - now)
      expect(ataxiaTemp.goWade).toBe(nil)
    end)
    bashStats = realStats
    if not okT then error(errT, 0) end
  end)

  it("stops at 8 minutes and the last tries for both a buff and the origin, naming the refusal", function()
    for _, target in ipairs({ "alchemist", "magi" }) do
      blocked(target)
      local r = ataxiaTemp.goWade
      advance(r.aggressiveWait.since + 499.5 - now)
      expect(ataxiaTemp.goWade).toBe(r)
      advance(1)
      expect(ataxiaTemp.goWade).toBe(nil)
      expect(has(echoes, AGGRESSIVE)).toBe(true)
      expect(W.wades).toBe(0)
      local n = #sent
      advance(30)
      expect(#sent).toBe(n)
    end
  end)

  it("gowade stop ends the wait and a new run gets its own wait and notice", function()
    blocked("alchemist")
    local first = ataxiaTemp.goWade.aggressiveWait.since
    ataxiaGoWade_command("stop")
    local n = #sent
    advance(20)
    expect(#sent).toBe(n)
    ataxiaGoWade_start()
    advance(1)
    expect(ataxiaTemp.goWade.aggressiveWait.since > first).toBe(true)
    expect(count(echoes, AGGRESSIVE_NOTICE)).toBe(2)
  end)

  it("keeps the refused switch when a buff arrives and respects lost balance", function()
    blocked("alchemist")
    local r = ataxiaTemp.goWade
    ataxia.defences.astronomy = true
    ataxia.vitals.bal = false
    local n = #W.switchSends
    advance(120)
    expect(ataxiaTemp.goWade).toBe(r)
    expect(r.job).toBe("switch Alchemist")
    expect(#W.switchSends).toBe(n)
    expect(W.wades).toBe(0)
    ataxia.vitals.bal = true
    advance(0.5)
    expect(#W.switchSends).toBe(n + 1)
  end)

  it("starts a fresh wait when the return switch is also refused in the same run", function()
    blocked("alchemist")
    local r, first = ataxiaTemp.goWade, ataxiaTemp.goWade.aggressiveWait
    advance(120)
    W.aggressive = function(cmd) return cmd == "class switch magi" end
    advance(20)
    expect(ataxiaTemp.goWade).toBe(r)
    expect(first.switchedAt ~= nil).toBe(true)
    expect(r.aggressiveWait.target).toBe("Magi")
    expect(r.aggressiveWait.since > first.switchedAt).toBe(true)
    expect(r.aggressiveWait.switchedAt).toBe(nil)
    expect(count(echoes, AGGRESSIVE_NOTICE)).toBe(2)
    advance(160) -- Beyond the first wait's limit, within the return wait's limit.
    expect(ataxiaTemp.goWade).toBe(r)
    expect(W.wades).toBe(0)
  end)

  it("ignores and explains a refusal outside a pending switch, including stale job state", function()
    reset()
    row(AGGRESSIVE)
    expect(ataxiaTemp.goWade).toBe(nil)
    expect(has(reasons, "ignored aggression refusal: no class switch is waiting")).toBe(true)
    expect(#echoes).toBe(0)
    local changed, reason = ataxiaGoWade_onAggressive()
    expect(changed).toBe(false)
    expect(reason).toContain("no class switch is waiting")
    ataxiaGoWade_start()
    row(AGGRESSIVE) -- LOOK ME is still pending.
    expect(ataxiaTemp.goWade.aggressiveWait).toBe(nil)
    expect(#W.switchSends).toBe(0)
    advance(1) -- The first switch succeeded; no pending switch despite r.job.
    row(AGGRESSIVE)
    expect(ataxiaTemp.goWade.aggressiveWait).toBe(nil)
    expect(count(echoes, AGGRESSIVE_NOTICE)).toBe(0)
    expect(has(reasons, "ignored aggression refusal: no class switch is waiting")).toBe(true)
    expect(has(echoes, "ignored aggression refusal")).toBe(false)
  end)

  it("does not start a wait for a switch that has not been sent", function()
    reset()
    ataxia.vitals.bal = false
    ataxiaGoWade_start()
    advance(1)
    expect(ataxiaTemp.goWade.job).toBe("switch Alchemist")
    row(AGGRESSIVE)
    expect(#W.switchSends).toBe(0)
    expect(ataxiaTemp.goWade.aggressiveWait).toBe(nil)
    expect(has(reasons, "ignored aggression refusal: no class switch is waiting")).toBe(true)
    expect(has(echoes, "ignored aggression refusal")).toBe(false)
  end)

  it("matches only the exact whole refusal line", function()
    local p = TL.patterns(DIR .. "131_Class_Switch_Aggressive.lua")
    expect(#p).toBe(1)
    expect(p[1].type).toBe(3)
    expect(TL.anyMatches(p, AGGRESSIVE)).toBe(true)
    expect(TL.anyMatches(p, 'Someone says, "' .. AGGRESSIVE .. '"')).toBe(false)
    expect(TL.anyMatches(p, AGGRESSIVE .. " More words.")).toBe(false)
    expect(TL.anyMatches(p, "You have been aggressive too recently")).toBe(false)
  end)

  it("a known last attack does not delay the first switch without the game's refusal", function()
    reset()
    bashStats = { lastDamageAt = now }
    tekura = { state = { lastAttackTime = now } }
    ataxiaGoWade_start()
    advance(1)
    expect(count(sent, "class switch alchemist")).toBe(1)
    expect(ataxiaTemp.goWade.aggressiveWait).toBe(nil)
    expect(count(echoes, AGGRESSIVE_NOTICE)).toBe(0)
  end)
end)

describe("gowade, a refusal that names its cause (v4.7.604)", function()
  it("no focus on the city's orrery: one empower, no stop, and on into the tower", function()
    reset({ noFocus = true })
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "astronomy empower me")).toBe(1)
    expect(has(echoes, "astronomy skipped: our city's orrery has no focus")).toBe(true)
    expect(has(echoes, "this did not go up")).toBe(false)
    for _, r in ipairs({ "jera", "algiz", "berkana" }) do expect(W.runes[r]).toBe(true) end
    expect(gmcp.Char.Status.class).toBe("Magi")
    expect(W.defup).toBe("magi")
    expect(W.wades).toBe(1)
    expect(ataxiaTemp.goWade).toBe(nil)
  end)

  it("for 2 hours after a refusal, also one by hand, no run switches to Alchemist for it", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, noFocus = true })
    row(NO_FOCUS)
    expect(has(echoes, "gowade does not switch to Alchemist for astronomy for 2 h")).toBe(true)
    now = now + 2 * 3600 - 60
    ataxiaGoWade_status()
    expect(has(echoes, "no switch to Alchemist for it for 1 min more")).toBe(true)
    ataxiaGoWade_start()
    advance(120)
    expect(has(sent, "class switch")).toBe(false)
    expect(has(sent, "astronomy empower me")).toBe(false)
    expect(has(echoes, "had no focus 119 min ago")).toBe(true)
    expect(W.wades).toBe(1)
  end)

  it("after 2 hours the next run tries again", function()
    reset({ runes = { jera = true, algiz = true, berkana = true } })
    row(NO_FOCUS)
    now = now + 2 * 3600 + 1
    ataxiaGoWade_start()
    advance(120)
    expect(count(sent, "astronomy empower me")).toBe(1)
    expect(ataxia.defences.astronomy).toBe(true)
  end)

  it("the coin on a cooldown that our clock did not know: on to the portal, and no tavern for 2 hours", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, flip = { TOO_SOON } })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "flip coin")).toBe(1)
    expect(has(echoes, "the coin is on its cooldown, from a flip that we did not see")).toBe(true)
    expect(has(echoes, "did not work")).toBe(false)
    expect(W.wades).toBe(1)
    now = now + 3600
    ataxiaGoWade_status()
    expect(has(echoes, "gowade tries a tavern again in")).toBe(true)
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "flip coin")).toBe(1)
    expect(W.wades).toBe(2)
    now = now + 3600
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "flip coin")).toBe(2)
  end)

  it("a rune that LOOK ME missed: the game's refusal counts it, one sketch, no stop", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, hidden = { algiz = true } })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(120)
    expect(count(sent, "sketch algiz on me")).toBe(1)
    expect(has(echoes, "the algiz rune is on us already")).toBe(true)
    expect(has(echoes, "this did not go up")).toBe(false)
    expect(gmcp.Char.Status.class).toBe("Magi")
    expect(W.wades).toBe(1)
  end)

  it("the game gives us astronomy: the orrery's hold ends, and a later run tries again", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, noFocus = true })
    row(NO_FOCUS)                                  -- refused, by hand
    now = now + 600
    W.noFocus = false                              -- three alchemists focused the orrery since
    gmcp.Char.Defences = { Add = { name = "astronomy" } }
    raiseEvent("gmcp.Char.Defences.Add")           -- an empower by hand worked
    now = now + 2400                               -- and astronomy is gone again
    ataxiaGoWade_start()
    advance(120)
    expect(count(sent, "astronomy empower me")).toBe(1)
    expect(ataxia.defences.astronomy).toBe(true)
  end)

  it("an Alchemist needs no switch: the orrery's hold does not stop its empower", function()
    reset({ runes = { jera = true, algiz = true, berkana = true } })
    gmcp.Char.Status.class = "Alchemist"; ataxiaTemp.class = "Alchemist"
    ataxia.settings.defences.current = "alchemist"; ataxia.settings.defences.defup.alchemist = {}
    row(NO_FOCUS)
    now = now + 600
    ataxiaGoWade_start()
    advance(120)
    expect(count(sent, "astronomy empower me")).toBe(1)
    expect(ataxia.defences.astronomy).toBe(true)
  end)

  it("a say with the word 'again' is no cooldown: an unknown answer stops and asks", function()
    -- An invented bystander row. The old guess read "again" in any row of the 2 s window.
    reset({ runes = { jera = true, algiz = true, berkana = true }, flip = { 'Saria says, "Let us go again."' } })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(200)
    expect(has(echoes, "from a flip that we did not see")).toBe(false)
    expect(has(echoes, "the coin flip did not work")).toBe(true)
    expect(ataxiaTemp.goWade.stage).toBe("held")
  end)

  it("a coin refusal by hand is remembered: the next run walks to no tavern", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, flip = { TOO_SOON } })
    ataxia.defences.astronomy = true
    setRoom(30417, "Bar at the Brass Lantern Inn. (indoors)")
    send("flip coin")                              -- by hand
    advance(1)
    expect(has(echoes, "noted: the coin is on its cooldown")).toBe(true)
    setRoom(9559, "Before a carved tunnel")
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "flip coin")).toBe(1)
    expect(has(echoes, "the game said the coin is on its cooldown: no tavern for")).toBe(true)
    expect(W.wades).toBe(1)
  end)

  it("the rune line with no run, or while the run switches class, changes nothing", function()
    reset()
    row(NO_DUPLICATE)                              -- the runeblade job, or a sketch by hand
    expect(#echoes).toBe(0)
    local n = 0
    reset({ noSwitch = function(cmd) if cmd == "class switch runewarden" then n = n + 1; return n <= 1 end end })
    ataxia.defences.astronomy = true
    ataxiaGoWade_start()
    advance(5)                                     -- the first switch is refused
    row(NO_DUPLICATE)
    advance(120)
    expect(has(echoes, "rune is on us already")).toBe(false)
    for _, r in ipairs({ "jera", "algiz", "berkana" }) do expect(count(sent, "sketch " .. r .. " on me")).toBe(1) end
  end)
end)

describe("gowade, what can go wrong", function()
  it("a buff that does not land: back to our class, then it asks, and `go` continues", function()
    reset({ orrery = false })
    ataxiaGoWade_start()
    advance(90)
    expect(ataxiaTemp.goWade.stage).toBe("held")
    expect(gmcp.Char.Status.class).toBe("Magi")
    expect(W.runes.berkana).toBe(true)
    expect(has(echoes, "this did not go up: astronomy")).toBe(true)
    expect(has(sent, "flip coin")).toBe(false)
    ataxiaGoWade_command("go")
    advance(120)
    expect(W.wades).toBe(1)
  end)

  it("a refused class switch is sent again", function()
    local n = 0
    reset({ noSwitch = function(cmd) if cmd == "class switch magi" then n = n + 1; return n <= 3 end end })
    ataxiaGoWade_start()
    advance(120)
    expect(n).toBe(4)
    expect(gmcp.Char.Status.class).toBe("Magi")
  end)

  it("no way back to our class: it stops and says which class we are", function()
    reset({ noSwitch = function(cmd) return cmd == "class switch magi" end })
    ataxiaGoWade_start()
    advance(300)
    expect(ataxiaTemp.goWade).toBe(nil)
    expect(has(echoes, "could not switch back to Magi")).toBe(true)
    expect(has(echoes, "you are Runewarden now; you started as Magi")).toBe(true)
    expect(has(sent, "wade mnemosyne")).toBe(false)
  end)

  it("a class with several defence profiles and none remembered asks for one", function()
    reset()
    setClass("Monk"); ataxiaTemp.class = "Monk"; ataxia.settings.defences.current = ""
    ataxiaGoWade_start()
    advance(60)
    expect(has(echoes, "no defence profile is known for Monk")).toBe(true)
    expect(ataxiaTemp.goWade.stage).toBe("held")
  end)

  it("a class remembers the profile it was started with", function()
    reset()
    setClass("Monk"); ataxiaTemp.class = "Monk"; ataxia.settings.defences.current = "tek"
    ataxiaGoWade_start()
    advance(60)
    expect(W.defup).toBe("tek")
    expect(disk.profiles.Monk).toBe("tek")
  end)

  it("does not start in the tower, with autobash on, or in dragon form", function()
    reset(); ataxiaBasher.inMnemosyne = true; ataxiaGoWade_start()
    expect(ataxiaTemp.goWade).toBe(nil)
    reset(); ataxiaBasher.enabled = true; ataxiaGoWade_start()
    expect(ataxiaTemp.goWade).toBe(nil)
    reset(); gmcp.Char.Status.class = "Black Dragon"; ataxiaGoWade_start()
    expect(ataxiaTemp.goWade).toBe(nil)
    expect(#sent).toBe(0)
  end)
end)

local function buffed(opts)
  reset(opts)
  W.runes = { jera = true, algiz = true, berkana = true }
  ataxia.defences.astronomy = true
end

describe("gowade, the coin", function()
  it("heads: highlights the game's rows, says what we got once, and saves no other row", function()
    buffed()
    ataxiaGoWade_start()
    advance(40)
    expect(disk.coin.result).toBe("xp")
    expect(disk.coin.room).toBe(30417)
    expect(disk.coin.reply).toBe("You flip a faceless coin high into the air, its blank faces winking as it spins and lands showing the Crown of Yggdrasil.")
    expect(count(echoes, "<gold>COIN HEADS: +10% experience for 1 hour.<NavajoWhite> Next flip in 24 hours.")).toBe(1)
    expect(#W.painted).toBe(3)
    expect(has(W.painted, "gold: Yggdrasil.")).toBe(true)
    expect(has(W.painted, "gold: Balance used")).toBe(false)
    expect(has(sent, "def")).toBe(false)
  end)

  it("a flip by hand, with no run, counts too: the next gowade walks to no tavern", function()
    buffed()
    setRoom(30417, "Bar at the Brass Lantern Inn (indoors)")
    send("flip coin")
    advance(1)
    expect(has(echoes, "COIN HEADS")).toBe(true)
    expect(disk.coin.room).toBe(30417)
    ataxiaGoWade_start()
    advance(80)
    expect(count(sent, "flip coin")).toBe(1)
    expect(W.wades).toBe(1)
  end)

  -- Modelled on the heads line, with the names of kb/raw/talismans/fallenelders_talisman_info_2026-12-01.txt.
  it("tails and the edge, wherever the server wraps the line", function()
    local start = "You flip a faceless coin high into the air, its blank faces winking as it spins and lands "
    for text, want in pairs({ ["showing the Root of the Underworld."] = "COIN TAILS: +2% critical hits for",
                              ["upon its edge."] = "COIN ON ITS EDGE: +10% experience and +2% critical hits for" }) do
      for width = 60, 124 do
        buffed({ flip = TL.wrap(start .. text, width) })
        setRoom(30417, "Bar at the Brass Lantern Inn (indoors)")
        send("flip coin")
        advance(1)
        expect(has(echoes, want)).toBe(true)
      end
    end
  end)

  it("a side that we cannot read: it asks DEF, and the coin's own row names the bonus", function()
    buffed({ flip = { "You flip a faceless coin high into the air, and it lands." }, coinDef = { COIN_DEF } })
    setRoom(30417, "Bar at the Brass Lantern Inn (indoors)")
    send("flip coin")
    advance(1)
    expect(count(sent, "def")).toBe(1)
    expect(disk.coin.result).toBe("xp")
    expect(has(echoes, "coin, from DEF: +10% experience, 59 min left")).toBe(true)
  end)

  it("DEF sets the clock for a flip that we did not see, and is silent when it agrees", function()
    buffed()
    row("You have an experience bonus from a faceless coin lasting another 20 minutes.")
    local bonus, cooldown = ataxiaGoWade_coinLeft()
    expect(bonus).toBe(1200)
    expect(cooldown).toBe(24 * 3600 - 2400)
    expect(#echoes).toBe(1)
    advance(60)
    row("You have an experience bonus from a faceless coin lasting another 19 minutes.")
    expect(#echoes).toBe(1)
    -- the row of the second bonus (modelled on the first)
    row("You have a critical hit bonus from a faceless coin lasting another 19 minutes.")
    expect(disk.coin.result).toBe("both")
    row("You have a critical hit bonus lasting 8 hours and 35 minutes.")
    expect(#echoes).toBe(2)
  end)

  it("DEF corrects the hour and leaves the 24 hours", function()
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 5 * 3600, result = "xp" }
    row("You have an experience bonus from a faceless coin lasting another 20 minutes.")
    local bonus, cooldown = ataxiaGoWade_coinLeft()
    expect(bonus).toBe(1200)
    expect(cooldown).toBe(19 * 3600)
  end)

  it("tries the next tavern on the refusal and remembers the one that worked", function()
    buffed({ gossip = { [12497] = true } })
    ataxiaGoWade_start()
    advance(80)
    expect(count(sent, "flip coin")).toBe(3)
    expect(disk.coin.room).toBe(12497)
    disk.coin.flippedAt = nil
    ataxiaGoWade_stop()
    ataxiaTemp.goWade = nil
    sent = {}
    setRoom(9559, "x")
    ataxiaGoWade_start()
    advance(30)
    expect(count(sent, "flip coin")).toBe(1)
  end)

  it("no tavern takes it: it stops and asks, and does not wade", function()
    buffed({ gossip = {} })
    ataxiaGoWade_start()
    advance(200)
    expect(count(sent, "flip coin")).toBe(4)
    expect(ataxiaTemp.goWade.stage).toBe("held")
    expect(has(echoes, "no tavern took the coin. Type gowade go")).toBe(true)
    expect(has(sent, "wade mnemosyne")).toBe(false)
    ataxiaGoWade_command("go")
    advance(80)
    expect(W.wades).toBe(1)
  end)

  it("no path to any tavern also asks", function()
    buffed({ noPath = { [30417] = true, [1731] = true, [12497] = true, [20725] = true } })
    ataxiaGoWade_start()
    advance(30)
    expect(ataxiaTemp.goWade.stage).toBe("held")
    expect(has(sent, "flip coin")).toBe(false)
  end)

  it("inside the 24 hours it walks to no tavern; after them it does", function()
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 23 * 3600, result = "xp" }
    ataxiaGoWade_start()
    advance(80)
    expect(has(sent, "flip coin")).toBe(false)
    expect(W.wades).toBe(1)
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 25 * 3600, result = "xp" }
    ataxiaGoWade_start()
    advance(80)
    expect(count(sent, "flip coin")).toBe(1)
  end)

  -- The cooldown reply is INVENTED: the game's line is not captured (2026-12-02). It pins our choice.
  it("a reply without the flip line: the captured cooldown goes on, anything else asks", function()
    buffed({ flip = { TOO_SOON } })
    ataxiaGoWade_start()
    advance(80)
    expect(W.wades).toBe(1)
    expect(has(echoes, "the coin is on its cooldown")).toBe(true)
    -- Invented answers. The first was this test's guess at the cooldown line before it was captured (v4.7.604).
    for _, f in ipairs({ { "You must wait before you flip it again." }, { "I cannot fathom the meaning of \"flip\"." }, {} }) do
      buffed({ flip = f })
      ataxiaGoWade_start()
      advance(80)
      expect(ataxiaTemp.goWade.stage).toBe("held")
      expect(disk and disk.coin.flippedAt).toBe(nil)
      expect(W.wades).toBe(0)
    end
  end)

  it("counts the hour down, also after a reload", function()
    buffed()
    ataxiaGoWade_start()
    advance(80)
    local bonus, cooldown = ataxiaGoWade_coinLeft()
    expect(bonus > 3500 and bonus < 3600).toBe(true)
    expect(cooldown > 86000).toBe(true)
    local data = ataxiaGoWade.data
    table.load = function(_, t) for k, v in pairs(data) do t[k] = v end end
    ataxiaGoWade = nil
    dofile(SCRIPT)
    table.load = function() error("no file") end
    advance(3600)
    expect(count(echoes, "Go wade: the coin (+10% experience) ends in 10 minutes.")).toBe(1)
    expect(count(echoes, "Go wade: the coin's hour is over (+10% experience).")).toBe(1)
  end)
end)

describe("gowade, the wade", function()
  local function atStatue(opts)
    buffed(opts)
    ataxiaGoWade.data.coin = { flippedAt = now - 7200 }
    setRoom(68155, "A shattered statue")
    ataxiaGoWade_start()
  end

  it("starts at the statue when we stand there", function()
    atStatue()
    advance(20)
    expect(W.wades).toBe(1)
    expect(W.walks).toBe(nil)
  end)

  it("goes on from the clouds, and knows the room of the first live run", function()
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 7200 }
    setRoom(51188, "On the clouds (indoors)")
    ataxiaGoWade_start()
    advance(30)
    expect(count(sent, "west")).toBe(1)
    expect(has(sent, "duanathar")).toBe(false)
    expect(W.wades).toBe(1)
  end)

  it("the clouds over Sapience have the same name and are not the way", function()
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 7200 }
    setRoom(3885, "On the clouds (indoors)")
    ataxiaGoWade_start()
    advance(5)
    expect(has(sent, "west")).toBe(false)
    expect(W.walks).toBe(1)
  end)

  it("keeps curing on until the defences have finished, also across a short gap between two casts", function()
    buffed()
    ataxiaGoWade.data.coin = { flippedAt = now - 7200 }
    ataxia.settings.defences.current = ""
    setRoom(68155, "A shattered statue")
    ataxiaGoWade_start()
    advance(40)
    expect(W.defup).toBe("magi")
    expect(W.busyAtPause).toBe(false)
    expect(W.busyAtWade).toBe(false)
    expect(W.wades).toBe(1)
  end)

  it("tries again when the wade breaks off, still paused, and unpauses inside", function()
    atStatue({ breaks = 2 })
    advance(40)
    expect(W.wades).toBe(3)
    expect(count(sent, "curing off")).toBe(1)
    expect(count(sent, "curing on")).toBe(1)
    expect(ataxiaTemp.goWade).toBe(nil)
  end)

  it("gives up after three breaks, with curing on", function()
    atStatue({ breaks = 99 })
    advance(60)
    expect(W.wades).toBe(3)
    expect(ataxia.settings.paused).toBe(false)
    expect(ataxiaTemp.goWade).toBe(nil)
  end)

  it("no boon screen in 20 s: curing comes back by itself", function()
    atStatue({ noBoon = true })
    advance(12)
    expect(ataxia.settings.paused).toBe(true)
    advance(20)
    expect(ataxia.settings.paused).toBe(false)
    expect(has(echoes, "no boon screen came")).toBe(true)
  end)

  it("no start line: three sends, then curing on", function()
    atStatue({ noWade = true })
    advance(60)
    local wades = {}
    for _, c in ipairs(sent) do if c:find("^wade ") then wades[#wades + 1] = c end end
    expect(table.concat(wades, "|")).toBe("wade mnemosyne|wade mnemosyne confirm|wade mnemosyne")
    expect(ataxia.settings.paused).toBe(false)
  end)

  -- 2026-12-23 14:19:44, OURS: after a death that we embraced.
  local GRACE = "You currently walk in Divine Grace and may neither be harmed nor harm another. To leave this state of protection, you must RENOUNCE GRACE."
  it("Divine Grace refuses the wade: renounced once, then the wade again; the refused wade is no try", function()
    atStatue({ noWade = true })
    while not has(sent, "wade mnemosyne") do advance(1) end
    local tries = ataxiaTemp.goWade.tries
    row(GRACE)
    expect(sent[#sent]).toBe("renounce grace")
    expect(ataxiaTemp.goWade.tries).toBe(tries - 1)
    row(GRACE)                                             -- no wade of ours is out: nothing
    expect(count(sent, "renounce grace")).toBe(1)
    local n = #sent
    advance(1); expect(#sent).toBe(n)                      -- its equilibrium first
    for _ = 1, 8 do if #sent == n then advance(1) end end
    expect(sent[#sent]).toBe("wade mnemosyne")             -- the same form as before
    row(GRACE)                                             -- it still holds: stop, never a second renounce
    expect(count(sent, "renounce grace")).toBe(1)
    expect(ataxiaTemp.goWade).toBe(nil); advance(1)
    expect(ataxia.settings.paused).toBe(false)
  end)
  it("Divine Grace with no gowade: nothing is renounced", function()
    reset(); row(GRACE); expect(#sent).toBe(0)
  end)

  it("gowade stop and a death while paused both turn curing on", function()
    atStatue({ noBoon = true })
    advance(12)
    ataxiaGoWade_command("stop")
    expect(sent[#sent]).toBe("curing on")
    atStatue({ noBoon = true })
    advance(12)
    ataxia.mnemosyne.swarm = { deathHold = function() return true end }
    row("You have been slain by a fire elemental.")
    expect(sent[#sent]).toBe("curing on")
    expect(ataxiaTemp.goWade).toBe(nil)
  end)

  it("a wade by hand sends nothing and changes nothing", function()
    reset()
    row("You begin to wade out into the depths of the Mnemosyne, Creation shivering around you as that which was and that which ")
    row("You cease wading into the depths of the Mnemosyne.")
    row("As the Mnemosyne stretches ever on into the tides of Memory, you see flickers of power that may aide you in the trials ")
    expect(#sent).toBe(0)
    expect(#echoes).toBe(0)
  end)

  it("gowade stop on the road stops the mapper", function()
    buffed()
    ataxiaGoWade_start()
    advance(5)
    ataxiaGoWade_command("stop")
    expect(mmp.stops).toBe(1)
    local n = #sent
    advance(60)
    expect(#sent).toBe(n)
  end)
end)

-- The other tests answer with a modelled game. These read the captured rows themselves.
describe("gowade reads the captured session", function()
  local function section(title, file)
    local f = assert(io.open("kb/raw/live/" .. (file or "gowade_session_2026-12-02") .. ".txt"))
    local rows, on = {}, false
    for l in f:lines() do
      l = l:gsub("%s+$", "")
      if l:find("^##### ") then on = l:find(title, 1, true) ~= nil
      elseif on then rows[#rows + 1] = l end
    end
    f:close()
    expect(#rows > 0).toBe(true)
    return rows
  end

  it("LOOK ME: all three runes, one of them split over two rows", function()
    reset()
    local runes = ataxiaGoWade_readRunes(section("LOOK ME"))
    expect(runes.jera).toBe(true)
    expect(runes.algiz).toBe(true)
    expect(runes.berkana).toBe(true)
  end)

  it("FLIP COIN at the casino: refused, over its two rows", function()
    reset()
    local rows = section("FLIP COIN at the casino entrance")
    expect(ataxiaGoWade_readNoFlip(rows[1] .. " " .. rows[2])).toBe("refused")
  end)

  it("the refusals of 2026-12-04: the lines of the modelled game are the captured ones", function()
    reset()
    local f = assert(io.open("kb/raw/live/gowade_refusals_2026-12-04.txt"))
    local text = f:read("*a")
    f:close()
    for _, l in ipairs({ NO_FOCUS, NO_DUPLICATE, TOO_SOON }) do expect(text:find(l, 1, true) ~= nil).toBe(true) end
  end)

  it("FLIP COIN in the bar on its cooldown: each of the three answers reads as the cooldown", function()
    reset()
    local n = 0
    for _, l in ipairs(section("FLIP COIN in the bar", "gowade_refusals_2026-12-04")) do
      if l:find("faceless coin", 1, true) then
        n = n + 1
        expect(ataxiaGoWade_readNoFlip(l)).toBe("cooldown")
      end
    end
    expect(n).toBe(3)
  end)

  it("FLIP COIN in the bar and the DEF after it: heads, 59 minutes", function()
    reset()
    for _, l in ipairs(section("FLIP COIN at the bar", "coin_flip_2026-12-02")) do row(l) end
    expect(disk.coin.result).toBe("xp")
    for _, l in ipairs(section("DEF after the flip", "coin_flip_2026-12-02")) do row(l) end
    expect(#echoes).toBe(1)            -- DEF agrees, so it says nothing
    reset()
    for _, l in ipairs(section("DEF after the flip", "coin_flip_2026-12-02")) do row(l) end
    expect((ataxiaGoWade_coinLeft())).toBe(59 * 60)
  end)
end)

describe("the gowade alias", function()
  it("takes gowade and go wade with its three words, and nothing else", function()
    for _, t in ipairs({ "gowade", "go wade", "gowade stop", "go wade go", "gowade status" }) do expect(aliasFires(t)).toBe(true) end
    for _, t in ipairs({ "goto wade", "gowades", "wade mnemosyne", "go" }) do expect(aliasFires(t)).toBe(false) end
    for _, t in ipairs({ "gowade here", "gowade mode", "gowade mode ascension", "gowade mode ascension 2", "go wade mode off" }) do
      expect(aliasFires(t)).toBe(true)
    end
  end)
end)

describe("gowade here, and the wade mode (2026-12-21)", function()
  local function wadeSends()
    local out = {}
    for _, c in ipairs(sent) do if c:find("^wade ") then out[#out + 1] = c end end
    return out
  end
  local function atStatue()
    reset()
    setRoom(68155, "A shattered statue")
  end

  it("away from the statue it refuses with a reason and sends nothing", function()
    reset()
    ataxiaGoWade_command("here")
    advance(30)
    expect(#sent).toBe(0)
    expect(ataxiaTemp.goWade).toBe(nil)
    expect(has(echoes, "not at the shattered statue")).toBe(true)
  end)

  it("at the statue: pauses curing, waits, sends the default command, curing on again", function()
    atStatue()
    ataxiaGoWade_command("here")
    advance(60)
    expect(sent[1]).toBe("curing off")
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne")
    expect(has(sent, "class switch")).toBe(false)
    expect(has(sent, "look me")).toBe(false)
    expect(ataxia.settings.paused).toBe(false)
    expect(has(echoes, "mode ASCENSION")).toBe(false)
  end)

  it("mode ascension is saved, shown in status, and echoed before the send; off is today's command", function()
    atStatue()
    ataxiaGoWade_command("mode ASCENSION")
    expect(disk.mode).toBe("ascension")
    echoes = {}
    ataxiaGoWade_command("status")
    expect(has(echoes, "wade mode ASCENSION: gowade sends wade mnemosyne ascension confirm.")).toBe(true)
    echoes = {}
    local echoedFirst
    local realSend = send
    send = function(c)
      if c == "wade mnemosyne ascension confirm" then echoedFirst = has(echoes, "mode ASCENSION: sending") end
      realSend(c)
    end
    ataxiaGoWade_command("here")
    advance(60)
    send = realSend
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne ascension confirm")
    expect(echoedFirst).toBe(true)
    atStatue()
    ataxiaGoWade_command("mode Ascension 2")
    expect(disk.mode).toBe("ascension 2")
    expect(ataxiaGoWade_wadeCommand()).toBe("wade mnemosyne ascension 2 confirm")
    ataxiaGoWade_command("mode descension")
    expect(disk.mode).toBe("ascension 2")
    ataxiaGoWade_command("mode normal") -- the game has no such mode: the default
    expect(disk.mode).toBe(nil)
    ataxiaGoWade_command("mode ascension")
    ataxiaGoWade_command("mode off")
    expect(disk.mode).toBe(nil)
    ataxiaGoWade_command("here")
    advance(60)
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne")
  end)

  it("Changes 469: the game asks for CONFIRM, and our wade goes again at once with it", function()
    atStatue(); W.asks = true
    local first, gap
    local realSend = send
    send = function(c)
      if c:find("^wade ") then if first then gap = now - first else first = now end end
      realSend(c)
    end
    ataxiaGoWade_command("here")
    advance(60)
    send = realSend
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne|wade mnemosyne confirm")
    expect(gap < 1).toBe(true)
    expect(W.wades).toBe(1); expect(ataxia.settings.paused).toBe(false)
  end)

  it("Changes 469: a game that wants the other form gets it on the next try, and the word alone sends nothing", function()
    atStatue(); W.refuse = function(c) return c:find(" confirm$") end
    ataxiaGoWade_command("mode ascension"); ataxiaGoWade_command("here")
    advance(60)
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne ascension confirm|wade mnemosyne ascension")
    expect(W.wades).toBe(1)
    atStatue(); ataxiaGoWade_command("mode off")
    row(ASKS); expect(#wadeSends()).toBe(0)
    ataxiaGoWade_command("here"); row(ASKS); expect(#wadeSends()).toBe(0) -- the wade step waits, nothing was sent yet
    ataxiaGoWade_command("stop")
  end)

  -- v4.7.847, OURS 2026-12-23 14:19:50 to 14:20:00: the game asked, got the word, and the third try dropped it again.
  it("once the game asked for CONFIRM, each later try keeps the word", function()
    atStatue(); W.noWade = true
    ataxiaGoWade_command("mode ascension"); ataxiaGoWade_command("here")
    while #wadeSends() < 2 do advance(1) end               -- the first form got no answer: the second goes without the word
    row("You are about to wade the Mnemosyne with the following modes: ascension 0.")
    row("Enter WADE MNEMOSYNE ASCENSION CONFIRM to proceed.")
    advance(60)
    expect(table.concat(wadeSends(), "|")).toBe("wade mnemosyne ascension confirm|wade mnemosyne ascension|"
      .. "wade mnemosyne ascension confirm|wade mnemosyne ascension confirm")
    ataxiaGoWade_command("mode off")
  end)

  -- The game's words from the first try to the start or the end go into the decision log, with the REAL talk test of 026.
  -- (ataxiaWhy is a stub here; the file row of W.note is pinned in test_decision_log.)
  describe("the record of the wade step (v4.7.847)", function()
    local MISC = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/"
    local notes
    local function real()
      local fight = ataxiaFight
      ataxiaFight = nil; dofile(MISC .. "026_Fight_Log.lua")
      notes = {}; ataxiaWhy.note = function(t) notes[#notes + 1] = t end
      return function() ataxiaWhy.note, ataxiaFight = nil, fight end
    end
    local function chat(from, text)
      gmcp.Comm = { Channel = { Text = { channel = "party", talker = from, text = text } } }
      for _, h in pairs(handlers) do if h.ev == "gmcp.Comm.Channel.Text" and type(h.fn) == "function" then h.fn() end end
    end
    local function trigs() local n = 0 for _ in pairs(W.trigs) do n = n + 1 end return n end
    local function chatHandlers() local n = 0 for _, h in pairs(handlers) do if h.ev == "gmcp.Comm.Channel.Text" then n = n + 1 end end return n end

    it("keeps the game's lines and our commands, no talk and no prompt, until the tries end", function()
      atStatue(); W.noWade = true
      local back = real()
      local t0, h0 = trigs(), chatHandlers()
      row("A line before the first try.")
      ataxiaGoWade_command("mode ascension"); ataxiaGoWade_command("here")
      while #wadeSends() < 1 do advance(1) end
      expect(trigs()).toBe(t0 + 1)
      row("The waters refuse you for a reason that we do not know.")
      row("(Party): Someone says, \"Where are you?\"")
      row("Someone tells you, \"Wait for me.\"")
      -- the game repeats our own command: what we say is not kept, and the rest of the row is
      row("[System]: Added tell bob zzsecret one to your eqbal queue.")
      row("[System]: Running queued eqbal command: tell bob zzsecret two")
      row("[System]: Added G BODY|PT zzsecret to your freestand queue.")
      row("I cannot fathom the meaning of \"tlel bob zzsecret three\"")
      row("I'm sorry, I don't know what \"tlel bob zzsecret four\" does.")
      row("Alias \"x\" will now execute: \"tell bob zzsecret five\"")
      row("A message whose gmcp comes late.")
      chat("Someone", "A message whose gmcp comes late.")
      isPrompt = function() return true end; row("4000h, 4000m ex-"); isPrompt = function() return false end
      row("")
      advance(60)
      local all = table.concat(notes, "\n")
      expect(has(notes, "> wade mnemosyne ascension confirm")).toBe(true)
      expect(has(notes, "> wade mnemosyne ascension")).toBe(true)
      expect(has(notes, "The waters refuse you for a reason that we do not know.")).toBe(true)
      expect(notes[1]:match("^gowade %d%d:%d%d:%d%d%.%d%d%d > wade mnemosyne ascension confirm$") ~= nil).toBe(true)
      expect(has(notes, "I cannot fathom the meaning of")).toBe(true)
      for _, bad in ipairs({ "zzsecret", "before the first try", "Where are you", "Wait for me", "comes late", "4000h" }) do
        expect(all:find(bad, 1, true)).toBe(nil)
      end
      expect(notes[#notes]:find("^gowade: the run ended at 'wade'") ~= nil).toBe(true)
      expect(trigs()).toBe(t0); expect(chatHandlers()).toBe(h0)
      ataxiaGoWade_command("mode off"); back()
    end)

    it("ends when the wade begins", function()
      atStatue()
      local back = real()
      ataxiaGoWade_command("here")
      while #wadeSends() < 1 do advance(1) end
      advance(5)
      row("A line of the wade itself."); advance(2)
      expect(notes[#notes]).toBe("gowade: the wade began")
      expect(has(notes, "A line of the wade itself")).toBe(false)
      ataxiaGoWade_command("stop"); back()
    end)

    it("one run keeps 40 rows at most over all its tries", function()
      atStatue(); W.noWade = true
      local back = real()
      ataxiaGoWade_command("here")
      while #wadeSends() < 1 do advance(1) end
      for i = 1, 60 do row("Line " .. string.rep("x", i)) end
      advance(60)
      expect(#notes).toBe(41)                               -- 40 rows and the last one
      expect(notes[41]).toBe("gowade: the run ended at 'wade'; 23 more lines not kept")
      back()
    end)

    it("without the fight log's talk test nothing is kept: talk must not get in", function()
      atStatue(); W.noWade = true
      local back = real(); ataxiaFight = nil
      ataxiaGoWade_command("here"); advance(60)
      expect(#notes).toBe(0); expect(#wadeSends()).toBe(3)
      back()
    end)
  end)

  it("a stopped `gowade here` says how to try again", function()
    atStatue()
    ataxiaGoWade_command("here")
    ataxiaGoWade_command("stop")
    expect(has(echoes, "Type gowade here to try again.")).toBe(true)
  end)
end)

describe("gowade and the dragon hoard (2026-12-23)", function()
  local BOTH = { ["Draconic fury"] = true, ["Draconic intellect"] = true }
  local function wade(h, sec, opts)
    reset(opts or { runes = { jera = true, algiz = true, berkana = true } })
    ataxia.defences.astronomy = true
    W.hoard = h; h.active = h.active or {}
    ataxiaGoWade.data.hoardOn = true
    ataxiaGoWade_command(nil)
    advance(sec or 400)
  end
  local function invests() local o = {} for _, c in ipairs(sent) do if c:find("^hoard invest") then o[#o + 1] = c end end return table.concat(o, "|") end

  it("nothing active: Dragon, the lair, both boons once, back in our own class, defences after it, then the inn and the wade", function()
    wade({})
    expect(invests()).toBe("hoard invest draconic fury|hoard invest draconic intellect")
    for _, p in ipairs({ { "dragonform blue", "roar" }, { "roar", "hoard boons" }, { "hoard invest draconic intellect", "up" }, { "up", "lesserform" },
      { "lesserform", "flip coin" }, { "flip coin", "wade mnemosyne" } }) do
      expect(at(sent, p[1]) < at(sent, p[2])).toBe(true)
    end
    expect(count(sent, "dragonform blue")).toBe(1); expect(count(sent, "roar")).toBe(1); expect(count(sent, "lesserform")).toBe(1)
    expect(gmcp.Char.Status.class).toBe("Magi"); expect(W.defup).toBe("magi")
    expect(ataxia.settings.defences.current).toBe("magi")
    expect(has(sent, "draconic will") or has(sent, "draconic fortitude") or has(sent, "endow")).toBe(false)
    expect(disk.hoard.bought["Draconic fury"] ~= nil and disk.hoard.bought["Draconic intellect"] ~= nil).toBe(true)
  end)

  it("one boon active: only the other one is bought", function()
    wade({ active = { ["Draconic intellect"] = true } })
    expect(invests()).toBe("hoard invest draconic fury")
  end)

  it("DEF shows both in lesser form: no trip", function()
    wade({ active = BOTH, inDef = true })
    expect(has(sent, "dragonform")).toBe(false); expect(invests()).toBe(""); expect(W.wades).toBe(1)
    expect(has(echoes, "the hoard: Draconic fury, Draconic intellect active: nothing to buy.")).toBe(true)
  end)

  it("DEF is blind in lesser form: the lair's list decides, nothing is bought twice, and no second trip within the hour", function()
    wade({ active = { ["Draconic fury"] = true, ["Draconic intellect"] = true } })
    expect(invests()).toBe(""); expect(count(sent, "dragonform blue")).toBe(1)
    expect(has(echoes, "DEF does not show the hoard in lesser form")).toBe(true)
    setRoom(9559, "Before a carved tunnel"); sent = {}
    ataxiaGoWade_command(nil); advance(200)
    expect(has(sent, "dragonform")).toBe(false); expect(has(sent, "wade mnemosyne")).toBe(true)
    ataxiaGoWade_noteHoard({}, "def")       -- a silent DEF is no news, as long as none ever showed the hoard
    expect(disk.hoard.active["Draconic fury"]).toBe(true)
  end)

  it("no confirmation: the boon is not sent a second time, and the wade goes on", function()
    wade({ deaf = true })
    expect(invests()).toBe("hoard invest draconic fury|hoard invest draconic intellect")
    expect(has(echoes, "not given: Draconic fury, Draconic intellect")).toBe(true); expect(W.wades).toBe(1)
  end)

  it("too little gold for one boon: it is not tried", function()
    wade({ poor = "fury" }); expect(invests()).toBe("hoard invest draconic intellect"); expect(W.wades).toBe(1)
  end)

  it("each step that fails brings us back to our class and on to the wade", function()
    for _, how in ipairs({ "noForm", "closed", "mute" }) do
      wade({ [how] = true }); expect(invests()).toBe("")
      expect(gmcp.Char.Status.class).toBe("Magi"); expect(W.defup ~= nil).toBe(how ~= "noForm"); expect(W.wades).toBe(1)
    end
    wade({}, 400, { runes = { jera = true, algiz = true, berkana = true }, noPath = { [38724] = true } })
    expect(has(sent, "dragonform")).toBe(false); expect(W.wades).toBe(1)
  end)

  it("a run that cannot get out stops, and says the form", function()
    wade({ stuck = true }); expect(ataxiaTemp.goWade).toBe(nil); expect(has(echoes, "could not leave the lair")).toBe(true); expect(W.wades).toBe(0)
    wade({ noLesser = true }); expect(has(echoes, "you are Blue Dragon now")).toBe(true); expect(W.wades).toBe(0)
  end)

  it("a stop as a Dragon names lesserform, and up in the lair", function()
    wade({ noLesser = true }); expect(has(echoes, "Type lesserform; gowade starts only from your own class.")).toBe(true)
    wade({ stuck = true }); expect(has(echoes, "Type up, then lesserform;")).toBe(true)
  end)

  it("no balance for good: no step waits for ever", function()
    for _, cmd in ipairs({ "dragonform blue", "roar", "up", "lesserform" }) do
      reset({ runes = { jera = true, algiz = true, berkana = true } }); ataxia.defences.astronomy = true
      W.hoard = { active = {} }; ataxiaGoWade.data.hoardOn = true
      local real = send
      send = function(c)
        if c ~= cmd then return real(c) end
        sent[#sent + 1] = c; ataxia.vitals = setmetatable({}, { __index = { eq = false, bal = false }, __newindex = function() end })
      end
      ataxiaGoWade_command(nil); advance(900); send = real
      expect(has(sent, cmd)).toBe(true)
      expect(ataxiaTemp.goWade == nil or ataxiaTemp.goWade.stage ~= "hoard").toBe(true)
    end
  end)

  it("rides again after the trip and gives the mapper its gallop back; with no mount it goes on", function()
    for _, noVault in ipairs({ false, true }) do
      reset({ runes = { jera = true, algiz = true, berkana = true } }); ataxia.defences.astronomy = true
      W.hoard = { active = {}, noVault = noVault }; ataxiaGoWade.data.hoardOn = true
      ataxia.getMount = function() return "370833" end; ataxiaTemp.mounted = true
      mmp.settings = { gallop = true, setOption = function(s, k, v) s[k] = v end }
      local realSend = send
      send = function(c) realSend(c); if c == "dragonform blue" then after(4.2, function() mmp.settings.gallop = false end) end end
      ataxiaGoWade_command(nil); advance(400); send = realSend
      expect(at(sent, "lesserform") < at(sent, "vault 370833")).toBe(true); expect(count(sent, "vault 370833")).toBe(noVault and 2 or 1)
      expect(ataxiaTemp.mounted).toBe(not noVault); expect(mmp.settings.gallop).toBe(not noVault); expect(W.wades).toBe(1)
    end
  end)

  it("a DEF without an answer is no news: asked again, and what we bought is kept", function()
    reset({ runes = { jera = true, algiz = true, berkana = true }, defSilent = 1 }); ataxia.defences.astronomy = true
    W.hoard = { active = { ["Draconic fury"] = true, ["Draconic intellect"] = true }, inDef = true }
    ataxiaGoWade.data.hoardOn = true
    ataxiaGoWade.data.hoard = { defShows = true, bought = { ["Draconic fury"] = now - 600 }, active = {}, at = now - 60 }
    ataxiaGoWade_command(nil); advance(200)
    expect(count(sent, "def")).toBe(2); expect(has(sent, "dragonform")).toBe(false); expect(has(echoes, "has ended")).toBe(false)
    expect(ataxiaGoWade.data.hoard.bought["Draconic fury"] ~= nil).toBe(true)
    ataxiaGoWade_noteHoard({}, "lair", { offered = {}, sawOffer = true })      -- half of the list: not for sale, so not over
    expect(ataxiaGoWade.data.hoard.bought["Draconic fury"] ~= nil).toBe(true)
    ataxiaGoWade_noteHoard({}, "lair", { offered = { ["Draconic fury"] = 100000 }, sawOffer = true })
    expect(ataxiaGoWade.data.hoard.bought["Draconic fury"]).toBe(nil)
  end)

  it("a start in the lair in our own class goes up first, with the hoard step on or off", function()
    for _, on in ipairs({ true, false }) do
      reset({ runes = { jera = true, algiz = true, berkana = true } }); ataxia.defences.astronomy = true
      W.hoard = { active = {} }; ataxiaGoWade.data.hoardOn = on; setRoom(55282, "Within the lair of the blue dragons (indoors)")
      ataxiaGoWade_command(nil); advance(400)
      expect(at(sent, "up") ~= nil and at(sent, "up") < at(sent, "flip coin")).toBe(true); expect(W.wades).toBe(1)
      expect(has(sent, "hoard invest")).toBe(on)
    end
  end)

  it("off by the word, and off for a player who is not the maintainer: no DEF, no word about it", function()
    for _, who in ipairs({ "off", "other", "maintainer" }) do
      reset({ runes = { jera = true, algiz = true, berkana = true } }); ataxia.defences.astronomy = true; W.hoard = { active = {} }
      local real = ataxia_isMaintainer
      ataxia_isMaintainer = function() return who ~= "other" end
      if who == "off" then ataxiaGoWade_command("hoard off"); expect(disk.hoardOn).toBe(false); echoes = {} end
      ataxiaGoWade_command("force"); advance(400); ataxia_isMaintainer = real
      expect(has(sent, "dragonform")).toBe(who == "maintainer"); expect(has(sent, "def")).toBe(who == "maintainer" )
      if who ~= "maintainer" then expect(has(echoes, "hoard")).toBe(false) end
    end
  end)

  -- The maintainer's own line, 2026-12-23 12:53:41: all four stood there, bought by somebody else, and it read as our purchase.
  it("will and fortitude are never bought, and the line says that they are not ours", function()
    reset(); W.hoard = { active = { ["Draconic fury"] = true, ["Draconic intellect"] = true, ["Draconic will"] = true, ["Draconic fortitude"] = true }, inDef = true }
    ataxiaGoWade.data.hoardOn = true
    send("def"); advance(1); row("")
    expect(has(echoes, "the dragon hoard: Draconic fury, Draconic intellect active (Draconic fortitude, Draconic will too, not bought by LEVI).")).toBe(true)
    for _, b in ipairs(ataxiaGoWade.HOARD_WANT) do expect(b == "Draconic fury" or b == "Draconic intellect").toBe(true) end
  end)

  it("DEF by hand says what the hoard gives; the end of a boon that we bought is said with its age", function()
    reset(); W.hoard = { active = { ["Draconic fury"] = true }, inDef = true }
    row("An image of the blue dragon hoard overwhelms you, and when it fades, you feel empowered with a sense of critical focus.")
    expect(disk.hoard.bought["Draconic fury"]).toBe(now)
    advance(7200); send("def"); advance(1); row("")   -- the prompt
    expect(has(echoes, "the dragon hoard: Draconic fury active.")).toBe(true); expect(disk.hoard.defShows).toBe(true)
    advance(3600)
    ataxiaGoWade_noteHoard({}, "def")
    expect(has(echoes, "Draconic fury has ended. It lasted more than 2.0 h and less than 3.0 h.")).toBe(true)
    expect(disk.hoard.bought["Draconic fury"]).toBe(nil)
  end)

  it("the alias takes gowade hoard, on and off", function()
    for _, t in ipairs({ "gowade hoard", "gowade hoard on", "gowade hoard off" }) do expect(aliasFires(t)).toBe(true) end
    reset(); ataxiaGoWade_command("hoard on"); expect(disk.hoardOn).toBe(true)
    ataxiaGoWade_command("hoard maybe"); expect(has(echoes, "usage: gowade hoard on|off.")).toBe(true); expect(disk.hoardOn).toBe(true)
  end)
end)

describe("the boon screen trigger (004)", function()
  -- The game changed the word between 2026-12-11 and 2026-12-14; the old pattern missed every screen.
  it("fires on the old 'aide' line and the new 'aid' line", function()
    -- kb/raw/live/gowade_session_2026-12-02.txt:254
    expect(fires("004_Boons_Offered", "As the Mnemosyne stretches ever on into the tides of Memory, you see flickers of power that may aide you in the trials ")).toBe(true)
    -- seen live 2026-12-14, kb/raw/live/explorer_stop_armour_swap_2026-12-14.txt
    expect(fires("004_Boons_Offered", "As the Mnemosyne stretches ever on into the tides of Memory, you see flickers of power that may aid you in the trials to come:")).toBe(true)
    expect(fires("004_Boons_Offered", "You see flickers of light in the gloom.")).toBe(false)
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load = realSave, realLoad
if not ok then error(err) end
