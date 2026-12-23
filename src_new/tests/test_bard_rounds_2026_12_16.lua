-- Bard phase 2 of the adaptive offense (2026-12-16): every solo round is ONE queue entry, FINALE is its own
-- round, and RECITE ENDBRINGER is the kill rung. The design and the simulation behind each rule:
-- .claude/classes/bard.md, "Adaptive offense". Each case names its break-back: the regression that must make it fail.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local fileOk, fileErr = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local sent, raw, affs, clock, cqCalls, echoed, dropping
local RD = 20 -- a rapier hit; the game value is learned live (limb/004), 20 is a fixture

local function hitsAt(prepped)
  local h = {}
  for _, limb in ipairs({ "head", "torso", "left arm", "right arm", "left leg", "right leg" }) do
    h[limb] = prepped[limb] and (100 - RD) or 0
  end
  return h
end

-- The target's truelock (the gate of the ENDBRINGER rung).
local TRUELOCK = { paralysis = true, asthma = true, anorexia = true, slickness = true, impatience = true }

local function reset(opts)
  opts = opts or {}
  sent, raw, affs, clock, cqCalls, echoed, dropping = {}, {}, {}, 1000, 0, {}, false
  for k, v in pairs(opts.affs or {}) do affs[k] = v end -- a copy: a case may change it
  getEpoch = function() return clock end
  target, tAffs, ataxiaTemp = "Bob", opts.tAffs or { crescendo = 1 }, {}
  ataxia = { settings = { separator = ";", roundDelivery = opts.flags }, playersHere = { "Bob" },
             afflictions = opts.self or {} }
  ataxiaBasher = { enabled = false }
  ataxiaTables = { limbData = { bardRapier = RD } }
  lb = { Bob = { hits = hitsAt(opts.prepped or {}) } }
  gmcp = { Char = { Status = { class = "Bard" }, Vitals = { bal = "1", eq = "1" } } }
  reboundHold, ataxiaWhy, ataxia_proneShieldHolding = nil, nil, nil
  ataxia_selfArmsOut = function() return false end
  ataxia_targetClass = function() return "monk" end
  ataxia_activeCureBlockers = function() return { Monk = { "weariness" } } end
  tdeliverance, bard = nil, nil
  bardsunset, bardsunrise = false, false
  bardtempo, bardtempostance, bardtemposequence = opts.pos, opts.stance or "none", opts.seq or 0
  envenomList = {}
  -- With `wrapped`, send counts a line that went out as the real wrapper (misc_scripts/031) does, and `dropping`
  -- makes it drop the line (the prone-shield hold, a slowed round's gap).
  ataxia_sendWrapped = opts.wrapped
  send = function(cmd)
    if dropping then return true end
    sent[#sent + 1] = cmd
    if ataxia_sendWrapped then ataxiaTemp.sendSerial = (ataxiaTemp.sendSerial or 0) + 1 end
  end
  ataxia_rawSend = function(cmd) raw[#raw + 1] = cmd end
  cecho, leviEcho = function() end, function() end
  ataxiaEcho = function(t) echoed[#echoed + 1] = t end
  killAlias, tempAlias = function() end, function() return 1 end
  table.contains = function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
  haveAffV3 = function(a) return affs[a] == true end
  affed = function(a) return ataxia.afflictions[a] == true end
  getLockingAffliction, checkTargetLocks = function() end, function() end
  checkAffList = function() return false end
  dofile(LEVI .. "ataxia/ataxia/003_Queueing_Related.lua")
  combatQueue = function() cqCalls = cqCalls + 1; return opts.prefix or "" end
  dofile(LEVI .. "ataxia/017_Affliction_Management.lua")
  dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
  -- These cases pin the MOVE; the refrain order of wave B3 (asthma first) has its own file,
  -- test_bard_adaptive_2026_12_18.lua. Here the old table order (paralysis first) stays.
  bard.config.soloOrder = "table"
  if opts.song then bard.config.song = opts.song end
  -- The gate holds the NAME of the target whose crescendo is at hand (blade_dance/012). A reload clears it, so set it
  -- after loading 001.
  bladefinale = opts.bladefinale == true and "Bob" or (opts.bladefinale or false)
end

local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(path) local f = assert(io.open(path, "r")); local t = f:read("*a"); f:close(); return t end
local function body(path) return assert((loadstring or load)(read(path):match("%]%]%-%-\r?\n(.*)$"), path)) end

local frame
local function logging()
  frame = { skips = {} }
  ataxiaWhy = {
    on = function() return true end, live = function() return true end, open = function() end,
    state = function() return { stack = { "pvp" }, frames = { pvp = frame } } end,
    pick = function(name, fmt, ...) frame.pick, frame.pickWhy = name, string.format(fmt, ...) end,
    skip = function(name, fmt, ...) frame.skips[#frame.skips + 1] = name .. ": " .. string.format(fmt, ...) end,
    hold = function(fmt, ...) frame.hold = string.format(fmt, ...) end,
  }
end

describe("bard rounds: one queue entry each (the round shim, ataxia_roundDeliver)", function()
  -- Break-back: take bard out of ROUND_DEFAULT_ALIAS (ataxia/003) and the line goes out as the old chain, so only
  -- "wield left lyre" is queued and the blade goes raw.
  it("a Sunset round becomes one server alias and one queue line", function()
    reset({ prepped = { head = true, ["left arm"] = true }, pos = "side", stance = "Moderato", seq = 1 })
    bard.dispatchOne()
    expect(#sent).toBe(1)
    local line = ataxia_roundDeliver(sent[1])
    expect(line).toBe("queue addclearfull freestand lvfreestand")
    expect(raw[#raw]).toBe("setalias lvfreestand wield left lyre/wield right rapier/blade sunset Bob left paean")
  end)
  -- Break-back: send combatQueue() whole again; the alias then starts "g body/g gold/stand".
  it("combatQueue's pickups stay out; stand goes first and the round moves to free", function()
    reset({ prefix = "g body;g gold;stand;", prepped = { head = true, ["left arm"] = true }, pos = "side", stance = "Moderato", seq = 1 })
    bard.dispatchOne()
    expect(sent[1]:find("g body", 1, true)).toBeNil()
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
    expect(raw[#raw]).toBe("setalias lvfree stand/wield left lyre/wield right rapier/blade sunset Bob left paean")
  end)
  -- The player's own `aconfig rounds raw` still wins. Break-back: ignore the saved flag for a Bard.
  it("aconfig rounds raw keeps a Bard round raw", function()
    reset({ flags = { bard = "raw" }, prepped = { head = true, ["left arm"] = true } })
    bard.dispatchOne()
    expect(ataxia_roundDeliver(sent[1])).toBe(sent[1])
    expect(#raw).toBe(0)
  end)
  -- The tier-1 review: an alias over 138 characters fell back to raw without a word. Break-back: drop the echo.
  it("a round too long for an alias goes raw and says so once", function()
    reset()
    local long = "queue addclearfull freestand " .. ("x"):rep(80) .. ";" .. ("y"):rep(80)
    expect(ataxia_roundDeliver(long)).toBe(long)
    expect(ataxia_roundDeliver(long)).toBe(long)
    expect(#echoed).toBe(1)
    expect(echoed[1]:find("161 characters", 1, true) ~= nil).toBeTrue()
  end)
  -- Break-back: put back the old `blade flick <t>;finale <t>` branch (001 dispatchOne) or `;finale <t>`
  -- (dispatchTwo): the finale then rides behind a `;`, off balance.
  it("no round carries a chained finale, in either dispatcher", function()
    for _, fn in ipairs({ "dispatchOne", "dispatchTwo" }) do
      reset({ bladefinale = true, tAffs = { crescendo = 5 }, song = "paean" })
      bard[fn]()
      expect(sent[1]:find("finale", 1, true)).toBeNil()
    end
  end)
end)

describe("bard rounds: FINALE is its own round, gated by the game's line", function()
  -- bladefinale is set only by the game's "your crescendo is at hand" line (blade_dance/012_Crescendo_5.lua).
  local function bhajanReady(extraAffs, at)
    local a = { paralysis = true, slickness = true }
    for k, v in pairs(extraAffs or {}) do a[k] = v end
    reset({ song = "bhajan", affs = a, tAffs = { crescendo = 5, damagedhead = true }, bladefinale = at ~= false })
  end
  -- Bhajan's finale knocks focus with head trauma (live AB FINALE, kb/raw/live/2026-12-16_ab_finale_fitness_endbringer.txt:19-21).
  -- Break-back: send the finale in the refrain slot or behind the blade.
  it("bhajan, at hand, head damaged, paralysis and slickness, impatience gone -> FINALE alone", function()
    bhajanReady()
    bard.dispatchOne()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("queue addclearfull freestand finale Bob")
  end)
  -- Break-back: drop `not haveAff("impatience")` from bard.finaleWanted.
  it("with impatience held the bhajan finale waits (the focus knock adds nothing)", function()
    bhajanReady({ impatience = true })
    bard.dispatchOne()
    expect(sent[1]:find("finale", 1, true)).toBeNil()
  end)
  -- The game's line, not our count. Break-back: gate on bard.crescendo() >= 5 again.
  it("crescendo 5 by our count but no at-hand line -> no finale", function()
    bhajanReady(nil, false)
    bard.dispatchOne()
    expect(sent[1]:find("finale", 1, true)).toBeNil()
  end)
  -- The tier-1 review's probe: a landed FINALE left the round on FINALE for three presses. The finale's own line
  -- (performance_tracking/004_Finale.lua, "You allow the pinnacle of your song to flow through you in a devastating
  -- finale.") clears the gate and the count. Break-back: drop `bladefinale = false` or the count reset from 004.
  it("three presses: FINALE once, then its line, then no FINALE", function()
    bhajanReady()
    bard.dispatchOne()
    expect(sent[1]).toBe("queue addclearfull freestand finale Bob")
    body(TRIG .. "performance_tracking/004_Finale.lua")()
    expect(tAffs.crescendo).toBe(0)
    bard.dispatchOne()
    bard.dispatchOne()
    expect(sent[2]:find("finale", 1, true)).toBeNil()
    expect(sent[3]:find("finale", 1, true)).toBeNil()
  end)
  -- The refusal (blade_dance/013_No_Composition.lua) clears both too. Break-back: drop its count reset.
  it("the no-composition refusal clears the gate and the count", function()
    bhajanReady()
    body(TRIG .. "blade_dance/013_No_Composition.lua")()
    expect(bladefinale).toBe(false)
    expect(tAffs.crescendo).toBe(0)
    bard.dispatchOne()
    expect(sent[1]:find("finale", 1, true)).toBeNil()
  end)
  -- Paean's reeling lost in the simulation; the decision log says so. Break-back: make paean wanted.
  it("paean: no finale, and the log says why", function()
    reset({ song = "paean", tAffs = { crescendo = 5 }, bladefinale = true })
    logging()
    bard.dispatchOne()
    expect(sent[1]:find("finale", 1, true)).toBeNil()
    local said = table.concat(frame.skips, " || ")
    expect(said:find("finale: crescendo 5 but paean", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("bard rounds: one crescendo stack per hit, on our target", function()
  local LINE = "You sense your grand performance drawing ever closer to a conclusion about %s." -- 011's pattern
  local function build(name)
    matches = { LINE:format(name), name }
    body(TRIG .. "blade_dance/011_Crescendo_Building_2_-_4.lua")()
  end
  -- Break-back: compare nothing (the old "about \w+" counted any target).
  it("another person's build line counts nothing", function()
    reset({ tAffs = { crescendo = 2 } })
    build("Alice")
    expect(tAffs.crescendo).toBe(2)
    build("Bob")
    expect(tAffs.crescendo).toBe(3)
  end)
  -- Break-back: no same-hit window in ataxia_bardCrescendoStep (both lines count one flick).
  it("our flick and the game's build line for the same hit count once; a later hit counts", function()
    reset({ tAffs = { crescendo = 2 } })
    ataxia_bardCrescendoStep("flick")
    build("Bob")
    expect(tAffs.crescendo).toBe(3)
    clock = clock + 2
    build("Bob")
    expect(tAffs.crescendo).toBe(4)
  end)
  -- Six stacks were seen (kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt:823). Break-back: the old cap.
  it("no cap at five, and a build line at five keeps the game's finale gate", function()
    reset({ tAffs = { crescendo = 5 }, bladefinale = true })
    build("Bob")
    expect(tAffs.crescendo).toBe(6)
    expect(bladefinale).toBe("Bob")
  end)
end)

describe("bard rounds: the real send wrapper counts what it sends", function()
  -- misc_scripts/031_Traits.lua counts each line it really sends in ataxiaTemp.sendSerial; bard.sendCounted reads it.
  -- Break-back: drop the count from 031 (every recital then looks dropped).
  it("a sent line counts, a dropped line does not", function()
    reset()
    local base = {}
    ataxia_sendWrapped, ataxia_rawSend = nil, nil
    send = function(cmd) base[#base + 1] = cmd end
    ataxia_proneShieldFilter = function(out) return out end
    dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
    expect(ataxia_sendWrapped).toBe(true)
    expect(bard.sendCounted("queue addclearfull freestand recite endbringer Bob")).toBeTrue()
    expect(ataxiaTemp.sendSerial).toBe(1)
    ataxia_proneShieldFilter = function() return "" end
    expect(bard.sendCounted("queue addclearfull freestand recite endbringer Bob")).toBe(false)
    expect(ataxiaTemp.sendSerial).toBe(1)
    expect(#base).toBe(1)
  end)
end)

-- 2026-12-17: the repeat rule (ataxia/003 ataxia_roundRepeat) compared only the queue line. Prone (combatQueue's
-- `stand`), every Bard round is `queue addclearfull free lvfree`; the change rides in `setalias`. So the press that
-- turned the round into ENDBRINGER was skipped as a repeat, the serial did not rise, and bard.sendCounted said
-- "dropped": no hold and no voice clock, while the game ran the recital. This runs the REAL 003, 031 and 001.
-- Break-back: compare the line alone in ataxia_roundRepeat (drop `r.body == body`): the third press is skipped.
describe("bard rounds: a changed alias body under the same queue line is sent (the real send wrapper)", function()
  it("presses 0.43 s apart off balance: a repeat is skipped, ENDBRINGER is sent, holds, and its LVFREE run starts the voice", function()
    local a = {}
    for k in pairs(TRUELOCK) do a[k] = true end
    a.asthma = nil
    reset({ affs = a, prefix = "stand;", prepped = { head = true, ["left arm"] = true }, pos = "side",
            stance = "Moderato", seq = 1 })
    local game = {}
    ataxia_sendWrapped, ataxia_rawSend = nil, nil
    send = function(cmd) game[#game + 1] = cmd end
    ataxia_proneShieldFilter = function(out) return out end
    ataxiaTemp.traitGateSaid = true
    dofile(LEVI .. "ataxia/misc_scripts/031_Traits.lua")
    ataxia.vitals = { bal = false, eq = true }
    local function queueLines()
      local n = 0
      for _, l in ipairs(game) do if l:find("^queue addclear") then n = n + 1 end end
      return n
    end
    bard.dispatchOne()
    expect(game[#game]).toBe("queue addclearfull free lvfree")
    expect(queueLines()).toBe(1)
    clock = clock + 0.43
    bard.dispatchOne()                         -- the same board: the same body, the repeat is not sent
    expect(queueLines()).toBe(1)
    expect(ataxiaTemp.roundRepeat.skipped).toBe(1)
    affs.asthma = true                         -- the truelock lands
    clock = clock + 0.43
    bard.dispatchOne()
    expect(game[#game - 1]).toBe("setalias lvfree stand/recite endbringer Bob")
    expect(game[#game]).toBe("queue addclearfull free lvfree")
    expect(queueLines()).toBe(2)
    expect(ataxiaTemp.bardRecitePending).toBe(true)
    expect((bard.reciteHeld())).toBe(true)
    expect(ataxia_bardQueueRan("LVFREE")).toBeTrue()
    expect(ataxiaTemp.bardVoiceAt).toBe(clock)
  end)
end)

describe("bard rounds: the finale gate belongs to one target", function()
  local AT_HAND = "You sense that your crescendo is at hand, and it is time to bring the performance that is %s to a close."
  local BUILD1 = "You sense your grand crescendo beginning to build about %s."  -- 010's pattern
  local function line(path, text, name)
    matches = { text:format(name), name }
    body(TRIG .. path)()
  end
  -- Break-back: drop the name check in 012 (anyone's line opens our gate) or let it write the count again.
  it("012: only our target's line opens the gate, with its name, and the count is not written", function()
    reset({ tAffs = { crescendo = 6 } })
    ataxia_boxEcho = function() end
    line("blade_dance/012_Crescendo_5.lua", AT_HAND, "Alice")
    expect(bladefinale).toBe(false)
    line("blade_dance/012_Crescendo_5.lua", AT_HAND, "Bob")
    expect(bladefinale).toBe("Bob")
    expect(tAffs.crescendo).toBe(6)
  end)
  -- Break-back: drop the name check in 010.
  it("010: a new crescendo on another person changes nothing of ours", function()
    reset({ tAffs = { crescendo = 4 } })
    line("blade_dance/010_Crescendo_Building_1.lua", BUILD1, "Alice")
    expect(tAffs.crescendo).toBe(4)
    line("blade_dance/010_Crescendo_Building_1.lua", BUILD1, "Bob")
    expect(tAffs.crescendo).toBe(1)
  end)
  -- At hand on Bob, then we target Carl: no finale at Carl. Break-back: bard.finaleAtHand ignores the name.
  it("a finale at hand on one target is not sent at another", function()
    reset({ song = "bhajan", affs = { paralysis = true, slickness = true }, tAffs = { crescendo = 5, damagedhead = true },
      bladefinale = true })
    target = "Carl"; lb.Carl = { hits = hitsAt({}) }
    bard.dispatchOne()
    expect(sent[1]:find("finale", 1, true)).toBeNil()
  end)
  -- Our death (407) and the target's death (401) clear it. Break-back: drop either call.
  it("our death and the target's death clear the gate", function()
    reset({ bladefinale = true })
    ataxiaBasher_onDeath = function() end
    matches = { "You have been slain by Bob." }
    body(TRIG .. "407_Player_Slain.lua")()
    expect(bladefinale).toBe(false)
    reset({ bladefinale = true })
    isTargeted = function(n) return n == "Bob" end
    ataxia_resetTargetBals, twohanded_resetFractures, expandAlias = function() end, function() end, function() end
    ataxia_paused, ataxia_isClass = function() return false end, function() return false end
    ataxia.defences = {}
    matches = { "Bob has been slain by Carl.", "Bob", "Carl" }
    body(TRIG .. "401_Target_Has_Died.lua")()
    expect(bladefinale).toBe(false)
  end)
  -- Break-back: keep `bladefinale = bladefinale or false` at 001's load.
  it("a reload starts with no finale at hand", function()
    reset({ bladefinale = true })
    dofile(LEVI .. "levi_scripts/bard/001_LeviBard.lua")
    expect(bladefinale).toBe(false)
  end)
end)

describe("bard rounds: RECITE ENDBRINGER on a truelock", function()
  -- Both SLITH recitals began in a truelock (log A :771, log B :714). Break-back: gate on paralysis, slickness
  -- and impatience only; the second case then recites.
  it("a truelock -> recite endbringer, one queue entry, with a decision-log pick", function()
    reset({ affs = TRUELOCK, tAffs = { crescendo = 3 } })
    logging()
    bard.dispatchOne()
    expect(#sent).toBe(1)
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
    expect(frame.pick).toBe("recite endbringer")
    expect(frame.pickWhy:find("crescendo 3", 1, true) ~= nil).toBeTrue()
  end)
  it("without asthma there is no recital", function()
    local a = {}
    for k in pairs(TRUELOCK) do a[k] = true end
    a.asthma = nil
    reset({ affs = a })
    bard.dispatchOne()
    expect(sent[1]:find("recite", 1, true)).toBeNil()
  end)
  -- Break-back: drop the `affed("paralysis")` test.
  it("no recital while we are paralysed", function()
    reset({ affs = TRUELOCK, self = { paralysis = true } })
    bard.dispatchOne()
    expect(sent[1]:find("recite", 1, true)).toBeNil()
  end)
  -- 25.00 s of voice balance (:48), started by the line that RAN the queued recital (clean-up/001_Queue_Scanning.lua:
  -- "[System]: Running queued freestand command: ..."), and the hold: while queued, then 3 s from the run.
  -- Break-back: start the voice clock at the send again (a recital again would be refused at 28 s), or no hold.
  -- Break-back: anchor the match at the start again (the review of 1805ee08: the queue may prefix freestand).
  it("a run line with a prefix before the recital starts the voice clock", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    expect(ataxia_bardQueueRan("FREESTAND RECITE ENDBRINGER BOB")).toBeTrue()
  end)

  it("the hold lasts while queued, then 3 s from the run; the voice is back 25 s after the run", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    expect(#sent).toBe(1)
    clock = clock + 4
    bard.dispatchOne()                           -- still queued (we were prone, say): the hold keeps it
    expect(#sent).toBe(1)
    expect(ataxia_bardQueueRan("RECITE ENDBRINGER BOB")).toBeTrue()
    clock = clock + 2
    bard.dispatchOne()
    expect(#sent).toBe(1)
    clock = clock + 2
    bard.dispatchOne()
    expect(#sent).toBe(2)
    expect(sent[2]:find("recite", 1, true)).toBeNil()
    clock = clock + 20                           -- 24 s after the run
    bard.dispatchOne()
    expect(sent[3]:find("recite", 1, true)).toBeNil()
    clock = clock + 2                            -- 26 s after the run
    bard.dispatchOne()
    expect(sent[4]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
  -- The second review: a queued recital wiped before it ran still started the 25 s clock. Break-back: stamp the
  -- voice clock at the send.
  it("a queued recital that never runs ends the hold at 6 s and spends no voice", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    clock = clock + 7
    local held, why = bard.reciteHeld()
    expect(held).toBe(false)
    expect(why:find("did not run", 1, true) ~= nil).toBeTrue()
    expect(ataxiaTemp.bardVoiceAt).toBeNil()
    bard.dispatchOne()
    expect(sent[2]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
  -- With combatQueue's `stand` the recital goes in the round alias: its run line names the alias. Break-back: match
  -- only a run line that names the recital itself.
  it("the run line of the round alias that holds the recital counts", function()
    reset({ affs = TRUELOCK, wrapped = true, prefix = "stand;" })
    bard.dispatchOne()
    expect(ataxia_roundDeliver(sent[1])).toBe("queue addclearfull free lvfree")
    expect(ataxia_bardQueueRan("LVFREE")).toBeTrue()
    expect(ataxiaTemp.bardVoiceAt).toBe(clock)
  end)
  -- The tier-1 review: the hold and the clock were set before the send, so a dropped line froze the offense 15 s.
  -- Break-back: stamp before bard.sendCounted again.
  it("a recital the send wrapper dropped sets no hold and no voice clock", function()
    reset({ affs = TRUELOCK, wrapped = true })
    dropping = true
    bard.dispatchOne()
    expect(#sent).toBe(0)
    expect(ataxiaTemp.bardReciteAt).toBeNil()
    expect(ataxiaTemp.bardVoiceAt).toBeNil()
    dropping = false
    bard.dispatchOne()
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
  -- combatQueue's own responses (the cheese shield, Deliverance) run during the hold. Break-back: test the hold
  -- before bard.roundPrefix again.
  it("during the hold combatQueue still runs", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    local before = cqCalls
    clock = clock + 1
    bard.dispatchOne()
    expect(cqCalls).toBe(before + 1)
    expect(#sent).toBe(1)
  end)
  -- Break-back: drop the target and truelock checks from bard.reciteHeld.
  it("the hold ends on a new target and on a lost truelock", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    target = "Carl"; lb.Carl = { hits = hitsAt({}) }
    expect((bard.reciteHeld())).toBe(false)
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    affs.anorexia = nil
    local held, why = bard.reciteHeld()
    expect(held).toBe(false)
    expect(why:find("anorexia", 1, true) ~= nil).toBeTrue()
  end)
  -- A recital line of ours (once captured) extends the hold to the channel bound. Break-back: reciteSeen does nothing.
  it("a recital line extends the hold to 15 s", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    ataxia_bardQueueRan("RECITE ENDBRINGER BOB")
    bard.reciteSeen()
    clock = clock + 10
    expect((bard.reciteHeld())).toBe(true)
    clock = clock + 6
    expect((bard.reciteHeld())).toBe(false)
  end)
  -- Break-back: bard.reset() no longer clears ataxiaTemp.bardReciteAt.
  it("bardreset ends the hold", function()
    reset({ affs = TRUELOCK, wrapped = true })
    bard.dispatchOne()
    bard.reset()
    affs = {}
    bard.dispatchOne()
    expect(#sent).toBe(2)
  end)
  it("dispatchTwo recites on the same gate", function()
    reset({ affs = TRUELOCK })
    bard.dispatchTwo()
    expect(sent[1]).toBe("queue addclearfull freestand recite endbringer Bob")
  end)
end)
end)

-- Shared runner: restore old values, including nil, even if loading a real script fails.
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do if _G[k] ~= v then _G[k] = v end end
table.contains = tableContains
if not fileOk then error("test_bard_rounds_2026_12_16.lua stopped early: " .. tostring(fileErr)) end
