-- test_rescues_now_2026_12_24.lua -- the rescues that go while no round goes (basher/024, board q31).
--
-- The class round and its riders are built inside ataxiaBasher_attack, which returns at each hold before it builds anything. These tests run the
-- REAL dispatchers (genrunning/004) with the real orders (basher/002, 010, 024) in each hold, and see what leaves for the game.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local R = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TR = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

-- One Lua state for all test files: what this file replaces goes back at its end.
local NAMES = { "ataxia", "ataxiaBasher", "ataxiaTemp", "ataxiaTables", "gmcp", "ldm", "mmp", "send", "getEpoch", "target", "blademaster", "haveWord",
  "ataxiaBasher_tryAttack", "ataxiaBasher_syncLineTriggers", "ataxiaBasher_dsAlert", "ataxia_decision", "ataxia_fullHealSent", "ataxia_escapeOwnsEq",
  "ataxia_healthHidden", "ataxiaBasher_safeHp", "ataxiaBasher_safeHpp", "ataxia_manaKeep", "ataxia_paused", "ataxiaBasher_towerBoon", "ataxiaEcho",
  "ataxiaBasher_recklessRage", "ataxiaBasher_assembleBattlerage", "mnemBravado", "mnemSharpMind", "autoHarvesting", "autoExtracting", "matches",
  "ataxia_depthswalkerReset", "getAgeColour", "ataxiaBasher_towerJokerDone", "ataxia_satiationTick", "ataxia_fontMana", "tempTimer", "killTimer" }
local keep = {}
for _, n in ipairs(NAMES) do keep[n] = _G[n] end

ataxia = ataxia or {}
ataxia.settings = ataxia.settings or { separator = ";" }
ataxiaBasher, ataxiaTemp = {}, {}
dofile(R .. "basher/001_Bashing_Functions.lua")
dofile(R .. "basher/002_Class_Bashing.lua")
dofile(R .. "basher/010_Mnemosyne_Legend_Deck.lua")
dofile(R .. "basher/024_Rescues_Now.lua")
dofile(R .. "genrunning/004_Autobashing_Functions.lua")

local sent, clock, rounds, owns, denizens, rows, timers
local function setup(class, hpp)
  sent, clock, rounds, owns, denizens, rows, timers = {}, 1000, 0, nil, 1, {}, {}
  tempTimer = function(s, f) timers[#timers + 1] = { s = s, f = f }; return #timers end
  killTimer = function(id) timers[id] = false end
  ataxia_satiationTick, ataxia_fontMana = nil, nil
  ataxia = {
    settings = { separator = ";", sipping = { transmuteat = 70, transmuteto = 99, manause = 30 } },
    vitals = { hpp = hpp, hp = hpp * 100, maxhp = 10000, mp = 9000, maxmp = 10000, sipbal = false, rage = 0, stance = "Horse" },
    afflictions = {}, defences = {},
    mnemosyne = { run = {}, _denizenCount = function() return denizens end },
  }
  ataxiaBasher.enabled, ataxiaBasher.inMnemosyne, ataxiaBasher.paused, ataxiaBasher.mnemLdeck.enabled = true, true, nil, true
  ataxiaBasher.phoenixAt, ataxiaBasher.phoenixTowerAt, ataxiaBasher.dwThiSpokenAt = nil, nil, nil
  -- The list came, and balance, equilibrium and our body have been free for 10 s.
  ataxiaTemp = { ldeckListAt = 990, ldeckListed = { Morimbuul = true, Maran = true }, queueFreeAt = 990 }
  ataxiaTables = { depthswalker = { wordBal = true, abilities = { thi = true } } }
  gmcp = { Char = { Status = { class = class }, Vitals = { bal = "1", eq = "1" } }, Room = { Info = { num = 5 } } }
  ldm = { deck = { Morimbuul = { charges = 3 }, Maran = { charges = 2 } }, db = { Morimbuul = {}, Maran = {} },
    getCharges = function(k) return ldm.deck[k] and ldm.deck[k].charges or 0 end, matchFullName = function(n) return ldm.db[n] and n or nil end }
  mmp = { speedWalkCounter = 0, paused = false }
  target, mnemBravado, mnemSharpMind = 7, nil, nil
  send = function(c) sent[#sent + 1] = c end
  getEpoch = function() return clock end
  haveWord = function(w) return ataxiaTables.depthswalker.abilities[w] == true end
  ataxiaBasher_tryAttack = function() rounds = rounds + 1 end
  ataxiaBasher_syncLineTriggers, ataxiaBasher_dsAlert, ataxia_healthHidden, ataxiaBasher_safeHp, ataxiaBasher_safeHpp = nil, nil, nil, nil, nil
  ataxiaBasher_recklessRage, autoHarvesting, autoExtracting, ataxia_fullHealSent = nil, nil, nil, nil
  ataxia_decision = function(_, what, why) rows[#rows + 1] = what .. ": " .. why end
  ataxia_escapeOwnsEq = function() if owns then return true, "test", owns end return false end
  ataxia_paused = function() return false end
  ataxiaBasher_towerBoon = function(f) return f == true end
end
local function line() return table.concat(sent, "|") end
local function tick(s) clock = clock + (s or 0); ataxiaBasher_gmcpDispatch() end
local function web(name) ataxia.afflictions[name or "webbed"] = true; tick(0.1) end
local function free(name) ataxia.afflictions[name or "webbed"] = nil; tick(0.1) end
local function rest() tick(0.5) end                                          -- what waited in the game's queue has run
local function ring()                                                        -- the game is silent, and our timers end
  clock = clock + 0.55
  for i = 1, #timers do local t = timers[i]; if t then timers[i] = false; t.f() end end
end

-- Runs a trigger's real body with the captures of its real pattern.
local function game(path, text)
  matches = assert(TL.captures(TL.patterns(TR .. path), text), path .. " does not take: " .. text)
  dofile(TR .. path)
end

-- What makes ataxiaBasher_attack return before it builds the round, and what it leaves in the game's queue.
local HOLDS = {
  { "escape mode", function() ataxiaTemp.escapeMode = true; owns = "escape" end },
  { "the swarm hold", function() ataxiaTemp.swarmHold = true end },
  { "a last stand", function() ataxiaTemp.lastStand = true; owns = "stand" end },
  { "danger wait, dying fast", function() owns = "dying" end },
  { "a pause of the basher in the tower", function() ataxiaBasher.paused = true end },
  { "a flee", function() ataxiaTemp.bashFlee = true end },
  { "the walk back from a flee", function() ataxiaTemp.fleeReturning = true end },
}

describe("each rescue goes at once in each hold, directly, with no clear of the queue", function()
  local RESCUES = {
    { "Blademaster", 20, "shin phoenix", function() blademaster = { getShin = function() return 80 end } end },
    { "Depthswalker", 20, "intone thi" },
    { "Monk", 40, "transmute 5900" },
    { "Runewarden", 60, "ldeck draw morimbuul", function() web(); free(); rest() end },
  }
  for _, hold in ipairs(HOLDS) do
    for _, r in ipairs(RESCUES) do
      it(r[3] .. " in " .. hold[1], function()
        setup(r[1], r[2]); hold[2]()
        if r[4] then r[4]() end
        tick()
        expect(line()).toBe(r[3])
      end)
    end
  end

  it("Maran in the holds in which we stay in the room, and not on a way out", function()
    local stays = { ["the swarm hold"] = true, ["a last stand"] = true, ["danger wait, dying fast"] = true, ["a pause of the basher in the tower"] = true }
    for _, hold in ipairs(HOLDS) do
      setup("Runewarden", 20); hold[2](); tick()
      expect(hold[1] .. ": " .. line()).toBe(hold[1] .. ": " .. (stays[hold[1]] and "ldeck draw maran" or ""))
    end
    for _, kind in ipairs({ "pull", "tumble", "retreat", "player", "panic" }) do
      setup("Runewarden", 20); owns = kind; tick()
      expect(line()).toBe("")
    end
  end)

  it("on the prompt as well, before its own pauses", function()
    setup("Monk", 100); tick(); expect(line()).toBe("")
    ataxia.vitals.hp, ataxia.vitals.hpp, ataxiaBasher.paused = 4000, 40, true
    ataxiaBasher_patterns()
    expect(line()).toBe("transmute 5900")
    expect(rounds).toBe(1)
  end)

  it("never while the player has paused the whole system, or with the basher off", function()
    for _, class in ipairs({ "Blademaster", "Depthswalker", "Monk", "Runewarden" }) do
      setup(class, 15); blademaster = { getShin = function() return 80 end }
      ataxia_paused = function() return true end
      tick(); ataxiaBasher_patterns(); expect(line()).toBe("")
      ataxia_paused = function() return false end
      ataxiaBasher.enabled = false; tick(); ataxiaBasher_patterns(); expect(line()).toBe("")
    end
  end)

  it("in aeon one command a turn: the word goes, and the card waits", function()
    setup("Depthswalker", 15); ataxia.afflictions.aeon = true
    tick(); expect(line()).toBe("intone thi")
  end)
end)

describe("the Monk's transmute beside the queue", function()
  it("needs balance and equilibrium: without one of them nothing, for the game would queue it", function()
    for _, k in ipairs({ "bal", "eq" }) do
      setup("Monk", 40); gmcp.Char.Vitals[k] = "0"
      for _ = 1, 30 do tick(0.1) end
      expect(line()).toBe("")
      gmcp.Char.Vitals[k] = "1"; tick(); expect(line()).toBe("")
      rest(); expect(line()).toBe("transmute 5900")
    end
  end)

  it("once a second until our health has it, and never under the mana floor", function()
    setup("Monk", 40)
    for _ = 1, 9 do tick(0.1) end
    expect(line()).toBe("transmute 5900")
    ataxia.vitals.hp, ataxia.vitals.hpp, ataxia.vitals.mp = 9900, 99, 3100
    tick(1); expect(#sent).toBe(1)
    ataxia.vitals.hp, ataxia.vitals.hpp = 3000, 30; tick(1); expect(#sent).toBe(1)  -- 100 over the floor is not worth it
    ataxia.vitals.mp = 3500; tick(1); expect(sent[2]).toBe("transmute 500")
  end)

  it("the sip goes first, and hidden health or a blackout stops it, as in the round", function()
    setup("Monk", 40); ataxia.vitals.sipbal = true; tick(); expect(line()).toBe("")
    ataxia.vitals.sipbal = nil; tick(); expect(line()).toBe("")
    ataxia.vitals.sipbal = false; ataxia_healthHidden = function() return "Bravado" end; tick(); expect(line()).toBe("")
    ataxia_healthHidden = nil; ataxia.vitals.hp = 0; tick(); expect(line()).toBe("")
    ataxia.vitals.hp = nil; tick(); expect(line()).toBe("")               -- the first reading of a session
    ataxia.vitals.hp = 4000; tick(); expect(line()).toBe("transmute 5900")
  end)

  it("not entangled, paralysed, asleep, in aeon or as another class", function()
    for _, a in ipairs({ "webbed", "entangled", "impaled", "transfixation", "paralysis", "sleeping", "aeon", "retardation" }) do
      setup("Monk", 40); ataxia.afflictions[a] = true; tick()
      expect(a .. line()).toBe(a)
    end
    setup("Serpent", 40); tick(); expect(line()).toBe("")
  end)

  it("outside the tower not while the basher is paused", function()
    setup("Monk", 40); ataxiaBasher.inMnemosyne, ataxiaBasher.paused = false, true
    tick(); expect(line()).toBe("")
    ataxiaBasher.paused = nil; tick(); expect(line()).toBe("transmute 5900")
  end)

  it("a round never repeats the one that has just gone", function()
    setup("Monk", 40); ataxiaBasher_assembleBattlerage = function() return "BR" end
    tick(); expect(line()).toBe("transmute 5900")
    expect(ataxiaBasher_monkBashing2():find("transmute", 1, true)).toBeNil()
    clock = clock + 1
    expect(ataxiaBasher_monkBashing2():find("transmute 5900;", 1, true) ~= nil).toBeTrue()
  end)

  -- The queue runs the round in the moment our balance is back; our reading of it still shows the old health.
  it("a round that waits in the queue carries its own: no second one when the balance comes back", function()
    setup("Monk", 40); ataxiaBasher_assembleBattlerage = function() return "BR" end
    gmcp.Char.Vitals.bal = "0"; tick(); ataxiaBasher_monkBashing2()
    clock = clock + 1; gmcp.Char.Vitals.bal = "1"; tick()
    expect(line()).toBe("")
    tick(0.25); expect(line()).toBe("")
    tick(0.25); expect(line()).toBe("transmute 5900")                      -- the hold's `cq all` had taken that round
  end)

  it("a step out that waits in the queue takes the balance first: nothing goes at the first reading", function()
    setup("Monk", 40); ataxiaTemp.escapeMode = true
    gmcp.Char.Vitals.bal = "0"; tick(5); gmcp.Char.Vitals.bal = "1"; tick()
    gmcp.Char.Vitals.bal = "0"; tick(0.1); tick(3); expect(line()).toBe("")
  end)
end)

describe("a silent game: a timer asks at the end of the rest", function()
  it("sends what is due with no further line of the game", function()
    setup("Runewarden", 15); web(); free(); expect(line()).toBe("")
    ring(); expect(line()).toBe("ldeck draw maran")
    setup("Monk", 60); gmcp.Char.Vitals.bal = "0"; tick(1); gmcp.Char.Vitals.bal = "1"; tick()
    ring(); expect(line()).toBe("transmute 3900")
  end)

  it("one timer for a rest, and none when we are bound or off balance again", function()
    setup("Runewarden", 15); web(); free(); tick(0.1); tick(0.1); expect(#timers).toBe(1)
    gmcp.Char.Vitals.bal = "0"; tick(0.1); ring(); expect(line()).toBe("")
    gmcp.Char.Vitals.bal = "1"; tick(); expect(#timers).toBe(2); web(); ring(); expect(line()).toBe("")
  end)

  it("not with the basher off; satiation is asked after the rescues, also then", function()
    local asked = {}
    setup("Runewarden", 15); web(); free(); ataxiaBasher.enabled = false
    ataxia_satiationTick = function() asked[#asked + 1] = line() end
    ring(); expect(line()).toBe(""); expect(#asked).toBe(1)
    setup("Runewarden", 15); web(); free()
    ataxia_satiationTick = function() asked[#asked + 1] = line() end
    ring(); expect(asked[2]).toBe("ldeck draw maran")
  end)
end)

describe("Font of Creation: the lower share of health and mana is our life", function()
  it("a Monk's mana goes into health only until the two shares are equal, beside the queue and in both rounds", function()
    local function font(hpp, mp)
      setup("Monk", hpp); ataxia.vitals.mp = mp
      ataxiaBasher_assembleBattlerage = function() return "BR" end
      ataxia_fontMana = function() return math.floor(mp / 100) end
    end
    font(40, 9000); tick(); expect(line()).toBe("transmute 2500")            -- 65% and 65%
    font(40, 9000); expect(ataxiaBasher_monkBashing2():find("transmute 2500;", 1, true) ~= nil).toBeTrue()
    font(40, 9000); expect(ataxiaBasher_armsFreeRound("Monk", ";"):find("transmute 2500;", 1, true)).toBe(1)
    font(40, 4000); tick(); expect(line()).toBe("")
    font(40, 4200); tick(); expect(line()).toBe("")                          -- 100 or less is not worth it
    font(60, 5000); tick(); expect(line()).toBe("")
  end)
end)

describe("INTONE THI", function()
  local class = setup
  local function setup(...) class(...); ldm.deck = {} end                  -- no card here
  it("at 25% or less in the tower and 10% elsewhere, and only when the game's list showed the word", function()
    setup("Depthswalker", 26); tick(); expect(line()).toBe("")
    setup("Depthswalker", 25); tick(); expect(line()).toBe("intone thi")
    setup("Depthswalker", 25); ataxiaBasher.inMnemosyne = false; tick(); expect(line()).toBe("")
    setup("Depthswalker", 10); ataxiaBasher.inMnemosyne = false; tick(); expect(line()).toBe("intone thi")
    setup("Depthswalker", 20); ataxiaTables.depthswalker.abilities = { trusad = true }; tick(); expect(line()).toBe("")
    setup("Depthswalker", 0); tick(); expect(line()).toBe("")               -- a blackout is no 0%
  end)

  it("waits for the word balance and for a free body", function()
    setup("Depthswalker", 20); ataxiaTables.depthswalker.wordBal = false; tick(); expect(line()).toBe("")
    ataxiaTables.depthswalker.wordBal = true; ataxia.afflictions.webbed = true; tick(); expect(line()).toBe("")
    ataxia.afflictions.webbed = nil; tick(); expect(line()).toBe("intone thi")
  end)

  it("the game's line ends it for 8 hours and marks a full heal; the word THIR does neither", function()
    setup("Depthswalker", 20)
    local heals = 0
    ataxia_fullHealSent = function() heals = heals + 1 end
    game("depthswalker/009_Word_Bal_Used.lua", 'Imbuing your voice with power, you intone, "Thir".')
    expect(heals).toBe(0); expect(ataxiaTables.depthswalker.wordBal).toBeTrue()
    tick(); expect(#sent).toBe(1)
    game("depthswalker/009_Word_Bal_Used.lua", 'Imbuing your voice with power, you intone, "Thi".')
    expect(heals).toBe(1); expect(ataxiaTables.depthswalker.wordBal).toBeFalse()
    ataxiaTables.depthswalker.wordBal = true
    tick(60); tick(7 * 3600); expect(#sent).toBe(1)
    ataxiaTemp = { queueFreeAt = 990 }; tick(); expect(#sent).toBe(1)      -- a restart of Mudlet: the hours go on
    tick(3600); expect(#sent).toBe(2)
  end)

  it("with no list of the words we try; a new import of the package keeps the list", function()
    for _, words in ipairs({ false, {} }) do
      setup("Depthswalker", 20); ataxiaTables.depthswalker.abilities = words or nil
      tick(); expect(line()).toBe("intone thi")
    end
    setup("Depthswalker", 20); ataxiaTables.depthswalker.abilities = { trusad = true }
    dofile(R .. "class_things/002_Depthswalker.lua")
    expect(ataxiaTables.depthswalker.abilities.trusad).toBeTrue()
    ataxiaTables.depthswalker = nil; dofile(R .. "class_things/002_Depthswalker.lua")
    expect(ataxiaTables.depthswalker.abilities).toBeNil()
  end)

  it("health that moves around the line does not start the five tries again", function()
    setup("Depthswalker", 24)
    for i = 1, 60 do ataxia.vitals.hpp = i % 2 == 0 and 24 or 27; tick(1) end
    expect(#sent).toBe(5); expect(#rows).toBe(1)
  end)

  it("each second, off balance each 2 s, and after five tries with no answer it rests for 10 minutes", function()
    setup("Depthswalker", 20)
    tick(); tick(0.9); expect(#sent).toBe(1)
    tick(0.1); expect(#sent).toBe(2)
    gmcp.Char.Vitals.bal = "0"; tick(1); expect(#sent).toBe(2); tick(1); expect(#sent).toBe(3)
    gmcp.Char.Vitals.bal = "1"
    for _ = 1, 20 do tick(1) end
    expect(#sent).toBe(5); expect(#rows).toBe(1)
    tick(600); expect(#sent).toBe(6)
  end)
end)

describe("the cards Morimbuul and Maran beside the queue", function()
  it("Morimbuul goes when the web has ended, not while our arms are bound", function()
    setup("Serpent", 60); ataxiaTemp.escapeMode = true
    for _ = 1, 20 do web() end
    expect(line()).toBe("")
    free(); expect(line()).toBe("")                                        -- in this moment the game runs what waits in its queue
    rest(); expect(line()).toBe("ldeck draw morimbuul")
  end)

  it("a draw needs both balances, but no whole arm; up to 10 s after the web", function()
    for _, k in ipairs({ "bal", "eq" }) do
      setup("Serpent", 60); web(); gmcp.Char.Vitals[k] = "0"; free(); expect(line()).toBe("")
      gmcp.Char.Vitals[k] = "1"; tick(3); rest(); expect(line()).toBe("ldeck draw morimbuul")
    end
    -- OURS: Xylthus went with one arm broken (2026-12-23 11:45:35.040), Alcibiades with both (2026-12-21 11:54:44.467).
    setup("Serpent", 15); ataxia.afflictions.brokenleftarm = true; ataxia.afflictions.brokenrightarm = true; tick(); expect(line()).toBe("ldeck draw maran")
    clock = clock + 2; expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
    setup("Serpent", 60); web(); gmcp.Char.Vitals.bal = "0"; free(); gmcp.Char.Vitals.bal = "1"; tick(11); rest(); expect(line()).toBe("")
  end)

  it("no transfixation and no impaling brings it out: the card stops neither", function()
    for _, a in ipairs({ "transfixation", "impaled" }) do setup("Serpent", 60); web(a); free(a); rest(); expect(line()).toBe("") end
  end)

  it("no card without a charge, with the layer off, outside the tower, in aeon or behind our shield", function()
    local function case(change) setup("Serpent", 15); web(); change(); free(); rest(); expect(line()).toBe("") end
    case(function() ldm.deck = {} end)
    case(function() ataxiaBasher.mnemLdeck.enabled = false end)
    case(function() ataxiaBasher.inMnemosyne = false end)
    case(function() ataxia.afflictions.aeon = true end)
    case(function() ataxia.afflictions.retardation = true end)
    case(function() ataxia.defences.shield = true end)
  end)

  it("one draw, then its answer: the draw line keeps it off for 5 minutes, and the fade line opens it again", function()
    setup("Serpent", 60); web(); free(); rest(); tick(0.2)
    expect(#sent).toBe(1)
    ataxiaBasher_mnemLdeckConfirm("Morimbuul")
    web(); free(); rest(); expect(#sent).toBe(1)
    game("366_Morimbuul_-_Sidhe.lua", "The effects of the legend of Morimbuul fade away.")
    web(); free(); rest(); expect(#sent).toBe(2)
  end)

  it("no answer: twice more, a second apart, then ten seconds of rest, and never the card's interval", function()
    setup("Serpent", 60); web(); free(); rest()
    for _ = 1, 40 do tick(0.1) end
    expect(line()).toBe("ldeck draw morimbuul|ldeck draw morimbuul|ldeck draw morimbuul")
    expect(#rows).toBe(1)
    web(); free(); rest(); expect(#sent).toBe(3)
    tick(8); expect(#sent).toBe(4); expect((ataxiaTemp.mnemLdeckAt or {}).Morimbuul).toBeNil()
  end)

  it("a draw that a second web refused costs nothing: the round and the next free moment draw again", function()
    setup("Serpent", 60); web(); free(); rest(); expect(#sent).toBe(1)
    web(); expect(ataxiaBasher_mnemLdeck(";")).toBe("")                     -- its answer can still come
    tick(1); expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;")
    setup("Serpent", 60); web(); free(); rest(); web(); tick(4.5); free(); rest()
    expect(#sent).toBe(2)
    setup("Serpent", 60); web(); free(); rest(); tick(4.5)                  -- a door, a second after it: no interval, and Matic may go
    ataxiaBasher_ldeckBeforeDoor(0); expect((ataxiaTemp.mnemLdeckAt or {}).Morimbuul).toBeNil()
  end)

  it("in a blackout, which hides the answer, one draw", function()
    setup("Serpent", 60); web(); free(); ataxia.afflictions.blackout = true; rest()
    for _ = 1, 40 do tick(0.1) end
    expect(#sent).toBe(1)
  end)

  it("a round in the 10 s after the web carries it, for the queue runs it before any draw of ours", function()
    setup("Runewarden", 60); web(); free()
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;")
    setup("Runewarden", 60); web(); free(); clock = clock + 11
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")
  end)

  it("only a card that LDECK LIST showed; before the list the count of the last save counts", function()
    setup("Serpent", 60); ataxiaTemp.ldeckListed = { Maran = true }; web(); free(); rest(); expect(line()).toBe("")
    setup("Serpent", 60); ataxiaTemp.ldeckListAt, ataxiaTemp.ldeckListed = nil, nil; web(); free(); rest(); expect(line()).toBe("ldeck draw morimbuul")
  end)

  -- 2026-12-22 09:58:40: the round's draw went into the free queue, a `cq all` took it, and 13 entanglements followed in the 300 s of its interval.
  it("the round's own draw with no answer rests for 10 s, not for its interval; one that never went out not at all", function()
    setup("Runewarden", 60); web(); free()
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;"); ataxiaBasher_mnemLdeckSent()
    clock = clock + 4.5; expect(ataxiaBasher_mnemLdeck(";")).toBe("")
    expect(ataxiaTemp.mnemLdeckAt.Morimbuul).toBeNil()
    clock = clock + 5; web(); free(); rest(); expect(line()).toBe(""); expect(ataxiaBasher_mnemLdeck(";")).toBe("")
    tick(5); expect(line()).toBe("ldeck draw morimbuul")
    setup("Runewarden", 60); web(); free()
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;")
    clock = clock + 4.5; expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;")
  end)

  it("Morimbuul sets the round's lost Maran aside with no rest, and Maran goes when we stay after all", function()
    setup("Runewarden", 18); web(); expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;"); ataxiaBasher_mnemLdeckFree()
    owns = "retreat"; tick(1.5); free(); rest(); expect(line()).toBe("ldeck draw morimbuul")
    ataxiaBasher_mnemLdeckConfirm("Morimbuul"); owns = nil; tick(1); expect(line()).toBe("ldeck draw morimbuul|ldeck draw maran")
  end)

  it("the player is told of a draw of the round once, when it goes out, and not of one that waits", function()
    local told = {}
    setup("Runewarden", 15); ataxiaBasher_dsAlert = function(m) told[#told + 1] = m end
    for _ = 1, 3 do ataxiaBasher_mnemLdeck(";"); clock = clock + 4.5 end
    expect(#told).toBe(0)
    ataxiaBasher_mnemLdeck(";"); ataxiaBasher_mnemLdeckSent(); ataxiaBasher_mnemLdeckSent()
    expect(table.concat(told, "|")).toBe("ldeck draw Maran (2 charge(s) left)")
    setup("Runewarden", 15); told = {}; ataxiaBasher_dsAlert = function(m) told[#told + 1] = m end
    ataxiaBasher_mnemLdeck(";"); ataxiaBasher_mnemLdeckFree(); expect(#told).toBe(1)
  end)

  it("the round too: Maran before Morimbuul, and only a card that LDECK LIST showed", function()
    setup("Runewarden", 15); web(); free(); expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;")
    setup("Runewarden", 60); ataxiaTemp.ldeckListed = { Maran = true }; web(); free(); expect(ataxiaBasher_mnemLdeck(";")).toBe("")
  end)

  it("a balance that has long been back costs no wait when our health falls", function()
    setup("Runewarden", 90); gmcp.Char.Vitals.bal = "0"; tick(1); gmcp.Char.Vitals.bal = "1"; tick(); tick(2)
    ataxia.vitals.hpp = 15; tick(); expect(line()).toBe("ldeck draw maran")
    -- One that comes back in the reading in which our health falls: the queue goes first.
    setup("Runewarden", 90); gmcp.Char.Vitals.bal = "0"; tick(1)
    ataxia.vitals.hpp, gmcp.Char.Vitals.bal = 15, "1"; tick(); expect(line()).toBe("")
  end)

  it("Maran before Morimbuul: it stops the blows of now", function()
    setup("Runewarden", 15); web(); free(); rest(); expect(line()).toBe("ldeck draw maran")
    ataxiaBasher_mnemLdeckConfirm("Maran"); tick(0.1); expect(line()).toBe("ldeck draw maran|ldeck draw morimbuul")
    setup("Runewarden", 15); web(); free(); rest()                          -- with no answer to three draws the other card has its turn
    for _ = 1, 31 do tick(0.1) end
    expect(sent[4]).toBe("ldeck draw morimbuul")
  end)

  it("'already under the effects' is an answer too, and costs no charge", function()
    setup("Serpent", 60); web(); free(); rest()
    game("legenddeck_cards/011_LDeck_Already_Up.lua", "You are already under the effects of the legend of Morimbuul.")
    expect(ataxiaTemp.mnemLdeckPending).toBeNil(); expect(ldm.deck.Morimbuul.charges).toBe(3)
    tick(2); expect(#sent).toBe(1)
    setup("Runewarden", 15); tick(); expect(line()).toBe("ldeck draw maran")
    game("legenddeck_cards/011_LDeck_Already_Up.lua", "This location is already protected by the power of such a legend.")
    expect(ataxiaTemp.mnemLdeckPending).toBeNil(); expect(ldm.deck.Maran.charges).toBe(2)
    tick(2); expect(#sent).toBe(1)
  end)

  it("no round repeats it or waits for it, and it never uses the free queue", function()
    setup("Runewarden", 15); tick(); expect(line()).toBe("ldeck draw maran")
    expect(ataxiaBasher_mnemLdeckAwait()).toBeNil()
    expect(ataxiaBasher_mnemLdeck(";")).toBe("")
    expect(ataxiaBasher_mnemLdeckFree()).toBeNil()
    clock = clock + 1; expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw maran;") -- refused: the round takes over
  end)

  -- While rounds go, the round's own order waits in the free queue and runs when the web ends: a second one must not go with it.
  it("the round's own draw in the free queue runs first; when a `cq all` took it, ours goes 0.5 s later", function()
    setup("Runewarden", 60); ataxia.afflictions.webbed = true
    expect(ataxiaBasher_mnemLdeck(";")).toBe("ldeck draw morimbuul;")
    expect(ataxiaBasher_mnemLdeckFree()).toBe("ldeck draw morimbuul")
    for _ = 1, 20 do tick(0.1) end
    free(); expect(line()).toBe("")
    tick(0.25); expect(line()).toBe("")
    tick(0.25); expect(line()).toBe("ldeck draw morimbuul")
  end)

  it("sets a picked card aside: one that was sent keeps its interval, the other does not", function()
    setup("Runewarden", 15)
    ataxiaTemp.mnemLdeckPending, ataxiaTemp.mnemLdeckRoom = { key = "Matic", cmd = "ldeck draw matic", at = clock }, { Matic = 5 }
    tick(); expect(line()).toBe("ldeck draw maran")
    expect((ataxiaTemp.mnemLdeckAt or {}).Matic).toBeNil(); expect(ataxiaTemp.mnemLdeckRoom.Matic).toBeNil()
    setup("Runewarden", 15)
    ataxiaTemp.mnemLdeckPending = { key = "Matic", cmd = "ldeck draw matic", at = clock, sent = true, sentAt = clock }
    tick(); tick(0.9); expect(line()).toBe("")                              -- its answer comes first
    tick(0.1); expect(line()).toBe("ldeck draw maran"); expect(ataxiaTemp.mnemLdeckAt.Matic).toBe(clock)
  end)

  -- A joker that is set aside counts as "no answer", and that switches it off for the session (basher/019).
  it("a joker's draw that the queue runs in this moment gets its answer first", function()
    local done = {}
    ataxiaBasher_towerJokerDone = function(k, _, how) done[#done + 1] = k .. " " .. how end
    setup("Runewarden", 15); gmcp.Char.Vitals.bal = "0"
    ataxiaTemp.mnemLdeckPending = { key = "Alcibiades", cmd = "ldeck draw alcibiades matic", at = clock, sent = true, sentAt = clock, refills = "Matic" }
    tick(1.5); gmcp.Char.Vitals.bal = "1"; tick(); tick(0.2)
    expect(line()).toBe("")
    ataxiaBasher_mnemLdeckConfirm("Alcibiades"); expect(table.concat(done)).toBe("Alcibiades answered")
    rest(); expect(line()).toBe("ldeck draw maran")
    ataxiaBasher_towerJokerDone = keep.ataxiaBasher_towerJokerDone
  end)

  it("Maran at its own line, with a denizen here, and not under Bravado or Reckless Rage", function()
    setup("Runewarden", 21); tick(); expect(line()).toBe("")
    setup("Runewarden", 20); denizens = 0; tick(); expect(line()).toBe("")
    setup("Runewarden", 20); mnemBravado = true; tick(); expect(line()).toBe("")
    setup("Runewarden", 20); ataxiaBasher_recklessRage = function() return true end; tick(); expect(line()).toBe("")
    setup("Runewarden", 20); tick(); expect(line()).toBe("ldeck draw maran")
  end)
end)

describe("a heal of ours and the Maran card", function()
  it("the card waits a second for what the heal gives, and goes when it gave nothing", function()
    for _, c in ipairs({ { "Depthswalker", "intone thi" }, { "Monk", "transmute 6000" } }) do
      setup(c[1], 20); tick(); tick(0.9); expect(line()).toBe(c[2])
      tick(0.1); expect(line()).toBe(c[2] .. "|" .. c[2] .. "|ldeck draw maran") -- the heal did not come: it goes again, and the card waits no more
    end
  end)
end)

describe("the old Morimbuul trigger and the saved list of bindings", function()
  it("sends its `cq all` only where the card layer does not work", function()
    local text = "You begin to struggle free of your entanglement."
    setup("Serpent", 60); ataxiaBasher.morimbuul = true
    game("350_Morimbuul.lua", text); expect(line()).toBe("")
    ataxiaBasher.inMnemosyne = false
    game("350_Morimbuul.lua", text); expect(line()).toBe("cq all;queue addclear free ldeck draw morimbuul")
    ataxiaBasher.morimbuul = nil
  end)

  it("an old save loses transfixation once, and a player who puts it back keeps it", function()
    local f = assert(io.open(R .. "002_Check_For_Any_Missing_Variables.lua")); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
    local part = src:match("(\tif type%(ataxiaBasher%.mnemLdeckBindings%).-\n\tend\n)")
    local was, rev = ataxiaBasher.mnemLdeckBindings, ataxiaBasher.mnemLdeckBindingsRev
    ataxiaBasher.mnemLdeckBindings, ataxiaBasher.mnemLdeckBindingsRev = { "webbed", "transfixation", "roped" }, nil
    loadstring(part)()
    expect(table.concat(ataxiaBasher.mnemLdeckBindings, ",")).toBe("webbed,roped")
    table.insert(ataxiaBasher.mnemLdeckBindings, "transfixation"); loadstring(part)()
    expect(table.concat(ataxiaBasher.mnemLdeckBindings, ",")).toBe("webbed,roped,transfixation")
    ataxiaBasher.mnemLdeckBindings, ataxiaBasher.mnemLdeckBindingsRev = was, rev
  end)

  it("leaves nothing behind for the next file", function()
    for _, n in ipairs(NAMES) do _G[n] = keep[n] end
    expect(send).toBe(keep.send)
  end)
end)
