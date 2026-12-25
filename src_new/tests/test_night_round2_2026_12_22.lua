-- test_night_round2_2026_12_22.lua -- v4.7.805: a new player's first session, two clashing commands, and five lines that a pattern missed.
-- REAL code and REAL patterns. The state after a lost link and the Sylvan park are in test_curingset_priorities.lua (it has the game's side).
local mock = require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")
local before = {}
for k, v in pairs(_G) do before[k] = v end
local keepContains = table.contains
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local NOW, sent, said
local function body(path)
  local f = assert(io.open(path)); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
  return assert((loadstring or load)(src:match("%]%]%-%-\n(.*)$"), "=" .. path)), src
end
local function count(what) local n = 0; for _, c in ipairs(sent) do if c == what then n = n + 1 end end return n end
local function world(class)
  NOW, sent, said = 5000, {}, {}
  getEpoch = function() return NOW end
  tempTimer, killTimer = function() return 1 end, function() return true end
  send = function(c) sent[#sent + 1] = c end
  sendGMCP = function() end
  cecho = function(a, b) said[#said + 1] = tostring(b or a) end
  ataxiaEcho = function(t) said[#said + 1] = tostring(t) end
  ataxia_Echo, ataxia_boxEcho = ataxiaEcho, ataxiaEcho
  raiseEvent = function() end
  registerAnonymousEventHandler = function() return 1 end
  killAnonymousEventHandler = function() return true end
  disableTimer, enableTimer = function() return true end, function() return true end
  disabled = {}
  disableTrigger, enableTrigger = function(n) disabled[n] = true end, function() return true end
  table.contains = function(t, v) for _, x in pairs(t or {}) do if x == v then return true end end return false end
  ataxia = { settings = { separator = ";", weapons = {}, use = {}, defences = { current = "", defup = {}, keepup = {} } },
    vitals = { rage = 0, hp = 5000, maxhp = 5000 }, afflictions = {}, defences = {}, denizensHere = {}, playersHere = {} }
  ataxiaBasher = { enabled = false, inMnemosyne = false, battlerage = {}, targetList = {}, ignore = {} }
  ataxiaTemp = {}
  target = 7
  gmcp = { Room = { Info = { num = 5, area = "the Test Wood", name = "a glade", details = {} } }, IRE = { Target = { Info = {} } },
    Char = { Items = {}, Status = { class = class or "Runewarden", name = "Somebody", level = "80" }, Vitals = { ep = 100, maxep = 100 } } }
end

local ok, err = pcall(function()

describe("a Two Handed knight with one weapon holds that weapon", function()
  local SWORD = { id = "555", name = "a bastard sword", attrib = "" }
  local HAMMER = { id = "777", name = "a steel warhammer", attrib = "" }
  local function setup(class, items, weapons)
    world(class)
    ataxia.vitals.knight = "Two Handed"
    get_Battlerage = function() end
    dofile(SCR .. "basher/001_Bashing_Functions.lua")
    dofile(SCR .. "basher/002_Class_Bashing.lua")
    dofile(SCR .. "basher/015_Two_Hand_Raze.lua")
    ataxia.getWeapon = function(n) return ataxia.settings.weapons[n] or n end
    ataxia.settings.weapons = weapons or {}
    if items then
      gmcp.Char.Items.List = { location = "inv", items = items }
      ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.List")
    end
  end
  it("Infernal, a sword only: the hunt starts with the sword and stays on it", function()
    setup("Infernal", { SWORD }, { bastard = "bastard555" })
    expect(ataxiaBasher_knightWield()).toBe("wield bastard555")
    expect(ataxiaBasher_twoHandPick()).toBe("bastard")
    ataxiaBasher.twoHandDps = { bastard = { v = 3, dmg = 100, secs = 50, hits = 5, crits = 0 } }
    expect(ataxiaBasher_twoHandPick()).toBe("bastard") -- the sampling asks for no hammer that he has not
    setup("Infernal", { SWORD })
    expect(ataxiaBasher_knightWield()).toBe("wield bastard")
    setup("Infernal", nil, { bastard = "bastard555" }) -- the inventory did not come yet
    expect(ataxiaBasher_knightWield()).toBe("wield bastard555")
  end)
  it("Infernal, a hammer only, both, or nothing known: the hammer", function()
    setup("Infernal", { HAMMER })
    expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
    ataxiaBasher.twoHandDps = { warhammer = { v = 3, dmg = 100, secs = 50, hits = 5, crits = 0 } }
    expect(ataxiaBasher_twoHandPick()).toBe("warhammer")
    setup("Infernal", { HAMMER, SWORD }, { bastard = "bastard555" })
    expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
    ataxiaBasher.twoHandDps = { warhammer = { v = 3, dmg = 100, secs = 50, hits = 5, crits = 0 } }
    expect(ataxiaBasher_twoHandPick()).toBe("bastard") -- two weapons: the sampling goes on
    setup("Infernal")
    expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
    expect(ataxiaBasher_twoHandMissing("warhammer")).toBeFalse()
  end)
  it("a weapon that arrives counts, and a new list starts again", function()
    setup("Infernal", { SWORD })
    gmcp.Char.Items.Add = { location = "inv", item = HAMMER }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Add")
    expect(ataxiaBasher_twoHandMissing("warhammer")).toBeFalse()
    gmcp.Char.Items.List = { location = "inv", items = { SWORD } }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.List")
    expect(ataxiaBasher_twoHandMissing("warhammer")).toBeTrue()
  end)
  it("one update before any list is no list: both weapons stay in the sampling, and the list is asked for", function()
    setup("Infernal")
    local asked = 0
    sendGMCP = function(m) if m == "Char.Items.Inv" then asked = asked + 1 end end
    gmcp.Char.Items.Update = { location = "inv", item = { id = "777", name = "a steel warhammer", attrib = "lL" } }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Update")
    ataxiaBasher.twoHandDps = { warhammer = { v = 3, dmg = 120000, secs = 200, hits = 100, crits = 0 },
      bastard = { v = 3, dmg = 200000, secs = 200, hits = 100, crits = 0 } }
    for _ = 1, 3 do expect(ataxiaBasher_twoHandPick()).toBe("bastard") end
    expect(asked).toBe(1)
  end)
  it("a saved slot whose item is gone does not count", function()
    setup("Infernal", { SWORD }, { bastard = "bastard555", warhammer = "warhammer777" })
    expect(ataxiaBasher_knightWield()).toBe("wield bastard555")
    expect(ataxiaBasher_twoHandPick()).toBe("bastard")
  end)
  it("a hammer given away is gone, with its id", function()
    setup("Infernal", { SWORD, HAMMER })
    gmcp.Char.Items.Remove = { location = "inv", item = { id = "777" } }
    ataxiaBasher_wieldItemsEvent("gmcp.Char.Items.Remove")
    expect(ataxiaBasher_twoHandMissing("warhammer")).toBeTrue()
    expect(ataxiaTemp.twoHandIds.warhammer).toBeNil()
    expect(ataxiaBasher_knightWield()).toBe("wield bastard")
  end)
  it("a longsword is no two-hander", function()
    local LONG, HELD = { id = "333", name = "a steel longsword", attrib = "" }, { id = "777", name = "a steel warhammer", attrib = "lL" }
    setup("Infernal", { LONG, HELD })
    ataxiaBasher.twoHandDps = { warhammer = { v = 3, dmg = 100, secs = 31, hits = 5, crits = 0 } }
    expect(ataxiaBasher_twoHandPick()).toBe("warhammer")
    expect(ataxiaBasher_twoHandWield("bastard", ";")).toBe("wield bastard;")
    setup("Infernal", { LONG, { id = "9", name = "Doombringer, a maul of bone", attrib = "lL" } })
    expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
  end)
  it("`bash twohand` decides for the Infernal, and never takes the runeblade from a Runewarden", function()
    setup("Infernal", { HAMMER, SWORD }); ataxiaBasher.twoHandMode = "bastard"
    expect(ataxiaBasher_knightWield()).toBe("wield bastard")
    setup("Infernal", { SWORD }); ataxiaBasher.twoHandMode = "warhammer"
    expect(ataxiaBasher_knightWield()).toBe("wield warhammer")
    setup("Runewarden", { HAMMER, SWORD }); ataxiaBasher.twoHandMode = "warhammer"
    expect(ataxiaBasher_knightWield()).toBe("wield bastard")
    setup("Runewarden", { HAMMER })
    expect(ataxiaBasher_knightWield()).toBe("wield bastard")
  end)
end)

describe("`tpr` empties the target list and does nothing else", function()
  -- The matcher of trigger_lib has no lookahead: the guard is read as text, the rest is matched.
  local _, src = body("src_new/aliases/levi_ataxia/for_levi/levi_062424/combat_aliases/006_Manually_Parry.lua")
  local regex = src:match("\nregex: ([^\n]+)")
  local not_, rest = regex:match("^%^%(%?!(%w+)%$%)(.+)$")
  local function takes(cmd) return cmd ~= not_ and TL.matches("^" .. rest, 1, cmd) end
  it("the parry alias leaves it alone, and takes every other form", function()
    expect(not_).toBe("tpr")
    expect(takes("tpr")).toBeFalse()
    for _, c in ipairs({ "pr", "ph", "ptt", "prl", "pll", "pla", "pra", "pc", "pl", "tph", "tprl", "tpra", "tpl" }) do expect(takes(c)).toBeTrue() end
  end)
end)

describe("the prompt trigger with no defence profile", function()
  local run = body(TRIG .. "318_Prompt_Trigger.lua")
  local function setup(profile)
    world("Magi")
    local any
    any = setmetatable({}, { __index = function() return any end, __call = function() return nil end })
    ataxiaTemp.ignoreCrits = true
    if profile then
      ataxia.settings.defences = { current = "p", defup = { p = { rebounding = true } }, keepup = { p = { rebounding = true } } }
    end
    prios = {}
    ataxia_sendCuringPriority = function(c) prios[#prios + 1] = c end
    ataxiaTables = { limbData = {} }
    ataxia_facingClass = function() return "Magi" end
    lb, tAffs, target = {}, {}, "Bob"
    return setmetatable({ ataxia_facingClass = ataxia_facingClass }, { __index = function(_, k)
      local v = _G[k]; if v == nil then return any end; return v
    end, __newindex = function(_, k, v) _G[k] = v end })
  end
  local function go(env) setfenv(run, env); return pcall(run) end
  it("a hunt: no error, and the script reaches its end", function()
    local env = setup(); ataxiaBasher.enabled = true
    local good, why = go(env)
    expect(tostring(good and "" or why)).toBe("")
    expect(ataxiaTemp.ignoreCrits).toBeFalse()
    expect(disabled["Affs Post Queue - Gated"]).toBeTrue()
  end)
  it("a fight, with rebounding of ours up: no error", function()
    local env = setup(); myrebounding = true
    local good, why = go(env)
    expect(tostring(good and "" or why)).toBe("")
    expect(ataxiaTemp.ignoreCrits).toBeFalse()
  end)
  it("with a profile: rebounding is taken out in a hunt, as before", function()
    local env = setup(true); ataxiaBasher.enabled = true
    expect((go(env))).toBeTrue()
    expect(ataxia.settings.defences.keepup.p.rebounding).toBeNil()
    expect(prios[1]).toBe("curing priority defence rebounding reset")
  end)
end)

describe("the defence commands with no profile", function()
  local CONF = "src_new/aliases/levi_ataxia/for_levi/levi_062424/configuration_commands/008_Selfishness___Rebounding___Mass___Breathing.lua"
  it("`sl`, `mass`, `reb` and `br` say so, and change nothing", function()
    for _, c in ipairs({ "sl", "mass", "reb", "br" }) do
      world(); matches = { c, c }
      body(CONF)()
      expect(table.concat(said):find("Not currently in a defup profile", 1, true) ~= nil).toBeTrue()
      expect(#sent).toBe(0)
    end
  end)
  it("with a profile `mass` is still taken off", function()
    world(); matches = { "mass", "mass" }
    ataxia.settings.defences = { current = "p", defup = { p = { mass = true } }, keepup = { p = { mass = true } } }
    body(CONF)()
    expect(ataxia.settings.defences.keepup.p.mass).toBeNil()
    expect(sent[1]).toBe("curing priority defence mass reset")
  end)
  it("the defence report lists what is up", function()
    world()
    dofile(SCR .. "deffing/003_Defence_Reporting.lua")
    echo = function(t) said[#said + 1] = t end
    find_defence = function(d) return d end
    gmcp.Char.Defences = { List = { { name = "blindness" } } }
    ataxia_reportDefences()
    expect(table.concat(said):lower():find("blindness", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("`ashow defup`", function()
  local SHOW = "src_new/aliases/levi_ataxia/for_levi/levi_062424/configuration_commands/006_Show_Defs.lua"
  local function show(defences, up)
    world(); ataxia.settings.defences, ataxia.defences = defences, up or {}
    utf8 = { char = function() return "o" end }
    buildDefsTable = function() ataxiaTables = ataxiaTables or {}; ataxiaTables.defences = { caloric = "insulation", kola = "kola", mass = "density" } end
    body(SHOW)()
    return table.concat(said, "|")
  end
  it("with no profile it says so", function()
    for _, cur in ipairs({ "", "none", false }) do
      expect(show({ current = cur or nil, defup = {}, keepup = {} }):find("No defence profile", 1, true) ~= nil).toBeTrue()
    end
  end)
  it("each row has its own answer, by either name, and a kept one outside the defup list is shown", function()
    local out = show({ current = "p", defup = { p = { caloric = true, kola = true } }, keepup = { p = { kola = true, mass = true } } },
      { insulation = true, density = true })
    expect(out:find("<green>o <red>o <a_darkcyan>caloric", 1, true) ~= nil).toBeTrue()
    expect(out:find("<red>o <green>o <a_darkcyan>kola", 1, true) ~= nil).toBeTrue()
    expect(out:find("<green>o <green>o <a_darkcyan>mass", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("found by running every body once (tools/check_bodies.py)", function()
  local TR = TRIG
  local function fire(file, class, m) world(class); target = "Bob"; tAffs = {}
    isTargeted = function(n) return n == target end
    ataxia_partyCallAllowed = function(n) return n ~= nil end
    ataxiaNDB_Exists = function(n) return n == "Known" end
    ataxiaNDB_getCitizenship = function(n) return n == "Known" and "Ashtan" or "Unknown" end
    matches = m; return body(TR .. file) end
  it("an arrow: one run for the two lines (an AND trigger), the hit on the line after the shot, with the name of the shot", function()
    local f, src = fire("general/005_Shooting.lua", "Sentinel", { "Your arrow strikes true!" })
    expect(src:find("isMultiline: 'yes'", 1, true) ~= nil and src:find("conditonLineDelta: 1", 1, true) ~= nil).toBeTrue()
    multimatches = { { "x", "Bob" }, { "Your arrow strikes true!" } }
    f(); expect(sent[1]).toBe("pt LoS at Bob - Direct Hit"); expect(#sent).toBe(1)
  end)
  it("a druid winds up: the warning shows for everybody, the arc is for our target and a two-handed sword", function()
    local lineOf = "Tabethys slowly pulls back an exquisite staff, readying himself for a devastating strike."
    local g = {}
    for _, p in ipairs(TL.patterns(TR .. "druid/002_Druid_Cheese.lua")) do if p.type == 1 then g[#g + 1] = p end end
    expect(TL.captures(g, lineOf)[2]).toBe("Tabethys")
    local f = fire("druid/002_Druid_Cheese.lua", "Runewarden", { "x", "Stranger" }); ataxia.vitals.knight = "Two Handed"; f()
    expect(#sent).toBe(0); expect(#said).toBe(2)
    f = fire("druid/002_Druid_Cheese.lua", "Runewarden", { "x", "Bob" }); ataxia.vitals.knight = "Sword and Shield"; f()
    expect(#sent).toBe(0)
    f = fire("druid/002_Druid_Cheese.lua", "Runewarden", { "x", "Bob" }); ataxia.vitals.knight = "Two Handed"; f()
    expect(sent[1]).toBe("wield bastard;arc Bob curare")
  end)
  it("a stranger the database does not hold: no error, no pull; a known enemy city is pulled", function()
    fire("280_Skywatch_Pull.lua", "Runewarden", { "x", "Nobodyknown" })(); expect(#sent).toBe(0)
    local known = fire("280_Skywatch_Pull.lua", "Runewarden", { "x", "Known" })
    gmcp.Char.Status.name = "Leviticus" -- his rule; for another player: test_new_player_2026_12_24
    known(); expect(#sent).toBe(1)
  end)
  it("a doll with no count yet", function()
    fire("ataxia/006_Adding_Fashions.lua", "Shaman", { "x" }); deleteLine = function() end
    body(TR .. "ataxia/006_Adding_Fashions.lua")()
    expect(ataxiaTemp.dollFashions).toBe(1)
  end)
  it("a parry line with no Shikudo package", function()
    monk = nil
    expect(pcall(fire("170_Parry_Guard.lua", "Runewarden", { "x", "Bob" }))).toBeTrue()
  end)
  it("`tat` and `tpcs` before their lists", function()
    local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
    world()
    crucialTattoos, talismanPieces, echo = nil, nil, function() end
    body(A .. "177_Ink_Important_Tattoos.lua")(); body(A .. "174_Talisman_Pieces.lua")()
    expect(said[#said]:find("TATTOOS", 1, true) ~= nil).toBeTrue()
  end)
  it("`nt` before the first ENEMIES of the session", function()
    local src = io.open(SCR .. "016_Targeting_Functions.lua"):read("*a"):gsub("\r\n", "\n")
    world(); target = "Bob"; ataxia.playersHere = nil
    table.n_intersection = function(a, b) local o = {}; for _, x in ipairs(a) do for _, y in ipairs(b) do if x == y then o[#o + 1] = x end end end return o end
    assert((loadstring or load)(src:match("(function switchtarget%(%).-\nend\n)")))()
    expect(pcall(switchtarget)).toBeTrue()
    expect(src:find("ataxiaTemp.enemies = ataxiaTemp.enemies or {}", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("found by the second review and by the replay of our own fights", function()
  local AL = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
  local function at(file, m, class) world(class); target = "Bob"; tAffs = {}; matches = m; line = m[1]; partyrelay = false
    isTargeted = function(n) return type(target) == "string" and n == target end
    affs = {}; tarAffed = function(a) affs[a] = true end; erAff = function(a) affs[a] = false end
    selectString, fg, bg, resetFormat, deleteLine = function() return 1 end, function() end, function() end, function() end, function() end
    sendAll = function(...) for _, c in ipairs({ ... }) do if type(c) == "string" then sent[#sent + 1] = c end end end
    return body(file) end
  it("a frost dragon leaves: the direction is the direction, not the pronoun", function()
    local m = TL.captures(TL.patterns(TRIG .. "637_Target_Left.lua"), "Frosty scales scatter around Bob as she leaves to the north.")
    expect(m[2]).toBe("Bob"); expect(m[3]).toBe("north")
  end)
  it("jolted `inwards`: back is out; an unknown word chases nobody, and never the direction of the last fight", function()
    dir_left, chasing_Targets, jumping, tChaseTimer = "east", true, false, nil
    at(TRIG .. "639_MIND_THROWN.lua", { "x", "in" })()
    expect(count("queue addclear free out")).toBe(1)
    dir_left = "east"
    at(TRIG .. "639_MIND_THROWN.lua", { "x", "side" })()
    expect(dir_left).toBeNil(); expect(count("queue addclear free east")).toBe(0); expect(count("cq all")).toBe(1)
  end)
  it("a name that is not on the list takes nobody off it", function()
    for file, list in pairs({ ["allies/006_Remove_Ally.lua"] = "allies", ["enemies/006_Remove_Enemy.lua"] = "enemies" }) do
      local f = at(TRIG .. file, { "x", "Zed" })
      table.index_of = function(t, v) for i, x in ipairs(t) do if x == v then return i end end end
      zgui = { allies = { "Ann", "Ben" }, enemies = { "Ann", "Ben" }, showAllies = function() end, showEnemies = function() end }
      f(); expect(#zgui[list]).toBe(2)
      matches = { "x", "Ann" }; f(); expect(table.concat(zgui[list], ",")).toBe("Ben")
    end
  end)
  it("a warded curse: the curse is taken back, not the person's name, and only from our target", function()
    local convert = function(c) return c == "clumsy" and "clumsiness" or c end
    local f = at(TRIG .. "shaman/003_Jinx_Stopped.lua", { "x", "Bob", "clumsy" }, "Shaman"); curseConvert = convert; f()
    expect(affs.clumsiness).toBe(false); expect(affs.curseward).toBe(true); expect(affs.paralysis).toBeNil(); expect(tAffs.bleed).toBe(0)
    f = at(TRIG .. "shaman/003_Jinx_Stopped.lua", { "x", "Ann", "clumsy" }, "Shaman"); f()
    expect(next(affs)).toBeNil()
  end)
  it("a warded curse takes back only what that curse gave, and `bleed` keeps the count", function()
    local function cursed(had)
      at(TRIG .. "shaman/001_Curses.lua", { "x", "Bob", "asthma" }, "Shaman")
      curseConvert, shaman, tzantzacurse = function(c) return c end, { spiritisbound = function() return false end }, nil
      haveAff = function(a) return a == "asthma" and had end
      body(TRIG .. "shaman/001_Curses.lua")()
      matches = { "x", "Bob", "asthma" }; body(TRIG .. "shaman/003_Jinx_Stopped.lua")()
      return affs.asthma
    end
    expect(cursed(true)).toBe(true); expect(cursed(false)).toBe(false)
    at(TRIG .. "shaman/002_Jinx.lua", { "x", "asthma", "clumsiness", "Bob" }, "Shaman") -- a jinx: each of its two for itself
    haveAff = function(a) return a == "asthma" end
    body(TRIG .. "shaman/002_Jinx.lua")()
    tarAffed("asthma", "clumsiness"); affs.asthma, affs.clumsiness = true, true
    for _, c in ipairs({ "asthma", "clumsiness" }) do matches = { "x", "Bob", c }; body(TRIG .. "shaman/003_Jinx_Stopped.lua")() end
    expect(affs.asthma).toBe(true); expect(affs.clumsiness).toBe(false)
    local f = at(TRIG .. "shaman/003_Jinx_Stopped.lua", { "x", "Bob", "bleed" }, "Shaman"); tAffs.bleed = 400; f()
    expect(affs.bleed).toBeNil(); expect(tAffs.bleed).toBe(360)
    f = at(TRIG .. "shaman/016_Bleed_Curse.lua", { "x", "Ann" }, "Shaman"); tAffs.bleed, deselect = 160, function() end; f()
    expect(tAffs.bleed).toBe(160)
    matches = { "x", "Bob" }; f(); expect(tAffs.bleed).toBe(210)
  end)
  it("a denizen picked by hand that shields is razed, also when an older pick has another name", function()
    for _, t in ipairs({ "77", 77 }) do
      for _, old in ipairs({ false, "a bat" }) do
        local f = at(TRIG .. "336_Mob_Shielded.lua", { "x", "a rat" }); target, secondTarget = t, old or nil
        ataxia.denizensHere = { [77] = "a rat" }; ataxiaBasher.enabled = true -- a number, as update_stuff/003 writes it
        ataxiaBasher_towerBoon, ataxiaBasher_validTargets, bashConsoleEcho = function() return false end, function() return 1 end, function() end
        f(); expect(ataxiaBasher.shielded).toBe(true)
        ataxiaBasher.shielded = false; matches = { "x", "a bat" }; f(); expect(ataxiaBasher.shielded).toBe(false)
      end
    end
  end)
  it("two triggers of several lines read what Mudlet fills", function()
    local f = at(TRIG .. "682_Jack-in-the-Box_two.lua", {}); local warned
    ataxia_setWarning = function(t) warned = t end; gmcp.Char.Name = { name = "Somebody" }
    multimatches = { { "x" }, { "x", "Somebody" } }; f(); expect(warned:find("Jack", 1, true) ~= nil).toBeTrue()
    f = at(TRIG .. "blade_dance/001_Blade_Jab_-_Arms.lua", {}); bardtempo, bardtemposequence = "front", 0
    multimatches = { { "x", "left" }, { "" }, { "You deal damage." } }; f(); expect(affs.brokenleftarm).toBe(true)
    bardtempo = "back"; f(); expect(affs.weariness).toBe(true)
  end)
  it("the one who embeds a retardation is still known after the next line", function()
    local _, src = body(TRIG .. "retardation_detection/002_Embedded.lua")
    expect(src:find("\nmStayOpen: 0\n", 1, true) ~= nil).toBeTrue()
  end)
  it("the bear's claws and a read aura change nothing on our target when they are about another person", function()
    at(TRIG .. "logographs/002_Haemophilia_Bear.lua", { "x", "Ann" })(); expect(next(affs)).toBeNil(); expect(tAffs.bleed).toBeNil()
    at(TRIG .. "logographs/002_Haemophilia_Bear.lua", { "x", "Bob" })(); expect(affs.haemophilia).toBe(true); expect(tAffs.bleed).toBe(100)
    at(TRIG .. "511_Readaura_Get_Affs.lua", { "x", "Ann", "0", "0" })(); expect(next(affs)).toBeNil()
    readAuraAffs = nil
    at(TRIG .. "511_Readaura_Get_Affs.lua", { "x", "Bob", "0", "1" })(); expect(affs.asthma).toBe(false); expect(affs.addiction).toBe(true)
  end)
  it("without the mapper: WHO HERE ends its catcher, and a mount is recorded with `aconfig gallop on`", function()
    local f = at(TRIG .. "who_here/002_whoHereCatch.lua", { "x" }); zgui, mmp = {}, {}
    f(); expect(disabled.whoHereCatch).toBe(true); expect(#zgui.whoRoomList).toBe(0)
    mmp = { pdb_lastupdate = { Ann = 1 } }; f(); expect(zgui.whoRoomList[1]).toBe("Ann")
    for file, up in pairs({ ["735_Mounted_1.lua"] = true, ["736_Dismounted.lua"] = false }) do
      f = at(TRIG .. file, { "x" }); mmp = {}; ataxia.settings.autogallop = true
      local got; ataxiaBasher_mountedSet = function(v) got = v end
      f(); expect(got).toBe(up)
    end
  end)
  it("`to` says one thing", function()
    local f = at(AL .. "037_CHASE.lua", { "to" }); local lines = {}
    mmp = { pdb = { Bob = "a glade" }, echo = function(t) lines[#lines + 1] = t end, getnums = function() return { 5 } end, gotoRoom = function() end,
      cleanAreaName = function(a) return a end, areatabler = { "Wood" } }
    getRoomArea = function() return 1 end
    f(); expect(#lines).toBe(1); expect(lines[1]:find("Going to Bob in Wood", 1, true) ~= nil).toBeTrue()
  end)
  it("before their lists: F11, an inked tattoo, `afish bait`, `bash add`, `pillage status`, a clumsy evileye", function()
    local f = at(TRIG .. "tattoo_stuff/006_Tattoo_Inked.lua", { "x", "moon" }); crucialTattoos = nil; f(); expect(#sent).toBe(0)
    at(AL .. "fishing/005_Set_Bait.lua", { "x", "worm" })(); expect(said[1]:find("afish init", 1, true) ~= nil).toBeTrue()
    f = at(TRIG .. "463_CLUMSY_CHECK.lua", { "x" }); deadaff = nil; f(); deadaff = "asthma"; f(); expect(tAffs.asthma).toBe(false)
    f = at(AL .. "lists/002_Display_Mobs_To_Add.lua", { "bash add" }); ataxia.denizensHere = { [7] = "a rat" }; ataxiaBasher.targetList.x = {}
    local links = {}; echoLink = function(n) links[#links + 1] = n end; ataxiaBasher_areaKey = function() return "x" end
    ataxiaBasher_isOwnDenizen = function() return false end
    f(); expect(links[1]).toBe("a rat")
    f = at(TRIG .. "clean-up/006_Inrift.lua", { "x", "1", "ferrum", "4201" }); riftMsgList = nil; f()
    dofile(SCR .. "misc_scripts/051_Caravan_Pillage.lua"); leviEcho = function(_, t) said[#said + 1] = t end
    leviCaravan_command("fight off"); leviCaravan_command("status"); expect(#said >= 2).toBeTrue()
  end)
  it("harvesting by hand and a failed path need no area path", function()
    world(); ataxiaBasher_path = nil; ataxiaBasher.enabled, ataxiaBasher.manual = true, true
    dofile(SCR .. "genrunning/001_Bashing_API.lua"); ataxiaBasher_pathFail(); ataxiaBasher_roomBashed()
    expect(#ataxiaBasher_path).toBe(0)
  end)
  it("the windows of allies, enemies and the room draw before the game sent anything", function()
    world(); zgui, room_exitstr = {}, nil; local drawn = {}
    mmp = { cleanAreaName = function(a) return a end, cleanroomname = function(a) return a end }
    clearWindow, clearUserWindow, cecho = function() end, function() end, function(w) drawn[#drawn + 1] = w end
    table.size = function(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end
    for _, f in ipairs({ "004_showAllies", "005_showEnemies", "008_showRoomInfo" }) do dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/update_windows/" .. f .. ".lua") end
    zgui.showAllies(); zgui.showEnemies(); zgui.showRoomInfo()
    expect(drawn[1]).toBe("roomInfoDisplay")
  end)
end)

describe("three commands that two aliases took", function()
  local L = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
  local function run(file, class, cmd)
    world(class); target = "Bob"; tAffs = {}; ataxiaTemp.fractures = { crackedribs = 0 }
    ataxia_isClass = function(c) return class:lower() == c end
    matches = { cmd, cmd:sub(2) }
    body(L .. file)()
    return #sent
  end
  it("`qll` of a Runewarden, `en` of a Blademaster", function()
    expect(run("undead/002_^q(ll_rl_t_h_ra_la)$.lua", "Runewarden", "qll")).toBe(0)
    expect(run("undead/002_^q(ll_rl_t_h_ra_la)$.lua", "Undead", "qll")).toBe(1)
    expect(run("046_ENMESH.lua", "Blademaster", "en")).toBe(0)
    expect(run("046_ENMESH.lua", "Black Dragon", "en")).toBe(1)
  end)
  -- `mmap` and `tpr` are patterns: tools/check_alias_clash.py (CI step alias-clash).
end)

describe("`atinstall` leaves the parry on and the settings whole", function()
  it("parry on; the lists that the login fills are there again", function()
    world("Magi")
    getMudletHomeDir = function() return "/tmp/none" end
    deepcopy = function(t) return t end
    ataxiaNDB_Install = function() end
    _ataxia_backup = {}
    dofile(SCR .. "001_Save_Load_Settings.lua")
    dofile(SCR .. "misc_scripts/004_Retardation_Management.lua")
    dofile(SCR .. "003_Install_System.lua")
    ataxia_precacheShow = function() end
    local asked = 0
    ataxiaCheckForMissing = function() asked = asked + 1; ataxia.settings.lustlist = ataxia.settings.lustlist or {}; seen = #sent end
    ataxia_installSystem()
    expect(ataxia.settings.use.parry).toBeTrue()
    expect(asked).toBe(1)
    expect(seen).toBe(0) -- before the lines go out, so that they use the filled settings
    ataxiaCheckForMissing = nil
    ataxia_installSystem()
  end)
  it("installed with no new login: a PvP round is built, parry and all", function()
    world("Magi")
    getMudletHomeDir = function() return "/tmp/none" end
    deepcopy = function(t) return t end
    ataxiaNDB_Install = function() end
    _ataxia_backup = {}
    for _, f in ipairs({ "001_Save_Load_Settings", "misc_scripts/004_Retardation_Management", "003_Install_System",
      "ataxia/003_Queueing_Related", "self_limb_tracking/002_Track_The_Damage", "self_limb_tracking/003_Parrying" }) do dofile(SCR .. f .. ".lua") end
    ataxia_precacheShow, ataxiaCheckForMissing = function() end, nil
    ataxia.parrying = nil
    ataxia_installSystem()
    local built, round = pcall(combatQueue)
    expect(built).toBeTrue()
    expect(tostring(round):find("parry right leg", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("an attack by hand before the first hunt", function()
  for class, line in pairs({ ["Black Dragon"] = "dragonfear 13", Shaman = "invoke korkma 13" }) do
    it(class, function()
      world(class)
      stormhammerTargets = nil
      get_Battlerage = function() end
      dofile(SCR .. "basher/001_Bashing_Functions.lua")
      dofile(SCR .. "basher/002_Class_Bashing.lua")
      dofile(SCR .. "genrunning/002_search_targets.lua")
      expect(type(stormhammerTargets)).toBe("table")
      local asked = 0
      ataxiaBasher_validTargets = function() asked = asked + 1; stormhammerTargets = { 11, 12, 13 }; return 3 end
      ataxiaBasher.battlerage, battleRage_Timers = { [class] = {} }, {}
      ataxia.vitals.rage = 29
      local round = ataxiaBasher_assembleBattlerage()
      expect(asked >= 1).toBeTrue()
      expect(tostring(round):find(line, 1, true) ~= nil).toBeTrue()
    end)
  end
end)

describe("without the mapper package the room window has its two names", function()
  it("given by the stub, and never put over a real mapper's", function()
    world()
    dofile(SCR .. "misc_scripts/038_Own_Items.lua")
    mmp = nil
    ataxia_mapperStub()
    expect(mmp.cleanAreaName("Testland")).toBe("Testland")
    expect(mmp.cleanroomname(nil)).toBe("")
    zgui, room_exitstr = {}, "n"
    clearUserWindow = function() end
    string.title = string.title or function(s) return s end
    dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/update_windows/008_showRoomInfo.lua")
    zgui.showRoomInfo()
    expect(table.concat(said):lower():find("a glade - the test wood", 1, true) ~= nil).toBeTrue()
    local own = function() return "own" end
    mmp = { startup = function() end, cleanAreaName = own }
    ataxia_mapperStub()
    expect(mmp.cleanAreaName).toBe(own); expect(mmp.cleanroomname).toBeNil()
  end)
end)

describe("the start and the end of a hunt", function()
  local function setup(class)
    world(class)
    zgui, ataxia.usegui, ataxiaTemp.class = nil, false, class:lower()
    local any
    any = setmetatable({}, { __index = function() return any end, __call = function() return nil end })
    dofile(SCR .. "genrunning/003_Engaged_Disengage.lua")
    local env = setmetatable({}, { __index = function(_, k) local v = _G[k]; if v == nil and k ~= "getCurExp" and k ~= "getCurGold" then return any end; return v end,
      __newindex = function(_, k, v) _G[k] = v end })
    setfenv(basher_engaged, env); setfenv(basher_disengaged, env)
  end
  local function hands() return table.concat(sent, ";") end
  it("a Serpent's saved whip is the one that is wielded", function()
    setup("Serpent"); ataxia.settings.weapons.lash = "whip777"
    basher_engaged()
    expect(hands():find("wield left whip777;wield right shield", 1, true) ~= nil).toBeTrue()
    expect(hands():find("lash", 1, true)).toBeNil()
  end)
  it("with none saved both words go out, the rounds' word last", function()
    setup("Serpent"); basher_engaged()
    expect(hands():find("wield left lash;wield left whip;wield right shield", 1, true) ~= nil).toBeTrue()
  end)
  it("a Fire Lord's burning is parked once, so the swap waits for the set's list", function()
    local keep, get, got = ataxia_sendPrioSwap, ataxia_getPrio, nil
    ataxia_sendPrioSwap = function(cmd, _, wait) got = { cmd, wait } end
    ataxia_getPrio = function() return 0 end
    setup("fire Elemental Lord"); basher_engaged() -- GMCP's own spelling (ataxia_ndb/003)
    ataxia_sendPrioSwap, ataxia_getPrio = keep, get
    expect(got[1]).toBe("curing priority burning 26;curing priority burning4 26;curing priority burning5 26")
    expect(got[2]).toBeTrue()
  end)
  it("an end with no recorded start is no error", function()
    setup("Serpent"); getCurExp, getCurGold, saveAfterHunt = nil, nil, function() end
    ataxiaBasher_alert = function() end
    basher_disengaged()
    expect(table.concat(said):find("Started at (? / ?g)", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("lines of our logs that a pattern missed", function()
  local function groups(file, line) return TL.captures(TL.patterns(TRIG .. file), line) end
  it("the waxy coating of a sileris stops a bite", function() -- kb/raw/logs/2026-12-17_unnamed_serpent-vs-serpent_noresult_tRUG9RVQ.txt:219
    expect(groups("707_Sileris_True.lua", "You try to bite Thato, but your fangs are stopped by an odd waxy coating.")[2]).toBe("Thato")
    expect(groups("707_Sileris_True.lua", "You try to bite Ryhn, but your fangs are stopped by an odd metallic coating.")[2]).toBe("Ryhn")
  end)
  it("a death by the arrow", function() -- kb/raw/logs/ours/2026-11-03_081009_Froedine.log:1248
    local l = "Unable to withstand the arrow piercing his chest, Grulk stumbles to the ground, collapsing in a pool of his own blood."
    expect(groups("401_Target_Has_Died.lua", l)[2]).toBe("Grulk")
  end)
  it("the four ways to vanish and the stomp", function() -- kb/raw/logs/ours/2026-11-11_100548_Akri.log:3071
    for line, dir in pairs({
      ["Tharonus, riding a phantom sea turtle, glances to the northwest and vanishes."] = "northwest",
      ["Tharonus, riding a phantom sea turtle, glances up and vanishes."] = "up",
      ["Tharonus glances to the north and vanishes."] = "north",
      ["Tharonus stomps out to the east, shaking the ground with each step."] = "east",
      ["Tharonus, riding a phantom sea turtle, stomps out to the east, shaking the ground with each step."] = "east",
    }) do
      local m = groups("637_Target_Left.lua", line)
      expect(m and m[2]).toBe("Tharonus"); expect(m and m[3]).toBe(dir)
    end
  end)
  it("the radiation, near and far", function() -- kb/raw/logs/ours/2026-11-06_120238_Aegoth.log:1589, 2026-12-18_135810_Dunn.log:2695
    local p = TL.patterns(TRIG .. "660_Sublimation_Radiation.lua")
    local far = "The temperature of the air abruptly begins to rise, a strange glittering haze filling the air in the distance"
    expect(TL.anyMatches(p, far .. ".")).toBeTrue()
    expect(TL.anyMatches(p, far .. " as Armali begins to turn the world aflame.")).toBeTrue()
    expect(TL.anyMatches(p, "Armali spreads her hands, the air beginning to fill with a strange glittering haze as the temperature abruptly begins to rise...")).toBeTrue()
    expect(TL.anyMatches(p, "Armali spreads her hands.")).toBeFalse()
  end)
  it("the severed arm muscles", function() -- kb/raw/logs/ours/2026-12-02_104923_Harkon.log:475
    local all = TL.patterns(TRIG .. "416_Clumsiness_1.lua")
    local l = "Ryssa severs the muscles in the left arm of Antoninus with a precise blow of her translucent sword."
    expect(TL.captures({ all[#all] }, l)[2]).toBe("Antoninus")
  end)
end)

end)

table.contains = keepContains
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
mock.reset()
if not ok then error(err) end
