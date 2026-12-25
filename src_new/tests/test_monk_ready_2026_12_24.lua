--- test_monk_ready_2026_12_24.lua -- a Monk is ready for a wade (board q34): the faults that a check of his whole round found.
---   1. the kept hit of a hit and run belongs to the form of NOW (basher/001 ataxiaBasher_refreshHit, basher/002 ataxiaBasher_monkKept);
---   2. Spirit Rend and the Kai Choke stay in each rebuild until they ran (pieceDue), also when SATIATION or a DIAGNOSE took the equilibrium (v4.7.859);
---   3. the school: a Tekura Monk with no stance gets his stance back, not a staff and a form;
---   4. the staff is wielded again when the game says that it is not in our hand (trigger 794);
---   5. a class change ends the old form; the skill list says from which session it is;
---   6. the start of the basher, the login, the battlerage ready lines, the words of the Gaital and Maelstrom combos;
---   7. the wade log counts a whole Tekura combo and a MIND CRUSH as attacks (mnemosyne/020).
--- The boon advisor's part is in test_boon_scores_2026_12_24.lua, the whole way in of a hit and run in test_first_swing_2026_12_24.lua.
--- REAL code: basher/001, 002, 011, misc_scripts/030, update_stuff/004, mnemosyne/020, triggers 350, 794 and curing_bals/014, parts of genrunning/003 and login/001.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local tl = dofile("src_new/tests/trigger_lib.lua")
local function read(p) local f = assert(io.open(p, "r")); local s = f:read("*a"); f:close(); return (s:gsub("\r\n", "\n")) end
local function has(s, part) return tostring(s):find(part, 1, true) ~= nil end

local clock = 50000
getEpoch = function() return clock end
local out, asked, echoes, forgot = {}, {}, {}, 0
send = function(c) out[#out + 1] = tostring(c) end
sendGMCP = function(c) asked[#asked + 1] = tostring(c) end
ataxiaEcho = function(c) echoes[#echoes + 1] = tostring(c) end
cecho = function() end
selectCurrentLine, fg, resetFormat = function() end, function() end, function() end
registerAnonymousEventHandler = function() return 1 end
killAnonymousEventHandler = function() end

ataxia, ataxiaTemp, ataxiaBasher = { settings = { separator = ";" }, vitals = {} }, {}, { battlerage = {} }
dofile(SCR .. "basher/001_Bashing_Functions.lua")
dofile(SCR .. "basher/002_Class_Bashing.lua")
dofile(SCR .. "basher/011_Battlerage_Ready_Lines.lua")
dofile(SCR .. "basher/024_Rescues_Now.lua")
dofile(SCR .. "misc_scripts/022_Horn_Of_Plenty.lua")
dofile(SCR .. "022_Hidden_Afflictions.lua")
dofile(SCR .. "misc_scripts/030_GMCP_Consumers.lua")
dofile(SCR .. "update_stuff/004_ataxia_Vitals_Update.lua")
function ataxiaBasher_assembleBattlerage() return "" end

local DENIZEN = 477001
local function rows(...) gmcp.Char.Vitals.charstats = { "Bleed: 0", "Rage: 0", "Kai: 0", ... } end
-- A Monk in the tower with both balances up; `o`: form, kata, stance, int.
local function monk(o)
  o = o or {}
  clock = clock + 1000
  out, asked, echoes, forgot = {}, {}, {}, 0
  target = DENIZEN
  gmcp = { Char = { Status = { class = "Monk" }, Vitals = { bal = "1", eq = "1", hp = "9000", maxhp = "9000", mp = "7000", maxmp = "7000" } },
    IRE = { Target = { Info = { id = tostring(DENIZEN), hpperc = "90%" } } }, Room = { Info = { num = 1 } } }
  if o.stance then rows("Stance: " .. o.stance) elseif o.form then rows("Form: " .. o.form, "Kata: " .. (o.kata or 0)) else rows() end
  ataxia = {
    settings = { separator = ";", crushbash = false, sipping = { manause = 30 } }, afflictions = {}, defences = {}, skills = {}, denizensHere = {},
    vitals = { form = o.form, kata = o.kata or 0, stance = o.stance or false, rage = 0, hp = 9000, maxhp = 9000, mp = 7000, maxmp = 7000 },
    mnemosyne = { _denizenCount = function() return o.n or 3 end, swarm = { state = "idle", threshold = function() return 3 end } },
    getWeapon = function() return "staff" end,
  }
  ataxiaTemp = { class = "Monk" }
  ataxiaBasher = { enabled = true, inMnemosyne = true, shielded = false, battlerage = { Monk = { small = "sbp " .. DENIZEN, large = "tnk " .. DENIZEN,
    raze = "spk " .. DENIZEN, special = "mind scramble " .. DENIZEN } }, monkMindCrush = o.int and "on" or "off" }
  battleRage_Timers = {}
  mnemSpiritRend, mnemKaiUnleashed, mnemSenselessFlurry, mnemSharpMind = false, false, false, false
  ataxia_escapeOwnsEq, ataxia_selfArmOut = nil, nil
  shikudo = { staffRef = function() return "staff489282" end, staffRefused = function() forgot = forgot + 1 end }
end
local function round() local cmd = ataxiaBasher_monkBashing2(); ataxiaBasher_piecesNoteBuilt(); return cmd end
local function kept(hit, id) return ataxiaBasher_refreshHit(hit, clock, id or DENIZEN) end

local RAIN, OAK, WILLOW = "ruku torso kuro left frontkick left", "livestrike nervestrike risingkick head", "hiru hiraku flashheel left"

local ok, err = pcall(function()

describe("the kept hit of a Shikudo Monk is the combo of the form that stands now", function()
  it("the pull's Rain combo took us to Oak: the way in carries the Oak combo", function()
    monk({ form = "Rain", kata = 5 })
    local hit = round()
    expect(has(hit, "combo 477001 " .. RAIN .. " transition oak")).toBeTrue()
    ataxia.vitals.form, ataxia.vitals.kata = "Oak", 0
    rows("Form: Oak", "Kata: 0")
    expect((kept(hit))).toBe("combo 477001 " .. OAK)
  end)
  it("asked twice for one way in it says the same, with the transition when the kata allows it, and the kata stays", function()
    monk({ form = "Willow", kata = 9 })
    for _ = 1, 2 do expect((kept("combo 477001 " .. RAIN))).toBe("combo 477001 " .. WILLOW .. " transition rain") end
    expect(ataxia.vitals.kata).toBe(9)
    ataxia.vitals.kata = 3
    expect((kept("combo 477001 " .. RAIN))).toBe("combo 477001 " .. WILLOW)
  end)
  it("at another denizen; and SHATTER only when our target has a shield now", function()
    monk({ form = "Oak" })
    expect((kept("combo 477002 " .. RAIN, 477002))).toBe("combo 477002 " .. OAK)
    expect((kept("combo 477001 shatter hiru frontkick left"))).toBe("combo 477001 " .. OAK)
    ataxiaBasher.shielded = true
    expect((kept("combo 477001 " .. OAK))).toBe("combo 477001 shatter livestrike risingkick head")
    expect((kept("combo 477002 " .. OAK, 477002))).toBe("combo 477002 " .. OAK)   -- the shield is our target's
  end)
  it("with no form there is no hit, and it says why", function()
    monk({ form = "None" })
    local hit, why = kept("combo 477001 " .. RAIN)
    expect(hit).toBeNil()
    expect(has(why, "no combo for the form 'None'")).toBeTrue()
  end)
  it("a form or a stance alone is no hit; the battlerage beside the combo stays", function()
    monk({ form = "Oak" })
    expect((kept("adopt rain form"))).toBeNil()
    expect((kept("scs"))).toBeNil()
    expect((kept("drs"))).toBeNil()
    ataxia.vitals.rage = 50
    expect((kept("tnk 477001;combo 477001 " .. RAIN))).toBe("tnk 477001;combo 477001 " .. OAK)
  end)
  it("a Tekura combo and every other class's hit go in as they were", function()
    monk({ stance = "Scorpion" })
    expect((kept("unwield all;combo 477001 sdk ucp ucp"))).toBe("unwield all;combo 477001 sdk ucp ucp")
    gmcp.Char.Status.class = "Serpent"
    ataxia.vitals.form = "Oak"
    expect((kept("combo 477001 " .. RAIN))).toBe("combo 477001 " .. RAIN)
  end)
  it("a round that only takes a form or a stance is not kept as the hit of the cycle", function()
    monk({ form = "Oak" })
    for _, hit in ipairs({ "adopt rain form;", "scs;", "tnk 477001;scs;", "transmute 900;;drs;" }) do expect(ataxiaBasher_monkNoHit(hit)).toBeTrue() end
    for _, hit in ipairs({ "combo 477001 " .. OAK, "mind crush 477001; ", "kai enfeeble 477001; ", "drs;mind crush 477001", "bite 477001", "claw 477001", "" }) do
      expect(ataxiaBasher_monkNoHit(hit)).toBeFalse()
    end
  end)
end)

describe("KAI ENFEEBLE and KAI CHOKE of a kept hit ask their 30 s", function()
  it("an int Monk's whole hit is then MIND CRUSH; ready, it is the kai again", function()
    monk({ form = "Rain", int = true })
    expect((kept("kai enfeeble 477001"))).toBe("kai enfeeble 477001")
    ataxiaTemp.spiritRendAt, ataxiaTemp.kaiUnleashedAt = clock - 8, clock - 8
    local hit, left = kept("kai enfeeble 477001")
    expect(hit).toBe("mind crush 477001")
    expect(has(left, "on its cooldown for 22 s")).toBeTrue()
    expect((kept("kai choke 477002", 477002))).toBe("mind crush 477002")
    clock = clock + 23
    expect((kept("kai choke 477001"))).toBe("kai choke 477001")
  end)
  it("beside a combo it is left out, and the combo goes", function()
    monk({ form = "Rain" })
    ataxiaTemp.spiritRendAt = clock - 8
    expect((kept("kai enfeeble 477001;combo 477001 " .. RAIN))).toBe("combo 477001 " .. RAIN)
  end)
end)

describe("Spirit Rend and the Kai Choke stay in the round until they ran", function()
  local function held(cmd, boon, stamp)
    monk({ form = "Rain", n = 3 })
    _G[boon] = true
    gmcp.Char.Vitals.eq = "0"
    expect(has(round(), cmd)).toBeTrue()
    clock = clock + 0.3
    expect(has(round(), cmd)).toBeTrue()          -- the next rebuild deletes what the game holds: without it here, it never ran
    clock = clock + 0.3; gmcp.Char.Vitals.eq = "1"
    expect(has(round(), cmd)).toBeTrue()
    clock = clock + 0.3; gmcp.Char.Vitals.eq = "0" -- it ran: the equilibrium is spent
    expect(has(round(), cmd)).toBeFalse()
    expect(ataxiaTemp[stamp] ~= nil).toBeTrue()
    clock = clock + 6; gmcp.Char.Vitals.eq = "1"  -- no confirm line came: the next try
    expect(has(round(), cmd)).toBeTrue()
  end
  it("Spirit Rend", function() held("kai enfeeble 477001", "mnemSpiritRend", "spiritRendPendingAt") end)
  it("the Kai Choke", function() held("kai choke 477001", "mnemKaiUnleashed", "kaiChokePendingAt") end)
  it("the game's line ends the replay at once", function()
    monk({ form = "Rain" }); mnemSpiritRend = true
    gmcp.Char.Vitals.eq = "0"
    expect(has(round(), "kai enfeeble")).toBeTrue()
    ataxiaBasher_spiritRendConfirm()
    clock = clock + 0.3
    expect(has(round(), "kai enfeeble")).toBeFalse()
  end)
end)

-- SATIATION and DIAGNOSE go beside the round, and the game can run them first (board q41). GMCP tells the fall 1 to 8 ms before the line (OURS), and the
-- dispatcher builds a round at that reading: `reading` is what it does first (genrunning/004: ataxiaBasher_rescuesNow, whose first call this is).
describe("the equilibrium that another order took is not the piece's", function()
  local function wait(s) clock = clock + s end
  local function reading(eq, bal)
    gmcp.Char.Vitals.eq, gmcp.Char.Vitals.bal = eq, bal or gmcp.Char.Vitals.bal
    ataxiaBasher_queueRested()
  end
  local PIECES = { { "kai enfeeble 477001", "mnemSpiritRend" }, { "kai choke 477001", "mnemKaiUnleashed" } }
  local ORDERS = { satiation = function() ataxia_satiationActivated() end, diagnose = function() ataxia_diagnoseAnswer({}) end }
  local function each(fn)
    for _, p in ipairs(PIECES) do for name, line in pairs(ORDERS) do
      monk({ form = "Rain", n = 3 }); _G[p[2]] = true; reading("1")
      local okE, errE = pcall(fn, function(want) if has(round(), p[1]) ~= want then error("the round has it: " .. tostring(not want), 2) end end, line, name)
      if not okE then error(p[1] .. " / " .. name .. ": " .. tostring(errE), 0) end
    end end
  end
  it("a round is built between the fall and the line: the next one has the piece again, until it ran", function()
    each(function(rides, line)
      rides(true)
      wait(0.36); reading("0"); rides(false); wait(0.002); line()
      for _ = 1, 9 do wait(0.35); reading("0"); rides(true) end       -- 3.4 s of SATIATION (OURS)
      wait(0.1); reading("1"); rides(true)
      wait(0.35); reading("0"); rides(false); wait(0.35); reading("0"); rides(false) -- now it ran, and no line says otherwise
    end)
  end)
  it("no round in between, and a round without the piece in between (a RESTORE)", function()
    each(function(rides, line)
      rides(true); wait(0.1); reading("0"); line(); wait(0.3); rides(true)
      wait(0.1); reading("1"); rides(true); wait(0.4); reading("0"); ataxiaBasher_piecesNoteSent("cq all", "the shield's flush"); line(); wait(0.3); rides(true)
    end)
  end)
  it("the basher's own DIAGNOSE: no round is built until its answer, 2 s later, and the piece still rides then", function()
    each(function(rides, _, name)
      if name ~= "diagnose" then return end
      reading("1", "0"); rides(true)
      wait(0.35); ataxiaBasher_diagnoseSent("freestand")
      for _ = 1, 6 do wait(0.35); reading("1", "0"); expect(ataxiaBasher_diagnoseRoundHold()).toContain("DIAGNOSE") end
      reading("1", "1"); wait(0.1); reading("0"); expect(ataxiaBasher_diagnoseRoundHold()).toContain("DIAGNOSE")
      wait(0.002); ataxia_diagnoseAnswer({}); expect(ataxiaBasher_diagnoseRoundHold()).toBeNil(); rides(true)
    end)
  end)
  it("built while the equilibrium is down, it waits for the next time that it comes back: an order that takes that one was first", function()
    each(function(rides, line)
      reading("0"); rides(true)
      wait(4.2); reading("1"); wait(0.1); reading("0"); line(); wait(0.3); rides(true) -- its 4 s start again
    end)
    each(function(rides, line) -- GMCP never said "up": it came back and was taken in one moment
      reading("0"); rides(true)
      wait(4.2); line(); wait(0.3); rides(true)
    end)
  end)
  it("the piece ran first, and the order took the equilibrium after it: not again", function()
    each(function(rides, line)
      rides(true); wait(0.36); reading("0"); rides(false)
      wait(2.6); reading("1"); wait(0.1); reading("0"); line(); wait(0.3); rides(false)
    end)
    each(function(rides, line) -- the same with no round in between
      rides(true); wait(0.1); reading("0"); wait(2.6); reading("1"); wait(0.1); reading("0"); line(); wait(0.3); rides(false)
    end)
    each(function(rides, line) -- and with a return that GMCP did not show
      rides(true); wait(0.1); reading("0"); wait(2.6); line(); wait(0.3); rides(false)
    end)
    each(function(rides, line) -- built with the equilibrium down: it ran at the next return, the order took the one after
      reading("0"); rides(true); wait(1); reading("1"); wait(0.1); reading("0"); wait(2.6); reading("1"); wait(0.1); reading("0"); line(); wait(0.3); rides(false)
    end)
  end)
  it("built off balance, as behind each combo: once it ran it stays out, also when the equilibrium is back and a round goes without it", function()
    each(function(rides, _, name)
      if name ~= "diagnose" then return end
      reading("1", "0"); rides(true)
      wait(0.35); reading("0"); rides(false)   -- the balance came back and the round ran in one moment
      wait(2.6); reading("1"); rides(false)    -- the combo still holds the balance
      ataxiaBasher_piecesNoteSent("cq all", "the shield's flush"); wait(0.1); rides(false)
    end)
  end)
  it("a piece that the game refused is not sent again by the next order, also when no round asked in the second after it", function()
    each(function(rides, line)
      rides(true); wait(0.9); reading("1"); wait(0.2); reading("0"); line(); wait(0.3); rides(false)
    end)
    each(function(rides, line)
      rides(true); wait(0.8); reading("0"); line(); wait(0.3); rides(true) -- under a second: its answer was still to come
    end)
  end)
  it("a stance spends the balance: the equilibrium of another order says nothing about it", function()
    monk({}); ataxia.skills = { tekura = true }; gmcp.Char.Vitals.charstats = { "Stance: None" }; reading("1")
    expect(has(round(), "scs")).toBeTrue()
    wait(0.1); reading("1", "0"); expect(has(round(), "scs")).toBeFalse(); ataxia_satiationActivated()
    wait(0.2); expect(has(round(), "scs")).toBeFalse()
  end)
end)

describe("Tekura or Shikudo", function()
  local school = function() return ataxiaBasher_monkSchool() end
  it("a stance or a form that stands decides, whatever the skill list of another day says", function()
    monk({ stance = "Horse" }); ataxia.skills, ataxiaTemp.skillsAt = { Shikudo = "Gifted" }, clock; expect(school()).toBe("tekura")
    monk({ form = "Oak" }); ataxia.skills, ataxiaTemp.skillsAt = { Tekura = "Gifted" }, clock; expect(school()).toBe("shikudo")
  end)
  it("with neither, the skill list of this session; one that was only saved is asked for again, once a minute", function()
    monk(); ataxia.skills = { Tekura = "Gifted", Kaido = "Gifted" }; ataxia.vitals.form = "Rain"  -- the form of another day
    expect(school()).toBe("shikudo")
    expect(#asked).toBe(1); expect(asked[1]).toBe("Char.Skills.Get {}")
    school(); expect(#asked).toBe(1)
    clock = clock + 61; school(); expect(#asked).toBe(2)
    gmcp.Char.Skills = { Groups = { { name = "Tekura", rank = "Gifted" }, { name = "Kaido", rank = "Gifted" } } }
    ataxiaGmcpConsumers_onSkillGroups()
    expect(school()).toBe("tekura")
    gmcp.Char.Skills.Groups[1].name = "Shikudo"; ataxiaGmcpConsumers_onSkillGroups()
    expect(school()).toBe("shikudo")
  end)
  it("nothing to go by: the row 'Stance: None' is a Tekura Monk, and with no row at all we do not know", function()
    monk({ stance = "None" }); expect(school()).toBe("tekura")
    monk(); expect(school()).toBeNil()
  end)

  it("a Tekura Monk with no stance: SCS as its own round until it ran, then the combo", function()
    monk({ stance = "None" }); gmcp.Char.Vitals.bal = "0"
    for _ = 1, 2 do
      local cmd = round()
      expect(has(cmd, "scs;")).toBeTrue(); expect(has(cmd, "combo")).toBeFalse()
      clock = clock + 0.3
    end
    ataxia.vitals.stance = "Scorpion"; rows("Stance: Scorpion")
    local cmd = round()
    expect(has(cmd, "combo 477001 sdk ucp ucp")).toBeTrue(); expect(has(cmd, "scs")).toBeFalse()
  end)
  it("the game refuses SCS: the combo goes on, and the stance is tried again 10 s later", function()
    monk({ stance = "None" })
    expect(has(round(), "scs;")).toBeTrue()
    clock = clock + 1.2                                                -- both balances stayed up: it did not run
    expect(has(round(), "combo 477001 sdk ucp ucp")).toBeTrue()
    clock = clock + 9
    expect(has(round(), "scs;")).toBeTrue()
  end)
  it("not in a pull or an escape, and not over a stance that the player chose", function()
    monk({ stance = "None" }); ataxia_escapeOwnsEq = function() return true, "a pull", "pull" end
    expect(has(round(), "combo 477001 sdk ucp ucp")).toBeTrue()
    monk({ stance = "Horse" }); expect(has(round(), "scs")).toBeFalse()
  end)
  it("no Stance row at all, and the skill list says Tekura: no staff and no form", function()
    monk(); ataxia.skills, ataxiaTemp.skillsAt = { Tekura = "Gifted" }, clock; ataxia.vitals.form = "Rain"
    expect(round()).toBe(";scs;")
  end)
  it("an int Monk of Tekura: DRS is its own round, and under the mana floor none is spent", function()
    monk({ stance = "Horse", int = true })
    local cmd = round()
    expect(has(cmd, "drs;")).toBeTrue(); expect(has(cmd, "mind crush")).toBeFalse()
    ataxia.vitals.stance = "Dragon"; rows("Stance: Dragon")
    expect(has(round(), "mind crush 477001")).toBeTrue()
    monk({ stance = "Horse", int = true }); ataxia.vitals.mp = 100
    cmd = round()
    expect(has(cmd, "drs")).toBeFalse(); expect(has(cmd, "combo 477001 sdk ucp ucp")).toBeTrue()
    for _, why in ipairs({ "shield", "mana" }) do   -- with no stance he never takes Scorpion: Dragon comes with the next crush
      monk({ stance = "None", int = true })
      if why == "shield" then ataxiaBasher.shielded = true else ataxia.vitals.mp = 100 end
      cmd = round()
      expect(has(cmd, "scs")).toBeFalse(); expect(has(cmd, "combo 477001 ")).toBeTrue()
    end
  end)
end)

describe("the staff is not in our hand (trigger 794)", function()
  local LINE = "You may not carry out a combination utilising Shikudo strikes without the required staff."
  local file = TRIG .. "794_Shikudo_No_Staff.lua"
  local function refused()
    matches, line = assert(tl.captures(tl.patterns(file), LINE)), LINE
    dofile(file)
  end
  it("the line is the game's own (ours, 2026-10-27)", function()
    expect(has(read("kb/raw/logs/ours/2026-10-27_112717_Tabethys.log"), LINE)).toBeTrue()
  end)
  it("each round wields it first, the good id is kept, and after 20 s without a refusal it stops", function()
    monk({ form = "Oak" })
    expect(round()).toBe(";combo 477001 " .. OAK .. "; ")
    refused()
    expect(forgot).toBe(0)
    expect(round()).toBe(";wield staff489282;combo 477001 " .. OAK .. "; ")
    clock = clock + 19; expect(has(round(), "wield staff489282;")).toBeTrue()
    clock = clock + 2; expect(has(round(), "wield")).toBeFalse()
  end)
  it("refused again behind our wield: the id is the wrong item; not when an arm is out", function()
    monk({ form = "Oak" })
    ataxiaTemp.shikudoStaves = { ["489282"] = { name = "an oak staff", wielded = true } }   -- the game's item list: it is in our hand
    refused(); round(); refused()
    expect(forgot).toBe(1)
    monk({ form = "Oak" }); refused(); round()
    ataxiaTemp.shikudoStaves = { ["489282"] = { name = "an oak staff", wielded = true } }
    ataxia_selfArmOut = function() return true end
    refused()
    expect(forgot).toBe(0)
    expect(has(round(), "wield")).toBeFalse()
    refused(); ataxia_selfArmOut = nil; refused()                      -- no round of ours wielded it since
    expect(forgot).toBe(0)
  end)
  it("a wield that never came keeps the good id: stupidity, and a staff that the item list does not show in our hand (three refusals then)", function()
    local function world(wielded) monk({ form = "Oak" }); ataxiaTemp.shikudoStaves = { ["489282"] = { name = "an oak staff", wielded = wielded } } end
    world(true); ataxia.afflictions.stupidity = true
    for _ = 1, 6 do refused(); round() end
    expect(forgot).toBe(0)
    world(false); refused()
    round(); refused(); round(); refused(); expect(forgot).toBe(0)
    round(); refused(); expect(forgot).toBe(1)
    round(); refused(); round(); refused(); expect(forgot).toBe(1)   -- the count begins again
  end)
  it("the way in of a hit and run brings the wield once", function()
    monk({ form = "Oak" }); refused()
    expect((kept("wield staff489282;combo 477001 " .. RAIN))).toBe("wield staff489282;combo 477001 " .. OAK)
    expect((kept("combo 477001 " .. RAIN))).toBe("wield staff489282;combo 477001 " .. OAK)
    clock = clock + 21
    expect((kept("wield staff489282;combo 477001 " .. RAIN))).toBe("combo 477001 " .. OAK)
  end)
  it("against a player it stays what it was: 006 forgets the id", function()
    monk({ form = "Oak" }); target = "Titonus"; refused()
    expect(forgot).toBe(1)
    monk({ form = "Oak" }); ataxiaBasher.enabled = false; refused()
    expect(forgot).toBe(1)
    expect(ataxiaTemp.monkNoStaff).toBeNil()
  end)
end)

describe("a class change ends the old class's form", function()
  local function tick(class, ...)
    gmcp.Char.Status.class = class
    rows(...)
    systemDefup, load_Combat_Tables, ataxia_classDefupNotice, ataxiagui_updateVitals = function() end, function() end, nil, function() end
    ataxia_isClass = function(c) return class:lower() == c end
    shikudo_checkForms, get_Battlerage = function() end, function() end
    local okT, errT = pcall(ataxia_Vitals_Update)
    -- What comes after the class block needs the whole client; the block itself must have run.
    if not okT and ataxiaTemp.class ~= class then error(errT, 0) end
  end
  it("away from Monk the form is gone; back with no Form row the round adopts one", function()
    monk({ form = "Rain", kata = 7 })
    ataxiaTemp.skillsAt = clock
    tick("Serpent")
    expect(ataxia.vitals.form).toBe("None")
    expect(ataxia.vitals.kata).toBeNil()
    expect(ataxiaTemp.skillsAt).toBeNil()                              -- that list was the Monk's
    tick("Monk")
    ataxia.vitals.mp = 7000
    expect(has(round(), "adopt rain form")).toBeTrue()
  end)
  it("a Form row that came with the new class stands, and a class that never had one gets none", function()
    monk(); ataxiaTemp.class = "Serpent"
    tick("Monk", "Form: Oak")
    expect(ataxia.vitals.form).toBe("Oak")
    monk(); ataxiaTemp.class = "Serpent"
    tick("Magi")
    expect(ataxia.vitals.form).toBeNil()
  end)
end)

describe("the start of the basher, the login and the rest", function()
  it("the start: SCS for a Tekura Monk with no stance, DRS for the int one; the staff and Rain for Shikudo", function()
    local src = read(SCR .. "genrunning/003_Engaged_Disengage.lua")
    local start = assert((loadstring or load)(assert(src:match('elseif gmcp%.Char%.Status%.class == "Monk" then\n(.-)\n%s*elseif ataxia_isClass%("Apostate"%)'))))
    local function from(o, more) monk(o); if more then more() end start(); return table.concat(out, "|") end
    expect(from({ stance = "None" })).toBe("scs")
    expect(from({ stance = "None", int = true })).toBe("drs")
    expect(from(nil, function() ataxia.skills, ataxiaTemp.skillsAt, ataxia.vitals.form = { Tekura = "Gifted" }, clock, "Rain" end)).toBe("scs")
    expect(from({ stance = "Scorpion" })).toBe("")
    expect(from({ form = "Oak" })).toBe("")
    expect(from({ form = "Oak", int = true })).toBe("wield staff489282;adopt rain form")
    expect(from(nil)).toBe("wield staff489282;adopt rain form")
  end)
  it("the login stands three rows, and takes the school that the game names", function()
    local src = read(SCR .. "login/001_Login_Function.lua")
    local part = assert(src:match('(if gmcp%.Char%.Status%.class == "Monk" then\n.-\nend\nend)\n'))
    local empty = assert(src:match("\n(ataxia%.vitals = {}\n.-)ataxiaTemp%.class = "))   -- the login empties the vitals first
    local login = assert((loadstring or load)(empty .. part))
    local aliases = {}
    expandAlias = function(a) aliases[#aliases + 1] = a end
    ataxia_loginCuringsetNormal = function() end
    ataxia_loginProfile = function(name) aliases[#aliases + 1] = "defswitch " .. name end -- which name: test_new_player_2026_12_24.lua has the rest
    local function from(o, r) monk(o); if r then gmcp.Char.Vitals.charstats = r end aliases = {}; login(); return aliases[1] end
    expect(from({ stance = "Horse" })).toBe("defswitch tek")
    expect(from({ stance = "None" })).toBe("defswitch tek")
    expect(from({ form = "Rain" })).toBe("defswitch shi")
    expect(from(nil, { "Bleed: 0", "Rage: 0", "Kai: 0" })).toBe("defswitch shi")
  end)
  it("the game's ready lines free his battlerage", function()
    expect(has(read("kb/raw/live/kaido-numbness-cycles_2026-11-23.txt"), "You can use Spinningbackfist again.")).toBeTrue()
    monk({ form = "Oak" })
    local killed = {}
    local was = killTimer
    killTimer = function(id) killed[#killed + 1] = id end
    battleRage_Timers = { small = 11, large = 12, special = 13 }
    ataxiaTemp.monkRipplestrikeReadyAt = clock + 20
    expect(ataxiaBasher_brReady("Spinningbackfist")).toBe("small")
    expect(ataxiaBasher_brReady("Tornadokick")).toBe("large")
    expect(ataxiaBasher_brReady("Scramble")).toBe("special")
    ataxiaBasher_brReady("Ripplestrike")
    killTimer = was
    expect(table.concat(killed, ",")).toBe("11,12,13")
    expect(next(battleRage_Timers)).toBeNil()
    expect(ataxiaTemp.monkRipplestrikeReadyAt).toBeNil()
  end)
  it("Gaital and Maelstrom use the words of the game's records", function()
    expect(has(read("kb/raw/abadmin/shikudo_dawnkick_2046.txt"), "Syntax: DAWNKICK\n")).toBeTrue()
    expect(has(read("kb/raw/abadmin/shikudo_ruku_2499.txt"), "Syntax: RUKU <TORSO|LEFT|RIGHT>")).toBeTrue()
    for _, form in ipairs({ "Gaital", "Maelstrom" }) do
      for _, shield in ipairs({ false, true }) do
        monk({ form = form }); ataxiaBasher.shielded = shield
        local cmd = round()
        expect(cmd:find("ruku torso ") ~= nil).toBeTrue()
        expect(has(cmd, "dawnkick left")).toBeFalse()
      end
    end
  end)
end)

-- The game's own lines of our rounds, through the real triggers of the damage and the cost. The prompt closes the block (trigger 318).
describe("the wade log counts whole attacks of a Monk", function()
  local function body(p) return assert((loadstring or load)(read(TRIG .. p):match("%]%]%-%-\n(.*)$"))) end
  local dealt, used = body("350_Damage_Dealt.lua"), body("curing_bals/014_Recovery_Used.lua")
  local function world(o)
    monk(o)
    bashStats = { totalDamage = 0, combatTime = 1, baseDamage = 0 }
    ataxiaWades, ataxiaAttackDps, ataxiaWhy = nil, nil, nil
    dofile(SCR .. "mnemosyne/020_Wade_Log.lua")
    ataxiaWades.onUsed("Balance"); ataxiaWades.closePrompt()   -- the ripple is open before its first round, as in the tower
  end
  local function feed(l)
    local n, kind = l:match("^Damage dealt: (%d+) %(([^)]+)%)%.$")
    if n then matches = { l, n, kind }; return dealt() end
    local what, sec = l:match("^(%a+) used: ([%d.]+)s%.$")
    if what then matches = { l, what, sec }; return used() end
    if l:match("^%d%d:%d%d:%d%d:%d+ %[") then ataxiaWades.onPrompt() end   -- as trigger 318
  end
  local function result()
    local o, pas = ataxiaTemp.wadeLog.rip.out, 0
    for _, v in pairs(o.pas) do pas = pas + v end
    return o, pas
  end
  it("Tekura: the punches behind the cost line belong to the combo (ours, 2026-11-23)", function()
    world({ stance = "Scorpion" })
    local n = 0
    for l in read("kb/raw/live/kaido-numbness-cycles_2026-11-23.txt"):gmatch("(.-)\n") do
      n = n + 1
      if n >= 102 and n <= 120 then
        if l:find("^You pump out") then ataxiaWades.onRound("tekura combo", "combo 683815 sdk ucp ucp") end
        feed(l)
      end
    end
    local o, pas = result()
    expect(o.atk).toBe(1); expect(o.bal).toBe(1); expect(pas).toBe(0)
    expect(o.pdmg + o.cdmg).toBe(572 + 1784 + 769 + 1784 + 384 + 425)
    expect(o.pk["tekura combo"][1]).toBe(1); expect(o.pk["tekura combo"][2]).toBe(5718)
    feed("Damage dealt: 210 (psychic)."); feed("11:15:01:543 [20041] [100] |(683815)|[]")   -- a passive tick of its own stays one
    o, pas = result()
    expect(o.atk).toBe(1); expect(pas).toBe(210)
  end)
  it("a cost line with no damage (SCS, DIAGNOSE) makes no attack of the next strike", function()
    for _, o in ipairs({ { stance = "Scorpion" }, { form = "Rain", int = true } }) do
      world(o)
      ataxiaWades.onRound("int round", "mind crush 1")
      feed(o.int and "Equilibrium used: 1.56s." or "Balance used: 2.0s."); feed("11:15:01:543 [20041] [100] |(683815)|[]")
      feed("Damage dealt: 900 (physical blunt)."); feed("11:15:02:543 [20041] [100] |(683815)|[]")
      local r, pas = result()
      expect(r.atk).toBe(0); expect(pas).toBe(900)
    end
  end)
  it("Shikudo as before: the cost line closes the attack, and what follows is passive (ours, 2026-11-03)", function()
    world({ form = "Oak" })
    ataxiaWades.onRound("shikudo combo", "combo 1 x")
    for l in read("kb/raw/live/shikudo-bash_2026-11-03.txt"):gmatch("(.-)\n") do
      if not l:match("^%d%d:") then feed(l) end
    end
    feed("Damage dealt: 210 (psychic)."); feed("10:03:13:877 [17449] [98] |[]")
    local o, pas = result()
    expect(o.atk).toBe(1); expect(o.pdmg + o.cdmg).toBe(5988 + 713 + 748); expect(pas).toBe(210)
  end)
  it("MIND CRUSH: its cost line comes first; NUMB and another class's cost line open nothing", function()
    world({ form = "Rain", int = true })
    ataxiaWades.onRound("int round", "mind crush 1")
    feed("Equilibrium used: 2.45s."); feed("Damage dealt: 3000 (psychic)."); feed("13:19:02:384 [13913] [98] |(1)|[]")
    local o, pas = result()
    expect(o.atk).toBe(1); expect(o.eq).toBe(1); expect(o.pdmg + o.cdmg).toBe(3000); expect(pas).toBe(0)
    ataxiaWades.onRound("shikudo combo", "combo 1 x")
    feed("Equilibrium used: 2.45s."); feed("Damage dealt: 210 (psychic)."); feed("13:19:04:384 [13913] [98] |(1)|[]")
    o, pas = result()
    expect(o.atk).toBe(1); expect(pas).toBe(210)
    world({ form = "Rain" }); gmcp.Char.Status.class = "Serpent"; ataxia.vitals.stance = "x"
    ataxiaWades.onRound("bite", "bite 1")
    feed("Damage dealt: 900 (poison)."); feed("Balance used: 2.0s."); feed("Damage dealt: 100 (cold)."); feed("13:19:02:384 [13913] [98] |(1)|[]")
    o, pas = result()
    expect(o.pdmg + o.cdmg).toBe(900); expect(pas).toBe(100)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
