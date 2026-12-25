-- test_nightly_refresh.lua -- the gate and the run of the nightly capture (misc_scripts/052): every condition blocks it,
-- every condition during the run stops it, any send that is not the capture's own counts as the player's (an alias reaches send too), the sweep is weekly and the classleads daily, the
-- run is quiet, and a sweep that runs out of ids is "done". Loads the REAL 025, 052, the alias and (for the curing idle
-- check) the real ataxia/010. Evidence of the answer shapes: kb/raw/classleads/reports/419.txt ("Report #419", the first line of
-- a `classlead show` answer) and kb/raw/classleads/list.txt ("Skill       Amt", the header row of `classlead list`).
-- Globals are restored at the end.
local mock = require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realOsDate = os.date
local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/052_Nightly_Refresh.lua"
local CAPTURE = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/025_KB_Capture.lua"
local BARD_TIMER = "src_new/timers/levi_ataxia/for_levi/levi_062424/my_timers/004_Bard_Performance.lua"
local BF_TIMER = "src_new/timers/levi_ataxia/for_levi/levi_062424/my_timers/001_Battlefury_Perceive.lua"
local NDB_FILE = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia_ndb/006_ataxiaNDB_Success.lua"
local HORN_FILE = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/022_Horn_Of_Plenty.lua"
local TRAITS = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/031_Traits.lua"
local CURING = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/010_Curing_Sync.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/213_Nightly_Refresh.lua"

-- The capture file: one temp file for the whole run, removed at the end (the runner gives each run a temp folder of its own).
local function tempPath()
  local name = os.tmpname()
  if name:sub(1, 1) == "\\" and name:sub(2, 2) ~= "\\" then
    local dir = os.getenv("TEMP") or os.getenv("TMP")
    if dir then name = dir .. name end
  end
  return name
end
local FILE = tempPath()

local sent, said, echoed, timers, now = {}, {}, {}, {}, 1000000
local SUNDAY = { year = 2026, month = 12, day = 20, wday = 1 }
local FRIDAY = { year = 2026, month = 12, day = 18, wday = 6 }

-- The game: every send raises the event inside the call, as Mudlet does (PLAYER OR AUTOMATIC in 052). `marks` keeps the mark
-- that was set at the moment of each send.
local marks = {}
local function baseSend(c)
  sent[#sent + 1] = c
  marks[#marks + 1] = ataxiaTemp.sendMark or false
  if ataxiaNightly and ataxiaNightly.onSend then ataxiaNightly.onSend("sysDataSendRequest", c) end
end

local function fresh(day, hour, who)
  sent, said, echoed, timers, marks = {}, {}, {}, {}, {}
  now = 1000000
  send = baseSend
  sendAll = nil
  ataxia_rawSend, ataxia_sendWrapped = nil, nil
  tempTimer = function(d, fn) timers[#timers + 1] = { d = d, fn = fn, live = true }; return #timers end
  killTimer = function(id) if timers[id] then timers[id].live = false end end
  tempRegexTrigger = function() return 1 end
  killTrigger = function() end
  getEpoch = function() return now end
  leviEcho = function(tag, text) said[#said + 1] = tag .. ": " .. text end
  ataxiaEcho = function(t) echoed[#echoed + 1] = t end
  deleteLine = function() end
  isPrompt = function() return false end
  ataxia_saveSettings = function() end
  ataxia_isMaintainer = function() return who == "Leviticus" end
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  ataxia = { settings = {}, afflictions = {} }
  ataxiaTemp = {}
  bashStats = {}
  ataxiaPrioSets = { offline = nil }
  classDetect = { state = {} }
  gmcp = { Char = { Name = { name = who or "Someone" } } }
  ataxiaNightly = nil
  ataxiaKB = nil
  ataxia_curingSyncIdle = nil
  dofile(CURING)
  dofile(TRAITS)                         -- the real send wrapper of the package: an alias body's send passes through it
  dofile(CAPTURE)
  ataxiaKB.path = function() return FILE end
  dofile(SCRIPT)
  local d = day or SUNDAY
  ataxiaNightly.dateFn = function() return { year = d.year, month = d.month, day = d.day, wday = d.wday, hour = hour or 5 } end
  ataxiaNightly.cfg().enabled = true      -- the switch; the default is tested on its own
  now = now + 25 * 60       -- idle for 25 minutes
end

local function reasonIs(text)
  local why = ataxiaNightly.gate()
  expect(why ~= nil).toBeTrue()
  expect(why:find(text, 1, true) ~= nil).toBeTrue()
end

local function fireTimer(delay)
  for i = #timers, 1, -1 do
    local t = timers[i]
    if t.live and t.d == delay then t.live = false; t.fn(); return true end
  end
  return false
end

-- Answer the capture's current command: lines, then the prompt, then the gap before the next send.
local function answer(lines)
  for _, l in ipairs(lines) do ataxiaKB.onLine(l, false) end
  ataxiaKB.onLine("prompt", true)
  fireTimer(ataxiaKB.GAP)
end

local ok, err = pcall(function()
describe("nightly refresh: who gets it", function()
  it("is OFF for another player and ON for the maintainer's character, until a saved word says otherwise", function()
    fresh(nil, nil, "Someone"); ataxia.settings.nightlyRefresh.enabled = nil
    expect(ataxiaNightly.enabled()).toBeFalse()
    reasonIs("switch is off")
    fresh(nil, nil, "Leviticus"); ataxia.settings.nightlyRefresh.enabled = nil
    expect(ataxiaNightly.enabled()).toBeTrue()
    expect(ataxiaNightly.gate()).toBeNil()
    ataxia.settings.nightlyRefresh.enabled = false
    expect(ataxiaNightly.enabled()).toBeFalse()          -- the player's off beats the character default
    fresh(nil, nil, "Someone"); ataxia.settings.nightlyRefresh.enabled = true
    expect(ataxiaNightly.enabled()).toBeTrue()           -- and the player's on beats the other-player default
  end)
  it("the default is never written into the saved setting", function()
    fresh(nil, nil, "Leviticus"); ataxia.settings.nightlyRefresh.enabled = nil
    ataxiaNightly.gate(); ataxiaNightly.status()
    expect(ataxia.settings.nightlyRefresh.enabled).toBeNil()
  end)
end)

-- 2026-12-21: no run for four days, and the reason was only on ataxiaTemp (tools could read it from no log).
describe("nightly refresh: the reason that holds it is in the decision log", function()
  local rows
  local function look(day, hour)
    fresh(day, hour)
    rows = {}
    ataxia_decision = function(sys, act, why) rows[#rows + 1] = sys .. "|" .. act .. "|" .. why end
  end
  it("one row when the reason changes, none while only its minutes change", function()
    look()
    ataxiaNightly.onSend("sysDataSendRequest", "look")
    now = now + 60
    ataxiaNightly.tick()
    expect(#rows).toBe(1)
    expect(rows[1]).toBe("refresh|hold|not idle: the last command of yours was 1 min ago, 20 needed")
    now = now + 60
    ataxiaNightly.tick()                                    -- 2 min ago: the same reason
    expect(#rows).toBe(1)
    expect(ataxiaTemp.nightly.lastReason).toContain("was 2 min ago")
    now = now + 1200
    ataxiaBasher.enabled = true
    ataxiaNightly.tick()
    expect(#rows).toBe(2)
    expect(rows[2]).toBe("refresh|hold|not idle for curing: the basher runs")
    ataxiaNightly.tick()
    expect(#rows).toBe(2)
    ataxiaBasher.enabled = false
    ataxiaNightly.tick()                                    -- nothing holds it: it starts, and that is no hold
    expect(ataxiaTemp.nightly.running).toBeTrue()
    expect(#rows).toBe(2)
  end)
  it("at most 20 rows a day, the last one says so, and a new day starts again", function()
    look()
    local n = 0
    ataxiaNightly.gate = function() n = n + 1; return n % 2 == 0 and "a wade is running" or "a fight is on" end
    for _ = 1, 50 do ataxiaNightly.tick() end
    expect(#rows).toBe(20)
    expect(rows[20]).toContain("(the last row of today)")
    expect(rows[19]:find("last row", 1, true)).toBeNil()
    ataxiaNightly.dateFn = function() return { year = 2026, month = 12, day = 21, wday = 2, hour = 5 } end
    ataxiaNightly.tick()
    expect(#rows).toBe(21)
  end)
  it("an error in the look is a reason too", function()
    look()
    ataxiaNightly.gate = function() error("boom") end
    ataxiaNightly.tick(); ataxiaNightly.tick()
    expect(#rows).toBe(1)
    expect(rows[1]).toContain("boom")
  end)
end)

describe("nightly refresh: what is due", function()
  it("the classleads are due each day, the sweep on its weekday", function()
    fresh(FRIDAY)
    local _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")                               -- no sweep ever: overdue
    ataxiaNightly.cfg().lastSweepDate = "2026-12-14"
    _, kind = ataxiaNightly.gate()
    expect(kind).toBe("classleads")                         -- 4 days ago, not its weekday
    ataxiaNightly.cfg().lastDate = "2026-12-18"
    reasonIs("today's run is done")
  end)
  it("the sweep day starts a full run and a done sweep does not repeat", function()
    fresh(SUNDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-13"
    local _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")
    ataxiaNightly.cfg().lastSweepDate = "2026-12-20"; ataxiaNightly.cfg().lastDate = "2026-12-20"
    reasonIs("today's run is done")
  end)
  it("a sweep more than 7 days old is due on any day, one that was stopped is due the next day", function()
    fresh(FRIDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-10"
    local _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")
    ataxiaNightly.cfg().lastSweepDate = "2026-12-17"
    _, kind = ataxiaNightly.gate()
    expect(kind).toBe("classleads")
    ataxiaNightly.cfg().sweepRetry = true
    _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")
  end)
  it("a set weekday moves the sweep", function()
    fresh(FRIDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-17"
    ataxiaNightly.cfg().weekday = 6
    local _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")
  end)
end)

describe("nightly refresh: the gate", function()
  it("opens when every condition holds", function()
    fresh()
    expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("before the set hour blocks it; the hour and later do not", function()
    fresh(nil, 4); reasonIs("before the set hour")
    fresh(nil, 5); expect(ataxiaNightly.gate()).toBeNil()
    fresh(nil, 14); expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("no character (not logged in) blocks it, and so does a link marked down", function()
    fresh(); gmcp = {}
    reasonIs("not connected")
    fresh(); ataxiaPrioSets.offline = true
    reasonIs("not connected")
  end)
  it("under 20 minutes since the last send of the player's blocks it, and 20 does not", function()
    fresh()
    now = now - 6 * 60
    ataxiaNightly.onSend("sysDataSendRequest", "look")
    now = now + 19 * 60
    reasonIs("not idle")
    now = now + 60
    expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("an unmarked script send resets the idle clock (an alias of the player's reaches send), a marked automatic one does not", function()
    fresh()
    ataxiaTemp.sendMark = "bard compose timer"
    send("queue addclear free remove lyre")
    ataxiaTemp.sendMark = nil
    expect(ataxiaNightly.gate()).toBeNil()                         -- the Bard timer's send: still idle
    send("curing predict asthma")                                  -- an unknown script send: the player
    reasonIs("not idle")
  end)
  it("an unknown mark counts as the player", function()
    fresh()
    ataxiaTemp.sendMark = "something else"
    send("look")
    ataxiaTemp.sendMark = nil
    reasonIs("not idle")
  end)
  it("a reload is not idle: the load stamps now", function()
    fresh(); now = 1000000
    ataxiaNightly.arm()
    reasonIs("not idle")
  end)
  it("a wade blocks it (the basher's flag, a guessed exit, a wade recording) and run.active alone does not", function()
    fresh(); ataxiaBasher.inMnemosyne = true
    reasonIs("wade")
    fresh(); ataxiaTemp.mnemLeaveGuess = 5
    reasonIs("wade")
    fresh(); ataxiaTemp.wadeRec = {}
    reasonIs("wade")
    fresh(); ataxia.mnemosyne = { run = { active = true } }      -- a run flag that outlived the tower is not a wade
    expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("a fight blocks it (recording, damage dealt, damage TAKEN, a paladin), and an old hit does not", function()
    fresh(); ataxiaTemp.fightlog = {}
    reasonIs("fight")
    fresh(); bashStats.lastDamageAt = now - 30
    reasonIs("fight")
    fresh(); bashStats.lastIncomingAt = now - 30
    reasonIs("fight")
    fresh(); ataxiaTemp.fightingPaladinAt = now - 30
    reasonIs("fight")
    fresh(); bashStats.lastDamageAt = now - 600; bashStats.lastIncomingAt = now - 600
    expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("the curing idle check blocks it: an attacker class (the real ataxia/010), an affliction, the bash set", function()
    fresh(); classDetect.state.attackerClass = "Infernal"
    reasonIs("not idle for curing")
    reasonIs("Infernal")
    fresh(); ataxia.afflictions.asthma = true
    reasonIs("afflicted: asthma")
    fresh(); classDetect.state.combatTimeout = 5
    reasonIs("combat timer")
  end)
  it("it refuses when the curing idle check is not loaded (no narrower copy)", function()
    fresh(); ataxia_curingSyncIdle = nil
    reasonIs("not loaded")
  end)
  it("the basher on blocks it", function()
    fresh(); ataxiaBasher.enabled = true
    reasonIs("not idle for curing")
    reasonIs("basher")
  end)
  it("a capture already running blocks it", function()
    fresh(); ataxiaTemp.kbcap = { running = true, queue = {}, i = 0 }
    reasonIs("capture is running")
  end)
end)

describe("nightly refresh: player or automatic", function()
  local function aliasBody() send("t foo") end                     -- what the 259 alias files do: the typed text is never sent, the alias calls send
  it("during a run a send from an alias body stops it (Mudlet sends the alias's send, not the typed text)", function()
    fresh(); ataxiaNightly.run()
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    aliasBody()
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("t foo")
  end)
  it("the capture's own sends carry the mark and neither stop the run nor reset the idle clock; the mark is gone after", function()
    fresh()
    local before = ataxiaTemp.nightly.lastSend
    ataxiaNightly.run()
    expect(sent[1]).toBe("classlead list")
    expect(marks[1]).toBe("kbcapture")
    answer({ "Skill       Amt" })
    expect(sent[2]).toBe("classlead show 520")
    expect(marks[2]).toBe("kbcapture")
    expect(ataxiaTemp.sendMark).toBeNil()
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    expect(ataxiaTemp.nightly.lastSend).toBe(before)
    ataxiaKB.onLine("[Type MORE if you wish to continue reading]", false)
    expect(sent[#sent]).toBe("more")
    expect(marks[#marks]).toBe("kbcapture")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
  end)
  it("the Bard compose timer's send (the real timer file) neither stops a run nor resets the idle clock", function()
    fresh(); ataxiaNightly.run()
    gmcp.Char.Status = { class = "Bard" }
    ataxiaBasher_bardCompose = function() send("queue addclear free remove lyre") end
    local before, n = ataxiaTemp.nightly.lastSend, #sent
    dofile(BARD_TIMER)
    expect(#sent).toBe(n) -- the basher is off: no song (2026-12-24)
    ataxiaBasher.enabled = true
    dofile(BARD_TIMER)
    ataxiaBasher.enabled = false
    expect(sent[#sent]).toBe("queue addclear free remove lyre")
    expect(marks[#marks]).toBe("bard compose timer")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    expect(ataxiaTemp.nightly.lastSend).toBe(before)
    expect(ataxiaTemp.sendMark).toBeNil()
    ataxiaBasher_bardCompose = nil
  end)
  it("the Bard timer clears its mark when the compose fails, and passes the error on", function()
    fresh()
    gmcp.Char.Status = { class = "Bard" }
    ataxiaBasher_bardCompose = function() error("boom") end
    ataxiaBasher.enabled = true
    local ok, err = pcall(dofile, BARD_TIMER)
    ataxiaBasher.enabled = false
    expect(ok).toBeFalse()
    expect(tostring(err)).toContain("boom")
    expect(ataxiaTemp.sendMark).toBeNil()
    ataxiaBasher_bardCompose = nil
  end)
  it("the Battlefury perceive timer's send is marked, and a missing target does not leave the mark set", function()
    fresh()
    target = "Grulk"
    dofile(BF_TIMER)
    expect(sent[#sent]).toBe("battlefury perceive Grulk")
    expect(marks[#marks]).toBe("battlefury perceive timer")
    target = nil
    expect(pcall(dofile, BF_TIMER)).toBeFalse()
    expect(ataxiaTemp.sendMark).toBeNil()
  end)
  it("ataxia_sendMarked sets the mark around the send, passes the answer on and clears the mark also after an error", function()
    fresh()
    local seen
    send = function(c) seen = ataxiaTemp.sendMark; return "answer" end
    expect(ataxia_sendMarked("horn of plenty", "eat 1", false)).toBe("answer")
    expect(seen).toBe("horn of plenty")
    expect(ataxiaTemp.sendMark).toBeNil()
    send = function() error("down", 0) end
    local ok, err = pcall(ataxia_sendMarked, "horn of plenty", "eat 1")
    expect(ok).toBeFalse(); expect(err).toBe("down")
    expect(ataxiaTemp.sendMark).toBeNil()
  end)
  it("the horn's GET and EAT and the corpse EAT are sent through the marked helper (the real file), and the helper marks", function()
    fresh()
    local f = io.open(HORN_FILE, "rb"); local text = f:read("*a"); f:close()
    local _, n = text:gsub("hornAutoSend%(", "")
    expect(n).toBe(5)                                               -- the definition and the four sites
    expect(text:find('send%("eat " %.%.') == nil).toBeTrue()
    expect(text:find('send%("get " %.%. id') == nil).toBeTrue()
    dofile(HORN_FILE)
    ataxiaNightly.run()
    hornAutoSend("eat 12345")
    expect(sent[#sent]).toBe("eat 12345")
    expect(marks[#marks]).toBe("horn of plenty")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()                    -- a hunger line during the run does not stop it
  end)
  it("the NDB honours are sent through the marked helper (the real file), and the helper marks", function()
    fresh()
    local f = io.open(NDB_FILE, "rb"); local text = f:read("*a"); f:close()
    local _, n = text:gsub("ataxiaNDB_autoSend%(", "")
    expect(n).toBe(3)
    expect(text:find('send%("honours') == nil).toBeTrue()
    ataxiaNDB = ataxiaNDB or {}
    dofile(NDB_FILE)
    ataxiaNightly.run()
    ataxiaNDB_autoSend("honours Penwize")
    expect(sent[#sent]).toBe("honours Penwize")
    expect(marks[#marks]).toBe("ndb honours")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
  end)
  it("every known automatic sender is a mark with a file, and the capture's mark is not among them", function()
    fresh()
    for mark, file in pairs(ataxiaNightly.AUTOMATIC) do
      expect(type(file)).toBe("string")
      expect(mark ~= ataxiaNightly.OWN_MARK).toBeTrue()
    end
    expect(ataxiaNightly.AUTOMATIC["bard compose timer"]).toContain("004_Bard_Performance")
    expect(ataxiaNightly.AUTOMATIC["ndb honours"]).toContain("ataxiaNDB_Success")
    expect(ataxiaNightly.AUTOMATIC["horn of plenty"]).toContain("022_Horn_Of_Plenty")
  end)
  it("the send wrapper of 031 hands the answer and the error text of a send on unchanged", function()
    fresh()
    ataxia_rawSend = function() return "r1", "r2" end
    local a, b = send("look")
    expect(a).toBe("r1"); expect(b).toBe("r2")
    ataxia_rawSend = function() error("boom text", 0) end
    local ok, err = pcall(send, "look")
    expect(ok).toBeFalse()
    expect(err).toBe("boom text")
  end)
end)

describe("nightly refresh: the run", function()
  it("starts the capture, says so once, quietly, and records the dates before the first answer", function()
    fresh()
    local started = ataxiaNightly.run()
    expect(started).toBeTrue()
    expect(ataxiaNightly.cfg().lastDate).toBe("2026-12-20")
    expect(ataxiaNightly.cfg().lastSweepDate).toBe("2026-12-20")
    expect(sent[1]).toBe("classlead list")
    expect(#said).toBe(1)
    expect(said[1]).toContain("weekly")
    expect(said[1]).toContain("Any send that is not its own stops it")
    expect(#echoed).toBe(0)
    local again, reason = ataxiaNightly.run()
    expect(again).toBeFalse()
    expect(reason).toContain("today's run is done")
  end)
  it("a classlead-only day asks no ABADMIN id, a sweep day asks all of them", function()
    fresh(FRIDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-17"
    local c = ataxiaNightly.commands("classleads")
    expect(c[1]).toBe("classlead list")
    expect(#c).toBe(521)
    expect(c[2]).toBe("classlead show 520")
    expect(c[#c]).toBe("classlead show 1")
    local f = ataxiaNightly.commands("full")
    expect(f[522]).toBe("abadmin show 1")
    expect(f[#f]).toBe("abadmin show 4000")
    ataxiaNightly.run()
    expect(said[1]).toContain("nightly")
    expect(ataxiaTemp.kbcap.abilityRun).toBeFalse()
    expect(ataxiaNightly.cfg().lastSweepDate).toBe("2026-12-17")  -- not a sweep: unchanged
  end)
  it("makes no echo in the main window while it runs: no progress line either", function()
    fresh(FRIDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-17"
    ataxiaNightly.run()
    for _ = 1, 45 do answer({ "Report #1" }) end
    expect(#echoed).toBe(0)
    expect(#said).toBe(1)
  end)
  it("a command list that cannot be made leaves nothing running and no date set", function()
    fresh()
    ataxiaNightly.commands = function() error("no list") end
    local started, why = ataxiaNightly.run()
    expect(started).toBeFalse()
    expect(why).toContain("no command list")
    expect(ataxiaTemp.nightly.running).toBeNil()
    expect(ataxiaNightly.cfg().lastDate).toBeNil()
  end)
  it("learns the highest report number from the answers", function()
    fresh()
    ataxiaNightly.onAnswer("classlead show 501", { "Report #501", "Submitted by: x" })
    expect(ataxiaNightly.cfg().classleadTop).toBe(501)
    ataxiaNightly.onAnswer("classlead show 510", { "That is not the numeric ID of a valid classlead report." })
    expect(ataxiaNightly.cfg().classleadTop).toBe(501)
  end)
  it("a sweep that runs out of ids is DONE, not stopped (300 answers with no record)", function()
    fresh()
    ataxiaTemp.nightly.running = true
    ataxiaTemp.nightly.kind = "full"
    ataxiaKB.start(ataxiaKB.abilityCommands(1, 320), { abilityRun = true, quiet = true, onAnswer = ataxiaNightly.onAnswer, onDone = ataxiaNightly.onDone })
    for _ = 1, 300 do answer({ "No such record." }) end
    expect(ataxiaTemp.nightly.running).toBeFalse()
    expect(ataxiaTemp.nightly.lastResult).toBe("done")
    expect(said[#said]).toContain("REFRESH DONE")
    expect(ataxiaNightly.cfg().sweepRetry == true).toBeFalse()
  end)
  it("kbcapture stop is a STOP and marks the sweep for another try", function()
    fresh()
    ataxiaNightly.run()
    ataxiaKB.stop()
    answer({ "Skill       Amt" })
    expect(ataxiaTemp.nightly.lastResult).toBe("stopped")
    expect(ataxiaNightly.cfg().sweepRetry).toBeTrue()
  end)
end)

describe("nightly refresh: it stops while it runs", function()
  local function stopsWith(setup, text)
    fresh(); ataxiaNightly.run()
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    setup()
    expect(fireTimer(60)).toBeTrue()                               -- the minute tick
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    answer({ "Skill       Amt" })
    expect(said[#said]).toContain("REFRESH STOPPED")
    expect(said[#said]).toContain(text)
    expect(ataxiaNightly.cfg().sweepRetry).toBeTrue()
  end
  it("a fight", function() stopsWith(function() bashStats.lastIncomingAt = now end, "a fight began") end)
  it("a wade", function() stopsWith(function() ataxiaBasher.inMnemosyne = true end, "a wade began") end)
  it("the basher turned on", function() stopsWith(function() ataxiaBasher.enabled = true end, "basher") end)
  it("the link marked down", function() stopsWith(function() ataxiaPrioSets.offline = true end, "link is down") end)
  it("the character gone", function() stopsWith(function() gmcp = {} end, "not logged in") end)
  it("a disconnect, a reconnect and a login", function()
    for _, ev in ipairs({ "sysDisconnectionEvent", "sysConnectionEvent", "logged in" }) do
      fresh(); ataxiaNightly.run()
      local registered = false
      for _, h in ipairs(mock.named_handlers[ev] or {}) do if h == ataxiaNightly.onLink then registered = true end end
      expect(registered).toBeTrue()                                 -- the real handler is on the event ...
      ataxiaNightly.onLink(ev)                                      -- ... and this is what Mudlet calls
      expect(ataxiaTemp.kbcap.stopping).toBeTrue()
      expect(ataxiaTemp.nightly.stopWhy).toContain(ev)
    end
  end)
  it("an answer that sees a fight stops it too (no wait for the tick)", function()
    fresh(); ataxiaNightly.run()
    bashStats.lastDamageAt = now
    ataxiaNightly.onAnswer("classlead list", {}, false)
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
  end)
  it("two answers in a row that timed out stop it; one does not, and a good answer resets the count", function()
    fresh(); ataxiaNightly.run()
    ataxiaNightly.onAnswer("classlead list", {}, true)
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onAnswer("abadmin show 2", { "No such record." }, false)
    ataxiaNightly.onAnswer("abadmin show 3", {}, true)
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onAnswer("abadmin show 4", {}, true)
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("timed out")
  end)
  it("timeouts of `classlead show` (a number that does not exist) are misses, not a lost link", function()
    fresh(); ataxiaNightly.run()
    for n = 501, 510 do ataxiaNightly.onAnswer("classlead show " .. n, {}, true) end
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onAnswer("classlead show 511", { "That is not the numeric ID of a valid classlead report." }, false)
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onAnswer("abadmin show 1", {}, true)             -- one timeout of a command that always answers: not yet
    ataxiaNightly.onAnswer("classlead show 512", {}, true)         -- and a classlead miss between them neither counts nor resets
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onAnswer("abadmin show 2", {}, true)
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
  end)
  it("a command with the capture's mark is ignored; the same text without the mark is not", function()
    fresh(); ataxiaNightly.run()
    ataxiaTemp.sendMark = "kbcapture"
    ataxiaNightly.onSend("sysDataSendRequest", "look")
    ataxiaTemp.sendMark = nil
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    ataxiaNightly.onSend("sysDataSendRequest", "look")
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
  end)
  it("the first reason to stop is the one that is told", function()
    fresh(); ataxiaNightly.run()
    ataxiaNightly.stop("first")
    ataxiaNightly.stop("second")
    expect(ataxiaTemp.nightly.stopWhy).toBe("first")
  end)
  it("a full sweep is marked for a retry at its START and only a run that ends done clears the mark", function()
    fresh()
    ataxiaNightly.run()
    expect(ataxiaNightly.cfg().sweepRetry).toBeTrue()
    ataxiaTemp.nightly.running = true
    ataxiaKB.stop()
    ataxiaTemp.kbcap.running = false
    ataxiaNightly.onDone(false, { done = 5 })
    expect(ataxiaNightly.cfg().sweepRetry).toBeFalse()
  end)
  it("a crash mid-sweep (the session state is gone) leaves the sweep due the next day", function()
    fresh()
    ataxiaNightly.run()
    ataxiaTemp.nightly, ataxiaTemp.kbcap = nil, nil                 -- the client died: only the saved setting is left
    ataxiaNightly.dateFn = function() return { year = 2026, month = 12, day = 21, wday = 2, hour = 5 } end
    now = now + 86400
    ataxiaTemp.nightly = { lastSend = now - 3600 }
    local kind = ataxiaNightly.due()
    expect(kind).toBe("full")
  end)
  it("a send that is not the capture's stops it: the text of any command, a speedwalk or a key", function()
    fresh(); ataxiaNightly.run()
    send("curing predict asthma")                                  -- an unmarked script send is the player's until a known sender marks itself
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("curing predict")
  end)
  it("levi refresh nightly off stops a running capture", function()
    fresh(); ataxiaNightly.run()
    matches = { "levi refresh nightly off", "off" }; dofile(ALIAS)
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("turned it off")
  end)
  it("the curing idle check failing during the run stops it (a curse with no damage line)", function()
    fresh(); ataxiaNightly.run()
    ataxia.afflictions.asthma = true
    expect(fireTimer(60)).toBeTrue()
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("afflicted: asthma")
  end)
  it("a kbcapture that raised after it began is stopped too: no capture runs on after REFRESH FAILED", function()
    fresh()
    local stopped = 0
    ataxiaKB.start = function() ataxiaTemp.kbcap = { running = true }; error("late fault") end
    ataxiaKB.stop = function() stopped = stopped + 1 end
    ataxiaNightly.run()
    expect(stopped).toBe(1)
    expect(said[#said]).toContain("REFRESH FAILED")
    fresh()
    stopped = 0
    ataxiaKB.start = function() error("early fault") end              -- nothing began: nothing to stop
    ataxiaKB.stop = function() stopped = stopped + 1 end
    ataxiaNightly.run()
    expect(stopped).toBe(0)
  end)
  it("a kbcapture that throws at start leaves nothing running, and the tick survives it", function()
    fresh()
    ataxiaKB.start = function() error("no start") end
    local started, why = ataxiaNightly.run()
    expect(started).toBeFalse()
    expect(why).toContain("failed to start")
    expect(ataxiaTemp.nightly.running).toBeFalse()
    expect(said[#said]).toContain("REFRESH FAILED")
    ataxiaNightly.cfg().lastDate = nil
    ataxiaNightly.tick()                                           -- the pcall of the tick: no error out
    expect(ataxiaTemp.nightly.running).toBeFalse()
  end)
  it("a stopped run says so, waits for the next idle time, and is due again the next day", function()
    fresh(); ataxiaNightly.run()
    ataxiaNightly.onSend("sysDataSendRequest", "north")
    answer({ "Skill       Amt" })
    expect(ataxiaTemp.nightly.running).toBeFalse()
    expect(ataxiaTemp.nightly.lastResult).toBe("stopped")
    expect(said[#said]).toContain("It goes on here after 20 idle minutes (start 1 of 3 today is done)")
    reasonIs("the run was stopped 0 min ago")
    ataxiaNightly.dateFn = function() return { year = 2026, month = 12, day = 21, wday = 2, hour = 5 } end
    now = now + 86400
    local _, kind = ataxiaNightly.gate()
    expect(kind).toBe("full")
  end)
  it("the tick looks at the gate and arms the next look first", function()
    fresh()
    local n = #timers
    ataxiaNightly.tick()
    expect(timers[n + 1].d).toBe(60)
    expect(ataxiaTemp.nightly.lastReason).toContain("started")
  end)
  it("a refused tick keeps its reason", function()
    fresh(); ataxiaBasher.enabled = true
    ataxiaNightly.tick()
    expect(ataxiaTemp.nightly.lastReason).toContain("basher")
  end)
end)

-- OURS, 2026-12-22: the run asked 1 to 104, was stopped by our own `get gold`, and did not run again that day.
describe("nightly refresh: the order, the memory of the statuses and the run that goes on (v4.7.847)", function()
  local function shows(from, to)
    local out = {}
    for i = from, to do out[#out + 1] = sent[i] and sent[i]:match("%d+$") or "nil" end
    return table.concat(out, " ")
  end
  local function report(n, status)
    return { "Report #" .. n, "-----", "Submitted by: Anonymous      Status      : " .. status, "Skill       : Subterfuge     Ability     : Evade" }
  end
  -- Answer the question that was just asked with a report of this status.
  local function answerShow(status) answer(report(ataxiaTemp.kbcap.cmd:match("%d+$"), status)) end
  local function friday() fresh(FRIDAY); ataxiaNightly.cfg().lastSweepDate = "2026-12-17" end

  it("the starting list is the 52 Submitted reports of kb/raw/classleads/reports", function()
    fresh()
    expect(#ataxiaNightly.OPEN_START).toBe(52)
    for _, n in ipairs(ataxiaNightly.OPEN_START) do
      local f = assert(io.open("kb/raw/classleads/reports/" .. n .. ".txt", "r"))
      local text = f:read("*a"); f:close()
      expect(text:find("Status      : Submitted", 1, true) ~= nil).toBeTrue()
    end
  end)
  it("asks the new numbers and the open reports first, newest first, then the rest, each once", function()
    friday(); ataxiaNightly.run()
    answer({ "Skill       Amt" })
    for _ = 1, 73 do answer({ "Report #0" }) end
    expect(shows(2, 4)).toBe("520 519 518")
    expect(shows(21, 24)).toBe("501 499 497 494")
    expect(shows(72, 75)).toBe("199 132 500 498")               -- 1 list + 20 new + 52 open, then the rest
    local seen, n = {}, 0
    for _, v in ipairs(ataxiaNightly.classleadOrder()) do if not seen[v] then seen[v] = true; n = n + 1 end end
    expect(n).toBe(520)
  end)
  it("an answer moves its report: a decided one goes to the rest, an approved one before it, a draft to the front", function()
    friday(); ataxiaNightly.run()
    answer({ "Skill       Amt" })
    while sent[#sent] ~= "classlead show 499" do answerShow("Submitted") end
    answerShow("Finalised                Archived")            -- 499
    answerShow("Approved in Principle")                        -- 497
    answerShow("Rejected")                                     -- 494
    local st = ataxia.settings.nightlyRefresh.status
    expect(st["499"]).toBe("Finalised")
    expect(st["497"]).toBe("Approved in Principle")
    expect(st["520"]).toBe("Submitted")
    ataxiaNightly.onAnswer("classlead show 5", report(5, "Unsubmitted"))
    local at = {}
    for i, n in ipairs(ataxiaNightly.classleadOrder()) do at[n] = i end
    expect(at[490] < at[132]).toBeTrue()
    expect(at[132] < at[5]).toBeTrue()                         -- the oldest open one is still before the approved one
    expect(at[5] < at[497]).toBeTrue()
    expect(at[497] < at[499]).toBeTrue()
    expect(at[499] < at[494]).toBeTrue()
  end)
  local GOLD = "src_new/triggers/levi_ataxia/for_levi/leviticus/009_GET_GOLD.lua"
  it("our own gold pickup neither stops the run nor resets the idle clock: the spill trigger and the queued one", function()
    local OWN = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/038_Own_Items.lua"
    fresh(FRIDAY)
    dofile(OWN)
    ataxia_isMaintainer = function() return false end
    ataxiaNightly.run()
    local before = ataxiaTemp.nightly.lastSend
    line = "A small pile of sovereigns spills from the corpse."
    dofile(GOLD)
    expect(sent[#sent]).toContain("get gold")
    expect(marks[#marks]).toBe("gold pickup")
    expect(ataxia_queueGold("get gold")).toBeTrue()
    expect(sent[#sent]).toBe("queue add eqbal get gold")
    expect(marks[#marks]).toBe("gold pickup")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
    expect(ataxiaTemp.nightly.lastSend).toBe(before)
    send("get gold")                                           -- typed: the player
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
  end)

  -- Stop the running capture as a player's command does, let the current answer come, and idle for the time given.
  local function stopAndIdle(minutes)
    send("north")
    answerShow("Submitted")
    expect(ataxiaTemp.nightly.running).toBeFalse()
    now = now + minutes * 60
  end
  it("a stopped run goes on at the next question after 20 idle minutes, and not before", function()
    friday(); ataxiaNightly.run()
    answer({ "Skill       Amt" })
    for _ = 1, 5 do answerShow("Submitted") end
    expect(sent[#sent]).toBe("classlead show 515")
    stopAndIdle(19)
    ataxiaNightly.tick()
    expect(ataxiaTemp.nightly.running).toBeFalse()
    now = now + 60
    ataxiaNightly.tick()
    expect(ataxiaTemp.nightly.running).toBeTrue()
    expect(sent[#sent]).toBe("classlead show 514")             -- 515 was answered; no second list
    expect(said[#said]).toContain("goes on where it stopped (514 questions left, start 2 of 3 today")
  end)
  it("a stop that no send caused waits for the idle time too", function()
    friday(); ataxiaNightly.run()
    ataxiaTemp.wadeRec = {}
    answer({ "Skill       Amt" })
    ataxiaTemp.wadeRec = nil
    reasonIs("the run was stopped 0 min ago")
    now = now + 1200
    expect(ataxiaNightly.gate()).toBeNil()
  end)
  it("three starts a day, then the next day begins anew", function()
    friday(); ataxiaNightly.run()
    answer({ "Skill       Amt" })
    stopAndIdle(20)
    expect(ataxiaNightly.run()).toBeTrue(); stopAndIdle(20)
    expect(ataxiaNightly.run()).toBeTrue(); stopAndIdle(20)
    expect(said[#said]).toContain("Not tried again today")
    reasonIs("no more starts today")
    ataxiaNightly.dateFn = function() return { year = 2026, month = 12, day = 19, wday = 7, hour = 5 } end
    expect(ataxiaNightly.run()).toBeTrue()
    expect(sent[#sent]).toBe("classlead list")
    expect(ataxia.settings.nightlyRefresh.starts).toBe(1)
  end)
  it("a run that ended done is not started again", function()
    friday()
    ataxiaNightly.cfg().classleadTop = 1; ataxiaNightly.CLASSLEAD_AHEAD = 1
    ataxiaNightly.run()
    answer({ "Skill       Amt" }); stopAndIdle(20)
    expect(ataxiaNightly.run()).toBeTrue()
    expect(sent[#sent]).toBe("classlead show 1")
    answerShow("Submitted")
    expect(said[#said]).toContain("REFRESH DONE")
    now = now + 7200
    reasonIs("today's run is done")
    expect(ataxia.settings.nightlyRefresh.left).toBeNil()
  end)
  it("the sweep goes on at its next id, also on the next day, and the last line names the day of its first part", function()
    fresh()
    ataxiaNightly.classleadOrder = function() return { 7 } end
    ataxiaKB.ABILITY_LAST = 5
    ataxiaNightly.run()
    answer({ "Skill       Amt" }); answerShow("Submitted")
    answer({ "Ability: X (Record #1)" })
    expect(sent[#sent]).toBe("abadmin show 2")
    send("north"); answer({ "Ability: X (Record #2)" })
    ataxiaNightly.dateFn = function() return { year = 2026, month = 12, day = 21, wday = 2, hour = 5 } end
    now = now + 86400
    ataxiaTemp.nightly = { lastSend = now - 3600 }             -- a new session: only the saved setting is left
    expect(ataxiaNightly.run()).toBeTrue()
    answer({ "Skill       Amt" })
    expect(sent[#sent]).toBe("classlead show 7")
    answerShow("Submitted")
    expect(sent[#sent]).toBe("abadmin show 3")
    for i = 3, 5 do answer({ "Ability: X (Record #" .. i .. ")" }) end
    expect(said[#said]).toContain("REFRESH DONE")
    expect(said[#said]).toContain("The first part of this sweep is of 2026-12-20")
  end)
  it("a sweep that was stopped more than 7 days ago starts at its first id", function()
    fresh()
    ataxia.settings.nightlyRefresh.left = { date = "2026-12-13", began = "2026-12-13", kind = "full", abadmin = 900, shows = "" }
    expect(ataxiaNightly.sweepFrom()).toBe(900)
    ataxia.settings.nightlyRefresh.left.began = "2026-12-12"
    expect(ataxiaNightly.sweepFrom()).toBe(1)
  end)
  it("answers that timed out before the stop are asked again (the link may have been gone)", function()
    friday()
    ataxiaNightly.classleadOrder = function() return { 3, 2, 1 } end
    ataxiaNightly.run()
    answer({ "Skill       Amt" }); answerShow("Submitted")      -- the list and 3
    expect(sent[#sent]).toBe("classlead show 2")
    ataxiaPrioSets.offline = true
    expect(fireTimer(ataxiaKB.CAPTURE_TIMEOUT)).toBeTrue()
    fireTimer(ataxiaKB.GAP)
    expect(ataxiaTemp.nightly.running).toBeFalse()
    ataxiaPrioSets.offline = nil
    now = now + 1200
    expect(ataxiaNightly.run()).toBeTrue()
    expect(sent[#sent]).toBe("classlead show 2")
  end)
  it("kbcapture stop and levi refresh nightly off are the player's word: not today again", function()
    friday(); ataxiaNightly.run()
    ataxiaKB.stop(); answer({ "Skill       Amt" })
    expect(said[#said]).toContain("Not tried again today")
    now = now + 7200
    reasonIs("no more starts today")
    friday(); ataxiaNightly.run()
    ataxiaNightly.command("off"); answer({ "Skill       Amt" })
    expect(said[#said]).toContain("Not tried again today")
    reasonIs("switch is off")
  end)
  it("what is saved is plain: strings, numbers and booleans, with string keys", function()
    friday(); ataxiaNightly.run()
    answer({ "Skill       Amt" }); answerShow("Submitted"); stopAndIdle(1)
    local c = ataxia.settings.nightlyRefresh
    for _, t in ipairs({ c, c.left, c.status }) do
      for k, v in pairs(t) do
        expect(type(k)).toBe("string")
        expect(type(v) == "string" or type(v) == "number" or type(v) == "boolean" or v == c.left or v == c.status).toBeTrue()
      end
    end
  end)
end)

describe("nightly refresh: levi refresh nightly", function()
  local function cmd(arg) matches = { "levi refresh nightly " .. (arg or ""), arg }; dofile(ALIAS) end
  it("on, off, hour, weekday and status", function()
    fresh()
    cmd("off"); expect(ataxiaNightly.cfg().enabled).toBeFalse()
    cmd("on"); expect(ataxiaNightly.cfg().enabled).toBeTrue()
    cmd("hour 7"); expect(ataxiaNightly.cfg().hour).toBe(7)
    cmd("hour 99"); expect(ataxiaNightly.cfg().hour).toBe(7)
    cmd("weekday wed"); expect(ataxiaNightly.cfg().weekday).toBe(4)
    cmd("weekday funday"); expect(ataxiaNightly.cfg().weekday).toBe(4)
    cmd(nil); expect(said[#said]).toContain("7:00")
    expect(said[#said]).toContain("Wednesday")
  end)
  it("default returns to the per-character default", function()
    fresh(nil, nil, "Someone")
    cmd("on"); expect(ataxiaNightly.enabled()).toBeTrue()
    cmd("default")
    expect(ataxia.settings.nightlyRefresh.enabled).toBeNil()
    expect(ataxiaNightly.enabled()).toBeFalse()
    expect(said[#said]).toContain("default for this character")
  end)
  it("default stops a running capture when the default is off, and leaves it when the default is on", function()
    fresh(nil, nil, "Someone"); ataxiaNightly.cfg().enabled = true
    ataxiaNightly.run()
    cmd("default")
    expect(ataxiaTemp.kbcap.stopping).toBeTrue()
    expect(ataxiaTemp.nightly.stopWhy).toContain("default")
    fresh(nil, nil, "Leviticus"); ataxiaNightly.cfg().enabled = true
    ataxiaNightly.run()
    cmd("default")
    expect(ataxiaTemp.kbcap.stopping).toBeFalse()
  end)
  it("any other word gets the list of words", function()
    fresh()
    cmd("bogus words")
    expect(said[#said]).toContain("on | off | default | status")
    expect(ataxiaTemp.kbcap).toBeNil()
  end)
  it("a saved setting that is not a table is replaced by the defaults, with one echo", function()
    fresh(); ataxia.settings.nightlyRefresh = "broken"
    expect(ataxiaNightly.cfg().hour).toBe(5)
    expect(type(ataxia.settings.nightlyRefresh)).toBe("table")
    expect(#said).toBe(1)
    expect(said[1]).toContain("not a table")
    ataxia.settings.nightlyRefresh = 7
    ataxiaNightly.cfg()
    expect(#said).toBe(1)
  end)
  it("the defaults are 5 and Sunday", function()
    fresh()
    expect(ataxiaNightly.cfg().hour).toBe(5)
    expect(ataxiaNightly.cfg().weekday).toBe(1)
  end)
  it("a saved hour outside 0-23 falls back to 5", function()
    fresh(); ataxia.settings.nightlyRefresh.hour = 99
    expect(ataxiaNightly.cfg().hour).toBe(5)
  end)
end)
end)

os.remove(FILE)
os.date = realOsDate
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
