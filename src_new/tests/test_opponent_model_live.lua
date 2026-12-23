--- test_opponent_model_live.lua -- the live opponent model (ataxia/ataxia/014_Opponent_Model.lua, ataxiaOpponent) and its
--- generated data (013_Opponent_Data.lua). Loads the REAL scripts; the lines are captured game lines (kb/raw/logs/ours,
--- file and row named at each); a landing goes through the real event name the tracker raises ("tar afflicted",
--- ataxia/017_Affliction_Management.lua:378). The handlers and the catch-all trigger the script registers are caught
--- here, so nothing is left in the mock for later test files. Every global is restored at the end.
--- Each rule was broken back: .claude/projects/opponent-model/README.md, "The live layer", "Tests".

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local DATA = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/013_Opponent_Data.lua"
local MODEL = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/014_Opponent_Model.lua"
local PARIAH = "src_new/scripts/levi_ataxia/levi/levi_scripts/pariah/001_Pariah_Logic.lua"
local PRIOS = "src_new/scripts/levi_ataxia/levi/ataxia/ataxia/001_Default_Curing_Prios.lua"

local clock = 1000
getEpoch = function() return clock end
local echoes = {}
leviEcho = function(tag, s) echoes[#echoes + 1] = tostring(tag) .. " " .. tostring(s) end
-- The handlers and the trigger the script makes, kept here (a kill removes one, as in Mudlet).
local handlers, nextId, trig = {}, 0, nil
registerAnonymousEventHandler = function(ev, fn) nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId end
killAnonymousEventHandler = function(id) handlers[id] = nil end
tempRegexTrigger = function(pat, fn) trig = { pat = pat, fn = fn }; return 77 end
killTrigger = function() trig = nil end
local timersMade, timersKilled, timerDelays = 0, {}, {}
tempTimer = function(d) timersMade = timersMade + 1; timerDelays[#timerDelays + 1] = d; return 100 + timersMade end
local savedKillTimer = killTimer
killTimer = function(id) timersKilled[#timersKilled + 1] = id end
-- The files: a table is a saved file, a string is a damaged one (table.load raises on it, as Mudlet's does).
local files = {}
local saveMode = "ok"       -- "ok" | "false" (answers false) | "reason" (nil and a reason) | "garbage" (writes what does not read back)
local savedSave, savedLoad, savedExists = table.save, table.load, io.exists
local savedRename, savedRemove = os.rename, os.remove
table.save = function(p, t)
  if saveMode == "false" then return false end
  if saveMode == "reason" then return nil, "disk full" end
  files[p] = saveMode == "garbage" and "garbage" or t
end
table.load = function(p, t)
  local v = files[p]
  if type(v) == "string" then error("unexpected symbol near '" .. v:sub(1, 5) .. "'") end
  for k, x in pairs(v or {}) do t[k] = x end
end
io.exists = function(p) return files[p] ~= nil end
-- Windows: a rename does not replace an existing file.
os.rename = function(a, b)
  if files[a] == nil then return nil, "no such file" end
  if files[b] ~= nil then return nil, "file exists" end
  files[b], files[a] = files[a], nil
  return true
end
os.remove = function(p) files[p] = nil; return true end
local SAVED = getMudletHomeDir() .. "/levi_opponents.lua"
local function wipeFiles() for k in pairs(files) do files[k] = nil end end
ataxiaNDB_Exists, ataxiaNDB_getClass = nil, nil
ataxiaTemp = {}
target = "Saibel"

assert(pcall(dofile, PRIOS))
assert(pcall(dofile, DATA))
local ok0, err0 = pcall(dofile, MODEL)
if not ok0 then error(err0) end
local O = ataxiaOpponent

local function raise(ev, ...)
  for _, h in pairs(handlers) do if h.ev == ev then h.fn(ev, ...) end end
end
local function registered(ev)
  local n = 0
  for _, h in pairs(handlers) do if h.ev == ev then n = n + 1 end end
  return n
end
-- One game line through the catch-all trigger the script made, as Mudlet runs it (`line` is the current line).
local function gameLine(text, dt)
  clock = clock + (dt or 0)
  line = text
  trig.fn()
end
local function land(affs, dt)
  clock = clock + (dt or 0)
  raise("tar afflicted", affs)
end
local function newSession(name)
  ataxiaTemp = { opponentStore = nil }
  target = name or "Saibel"
  clock = 1000
end

local ok, err = pcall(function()

describe("opponent model: loads and wires", function()
  it("registers the catch-all line trigger and the events it learns from", function()
    expect(trig ~= nil and trig.pat == "^").toBeTrue()
    for _, ev in ipairs({ "tar afflicted", "attacker class detected", "self limb damaged", "changed target" }) do
      expect(registered(ev)).toBe(1)
    end
  end)
  it("the tracker raises the landing event under that name (017 is the writer)", function()
    local src = assert(io.open("src_new/scripts/levi_ataxia/levi/ataxia/017_Affliction_Management.lua")):read("*a")
    expect(src:find('raiseEvent("tar afflicted"', 1, true) ~= nil).toBeTrue()
  end)
  it("a reload keeps working, and with no data every answer is the default, never an error", function()
    assert(pcall(dofile, MODEL))
    O = ataxiaOpponent
    expect(registered("tar afflicted")).toBe(1)            -- the old handler is gone, not doubled
    expect(trig ~= nil).toBeTrue()
    local saved = ataxiaOpponentData
    ataxiaOpponentData = nil
    local list, conf, src = O.cureOrder("Nobody")
    expect(#list).toBe(0)
    expect(src).toBe("DEFAULT")
    expect(O.clock("Nobody", "eat")).toBeNil()
    ataxiaOpponentData = saved
  end)
end)

describe("opponent model: reads his cure lines (captured)", function()
  it("eat, focus, tree, sip, apply: each line is its channel", function()
    newSession("Saibel")
    local st = O.state("Saibel", true)
    -- 2026-11-07_164635_Saibel.log rows 320, 367, 415, 410; 2026-10-12_201153_Tabethys.log row 9 (Aegoth).
    expect(O.cureOf(st, "Saibel eats a magnesium chip.")).toBe("eat")
    expect(select(2, O.cureOf(st, "Saibel eats a magnesium chip."))).toBe("magnesium")
    expect(O.cureOf(st, "A look of extreme focus crosses the face of Saibel.")).toBe("focus")
    expect(O.cureOf(st, "Saibel touches a tree of life tattoo.")).toBe("tree")
    expect(O.cureOf(st, "Saibel takes a drink from an elegant diamond vial.")).toBe("sip")
    expect(O.cureOf(st, "Saibel takes some salve from a vial and rubs it on his arms.")).toBe("apply")
    -- A potash crystal names no herb of the cure table: no channel's vote (the learner's eat-other).
    expect(O.cureOf(st, "Saibel eats a potash crystal.")).toBe("eat-other")
    -- Someone else's eat is not his.
    expect(O.cureOf(st, "Mizik eats a magnesium chip.")).toBeNil()
  end)
  it("a class cure line is matched for his class only (Fitness: a Monk's, class-cures.md)", function()
    newSession("Saibel")
    O.setClass("Saibel", "Monk", "given")
    local st = O.state("Saibel")
    expect(O.cureOf(st, "Saibel draws a deep, measured breath.")).toBe("class:Fitness")
    O.setClass("Saibel", "Magi", "given")
    expect(O.cureOf(st, "Saibel draws a deep, measured breath.")).toBeNil()
  end)
end)

describe("opponent model: learns the cure order from lines, as the offline learner does", function()
  it("he eats bloodroot while asthma is on: one strong vote paralysis > asthma", function()
    newSession("Saibel")
    land({ "paralysis", "asthma" })
    gameLine("Saibel eats a bloodroot leaf.", 0.5)
    local st = O.state("Saibel")
    expect(st.votes.strong.eat["paralysis>asthma"]).toBe(1)
    expect(O.votes("Saibel")).toBe(1)
  end)
  it("inside one herb the cure is a draw, not a vote (kb/CONFLICTS.md #107)", function()
    newSession("Saibel")
    land({ "asthma", "clumsiness" })                  -- both kelp
    gameLine("Saibel eats a piece of kelp.", 0.5)
    -- He smokes: asthma (the smoke blocker) is gone, so the kelp took asthma. A draw of the herb, not his choice.
    gameLine("Saibel takes a long drag off his pipe.", 0.5)
    local st = O.state("Saibel")
    expect(next(st.votes.strong.eat or {})).toBeNil()
    expect(st.draws.eat and st.draws.eat.asthma).toBe(1)
  end)
  it("a landing faster than REACT_MARGIN is no vote (he could not have seen it)", function()
    newSession("Saibel")
    land({ "paralysis", "asthma" })
    gameLine("Saibel eats a bloodroot leaf.", 0.1)
    expect(O.votes("Saibel")).toBe(0)
  end)
end)

describe("opponent model: a key press never changes the model (held key)", function()
  it("rounds sent 0.43 s apart with no game line leave nothing learned", function()
    newSession("Saibel")
    for i = 1, 30 do
      clock = clock + 0.43
      raise("sysDataSendRequest", "queue addclear free lvfree")
      raiseEvent("sysDataSendRequest", "queue addclear free lvfree")
    end
    local st = O.state("Saibel")
    expect(st == nil or (st.gives == 0 and st.cures == 0 and O.votes(st) == 0)).toBeTrue()
    expect(ataxiaTemp.opponentOrder).toBeNil()
  end)
end)

-- Six fights in which he eats kelp (rebbies) while sandfever (goldenseal) is on: rebbies before sandfever, six times.
local function teachRebbiesFirst(n, who)
  who = who or "Saibel"
  for i = 1, n do
    land({ "rebbies", "sandfever" }, 200)            -- 200 s: a new fight each time (FIGHT_GAP)
    gameLine(who .. " eats a piece of kelp.", 0.5)
    gameLine(who .. " eats a goldenseal root.", 1.6)
  end
end

describe("opponent model: confidence gates what a class may act on", function()
  it("below MIN_VOTES the order is the default and opponentOrder is not written", function()
    newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES - 1)
    local _, _, src = O.cureOrder("Saibel")
    expect(src).toBe("DEFAULT")
    expect(ataxiaTemp.opponentOrder == nil or ataxiaTemp.opponentOrder.Saibel == nil).toBeTrue()
  end)
  it("at MIN_VOTES it is the MODEL, and opponentOrder[target] is written with HIGHER = CURED LATER", function()
    newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES)
    local list, conf, src = O.cureOrder("Saibel")
    expect(src).toBe("MODEL")
    expect(conf > 0.4).toBeTrue()
    local map = ataxiaTemp.opponentOrder and ataxiaTemp.opponentOrder.Saibel
    expect(map ~= nil).toBeTrue()
    expect(map.rebbies < map.sandfever).toBeTrue()            -- rebbies cured sooner = lower number
    expect(O.rank("Saibel", "rebbies") < O.rank("Saibel", "sandfever")).toBeTrue()
    -- The prior (the package, ataxia/001) had them the other way: sandfever 4 before rebbies 7.
    expect(ataxia_defaultCuringPrios().sandfever < ataxia_defaultCuringPrios().rebbies).toBeTrue()
  end)
  it("a model that predicts worse than the default is vetoed back to the default", function()
    newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES)
    local st = O.state("Saibel")
    st.score = { n = O.MIN_SCORED, model = 1, default = 3 }
    local okc = O.confident("Saibel")
    expect(okc).toBeFalse()
    local _, _, src = O.cureOrder("Saibel")
    expect(src).toBe("DEFAULT")
  end)
end)

describe("opponent model: one vote is noise, a tie with the default is not a veto (review M4)", function()
  it("a pair with ONE net vote keeps the default order; at MIN_PAIR_NET it moves", function()
    newSession("Saibel")
    local saved = O.MIN_VOTES
    O.MIN_VOTES = 1                                  -- so that one vote reaches the order at all
    teachRebbiesFirst(1)
    local _, _, src = O.cureOrder("Saibel")
    expect(src).toBe("MODEL")
    expect(O.rank("Saibel", "sandfever") < O.rank("Saibel", "rebbies")).toBeTrue()   -- the package's order: one vote moved nothing
    teachRebbiesFirst(O.MIN_PAIR_NET - 1)
    expect(O.rank("Saibel", "rebbies") < O.rank("Saibel", "sandfever")).toBeTrue()
    O.MIN_VOTES = saved
  end)
  it("n >= MIN_SCORED: model equal to the default is confident, one behind is not", function()
    newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES)
    local st = O.state("Saibel")
    st.score = { n = O.MIN_SCORED, model = 3, default = 3 }
    expect((O.confident("Saibel"))).toBeTrue()
    st.score = { n = O.MIN_SCORED, model = 2, default = 3 }
    expect((O.confident("Saibel"))).toBeFalse()
  end)
end)

describe("opponent model: Pariah stings the plague he cures LAST, from the learned order", function()
  it("pariah.pickPlague takes sandfever once he is learned to cure rebbies first (the package says rebbies)", function()
    newSession("Saibel")
    local savedPariah, savedHave, savedTAffs, savedPrios = pariah, haveAff, tAffs, ataxia_defaultCuringPrios
    pariah = {}
    haveAff = function() return false end
    tAffs = { bleed = 0 }
    local okp, errp = pcall(dofile, PARIAH)
    if not okp then error(errp) end
    -- The package's order (the real ataxia/001): rebbies (7) is cured last of the five.
    expect((pariah.pickPlague())).toBe("rebbies")
    teachRebbiesFirst(O.MIN_VOTES)
    local p, why = pariah.pickPlague()
    expect(why:find("learned order", 1, true) ~= nil).toBeTrue()
    -- Learned: rebbies is cured before sandfever, so among the five plagues sandfever is now cured last.
    expect(p).toBe("sandfever")
    pariah, haveAff, tAffs, ataxia_defaultCuringPrios = savedPariah, savedHave, savedTAffs, savedPrios
  end)
end)

describe("opponent model: the saved summary seeds a known opponent", function()
  it("a new session starts with his old votes; another class starts empty", function()
    newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(O.MIN_VOTES)
    expect(O.save()).toBeTrue()
    newSession("Saibel")                             -- a reload: the session is gone, the file is not
    O.state("Saibel", true)
    O.setClass("Saibel", "Monk", "class detector")
    local _, _, src = O.cureOrder("Saibel")
    expect(src).toBe("MODEL")
    newSession("Saibel")
    O.state("Saibel", true)
    O.setClass("Saibel", "Magi", "class detector")   -- a class belongs to a fight, not a name
    local _, _, src2 = O.cureOrder("Saibel")
    expect(src2).toBe("DEFAULT")
  end)
  it("the file is its own, never under the saved ataxia table", function()
    local n = 0
    for p in pairs(files) do if p:find("levi_opponents.lua", 1, true) then n = n + 1 end end
    expect(n).toBe(1)
    expect(ataxia == nil or ataxia.opponent == nil).toBeTrue()
  end)
end)

describe("opponent model: leaves (the Serpent bow opener reads it)", function()
  it("counts the target leaving our room in a fight, not another person, and keeps the times", function()
    newSession("Agathon")
    expect(O.leaves("Agathon")).toBe(0)
    land({ "asthma" })                    -- a hit of ours: we are fighting him
    O.onLeft("Somebody")                 -- not our target
    expect(O.leaves("Agathon")).toBe(0)
    O.onLeft("Agathon")
    O.onLeft("agathon")                  -- case-blind, as isTargeted is
    expect(O.leaves("Agathon")).toBe(2)
    expect(#O.record(O.state("Agathon")).leaveTimes).toBe(2)     -- the times are in the saved record
  end)
  it("a walk out with no fight (A-2) is no habit: nothing hit or seen for 60 s", function()
    newSession("Agathon")
    O.onLeft("Agathon")                  -- no hit, no line of his
    expect(O.leaves("Agathon")).toBe(0)
    land({ "asthma" })
    clock = clock + 61
    O.onLeft("Agathon")                  -- the last hit was 61 s ago
    expect(O.leaves("Agathon")).toBe(0)
    gameLine("Agathon slashes into your left leg with a scimitar.", 0)
    O.onLeft("Agathon")                  -- his attack line just now
    expect(O.leaves("Agathon")).toBe(1)
  end)
  it("a leave older than 7 days no longer counts (A-2)", function()
    newSession("Agathon")
    land({ "asthma" })
    O.onLeft("Agathon")
    expect(O.leaves("Agathon")).toBe(1)
    clock = clock + 7 * 86400 + 1
    expect(O.leaves("Agathon")).toBe(0)
  end)
  it("a leave is saved with no cure line of his, and a new session reads it before a line of his (A-8, A-3)", function()
    newSession("Agathon")
    land({ "asthma" })
    O.onLeft("Agathon")
    expect(O.state("Agathon").cures).toBe(0)
    expect(O.save()).toBe(true)
    expect(#files[SAVED].players["agathon|?"].leaveTimes).toBe(1)
    -- a new session: no state yet, the store is read from the file
    ataxiaTemp = {}
    target = "Agathon"
    expect(O.leaves("Agathon")).toBe(1)
  end)
  it("is 0 when the model is switched off", function()
    newSession("Agathon")
    O.onLeft("Agathon")
    ataxiaTemp.opponentOff = true
    expect(O.leaves("Agathon")).toBe(0)
    ataxiaTemp.opponentOff = nil
  end)
end)

describe("opponent model: habits and limbs", function()
  it("his shield line counts per minute of fight", function()
    newSession("Agathon")
    land({ "asthma" })
    for i = 1, 4 do
      -- The line as 2026-12-02 logs have it ("A nearly invisible magical shield forms around Agathon.").
      gameLine("A nearly invisible magical shield forms around Agathon.", 15)
      land({ "asthma" }, 0.1)
    end
    expect(O.habit("Agathon", "shield") ~= nil).toBeTrue()
    expect(O.habit("Agathon", "shieldAfterLanding") ~= nil).toBeTrue()
  end)
  it("a hit on our limb counts for him only after his attack line", function()
    newSession("Saibel")
    land({ "asthma" })
    raise("self limb damaged", "left leg", 10, 10)          -- no attack line of his: not his
    expect(O.limbPace("Saibel", "left leg")).toBeNil()
    gameLine("Saibel slashes into your left leg with a scimitar.", 1)
    raise("self limb damaged", "left leg", 10, 20)
    gameLine("Saibel slashes into your left leg with a scimitar.", 2)
    raise("self limb damaged", "left leg", 10, 30)
    local pace = O.limbPace("Saibel", "left leg")
    expect(pace ~= nil and math.abs(pace - 5) < 0.01).toBeTrue()  -- two hits 2 s apart: 5 per 10 s
  end)
end)

local function savedPlayers() return files[SAVED] and files[SAVED].players end

describe("opponent model: a damaged file never wipes the history (review M1)", function()
  it("a truncated file is moved to .bad, said once, and nothing is saved over it", function()
    wipeFiles(); newSession("Saibel")
    files[SAVED] = "return { version = 1, play"        -- cut off in the middle
    local n0 = #echoes
    O.state("Saibel", true)
    O.cureOrder("Saibel")
    O.cureOrder("Saibel")
    expect(ataxiaTemp.opponentUnreadable).toBeTrue()
    expect(files[SAVED .. ".bad"]).toBe("return { version = 1, play")
    expect(files[SAVED]).toBeNil()
    expect(#echoes - n0).toBe(1)
    expect(echoes[#echoes]:find("DAMAGED", 1, true) ~= nil).toBeTrue()
    teachRebbiesFirst(O.MIN_VOTES)
    expect(O.save()).toBeFalse()
    expect(files[SAVED]).toBeNil()
    expect(files[SAVED .. ".tmp"]).toBeNil()
  end)
  it("a file that loads but is not ours (wrong version) is damaged too", function()
    wipeFiles(); newSession("Saibel")
    files[SAVED] = { version = 2, players = {} }
    O.store()
    expect(ataxiaTemp.opponentUnreadable).toBeTrue()
    expect(files[SAVED .. ".bad"] ~= nil).toBeTrue()
  end)
  it("a good save goes through .tmp and replaces an existing file (Windows rename)", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(2)
    expect(O.save()).toBeTrue()
    expect(files[SAVED .. ".tmp"]).toBeNil()
    expect(files[SAVED].version).toBe(1)
    local first = files[SAVED]
    teachRebbiesFirst(1)
    expect(O.save()).toBeTrue()
    expect(files[SAVED] ~= first).toBeTrue()
    expect(files[SAVED .. ".tmp"]).toBeNil()
  end)
  it("a failed write (false, or nil and a reason, or a file that does not read back) leaves the old file alone", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(2)
    expect(O.save()).toBeTrue()
    local old = files[SAVED]
    for _, mode in ipairs({ "false", "reason", "garbage" }) do
      saveMode = mode
      teachRebbiesFirst(1)
      expect(O.save()).toBeFalse()
      expect(echoes[#echoes]:find("SAVE FAILED", 1, true) ~= nil).toBeTrue()
      expect(files[SAVED]).toBe(old)
    end
    saveMode = "ok"
  end)
end)

describe("opponent model: the saved store is keyed by name and class (review LOW)", function()
  it("a class switch starts its own record and never overwrites the old class's", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(O.MIN_VOTES)
    expect(O.save()).toBeTrue()
    local monk = savedPlayers()["saibel|monk"]
    expect(monk ~= nil).toBeTrue()
    newSession("Saibel")
    O.setClass("Saibel", "Magi", "class detector")
    teachRebbiesFirst(1)
    expect(O.save()).toBeTrue()
    expect(savedPlayers()["saibel|monk"]).toBe(monk)
    expect(savedPlayers()["saibel|magi"] ~= nil).toBeTrue()
  end)
  it("a record of the old file (the bare name) is read while its class fits, then replaced by the keyed one", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(O.MIN_VOTES)
    O.save()
    files[SAVED] = { version = 1, players = { saibel = savedPlayers()["saibel|monk"] } }
    newSession("Saibel")
    O.state("Saibel", true)
    O.setClass("Saibel", "Monk", "class detector")
    expect(select(3, O.cureOrder("Saibel"))).toBe("MODEL")
    teachRebbiesFirst(1)
    O.save()
    expect(savedPlayers().saibel).toBeNil()
    expect(savedPlayers()["saibel|monk"] ~= nil).toBeTrue()
  end)
  it("setClass rewrites opponentOrder: a saved record that fits his class takes effect at once", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(O.MIN_VOTES)
    O.save()
    newSession("Saibel")
    O.state("Saibel", true)
    O.setClass("Saibel", "Magi", "class detector")
    expect(ataxiaTemp.opponentOrder == nil or ataxiaTemp.opponentOrder.Saibel == nil).toBeTrue()
    O.setClass("Saibel", "Monk", "class detector")
    expect(ataxiaTemp.opponentOrder ~= nil and ataxiaTemp.opponentOrder.Saibel ~= nil).toBeTrue()
  end)
end)

describe("opponent model: the file is written when the fight is over, not every few seconds (review LOW)", function()
  it("each change restarts ONE timer; the end of a fight writes at once", function()
    wipeFiles(); newSession("Saibel")
    timersMade, timersKilled, timerDelays = 0, {}, {}
    ataxiaTemp.opponentSaveTimer = nil
    for i = 1, 5 do gameLine("Saibel eats a piece of kelp.", 1) end
    expect(timersMade - #timersKilled).toBe(1)               -- one live timer, however many lines
    expect(timerDelays[1]).toBe(O.SAVE_DELAY)
    O.endFight("Saibel")
    expect(timerDelays[#timerDelays]).toBe(0)
  end)
end)

describe("opponent model: faults", function()
  it("MAX_FAULTS faults switch it off for the session, said once", function()
    newSession("Saibel")
    local n0 = #echoes
    local bad = function() error("boom") end
    for i = 1, O.MAX_FAULTS + 2 do O.guard("test", bad) end
    expect(ataxiaTemp.opponentOff).toBeTrue()
    expect(#echoes - n0).toBe(1)
  end)
  it("switching off clears opponentOrder and the pending save timer, and the model answers DEFAULT (review M2)", function()
    newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES)
    expect(ataxiaTemp.opponentOrder.Saibel ~= nil).toBeTrue()
    ataxiaTemp.opponentSaveTimer = 4242
    timersKilled = {}
    for i = 1, O.MAX_FAULTS do O.guard("test", function() error("boom") end) end
    expect(ataxiaTemp.opponentOff).toBeTrue()
    expect(ataxiaTemp.opponentOrder).toBeNil()
    expect(ataxiaTemp.opponentSaveTimer).toBeNil()
    expect(timersKilled[#timersKilled]).toBe(4242)
    expect(select(3, O.cureOrder("Saibel"))).toBe("DEFAULT")
    local made = timersMade
    O.dirty()
    expect(timersMade).toBe(made)
    O.writeOrder()
    expect(ataxiaTemp.opponentOrder).toBeNil()
  end)
end)

-- The deep review of ov-int (docs/reviews/rca-overnight-adaptive-2026-12-17.md). Each test was broken back.
-- `held(cls, affs)`: he holds affs, the landing comes again every 5 s for 40 s, so the class rows accrue chances.
local function held(who, cls, affs)
  newSession(who)
  O.setClass(who, cls, "class detector")
  for i = 0, 8 do land(affs, i == 0 and 0 or 5) end
  return O.state(who)
end

describe("opponent model: review of ov-int, the lines", function()
  it("a smoke off any pipe is a smoke (HIGH 1)", function()
    newSession("Agathon")
    local st = O.state("Agathon", true)
    -- kb/raw/logs/2026-10-11_mystor_shikudo-vs-infernal-dwc_win_FceAmb0o.txt:540; 2026-11-03_shikudo-group-alias-2.txt:592;
    -- ours/2026-11-03_081532_Tabethys.log:10453; ours/2026-11-02_135608_Mystor.log:78.
    for _, pipe in ipairs({ "an enamel bubble pipe", "a stitched corpse-head pipe", "a ruby-studded pipe", "faes pipe", "his pipe" }) do
      expect(O.cureOf(st, "Agathon takes a long drag off " .. pipe .. ".")).toBe("smoke")
    end
  end)
  it("a female Depthswalker's Accelerate is counted: unused:Accelerate is 0, never 1 (HIGH 2)", function()
    -- kb/raw/logs/2026-10-27_shikudo-group-mhaldor.txt:2599
    held("Akri", "Depthswalker", { "asthma" })
    local st = O.state("Akri")
    expect(O.cureOf(st, "A look of relief comes over Akri as she grows less pale.")).toBe("class:Accelerate")
    gameLine("A look of relief comes over Akri as she grows less pale.", 1)
    expect(O.habit("Akri", "unused:Accelerate")).toBe(0)
  end)
  it("any pronoun: he, she and they lines are his class cure; the words around the slot stay specific", function()
    -- The maintainer, 2026-12-17: "we should just regex them to capture it not matter the sex". Captured: "as he grows"
    -- (Xarthus), "as she grows" (Akri, above). The they-lines are UNCAPTURED, written by analogy.
    newSession("Bob")
    O.setClass("Bob", "Depthswalker", "class detector")
    local st = O.state("Bob")
    for _, l in ipairs({ "A look of relief comes over Bob as he grows less pale.", "A look of relief comes over Bob as she grows less pale.",
      "A look of relief comes over Bob as they grow less pale." }) do
      expect(O.cureOf(st, l)).toBe("class:Accelerate")
    end
    expect(O.cureOf(st, "A look of relief comes over Bob as she grows less pale!")).toBeNil()
    expect(O.cureOf(st, "A look of relief comes over Bobby as she grows less pale.")).toBeNil()
    O.setClass("Bob", "Psion", "class detector")
    expect(O.cureOf(st, "A slight tightening of the eyes is the only sign Bob makes that they have made a great effort of will."))
      .toBe("class:Expunge")
    O.setClass("Bob", "Serpent", "class detector")
    expect(O.cureOf(st, "Bob hunches their shoulders and lets out a soft hiss.")).toBe("class:Shrugging")
    O.setClass("Bob", "Pariah", "class detector")
    expect(O.cureOf(st, "Something pulses from within the chest of Bob, and they seem more vital.")).toBe("class:Leech")
  end)
  it("a Shikudo or a Tekura is a Monk for the class cures, and for the saved key", function()
    newSession("Saibel")
    O.setClass("Saibel", "Shikudo", "class detector")
    local st = O.state("Saibel")
    expect(O.cureOf(st, "Saibel draws a deep, measured breath.")).toBe("class:Fitness")
    O.setClass("Saibel", "Tekura", "class detector")
    expect(O.cureOf(st, "Saibel draws a deep, measured breath.")).toBe("class:Fitness")
  end)
  it("Purify has its captured line (ours/2026-11-23_083421_Xylarys.log:351)", function()
    newSession("Xylarys")
    O.setClass("Xylarys", "Waterlord", "class detector")
    local st = O.state("Xylarys")
    expect(O.cureOf(st, "The amorphous form of Xylarys trembles, some of the liquid composing it falling away from the greater whole."))
      .toBe("class:Purify")
  end)
  it("torso is its own salve spot (APPLY HEALTH TO TORSO), not body", function()
    newSession("Saibel")
    local st = O.state("Saibel", true)
    local ch, spot = O.cureOf(st, "Saibel takes some salve from a vial and rubs it on his torso.")
    expect(ch).toBe("apply")
    expect(O.curable("apply", spot).crackedribs).toBeTrue()
    expect(O.curable("apply", spot).anorexia).toBeNil()
  end)
end)

describe("opponent model: review of ov-int, the class cure data (class-cures.md)", function()
  it("Dragonheal: weariness AND recklessness together block it; one alone does not", function()
    held("Vrox", "Dragon", { "weariness", "recklessness", "asthma" })
    expect(O.habit("Vrox", "unused:Dragonheal")).toBeNil()
    held("Vrox", "Dragon", { "weariness", "asthma" })
    expect(O.habit("Vrox", "unused:Dragonheal")).toBe(1)
  end)
  it("Bloodboil: both arms broken block it; one does not", function()
    held("Vrox", "Magi", { "brokenleftarm", "brokenrightarm", "asthma" })
    expect(O.habit("Vrox", "unused:Bloodboil")).toBeNil()
    held("Vrox", "Magi", { "brokenleftarm", "asthma" })
    expect(O.habit("Vrox", "unused:Bloodboil")).toBe(1)
  end)
  it("Accelerate: prone blocks only the boost, not the cure", function()
    held("Vrox", "Depthswalker", { "prone", "asthma" })
    expect(O.habit("Vrox", "unused:Accelerate")).toBe(1)
  end)
  it("Expunge: a mental only, and a mangled head blocks it", function()
    held("Vrox", "Psion", { "asthma" })
    expect(O.habit("Vrox", "unused:Expunge")).toBeNil()
    held("Vrox", "Psion", { "mangledhead", "paranoia" })
    expect(O.habit("Vrox", "unused:Expunge")).toBeNil()
    held("Vrox", "Psion", { "paranoia" })
    expect(O.habit("Vrox", "unused:Expunge")).toBe(1)
  end)
end)

describe("opponent model: review of ov-int, the fight and the class", function()
  it("a target change ends what we see of the old target; a death ends his; our death ends all", function()
    newSession("Saibel")
    raise("changed target")
    land({ "paralysis", "asthma" })
    expect(O.state("Saibel").held.paralysis ~= nil).toBeTrue()
    target = "Mizik"
    raise("changed target")
    expect(next(O.state("Saibel").held)).toBeNil()
    expect(O.state("Saibel").fights).toBe(1)
    land({ "asthma" })
    O.onDeath("Mizik")
    expect(next(O.state("Mizik").held)).toBeNil()
    land({ "asthma" })
    O.onDeath()
    expect(next(O.state("Mizik").held)).toBeNil()
    -- An end with nothing new between is no second fight.
    O.onDeath("Saibel")
    expect(O.state("Saibel").fights).toBe(1)
  end)
  it("a change from one known class to another drops the old class's cure counts, keeps the order votes", function()
    newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    land({ "rebbies", "sandfever" })
    gameLine("Saibel eats a piece of kelp.", 0.5)
    gameLine("Saibel draws a deep, measured breath.", 1)
    local st = O.state("Saibel")
    expect(st.counts["class:Fitness"]).toBe(1)
    local v = O.votes("Saibel")
    O.setClass("Saibel", "Magi", "class detector")
    expect(st.counts["class:Fitness"]).toBeNil()
    expect(O.votes("Saibel")).toBe(v)
  end)
  it("clock, habit and limbPace answer nil while the model is switched off", function()
    newSession("Agathon")
    land({ "asthma" })
    for _ = 1, 4 do
      gameLine("A nearly invisible magical shield forms around Agathon.", 15)
      land({ "asthma" }, 0.1)
    end
    expect(O.habit("Agathon", "shield") ~= nil).toBeTrue()
    ataxiaTemp.opponentOff = true
    expect(O.habit("Agathon", "shield")).toBeNil()
    expect(O.clock("Agathon", "eat")).toBeNil()
    expect(O.limbPace("Agathon", "left leg")).toBeNil()
    ataxiaTemp.opponentOff = nil
  end)
  it("his health % at a shield: -1 is no reading, never 1 %", function()
    newSession("Agathon")
    local savedGmcp = gmcp
    gmcp = { IRE = { Target = { Info = { hpperc = "-1" } } } }
    gameLine("A nearly invisible magical shield forms around Agathon.", 1)
    expect(#O.state("Agathon").shieldHp).toBe(0)
    gmcp.IRE.Target.Info.hpperc = "55%"
    gameLine("A nearly invisible magical shield forms around Agathon.", 1)
    expect(O.state("Agathon").shieldHp[1]).toBe(55)
    gmcp = savedGmcp
  end)
  -- The Antoninus spar (2026-12-17): the NDB said Runewarden, his HONOURS and his keening said Dragon.
  it("a class observed for him (class_detect/001 observeClass) corrects a stale class of the player database", function()
    newSession("Antoninus")
    ataxiaNDB_Exists, ataxiaNDB_getClass = function() return true end, function() return "Runewarden" end
    local st = O.state("Antoninus", true)
    ataxiaNDB_Exists, ataxiaNDB_getClass = nil, nil
    expect(st.class).toBe("Runewarden")
    raise("player class observed", "Antoninus", "Dragon", "line")
    expect(st.class).toBe("Dragon")
    expect(st.classHow).toBe("class detector")
    -- the API ranks below a game line: it does not move the class back
    raise("player class observed", "Antoninus", "Runewarden", "api")
    expect(st.class).toBe("Dragon")
    -- a name the model does not hold is not created by it
    raise("player class observed", "Somebody", "Magi", "line")
    expect(O.state("Somebody")).toBeNil()
  end)
  it("his parry is a change the file keeps", function()
    newSession("Saibel")
    O.state("Saibel", true)
    gameLine("Saibel parries the attack with a deft manoeuvre.", 1)
    expect(ataxiaTemp.opponentDirty).toBeTrue()
  end)
end)

describe("opponent model: review of ov-int, the saved file", function()
  it("a failed save does not count the session again at the next save", function()
    wipeFiles(); newSession("Saibel")
    O.setClass("Saibel", "Monk", "class detector")
    teachRebbiesFirst(2)
    expect(O.save()).toBeTrue()
    teachRebbiesFirst(1)
    saveMode = "false"
    expect(O.save()).toBeFalse()
    saveMode = "ok"
    expect(O.save()).toBeTrue()
    expect(savedPlayers()["saibel|monk"].votes.strong.eat["rebbies>sandfever"]).toBe(3)
  end)
  it("what was learned before his class was known is read, then merged into his class's record", function()
    wipeFiles(); newSession("Saibel")
    teachRebbiesFirst(O.MIN_VOTES)
    expect(O.save()).toBeTrue()
    expect(savedPlayers()["saibel|?"] ~= nil).toBeTrue()
    newSession("Saibel")
    O.state("Saibel", true)
    O.setClass("Saibel", "Monk", "class detector")
    expect(select(3, O.cureOrder("Saibel"))).toBe("MODEL")
    teachRebbiesFirst(1)
    expect(O.save()).toBeTrue()
    expect(savedPlayers()["saibel|?"]).toBeNil()
    expect(savedPlayers()["saibel|monk"].votes.strong.eat["rebbies>sandfever"]).toBe(O.MIN_VOTES + 1)
  end)
  it("the write at once at the end of a fight is not put off by the line that ended it", function()
    wipeFiles(); newSession("Saibel")
    timersMade, timersKilled, timerDelays = 0, {}, {}
    ataxiaTemp.opponentSaveTimer = nil
    land({ "asthma" })
    land({ "asthma" }, 200)                          -- FIGHT_GAP: this landing ends the old fight, then marks a change
    local live = 100 + timersMade
    expect(timerDelays[#timerDelays]).toBe(0)
    for _, id in ipairs(timersKilled) do expect(id ~= live).toBeTrue() end
    expect(ataxiaTemp.opponentSaveTimer).toBe(live)
  end)
end)

describe("opponent model: levi opponent", function()
  it("prints the order, its source and the clocks", function()
    newSession("Vrox")
    teachRebbiesFirst(2, "Vrox")
    local lines = O.command("Vrox")
    expect(lines ~= nil and lines[1]:find("OPPONENT", 1, true) ~= nil).toBeTrue()
    expect(lines[2]:find("DEFAULT", 1, true) ~= nil).toBeTrue()
    expect(O.votes("Vrox")).toBe(2)
    for _, l in ipairs(lines) do expect(l:find("[\128-\255]")).toBeNil() end
  end)
end)

end)

-- Restore the shared Lua state.
table.save, table.load, io.exists = savedSave, savedLoad, savedExists
os.rename, os.remove, killTimer = savedRename, savedRemove, savedKillTimer
for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
