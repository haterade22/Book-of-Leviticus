-- test_priest_mana_2026_12_24.lua -- v4.7.849: a corrupted priest's blow kills at once while our mana is under half (mnemosyne/032).
-- The numbers are OURS, the raw record of 2026-12-24 (Serpent, ripple 60): maximum mana 15212 and 15224; the last mana before the two killing blows
-- 6754 (44%) and 7315 (48%), the lowest mana that a blow of his left alive 7875 (51.7%); one FOCUS with Savant about 1690.
-- REAL code: 032, 017 (the affixes), 008 (the holds), 009 (the ways back), 014 (the advisor), 024 (the boons' reserve), basher/016 and 018, misc_scripts/004
-- and 020, the sip order's owner with trigger 720, and the triggers 176, 177 and curing/003 with their real patterns.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local sent, said, rows, handlers = {}, {}, {}, {}
ataxia = { settings = { sipping = {}, separator = ";" }, afflictions = {}, mnemosyne = {}, vitals = {}, denizensHere = {} }
ataxiaTemp, ataxiaBasher, ataxiaWades = {}, { inMnemosyne = true, targetList = {} }, nil
gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { maxhp = "30765", maxmp = "15212" } }, Room = { Info = { num = 200, details = { "indoors" } } } }
local clock = 5000
getEpoch = function() return clock end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho = function(t) said[#said + 1] = t end
leviEcho = function(_, t) said[#said + 1] = t end
leviHighlight = function(f) said[#said + 1] = "highlight " .. f end
ataxia_decision = function(sys, act, why) rows[#rows + 1] = sys .. ": " .. tostring(act) .. ": " .. tostring(why) end
ataxia_hiddenHp = nil
registerAnonymousEventHandler = function(ev, f) handlers[ev] = handlers[ev] or f; return 1 end
killAnonymousEventHandler = function() return true end
tempTimer = function() return 1 end
killTimer = function() end
for _, f in ipairs({ "misc_scripts/005_Tower_Boons.lua", "misc_scripts/004_Retardation_Management.lua", "basher/016_Numb_Debt.lua" }) do dofile(SCR .. f) end
for _, f in ipairs({ "010_Boon_Seed", "004_Parsers", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos" }) do dofile(SCR .. "mnemosyne/" .. f .. ".lua") end
for _, f in ipairs({ "basher/001_Bashing_Functions", "basher/002_Class_Bashing", "mnemosyne/008_Explorer", "mnemosyne/009_Swarm_Tactics", "mnemosyne/017_Affix_Registry" }) do
  dofile(SCR .. f .. ".lua")
end
handlers["gmcp.Char.Vitals"] = nil
dofile(SCR .. "mnemosyne/032_Priest_Mana.lua")
local onVitals = handlers["gmcp.Char.Vitals"]
Algedonic = {}
dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/algedonic_defense_1.0/001_Anti_Priorities.lua")
deleteLine = function() end
local T720 = "src_new/triggers/levi_ataxia/for_levi/leviticus/720_Health_Mana_Prio.lua"
ataxia_sendCuringPriority = function(cmd) sent[#sent + 1] = cmd; matches = { cmd, cmd:match("%a+$") }; dofile(T720) end
local TL = dofile("src_new/tests/trigger_lib.lua")
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function game(file, text)
  local caps = TL.captures(TL.patterns(TRIG .. file), text)
  if not caps then error(file .. " does not match: " .. text, 2) end
  matches, line = caps, text
  dofile(TRIG .. file)
end
local M = ataxia.mnemosyne
local P, S = M.priest, M.swarm
M.echo = function(t) said[#said + 1] = t end
M._quiet = function() return false end
M._holdEcho = function() end
ataxia_numbDebt = function() return 0 end
local PRIEST, MAX = "a corrupted priest", 15212
local BORN = "Blinding light flashes across your vision, the sacred flames resolving into the form of a corrupted priest, mace in hand and eyes set with disgust."
local KILLS = "A terrible flash and an instant of soul searing agony herald the prayer's end. A corrupted priest's body fractures into blazing radiance streaked with something wrong, and you are wiped from Creation."

local held = {}
M._heldBoons = function() return held end
local function mana(mp, hp)
  gmcp.Char.Vitals = { hp = hp or 27100, maxhp = 30765, mp = mp, maxmp = MAX }
  ataxia.vitals = { hp = hp or 27100, maxhp = 30765, hpp = math.floor((hp or 27100) * 100 / 30765), mp = mp, maxmp = MAX }
end
local function reset(affix, here)
  sent, said, rows, held = {}, {}, {}, {}
  clock = clock + 1000
  ataxiaTemp, ataxia.priestFloor, ataxia.retardation, ataxia.slowLinesOwed, ataxia.mossRaised, ataxia.fontRaised = {}, nil, false, nil, nil, nil
  ataxia.settings.sipping, ataxia.settings.priohealth, ataxia.settings.sipOurs, ataxia.afflictions = { manaSeen = 45 }, true, nil, {} -- 45: read in a quiet moment
  ataxia.priestOwed, ataxia_saveSettings = nil, nil
  ataxiaBasher.inMnemosyne, mnemFontOfCreation = true, false
  M.run, M.map = { ripple = 60 }, { current = 200, rooms = {} }
  M.affixReset(true)
  M.onAffixesSeen({ { name = affix or "Impasse", description = "" } })
  ataxia.denizensHere = here and { [504652] = PRIEST } or {}
  mana(MAX)
  sent, said, rows = {}, {}, {}
end
local function joined() local t = table.concat(sent, "|"); sent = {}; return t end
local function saidHas(part) for _, t in ipairs(said) do if t:find(part, 1, true) then return true end end return false end

describe("the line under which the server spends no mana", function()
  it("the two affixes raise it over half on the next vitals, once, and say it once", function()
    for _, affix in ipairs({ "Heretical", "Iconoclast" }) do
      reset(affix); onVitals()
      expect(joined()).toBe("curing manathreshold 56"); expect(ataxia.priestFloor).toBe(56)
      expect(saidHas("under half mana his blow kills at once")).toBeTrue()
      onVitals(); expect(joined()).toBe("")
    end
  end)
  it("with Savant one FOCUS costs 11%: the line leaves that much, also when the boon comes later", function()
    reset("Heretical"); held = { Savant = true }; onVitals(); expect(joined()).toBe("curing manathreshold 65")
    reset("Heretical"); onVitals(); joined(); held = { Savant = true }; onVitals(); expect(joined()).toBe("curing manathreshold 65")
  end)
  it("one FOCUS from the line leaves us over half, and over the lowest mana that a blow of his left alive", function()
    reset("Heretical"); expect(P.floor() - 166 * 100 / MAX > 51.7).toBeTrue()
    held = { Savant = true }; expect(P.floor() - 1690 * 100 / MAX > 51.7).toBeTrue()
  end)
  it("no affix that calls priests: nothing goes; one seen in this ripple all the same: the line goes up", function()
    reset("Dreambound"); onVitals(); expect(joined()).toBe("")
    ataxia.denizensHere = { [1] = PRIEST }; onVitals(); expect(joined()).toBe("curing manathreshold 56")
    ataxia.denizensHere = {}; onVitals(); expect(joined()).toBe("")          -- he can come back: the whole ripple
    M.run.ripple = 61; onVitals(); expect(joined()).toBe("curing manathreshold 45")
  end)
  it("a new ripple: between GO and its WADE STATUS nothing changes, then the list decides", function()
    reset("Heretical"); onVitals(); joined()
    M.run.ripple = 61; M.affixReset(false); onVitals(); expect(joined()).toBe("")
    M.onAffixesSeen({ { name = "Heretical", description = "" } }); onVitals(); expect(joined()).toBe("")
    M.affixReset(false); M.onAffixesSeen({ { name = "Impasse", description = "" } }); onVitals(); expect(joined()).toBe("curing manathreshold 45")
    expect(ataxia.priestFloor).toBeNil()
  end)
  it("outside it comes back, to the player's own line when we know it", function()
    reset("Heretical"); onVitals(); joined(); ataxiaBasher.inMnemosyne = false; onVitals(); expect(joined()).toBe("curing manathreshold 45")
    reset("Heretical"); ataxia.settings.sipping = { chosen = { manathreshold = 30 } }; onVitals(); joined()
    ataxiaBasher.inMnemosyne = false; onVitals(); expect(joined()).toBe("curing manathreshold 30")
    reset("Heretical"); ataxia.settings.sipping = { chosen = { manathreshold = 80 } }; expect(ataxia_sipLine("manathreshold")).toBe(80) -- higher: his
  end)
  it("CURING STATUS tells his own line, but never the one that we raised", function()
    dofile(SCR .. "basher/018_Hidden_Health.lua")
    local STATUS = "curing/003_Curing_Status_Sip_Line.lua"
    reset("Impasse"); game(STATUS, "Will use mana above:       30% mana"); expect(ataxia_sipLine("manathreshold")).toBe(30)
    reset("Impasse"); game(STATUS, "Will use mana above:       45% mana"); expect(ataxia_sipLine("manathreshold")).toBe(45)
    reset("Heretical"); onVitals(); joined(); game(STATUS, "Will use mana above:       56% mana")
    ataxiaBasher.inMnemosyne = false; onVitals(); expect(joined()).toBe("curing manathreshold 45")
    -- Outside, and the game still holds ours: the order back was lost.
    said = {}
    game(STATUS, "Will use mana above:       56% mana"); expect(joined()).toBe("") -- the block can be older than our order
    clock = clock + 11
    game(STATUS, "Will use mana above:       56% mana"); expect(joined()).toBe("curing manathreshold 45"); expect(P.normal()).toBe(45)
    expect(#said).toBe(1); expect(saidHas("back to 45%")).toBeTrue()
    game(STATUS, "Will use mana above:       56% mana"); expect(joined()).toBe("") -- the gag reads each row twice
    clock = clock + 11
    game(STATUS, "Will use mana above:       45% mana"); expect(ataxia.priestOwed).toBeNil()
    clock = clock + 11
    game(STATUS, "Will use mana above:       56% mana"); expect(joined()).toBe(""); expect(P.normal()).toBe(56) -- nothing of ours is owed: his own
    ataxia_hiddenHp = nil
  end)
  it("a slow owns the curing: the line goes after it; a login sends it once more", function()
    reset("Heretical"); ataxia.retardation = true; onVitals(); expect(joined()).toBe("")
    ataxia.retardation = false; onVitals(); expect(joined()).toBe("curing manathreshold 56")
    ataxia_slowLinesAtLogin(); expect(joined():find("curing manathreshold 56", 1, true) ~= nil).toBeTrue()
    ataxiaBasher.inMnemosyne = false; ataxiaTemp.mnemOutside = true
    ataxia_slowLinesAtLogin(); expect(joined():find("curing manathreshold 45", 1, true) ~= nil).toBeTrue(); expect(ataxia.priestFloor).toBeNil()
    ataxia_slowLinesAtLogin(); expect(joined():find("curing manathreshold 45", 1, true) ~= nil).toBeTrue() -- not confirmed yet
    P.statusRow(45); ataxia_slowLinesAtLogin(); expect(joined():find("manathreshold", 1, true)).toBeNil()
  end)
end)

-- The second review of v4.7.849 (saved data): the game's row outranks our note, and the player's number is learned and comes back.
describe("the player's own mana line", function()
  local STATUS = "curing/003_Curing_Status_Sip_Line.lua"
  local row = function(n) game(STATUS, "Curing Status:"); game(STATUS, "Will use mana above:       " .. n .. "% mana") end -- the title answers the oldest ask
  local plain = send
  local function typed(n) send("curing manathreshold " .. n); joined() end
  local function fresh(affix)
    dofile(SCR .. "basher/018_Hidden_Health.lua")
    reset(affix); ataxia.settings.sipping = {}
    send = function(c) plain(c); ataxia_hiddenHpSent(c) end -- as Mudlet's sysDataSendRequest: our own sends come by here too
  end
  local function leave() ataxiaBasher.inMnemosyne = false; onVitals(); return joined() end
  -- What `levi setup sipping manathreshold <n>` does (misc_scripts/020; the real command is in test_claims_2026_12_21): the choice, then our send.
  local function setup(n)
    ataxia.settings.sipping.chosen = { manathreshold = n }
    ataxiaTemp.statusSendingOurs = true; send("curing manathreshold " .. ataxia_sipLine("manathreshold")); ataxiaTemp.statusSendingOurs = nil
  end
  local function over() send = plain; ataxia_hiddenHp = nil end
  it("a 56 or 65 of his own stays his", function()
    for _, n in ipairs({ 56, 65 }) do
      fresh("Impasse"); row(n); expect(joined()).toBe(""); expect(P.normal()).toBe(n); expect(#said).toBe(0)
    end
    over()
  end)
  it("typed before, or while ours is up: it comes back at the end, and ours goes over it meanwhile", function()
    fresh("Heretical"); typed(30); onVitals(); expect(joined()).toBe("curing manathreshold 56"); expect(P.normal()).toBe(30)
    expect(leave()).toBe("curing manathreshold 30")
    fresh("Heretical"); ataxia.settings.sipping = { chosen = { manathreshold = 45 } }; onVitals(); joined(); said = {}
    typed(30); expect(saidHas("Your mana line 30% is kept for later")).toBeTrue()
    onVitals(); expect(joined()).toBe("curing manathreshold 56"); onVitals(); expect(joined()).toBe("")
    expect(leave()).toBe("curing manathreshold 30")
    fresh("Heretical"); onVitals(); joined(); typed(70); onVitals(); expect(joined()).toBe("") -- over our floor: his
    expect(leave()).toBe("curing manathreshold 70")
    over()
  end)
  it("`levi setup sipping` sends our raised line while it is up, and that is not taken for his", function()
    fresh("Heretical"); ataxia.settings.sipping = { chosen = { manathreshold = 30 } }; onVitals(); joined()
    setup(30); expect(joined()).toBe("curing manathreshold 56")
    expect(P.normal()).toBe(30); expect(ataxia.settings.sipping.chosen.manathreshold).toBe(30); expect(leave()).toBe("curing manathreshold 30")
    fresh("Heretical"); setup(30); joined(); onVitals(); joined() -- between the affix list and the first vitals
    expect(ataxia.settings.sipping.chosen.manathreshold).toBe(30); expect(leave()).toBe("curing manathreshold 30")
    over()
  end)
  it("the very number that ours holds, typed by him: kept for later as every other", function()
    fresh("Heretical"); onVitals(); joined(); typed(56); expect(P.normal()).toBe(56); onVitals(); expect(joined()).toBe(""); expect(leave()).toBe("curing manathreshold 56")
    over()
  end)
  it("a number that he types after our ask is newer than the answer, and each new one is on the disk at once", function()
    fresh("Heretical"); ataxia.denizensHere = {}
    local saves = 0
    ataxia_saveSettings = function() saves = saves + 1 end
    onVitals(); expect(saves).toBe(1); typed(70); expect(saves).toBe(2); row(30); expect(P.normal()).toBe(70); typed(70); expect(saves).toBe(2)
    fresh("Heretical"); ataxia.denizensHere = {}; ataxia_saveSettings = function() saves = saves + 1 end
    saves = 0; onVitals(); row(30); expect(saves).toBe(2); expect(ataxia.settings.sipping.manaSeen).toBe(30)
    over()
  end)
  it("two orders lost with Savant between them: the older of our lines is not his number", function()
    fresh("Heretical"); typed(30); onVitals(); held = { Savant = true }; onVitals(); leave(); expect(ataxia.priestOwed).toBe(65)
    clock = clock + 11; row(56); expect(joined()).toBe("curing manathreshold 30"); expect(P.normal()).toBe(30)
    over()
  end)
  it("not known when a priest can come: we ask before we raise, and the answer is his line", function()
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); expect(joined()).toBe("curing status|curing manathreshold 56")
    row(65); onVitals(); expect(joined()).toBe("curing manathreshold 65"); expect(leave()).toBe("curing manathreshold 65")
    -- The answer was lost and this is the next block, 20 s later: it shows ours. A number that is not ours is his, also then.
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); joined(); clock = clock + 20; row(56); expect(P.known()).toBeNil(); expect(leave()).toBe("curing manathreshold 45")
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); joined(); clock = clock + 20; row(30); expect(P.known()).toBe(30); expect(leave()).toBe("curing manathreshold 30")
    fresh("Heretical"); ataxia.denizensHere = { [2] = "a lava wyrm" }; onVitals(); expect(joined()).toBe("curing manathreshold 56") -- a fight: no ask
    row(56); said = {}; expect(leave()).toBe("curing manathreshold 45"); expect(saidHas("yours was not known")).toBeTrue()
    fresh("Heretical"); ataxia.denizensHere = { [2] = "a lava wyrm" }; onVitals(); held = { Savant = true }; onVitals(); joined()
    clock = clock + 11; row(56); expect(P.known()).toBeNil(); onVitals(); expect(joined()).toBe("curing manathreshold 65") -- the order for 65 was lost: 56 is ours
    over()
  end)
  it("the game does not hold our line: it goes again, but not for a block that can be older than our order", function()
    fresh("Heretical"); ataxia.settings.sipping = { manaSeen = 45 }; onVitals(); joined()
    row(45); onVitals(); expect(joined()).toBe("")
    clock = clock + 11; row(30); onVitals(); expect(joined()).toBe("curing manathreshold 56"); expect(P.normal()).toBe(45)
    row(30); onVitals(); expect(joined()).toBe("")
    over()
  end)
  it("both notes are on the disk before the order goes out, and a login goes on from them", function()
    fresh("Heretical"); ataxia.settings.sipping = { manaSeen = 30 }
    local saves = {}
    ataxia_saveSettings = function(_, o) saves[#saves + 1] = tostring(ataxia.priestFloor) .. "/" .. tostring(ataxia.priestOwed) .. "/" .. #sent .. "/" .. tostring(o.keepNdb) end
    onVitals(); expect(table.concat(saves, " ")).toBe("56/nil/0/true"); joined(); saves = {}
    expect(leave()).toBe("curing manathreshold 30"); expect(table.concat(saves, " ")).toBe("nil/56/0/true")
    ataxiaTemp = {}; P.atLogin(); expect(joined()).toBe("curing manathreshold 30"); expect(ataxia.priestOwed).toBe(56) -- a lost link can have eaten it
    over()
  end)
  it("chosen while we are slowed: it goes with the other lines at the end of the slow", function()
    fresh("Impasse"); ataxia.settings.sipping = { chosen = { manathreshold = 30 } }; setNormalSip()
    expect(joined():find("curing manathreshold 30", 1, true) ~= nil).toBeTrue()
    ataxia.settings.sipping = { manaSeen = 30 }; setNormalSip(); expect(joined():find("manathreshold", 1, true)).toBeNil()
    over()
  end)
  it("a slow that ends before our first raise: the raised line that goes out then is ours, and his 30 comes back", function()
    fresh("Heretical"); ataxia.settings.sipping, ataxia.retardation = { chosen = { manathreshold = 30 } }, true
    onVitals(); expect(joined()).toBe("")
    ataxia.retardation = false; setNormalSip()
    expect(joined():find("curing manathreshold 56", 1, true) ~= nil).toBeTrue()
    expect(ataxia.settings.sipping.chosen.manathreshold).toBe(30); expect(ataxia.settings.sipping.manaSeen).toBeNil()
    expect(ataxiaTemp.statusSendingOurs).toBeNil()
    onVitals(); joined(); expect(leave()).toBe("curing manathreshold 30")
    over()
  end)
  -- The fourth review: which ask does this row answer? By the count of what was sent, not by the seconds.
  it("a block that was asked for before he typed is older than his word, also when ours is not up", function()
    fresh("Impasse"); send("curing status"); typed(70); row(45); expect(P.normal()).toBe(70)
    fresh("Impasse"); send("curing status"); row(45); typed(70); expect(P.normal()).toBe(70)
    fresh("Heretical"); onVitals(); joined(); send("curing status"); leave(); typed(30); row(56); expect(P.normal()).toBe(30); expect(ataxia.settings.sipping.manaSeen).toBe(30)
    row(56); expect(P.normal()).toBe(30); send("curing status"); row(40); expect(P.normal()).toBe(40) -- both asks were older; a newer block is read as before
    over()
  end)
  it("his own 56, or 65 with Savant, is learned from the answer to our ask", function()
    for _, c in ipairs({ { 56 }, { 65, true } }) do
      fresh("Heretical"); ataxia.denizensHere, held = {}, c[2] and { Savant = true } or {}; onVitals(); expect(joined()).toBe("curing status|curing manathreshold " .. c[1])
      row(c[1]); expect(P.known()).toBe(c[1]); expect(leave()).toBe("curing manathreshold " .. c[1])
    end
    over()
  end)
  it("only the answer to that ask: not the one after a lost link, and not our old line whose order back was lost", function()
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); expect(joined()).toBe("curing status|curing manathreshold 56")
    ataxia_clotLinkDown(); P.atLogin(); joined()
    clock = clock + 20; expect(ataxia_askCuringStatus(0)).toBeTrue(); held = { Savant = true }; onVitals(); row(56)
    expect(P.known()).toBeNil(); expect(leave()).toBe("curing status|curing manathreshold 65|curing manathreshold 45")
    fresh("Heretical"); ataxia.denizensHere, ataxia.priestOwed = {}, 56; onVitals(); row(56); expect(P.known()).toBeNil()
    over()
  end)
  it("the wade ends before the answer: the game's 45 went back, and then his own number does", function()
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); joined(); expect(leave()).toBe("curing manathreshold 45")
    row(30); expect(joined()).toBe("curing manathreshold 30"); expect(P.known()).toBe(30); row(30); expect(joined()).toBe(""); expect(ataxia.priestOwed).toBeNil()
    fresh("Heretical"); ataxia.denizensHere = {}; onVitals(); joined(); leave(); row(45); expect(joined()).toBe(""); expect(P.known()).toBe(45)
    over()
  end)
  it("a quiet moment asks for it while it is not known", function()
    fresh("Impasse"); ataxiaTemp.sipLine, ataxiaTemp.clotLine = { pct = 80 }, { n = 100 }
    expect(ataxia_curingStatusWanted()).toBeTrue(); expect(joined()).toBe("curing status")
    fresh("Impasse"); ataxiaTemp.sipLine, ataxiaTemp.clotLine, ataxia.settings.sipping = { pct = 80 }, { n = 100 }, { manaSeen = 45 }
    expect((ataxia_curingStatusWanted())).toBeFalse()
    over()
  end)
end)

describe("mana is sipped first while it is low", function()
  it("under 60% it goes first (the bar of the waits: health was sipped first at 58.5%, and the wait ended with no mana), over 66% health does again", function()
    reset("Heretical"); onVitals(); joined()
    mana(9150); onVitals(); expect(joined()).toBe("")                        -- 60.2%
    mana(9100); onVitals(); expect(joined()).toBe("curing priority mana")    -- 59.8%
    onVitals(); expect(joined()).toBe("")
    mana(9900); onVitals(); expect(joined()).toBe("")                        -- 65.1%
    mana(10100); onVitals(); expect(joined()).toBe("curing priority health"); expect(ataxia.settings.priohealth).toBeTrue()
  end)
  it("low health goes before it, but not once his next blow kills", function()
    reset("Heretical"); onVitals(); joined()
    mana(8700, 15000); onVitals(); expect(joined()).toBe("")                 -- 48% health
    mana(7800, 15000); onVitals(); expect(joined()).toBe("curing priority mana")
    reset("Heretical"); onVitals(); joined(); mana(8700); onVitals(); joined()
    mana(8700, 13800); onVitals(); expect(joined()).toBe("")                 -- 44%: it stays first until 40%
    mana(8700, 12000); onVitals(); expect(joined()).toBe("curing priority health")
  end)
  it("near half it does not change with each point; hidden mana changes nothing; a slow has the curing for itself", function()
    reset("Heretical"); onVitals(); joined(); mana(7800, 12000); onVitals(); expect(joined()).toBe("curing priority mana") -- 51%, health 39%
    mana(8300, 12000); onVitals(); expect(joined()).toBe("")                 -- 54.6%: one CLOT more or less
    mana(8400, 12000); onVitals(); expect(joined()).toBe("curing priority health")
    mana(7800, 12000); onVitals(); joined()
    clock = clock + 5; mana(0, 0); onVitals(); expect(joined()).toBe("")       -- a blackout: 0 health is not known, no reason to turn
    ataxia.afflictions = { recklessness = true }; clock = clock + 11; mana(MAX, 30765); onVitals(); expect(joined()).toBe("")
    reset("Heretical"); onVitals(); joined(); ataxia.retardation = true; mana(7800); onVitals(); expect(joined()).toBe("")
  end)
  it("no priest can come: health first at any mana; and it ends with the wade", function()
    reset("Impasse"); mana(5000); onVitals(); expect(joined()).toBe("")
    reset("Heretical"); mana(8700); onVitals(); joined(); ataxiaBasher.inMnemosyne = false; onVitals()
    local out = joined(); expect(out:find("curing priority health", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("our life while he is here", function()
  it("ten points for each point of mana over half; at 60% and more it says nothing", function()
    reset("Heretical", true)
    for _, c in ipairs({ { 6754, 1 }, { 7315, 1 }, { 7875, 17 }, { 8063, 30 }, { 8671, 70 }, { 9127, 99 }, { 9400, 100 } }) do
      mana(c[1]); expect(c[1] .. " " .. tostring(ataxia_manaIsLife())).toBe(c[1] .. " " .. c[2])
    end
    mana(7875); expect(ataxiaBasher_safeHpp()).toBe(17); expect(ataxiaBasher_safeHpp("health")).toBe(88)
  end)
  it("he is not here: only with his affix and somebody to kill, and three points later; else nothing", function()
    reset("Heretical"); mana(7600); expect(ataxia_manaIsLife()).toBeNil()                    -- 49.96%, an empty room
    ataxia.denizensHere = { [2] = "a lava wyrm" }; expect(ataxia_manaIsLife()).toBe(29)
    reset("Impasse"); ataxia.denizensHere = { [2] = "a lava wyrm" }; mana(5000); expect(ataxia_manaIsLife()).toBeNil()
    reset("Impasse", true); mana(5000); ataxiaBasher.inMnemosyne = false; expect(ataxia_manaIsLife()).toBeNil()
  end)
  it("mana that we never read says nothing: recklessness shows it full, a blackout shows 0", function()
    reset("Heretical", true); mana(7000); ataxia.afflictions = { recklessness = true }; expect(ataxia_manaIsLife()).toBeNil()
    ataxia.afflictions = {}; mana(0, 0); expect(ataxia_manaIsLife()).toBeNil(); mana(0); expect(ataxia_manaIsLife()).toBe(1)
  end)
  it("hidden while he is here: the last mana that we saw counts for 10 s, told, predicted or black, and only a real reading is kept", function()
    local real = ataxia_healthHidden
    for _, hide in ipairs({ function() ataxia.afflictions = { recklessness = true }; mana(MAX, 30765) end, function() mana(0, 0) end,
      function() ataxia_healthHidden = function() return "predicted recklessness" end; mana(MAX, 30765) end }) do
      reset("Heretical", true); mana(8000); onVitals()
      hide(); clock = clock + 9; onVitals()                                  -- the fake reading is not kept as a new one
      expect(ataxia_manaIsLife()).toBe(25); expect((S._lethalHit())).toBeTrue(); expect(P.near()).toBeTrue()
      clock = clock + 2; expect(ataxia_manaIsLife()).toBeNil()
      ataxia_healthHidden = real
    end
  end)
  it("he is near only while our mana is the lower one and under 56%", function()
    reset("Heretical", true); mana(8400); expect(P.near()).toBeTrue()        -- 55.2%: 52
    mana(8580); expect(P.near()).toBeFalse()                                 -- 56.4%: 64
    mana(8400, 12000); expect(P.near()).toBeFalse()                          -- health 39%: that is the reason to leave
  end)
  it("the words beside the number: only when it is the mana", function()
    reset("Heretical", true); mana(8400); expect(P.words()).toContain("that is our MANA, 55%")
    mana(8400, 12000); expect(P.words()).toBe(""); mana(9400); expect(P.words()).toBe("")
  end)
  it("three SURVEYs with no answer are no proof that we left: the line and the order of the sips stay", function()
    reset("Heretical"); mana(8700); onVitals(); joined()
    ataxiaBasher.inMnemosyne, ataxiaTemp.mnemLeaveGuess = false, true; onVitals(); expect(joined()).toBe("")
    ataxiaTemp.mnemLeaveGuess = nil; onVitals(); expect(joined():find("curing manathreshold 45", 1, true) ~= nil).toBeTrue()
  end)
  it("with Bravado the message says that LEVI cannot see our mana", function()
    reset("Heretical"); local real = ataxiaBasher_bravado
    ataxiaBasher_bravado = function() return true end; onVitals(); expect(saidHas("Bravado hides our mana")).toBeTrue()
    reset("Heretical"); ataxiaBasher_bravado = function() return false end; onVitals(); expect(saidHas("Bravado")).toBeFalse()
    reset("Heretical"); M._quiet = function() return true end; onVitals(); M._quiet = function() return false end
    expect(joined()).toBe("curing manathreshold 56"); expect(#said).toBe(0)
    ataxiaBasher_bravado = real
  end)
  it("with Font of Creation the lower of the two; its own hold for 90% mana does not wait for him", function()
    reset("Heretical", true); mnemFontOfCreation = true; mana(8671); expect(ataxia_manaIsLife()).toBe(57)
    mana(7875); expect(ataxia_manaIsLife()).toBe(17)
    mnemFontOfCreation = false; mana(8671); expect(M._hpHoldWaits(80)).toBe(false)
  end)
  it("his line comes before the room's list: he counts at once, for a second, in this room", function()
    reset("Impasse"); mana(7000)
    game("mnemosyne/176_Corrupted_Priest_Comes.lua", BORN)
    expect(joined()).toBe("curing manathreshold 56|curing priority mana"); expect(ataxia_manaIsLife()).toBe(1); expect((S._lethalHit())).toBeTrue()
    M.map.current = 100; expect(P.here()).toBeFalse(); M.map.current = 200; clock = clock + 1.1; expect(P.here()).toBeFalse()
  end)
  it("the lethal hit names him and our mana; not at 54%", function()
    reset("Heretical", true); mana(8000)
    local lethal, why = S._lethalHit(); expect(lethal).toBeTrue(); expect(why).toContain("our mana is 52%")
    mana(8250); expect((S._lethalHit())).toBeFalse()
  end)
  it("the killing line says what it was", function()
    reset("Heretical", true); mana(7315); onVitals(); mana(0, 0); onVitals(); said = {}
    game("mnemosyne/177_Corrupted_Priest_Kills.lua", KILLS)
    expect(said[1]).toBe("highlight danger"); expect(said[2]).toContain("(ours was 48%)")
  end)
end)

describe("the waits before a fight", function()
  it("the way back in and the hit and run wait for 60% mana, and a mana that does not rise lets go", function()
    reset("Heretical"); mana(8000, 30765); M.map.current = 100
    local bleed, once = M._bleedHold, S._sayOnce
    M._bleedHold, S._sayOnce = function() return false, 0 end, function() end
    expect(S._mayReturn()).toBeFalse()
    S._hitRun = { room = 200, kinds = {}, count = 1, landedAt = clock }
    local ready, why, final = S._hitRunReady(); expect(ready).toBeFalse(); expect(why).toContain("mana 52% of 60%"); expect(final).toBeNil()
    clock = clock + 5; mana(8500, 30765); expect(S._mayReturn()).toBeFalse()
    clock = clock + 7.9; expect(S._mayReturn()).toBeFalse()
    clock = clock + 0.2; expect(S._mayReturn()).toBeTrue(); expect(S._mayReturn()).toBeTrue()
    S._hitRun = nil
    reset("Heretical"); M.map.current = 100; mana(9200, 30765); expect(S._mayReturn()).toBeTrue()
    reset("Impasse"); M.map.current = 100; mana(5000, 30765); expect(S._mayReturn()).toBeTrue()
    M._bleedHold, S._sayOnce = bleed, once
  end)
  it("a mana that rises slowly holds us 30 s at the most", function()
    reset("Heretical"); local n = 0
    for i = 0, 40 do mana(7700 + i * 10); if P.waits() then n = n + 1 end; clock = clock + 1 end
    expect(n).toBe(30)
  end)
  it("a wait that let go is for one arrival: in the same room again it waits again; peek starts and ends nothing", function()
    reset("Heretical"); mana(8000); ataxiaTemp.mnemRoomEnteredAt = clock
    expect(P.waits(true)).toBeTrue(); expect(ataxiaTemp.mnemPriest.wait).toBeNil()
    expect(P.waits()).toBeTrue(); clock = clock + 8; expect(P.waits()).toBeFalse(); clock = clock + 20; expect(P.waits()).toBeFalse()
    ataxiaTemp.mnemRoomEnteredAt = clock + 1; clock = clock + 2; expect(P.waits()).toBeTrue()
    M.map.current = 100; clock = clock + 9; expect(P.waits()).toBeTrue()                                 -- another room
    clock = clock + 9; expect(P.waits()).toBeFalse(); M.run.ripple = 61; expect(P.waits()).toBeTrue()    -- another ripple
  end)
  -- The third review of v4.7.849: no mana elixir. Out, wait, let go, back in at the same 50%, and the first prompt in there sent us out again, for ever.
  it("mana that does not rise is no reason to keep away from a room without him, 12 s after its last rise; one that rises again is", function()
    local function there() ataxia.denizensHere = { [2] = "a lava wyrm" } end
    reset("Heretical"); there(); mana(7700); onVitals(); expect(ataxia_manaIsLife()).toBe(36)
    clock = clock + 11.9; onVitals(); expect(P.stuck()).toBeFalse(); expect(ataxia_manaIsLife()).toBe(36)
    clock = clock + 0.2; mana(7900); onVitals(); expect(P.stuck()).toBeTrue(); expect(ataxia_manaIsLife()).toBeNil() -- 1.3 points: a potash or a TRANCE, no healing
    ataxia.denizensHere = { [1] = PRIEST }; mana(7700); expect(ataxia_manaIsLife()).toBe(6); expect((S._lethalHit())).toBeTrue() -- he himself: always
    there(); mana(8300); onVitals(); expect(P.stuck()).toBeFalse(); expect(ataxia_manaIsLife()).toBe(75)                    -- a sip that works
    clock = clock + 13; mana(9200); onVitals(); expect(P.stuck()).toBeFalse(); mana(7700); onVitals(); expect(P.stuck()).toBeFalse() -- 60%: a new count
    clock = clock + 13; onVitals(); expect(P.stuck()).toBeTrue(); M.run.ripple = 61; onVitals(); expect(P.stuck()).toBeFalse()
    reset("Heretical"); there(); onVitals(); clock = clock + 13; onVitals(); mana(7700); onVitals(); expect(P.stuck()).toBeFalse() -- a full pool does not rise either
  end)
  it("a wait that let go says the same to the room behind the door: we stay in there; and the last stand does not hold our attacks for it", function()
    reset("Heretical"); M.map.current = 100; mana(7700, 30765); onVitals(); expect(P.waits()).toBeTrue()
    clock = clock + 7; mana(8010, 30765); onVitals(); expect(P.waits()).toBeTrue()          -- 2.0 points in one step: both counts start again
    clock = clock + 5; mana(7700, 30765); onVitals(); expect(P.waits()).toBeTrue(); clock = clock + 3.1; onVitals(); expect(P.stuck()).toBeFalse()
    expect(P.waits()).toBeFalse(); expect(P.stuck()).toBeTrue()                             -- let go
    M.map.current = 200; ataxia.denizensHere = { [2] = "a lava wyrm" }; onVitals(); expect(ataxia_manaIsLife()).toBeNil()
    expect((ataxiaBasher_safeHpp())).toBe(100)
  end)
  it("recklessness does not open the door that a wait holds shut, and its bounds go on", function()
    reset("Heretical"); mana(8000); onVitals(); expect(P.waits()).toBeTrue()
    ataxia.afflictions = { recklessness = true }; mana(MAX, 30765); clock = clock + 7; onVitals(); expect(P.waits()).toBeTrue()
    clock = clock + 2; expect(P.waits()).toBeFalse()
    reset("Heretical"); mana(8000); onVitals(); P.waits(); clock = clock + 7; mana(8300); P.waits()
    ataxia.afflictions = { recklessness = true }; mana(MAX, 30765); clock = clock + 7.5; expect(P.waits()).toBeTrue() -- 15 s after the start, 7.5 after the last rise
  end)
  it("a recovery ends with the mana too, and a way back in that is refused says so", function()
    local bleed, target = M._bleedHold, S.recoverTarget
    M._bleedHold, S.recoverTarget = function() return false, 0 end, 85
    reset("Heretical"); M.map.current = 100; mana(7150, 30765)
    S._said = nil; expect(S._recoverHealed()).toBeFalse(); expect(said[#said]).toContain("(the recovery) -- mana 47%")
    mana(9200, 30765); expect(S._recoverHealed()).toBeTrue()
    reset("Impasse"); M.map.current = 100; mana(7150, 30765); expect(S._recoverHealed()).toBeTrue()
    reset("Heretical"); M.map.current = 100; mana(8250, 30765); S._lockReturn = { from = 200, at = clock }
    expect(S._lockGoBack()).toBeFalse(); expect(table.concat(said, "|")).toContain("100% and mana 54% of 60% (going back in")
    reset("Heretical"); M.map.current = 100; mana(8250, 30765); ataxiaTemp.mnemOut = { stage = "healing", from = 200, at = clock, ripple = 60 }
    expect(S._outGoBack()).toBeFalse(); expect(table.concat(said, "|")).toContain("not going back in: 100% and mana 54% of 60%")
    M._bleedHold, S.recoverTarget, S._lockReturn = bleed, target, nil
  end)
  it("the hold before the next room: health first, then mana, and it says which", function()
    reset("Heretical"); mana(8000, 30765)
    local on, name, now, bar = M._spawnHold(); expect(on).toBeTrue(); expect(name).toBe("Heretical"); expect(now .. " " .. bar).toBe("52 60")
    mana(8000, 20000); local on2, _, now2 = M._spawnHold(); expect(on2).toBeTrue(); expect(now2).toBeNil()
    mana(9200, 30765); expect((M._spawnHold())).toBeFalse()
    reset("Deathmarked"); mana(5000, 30765); expect((M._spawnHold())).toBeFalse()
    for _, a in ipairs({ "Iconoclast", "Heretical" }) do reset(a); mana(MAX, 20000); expect((M._spawnHold())).toBeTrue(); mana(8000, 30765); expect((M._spawnHold())).toBeTrue() end
    local real = { M._hotSpringsBeforeStep, M._bleedHold, M._haemoHold, M._lastWordHold }
    M._hotSpringsBeforeStep, M._bleedHold, M._haemoHold, M._lastWordHold = function() end, function() end, function() end, function() end
    reset("Heretical"); mana(8000, 30765)
    local hold, why = M._engageHold("test")
    M._hotSpringsBeforeStep, M._bleedHold, M._haemoHold, M._lastWordHold = real[1], real[2], real[3], real[4]
    expect(hold).toBe("spawn"); expect(why).toContain("mana to 60% first (mana 52%)")
    expect(M._holdMet("spawn")).toBeFalse(); mana(9200, 30765); expect(M._holdMet("spawn")).toBeTrue()
  end)
end)

-- The server's line does not bind what WE cast (the second review of v4.7.849, CRITICAL): one TRANSMUTE took a Monk to 30% mana beside him.
describe("our own attacks leave the mana that his blow asks for", function()
  local real = {}
  local NAMES = { "target", "ataxiaBasher_assembleBattlerage", "mnemMasterOfFour", "infArmyOfDead", "dragonKrenindalan", "mnemSearingLight", "mnemSharpMind", "getDragonBreath" }
  local function lend(class, fn)
    for _, k in ipairs(NAMES) do real[k] = _G[k] or false end
    local st, rage = gmcp.Char.Status.class, ataxiaBasher.battlerage
    ataxiaBasher_assembleBattlerage, target, gmcp.Char.Status.class = function() return "" end, 7, class
    local okF, errF = pcall(fn)
    for _, k in ipairs(NAMES) do _G[k] = real[k] or nil end
    gmcp.Char.Status.class, ataxiaBasher.battlerage, ataxiaBasher.monkMindCrush = st, rage, nil
    if not okF then error(errF, 0) end
  end
  local function wyrms() ataxia.denizensHere = { [7] = "a lava wyrm", [8] = "a lava wyrm" } end
  local function monk(mp, hp)
    mana(mp, hp); ataxia.vitals.form, ataxia.vitals.kata, ataxia.vitals.stance, ataxia.vitals.rage, ataxia.vitals.sipbal = "Willow", 0, false, 0, false
    return tonumber(tostring(ataxiaBasher_monkBashing2()):match("transmute (%d+)"))
  end
  it("a Monk's transmute stops at the floor, 56% (65% with Savant); with no priest at `manause`, as before", function() lend("Monk", function()
    reset("Heretical"); wyrms()
    local spent = monk(12000, 15000); expect(spent).toBe(math.floor(12000 - 0.56 * MAX)); expect(12000 - spent >= 0.56 * MAX).toBeTrue()
    held = { Savant = true }; expect(monk(12000, 15000)).toBe(math.floor(12000 - 0.65 * MAX))
    held = {}; expect(monk(8500, 15000)).toBeNil(); expect(monk(7000, 15000)).toBeNil()
    reset("Impasse"); wyrms(); expect(monk(12000, 15000)).toBe(math.floor(12000 - 0.30 * MAX))
  end) end)
  -- Board q41: next door it went down to the floor of 56% too, the way in waits for 60%, and each trip waited for a mana elixir.
  it("next door a Monk's transmute never starts the wait for mana; under half health the health goes first", function() lend("Monk", function()
    local HALF = 30765 * 0.5
    local function nextDoor(mp, hp, boons)
      reset("Heretical"); M.map.current = 100; held = boons or {}
      local spent = monk(mp, hp)
      mana(mp - (spent or 0), hp + (spent or 0))
      return spent, (P.waits())
    end
    local spent, waits = nextDoor(12000, 18000); expect(spent).toBe(math.floor(12000 - 0.62 * MAX)); expect(waits).toBeFalse()
    spent, waits = nextDoor(9500, 18000); expect(spent).toBeNil(); expect(waits).toBeFalse()              -- 62.4%: nothing to give
    spent, waits = nextDoor(8900, 18000); expect(spent).toBeNil(); expect(waits).toBeTrue()               -- 58.5%: it waits already, and gives nothing away
    spent = nextDoor(12000, 12000); expect(spent).toBe(math.floor(HALF - 12000))                          -- 3,382 to the half, 2,568 over 62%
    spent = nextDoor(12000, 14000); expect(spent).toBe(math.floor(12000 - 0.62 * MAX))                    -- the half needs less than what is over 62%
    spent = nextDoor(12000, 8000); expect(spent).toBe(math.floor(12000 - 0.56 * MAX))                     -- and never under the floor
    spent = nextDoor(12000, 18000, { Savant = true }); expect(spent).toBe(math.floor(12000 - 0.65 * MAX)) -- the floor is the higher line
  end) end)
  it("with a denizen here, or where no priest can come, that line does not count; a pet of ours is no denizen", function() lend("Monk", function()
    reset("Heretical"); wyrms(); expect(monk(12000, 18000)).toBe(math.floor(12000 - 0.56 * MAX))
    reset("Impasse"); expect(monk(12000, 18000)).toBe(math.floor(12000 - 0.30 * MAX))
    reset("Heretical"); local own = ataxiaBasher_isOwnDenizen
    ataxiaBasher_isOwnDenizen = function(name) return name == "a pet" end
    ataxia.denizensHere = { [9] = "a pet" }; local spent = monk(12000, 18000)
    ataxiaBasher_isOwnDenizen = own
    expect(spent).toBe(math.floor(12000 - 0.62 * MAX))
    reset("Heretical"); ataxia.settings.sipping.manause = 70; expect(monk(12000, 18000)).toBe(math.floor(12000 - 0.70 * MAX)) -- the player's own higher line
  end) end)
  it("the hit that a hit and run keeps does not carry an older transmute", function() lend("Monk", function()
    reset("Impasse"); wyrms(); mana(12000)
    local hit, why = ataxiaBasher_refreshHit("transmute 3480;combo 7 sdk ucp ucp", clock, 7)
    expect(hit).toBe("combo 7 sdk ucp ucp"); expect(tostring(why)).toContain("transmute 3480 (made for another moment)")
  end) end)
  it("a stormhammer (1,200), Simultaneity (1,000) and mind crush (150)", function() lend("Magi", function()
    mnemMasterOfFour, ataxiaBasher.monkMindCrush = true, "on"
    for _, c in ipairs({ { ataxiaBasher_magiStormMana, 1200 }, { function() return ataxiaBasher_magiMasterOfFour(";") ~= "" end, 1000 },
      { function() return ataxiaBasher_monkMindCrush() ~= nil end, 150 } }) do
      reset("Heretical"); wyrms(); local least = math.ceil(0.56 * MAX) + c[2]
      mana(least - 1); expect(c[1]()).toBeFalse(); mana(least); expect(c[1]()).toBeTrue()
      reset("Impasse"); wyrms(); mana(least - 1); expect(c[1]()).toBeTrue()
    end
  end) end)
  it("the hands of the grave (350), the breathstorm and the lightwall: not under the floor, and the room is not marked as done", function() lend("Apostate", function()
    infArmyOfDead, dragonKrenindalan, mnemSearingLight, getDragonBreath = true, true, true, function() return "acid" end
    for i, c in ipairs({ { function() return ataxiaBasher_infGravehands(";") ~= "" end, "infTyrannyRoom" }, { ataxiaBasher_dragonStormPick, "dragonStormRoom" },
      { function() return ataxiaBasher_searingLightwall(";") ~= "" end, "lightwallRipple" } }) do
      reset("Heretical"); wyrms(); M.map.rooms, M.map.OFFSETS = { [200] = { exits = { north = 201 } } }, { north = { 0, 1 } }
      mana(8519 + 100); expect(c[1]()).toBeFalse(); expect(ataxiaTemp[c[2]]).toBeNil()
      mana(8519 + 3000); expect(i .. tostring(c[1]())).toBe(i .. "true")
      reset("Impasse"); wyrms(); M.map.rooms, M.map.OFFSETS = { [200] = { exits = { north = 201 } } }, { north = { 0, 1 } }; mana(8519 + 100); expect(c[1]()).toBeTrue()
    end
  end) end)
end)

-- The third review of v4.7.849: the spenders that the second one did not name. All costs are BASE.
describe("the rest of our own spenders ask the same floor", function()
  local real = {}
  local NAMES = { "target", "ataxiaBasher_assembleBattlerage", "getDragonBreath", "mnemWintersHeart", "infNecroticAura", "mnemDeadBreath", "dragonMightSycaerunax", "dragonKrenindalan",
    "ataxiaBasher_validTargets", "stormhammerTargets", "ataxiaBasher_stormhammer", "ataxiaBasher_belchAffordable", "ataxiaBasher_deadBreathBelch" }
  local function lend(class, fn)
    for _, k in ipairs(NAMES) do real[k] = _G[k] or false end
    local st, rage, was = gmcp.Char.Status.class, ataxiaBasher.battlerage, { ataxiaBasher.dragonBlast, ataxiaBasher.stormhammer, ataxiaBasher.shielded, ataxiaBasher.enabled }
    ataxiaBasher_assembleBattlerage, target, gmcp.Char.Status.class = function() return "" end, 7, class
    local okF, errF = pcall(fn)
    for _, k in ipairs(NAMES) do _G[k] = real[k] or nil end
    gmcp.Char.Status.class, ataxiaBasher.battlerage = st, rage
    ataxiaBasher.dragonBlast, ataxiaBasher.stormhammer, ataxiaBasher.shielded, ataxiaBasher.enabled = was[1], was[2], was[3], was[4]
    if not okF then error(errF, 0) end
  end
  local function wyrms(n) ataxia.denizensHere = {}; for i = 7, 6 + (n or 2) do ataxia.denizensHere[i] = "a lava wyrm" end end
  local FLOOR = math.ceil(0.56 * MAX)
  it("deepfreeze (500) and the deathaura (300)", function() lend("Infernal", function()
    mnemWintersHeart, infNecroticAura = true, true
    for _, c in ipairs({ { function() return ataxiaBasher_winterDeepfreeze(";") end, 500 }, { function() return ataxiaBasher_infDeathaura(";") end, 300 } }) do
      reset("Heretical"); wyrms(); mana(FLOOR + c[2] - 1); expect(c[1]()).toBe(""); expect(ataxiaTemp.infDeathauraAt).toBeNil()
      mana(FLOOR + c[2]); expect(c[1]() ~= "").toBeTrue()
      reset("Impasse"); wyrms(); mana(FLOOR); expect(c[1]() ~= "").toBeTrue()
    end
  end) end)
  it("a Dragon's blast needs the summon behind it: gut under the floor; a shield is still blasted, without that summon", function() lend("Black Dragon", function()
    getDragonBreath, ataxiaBasher.dragonBlast = function() return "acid" end, true
    ataxiaBasher.battlerage = { ["Black Dragon"] = { raze = "dragontax 7" } }
    local function round(breath, mp) mana(mp); ataxia.vitals.rage, ataxia.defences = 0, { dragonbreath = breath }; return ataxiaBasher_dragonBashing() end
    reset("Heretical"); wyrms()
    expect(round(true, FLOOR + 300)).toContain("blast 7;summon acid")
    expect(round(true, FLOOR + 299)).toContain("gut 7"); expect(round(true, FLOOR + 299):find("summon", 1, true)).toBeNil()
    expect(round(nil, FLOOR + 600)).toContain("summon acid;blast 7;summon acid"); expect(round(nil, FLOOR + 599)).toContain("gut 7")
    ataxiaBasher.shielded = true
    expect(round(true, FLOOR)).toContain("blast 7"); expect(round(true, FLOOR):find("summon", 1, true)).toBeNil()
    ataxiaBasher.shielded, dragonMightSycaerunax = false, true                     -- the breath stays: a blast costs nothing
    expect(round(true, FLOOR)).toContain("blast 7"); expect(round(nil, FLOOR + 299)).toContain("gut 7")
    dragonMightSycaerunax = nil; reset("Impasse"); wyrms(); expect(round(true, FLOOR)).toContain("blast 7;summon acid")
  end) end)
  -- The fourth review: the kept hit is a text of another moment. After a shield round (`blast 7` alone) the next trips blasted with no breath.
  it("the Dragon's kept blast brings the summons that it needs now, and is gut under the floor", function() lend("Black Dragon", function()
    getDragonBreath = function() return "acid" end
    local function kept(text, breath, mp) mana(mp); ataxia.defences = { dragonbreath = breath }; return ataxiaBasher_refreshHit(text, clock, 7) end
    reset("Heretical"); wyrms()
    for _, text in ipairs({ "blast 7", "blast 7;summon acid", "summon acid;blast 7;summon acid" }) do
      expect((kept(text, nil, FLOOR + 600))).toBe("summon acid;blast 7;summon acid"); expect((kept(text, true, FLOOR + 300))).toBe("blast 7;summon acid")
      local hit, why = kept(text, true, FLOOR + 299); expect(hit).toBe("gut 7"); expect(tostring(why)).toContain("a corrupted priest can come")
      expect((kept(text, nil, FLOOR + 599))).toBe("gut 7")
    end
    expect((kept("incantation 7", true, FLOOR + 249))).toBe("gut 7"); expect((kept("incantation 7", true, FLOOR + 250))).toBe("incantation 7")
    expect((kept("dragonspark;rend 7", true, FLOOR))).toBe("dragonspark;rend 7")
    -- A kept storm: 4.7.849 took its summon away, and each way in sent a storm with no breath.
    for _, text in ipairs({ "breathstorm", "summon acid;breathstorm" }) do
      expect((kept(text, nil, FLOOR + 700))).toBe("summon acid;breathstorm"); expect((kept(text, true, FLOOR + 400))).toBe("breathstorm")
      expect((kept(text, nil, FLOOR + 699))).toBe("gut 7"); expect((kept(text, true, FLOOR + 399))).toBe("gut 7")
    end
    dragonMightSycaerunax = true; expect((kept("blast 7", true, FLOOR))).toBe("blast 7"); dragonMightSycaerunax = nil
    reset("Impasse"); wyrms(); expect((kept("blast 7;summon acid", true, 100))).toBe("blast 7;summon acid")
    expect((kept("summon acid;breathstorm", nil, 100))).toBe("summon acid;breathstorm")
  end) end)
  it("a Dragon's incantation (250), chosen or with Spark Extant: rend or gut under the floor, not the jab", function() lend("Black Dragon", function()
    getDragonBreath, ataxiaBasher.dragonBlast = function() return "acid" end, true
    ataxiaBasher.battlerage = { ["Black Dragon"] = { raze = "dragontax 7" } }
    local function round(mp, wp) mana(mp); ataxia.vitals.rage, ataxia.vitals.wpp, ataxia.defences = 0, wp, { dragonbreath = true }; return ataxiaBasher_dragonBashing() end
    ataxiaBasher.dragonIncant = true
    reset("Heretical"); wyrms(); expect(round(FLOOR + 299)).toContain("incantation 7"); expect(round(FLOOR + 249)).toContain("gut 7")
    expect(round(FLOOR + 249, 4)).toContain("jab 7") -- 5% willpower and less: the jab, as before
    ataxiaBasher.dragonIncant, dragonSparkExtant = nil, true
    expect(round(FLOOR + 250)).toContain("incantation 7"); expect(round(FLOOR + 249)).toContain("gut 7")
    reset("Impasse"); wyrms(); expect(round(1000)).toContain("incantation 7")
    dragonSparkExtant = nil
  end) end)
  it("a Magi's hellfumes (200), quake and flood (250), and the flood's first pick is not stamped", function() lend("Magi", function()
    for _, c in ipairs({ { "mnemEvocationFire", ataxiaBasher_magiHellfumes, 200 }, { "mnemEvocationEarth", ataxiaBasher_magiQuake, 250 }, { "mnemEvocationWater", ataxiaBasher_magiFlood, 250 } }) do
      _G[c[1]] = true
      reset("Heretical"); wyrms(); mana(FLOOR + c[3] - 1); expect(c[2](";")).toBe(""); expect(ataxiaTemp.floodFirstPickAt).toBeNil()
      mana(FLOOR + c[3]); expect(c[2](";") ~= "").toBeTrue()
      reset("Impasse"); wyrms(); mana(1000); expect(c[2](";") ~= "").toBeTrue()
      _G[c[1]] = nil
    end
  end) end)
  it("a Monk with `crushbash`: the combo of his spec under the floor; with no spec to be read the mind crush goes on", function() lend("Monk", function()
    local function monk(mp, form)
      mana(mp); ataxia.vitals.form, ataxia.vitals.kata, ataxia.vitals.stance, ataxia.vitals.rage, ataxia.vitals.sipbal = form, 0, false, 0, false
      return tostring(ataxiaBasher_monkBashing2())
    end
    ataxia.settings.crushbash = true
    reset("Heretical"); wyrms(); expect(monk(FLOOR + 150, "Willow")).toContain("mind crush 7")
    local low = monk(FLOOR + 149, "Willow"); expect(low:find("mind crush", 1, true)).toBeNil(); expect(low).toContain("combo 7")
    expect(monk(FLOOR + 149, nil)).toContain("mind crush 7")
    reset("Impasse"); wyrms(); expect(monk(1000, "Willow")).toContain("mind crush 7")
    ataxia.settings.crushbash = nil
  end) end)
  it("the hands of the grave (350) are in no kept hit, at any mana: they stand once in a room (q37), and his swing goes", function() lend("Apostate", function()
    reset("Heretical"); wyrms()
    for _, mp in ipairs({ FLOOR + 349, FLOOR + 350, 9000 }) do
      mana(mp); expect((ataxiaBasher_refreshHit("decay 7;summon hands of the grave", clock, 7))).toBe("decay 7;deadeyes 7 bleed bleed")
    end
  end) end)
  it("a breathstorm with the breath down pays for the summon before it", function() lend("Black Dragon", function()
    getDragonBreath, dragonKrenindalan = function() return "acid" end, true
    local function goes(breath, mp) reset("Heretical"); wyrms(3); mana(mp); ataxia.defences = { dragonbreath = breath }; return ataxiaBasher_dragonStormPick() end
    expect(goes(true, FLOOR + 400)).toBeTrue(); expect(goes(true, FLOOR + 399)).toBeFalse()
    expect(goes(nil, FLOOR + 700)).toBeTrue(); expect(goes(nil, FLOOR + 699)).toBeFalse()
  end) end)
  it("the belch: 200 and a tenth, not down to the 50% where he kills", function() lend("Infernal", function()
    dofile(SCR .. "basher/014_Dead_Breath.lua")
    mnemDeadBreath, ataxiaBasher.enabled = true, true
    reset("Heretical"); wyrms(); mana(math.floor(0.615 * MAX)); expect(ataxiaBasher_deadBreathBelch(";")).toBe("")
    mana(math.ceil(0.66 * MAX) + 200); expect(ataxiaBasher_deadBreathBelch(";")).toBe("belch;")
    mana(math.floor(0.615 * MAX)); expect(ataxiaBasher_deadBreathBelch(";")).toBe("") -- the replay asks too
    reset("Impasse"); wyrms(); mana(math.floor(0.615 * MAX)); expect(ataxiaBasher_deadBreathBelch(";")).toBe("belch;")
  end) end)
  it("the hit that a hit and run keeps: a stormhammer becomes the staffcast, the others stay out", function() lend("Magi", function()
    dofile(SCR .. "basher/014_Dead_Breath.lua")
    reset("Heretical"); wyrms(3); mana(FLOOR + 1199)
    local hit, why = ataxiaBasher_refreshHit("wield left staff;cast stormhammer at 7 and 8 and 9", clock, 7)
    expect(hit).toBe("wield left staff;staff cast horripilation at 7"); expect(tostring(why)).toContain("a corrupted priest can come")
    mana(FLOOR + 1200); expect((ataxiaBasher_refreshHit("cast stormhammer at 7 and 8 and 9", clock, 7))).toBe("cast stormhammer at 7 and 8 and 9")
    mana(FLOOR + 499); expect((ataxiaBasher_refreshHit("simultaneity", clock, 7))).toBeNil(); expect((ataxiaBasher_refreshHit("cast deepfreeze", clock, 7))).toBeNil()
    expect((ataxiaBasher_refreshHit("belch", clock, 7))).toBeNil(); mana(12000); expect((ataxiaBasher_refreshHit("belch", clock, 7))).toBe("belch")
    reset("Impasse"); wyrms(3); mana(FLOOR); expect((ataxiaBasher_refreshHit("cast stormhammer at 7 and 8 and 9", clock, 7))).toBe("cast stormhammer at 7 and 8 and 9")
  end) end)
  it("three listed targets (`abshuse`): the real round casts the stormhammer only with the mana for it, else the staffcast", function() lend("Magi", function()
    ataxiaBasher_validTargets, stormhammerTargets, ataxiaBasher.stormhammer, ataxiaBasher_stormhammer = function() return 3 end, { 7, 8, 9 }, true, function() end
    local function round(mp) mana(mp); ataxia.vitals.rage = 0; return ataxiaBasher_magiBashing() end
    reset("Heretical"); wyrms(3)
    expect(round(FLOOR + 1200)).toContain("cast stormhammer at 7 and 8 and 9"); expect(round(FLOOR + 1199)).toContain("staff cast horripilation at 7")
    local why, skips = ataxiaWhy, {} -- the decision log names the mana, not the targets
    ataxiaWhy = setmetatable({ live = function() return true end, skip = function(rung, text) skips[rung] = text end }, { __index = function() return function() end end })
    round(FLOOR + 1199); expect(tostring(skips.stormhammer)).toBe("its 1200 mana would cross the floor")
    ataxiaBasher_validTargets = function() return 2 end; round(FLOOR + 1199); expect(tostring(skips.stormhammer)).toBe("fewer than 3 valid targets here")
    ataxiaBasher_validTargets = function() return 3 end; ataxiaWhy = why
    reset("Impasse"); wyrms(3); expect(round(FLOOR)).toContain("cast stormhammer at 7 and 8 and 9")
  end) end)
  it("affixes not known yet, our line up (a restart in the middle of a ripple): our attacks keep the floor as the server does", function()
    reset("Heretical"); onVitals(); expect(ataxia.priestFloor).toBe(56)
    M.run.ripple = 61; M.affixReset(false); expect(P.may()).toBeNil(); expect(P.holds()).toBeTrue()
    expect((select(2, ataxia_manaKeep()))).toBe(56)
    ataxia.priestFloor = nil; expect(P.holds()).toBeFalse(); expect((select(2, ataxia_manaKeep()))).toBe(30)
  end)
  it("the wand of reflection reads health, not mana", function() lend("Runewarden", function()
    reset("Heretical", true); mana(7700, 30765); expect(ataxiaBasher_safeHpp() < 10).toBeTrue()
    ataxiaBasher.wandReflection, ataxiaBasher.wandId, ataxia.wandReflectionThreshold = true, "wand1", 10
    pcall(ataxiaBasher_assembleAttack); expect(joined():find("point wand1", 1, true)).toBeNil(); expect(ataxiaTemp.wandReflectActive).toBeNil()
    mana(7700, 2000); pcall(ataxiaBasher_assembleAttack); expect(joined()).toContain("point wand1 at me")
    ataxiaBasher.wandReflection, ataxiaBasher.wandId, ataxia.wandReflectionThreshold = nil, nil, nil
  end) end)
end)

describe("what heals health or stops blows is not spent for mana", function()
  it("no bloodshield for low mana: at full health with one lava wyrm, or with the priest; low health raises it", function()
    local useless, info = ataxiaBasher_bloodshieldUseless, ataxiaBasher_infoHp
    ataxiaBasher_bloodshieldUseless, ataxiaBasher_infoHp = function() return nil end, nil
    reset("Heretical", true); mana(8000, 30765); expect(ataxiaBasher_safeHpp()).toBe(25)
    expect(ataxiaBasher_bloodshieldFight(1, 1, false, nil)).toBeNil()
    mana(8000, 15000); expect(ataxiaBasher_bloodshieldFight(1, 1, false, nil)).toBe("48% health against 1")
    ataxiaBasher_bloodshieldUseless, ataxiaBasher_infoHp = useless, info
  end)
  it("the tincture reads health and Font's mana; so does the kind \"blows\"", function()
    reset("Heretical", true); mana(8000); expect(ataxiaBasher_safeHpp()).toBe(25); expect(ataxiaBasher_safeHpp("blows")).toBe(88)
    mnemFontOfCreation = true; expect(ataxiaBasher_safeHpp("blows")).toBe(52); mnemFontOfCreation = false
    local was = { mnemVitalisingTincture, M.tinctureCmd }
    mnemVitalisingTincture, M.tinctureCmd = true, "drink tincture"
    expect(S._maybeTincture(25)).toBeFalse(); expect(joined()).toBe("")
    mana(8000, 6000); expect(S._maybeTincture(19)).toBeTrue(); expect(joined()).toBe("drink tincture")
    mnemVitalisingTincture, M.tinctureCmd = was[1], was[2]
  end)
  it("the ride home, once a ripple: not because a priest COULD come; with him here, or at low health, it goes", function()
    reset("Heretical"); ataxia.denizensHere = { [2] = "a lava wyrm" }; mana(7600); expect(ataxia_manaIsLife()).toBe(29); expect(S._rideWorth()).toBeFalse()
    mana(7600, 6000); expect(S._rideWorth()).toBeTrue()
    reset("Heretical", true); mana(7600); expect(S._rideWorth()).toBeTrue()
    reset("Impasse"); mana(7600); expect(S._rideWorth()).toBeTrue()
    local real = { S._seclusionReady, S._panicHpHit }
    S._seclusionReady, S._panicHpHit = function() return true, "raido" end, function() return true end
    reset("Heretical"); ataxia.denizensHere = { [2] = "a lava wyrm" }; mana(7600); expect(S._maybeSeclusion(29)).toBeFalse(); expect(ataxiaTemp.raidoUsed).toBeNil()
    local keep, undone = { S.state, S.recoverGround, S._retreatInFlight, S._moveWatch, S._undoPanic, S.moveLocked }, 0
    S.state, S.recoverGround, S._moveWatch = "recovering", true, { before = {} }
    S._retreatInFlight, S.moveLocked, S._undoPanic = function() return true end, function() return false end, function() undone = undone + 1 end
    local ride, why = S._rideNotTumble(29)
    S.state, S.recoverGround, S._retreatInFlight, S._moveWatch, S._undoPanic, S.moveLocked = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6]
    expect(ride).toBeFalse(); expect(why).toBe("no ride for this"); expect(undone).toBe(0) -- the tumble that waits stays ours
    S._seclusionReady, S._panicHpHit = real[1], real[2]
  end)
  it("no stand behind a shield or a reflection takes the place of the step out, and one that holds ends", function()
    dofile(SCR .. "basher/017_Magi_Reflection.lua")
    reset("Heretical", true); mana(8000); ataxiaBasher.enabled = true
    local ok1, why = ataxiaBasher_safeStandBegin(25); expect(ok1).toBeFalse(); expect(why).toContain("a corrupted priest is here and our mana is near half")
    ataxiaTemp.lastStandAt, ataxiaTemp.lastStandSafe = clock, true
    expect(ataxiaBasher_safeStand(25)).toBeNil(); expect(ataxiaTemp.lastStandAt).toBeNil()
    local class = gmcp.Char.Status.class
    gmcp.Char.Status.class = "Magi"
    local hold, rwhy = ataxiaBasher_magiReflectHolds(25); expect(hold).toBeFalse(); expect(rwhy).toBe("a corrupted priest is here and our mana is near half: we leave")
    mana(9400); local _, other = ataxiaBasher_magiReflectHolds(88); expect(tostring(other):find("near half", 1, true)).toBeNil()
    local _, w2 = ataxiaBasher_safeStandBegin(88); expect(tostring(w2):find("near half", 1, true)).toBeNil()
    gmcp.Char.Status.class, ataxiaBasher.enabled = class, nil
  end)
end)

describe("the boons", function()
  it("Savant costs points and warns, not when we hold it", function()
    M.history = { boonLibrary = M.BOON_SEED }
    M.boonInfo = function(name) return M.BOON_SEED[name] end
    local c = { class = "Serpent", held = {}, immune = {}, cats = {}, resists = {}, permanent = {}, ripple = 31 }
    local r = M.scoreBoon("Savant", c, M.BOON_WEIGHTS)
    expect(table.concat(r.flags, " ")).toContain("a corrupted priest (ripple 60+) kills at once"); expect(r.blocked).toBeNil()
    c.held = { Savant = true }
    local r2 = M.scoreBoon("Savant", c, M.BOON_WEIGHTS)
    expect(r2.score - r.score).toBe(25)
    expect(table.concat(r2.flags, " "):find("corrupted priest", 1, true)).toBeNil()
  end)
  it("Pure Mana warns a Magi, whose staffcast it is, and nobody else; no points", function()
    M.history = { boonLibrary = M.BOON_SEED }
    M.boonInfo = function(name) return M.BOON_SEED[name] end
    local function flags(class, has)
      local c = { class = class, held = has or {}, immune = {}, cats = {}, resists = {}, permanent = {}, ripple = 31 }
      return table.concat(M.scoreBoon("Pure Mana", c, M.BOON_WEIGHTS).flags, " ")
    end
    expect(flags("magi")).toContain("each staffcast costs 5% of your mana")
    expect(flags("serpent"):find("staffcast", 1, true)).toBeNil(); expect(flags("magi", { ["Pure Mana"] = true }):find("staffcast", 1, true)).toBeNil()
  end)
  -- A boon's own command leaves the raised line too: test_boon_use_2026_12_15. `levi setup sipping manathreshold`: test_claims_2026_12_21.
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
