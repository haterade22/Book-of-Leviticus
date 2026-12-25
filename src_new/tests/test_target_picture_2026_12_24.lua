--- test_target_picture_2026_12_24.lua -- four causes of a wrong picture of the target (tools/tracker_truth.py, 71 fights of ours).
--- Each case runs the REAL trigger body or function against the REAL tracker (017, 007, 008, ataxia/001) on rows of our logs:
---   the suggestion that fires  2026-12-17_195720_Veera.log:2236-2604
---   a strike behind the prompt 2026-11-02_122916_Antoninus.log:141-158
---   an ally's EXPLOIT, a parry of an ally's blow   2026-12-22_175548_Minkai.log
---   the late party call        2026-12-02_104923_Harkon.log:4085-4099
--- Break-back of each fix: the last line of its describe names it. Every global is restored at the end.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end
local savedContains = table.contains

local ok, err = pcall(function()

for _, k in ipairs({ "afflictionStatesV3", "affConfigV3", "simpleAffsV3", "affCacheV3", "targetBurningLevelV3",
  "affLastConfirmedV3", "targetDefensesV3", "cureBalancesV3", "cureBalanceTimerIDsV3", "passiveCooldownsV3",
  "negativeConfirmTimersV3", "ataxiaGroupLock", "ataxiaOpponent", "serpent" }) do _G[k] = nil end
ataxiaTemp, tAffs, affTimers = {}, {}, {}
table.contains = table.contains or function(t, v)
  for _, x in pairs(t) do if x == v then return true end end
  return false
end
local now, timers, given = 1000, {}, {}
getEpoch = function() return now end
tempTimer = function(d, f) timers[#timers + 1] = { at = now + d, f = f }; return #timers end
killTimer = function(id) if timers[id] then timers[id].f = nil end return true end
local function wait(seconds)
  now = now + seconds
  for _, t in ipairs(timers) do
    local f = t.f
    if f and t.at <= now then t.f = nil; if type(f) == "string" then assert(loadstring(f))() else f() end end
  end
end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end
raiseEvent = function(ev, a) if ev == "tar afflicted" then for _, x in ipairs(a) do given[#given + 1] = x end end end
tempLineTrigger = function() return 1 end
local caught = {}
tempRegexTrigger = function(pattern, code) caught[pattern] = code; return 77 end
killTrigger = function() end
local function quiet() end
for _, f in ipairs({ "send", "leviEcho", "ataxiaEcho", "cecho", "decho", "echo", "cinsertText", "checkTargetLocks", "predictBal",
  "selectString", "selectCurrentLine", "fg", "bg", "resetFormat", "deselect", "moveCursor", "moveCursorEnd" }) do _G[f] = quiet end
getLineNumber = function() return 1 end
Algedonic = { Echo = quiet }
ataxia = { afflictions = {}, settings = { separator = ";" }, playersHere = {} }

local LEVI = "src_new/scripts/levi_ataxia/levi/"
for _, f in ipairs({ "016_Targeting_Functions", "017_Affliction_Management", "curing/002_Wide_Groups",
  "affliction_tracking_core/007_Branching_State_Tracker", "affliction_tracking_core/008_V3_Integration",
  "ataxia/001_Miscellaneous_Aff_Tracking_Methods", "ataxia/001_Default_Curing_Prios" }) do
  local okf, e = pcall(dofile, LEVI .. "ataxia/" .. f .. ".lua")
  assert(okf, f .. ": " .. tostring(e))
end

isTargeted = function(n) return type(n) == "string" and n:lower() == target:lower() end   -- 016's needs string.starts
local class = ""
ataxia_isClass = function(c) return c == class end
local TL = dofile("src_new/tests/trigger_lib.lua")
local TRG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function source(file) local fh = assert(io.open(TRG .. file)); local s = fh:read("*a"); fh:close(); return s end
local function body(file) return assert(loadstring(source(file):match("%]%]%-%-\r?\n(.*)$"))) end
local function world(who)
  target, partyrelay, class = who, false, ""
  ataxiaTemp, tAffs, affTimers, tBals, given, timers = {}, {}, {}, { timers = {} }, {}, {}
  resetStatesV3()
  if resetCureBalancesV3 then resetCureBalancesV3() end
  now = now + 60
end
local function P(aff) return math.floor(getAffProbabilityV3(aff) * 100 + 0.5) / 100 end
-- One game line through one trigger: its real pattern, then its real body. False = the pattern does not take the line.
local function row(file, text)
  ataxiaTemp.gameLine = (ataxiaTemp.gameLine or 0) + 1
  ataxiaTemp.prevLine, ataxiaTemp.thisLine = ataxiaTemp.thisLine, text
  line = text
  if not file then return end
  local got = TL.captures(TL.patterns(TRG .. file), text)
  if not got then return false end
  matches = got
  body(file)()
  return true
end

describe("Serpent: the game names the suggestion that fires", function()
  dofile(LEVI .. "levi_scripts/serpent/002_Serpent_Offense.lua")
  local function fires(suggestion, who)
    local text = "You detect the subtle changes in expression as your " .. suggestion .. " suggestion triggers in the mind of " .. who .. "."
    matches = assert(TL.captures({ { pat = serpent.SUGGEST_FIRED_PATTERN, type = 1 } }, text), "no match: " .. text)
    assert(loadstring(caught[serpent.SUGGEST_FIRED_PATTERN]))()
  end
  it("three suggestions, given hypochondria first, fire in the other order: each stands from its own line on", function()
    world("Veera")
    serpent.hypnosis.suggestions = { "hypochondria", "disrupt", "generosity" }
    serpent.hypnosis.onSnapped()
    wait(3.04); fires("generosity", "Veera")
    expect(P("generosity")).toBe(1); expect(P("hypochondria")).toBe(0)
    wait(2.94); fires("disrupt", "Veera")
    expect(P("disrupt")).toBe(0)   -- no line of ours ends it
    wait(3.04); fires("hypochondria", "Veera")
    expect(P("hypochondria")).toBe(1)
    expect(table.concat(given, " ")).toBe("generosity hypochondria")
  end)
  it("no line, no affliction: the SNAP alone gives nothing, however long we wait", function()
    world("Veera")
    serpent.hypnosis.suggestions = { "hypochondria" }
    serpent.hypnosis.onSnapped()
    wait(3.0); wait(12)
    expect(#given).toBe(0)
  end)
  it("another person's mind gives our target nothing; pacifism goes under the tracker's own word", function()
    world("Veera")
    fires("generosity", "Proficy")
    expect(P("generosity")).toBe(0)
    fires("pacifism", "Veera")
    expect(P("pacified")).toBe(1); expect(P("pacifism")).toBe(0)
  end)
  it("fratricide is recorded at the SNAP, and once: a line that names it later is no second landing", function()
    world("Veera")
    serpent.hypnosis.suggestions, serpent.hypnosis.fratricideApplied = { "fratricide" }, true
    serpent.hypnosis.onSnapped()
    wait(3.0); fires("fratricide", "Veera")
    expect(P("fratricide")).toBe(1); expect(table.concat(given, " ")).toBe("fratricide")
    serpent.hypnosis.reset()
  end)
  -- Break-back: the timers of trackTicks (serpent/002) in place of onFired: the first two fail.
end)

describe("our strikes behind a `;` chain land after the prompt", function()
  local GATE = "Affs Post Queue - Gated"
  local on = {}
  local any
  any = setmetatable({}, { __index = function() return any end, __call = function() return nil end })
  local stubs = { enableTrigger = function(n) on[n] = true end, disableTrigger = function(n) on[n] = false end,
    deleteFull = quiet, ataxia_isClass = function() return false end, ataxia_facingClass = function() return "Magi" end }
  -- 318 touches half the package: what this test does not load is a value that takes every index and every call.
  local function inside(fn, rest)
    return setfenv(fn, setmetatable({}, { __index = function(_, k)
      local v = stubs[k]; if v == nil then v = _G[k] end; if v == nil then return rest end; return v
    end, __newindex = function(_, k, v) _G[k] = v end }))
  end
  local fh = assert(io.open(LEVI .. "ataxia/misc_scripts/001_Queue_Scanning.lua")); local src = fh:read("*a"); fh:close()
  assert(loadstring(src))()
  local scan, prompt318 = inside(queue_Scan), inside(body("318_Prompt_Trigger.lua"), any)
  local function setup(shut)
    world("Antoninus")
    on = { [GATE] = not shut }
    ataxiaTemp.ignoreCrits, ataxiaTables, lb, ataxiaBasher = true, { limbData = {} }, {}, { enabled = false, inMnemosyne = false }
    ataxia.defences, ataxia.denizensHere = {}, {}
    ataxia.settings.defences, ataxia.vitals = { current = "", defup = {}, keepup = {} }, { hp = 5000, maxhp = 5000, rage = 0 }
    gmcp = { Room = { Info = { num = 5, area = "the Test Wood", name = "a glade", details = {} } }, IRE = { Target = { Info = {} } },
      Char = { Items = {}, Status = { class = "Monk", name = "Somebody", level = "80" }, Vitals = { ep = 100, maxep = 100 } } }
  end
  local function run() scan("G BODY") end
  local function prompt() prompt318() end
  it("run line at .913, prompts at .914 and .005, strikes at .007: the recorders are still on; 1.2 s after it a prompt shuts them", function()
    setup(true)
    run()
    expect(on[GATE]).toBeTrue()
    now = now + 0.001; prompt()
    expect(on[GATE]).toBeTrue()
    now = now + 0.092; prompt()
    expect(on[GATE]).toBeTrue()
    expect(ataxia_ourWindow()).toBeTrue()
    now = now + 1.2; prompt()
    expect(on[GATE]).toBeFalse()
    expect(ataxia_ourWindow()).toBeFalse()
  end)
  it("with no run line before it a prompt shuts them", function()
    setup()
    prompt()
    expect(on[GATE]).toBeFalse()
  end)
  -- Break-back: 318 with the bare disableTrigger: the first case fails.
end)

describe("an ally strikes our target", function()
  local EXPLOIT, TORTURE = "snb/009_Exploit.lua", "snb/010_Torture.lua"
  local SAGS = " sags like a puppet with its strings cut, her eyes twitching madly as she stares about in all directions."
  local called
  local function group(who)
    world(who); called, partyrelay = {}, true
    ataxia_partyCallAllowed = function() return true end
    ataxia_partyAffs = function(_, affs) called[#called + 1] = affs end
  end
  it("EXPLOIT and TORTURE sit in a folder that is always on", function()
    expect((TL.isLive(TRG .. EXPLOIT))).toBeTrue()
    expect((TL.isLive(TRG .. TORTURE))).toBeTrue()
  end)
  it("an ally's hit counts and is not called as ours", function()
    group("Minkai")
    expect(row(EXPLOIT, "Minkai" .. SAGS)).toBeTrue()
    expect(row(TORTURE, "An agonised expression contorts the face of Minkai.")).toBeTrue()
    expect(P("weariness")).toBe(1); expect(P("paranoia")).toBe(1); expect(P("haemophilia")).toBe(1)
    expect(#called).toBe(0)
  end)
  it("in our own window an Infernal's is called, another class has no such strike; another person's face changes nothing", function()
    for _, c in ipairs({ { "Infernal", "weariness paranoia,haemophilia" }, { "Serpent", "" } }) do
      group("Minkai"); class = c[1]
      ataxiaTemp.windowOpenedAt = now
      row(EXPLOIT, "Minkai" .. SAGS); row(TORTURE, "An agonised expression contorts the face of Minkai.")
      expect(table.concat(called, ",")).toBe(c[2])
      expect(P("weariness")).toBe(1)
    end
    group("Minkai")
    row(EXPLOIT, "Tallis" .. SAGS)
    expect(P("weariness")).toBe(0)
  end)
  it("the line shows it on him: a left-over 'our strike was blocked' does not speak against it. Our own hit clears that, an ally's does not", function()
    for _, c in ipairs({ { EXPLOIT, "Minkai" .. SAGS, "weariness" }, { TORTURE, "An agonised expression contorts the face of Minkai.", "haemophilia" } }) do
      group("Minkai"); ataxiaTemp.ignoreShield = true
      row(c[1], c[2])
      expect(P(c[3])).toBe(1); expect(ataxiaTemp.ignoreShield).toBeTrue()
      group("Minkai"); class, ataxiaTemp.ignoreShield, ataxiaTemp.windowOpenedAt = "Infernal", true, now
      row(c[1], c[2])
      expect(P(c[3])).toBe(1); expect(ataxiaTemp.ignoreShield).toBeNil()
    end
  end)
  it("a quake that throws somebody else down leaves our target standing", function()
    for who, p in pairs({ Alyzar = 0, Mizik = 1 }) do
      world("Mizik"); targetIshere = true
      row("558_Quake.lua", "The right leg of " .. who .. " buckles under the impact, and she goes sprawling.")
      expect(P("prone")).toBe(p)
    end
    targetIshere = nil
  end)
  it("our target parries an ally's blow: no parry of ours. The same line after our own blow is one", function()
    local PARRIED, parries = "limb_hits_unorganised/002_Parried.lua", 0
    infernalDWC = { onParry = function() parries = parries + 1 end }
    world("Minkai")
    row(nil, "Antoninus skilfully whirls a Braincrusher flail toward the head of Minkai.")
    row(PARRIED, "Minkai parries the attack with a deft manoeuvre.")
    expect(parries).toBe(0)
    row(nil, "You drive your foot up in a rising kick at the torso of Minkai.")
    row(PARRIED, "Minkai parries the attack with a deft manoeuvre.")
    expect(parries).toBe(1)
    infernalDWC = nil
  end)
  -- Break-back: the two files back in the gated folder (case 1), 002 without ataxia_ownLine (case 4).
end)

describe("a party call comes after the hit it names", function()
  local BLOODROOT = "herbs/005_Bloodroot_TEST.lua"
  -- The share of "the hit stood in front of the cure" falls from 1 to 0 in 0.48 s: 0.79 for a call 0.1 s after it.
  it("Haeron: paralysis lands, he eats bloodroot, then the calls of asthma and paralysis come: the paralysis stays under 30%", function()
    world("Haeron")
    tarAffed("paralysis")
    now = now + 0.087; expect(row(BLOODROOT, "Haeron eats a bloodroot leaf.")).toBeTrue()
    expect(P("paralysis")).toBe(0)
    now = now + 0.094; given = {}; paAff("asthma"); now = now + 0.002; paAff("curare")
    expect(P("asthma")).toBe(1)
    expect(P("paralysis")).toBe(0.2)
    expect(haveAff("paralysis")).toBeFalse()
    expect(table.concat(given, " ")).toBe("asthma")   -- the group's paralysis is no news
  end)
  it("the later the call, the more likely a new hit: 0.3 s after the eat it is believed, after half a second it is certain", function()
    for after, p in pairs({ [0.02] = 0.04, [0.12] = 0.25, [0.24] = 0.5, [0.3] = 0.62, [0.5] = 1 }) do
      world("Haeron")
      tarAffed("paralysis"); now = now + 0.087; row(BLOODROOT, "Haeron eats a bloodroot leaf.")
      now = now + after; paAff("paralysis")
      expect(math.abs(getAffProbabilityV3("paralysis") - p) < 0.01).toBeTrue()
    end
  end)
  it("one eat over a held and a called affliction: each at a half when the hit stood in front, the called one for certain when behind", function()
    world("Haeron")
    tarAffed("weariness"); now = now + 0.05; targetAteWrapper("kelp")
    expect(P("weariness")).toBe(0)
    now = now + 0.1; paAff("asthma")
    expect(P("weariness")).toBe(0.4); expect(P("asthma")).toBe(0.6)
  end)
  it("two venoms on one prompt are one hit: the kelp took one of them or neither, never both", function()
    world("Haeron")
    targetAteWrapper("kelp"); now = now + 0.1; paAff("asthma"); paAff("clumsiness")
    expect(P("asthma")).toBe(0.6); expect(P("clumsiness")).toBe(0.6)
    for _, s in ipairs(afflictionStatesV3) do expect((s.affs.asthma or s.affs.clumsiness) and true).toBeTrue() end
  end)
  it("a second ally's call 0.05 s later is weighed too, with a line that landed between them kept", function()
    world("Haeron")
    targetAteWrapper("kelp"); now = now + 0.1; paAff("asthma")
    tarAffed("stupidity"); now = now + 0.05; paAff("clumsiness")
    expect(P("stupidity")).toBe(1)
    expect(P("clumsiness") > 0.3 and P("clumsiness") < 1).toBeTrue(); expect(P("asthma") > 0.3 and P("asthma") < 1).toBeTrue()
  end)
  it("a smoke, or a tree, between the eat and the call does not bring the paralysis back", function()
    for cure, p in pairs({ [onSmokeCureV3] = 0.21, [onTargetTreeV3] = 0.19 }) do
      world("Haeron")
      tarAffed("paralysis"); now = now + 0.05; targetAteWrapper("bloodroot")
      now = now + 0.01; cure(); now = now + 0.09; paAff("curare")
      expect(P("paralysis")).toBe(p)
    end
  end)
  it("an eat after the tree proves that no anorexia stood between the two", function()
    world("Haeron")
    onTargetTreeV3(); now = now + 0.01; targetAteWrapper("kelp"); now = now + 0.09; paAff("anorexia")
    expect(P("anorexia")).toBe(0.19)   -- 0.21 with the place between them left in
  end)
  it("a picture of too many branches is no work for a call: it is given as before, at once", function()
    world("Haeron")
    tarAffed("asthma", "clumsiness", "weariness", "stupidity", "dizziness", "recklessness", "nausea", "confusion")
    for _ = 1, 3 do now = now + 20; resetCureBalancesV3(); onTargetTreeV3() end
    now = now + 20; resetCureBalancesV3()
    expect(#afflictionStatesV3 > 32).toBeTrue()
    targetAteWrapper("kelp"); now = now + 0.1; paAff("healthleech")
    expect(P("healthleech")).toBe(1)
  end)
  it("a hit that we saw land after the eat stays, called or not", function()
    world("Haeron")
    targetAteWrapper("kelp"); now = now + 0.05; tarAffed("asthma"); now = now + 0.1; paAff("asthma")
    expect(P("asthma")).toBe(1)
  end)
  it("what the action itself proved absent landed after it: paralysis after a tree, impatience after a focus", function()
    world("Haeron")
    onTargetTreeV3(); now = now + 0.1; paAff("paralysis")
    expect(P("paralysis")).toBe(1)
    world("Haeron")
    onTargetFocusV3(); now = now + 0.1; paAff("impatience")
    expect(P("impatience")).toBe(1)
    world("Haeron")   -- in the same instant: a hit in front of the tree is the only place that the time leaves, and the tree forbids it
    onTargetTreeV3(); paAff("paralysis")
    expect(P("paralysis")).toBe(1); expect(#ataxiaTemp.tarCuresV3.calls).toBe(0)
  end)
  it("a smoke, a focus and a tree each take a called affliction that they cure", function()
    for aff, cure in pairs({ slickness = onSmokeCureV3, stupidity = onTargetFocusV3, clumsiness = onTargetTreeV3 }) do
      world("Haeron")
      cure(); now = now + 0.1; paAff(aff)
      expect(P(aff)).toBe(0.21)
    end
  end)
  it("a cure of the last target, or a line in between that cured something else, leaves the call as it was", function()
    world("Haeron")
    targetAteWrapper("kelp"); target = "Akri"; now = now + 0.1; paAff("asthma")
    expect(P("asthma")).toBe(1)
    world("Haeron")
    tarAffed("weariness", "stupidity"); targetAteWrapper("kelp"); erAff("stupidity"); now = now + 0.1; paAff("asthma")
    expect(P("asthma")).toBe(1); expect(P("stupidity")).toBe(0)
  end)
  it("a counted horror keeps its count, and a call of sensitivity takes a deafness off, late or not", function()
    world("Haeron")
    tarAffed("vertigo"); for _ = 1, 3 do unnamableHorrorRaise() end; targetAteWrapper("lobelia")
    expect(tonumber(tAffs.horror) ~= nil).toBeTrue()
    local count = tAffs.horror
    now = now + 0.1; paAff("horror")
    expect(tAffs.horror).toBe(count)
    world("Haeron")
    tarAffed("weariness"); tAffs.deafness = true; targetAteWrapper("kelp"); now = now + 0.1; paAff("prefarar")
    expect(tAffs.deafness).toBeFalse(); expect(P("sensitivity")).toBe(0)
  end)
  it("one that is weighed under 30% has its clock, and the window does not print it as given", function()
    local shown = {}
    cecho = function(text) shown[#shown + 1] = text end
    world("Haeron")
    tarAffed("paralysis"); now = now + 0.05; targetAteWrapper("bloodroot"); now = now + 0.1
    affLastConfirmedV3.paralysis, shown = nil, {}
    paAff("paralysis")
    expect(affLastConfirmedV3.paralysis).toBe(now)
    expect(table.concat(shown):find("+paralysis+", 1, true)).toBeNil()
    paAff("asthma")
    expect(table.concat(shown):find("+asthma+", 1, true) ~= nil).toBeTrue()
    cecho = quiet
  end)
  it("something else changes the branches between two late calls: the second is given as before, and so is a third", function()
    world("Haeron")
    tarAffed("weariness", "stupidity"); targetAteWrapper("kelp"); now = now + 0.05; paAff("asthma")
    erAff("stupidity"); now = now + 0.05; paAff("clumsiness"); now = now + 0.05; paAff("healthleech")
    expect(P("clumsiness")).toBe(1); expect(P("healthleech")).toBe(1); expect(P("stupidity")).toBe(0)
  end)
  it("a line that names what the eat took: a call of another affliction was no part of it, held or not", function()
    local EAT, NAMED = "herbs/002_Goldenseal_(Madness).lua", "third-person_removes/003_Remove_Madness.lua"
    for _, held in ipairs({ true, false }) do
      world("Haeron")
      if held then tarAffed("shadowmadness") end
      now = now + 0.05; expect(row(EAT, "Haeron eats a plumbum flake.")).toBeTrue()
      expect(row(NAMED, "Lucidity returns to the eyes of Haeron.")).toBeTrue()
      now = now + 0.1; paAff("impatience"); now = now + 0.05; paAff("shadowmadness")
      expect(P("impatience")).toBe(1)     -- 0.21 with nothing held, when the eat could have taken anything
      expect(P("shadowmadness")).toBe(0.31)
    end
  end)
  it("a passive, a tree or a reset between the eat and that line: the line names their work, and the eat keeps its list", function()
    local KELP, SLIME = "herbs/003_Kelp_(Unknown).lua", "The skin of Haeron ceases secreting slime."
    for _, between in ipairs({ function() row("passive_active/015_Shrugging_(Serpent).lua", "Haeron hunches his shoulders and lets out a soft hiss.") end,
      function() tBals.tree = true; row("389_Tree(U).lua", "Haeron touches a tree of life tattoo.") end }) do
      world("Haeron")
      expect(row(KELP, "Haeron eats an aurum flake.")).toBeTrue()
      local list = ataxiaTemp.tarCuresV3[1].list
      expect(ataxiaTemp.lastRandomCure ~= nil).toBeTrue()
      now = now + 0.1; between()
      expect(ataxiaTemp.lastRandomCure).toBeNil()
      row("third-person_removes/002_Remove_Rebbies.lua", SLIME)
      expect(ataxiaTemp.tarCuresV3[1].list).toBe(list); expect(#list > 5).toBeTrue()
    end
    world("Haeron")
    tarAffed("stupidity"); row("herbs/002_Goldenseal_(Madness).lua", "Haeron eats a plumbum flake.")
    resetStatesV3(); row("third-person_removes/003_Remove_Madness.lua", "Lucidity returns to the eyes of Haeron.")
    expect(P("stupidity")).toBe(0)     -- 1 when the branches from before the eat come back
  end)
  it("a focus that V3 refuses wrote no record: a line that names its work leaves the kelp's alone", function()
    world("Haeron")
    tarAffed("impatience", "lovers"); targetAteWrapper("kelp"); now = now + 0.05
    tBals.focus = true; expect(row("398_Focus_(UNK).lua", "A look of extreme focus crosses the face of Haeron.")).toBeTrue()
    expect(#ataxiaTemp.tarCuresV3).toBe(1)
    multimatches = { { "", "Haeron" }, {}, { "Haeron shakes his head and a look of clarity returns to his eyes." } }
    body("399_Focus_(known).lua")()
    expect(#ataxiaTemp.tarCuresV3[1].list > 5).toBeTrue()
  end)
  it("cuprum and argentum: the next line names what the eat took, and the eat proves no anorexia", function()
    for aff, says in pairs({ retribution = { "009_Bellwort_Cuprum", "gives a sigh of relief." },
      lovers = { "009_Bellwort_Cuprum", "shakes his head and a look of clarity returns to his eyes." },
      guilt = { "010_Lobelia", "straightens, as if some great burden had been lifted from his shoulders." },
      whisperingmadness = { "010_Lobelia", "ceases his violent trembling." } }) do
      world("Haeron")
      tarAffed(aff, "anorexia")
      multimatches = { { "", "Haeron" }, {}, { "Haeron " .. says[2] } }
      body("herbs/" .. says[1] .. ".lua")()
      expect(P(aff)).toBe(0); expect(P("anorexia")).toBe(0)
      now = now + 0.1; paAff("vertigo"); paAff(aff)
      expect(P(aff)).toBe(0.21); expect(P("vertigo")).toBe(1)
    end
  end)
  it("a reset of the target forgets his cures too", function()
    world("Haeron")
    tarAffed("weariness"); targetAteWrapper("kelp"); now = now + 0.1
    resetStatesV3(); now = now + 0.05; paAff("asthma")
    expect(P("weariness")).toBe(0); expect(P("asthma")).toBe(1)
  end)
  it("a call, then a new cure, then a call: the second is weighed with the new cure and the picture that the first left", function()
    world("Haeron")
    targetAteWrapper("kelp"); now = now + 0.1; paAff("asthma")              -- none 0.79, asthma 0.21
    now = now + 0.1; onTargetTreeV3(); now = now + 0.1; paAff("clumsiness")   -- in front of the tree 0.79: with the asthma it takes one of two
    expect(P("clumsiness")).toBe(0.29)   -- 0.79 x 0.21 / 2 + 0.21
    expect(P("asthma")).toBe(0.08)       -- 0.79 x 0.21 / 2
  end)
  it("what tarAffed does for a frozen target or a broken arm it does for a late call too", function()
    world("Haeron")
    onTargetTreeV3(); tarAffed("nocaloric"); now = now + 0.1; paAff("frozen")
    expect(P("shivering")).toBe(1); expect(P("frozen")).toBe(0)
    world("Haeron")
    onTargetTreeV3(); now = now + 0.1; paAff("brokenleftarm")
    expect(P("brokenleftarm")).toBe(1); expect(simpleAffsV3.brokenleftarm and true).toBeTrue()
  end)
  it("any order of hits, cures and calls keeps the branches a whole: their sum is 1, and no mark of ours stays in one", function()
    local seed = 7
    local function pick(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n + 1 end
    local affs = { "asthma", "clumsiness", "weariness", "paralysis", "slickness", "impatience", "stupidity", "anorexia" }
    local cures = { function() targetAteWrapper("kelp") end, function() targetAteWrapper("bloodroot") end,
      function() targetAteWrapper("goldenseal") end, onSmokeCureV3, onTargetTreeV3, onTargetFocusV3 }
    world("Haeron")
    local late, bad, real = 0, 0, ataxia_lateCallV3
    ataxia_lateCallV3 = function(aff) local took = real(aff); if took then late = late + 1 end; return took end
    for _ = 1, 600 do
      wait(pick(12) / 100)
      local what = pick(11)
      if what <= 3 then tarAffed(affs[pick(#affs)]) elseif what == 11 then erAff(affs[pick(#affs)]) elseif what <= 6 then
        if resetCureBalancesV3 then resetCureBalancesV3() end
        cures[pick(#cures)]()
      else paAff(affs[pick(#affs)]) end
      local sum = 0
      for _, s in ipairs(afflictionStatesV3) do
        sum = sum + s.prob
        for aff in pairs(s.affs) do if aff:find("^%c") then bad = bad + 1 end end
      end
      if math.abs(sum - 1) > 1e-6 then bad = bad + 1 end
      for _, aff in ipairs(affs) do if getAffProbabilityV3(aff) > 1 + 1e-6 then bad = bad + 1 end end
    end
    ataxia_lateCallV3 = real
    expect(bad).toBe(0)
    expect(late > 60).toBeTrue()
  end)
  -- Break-back: paAff without ataxia_lateCallV3; applyAffV3 without `since`; the last cure only; no share for a hit behind the cure.
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
table.contains = savedContains
if not ok then error(err, 0) end
