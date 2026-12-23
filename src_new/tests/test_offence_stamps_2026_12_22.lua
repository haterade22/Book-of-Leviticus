-- test_offence_stamps_2026_12_22.lua -- a one-shot ability counts when it RAN, not when its round was built.
--
-- FLAMEFIST (Blademaster quad), BATTLEFURY OVERWHELM and its BRAIN, the rune priority (Two Handed, Dual Blunt), ENGAGE (four
-- senders) and FASHION DOLL (Shaman) were marked at the build or at the send. A second press replaces a waiting round, and a
-- lock break or an absent target sends nothing: the ability was marked and never went out. The marks end in
-- ataxia/015 (ataxiaRoundMark) now. RELAPSE's skip counts after the game's relapse line only.
-- The REAL scripts, the real send wrapper and round delivery (ataxia/003, misc_scripts/031) and the real trigger bodies run
-- here. Every global that this file changes is restored at the end.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local tableContains = table.contains

local okFile, errFile = pcall(function()
local LEVI = "src_new/scripts/levi_ataxia/levi/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function body(p) return assert((loadstring or load)(read(p):match("%]%]%-%-\r?\n(.*)$"), "=" .. p)) end

table.contains = tableContains or function(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

local now = 1000
getEpoch = function() return now end
tempTimer, killTimer = function() return 1 end, function() end
cecho, decho, ataxiaEcho, deleteLine = function() end, function() end, function() end, function() end
queue_Scan, deleteFull = function() end, function() end
isTargeted = function(n) return type(n) == "string" and type(target) == "string" and n:lower() == target:lower() end
ataxiaBasher, ataxiaWhy, ataxiaLeave, reboundHold = { enabled = false }, nil, nil, nil
ataxia_silenceFilter, ataxia_proneShieldFilter, ataxia_cheeseShieldFilter = nil, nil, nil
ataxia_needLockBreak, ataxia_lockBreak, ataxia_canActive = nil, nil, nil
ataxia_bisectReady, ataxia_pairRound, ataxiaGroupLock, partyrelay, tdeliverance = nil, nil, nil, nil, nil
affConfigV3 = nil
haveAff = function(a) return tAffs[a] and true or false end
ataxia = { settings = {}, vitals = {}, afflictions = {}, playersHere = {} }
ataxiaTemp, tAffs, lb, tBals = {}, {}, {}, {}
gmcp = { Char = { Status = {}, Vitals = {} } }
target = "Grulk"

ataxia_sendWrapped, ataxia_rawSend = nil, nil
local wire = {}
local onVitals = {}
registerAnonymousEventHandler = function(event, fn) if event == "gmcp.Char.Vitals" then onVitals[#onVitals + 1] = fn end return #onVitals end
killAnonymousEventHandler = function() end
send = function(cmd) wire[#wire + 1] = cmd end
for _, f in ipairs({ "ataxia/ataxia/003_Queueing_Related.lua", "ataxia/misc_scripts/031_Traits.lua",
                     "ataxia/ataxia/015_Round_Marks.lua", "levi_scripts/dwc_runie/009_Runewarden_Group_Lock.lua", "levi_scripts/blademaster/005_CC_BM_Ice.lua",
                     "levi_scripts/dwb_runie/001_DWB_Runie_Logic.lua", "levi_scripts/dwc/001_Infernal_DWC_Vivisect.lua",
                     "levi_scripts/rw_2h/001_RW_2H_Logic.lua", "levi_scripts/shaman/028_Shaman_Offense.lua" }) do
  dofile(LEVI .. f)
end
combatQueue = function() return "" end
ataxia_bluntWeapons = function(w) return w .. "1", w .. "2" end

-- A line of the game through the trigger's own pattern, then its body.
local function line(file, text)
  matches = assert(TL.captures(TL.patterns(TRIG .. file), text), "no pattern of " .. file .. " reads: " .. text)
  body(TRIG .. file)()
end
-- The game's run line of `cmd` ("[System]: Running queued free command: LVFREE", kb/raw/logs/ours/2026-11-02_122916_Antoninus.log:1836).
local function ran(cmd, q)
  line("clean-up/001_Queue_Scanning.lua", "[System]: Running queued " .. (q or "free") .. " command: " .. cmd:upper())
end
local function engageLine(who) line("137_ENGAGED.lua", "You move in to engage " .. who .. ".") end
local function relapseLine(who)
  line("shaman/009_Relapse.lua", "You manipulate the paralysis affliction affecting " .. who .. ", altering it to relapse at a later time.")
end
local function vitals(bal, eq)
  gmcp.Char.Vitals = { bal = bal, eq = eq or "1" }
  ataxia.vitals.bal, ataxia.vitals.eq = bal == "1", (eq or "1") == "1"
  for _, fn in ipairs(onVitals) do fn("gmcp.Char.Vitals") end
end

-- `delivery`: "raw", or nil for the default (one alias).
local function fresh(class, delivery)
  now = now + 1000
  wire = {}
  target, engaged = "Grulk", false
  tAffs, ataxiaTemp = {}, {}
  tBals = { tree = true }
  ataxia.settings = { separator = ";", roundDelivery = delivery and { [class:lower()] = delivery } or nil }
  ataxia.vitals = { bal = true, eq = true, class = 0 }
  ataxia.afflictions, ataxia.playersHere = {}, { "Grulk", "Cid" }
  ataxia.retardation = nil
  ataxia_needLockBreak = nil
  gmcp = { Char = { Status = { class = class }, Vitals = { bal = "1", eq = "1" } } }
  ataxia_isClass = function(c) return c:lower() == class:lower() end
  lb = { Grulk = { hits = {} }, Cid = { hits = {} } }
end

-- What the last press delivered: the alias body, or the queue line's payload. nil: the press sent no round.
local function round(press)
  local n = #wire
  press()
  local line
  for i = n + 1, #wire do if wire[i]:find("^queue addclear") then line = wire[i] end end
  if not line then return nil end
  local payload = line:match("^queue %S+ %S+ (.+)$")
  local a = ataxiaTemp.roundSend and ataxiaTemp.roundSend.aliases[payload]
  return a and a.text or payload
end
local function has(s, part) return s ~= nil and s:find(part, 1, true) ~= nil end

-- ---------------------------------------------------------------------------------------------
local function quad(delivery)
  fresh("Blademaster", delivery)
  blademaster.fullReset()
  blademaster.state.mode = "quad"
  for _, limb in ipairs({ "left leg", "right leg", "left arm", "right arm" }) do lb.Grulk.hits[limb] = 95 end
  engaged = true
end
-- A press after vitals with balance up cleared attackInFlight (blademaster/005, its GMCP handler).
local function bm() return round(function() now = now + 0.5; blademaster.state.attackInFlight = false; blademaster.run() end) end

describe("offence stamps: FLAMEFIST (Blademaster quad)", function()
  -- Break-back: `blademaster.state.flamefistDone = true` back in buildComboQuadPrep: press 2 is an armslash.
  it("two presses before equilibrium is back: both are FLAMEFIST, and the run line ends it", function()
    quad()
    vitals("1", "0")
    expect(has(bm(), "flamefist Grulk")).toBeTrue()
    expect(bm()).toBeNil()                            -- the repeat rule: the same round waits in the queue (ataxia/003)
    now = now + 2                                     -- past its cap
    expect(has(bm(), "flamefist Grulk")).toBeTrue()
    expect(blademaster.state.flamefistDone).toBeFalse()
    ran("flamefist Grulk", "freestand")
    expect(blademaster.state.flamefistDone).toBeTrue()
    expect(has(bm(), "armslash Grulk")).toBeTrue()
  end)
  it("the run line of the round alias counts by its body, a run line of another command does not", function()
    quad(); engaged = false
    expect(bm()).toBe("flamefist Grulk/engage Grulk")
    ran("stand")
    expect(blademaster.state.flamefistDone).toBeFalse()
    ran("lvfreestand", "freestand")
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  it("nothing sent: the target is absent, or a lock break goes out", function()
    quad(); ataxia.playersHere = {}
    expect(bm()).toBeNil()
    vitals("0"); vitals("1")
    ataxia.playersHere = { "Grulk" }
    ataxia_needLockBreak, ataxia_canActive = function() return true end, function() return true end
    expect(bm()).toBeNil()
    ataxia_needLockBreak, ataxia_canActive = nil, nil
    expect(has(bm(), "flamefist Grulk")).toBeTrue()
  end)
  it("no run line at all: our balance going down ends it", function()
    quad()
    bm()
    vitals("0")
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  it("run lines are shown: one drop of balance with no run line of it is not enough, the second is", function()
    quad()
    ran("stand")
    bm(); vitals("0"); vitals("1")
    expect(blademaster.state.flamefistDone).toBeFalse()
    expect(has(bm(), "flamefist Grulk")).toBeTrue()
    vitals("0")
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  -- Break-back: the reset of `drops` in ataxiaRoundMark.ran removed.
  it("the balance that another command took is not the FLAMEFIST's", function()
    quad()
    ran("stand")
    for _ = 1, 3 do
      bm()
      ran("legslash Grulk left", "freestand")          -- a round typed by hand took our place and ran
      vitals("0"); vitals("1")
    end
    expect(blademaster.state.flamefistDone).toBeFalse()
    expect(has(bm(), "flamefist Grulk")).toBeTrue()
  end)
  it("no run line and no balance spent: it ends on a press after HELD_SECS, not on quick presses", function()
    quad()
    for _ = 1, 5 do bm() end
    expect(blademaster.state.flamefistDone).toBeFalse()
    now = now + 6
    bm()
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  it("raw delivery: behind the first command it went at once; as the first command it waits for its run line", function()
    quad("raw"); combatQueue = function() return "g gold;" end
    bm()
    combatQueue = function() return "" end
    expect(blademaster.state.flamefistDone).toBeTrue()
    quad("raw"); engaged = false                      -- two commands behind combatQueue's filler `stand` (ataxia/003 rawFilled)
    combatQueue = function() ataxiaTemp.rawFillerAt = now; return "" end
    bm()
    combatQueue = function() return "" end
    expect(wire[#wire]).toBe("queue addclear freestand stand;flamefist Grulk;engage Grulk")
    expect(blademaster.state.flamefistDone).toBeTrue()
    quad("raw")
    bm()
    expect(blademaster.state.flamefistDone).toBeFalse()
    ran("flamefist Grulk", "freestand")
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  -- Break-back: the `K.sent(serial, line)` of onTargetDefenceUp removed: the raze's balance counts as the FLAMEFIST's.
  it("the RAZE that replaces the waiting round takes the mark with it", function()
    quad()
    bm()
    blademaster.onTargetDefenceUp("shield")
    vitals("0")
    expect(blademaster.state.flamefistDone).toBeFalse()
  end)
  it("a run line for a target we left marks nothing", function()
    quad(); bm()
    target = "Cid"
    ran("flamefist Grulk", "freestand")
    expect(blademaster.state.flamefistDone).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------------------------
ataxia.getWeapon = function(slot) return ({ bastard = "bastard405364", warhammer = "warhammer109410" })[slot] end
local function twoHanded(delivery)
  fresh("Runewarden", delivery)
  ataxia.vitals.knight = "Two Handed"
  rw2h.state = { mode = "overwhelm", dmg = {}, lastTarget = "Grulk" }
  engaged, tAffs.prone = true, true
  ataxiaTemp.fractures = { skullfractures = 5, crackedribs = 0, wristfractures = 0, torntendons = 0 }
end
local function zz() return round(function() now = now + 0.5; rw2h.state.perceivedFor = target; rw2h.dispatch("solo") end) end

describe("offence stamps: OVERWHELM and BRAIN (Two Handed)", function()
  -- Break-back: the two stamps back at the send: the presses alternate OVERWHELM, BRAIN, OVERWHELM.
  it("presses during a wait keep the same command; each run line moves it one step", function()
    twoHanded(); vitals("1", "0")
    for _ = 1, 3 do now = now + 2; expect(has(zz(), "battlefury overwhelm Grulk")).toBeTrue() end
    ran("lvfree")
    for _ = 1, 3 do now = now + 2; expect(has(zz(), "brain Grulk")).toBeTrue() end
    ran("lvfree")
    expect(rw2h.state.overwhelmPrimed).toBeFalse()
    expect(has(zz(), "battlefury overwhelm Grulk")).toBeTrue()
  end)
  it("he stands up, and a minute passes: the preparation stays (record 2518 names no limit)", function()
    twoHanded(); zz(); ran("lvfree")
    tAffs.prone = nil
    now = now + 60
    zz()
    tAffs.prone = true
    expect(has(zz(), "brain Grulk")).toBeTrue()
  end)
  it("the target is absent: nothing is prepared", function()
    twoHanded(); ataxia.playersHere = {}
    expect(zz()).toBeNil()
    vitals("0")
    expect(rw2h.state.overwhelmPrimed).toBeNil()
  end)
  it("no run line at all: the balance it costs ends each step", function()
    twoHanded(); zz(); vitals("0"); vitals("1")
    expect(has(zz(), "brain Grulk")).toBeTrue()
    vitals("0"); vitals("1")
    expect(has(zz(), "battlefury overwhelm Grulk")).toBeTrue()
  end)
  it("raw delivery: it went at once behind the wield, so the next press is BRAIN", function()
    twoHanded("raw"); zz()
    expect(has(zz(), "brain Grulk")).toBeTrue()
  end)
  -- Break-back: `and markUp()` dropped from ataxiaRoundMark.sent.
  it("raw delivery while a balance is down: the next addclearfull deletes the held tail, so nothing counts", function()
    twoHanded("raw"); vitals("1", "0"); zz()
    now = now + 2
    local again = zz()
    expect(has(again, "battlefury overwhelm Grulk")).toBeTrue()
    expect(has(again, "empower priority set")).toBeTrue()
    -- balance down: the manual key sends then too
    twoHanded("raw"); vitals("0")
    for _, limb in ipairs({ "rl", "ll" }) do
      expect(has(round(function() rw2h.manual(limb, "warhammer") end), "empower priority set")).toBeTrue()
    end
    twoHanded("raw")
    expect(has(round(function() rw2h.manual("rl", "warhammer") end), "empower priority set")).toBeTrue()
    expect(has(round(function() rw2h.manual("ll", "warhammer") end), "empower priority set")).toBeFalse()
  end)
  -- Break-back: `(a or not next(P.marks))` dropped from ataxiaRoundMark.ran: the EMPOWER's line ends the OVERWHELM's mark.
  it("the held tail runs at the recovery with a run line for each command: each counts", function()
    twoHanded("raw"); vitals("1", "0"); zz()
    expect(rw2h.state.overwhelmPrimed).toBeNil()
    ran("empower priority set " .. rw2h.config.empower)
    ran("battlefury overwhelm Grulk")
    expect(rw2h.state.overwhelmPrimed).toBeTrue()
    vitals("1", "1")
    local s = zz()
    expect(has(s, "brain Grulk")).toBeTrue()
    expect(has(s, "empower priority set")).toBeFalse()
  end)
  -- Break-back: the call of ataxiaRoundMark.held out of ataxia_roundHeld: a second FLAMEFIST is held behind the first.
  it("raw delivery with `queue addclear` off balance: it counts when the game says that it holds it", function()
    quad("raw"); vitals("1", "0"); combatQueue = function() return "g gold;" end
    bm()
    combatQueue = function() return "" end
    expect(wire[#wire]:find("^queue addclear freestand g gold;")).toBe(1)
    line("007_QUEQUE_COLOR_EQUILIBRIUM.lua", "g body was added to your equilibrium queue.")
    expect(blademaster.state.flamefistDone).toBeFalse()   -- the game holds about five: this one got no line, so it is lost
    line("007_QUEQUE_COLOR_EQUILIBRIUM.lua", "flamefist Grulk was added to your equilibrium queue.")
    expect(blademaster.state.flamefistDone).toBeTrue()
  end)
  -- Break-back: `P.keeps` out of ataxiaRoundMark.held.
  it("raw delivery with `queue addclearfull`: held is not enough, the next press deletes it", function()
    twoHanded("raw"); vitals("1", "0"); zz()
    line("007_QUEQUE_COLOR_EQUILIBRIUM.lua", "battlefury overwhelm Grulk was added to your equilibrium queue.")
    expect(rw2h.state.overwhelmPrimed).toBeNil()
  end)
  it("a denizen's number as the target gets no ENGAGE", function()
    twoHanded(); engaged, target = false, 12345
    expect(ataxiaRoundMark.engageDue()).toBeFalse()
    target = "Grulk"
    expect(ataxiaRoundMark.engageDue()).toBeTrue()
  end)
end)

-- ---------------------------------------------------------------------------------------------
local function dwb(delivery)
  fresh("Runewarden", delivery)
  ataxia.vitals.knight = "Dual Blunt"
  dwbRunie.state.lastEmpowerType, dwbRunie.state.empowerBuilt = nil, nil
end
local function dwbPress(kind)
  return round(function() now = now + 0.5; dwbRunie.sendAttack(dwbRunie.buildPrefix(kind or "flail") .. "doublewhirl Grulk") end)
end
local EMP = "empower priority set isaz wunjo sowulu"

describe("offence stamps: the rune priority", function()
  -- Break-back: lastEmpowerType set in dwbRunie.empower: press 2 has no EMPOWER.
  it("Dual Blunt: a replaced round carries it again, its run line ends it, another weapon needs it again", function()
    dwb()
    expect(has(dwbPress(), EMP)).toBeTrue()
    expect(has(dwbPress(), EMP)).toBeTrue()
    ran("lvfree")
    expect(has(dwbPress(), EMP)).toBeFalse()
    expect(has(dwbPress("morningstar"), EMP)).toBeTrue()
  end)
  it("Dual Blunt: nothing sent at an absent target; no run line: the balance ends it", function()
    dwb(); ataxia.playersHere = {}
    expect(dwbPress()).toBeNil()
    ataxia.playersHere = { "Grulk" }
    expect(has(dwbPress(), EMP)).toBeTrue()
    vitals("0"); vitals("1")
    expect(has(dwbPress(), EMP)).toBeFalse()
  end)
  it("Dual Blunt, raw: it went at once behind the wield", function()
    dwb("raw"); dwbPress()
    expect(has(dwbPress(), EMP)).toBeFalse()
  end)
  -- Break-back: `any = true` dropped from the mark: the priority goes out again on the new target.
  it("Two Handed: again until it ran, also when we changed the target in between; the manual key too", function()
    twoHanded()
    local E = "empower priority set sowulu isaz sleizak"
    expect(has(zz(), E)).toBeTrue()
    expect(has(zz(), E)).toBeTrue()
    target = "Cid"
    ran("lvfree")
    target = "Grulk"
    expect(has(zz(), E)).toBeFalse()
    twoHanded()
    expect(has(round(function() rw2h.manual("rl", "warhammer") end), E)).toBeTrue()
    expect(has(round(function() rw2h.manual("ll", "warhammer") end), E)).toBeTrue()
    ran("lvfree")
    expect(has(round(function() rw2h.manual("ll", "warhammer") end), E)).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------------------------
local SENDERS = {
  { "Blademaster", "Blademaster", function() blademaster.sendAttack("legslash Grulk left") end },
  { "Dual Blunt", "Runewarden", function() dwbRunie.sendAttack("wield left a;doublewhirl Grulk") end },
  { "Infernal", "Infernal", function() knightSendAttack("wield left a;dsl Grulk left arm") end },
  { "Two Handed", "Runewarden", function() rw2h.sendAttack("wield b;hew Grulk left leg") end },
}

describe("offence stamps: ENGAGE", function()
  -- Break-back: `engaged = true` back after the send, one sender at a time: press 2 has no ENGAGE.
  for _, s in ipairs(SENDERS) do
    local press = s[3]
    it(s[1] .. ": a replaced round carries it again; the game's line ends it", function()
      fresh(s[2])
      expect(has(round(press), "engage Grulk")).toBeTrue()
      now = now + 0.5
      expect(has(round(press), "engage Grulk")).toBeTrue()
      expect(engaged).toBeFalse()
      ran((s[1] == "Blademaster" or s[1] == "Infernal") and "lvfreestand" or "lvfree")
      engageLine("Grulk")
      expect(engaged).toBeTrue()
      expect(has(round(press), "engage Grulk")).toBeFalse()
    end)
    -- Break-back: engageDue without its throttle: the press 0.5 s after the run carries it.
    it(s[1] .. ": it ran and the game refused it: one try in 2 s", function()
      fresh(s[2])
      round(press)
      ran((s[1] == "Blademaster" or s[1] == "Infernal") and "lvfreestand" or "lvfree")
      now = now + 0.5
      expect(has(round(press), "engage Grulk")).toBeFalse()
      now = now + 2
      expect(has(round(press), "engage Grulk")).toBeTrue()
    end)
    it(s[1] .. ": raw delivery and no run line: one try in 2 s", function()
      fresh(s[2], "raw")
      expect(has(round(press), "engage Grulk")).toBeTrue()
      now = now + 0.5
      expect(has(round(press), "engage Grulk")).toBeFalse()
      now = now + 2
      expect(has(round(press), "engage Grulk")).toBeTrue()
    end)
  end
  -- Break-back: the engageRan line of trigger 137 removed.
  it("he leaves right after our ENGAGE took and we follow: the next round has it at once", function()
    fresh("Infernal")
    round(SENDERS[3][3]); ran("lvfreestand", "freestand"); engageLine("Grulk")
    engaged = false
    now = now + 1
    expect(has(round(SENDERS[3][3]), "engage Grulk")).toBeTrue()
  end)
  it("the Infernal's balance round carries none", function()
    fresh("Infernal")
    expect(has(round(function() knightSendAttack("arc Grulk;assess Grulk", "bal") end), "engage")).toBeFalse()
  end)
end)

-- ---------------------------------------------------------------------------------------------
local SPIRITS = {}
shaman = { spiritisbound = function(s) return SPIRITS[s] == true end }
local function shm(mode, delivery)
  fresh("Shaman", delivery)
  shamanOffense.reset()
  shamanOffense.state.mode = mode or "lock"
  shamanOffense.state.spiritWarningShown = true
  SPIRITS, curseCharge = {}, 5
end
local function sham() return round(function() now = now + 0.5; shamanOffense.dispatch() end) end

describe("offence stamps: the Shaman's doll", function()
  -- Break-back: `state.dollTarget = target` back in buildAttack: press 2 is a curse, and the absent press believes a doll.
  it("two presses before the equilibrium is back: both fashion; the run line starts the offence", function()
    shm(); vitals("1", "0")
    expect(sham()).toBe("fashion doll of Grulk")
    now = now + 2                                   -- past the repeat rule's cap: the same line goes again
    expect(sham()).toBe("fashion doll of Grulk")
    expect(shamanOffense.holdsDollOfTarget()).toBeFalse()
    ran("fashion doll of Grulk")
    expect(shamanOffense.holdsDollOfTarget()).toBeTrue()
    expect(has(sham(), "curse Grulk")).toBeTrue()
  end)
  it("the target is absent, or a lock break goes out: no doll is believed", function()
    shm(); ataxia.playersHere = {}
    expect(sham()).toBeNil()
    ataxia.playersHere = { "Grulk" }
    ataxia_needLockBreak = function() return true end
    expect(sham()).toBeNil()
    ataxia_needLockBreak = nil
    expect(shamanOffense.holdsDollOfTarget()).toBeFalse()
    expect(sham()).toBe("fashion doll of Grulk")
  end)
  it("no run line at all: the balance it costs ends it, in raw delivery too", function()
    for _, delivery in ipairs({ "alias", "raw" }) do
      shm("lock", delivery); sham()
      expect(shamanOffense.holdsDollOfTarget()).toBeFalse()
      vitals("0")
      expect(shamanOffense.holdsDollOfTarget()).toBeTrue()
    end
  end)
  it("no rope or cloth: the run line comes, the game refuses, and the offence starts all the same", function()
    shm(); sham(); ran("fashion doll of Grulk")
    expect(has(sham(), "curse Grulk")).toBeTrue()
  end)
  -- The lines are the triggers' own patterns (ataxia/005, 006); no log of ours holds them.
  it("the game's own lines: the first fashioning, and a further one that names him; not one that names another", function()
    shm(); sham()
    line("ataxia/005_Fashioned_Doll.lua", "With a quick prayer to the spirits, you expertly fashion the rope and cloth into the rough semblance of a humanoid.")
    expect(shamanOffense.holdsDollOfTarget()).toBeTrue()
    shm(); sham()
    line("ataxia/006_Adding_Fashions.lua", "Adding further detail to the doll of Cid, you work on defining the nose, ears, eyes, and mouth.")
    line("ataxia/006_Adding_Fashions.lua", "You quickly sneak in another fashion.")
    expect(shamanOffense.holdsDollOfTarget()).toBeFalse()
    line("ataxia/006_Adding_Fashions.lua", "Adding further detail to the doll of Grulk, you work on defining the nose, ears, eyes, and mouth.")
    expect(shamanOffense.holdsDollOfTarget()).toBeTrue()
    expect(ataxiaTemp.dollFashions).toBe(3)
  end)
end)

describe("offence stamps: RELAPSE (Shaman lock and bleed)", function()
  local function relapse(mode)
    shm(mode)
    curseCharge = 5
    SPIRITS.syvis, tBals.tree = true, false
    shamanOffense.state.dollTarget = "Grulk"
  end
  for _, mode in ipairs({ "lock", "bleed" }) do
    -- Break-back: `skipAff = state.relapseTarget` back in the selector: three times impatience.
    it(mode .. ": a relapse round that never left does not hold paralysis back, here or on a new target", function()
      relapse(mode); ataxia.playersHere = {}
      expect(sham()).toBeNil()
      expect(shamanOffense.state.relapseTarget).toBe("paralysis")
      ataxia.playersHere, tBals.tree = { "Grulk", "Cid" }, true
      expect(has(sham(), "Grulk paralyse")).toBeTrue()
      target, shamanOffense.state.dollTarget = "Cid", "Cid"
      expect(has(sham(), "Cid paralyse")).toBeTrue()
    end)
    it(mode .. ": the game said that it took: paralysis is skipped once, then cursed again", function()
      relapse(mode)
      expect(has(sham(), "curse Grulk paralyse invoke relapse paralysis")).toBeTrue()
      relapseLine("Grulk")
      expect(has(sham(), "paralyse")).toBeFalse()
      expect(has(sham(), "Grulk paralyse")).toBeTrue()
    end)
    -- Break-back: the relapseFor lines of dispatch removed: Cid's first round skips paralysis.
    it(mode .. ": it took on the last target: the new target gets paralysis at once", function()
      relapse(mode); sham()
      relapseLine("Grulk")
      target, shamanOffense.state.dollTarget = "Cid", "Cid"
      expect(has(sham(), "Cid paralyse")).toBeTrue()
    end)
  end
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = tableContains
if not okFile then error(errFile, 0) end
