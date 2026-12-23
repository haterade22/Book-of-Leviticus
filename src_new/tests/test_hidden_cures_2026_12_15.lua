--- test_hidden_cures_2026_12_15.lua -- each of the 25 afflictions whose cure line others cannot see has a way out (v4.7.687)
--
-- Classleads 178, Misc 232 (2026-10-23): "Third party affliction cures now only show to those who have relevant skill
-- access". The removal triggers of these afflictions never fire for another class, so the belief must leave by what we DO
-- see: the eat, the smoke, the focus, the tree or the salve (V3), the end of the burning, or a clock (017). The game's
-- line stays the authority when it comes. Who gives what, and how it is cured: kb/afflictions/class-cures.md.
--
-- A line goes through the REAL folder state (trigger_lib isLive), the REAL pattern and the REAL body, against the REAL tracker (007, 008) and the REAL API (017). Globals are restored at the end.

local mock = require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3" }) do _G[k] = nil end
ataxiaTemp, tAffs, affTimers = {}, {}, {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end

for _, f in ipairs({ "016_Targeting_Functions", "017_Affliction_Management", "curing/002_Wide_Groups",
  "affliction_tracking_core/007_Branching_State_Tracker", "affliction_tracking_core/008_V3_Integration",
  "ataxia/001_Miscellaneous_Aff_Tracking_Methods" }) do
  assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/" .. f .. ".lua"))
end

local TL = dofile("src_new/tests/trigger_lib.lua")
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function body(file)
  local fh = assert(io.open(TRG .. file)); local s = fh:read("*a"); fh:close()
  return assert((loadstring or load)(s:match("%]%]%-%-\r?\n(.*)$")))
end
-- One game line: does each trigger that is on match it? `files` are the triggers that a test is about.
local function game(files, text)
  for _, file in ipairs(files) do
    local live, folder = TL.isLive(TRG .. file)
    if not live then error(file .. " is off in folder " .. folder) end
    local m = TL.captures(TL.patterns(TRG .. file), text)
    if not m then error(file .. " does not match: " .. text) end
    line, matches = text, m
    body(file)()
  end
end

local now, timers, cured
local function world()
  mock.reset()
  now, timers, cured = 1000, {}, {}
  getEpoch = function() return now end
  tempTimer = function(d, f) timers[#timers + 1] = { at = now + d, f = f }; return #timers end
  killTimer = function(id) timers[id] = nil; return true end
  target = "Archaeon"
  isTargeted = function(n) return type(n) == "string" and n:lower() == target:lower() end
  raiseEvent = function(e, a) if e == "target cured aff" then cured[#cured + 1] = a end end
  checkTargetLocks, ataxiaEcho, cecho, cinsertText, ataxia_boxEcho, predictBal = function() end, function() end, function() end,
    function() end, function() end, function() end
  selectCurrentLine, selectString, fg, bg, resetFormat, deselect = cecho, cecho, cecho, cecho, cecho, cecho
  zgui, partyrelay = nil, false
  gmcp = { Char = { Status = { class = "Serpent" } } }
  ataxia_isClass = function(c) return gmcp.Char.Status.class:lower() == c:lower() end
  magi = { offense = { state = { burns = 0, conflagrated = false }, debugEcho = function() end, ptRelay = function() end } }
  lb, pariah = {}, { state = {} }
  ataxia = { afflictions = {}, settings = {} }
  ataxiaTemp = {}
  tAffs, affTimers, tBals = {}, {}, { timers = {} }
  affConfigV3.enabled, affConfigV3.debugEcho = true, false
  resetStatesV3()
end
local function pass(seconds)
  now = now + seconds
  for id = 1, 200 do
    local t = timers[id]
    if t and t.at <= now then timers[id] = nil; (type(t.f) == "string" and assert((loadstring or load)(t.f)) or t.f)() end
  end
end
local P = function(a) return getAffProbabilityV3(a) end

-- How each of the 25 ends when its line is hidden. "unweavings(all)" of the post is three keys.
local CHANNEL = {
  guilt = "lobelia", horror = "lobelia", whisperingmadness = "lobelia",
  lovers = "bellwort", retribution = "bellwort",
  mycalium = "goldenseal", shadowmadness = "goldenseal", unweavingmind = "goldenseal",
  rebbies = "kelp", unweavingbody = "ginseng",
  earworm = "smoke", tension = "smoke", unweavingspirit = "smoke",
  bloodfire = "salve proof", conflagration = 20,
  coldfate = 60, constricted = 30, degenerate = 60, enmesh = 6, hatred = 20, inquisition = 20, kkractlebrand = 60,
  latched = 60, mindravaged = 60, petrified = 60, reeling = 20, snared = 20,
}

local ok, err = pcall(function()

describe("hidden cure lines: each affliction leaves without its line", function()
  it("the post's 25 (27 keys: three unweavings) all have a way out", function()
    local n = 0
    for _ in pairs(CHANNEL) do n = n + 1 end
    expect(n).toBe(27)
  end)

  it("eaten or smoked: the cure action takes a lone one off, and the hit that is not its cure does not", function()
    for aff, how in pairs(CHANNEL) do
      if type(how) == "string" and how ~= "salve proof" then
        world()
        paAff(aff)                                   -- as a party call gives it
        expect(P(aff)).toBe(1)
        onHerbCureV3("ash")                          -- cures none of them
        expect(P(aff)).toBe(1)
        if how == "smoke" then onSmokeCureV3() else onHerbCureV3(how) end
        if haveAff(aff) then error(aff .. " stays after " .. how) end
      end
    end
  end)

  it("the cure action with another candidate up: the belief fades, and the next one ends it", function()
    world()
    tarAffed("impatience", "shadowmadness")
    onHerbCureV3("goldenseal")
    expect(P("shadowmadness") > 0 and P("shadowmadness") < 1).toBeTrue()
    expect(P("impatience") > 0 and P("impatience") < 1).toBeTrue()
    now = now + 2
    onHerbCureV3("goldenseal")
    expect(haveAff("shadowmadness")).toBeFalse()
  end)

  it("cured by time, or by what we cannot tell apart: the clock of 017 ends it, not sooner", function()
    for aff, how in pairs(CHANNEL) do
      if type(how) == "number" then
        world()
        expect(ataxia_TARGET_AFF_SECONDS[aff]).toBe(how)
        paAff(aff)
        pass(how - 0.5)
        if not haveAff(aff) then error(aff .. " left too soon") end
        pass(1)
        if haveAff(aff) or tAffs[aff] then error(aff .. " stays after its clock") end
      end
    end
  end)

  it("bloodfire: an applied salve proves it gone (391)", function()
    world()
    tarAffed("bloodfire")
    game({ "391_Applied_Body_Skin.lua" }, "Archaeon takes some salve from a vial and rubs it on his body.")
    expect(haveAff("bloodfire")).toBeFalse()
  end)

end)

-- Every conflagration row below is from kb/raw/logs/ours/2026-10-12_201153_Tabethys.log:196-276 (we were an Alchemist there;
-- the Magi was Tabethys), with the target's name.
describe("conflagration on a seat that is not the Magi's", function()
  local BURNS = { "general/025_Burns_Tracking.lua" }
  local function dim() game(BURNS, "The fires consuming Archaeon diminish somewhat.") end
  local function tick() game(BURNS, "The conflagration about Archaeon continues to rage, searing flesh from bone.") end
  local function dies() game(BURNS, "The raging conflagration consuming Archaeon at last sputters and dies.") end

  it("a mending does not end it: in the log it ticked after four of them", function()
    world()
    expect(magi.offense.state.burns).toBe(0)         -- nobody but the Magi counts there
    paAff("burning"); paAff("conflagration")
    for _ = 1, 4 do dim() end
    expect(haveAff("conflagration")).toBeTrue()
    expect(haveAff("burning")).toBeTrue()
  end)

  it("no tick for 20 s ends it; a tick starts the time again, and gives it when we had missed it", function()
    world()
    tick()
    expect(haveAff("conflagration")).toBeTrue()
    expect(haveAff("burning")).toBeTrue()
    pass(15); tick(); pass(15)
    expect(haveAff("conflagration")).toBeTrue()
    pass(6)
    expect(haveAff("conflagration")).toBeFalse()
  end)

  it("the game's line ends it, and the fire with it, on a Magi's seat too", function()
    for _, class in ipairs({ "Serpent", "Magi" }) do
      world()
      gmcp.Char.Status.class = class
      magi.offense.state.burns, magi.offense.state.conflagrated = 3, true
      tarAffed("burning", "conflagration")
      dies()
      expect(haveAff("conflagration")).toBeFalse()
      expect(haveAff("burning")).toBeFalse()
      expect(magi.offense.state.burns).toBe(0)
      expect(magi.offense.state.conflagrated).toBeFalse()
      expect(getBurningLevelV3()).toBe(0)
    end
  end)

  it("another person's fire changes nothing on our target", function()
    world()
    paAff("conflagration")
    game(BURNS, "The raging conflagration consuming Claes at last sputters and dies.")
    expect(haveAff("conflagration")).toBeTrue()
    world()
    game(BURNS, "The conflagration about Claes continues to rage, searing flesh from bone.")
    expect(haveAff("conflagration")).toBeFalse()
  end)

  it("burning alone: each mending takes one stack off V3's level, and the last one ends it", function()
    world()
    for _ = 1, 3 do tarAffed("burning") end
    expect(getBurningLevelV3()).toBe(3)
    dim(); expect(getBurningLevelV3()).toBe(2)
    dim(); expect(getBurningLevelV3()).toBe(1)
    expect(haveAff("burning")).toBeTrue()
    dim()
    expect(haveAff("burning")).toBeFalse()
    tarAffed("burning")
    expect(getBurningLevelV3()).toBe(1)              -- a new fire starts at one
  end)
end)

describe("the lines that give and end a timed one", function()
  local GIVE = {
    { "mindravaged", { "526_RavagedMind.lua" }, "Ada gives a great shout of exertion and Archaeon staggers, clutching at his head as blood drips from his ears.",
      { "other_things_fading/004_RavagedMind.lua" }, "Archaeon shakes his head, his dull eyes slightly less vacant." },
    { "petrified", { "605_Petrified.lua" }, "Archaeon freezes suddenly, his eyes locked in a state of frozen horror as he becomes stone.",
      { "606_Petrify_Cured.lua" }, "Archaeon sucks in a gasp of air and begins to move normally once more." },
  }
  it("no line: gone after 60 s", function()
    for _, g in ipairs(GIVE) do
      world()
      game(g[2], g[3])
      pass(59)
      expect(haveAff(g[1])).toBeTrue()
      pass(2)
      expect(haveAff(g[1])).toBeFalse()
    end
  end)

  it("the line: gone at once, and the old clock does not touch a new one", function()
    for _, g in ipairs(GIVE) do
      world()
      game(g[2], g[3])
      pass(20)
      game(g[4], g[5])
      expect(haveAff(g[1])).toBeFalse()
      tarAffed(g[1])
      pass(45)                                       -- past the first clock
      expect(haveAff(g[1])).toBeTrue()
    end
  end)

  it("our own gaze is the start of a petrify: it ends none (606)", function()
    expect(TL.captures(TL.patterns(TRG .. "606_Petrify_Cured.lua"), "You gaze into the eyes of Archaeon, projecting your implacable will.")).toBeNil()
  end)

  it("every other trigger of the 25 is on too", function()
    for _, f in ipairs({ "437_Mycalium.lua", "435_Siren_Seduce.lua", "general/019_Conflagrated.lua", "priest/007_Inquisition.lua",
      "water_lord/012_++_LATCH_KILL_++.lua", "striking/009_Hallucinations_(eyes).lua", "striking/008_Stupidity_(temple).lua", "698_Assess.lua",
      "392_Applied_Head.lua", "390_Smoked.lua", "herbs/010_Lobelia.lua", "other_things_fading/008_Horror.lua", "other_things_fading/002_Seduce_(siren).lua",
      "third-person_removes/001_Remove_Mycalium.lua", "third-person_removes/002_Remove_Rebbies.lua", "third-person_removes/003_Remove_Madness.lua",
      "third-person_removes/007_Remove_Guilt.lua", "herbs/016_Cured_Earworm.lua", "493_Blisters.lua", "misc/003_Ensorcelled.lua" }) do
      local live, folder = TL.isLive(TRG .. f)
      if not live then error(f .. " is off in folder " .. folder) end
    end
    expect((TL.isLive(TRG .. "607_Lacerate.lua"))).toBeFalse()      -- the helper sees a closed folder
  end)
end)

describe("the clock belongs to the affliction, whatever gave it and whatever took it", function()
  it("a plain tarAffed, a list and a party word start it", function()
    for _, give in ipairs({ function(a) tarAffed(a) end, function(a) addAffList({ a }) end, function(a) tarSingleAff(a) end,
      function(a) tarDoubleAff(a, "asthma") end, function(a) tarTripleAff("asthma", "nausea", a) end, function(a) tarZealHit(a) end, paAff }) do
      world()
      affs_to_colour = setmetatable({}, { __index = function() return { "red", "x" } end })
      deleteLine, displayTargetAffs = function() end, function() end
      give("hellsight")
      pass(119)
      expect(haveAff("hellsight")).toBeTrue()
      pass(2)
      expect(haveAff("hellsight")).toBeFalse()
    end
  end)

  it("our own duration wins over the table's", function()
    world()
    ataxia_tarAffTimed("hamstring", 15)
    pass(11)
    expect(haveAff("hamstring")).toBeTrue()
    pass(5)
    expect(haveAff("hamstring")).toBeFalse()
  end)

  it("an erase stops it: the next one has its own full time", function()
    world()
    tarAffed("hamstring"); pass(6); erAff("hamstring")
    expect(ataxiaTemp.tarAffTimers.hamstring).toBeNil()   -- V3 alone can give it back (a known cure undone)
    tarAffed("hamstring"); pass(6)
    expect(haveAff("hamstring")).toBeTrue()
    pass(5)
    expect(haveAff("hamstring")).toBeFalse()
  end)

  it("a reset (new target, death) stops it: nothing is reported cured in the next fight with the same person", function()
    world()
    tarAffed("mindravaged"); pass(10)
    tAffs = {}; resetStatesV3()                      -- 401, when the target dies
    cured = {}
    expect(next(ataxiaTemp.tarAffTimers)).toBeNil()
    pass(10); tarAffed("mindravaged"); pass(45)      -- past the first clock
    expect(haveAff("mindravaged")).toBeTrue()
    expect(#cured).toBe(0)
  end)

  it("V3 cured it by itself: the clock reports no second cure", function()
    world()
    tarAffed("hellsight")
    onSmokeCureV3()                                  -- the only smoke affliction: certain
    expect(haveAff("hellsight")).toBeFalse()
    cured = {}
    pass(121)
    expect(#cured).toBe(0)
  end)

  it("a remainder that V3 holds under 30% goes at the clock's end, and nothing is reported cured", function()
    world()
    tarAffed("hellsight")
    afflictionStatesV3 = { { affs = { hellsight = true }, prob = 0.2 }, { affs = {}, prob = 0.8 } }
    rebuildCacheV3(); syncToOldSystemV3()
    expect(haveAff("hellsight")).toBeFalse()
    expect(P("hellsight") > 0).toBeTrue()
    cured = {}
    pass(121)
    expect(P("hellsight")).toBe(0)
    expect(#cured).toBe(0)
  end)

  it("a fade that a person calls by the game's word ends our key (426)", function()
    for word, key in pairs({ enmeshed = "enmesh", hamstrung = "hamstring" }) do
      world()
      paAff(word)
      ataxia_tarAffFaded(word)
      expect(haveAff(key)).toBeFalse()
      expect(ataxiaTemp.tarAffTimers[key]).toBeNil()
    end
  end)

  it("inquisition: the line with guilt and spiritburn up records it for 20 s; without them nothing", function()
    local LINE = "Pointing at him with a single raised finger, Ada recites a list of Archaeon's transgressions, condemning his actions and words. "
      .. "A blaze of holy fire surges about her as she dictates Archaeon's sentence."    -- from the trigger's own pattern
    world()
    game({ "priest/007_Inquisition.lua" }, LINE)
    expect(haveAff("inquisition")).toBeFalse()
    tarAffed("spiritburn", "guilt")
    game({ "priest/007_Inquisition.lua" }, LINE)
    expect(haveAff("inquisition")).toBeTrue()
    pass(19.5); expect(haveAff("inquisition")).toBeTrue()
    pass(1); expect(haveAff("inquisition")).toBeFalse()
  end)

  it("ensorcelled: the clock ends it at 20 s, and the trigger's own timer at 21 s reports no second cure", function()
    world()
    game({ "misc/003_Ensorcelled.lua" }, "You sweep your blade in a circle above your head, the point coming to rest pointed at Archaeon. A fine crimson "
      .. "spray follows the arc of your blade, and you know that your ensorcelment has born fruit.")
    expect(haveAff("ensorcelled")).toBeTrue()
    pass(20.5)
    expect(haveAff("ensorcelled")).toBeFalse()
    local n = #cured
    pass(1)
    expect(#cured).toBe(n)
    expect(pariah.state.ensorcellTimer).toBeNil()
    -- TargetOutOfRoom writes it into tAffs after a reset: the same timer takes that one off.
    world()
    game({ "misc/003_Ensorcelled.lua" }, "You sweep your blade in a circle above your head, the point coming to rest pointed at Archaeon. A fine crimson "
      .. "spray follows the arc of your blade, and you know that your ensorcelment has born fruit.")
    resetStatesV3(); tAffs = { ensorcelled = true }
    pass(21.5)
    expect(tAffs.ensorcelled).toBeFalse()
  end)

  it("blisters (493): the echo at 15 s is about the target that had them, and nobody else", function()
    for _, switch in ipairs({ false, true }) do
      world()
      local said = {}
      ataxiaEcho = function(s) said[#said + 1] = s end
      game({ "493_Blisters.lua" }, "Bending the might of Kkractle upon the pitiful Archaeon, you command that he burn from within.")
      if switch then target = "Claes"; tAffs = {}; resetStatesV3() end
      pass(15.5)
      local n = 0
      for _, s in ipairs(said) do if s:find("no longer has blisters", 1, true) then n = n + 1 end end
      expect(n).toBe(switch and 0 or 1)
      expect(haveAff("blistered")).toBeFalse()
    end
  end)

  it("the words of the game and of a person reach our key", function()
    for word, key in pairs({ enmeshed = "enmesh", latch = "latched", hamstrung = "hamstring", airfisted = "airfist",
      voidfisted = "voidfist", waterbonds = "waterbond" }) do
      world()
      expect(ataxia_isCalledAff(word)).toBeTrue()
      paAff(word)
      expect(haveAff(key)).toBeTrue()
      expect(ataxiaTemp.tarAffTimers[key] ~= nil).toBeTrue()
    end
  end)

  it("the kill latch of a Water Lord gives the game's latched (water_lord/012)", function()
    world()
    game({ "water_lord/012_++_LATCH_KILL_++.lua" }, "With an exertion of will, you reach past flesh and viscera, seizing control of every drop of water that flows throughout the walking corpse that is Archaeon.")
    expect(haveAff("latched")).toBeTrue()
    pass(61)
    expect(haveAff("latched")).toBeFalse()
  end)
end)

describe("a restored head is whole (392)", function()
  it("damagedhead leaves with the restoration of a level 2 head, and not with that of a mangled one", function()
    for _, x in ipairs({ { 100, false }, { 200, true } }) do
      world()
      ataxiaTemp.crushedCheck = { pending = false, lastApply = 0 }
      target_salveBal, target_salveSlow = function() end, function() return 1 end
      target_salveBluff, target_restorationStarted = nil, nil
      lb = { Archaeon = { hits = { head = x[1] } } }
      tarAffed("damagedhead")
      game({ "392_Applied_Head.lua" }, "Archaeon takes some salve from a vial and rubs it on his head.")
      expect(haveAff("damagedhead")).toBeTrue()
      pass(4)
      expect(haveAff("damagedhead")).toBe(x[2])
    end
  end)

  -- The REAL limb counter (limb/002, limb/003) beside 392: its salve sets the head to 0 also from 200.
  local function headWorld(hits)
    world()
    ataxiaTemp.crushedCheck = { pending = false, lastApply = 0 }
    target_salveBal, target_salveSlow = function() end, function() return 1 end
    target_salveBluff, target_restorationStarted = nil, nil
    lb = { Archaeon = { hits = { head = hits, torso = 0 }, t = {} } }
    assert(pcall(dofile, "src_new/scripts/levi_ataxia/levi/levi_scripts/limb/002_limb_management.lua"))
    lb.echo = function() end
  end
  local function applyHead()
    game({ "392_Applied_Head.lua", "limb/003_limb_salve.lua" }, "Archaeon takes some salve from a vial and rubs it on his head.")
  end
  it("a mangled head is broken after the first restoration and whole after the second", function()
    headWorld(200)
    tarAffed("damagedhead")                          -- 632, when the head reached 100
    applyHead(); pass(4.1)
    expect(lb.Archaeon.hits.head).toBe(0)
    expect(ataxia_targetHeadBroken()).toBeTrue()
    pass(1); applyHead(); pass(4.1)
    expect(haveAff("damagedhead")).toBeFalse()
    expect(ataxia_targetHeadBroken()).toBeFalse()
  end)

  it("a head that an ally broke (a party call, our counter at 0) is whole after its restoration", function()
    headWorld(0)
    paAff("damagedhead")
    applyHead(); pass(3.5)
    expect(ataxia_targetHeadBroken()).toBeTrue()
    pass(1)
    expect(ataxia_targetHeadBroken()).toBeFalse()
  end)

  it("a whole head: the application is no restoration, and V3 charges it", function()
    headWorld(0)
    tarAffed("stuttering")
    applyHead()
    expect(haveAff("stuttering")).toBeFalse()
    expect(ataxiaTemp.headRestore).toBeNil()
  end)
end)

describe("the count of horror (017)", function()
  it("a horror from a party call is one stack, and none is none: nothing throws", function()
    world()
    paAff("horror")                                  -- tAffs.horror is `true`
    unnamableHorrorRaise()
    expect(tAffs.horror).toBe(2)
    unnamableHorrorLower()
    expect(tAffs.horror).toBe(1)
    unnamableHorrorLower()
    expect(haveAff("horror")).toBeFalse()
    expect(tAffs.horror).toBeNil()
    tAffs.horror = false
    unnamableHorrorLower()
    expect(tAffs.horror).toBeFalse()
    unnamableHorrorSet()
    expect(tAffs.horror).toBe(1)
  end)

  it("an update of the tracker keeps the count, and one lobelia does not take all stacks", function()
    world()
    paAff("horror")
    unnamableHorrorRaise(); unnamableHorrorRaise()
    expect(tAffs.horror).toBe(3)
    tarAffed("paralysis")                            -- V3's sync wrote `true` over the count
    expect(tAffs.horror).toBe(3)
    paAff("horror")                                  -- an ally calls it while we count
    expect(tAffs.horror).toBe(3)
    onHerbCureV3("lobelia")
    expect(tAffs.horror).toBe(3)
    game({ "other_things_fading/008_Horror.lua" }, "The orange sparks playing across the skin of Archaeon begin to gutter out.")
    expect(tAffs.horror).toBe(1)
  end)

  it("a lobelia that took horror takes nothing else (herbs/010)", function()
    world()
    tarAffed("guilt")
    unnamableHorrorSet(); unnamableHorrorRaise()
    tBals.timers = {}
    multimatches = { { "Archaeon eats a lobelia seed.", "Archaeon" }, {}, { "The orange sparks playing across the skin of Archaeon go out." } }
    body("herbs/010_Lobelia.lua")()
    expect(P("guilt")).toBe(1)
    expect(tAffs.horror).toBe(2)                     -- 008 lowers it on its own line
  end)

  it("five stacks is the most, and a cure at three or more takes two", function()
    world()
    for _ = 1, 7 do unnamableHorrorRaise() end
    expect(tAffs.horror).toBe(5)
    unnamableHorrorLower()
    expect(tAffs.horror).toBe(3)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
