-- test_new_player_2026_12_24.lua -- a player with a fresh profile, no artefacts and another class gets nothing of Leviticus's, and Leviticus
-- keeps what he had. Found in a walk through login, setup, install and first hunt with 25 classes and specs. REAL scripts, aliases and triggers.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end
-- Fields of tables that every test file shares: the restore of _G at the end does not reach them.
local fields = { { table, "contains", table.contains }, { table, "save", table.save }, { table, "load", table.load }, { io, "exists", io.exists },
  { string, "starts", string.starts } }
-- In the whole suite the functions of earlier files are still loaded (the lily, the send throttle): only what this file loads counts.
for k, v in pairs(before) do if type(v) == "function" and type(k) == "string" and k:find("^ataxia") then _G[k] = nil end end
local TL = dofile("src_new/tests/trigger_lib.lua")
local R = "src_new/scripts/levi_ataxia/levi/ataxia/"
local S = "src_new/scripts/levi_ataxia/levi/levi_scripts/"
local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/"
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"

local NOW, sent, said, typed, later = 5000, {}, {}, {}, {}
local function source(path)
  local f = assert(io.open(path, "rb"), path); local src = f:read("*a"):gsub("\r\n", "\n"); f:close()
  return src
end
local function body(path) return assert((loadstring or load)(source(path):match("%]%]%-%-\n(.*)$"), "=" .. path)) end
local function alias(path, ...) sent, said = {}, {}; matches = { "x", ... }; body(A .. path)() end
local function trigger(path, ...) sent, said = {}, {}; matches = { "x", ... }; body(T .. path)() end
local function luaFiles(dir)
  local files = {}
  local p = io.popen('dir /s /b "' .. dir:gsub("/", "\\") .. '*.lua" 2>nul')
  for f in p:lines() do files[#files + 1] = f end
  p:close()
  if #files == 0 then p = io.popen('find "' .. dir .. '" -name "*.lua"'); for f in p:lines() do files[#files + 1] = f end p:close() end
  return files
end
local function heard(what) return table.concat(said, "\n"):find(what, 1, true) ~= nil end
local function out() return table.concat(sent, " | ") end
local function has(what) for _, c in ipairs(sent) do if c == what then return true end end return false end

-- A new world. `name` "Leviticus" is the maintainer, everybody else is a stranger with empty settings.
local function world(name, class, city)
  NOW, sent, said, typed = 5000, {}, {}, {}
  getEpoch = function() return NOW end
  later = {}
  tempTimer, killTimer = function(s, f) later[#later + 1] = { s = s, f = f } return #later end, function() return true end
  for _, f in ipairs({ "selectString", "setBold", "fg", "deselect", "resetFormat", "deleteLine", "setTriggerStayOpen" }) do _G[f] = function() end end
  send = function(c) sent[#sent + 1] = c end
  sendAll = function(...) for _, c in ipairs({ ... }) do if type(c) == "string" then sent[#sent + 1] = c end end end
  cecho = function(a, b) said[#said + 1] = tostring(b or a) end
  echo, ataxiaEcho, ataxia_Echo, ataxia_boxEcho = cecho, cecho, cecho, cecho
  expandAlias = function(c) typed[#typed + 1] = c end
  raiseEvent = function() end
  registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() return true end
  disableTrigger, enableTrigger = function() return true end, function() return true end
  createStopWatch, startStopWatch, stopStopWatch = function() return 1 end, function() end, function() return 0 end
  table.contains = function(t, v) for k, x in pairs(t or {}) do if x == v or k == v then return true end end return false end
  string.starts = function(s, p) return s:sub(1, #p) == p end
  ataxia_saveSettings = function() end
  ataxia_paused, ataxia_inParty = function() return false end, nil
  utf8 = { char = function() return "-" end }
  target = "Foeman"
  gmcp = { Room = { Info = { num = 5, area = "the Test Wood", name = "A glade" } },
    Char = { Name = { name = name }, Status = { name = name, class = class or "Magi", city = city or "Ashtan (4)", level = 1, gold = 0 }, Vitals = {} } }
  ataxia = { settings = { separator = ";", weapons = {}, use = {}, defences = { current = "", defup = {}, keepup = {} } },
    vitals = { hp = 3000, maxhp = 3000 }, afflictions = {}, defences = {}, denizensHere = {} }
  ataxiaTemp, ataxiaBasher, ataxiaNDB = {}, { targetList = {}, enabled = false }, { players = {}, cityEnemies = {} }
  mmp, classDetect, ataxiaGoWade, ataxia_artefact, leviSetup = { pause = function() end }, nil, nil, nil, nil
  dofile(R .. "misc_scripts/038_Own_Items.lua")
end

local ok, err = pcall(function()

describe("a line of the game that only Leviticus answers", function()
  local ROWS = {
    { "014_LIFEGIVER.lua", "get lifegiver" }, { "017_RAGEBLADE.lua", "get rageblade" }, { "019_WAR_VEIL.lua", "get veil;wear veil" },
    { "020_LUCKBRINGER.lua", "get luckbinder;wear luckbinder" }, { "030_Ok.lua", "ok" }, { "031_WHeel.lua", "spin wheel" },
    { "032_Learning_Two.lua", "queue add eq learn 70 vodun from drasmer" },
    { "mining/003_Prospect_Specific.lua", "clt8 Started prospect for - iron - at A glade in the Test Wood | "
      .. "clan mmc tell Started prospectv2 for x at A glade in the Test Wood" },
    { "mining/004_Prospect_General.lua", "clan mmc tell Started prospect for - General A glade in the Test Wood" },
    { "pve/002_Re_Wield.lua", "wield left fang;wield right shield" },
    { "creville/001_Creville_Surgeon.lua", "give 31046 to 105817 | give 148591 to 105817 | give 25973 to 105817 | give 175580 to 105817 | give 185179 to 105817" },
    { "creville/003_Escort_the_nurse.lua", "agree 259761" }, { "creville/004_Prisoner_escort.lua", "give 85662 to 122769" },
    { "arankesh/005_HIT_OFF.lua", "goto 39952" },
    -- "Bob tells you, "Locate Kross"": for another player this wiped the queue, cost a FARSEE and answered the one who asked.
    { "locate/002_LocateTell2.lua", "cq all;farsee Kross", "Bob", "Kross" }, { "locate/003_Party_Locate.lua", "cq all;farsee Kross", "Bob", "Kross" },
    { "locate/005_Locate3.lua", "cq all;farsee Kross", "Bob", "Kross" },
  }
  it("he keeps each of the seventeen; another player sends nothing", function()
    for _, row in ipairs(ROWS) do
      for who, want in pairs({ Leviticus = row[2], Somebody = "" }) do
        world(who)
        expandAlias = send
        locateon = nil
        trigger(row[1], row[3] or "iron", row[4])
        expect(row[1] .. ": " .. out()).toBe(row[1] .. ": " .. want)
        expect(locateon).toBe(row[4] and who == "Leviticus" and true or nil)
      end
    end
  end)
  it("his two channels are deleted for him; for a citizen of Ashtan the first is their own city channel", function()
    local function gone(who, text)
      world(who)
      local n = 0
      deleteFull = function() n = n + 1 end
      line = text
      trigger("011_GAG2.lua")
      return n
    end
    for _, text in ipairs({ '(Ashtan): Bob says, "Hail."', '(Consortium): Bob says, "Hail."' }) do
      expect(gone("Leviticus", text)).toBe(1); expect(gone("Somebody", text)).toBe(0)
    end
    expect(gone("Somebody", "You eat a kola nut.")).toBe(1)
    expect(gone("Somebody", "(Party): Bob says, \"Hail.\"")).toBe(1) -- no pattern of this trigger: the rule names two channels only
  end)
  it("a knight on a hunt who set the slots gets the weapons back, once in 5 s; a class without a slot is not sent to the slots", function()
    local function refused(class, spec, weapons, hunt)
      ataxia.vitals.knight, ataxia.settings.weapons, ataxiaBasher.enabled = spec, weapons, hunt
      gmcp.Char.Status.class = class
      trigger("pve/002_Re_Wield.lua")
      return out()
    end
    world("Somebody")
    ataxia.getWeapon = function(slot) return ataxia.settings.weapons[slot] or slot end
    assert(loadstring(source(R .. "basher/002_Class_Bashing.lua"):match("\n(function ataxiaBasher_knightWield%(%).-\nend)\n")))()
    local mine = { weapon1 = "scimitar7", weapon2 = "scimitar8" }
    expect(refused("Runewarden", "Dual Cutting", mine, true)).toBe("wield left scimitar7;wield right scimitar8")
    expect(#said).toBe(0)
    NOW = NOW + 4; expect(refused("Runewarden", "Dual Cutting", mine, true)).toBe("")
    NOW = NOW + 1; expect(refused("Runewarden", "Dual Cutting", mine, true)).toBe("wield left scimitar7;wield right scimitar8")
    expect(refused("Runewarden", "Dual Cutting", {}, true)).toBe(""); expect(heard("levi setup weapons")).toBeTrue(); expect(heard("in your inventory")).toBeTrue()
    -- A slot of another spec, or one of two: the word "scimitar" would go out every 5 s, and nothing said which slot is empty.
    for _, r in ipairs({ { "Runewarden", "Dual Cutting", { longsword = "longsword7" } }, { "Infernal", "Dual Blunt", mine },
      { "Runewarden", "Dual Cutting", { weapon1 = "scimitar7" } }, { "Infernal", "Two Handed", mine }, { "Runewarden", nil, mine } }) do
      NOW = NOW + 60
      expect(refused(r[1], r[2], r[3], true)).toBe(""); expect(heard("levi setup weapons")).toBeTrue()
    end
    -- A Paladin and an Unnamable who set the slots were told every minute to set them.
    NOW = NOW + 60
    expect(refused("Paladin", "Dual Cutting", mine, true)).toBe("wield left scimitar7;wield right scimitar8"); expect(#said).toBe(0)
    NOW = NOW + 5; expect(refused("Unnamable", "Two Handed", { warhammer = "warhammer9" }, true)).toBe("wield warhammer9")
    NOW = NOW + 5; expect(refused("Unnamable", "Two Handed", { bastard = "bastard9", warhammer = "warhammer9" }, true)).toBe("wield bastard9")
    NOW = NOW + 5; expect(refused("Runewarden", "Sword and Shield", { longsword = "longsword7" }, true)).toBe("wield left longsword7;wield right shield")
    NOW = NOW + 5; expect(refused("Runewarden", "Dual Blunt", { mstar1 = "m1", mstar2 = "m2" }, true)).toBe("wield left m1;wield right m2")
    NOW = NOW + 60
    expect(refused("Runewarden", "Dual Cutting", mine, false)).toBe(""); expect(heard("levi setup weapons")).toBeTrue()
    NOW = NOW + 60
    for _, class in ipairs({ "Magi", "Depthswalker", "Monk", "Serpent", "Paladin", "Unnamable" }) do -- each has a slot on that page
      expect(refused(class, nil, {}, true)).toBe(""); expect(class .. tostring(heard("levi setup weapons"))).toBe(class .. "true")
      NOW = NOW + 60
    end
    expect(refused("Blue Dragon", nil, {}, true)).toBe("")
    expect(heard("levi setup weapons")).toBeFalse(); expect(heard("you hold no weapon for this attack")).toBeTrue()
  end)
  it("a knight on a hunt is no Dragon, also when he is Leviticus: his own two weapons, not the fang", function()
    world("Leviticus")
    ataxia.getWeapon = function(slot) return ataxia.settings.weapons[slot] or slot end
    assert(loadstring(source(R .. "basher/002_Class_Bashing.lua"):match("\n(function ataxiaBasher_knightWield%(%).-\nend)\n")))()
    ataxia.vitals.knight, ataxia.settings.weapons = "Dual Cutting", { weapon1 = "scimitar7", weapon2 = "scimitar8" }
    gmcp.Char.Status.class, ataxiaBasher.enabled = "Infernal", true
    trigger("pve/002_Re_Wield.lua"); expect(out()).toBe("wield left scimitar7;wield right scimitar8")
    NOW, ataxia.settings.weapons = NOW + 60, {}
    trigger("pve/002_Re_Wield.lua"); expect(out()).toBe(""); expect(heard("levi setup weapons")).toBeTrue()
    ataxiaBasher.enabled = false
    trigger("pve/002_Re_Wield.lua"); expect(out()).toBe("wield left fang;wield right shield")
    gmcp.Char.Status.class, ataxiaBasher.enabled = "Blue Dragon", true
    trigger("pve/002_Re_Wield.lua"); expect(out()).toBe("wield left fang;wield right shield")
  end)
  it("no weapon for an attack: the other player is told where to set one, once a minute", function()
    world("Somebody"); trigger("pve/002_Re_Wield.lua")
    expect(heard("levi setup weapons")).toBeTrue()
    NOW = NOW + 30; trigger("pve/002_Re_Wield.lua")
    expect(#said).toBe(0)
    NOW = NOW + 31; trigger("pve/002_Re_Wield.lua")
    expect(heard("levi setup weapons")).toBeTrue()
  end)
end)

describe("a typed command with an item of Leviticus", function()
  local function traits(list)
    local t = {}
    for name in (list .. ", master contemplator, decorated"):gmatch("[^,]+") do t[#t + 1] = (name:gsub("^ ", "")) end
    return t
  end
  local function paragons(a, b, c)
    return "pry armour embrasure 1;pry armour embrasure 2;pry armour embrasure 3;insert paragon" .. a .. " into armour embrasure 1;insert paragon" .. b
      .. " into armour embrasure 2;insert paragon" .. c .. " into armour embrasure 3"
  end
  -- { file, the text of a send or the six traits beside the two that every list has, the three paragons 2 s later }
  local GUARDED = {
    { "031_SHOP_ENTRY", "g pouch from kitbag;g key from pouch;unlock door down;open door down;down;put key in pouch;put pouch in kitbag" },
    { "032_SHOP_OUT", "g pouch from kitbag;g key from pouch;unlock door up;open door up;up;put key in pouch;put pouch in kitbag" },
    { "039_SHROOM", "cq all;g mushroom from kitbag;attach mushroom to monolith" },
    { "085_Siren_Song", "queue add free open bottle527390" },
    { "086_Ride_Home", "get mushroom from pack;put 50 monolith in pack;attach mushroom to monolith;say ride home" },
    { "090_Armour_Paragons", "queue addclear free pry all;insert paragon417591 into armour embrasure 1; insert paragon361796 into armour embrassure 2;"
      .. "insert paragon514466 into armour embrassure 3" },
    { "091_death_horn", "blow 170111" },
    { "094_Reflections", "cq all;clearqueue all;queue addclear freestand point  wand234800 at me" },
    { "095_Portal", "point wand409987 at Foeman" },
    { "096_Mage_PvE", traits("quick-witted, fully fit, marksman, lucky, brilliance, in service"), paragons(361796, 343178, 514466) },
    { "097_Serpent_PvE", nil, paragons(361796, 500167, 514466) },
    { "098_Shikudo_Pve", traits("nimble, fully fit, marksman, lucky, improved physique, in service"), paragons(361796, 417591, 514466) },
    { "099_^pariahpve$", traits("nimble, fully fit, marksman, lucky, brilliance, in service"), paragons(361796, 500167, 514466) },
    { "100_BM_Pve_Traits", traits("nimble, fully fit, marksman, lucky, health inspector, in service") },
    { "101_^stickpvp$", traits("nimble, fully fit, marksman, health inspector, improved physique, in service"), paragons(500167, 514466, 417591) },
    { "102_Class_PvP", traits("quick-witted, fully fit, marksman, health inspector, brilliance, in service"), paragons(500167, 424404, 417591) },
    { "103_Psion_PVP", traits("nimble, fully fit, marksman, mind warden, health inspector, in service") },
    { "104_^inkmonkpvp$", traits("quick-witted, fully fit, marksman, health inspector, brilliance, in service") },
  }
  it("each of the eighteen says why and sends nothing for another player; for him it sends what it sent", function()
    for _, row in ipairs(GUARDED) do
      local f = row[1]
      world("Somebody"); alias(f .. ".lua")
      expect(f .. out() .. #later).toBe(f .. "0")
      expect(heard("Nothing sent: this command uses")).toBeTrue()
      world("Leviticus"); alias(f .. ".lua")
      expect(#said).toBe(0)
      if type(row[2]) == "table" then
        local got = {}
        for name in out():gmatch("trait select ([^;]+) confirm") do got[#got + 1] = name end
        expect(#got).toBe(8)
        table.sort(got); table.sort(row[2])
        expect(f .. table.concat(got, ", ")).toBe(f .. table.concat(row[2], ", "))
      else
        expect(f .. out()).toBe(f .. (row[2] or ""))
      end
      sent = {}
      for _, t in ipairs(later) do expect(t.s).toBe(2); assert(loadstring(t.f))() end
      expect(f .. out()).toBe(f .. (row[3] or ""))
    end
  end)
  it("the form aliases leave the mapper alone, `gu` and `inc` set the basher, `bh` takes the player's blade and leaves the curing on", function()
    local function run(who, file, class)
      world(who, class); expandAlias = send
      alias(file .. ".lua")
      return out()
    end
    expect(run("Somebody", "042_LESSERFORM")).toBe("clearqueue all;lesserform")
    expect(run("Leviticus", "042_LESSERFORM")).toBe("clearqueue all;lesserform | mconfig gallop true | mi | mconfig gare false")
    expect(run("Somebody", "earth_lord/002_DEFORM")).toBe("clearqueue all;forsake earth;wear scalemail;wield shield")
    expect(ataxia.settings.paused).toBeFalse()
    expect(run("Leviticus", "earth_lord/002_DEFORM")).toBe("clearqueue all;forsake earth;wear scalemail;wield shield | mconfig gallop true | mi")
    expect(run("Leviticus", "043_GUT", "Blue Dragon")).toBe("kconfig bashing attackcommand stand/wield shield/gut &tar")
    expect(run("Leviticus", "044_INCANTATION", "Blue Dragon")).toBe("kconfig bashing attackcommand stand/wield shield/incantation &tar")
    expect(run("Somebody", "044_INCANTATION", "Blue Dragon")).toBe("bash incant")
    expect(run("Somebody", "044_INCANTATION", "Magi")).toBe("")
    ataxiaBasher.dragonIncant = true; gmcp.Char.Status.class = "Blue Dragon"; alias("044_INCANTATION.lua")
    expect(out()).toBe("") -- `bash incant` is a switch: a second one would turn it off
    ataxiaBasher.jabBash, ataxiaBasher.wotBash, ataxiaBasher.rageWas = true, true, "x"
    local saved = 0; ataxia_saveSettings = function() saved = saved + 1 end
    alias("043_GUT.lua")
    expect(saved).toBe(1); expect(ataxiaBasher.rageWas).toBeNil()
    expect(out()).toBe(""); expect(heard("using gut")).toBeTrue()
    expect(ataxiaBasher.dragonIncant or ataxiaBasher.jabBash or ataxiaBasher.wotBash).toBeFalse()
    expect(run("Somebody", "030_BEHEAD")).toBe("clearqueue all | setalias lvbehead unwield shield/wield longsword left/behead Foeman | queue addclear free lvbehead")
    ataxia.settings.weapons = { weapon1 = "scimitar7", battleaxe = "battleaxe9" }; alias("030_BEHEAD.lua")
    expect(sent[2]).toBe("setalias lvbehead unwield shield/wield battleaxe9 left/behead Foeman")
    for slot, id in pairs({ bastard = "bastard5", longsword = "longsword3" }) do -- the sword of the spec before the axe
      ataxia.settings.weapons = { weapon1 = "scimitar7", battleaxe = "battleaxe9", [slot] = id }; alias("030_BEHEAD.lua")
      expect(sent[2]).toBe("setalias lvbehead unwield shield/wield " .. id .. " left/behead Foeman")
    end
    expect(run("Leviticus", "030_BEHEAD")).toBe("curing off | clearqueue all | setalias kickass unwield shield/wield longsword left/behead Foeman | queue addclear free kickass")
  end)
  it("held by vines: his bracers burn them; a player without such bracers sends nothing", function()
    world("Leviticus"); trigger("279_Vines_1.lua")
    expect(out()).toBe("queue addclear free point bracers151113 at vines")
    world("Somebody"); trigger("279_Vines_1.lua")
    expect(out()).toBe("")
    ataxia_artefact = function(p) return p == "fire_mastery" and { id = "88" } or nil end
    trigger("279_Vines_1.lua")
    expect(out()).toBe("queue addclear free point bracers88 at vines")
  end)
  it("the icewall and the firelash use the player's own bracers, and say so when he has none", function()
    world("Leviticus"); alias("081_Icewall.lua", "nw")
    expect(out()).toBe("queue add free point bracers417868 northwest")
    alias("081_Icewall.lua", "o")
    expect(out()).toBe("queue add free point bracers417868 out")
    alias("083_Firelash.lua", "v")
    expect(out()).toBe("queue addclear free point bracers151113 at vines")
    world("Somebody"); alias("081_Icewall.lua", "nw")
    expect(#sent).toBe(0); expect(heard("Bracers of Frost")).toBeTrue()
    alias("083_Firelash.lua", "i")
    expect(#sent).toBe(0); expect(heard("Bracers of Flame")).toBeTrue()
    ataxia_artefact = function(p) return p == "frost_mastery" and { id = "77" } or p == "fire_mastery" and { id = "88" } or nil end
    alias("081_Icewall.lua", "nw")
    expect(out()).toBe("queue add free point bracers77 northwest")
    alias("083_Firelash.lua", "i")
    expect(out()).toBe("queue addclear free point bracers88 at icewall")
  end)
  it("`ggg` and `cr` take the gold from the player's own container", function()
    world("Leviticus"); alias("020_GET_SECURE_GOLD.lua")
    expect(out()).toBe("g pouch33977 from kitbag;g gold from pouch33977")
    alias("022_BUY_CREDITS.lua", "5", "9000")
    expect(out()).toBe("clearqueue all;g pouch from kitbag;g gold from pouch;credits buy 5 at 9000;put gold in tophat")
    world("Somebody"); ataxiaBasher.goldPack = "pack5"; alias("020_GET_SECURE_GOLD.lua")
    expect(out()).toBe("get gold from pack5")
    alias("022_BUY_CREDITS.lua", "5", "9000")
    expect(out()).toBe("clearqueue all;get gold from pack5;credits buy 5 at 9000;put gold in pack5")
  end)
  it("an illusion shows the name of the one who casts it", function()
    for _, f in ipairs({ "092_Shield_Illusion_Me", "093_Lyre_Illusion", "telepathy/009_Mind_Hallucinate_Legs",
      "telepathy/010_Mind_Hallucinate_Attack_monk_legs", "telepathy/011_Mind_Hallucinate_DSl" }) do
      world("Somebody"); alias(f .. ".lua")
      expect(out():find("Somebody", 1, true) ~= nil).toBeTrue()
      expect(out():find("Leviticus", 1, true)).toBeNil()
      world("Leviticus"); alias(f .. ".lua")
      expect(out():find("Leviticus", 1, true) ~= nil).toBeTrue()
    end
  end)
end)

describe("the player's own settings in the game", function()
  local function hunt(name, class)
    world(name, class)
    ataxiaTemp.class = class:lower()
    lockRoom, search_targets, ataxia_isClass = function() end, function() end, function() return false end
    dofile(R .. "genrunning/003_Engaged_Disengage.lua")
    sent = {}
    basher_engaged()
  end
  it("the start of a hunt does not touch CONFIG MAPSHOW, and a Dragon of any colour wields what he has", function()
    for _, c in ipairs({ "Black", "Blue", "Golden", "Green", "Red", "Silver" }) do
      hunt("Somebody", c .. " Dragon")
      expect(out()).toBe("unwield left;unwield right;wield right shield")
    end
    hunt("Leviticus", "Blue Dragon")
    expect(out()).toBe("config mapshow off | unwield left;unwield right;wield left fang;wield right shield")
  end)
  it("the start of an Infernal's hunt asks for his hyena and his channels (basher/005); the branch that called her could never run", function()
    local n = 0
    for _, class in ipairs({ "Infernal", "Runewarden" }) do
      ataxiaBasher_infernalStart = function() n = n + 1 end
      hunt("Somebody", class); expect(n).toBe(1)
    end
    ataxiaBasher_infernalStart = nil
  end)
  it("nor does a Depthswalker's login or a locate touch CONFIG PAGELENGTH", function()
    local function walker(name)
      world(name, "Depthswalker")
      dofile(R .. "class_things/002_Depthswalker.lua")
      sent = {}
      ataxia_depthswalkerReset()
      return out()
    end
    expect(walker("Somebody")).toBe("ab terminus")
    expect(walker("Leviticus")).toBe("config pagelength 200 | Ab terminus | config pagelength 60")
    for file, name in pairs({ ["001_Locate_System.lua"] = "LocateSystem", ["002_Locate_World.lua"] = "LocateWorld" }) do
      for who, want in pairs({ Somebody = "who b", Leviticus = "config pagelength 250 | who b | config pagelength 30" }) do
        world(who)
        tempTimer = function(s, f) if type(f) == "function" and s < 1 and #sent < 4 then f() end return 1 end
        _G[name] = nil
        dofile(S .. "locate_relay/" .. file)
        local ls = _G[name]
        ls.queue, ls.finish = {}, function() end
        ls.beginWhob()
        ls.whobActive = true
        ls.whobFinish()
        expect(name .. out()).toBe(name .. want)
      end
    end
  end)
  -- "[Type MORE" has no other reader: triggers 752 and 756 stand under 750, which is off. Each answer has its own end, and an end that never
  -- comes does not hold anything.
  describe("a long answer that comes in pages", function()
    local trigs, timers
    local function pages(name, class)
      world(name, class)
      trigs, timers = {}, {}
      tempRegexTrigger = function(p, f) trigs[#trigs + 1] = { p = p, f = f }; return #trigs end
      killTrigger = function(id) if trigs[id] then trigs[id].f = nil end end
      tempTimer = function(s, f) timers[#timers + 1] = { at = NOW + s, f = f }; return #timers end
      killTimer = function(id) if timers[id] then timers[id].f = nil end end
    end
    local function row(text)
      for _, t in ipairs(trigs) do
        if t.f and t.p == [[^\[Type MORE if you wish]] and text:find("^%[Type MORE if you wish") then t.f() end
      end
    end
    local function pass(seconds)
      NOW = NOW + seconds
      for i = 1, #timers do local t = timers[i]; if t.f and t.at <= NOW then local f = t.f; t.f = nil; if type(f) == "function" then f() end end end
    end
    local MORE = "[Type MORE if you wish to continue reading. (29% shown)]"
    it("nobody else answers: the parent of 752 and 756 is off", function()
      expect(source(T .. "750_Who_Grouping.lua"):find("isActive: 'no'", 1, true) ~= nil).toBeTrue()
      for _, f in ipairs({ "752_Need_More.lua", "756_Prompt.lua" }) do expect(source(T .. f):find("- Who Grouping", 1, true) ~= nil).toBeTrue() end
    end)
    it("a locate reads every page, stops at the total, and goes on when the total never comes", function()
      for file, name in pairs({ ["001_Locate_System.lua"] = "LocateSystem", ["002_Locate_World.lua"] = "LocateWorld" }) do
        for _, who in ipairs({ "Somebody", "Leviticus" }) do
          pages(who)
          mmp = {}
          _G[name] = nil
          dofile(S .. "locate_relay/" .. file)
          local ls = _G[name]
          local done = 0
          ls.finish = function() done = done + 1 end
          LocateSystem, LocateWorld = LocateSystem or {}, LocateWorld or {}
          local function mores() local n = 0; for _, c in ipairs(sent) do if c == "more" then n = n + 1 end end return n end
          ls.queue = { "Foe" }; ls.beginWhob(); pass(0.2)
          expect(has("who b")).toBeTrue()
          row(MORE); row(MORE)
          expect(name .. mores()).toBe(name .. "2")
          ls.whobParseLine("Foe                 (A glade)")
          matches = { "Total: 3" }; body(T .. "locate_relay/005_WhoB_End.lua")()
          expect(ls.whobActive).toBeFalse(); expect(done).toBe(1)
          row(MORE)
          expect(name .. mores()).toBe(name .. "2") -- a page of the player's own is the player's
          pass(60)
          expect(done).toBe(1)
          -- No total: ten seconds after the last page it goes on with what it has.
          ls.whobResults = {}; ls.queue = { "Foe" }; ls.beginWhob(); pass(0.2)
          pass(8); row(MORE); pass(8)
          expect(ls.whobActive).toBeTrue()
          pass(3)
          expect(ls.whobActive).toBeFalse(); expect(heard("did not come to its end")).toBeTrue()
          sent = {}; pass(1)
          expect(name .. out()).toBe(name .. "farsee Foe")
        end
      end
    end)
    it("AB TERMINUS: both answers of the login are read to the end; without an end a typed one is not hidden", function()
      pages("Somebody", "Depthswalker")
      dofile(R .. "class_things/002_Depthswalker.lua")
      ataxia_depthswalkerReset(); ataxia_depthswalkerReset()
      row(MORE); updating_terminus_abilities = false; row(MORE) -- the end of the first answer, then a page of the second
      expect(out()).toBe("ab terminus | ab terminus | more | more")
      pass(11)
      expect(heard("did not come to its end")).toBeFalse()
      row(MORE)
      expect(#sent).toBe(4)
      ataxia_depthswalkerReset(); pass(11)
      expect(updating_terminus_abilities).toBeFalse(); expect(heard("did not come to its end")).toBeTrue()
      -- The last row of the last answer ends the reader: a page of the player's own HELP gets no `more`.
      ataxia_depthswalkerReset(); ataxia_depthswalkerReset()
      sent = {}
      local function last() matches = { "To gain further information" }; body(T .. "depthswalker/003_End_Trigger.lua")() end
      row(MORE); last(); row(MORE)
      expect(out()).toBe("more | more")
      last(); row(MORE)
      expect(#sent).toBe(2)
      ataxia_depthswalkerReset(); row(MORE)
      expect(out()).toBe("more | more | ab terminus | more")
    end)
  end)
  it("SWARMS goes out for a Pariah only", function()
    for class, want in pairs({ Magi = "", Pariah = "swarms" }) do
      world("Somebody", class)
      pariah = nil
      dofile(R .. "ataxia/007_Pariah_things.lua")
      sent, said = {}, {}
      pariah.state.burrow = true
      ataxia_resetPariah()
      expect(out()).toBe(want)
      expect(pariah.state.burrow).toBeFalse()
      expect(#said).toBe(class == "Pariah" and 1 or 0)
    end
  end)
end)

describe("the defence profile at the login", function()
  -- The real levilogin; what this file does not hold is a stub that does nothing.
  local function login(name, class, defences, knight, before)
    world(name, class)
    ataxia.settings.defences = defences
    dofile(R .. "deffing/002_Deffing_Up.lua")
    gmcp.Char.Vitals = { charstats = { "a", "b", "c", knight == "Stance" and "Stance: None" or "Spec: " .. (knight or "none") } }
    ataxia.vitals.knight = knight
    ataxia.getWeapon = function(slot) return slot end
    local any
    any = setmetatable({}, { __index = function() return any end, __call = function() return any end, __concat = function() return "" end, __newindex = function() end })
    local env = setmetatable({}, { __index = function(_, k) local v = _G[k]; if v ~= nil then return v end return any end, __newindex = function(_, k, v) _G[k] = v end })
    setfenv(assert(loadfile(R .. "login/001_Login_Function.lua")), env)()
    ataxia_isClass = function(c) return c:lower() == class:lower() end
    -- The real school of a Monk (basher/002): a row "Stance: ..." is Tekura.
    local school = source(R .. "basher/002_Class_Bashing.lua"):match("\n(local function noneOf%(.-\nfunction ataxiaBasher_monkSchool%(%).-\nend)\n")
    assert(loadstring(school))()
    if before then before() end
    levilogin()
    local t = {}
    for _, c in ipairs(typed) do if c:find("^def") then t[#t + 1] = c end end
    return table.concat(t, " | ")
  end
  local function defs(current, names, last)
    local d = { current = current, defup = {}, keepup = {}, lastByClass = last }
    for _, n in ipairs(names) do d.defup[n], d.keepup[n] = {}, {} end
    return d
  end
  it("Leviticus's names stay his: switch and defup, in each class that has one", function()
    expect(login("Leviticus", "Serpent", defs("", { "serp" }))).toBe("defswitch serp | defup serp")
    expect(login("Leviticus", "Apostate", defs("", { "apoo" }))).toBe("defswitch apoo | defup apoo")
    expect(login("Leviticus", "Runewarden", defs("", { "rdwc" }), "Two Handed")).toBe("defswitch rdwc | defup rdwc")
    expect(login("Leviticus", "Blue Dragon", defs("", { "dragon" }))).toBe("defup dragon")
    expect(heard("No defence profile")).toBeFalse()
    expect(login("Leviticus", "Serpent", defs("", { "rdwc" }))).toBe("") -- a name that he deleted or renamed
    expect(heard("No defence profile serp: nothing raises your defences.")).toBeTrue()
  end)
  -- Class, spec of a knight, the name in levilogin, and whether that branch sends the switch too.
  local BRANCHES = {
    { "Monk", nil, "shi", true }, { "Monk", "Stance", "tek", true }, { "Psion", nil, "psion", true }, { "Bard", nil, "bard", true },
    { "Apostate", nil, "apoo", true }, { "Blademaster", nil, "bm", true }, { "Serpent", nil, "serp", true },
    { "Runewarden", "Dual Blunt", "rdwb", true }, { "Runewarden", "Sword and Shield", "rdwc", true },
    { "Runewarden", "Dual Cutting", "rdwc", true }, { "Runewarden", "Two Handed", "rdwc", true },
    { "Infernal", "Sword and Shield", "isnb", true }, { "Infernal", "Dual Blunt", "idwb", true },
    { "Infernal", "Dual Cutting", "idwc", true }, { "Infernal", "Two Handed", "i2h", true },
    { "earth Elemental Lord", nil, "earthlord" }, { "Earth Lord", nil, "earth" },
    { "Silver Dragon", nil, "dragon" }, { "Blue Dragon", nil, "dragon" }, { "Golden Dragon", nil, "dragon" }, { "Red Dragon", nil, "dragon" },
    { "Green Dragon", nil, "dragon" }, { "Black Dragon", nil, "dragon" },
  }
  it("each of the 23 branches: his profile for him, their own for another player", function()
    for _, b in ipairs(BRANCHES) do
      local class, spec, name = b[1], b[2], b[3]
      local id = class .. " " .. tostring(spec) .. ": "
      expect(id .. login("Leviticus", class, defs("", { name }), spec)).toBe(id .. (b[4] and "defswitch " .. name .. " | " or "") .. "defup " .. name)
      expect(id .. login("Somebody", class, defs("hunt", { "hunt" }), spec)).toBe(id .. "defup hunt")
    end
  end)
  it("another player gets the profile he last raised as this class, else the one that was on, else none and one line", function()
    expect(login("Somebody", "Serpent", defs("hunt", { "hunt", "fight" }, { Serpent = "fight" }))).toBe("defup fight")
    expect(login("Somebody", "Serpent", defs("hunt", { "hunt" }))).toBe("defup hunt")
    expect(heard("You have no defence profile")).toBeFalse()
    expect(login("Somebody", "Serpent", defs("", {}))).toBe("")
    expect(heard("You have no defence profile")).toBeTrue()
    expect(login("Somebody", "Magi", defs("", {}))).toBe("")
    expect(heard("aconfig profile create")).toBeTrue()
  end)
  it("a profile that belongs to another class stays down; one line says what to type", function()
    expect(login("Somebody", "Monk", defs("rw", { "rw", "x" }, { Runewarden = "rw" }))).toBe("")
    expect(heard("I know no defence profile for Monk yet")).toBeTrue()
    expect(login("Somebody", "Runewarden", defs("rw", { "rw", "x" }, { Runewarden = "rw" }), "Two Handed")).toBe("defup rw")
    expect(heard("I know no defence profile")).toBeFalse()
  end)
  it("a profile that has Leviticus's name is a profile; a second login of the session asks again", function()
    expect(login("Somebody", "Serpent", defs("", { "serp" }))).toBe("defswitch serp | defup serp")
    expect(heard("no defence profile")).toBeFalse()
    ataxia.settings.defences = defs("", { "serp", "staff" }, { Magi = "staff" })
    gmcp.Char.Status.class, typed = "Magi", {}
    levilogin()
    expect(typed[#typed]).toBe("defup staff")
  end)
  it("a class with no branch of its own raises its profile too; Leviticus raises those by hand", function()
    for _, class in ipairs({ "Magi", "Priest", "Depthswalker", "Pariah" }) do
      expect(class .. login("Somebody", class, defs("hunt", { "hunt" }))).toBe(class .. "defup hunt")
      expect(class .. login("Leviticus", class, defs("magi", { "magi" }))).toBe(class .. "")
      expect(heard("no defence profile")).toBeFalse()
    end
  end)
  it("the class change is read from the line: GMCP can still name the old class", function()
    login("Somebody", "Serpent", defs("snake", { "snake", "dark" }, { Serpent = "snake", Apostate = "dark" }))
    typed = {}; trigger("021_CLASS_SWAP_Apostate.lua")
    expect(table.concat(typed, "|")).toBe("defup dark")
    login("Somebody", "Serpent", defs("snake", { "snake" }, { Serpent = "snake" }))
    typed = {}; trigger("021_CLASS_SWAP_Apostate.lua")
    expect(table.concat(typed, "|")).toBe("")
  end)
  -- What a login or a class change writes into the save: the real systemDefup behind `defup`.
  local function real()
    isDefenceForCurrentClass, ataxia_defenceTakesPriority, checkSSCErrors = function() return true end, function() return true end, function() end
    ataxia_pveFilterDefences, ataxia_dropTattooDefences, ataxia_metabolise = nil, nil, nil
    expandAlias = function(c) typed[#typed + 1] = c; local p = c:match("^defup (.+)$"); if p then systemDefup(p) end end
  end
  it("the change to Apostate stores the profile for Apostate, also when GMCP still names the old class", function()
    login("Somebody", "Magi", defs("mage", { "mage", "dark" }, { Magi = "mage", Apostate = "dark" }))
    real(); trigger("021_CLASS_SWAP_Apostate.lua")
    local d = ataxia.settings.defences
    expect(d.current).toBe("dark"); expect(d.lastByClass.Magi).toBe("mage"); expect(d.lastByClass.Apostate).toBe("dark")
    login("Leviticus", "Serpent", defs("serp", { "serp", "apoo" }, { Serpent = "serp" }))
    real(); trigger("021_CLASS_SWAP_Apostate.lua")
    d = ataxia.settings.defences
    expect(d.lastByClass.Serpent).toBe("serp"); expect(d.lastByClass.Apostate).toBe("apoo")
    expandAlias("defup serp") -- the next one by hand goes to the class that GMCP names
    expect(d.lastByClass.Serpent).toBe("serp"); expect(d.lastByClass.Apostate).toBe("apoo")
  end)
  it("another character of the same Mudlet profile does not get the profile that was on", function()
    login("Leviticus", "Serpent", defs("", { "serp", "apoo" }))
    real(); expandAlias("defup apoo")
    local d = ataxia.settings.defences
    expect(d.currentOf).toBe("Leviticus")
    d.lastByClass = nil
    expect(login("Somebody", "Priest", d)).toBe("")
    expect(d.lastByClass).toBeNil(); expect(d.current).toBe("apoo")
    d.currentOf = "Somebody"
    expect(login("Somebody", "Priest", d)).toBe("defup apoo")
    -- `defswitch` says whose it is too: the hint of the login teaches that command.
    d.currentOf, d.lastByClass = "Leviticus", nil
    alias("configuration_commands/002_Switch_to_without_deffing.lua", "serp")
    expect(d.current).toBe("serp"); expect(d.currentOf).toBe("Somebody")
    expect(login("Somebody", "Priest", d)).toBe("defup serp")
  end)
  it("Leviticus gets his names only: without the profile nothing is raised, as before", function()
    expect(login("Leviticus", "Infernal", defs("bm", { "bm", "idwc" }, { Blademaster = "bm", Infernal = "idwc" }), "Two Handed")).toBe("")
  end)
  it("an Infernal's armour keeps the channels that the player chose", function()
    local function at20()
      for _, t in ipairs(later) do if t.s == 20 and type(t.f) == "string" and t.f:find("armour", 1, true) then sent = {}; assert(loadstring(t.f))(); return out() end end
    end
    login("Somebody", "Infernal", defs("", {}), "Dual Cutting"); expect(at20()).toBe("wear armour")
    login("Leviticus", "Infernal", defs("", { "idwc" }), "Dual Cutting")
    expect(at20()).toBe("wear armour;hellforge channel relentless;hellforge channel conqueror")
  end)
  it("a login forgets which channels of the armour are up", function()
    login("Leviticus", "Infernal", defs("", { "idwc" }), "Dual Cutting", function() ataxiaTemp.hellforge = { relentless = true, conqueror = true } end)
    expect(ataxiaTemp.hellforge).toBeNil()
  end)
  it("MASTERY belongs to Dual Cutting (ABADMIN 553), for an Infernal too", function()
    for spec, want in pairs({ ["Dual Cutting"] = true, ["Sword and Shield"] = false, ["Dual Blunt"] = false, ["Two Handed"] = false }) do
      login("Somebody", "Infernal", defs("", {}), spec)
      expect(spec .. tostring(out():find("mastery on", 1, true) ~= nil)).toBe(spec .. tostring(want))
      expect(out():find("hyena recall", 1, true) ~= nil).toBeTrue()
    end
  end)
  it("a separator that an old save holds is named once a session", function()
    local function warned(sep)
      login("Somebody", "Magi", defs("hunt", { "hunt" }))
      dofile(R .. "misc_scripts/020_Setup_Wizard.lua")
      ataxia.settings.separator, said = sep, {}
      levilogin()
      local first = heard("Keep the ;"); said = {}
      levilogin()
      return first, heard("Keep the ;")
    end
    local a, b = warned(";;")
    expect(a).toBeTrue(); expect(b).toBeFalse()
    expect(warned(";")).toBeFalse()
  end)
  it("the unanswered tries of DEAF and BLIND belong to the character who sent them", function()
    login("Somebody", "Monk", defs("", {}))
    ataxiaTemp.senseTries = { class = "Monk", said = {}, deafness = 3 }
    levilogin()
    expect(ataxiaTemp.senseTries).toBeNil()
  end)
  it("what we know of the legend deck belongs to the character who has it", function()
    login("Somebody", "Monk", defs("", {}))
    ldm = { state = {} }
    dofile(R .. "basher/010_Mnemosyne_Legend_Deck.lua")
    local function known() ataxiaTemp.ldeckListed, ataxiaTemp.ldeckListAt, ataxiaTemp.maranSeen, ataxiaTemp.ldeckAsks = { Maran = true }, NOW, true, 3 end
    ataxiaTemp.loginName = nil; levilogin(); known()
    levilogin(); expect(ataxiaBasher_holdsMaran()).toBeTrue() -- the same character
    gmcp.Char.Name, gmcp.Char.Status.name = nil, nil
    levilogin(); expect(ataxiaBasher_holdsMaran()).toBeTrue() -- not named yet
    gmcp.Char.Name = { name = "Other" }
    levilogin(); sent = {}
    expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe("ldeck list")
    expect(ataxiaTemp.ldeckAsks).toBeNil(); expect(ataxiaTemp.ldeckListAt).toBeNil()
  end)
  it("the change to Apostate asks the same question", function()
    login("Somebody", "Apostate", defs("mine", { "mine" }))
    typed = {}; trigger("021_CLASS_SWAP_Apostate.lua")
    expect(table.concat(typed, "|")).toBe("defup mine")
    login("Leviticus", "Apostate", defs("", { "apoo" }))
    typed = {}; trigger("021_CLASS_SWAP_Apostate.lua")
    expect(table.concat(typed, "|")).toBe("defup apoo")
  end)
end)

describe("our own city is the player's, not Mhaldor", function()
  local function people(name, city)
    world(name, "Monk", city)
    dofile(R .. "ataxia_ndb/003_ataxiaNDB_API.lua")
    ataxiaNDB.players = { Mhaldo = { city = "Mhaldor" }, Ashta = { city = "Ashtan" } }
    ataxia_partyCallAllowed = function() return true end
  end
  -- isTargeted, ataxia_isFriend: the real ones (016).
  local function with016(list)
    dofile(R .. "016_Targeting_Functions.lua")
    for k, v in pairs(list or {}) do ataxiaTemp[k] = v end
    ataxia_partyCallAllowed = function() return true end
  end
  it("another player's skywatch pulls the target and listed enemies, no ally and no stranger; Leviticus keeps his rule", function()
    local function pulls(name, who, list)
      people(name, name == "Leviticus" and "Mhaldor (3)" or "Ashtan (4)")
      ataxiaNDB.players.Friend, ataxiaNDB.players.Neutral = { city = "Cyrene" }, { city = "Cyrene" }
      with016(list)
      trigger("280_Skywatch_Pull.lua", who)
      return out()
    end
    local PULL = "queue addclear free touch tentacle "
    expect(pulls("Somebody", "Friend", { allies = { "Friend" } })).toBe("")
    expect(pulls("Somebody", "Neutral")).toBe("")
    expect(pulls("Somebody", "Mhaldo", { enemies = { "Mhaldo" } })).toBe(PULL .. "Mhaldo")
    expect(pulls("Somebody", "Mhaldo", { enemies = { "Mhaldo" }, allies = { "Mhaldo" } })).toBe("")
    expect(pulls("Somebody", "Ashta", { enemies = { "Ashta" } })).toBe("") -- our own citizen
    expect(pulls("Somebody", "Foeman")).toBe(PULL .. "Foeman") -- the target
    -- A shortened target: the ally who flies past does not become the target (isTargeted completes a name).
    people("Somebody", "Ashtan (4)"); with016({ allies = { "Groan" } }); target = "gro"
    trigger("280_Skywatch_Pull.lua", "Groan"); expect(out()).toBe(""); expect(target).toBe("gro")
    ataxiaTemp.enemies = nil -- no list read yet, and Mudlet's table.contains takes no nil
    table.contains = function(l, v) for _, x in pairs(l) do if x == v then return true end end return false end
    trigger("280_Skywatch_Pull.lua", "Neutral"); expect(out()).toBe("")
    expect(pulls("Leviticus", "Neutral")).toBe(PULL .. "Neutral")
    expect(pulls("Leviticus", "Mhaldo")).toBe("")
    expect(pulls("Leviticus", "Nobodyknown")).toBe("")
  end)
  it("the party reads what happened, not the author's words", function()
    local function said016(name, file, a, b) world(name); with016(); trigger(file, a, b); return out() end
    expect(said016("Somebody", "illusions/008_Green_Inhitbit.lua", "Foeman")).toBe("pt Foeman: inhibited, no healing")
    expect(said016("Somebody", "dw/001_Aeon.lua", "Foeman")).toBe("pt Foeman: aeon, asthma next")
    expect(said016("Leviticus", "illusions/008_Green_Inhitbit.lua", "Foeman")).toBe("pt Inhibt delivered to the fat slut Foeman It will not heal!")
    expect(said016("Leviticus", "dw/001_Aeon.lua", "Foeman")).toBe("pt Foeman: AEONED, hit that fucker with asthma!")
  end)
  it("the miss of a Magi who is with us is followed up; the miss of an enemy on our ally is not", function()
    local function follow(class, allies)
      world("Somebody", class); with016({ allies = allies })
      trigger("general/011_Third_Party_Transfix_Unblind.lua", "Aegoth", "Dunn")
      return out()
    end
    expect(follow("Magi", { "Dunn" })).toBe("")
    expect(follow("Magi", { "Aegoth" })).toBe("queue addclear freestand cast transfix Dunn")
    expect(follow("Magi", { "Aegoth", "Dunn" })).toBe("")
    expect(follow("Magi", {})).toBe("")
    follow("Magi", { "Aegoth" }); trigger("general/011_Third_Party_Transfix_Unblind.lua", "Aegoth", "you"); expect(out()).toBe("")
    expect(follow("Serpent", { "Aegoth" })).toBe("")
  end)
  it("a party's call moves a Magi only at the target or a listed enemy, not in a hunt, and never at ourselves", function()
    local function call(name, who, hunt, row, list)
      world(name); with016(list); ataxiaBasher.enabled = hunt or false
      sent = {}; matches = { row or ('(Party): Friendly says, "' .. who .. ': transfixed."'), "Friendly", who }
      body(T .. "party_targetting/005_Party_Magi_Coordination.lua")()
      return out()
    end
    local CAST = "queue addclear freestand staffcast horripilation at "
    expect(call("Somebody", "Foeman")).toBe(CAST .. "Foeman")
    expect(call("Somebody", "Kross", false, nil, { enemies = { "Kross" } })).toBe(CAST .. "Kross")
    expect(call("Somebody", "Foeman", false, '(Party): Friendly says, "Foeman: unblind."')).toBe("queue addclear freestand cast transfix Foeman")
    expect(call("Somebody", "Stranger")).toBe("")
    expect(call("Somebody", "Foeman", true)).toBe("")
    expect(call("Somebody", "Somebody", false, nil, { enemies = { "Somebody" } })).toBe("")
    expect(call("Somebody", "Foeman", false, nil, { allies = { "Foeman" } })).toBe("")
    expect(call("Leviticus", "Stranger")).toBe(CAST .. "Stranger"); expect(call("Leviticus", "Stranger", true)).toBe(CAST .. "Stranger")
    expect(call("Leviticus", "Leviticus")).toBe("")
  end)
  it("a battlecry that fells somebody else is not the target's, and no call names one who is with us", function()
    local function fell(who, list)
      world("Leviticus"); with016(list)
      ataxia_partyCallAllowed, selectCurrentLine, bg, replace = function() return true end, function() end, function() end, function() end
      local got = {}
      tarAffed = function(...) for _, a in ipairs({ ... }) do got[#got + 1] = a end end
      trigger("770_Battlecry_Stun.lua", who)
      return table.concat(got, ",") .. "|" .. out()
    end
    expect(fell("Foeman")).toBe("prone,stun|pt Foeman: Stunned Proned")
    expect(fell("Friendly", { allies = { "Friendly" } })).toBe("|")
    expect(fell("Kross")).toBe("|pt Kross: Stunned Proned")
    -- A shortened target: a foe's fall completes the name, the fall of one who is with us does not.
    local function short(allies)
      world("Somebody"); with016({ allies = allies }); target = "Gro"
      selectCurrentLine, bg, replace = function() end, function() end, function() end
      local n = 0; tarAffed = function() n = n + 1 end
      trigger("770_Battlecry_Stun.lua", "Groan")
      return target .. n
    end
    expect(short({ "Groan" })).toBe("Gro0"); expect(short({})).toBe("Groan1")
    expect(fell("Foeman", { allies = { "Foeman" } })).toBe("prone,stun|") -- the target himself, also when he spoke in our party
  end)
  it("a stranger's class line in a hunt is no attack on us; one that names us, or a foe's, is", function()
    local function heardOf(who, row, hunt, set)
      world("Somebody"); with016(); ataxiaBasher.enabled = hunt
      dofile(R .. "ataxia_ndb/003_ataxiaNDB_API.lua")
      classDetect = nil; dofile(S .. "class_detect/001_Class_Detect_Engine.lua")
      classDetect.config.apiLookupEnabled, classDetect.config.echoSwitches = false, false
      ataxia_switchCuringsetSend = function() end
      if set then set() end
      local got = "nobody"
      raiseEvent = function(e, name) if e == "attacker class detected" then got = name end end
      line = row; classDetect.setAttackerClass(who, "Magi")
      return got, classDetect.state.attackerName
    end
    local LASH, AT_US = "A translucent lash coalesces in Zed's hands, firming as it gains substance.", "Zed forms a lash of fire and strikes you."
    local got, tracked = heardOf("Zed", LASH, true); expect(got).toBe("nobody"); expect(tracked).toBeNil()
    expect((heardOf("Zed", AT_US, true))).toBe("Zed")
    expect((heardOf("Zed", LASH, false))).toBe("Zed") -- not in a hunt: as before
    expect((heardOf("Zed", LASH, true, function() target = "zed" end))).toBe("Zed")
    expect((heardOf("Zed", LASH, true, function() ataxiaTemp.enemies = { "Zed" } end))).toBe("Zed")
    expect((heardOf("Zed", LASH, true, function() classDetect.state.hits.zed = { class = "Magi", seq = 1 } end))).toBe("Zed")
    -- A Psion's class rows never say "you" (Ulvin, 2026-12-17: 48 blows, 30 lash rows). The blow that names no class makes him a foe, for 30 s.
    local function carved(who)
      return function() matches = { "", who }; body(T .. "determine_class/032_Someone_Hit_Us.lua")() end
    end
    expect((heardOf("Zed", LASH, true, carved("Zed")))).toBe("Zed")
    expect((heardOf("Zed", LASH, true, function() carved("Zed")(); NOW = NOW + 29 end))).toBe("Zed")
    expect((heardOf("Zed", LASH, true, function() carved("Zed")(); NOW = NOW + 31 end))).toBe("nobody")
    expect((heardOf("Zed", LASH, true, carved("Kross")))).toBe("nobody") -- somebody else's blow
    -- Two blows that no pattern read (the count over 159 logs, 2026-12-24): the Bard Eoka's prosodion (2026-11-03, shikudo-group-alias, row 13231)
    -- and a dirk that misses (2026-12-17, tabethys_apostate-vs-serpent, row 4023). The class row after them says no "you".
    local TL, HIT = dofile("src_new/tests/trigger_lib.lua"), T .. "determine_class/032_Someone_Hit_Us.lua"
    local function struck(row)
      return function() matches = TL.captures(TL.patterns(HIT), row); if matches then body(HIT)() end end
    end
    local SONG = "Eoka's blade sings with a metallic song as she directs a deep cut towards the left leg of Gavai."
    local SNAKE = "Striking like a snake, Kalys follows the first attack with another."
    expect((heardOf("Eoka", SONG, true))).toBe("nobody")
    expect((heardOf("Eoka", SONG, true, struck("Eoka's prosodion to honour the Gods calls Their might down upon you.")))).toBe("Eoka")
    expect((heardOf("Eoka", SONG, true, struck("Eoka's prosodion to honour the Gods calls Their might down upon Gavai.")))).toBe("nobody")
    expect((heardOf("Kalys", SNAKE, true))).toBe("nobody")
    expect((heardOf("Kalys", SNAKE, true, struck("Kalys misses you with his dirk by a hair.")))).toBe("Kalys")
    expect((heardOf("Kalys", SNAKE, true, struck("Kalys misses Gavai with his dirk by a hair.")))).toBe("nobody")
    -- A Shaman's doll names us by name (2026-12-17, the loss of Sprucebruce).
    expect((heardOf("Zed", "Zed whispers something to a Vodun doll of Somebody.", true))).toBe("Zed")
    expect((heardOf("Zed", "Zed whispers something to a Vodun doll of Kross.", true))).toBe("nobody")
    expect((heardOf("Zed", "Zed whispers something to a Vodun doll of Somebodyelse.", true))).toBe("nobody")
    classDetect = nil
  end)
  it("an ally's Lust stays; a stranger's is rejected; Leviticus keeps his list", function()
    local function lust(name, who, list)
      world(name); with016({ allies = { "Friendly" } }); ataxia.settings.lustlist = list
      trigger("lust/001_Tarot_Lust.lua", who)
      return out()
    end
    expect(lust("Somebody", "Friendly")).toBe("")
    expect(lust("Somebody", "Kross")).toBe("queue addclear free reject Kross;enemy Kross")
    expect(lust("Somebody", "Kross", { "Kross" })).toBe("")
    expect(lust("Leviticus", "Friendly")).toBe("queue addclear free reject Friendly;enemy Friendly")
    -- The question is about the one who lusts us now. Another name that still waits for its answer made it yes, and the ally was rejected.
    for _, f in ipairs({ "lust/001_Tarot_Lust.lua", "lust/003_Travian.lua", "lust/004_Allies.lua" }) do
      for _, r in ipairs({ { "Friendly", "" }, { "Listed", "" }, { "Kross", "queue addclear free reject Kross;enemy Kross" } }) do
        world("Somebody"); with016({ allies = { "Friendly" } }); ataxia.settings.lustlist, ataxia.lustedto = { "Listed" }, { "Yara" }
        trigger(f, r[1]); expect(f .. out()).toBe(f .. r[2])
      end
    end
  end)
  it("Mayology and the lyre: no call that names one who is with us", function()
    local function called(file, who)
      world("Leviticus"); with016({ allies = { "Friendly" } }); ataxia.settings.raid = { enabled = true }
      ataxia_partyCallAllowed = function() return true end
      trigger(file, who); return #sent
    end
    for _, file in ipairs({ "dangerous_things/003_Mayology.lua", "illusions/003_Lyre.lua" }) do
      expect(called(file, "Friendly")).toBe(0); expect(called(file, "Kross")).toBe(1)
    end
  end)
  it("another citizen's guard ends no pause, another's pockets clear no queue, and an empty herb is a line on the screen", function()
    local on
    local function guard(name) world(name); on = 0; ataxiaToggle = function() on = on + 1 end; trigger("744_Guard_Completion.lua", "Zed"); return on end
    expect(guard("Somebody")).toBe(0); expect(guard("Leviticus")).toBe(1)
    local function cased(name, row)
      world(name); ataxiaBasher_alert = function() end; sent = {}; matches = { row }; body(T .. "anti-theft_gold/004_Cased.lua")()
      return out()
    end
    local ME, OTHER = "A shadowy figure circles you, taking inventory of your possessions.", "A shadowy figure circles Zed, taking inventory of his possessions."
    expect(cased("Somebody", ME)).toBe("queue addclear free search;ql"); expect(cased("Somebody", OTHER)).toBe("")
    expect(cased("Leviticus", OTHER)).toBe("queue addclear free search;ql")
    local function outr(name)
      world(name); outrifted, riftMsgList = function() end, nil
      trigger("clean-up/005_Outrift.lua", "1", "kelp", "1")
      return out()
    end
    expect(outr("Somebody")).toBe(""); expect(heard("Your rift holds 1 kelp now")).toBeTrue()
    expect(outr("Leviticus")).toBe("msg Leviticus We likely ran out of kelp. Should probably buy some more.")
  end)
  it("the typed party rows stop with the relay off, and with no party", function()
    local relayWas = partyrelay
    local function rows(relay, inParty)
      world("Somebody")
      partyrelay, ataxia_inParty = relay, function() return inParty end
      dofile(S .. "locate_relay/001_Locate_System.lua"); dofile(S .. "locate_relay/002_Locate_World.lua")
      LocateSystem.start = function() end
      local n = 0
      local function count() for _, t in ipairs(later) do if type(t.f) == "function" then t.f() end end for _, c in ipairs(sent) do if c:find("^pt ") then n = n + 1 end end sent, later = {}, {} end
      alias("locate_relay/001_Locate_City.lua", "ashtan"); count()
      LocateWorld.outputLocation("Ashtan", { names = { "Kross" }, rooms = { Kross = "a road" } }); count()
      LocateSystem.city, LocateSystem.results = "ashtan", { Kross = "a road" }; LocateSystem.finish(); count()
      LocateWorld.results = { Kross = "a road" }; LocateWorld.finish(); count()
      ataxiaTemp.enemies = { "Kross" }; LocateSystem.beginQueue = function() end
      alias("locate_relay/002_Locate_Enemies.lua"); count()
      return n
    end
    expect(rows(true, true)).toBe(5); expect(rows(nil, nil)).toBe(5); expect(rows(false, true)).toBe(0); expect(rows(true, false)).toBe(0)
    partyrelay = false; alias("089_FURY.lua"); expect(out()).toBe("perform battlesong")
    partyrelay = true; alias("089_FURY.lua"); expect(out()).toBe("perform battlesong | pt FURY! INCREASE BAL AND EQ")
    target_calling = nil; partyrelay = false
    alias("combat_aliases/003_Target_Calling.lua"); expect(out()).toBe(""); expect(target_calling).toBeTrue()
    alias("combat_aliases/003_Target_Calling.lua"); expect(out()).toBe(""); expect(target_calling).toBeFalse()
    partyrelay = relayWas
  end)
  it("the shield of a target is a shield, whatever the name", function()
    local function shield(name, foe)
      foe = foe or "Kshavatra"
      world(name); with016()
      target, line = foe, "A nearly invisible magical shield forms around " .. foe .. "."
      local did = {}
      tarAffed, erAff = function(a) did[#did + 1] = "+" .. a end, function(a) did[#did + 1] = "-" .. a end
      blademaster, ataxia_attackBlocked = nil, nil
      trigger("misc_alerts/002_Target_Shielded.lua", foe)
      return table.concat(did, " ")
    end
    expect(shield("Somebody")).toBe("+shield"); expect(shield("Leviticus")).toBe("-shield")
    expect(shield("Leviticus", "Kross")).toBe("+shield") -- his rule is for that one opponent
  end)
  it("the skywatch pull and the lyre call leave out our own citizens", function()
    local function pulled(name, city, who)
      people(name, city); with016({ enemies = { who } }); trigger("280_Skywatch_Pull.lua", who); return #sent == 1
    end
    local function lyred(name, city, who) people(name, city); trigger("illusions/003_Lyre.lua", who); return #sent == 1 end
    for _, ask in ipairs({ pulled, lyred }) do
      expect(ask("Leviticus", "Mhaldor (3)", "Mhaldo")).toBeFalse()
      expect(ask("Leviticus", "Mhaldor (3)", "Ashta")).toBeTrue()
      expect(ask("Somebody", "Ashtan (4)", "Mhaldo")).toBeTrue()
      expect(ask("Somebody", "Ashtan (4)", "Ashta")).toBeFalse()
      expect(ask("Somebody", "None", "Mhaldo")).toBeTrue() -- a rogue has no citizens
    end
  end)
  it("a Shikudo Monk of another city dispatches a Mhaldorian and spares his own", function()
    local src = source(S .. "shikudo/006_CC_Shikudo_Dispatch.lua"):match("\n(function shikudo%.targetIsOwnCitizen%(%).-\nend)\n")
    for _, row in ipairs({ { "Leviticus", "Mhaldor (3)", "Mhaldo", true }, { "Leviticus", "Mhaldor (3)", "Ashta", false },
      { "Somebody", "Ashtan (4)", "Mhaldo", false }, { "Somebody", "Ashtan (4)", "Ashta", true } }) do
      people(row[1], row[2])
      shikudo = {}
      assert(loadstring(src))()
      target = row[3]
      expect(shikudo.targetIsOwnCitizen()).toBe(row[4])
    end
  end)
  it("an enemy of the city: the alert is for every player in his own city, the clan line is Leviticus's", function()
    local function entered(name, city, area)
      people(name, city)
      local boxes = 0
      ataxia_boxEcho, ataxiaBasher_alert = function() boxes = boxes + 1 end, function() end
      ataxiaNDB.cityEnemies, gmcp.Room.Info.area = { "Foe" }, area
      ataxiaNDB_Exists = function() return true end
      ataxia_mindnetTellParty = function() return false end
      trigger("telepathy/001_Mindnet.lua", "Foe", "entered")
      return boxes, out()
    end
    local n, line = entered("Leviticus", "Mhaldor (3)", "Mhaldor")
    expect(n).toBe(1); expect(line).toBe("clt6 Foe has entered Mhaldor")
    n, line = entered("Somebody", "Ashtan (4)", "Ashtan")
    expect(n).toBe(1); expect(line).toBe("")
    n = entered("Somebody", "Ashtan (4)", "Mhaldor")
    expect(n).toBe(0)
    n = entered("Somebody", "Ashtan (4)", "the City of Ashtan")
    expect(n).toBe(1)
    n = entered("Leviticus", "Mhaldor (3)", "Mhaldor Harbour")
    expect(n).toBe(0) -- as before: the city itself
    gmcp.Room.Info.area = "Ashtan"; gmcp.Char.Status.city = "Ashtan (4)"; gmcp.Char.Name.name = "Somebody"; gmcp.Char.Status.name = "Somebody"
    dofile(R .. "013_Raid_Mode_Things_(WIP).lua")
    ataxia.channels = {}
    expect(ataxia_mindnetTellParty("Foe", "Ashtan")).toBeTrue()
    expect(ataxia_mindnetTellParty("Foe", "Mhaldor")).toBeFalse()
  end)
end)

describe("what a player has not got is not asked for again and again", function()
  it("no glass lily: one try, then quiet for the day; `lily on` ends the wait; Leviticus keeps his 15 minutes", function()
    world("Somebody")
    dofile(R .. "misc_scripts/024_Glass_Lily.lua")
    ataxia_lilyTick()
    expect(out()).toBe("drop lily;drop lily;drop lily")
    ataxia_lilyNone(); ataxia_lilyNone(); ataxia_lilyNone()
    expect(heard("I stop for today")).toBeTrue()
    for _ = 1, 23 * 60 do NOW = NOW + 60; ataxia_lilyTick() end
    expect(#sent).toBe(1)
    alias("configs/024_Glass_Lily.lua", "on")
    ataxia_lilyTick()
    expect(#sent).toBe(1)
    ataxia_lilyDropped() -- he has some: from here on as for everybody
    NOW = NOW + 3600; ataxia_lilyTick(); ataxia_lilyNone()
    expect(ataxia_lilyWait()).toBe(900)
    world("Somebody") -- one that dropped in an earlier session: they own lilies and have run out
    ataxia.settings.lilyDroppedAt = NOW - 4000
    ataxia_lilyTick(); ataxia_lilyNone()
    expect(ataxia_lilyWait()).toBe(900)
    world("Leviticus")
    ataxia_lilyTick(); ataxia_lilyNone()
    expect(ataxia_lilyWait()).toBe(900)
  end)

  it("DEAF and BLIND without the skill: three tries, one line, then one in ten minutes", function()
    world("Somebody", "Monk")
    ataxia_senseWorld = nil
    dofile(R .. "deffing/007_Sense_Keepers.lua")
    ataxia_blindCureTick, ataxia_tattooKeepupTick = function() end, function() end
    local function minutes(n) sent = {}; for _ = 1, n * 60 do NOW = NOW + 1; ataxia_senseKeepTick() end return #sent end
    local function seconds(n) sent = {}; for _ = 1, n do NOW = NOW + 1; ataxia_senseKeepTick() end return #sent end
    expect(seconds(22)).toBe(6)
    expect(heard("does not answer")).toBeFalse() -- the third try has not had its time yet
    expect(seconds(38)).toBe(0)
    expect(heard("does not answer DEAF")).toBeTrue()
    expect(minutes(8)).toBe(0)
    expect(minutes(3)).toBe(2)
    -- The game answers once: from there on the old hold of 10 s, whatever is stripped.
    ataxia_senseAttemptSeen("deafness"); ataxia_senseAttemptSeen("blindness")
    expect(minutes(5) >= 58).toBeTrue()
    -- The end of the trance and the refusal ("You are already deaf.") are answers too.
    for _, answer in ipairs({ "ataxia_senseLanded", "ataxia_senseRefused" }) do
      ataxiaTemp = {}
      minutes(1)
      _G[answer]("deafness"); _G[answer]("blindness")
      expect(answer .. tostring(minutes(5) >= 58)).toBe(answer .. "true")
    end
    -- A try while we are held says nothing about the skill, and another class has other skills.
    ataxiaTemp = {}
    for _, held in ipairs({ "paralysis", "entangled", "webbed", "transfixation", "impaled", "sleeping", "asleep", "stun", "aeon" }) do
      ataxiaTemp = {}
      ataxia.afflictions[held] = true
      expect(held .. tostring(minutes(5) >= 58)).toBe(held .. "true")
      ataxia.afflictions[held] = nil
    end
    minutes(1)
    expect(minutes(2)).toBe(0)
    gmcp.Char.Status.class = "Blademaster"
    expect(minutes(1) > 0).toBeTrue()
  end)
  it("a defence that was up once this session is kept up as fast as before", function()
    world("Leviticus", "Monk")
    dofile(R .. "deffing/007_Sense_Keepers.lua")
    ataxia_blindCureTick, ataxia_tattooKeepupTick = function() end, function() end
    ataxia.defences.deafness, ataxia.defences.blindness, ataxia.defences.mindseye = true, true, true
    ataxia_senseKeepTick()
    ataxia.defences.deafness = nil
    sent = {}
    for _ = 1, 60 do NOW = NOW + 1; ataxia_senseKeepTick() end
    expect(#sent >= 6).toBeTrue()
  end)

  it("no falcon and no hyena: 30 s without an answer, then the order stays out for five minutes", function()
    for pet, flag in pairs({ falcon = "falconRakeReady", hyena = "hyenaMaulReady" }) do
      world("Somebody", "Runewarden")
      ataxiaBasher_towerBoon = function() return false end
      dofile(R .. "basher/001_Bashing_Functions.lua")
      dofile(R .. "basher/005_Falcon_Cooldowns.lua")
      expect(ataxiaBasher[flag]).toBeTrue()
      local function rounds(seconds) local n = 0; for _ = 1, seconds do NOW = NOW + 1; if ataxiaBasher_petAsk(pet) then n = n + 1 end end return n end
      expect(rounds(60)).toBe(30)
      expect(heard("did not answer")).toBeTrue()
      expect(rounds(240)).toBe(0)
      expect(rounds(60) > 0).toBeTrue()
      -- One answer, or a break between two fights, and nothing is held back.
      ataxiaBasher[flag] = false; ataxiaBasher_petAsk(pet); ataxiaBasher[flag] = true
      expect(rounds(29)).toBe(29)
      NOW = NOW + 20
      expect(rounds(29)).toBe(29)
      -- "Your falcon is too far away": she lives, so the order is no waste of the count.
      ataxiaTemp.petStray = { pet = pet }
      expect(rounds(60)).toBe(60)
      -- Out again; the reason stands in the decision log; the whistle of a recall brings the order back at once.
      ataxiaTemp.petStray, said = nil, {}
      local skipped
      ataxiaWhy = { skip = function(name, why) skipped = name .. ": " .. why end }
      expect(rounds(60)).toBe(30)
      expect(heard("did not answer")).toBeTrue() -- said again: it answered in between
      expect(skipped:find((pet == "hyena" and "hyena maul" or "falcon rake") .. ": no answer from the " .. pet, 1, true)).toBe(1)
      ataxiaWhy = nil
      ataxiaBasher_petWhistled()
      expect(rounds(10)).toBe(10)
      -- A round takes seconds in the game: one question every 3 s is held within 40 s too, and a gap of 6 s is another fight.
      local function every(gap, n) local yes = 0; for _ = 1, n do NOW = NOW + gap; if ataxiaBasher_petAsk(pet) then yes = yes + 1 end end return yes end
      ataxiaBasher_petWhistled(); NOW = NOW + 600; every(1, 1)
      expect(every(3, 13) < 13).toBeTrue()
      expect(every(3, 5)).toBe(0)
      ataxiaBasher_petWhistled(); NOW = NOW + 600; every(1, 1)
      expect(every(6, 20)).toBe(20)
    end
  end)
end)

describe("the armour profiles that come with the package", function()
  local function armour(name)
    world(name)
    io.exists = function() return false end
    getMudletHomeDir = function() return "Z:/none" end
    table.save, table.load = function() end, function() end
    dofile(S .. "gear_system/002_Armour_Paragons.lua")
    ataxia.armour.seedDefaults()
    return ataxia.armour
  end
  local function selects(name, profile)
    sent = {}
    ataxia.armour.state.swapping = false
    ataxia.armour.swap(profile)
    return out():find("trait select", 1, true) ~= nil
  end
  it("their traits go out for Leviticus only, in each of the seven that have some; a player's own list goes out", function()
    for _, p in ipairs({ "bash", "magepve", "stickpve", "pariahpve", "bmpve", "pvp", "stickpvp" }) do
      armour("Somebody")
      expect(p .. tostring(selects("Somebody", p))).toBe(p .. "false")
      armour("Leviticus")
      expect(p .. tostring(selects("Leviticus", p))).toBe(p .. "true")
    end
    local a = armour("Somebody")
    a.setTraits("bash", "nimble lucky")
    expect(selects("Somebody", "bash")).toBeTrue()
    a.config.profiles.bash.traits = { "quick-witted", "fully fit", "marksman", "lucky", "master contemplator", "decorated", "brilliance", "in service" }
    expect(selects("Somebody", "bash")).toBeTrue() -- the same eight, set by his own hand
  end)
  it("the profile for Borrowed Power keeps the mark of a list that the player set", function()
    for _, own in ipairs({ true, false }) do
      local a = armour("Somebody")
      local base = a.config.profiles.bash
      if own then a.setTraits("bash", "nimble lucky") end
      a.isBorrowedRedundant = function(id) return id == base.slots[1] end
      a.borrowedReplacementId = function() return "paragon1" end
      a.state.swapping = false
      a.borrowedPower(true)
      expect(type(a.config.profiles.borrowed)).toBe("table")
      expect(tostring(a.config.profiles.borrowed.traitsSet)).toBe(own and "true" or "nil")
    end
  end)
end)

describe("what one player's city, mounts and cards are", function()
  it("`totcheck` sketches the player's own runes; without them it does not start", function()
    local function checker(name)
      world(name)
      totemChecker = nil
      getAreaRooms, getRoomArea = function() return { 100, 101 } end, function(id) return (id == 100 or id == 101) and 7 or 8 end
      mmp.currentroom, ataxiaBasherPaths = 100, nil
      dofile(S .. "totem/001_Totem_Checker.lua")
      totemChecker.moveToNext = function() end
      alias("160_Totem_Checker.lua", "")
      return totemChecker.state
    end
    local function rooms(st) local r = {}; for _, v in ipairs(st.path or {}) do r[#r + 1] = v end table.sort(r); return table.concat(r, " ") end
    expect(checker("Somebody").active).toBeFalse(); expect(heard("totcheck runes")).toBeTrue()
    alias("160_Totem_Checker.lua", " runes sowulu kena"); expect(ataxia.settings.totemRunes).toBeNil(); expect(heard("six slots")).toBeTrue()
    alias("160_Totem_Checker.lua", " runes sowulu kena x y z a"); expect(ataxia.settings.totemRunes).toBeNil()
    expect(heard("no rune that I know")).toBeTrue()
    local saved = 0; ataxia_saveSettings = function() saved = saved + 1 end
    alias("160_Totem_Checker.lua", " runes Sowulu kena fehu wunjo nairat inguz"); expect(#ataxia.settings.totemRunes).toBe(6); expect(saved).toBe(1)
    alias("160_Totem_Checker.lua", " help"); expect(heard("runes <slot 1>")).toBeTrue()
    alias("160_Totem_Checker.lua", ""); expect(totemChecker.state.active).toBeTrue()
    expect(rooms(totemChecker.state)).toBe("100 101") -- not the two rooms of another city
    sent = {}; totemChecker.sendFix({ 1, 2 }, false, 100, "x")
    expect(out()).toBe("queue addclear free sketch sowulu on totem on slot 1 | queue add free sketch kena on totem on slot 2")
    local his = checker("Leviticus")
    expect(his.active).toBeTrue(); expect(rooms(his)).toBe("100 101 21775 21777")
    sent = {}; totemChecker.sendFix({ 3 }, false, 100, "x")
    expect(out()).toBe("queue addclear free sketch nairat on totem on slot 3")
    ataxia.settings.totemRunes = { "kena", "kena", "wunjo", "kena", "kena", "kena" } -- a list of his own goes before the one in the file
    sent = {}; totemChecker.sendFix({ 3 }, false, 100, "x")
    expect(out()).toBe("queue addclear free sketch wunjo on totem on slot 3")
    totemChecker = nil
  end)
  it("the names of Leviticus's six mounts are his; they leave the save of another player once, and nothing happens before a login", function()
    local SIX = { "black dardanic stallion", "lean grizzly bear", "phantom grizzly bear", "war elephant", "massive dire wolf", "withered crypt worm" }
    local function check(name, own)
      world(name)
      if not name then gmcp.Char = nil end
      ataxiaBasher.ownDenizens = own
      dofile(R .. "002_Check_For_Any_Missing_Variables.lua")
      said = {}
      ataxiaCheckForMissing()
      local n = 0
      for _, m in ipairs(SIX) do for _, o in ipairs(ataxiaBasher.ownDenizens) do if o == m then n = n + 1 end end end
      return n
    end
    local function six() local t = { "falcon", "my mule" }; for _, m in ipairs(SIX) do t[#t + 1] = m end return t end
    expect(check("Leviticus", {})).toBe(6); expect(check("Leviticus", six())).toBe(6)
    expect(check("Somebody", {})).toBe(0); expect(heard("war elephant")).toBeFalse()
    expect(check("Somebody", six())).toBe(0); expect(heard("war elephant")).toBeTrue()
    expect(table.contains(ataxiaBasher.ownDenizens, "my mule")).toBeTrue()
    table.insert(ataxiaBasher.ownDenizens, "war elephant") -- `bash mine add war elephant`: theirs too
    ataxiaCheckForMissing()
    expect(table.contains(ataxiaBasher.ownDenizens, "war elephant")).toBeTrue()
    -- One save, two characters: after a login of Leviticus the other one gets them taken out again.
    gmcp.Char.Name.name = "Leviticus"; ataxiaCheckForMissing(); expect(table.contains(ataxiaBasher.ownDenizens, "massive dire wolf")).toBeTrue()
    gmcp.Char.Name.name = "Somebody"; ataxiaCheckForMissing(); expect(table.contains(ataxiaBasher.ownDenizens, "massive dire wolf")).toBeFalse()
    expect(check(nil, six())).toBe(6) -- the game has not said who we are
    expect(ataxiaBasher.mountNamesOut).toBeNil()
  end)
  it("the emergency Maran: only one that the deck showed; before a list the game is asked once and the round goes on", function()
    world("Somebody")
    ldm = { state = {} }
    dofile(R .. "basher/010_Mnemosyne_Legend_Deck.lua")
    ldm.deck = { Maran = { charges = 2, max_charges = 2 } } -- what ldm.initDeck writes for a card that nobody has seen
    ataxiaTemp.ldeckListed = nil
    ataxia.afflictions.aeon = true
    expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe("")
    ataxia.afflictions.aeon = nil
    for _, held in ipairs({ "stun", "retardation" }) do
      ataxia.afflictions[held] = true; expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe(""); ataxia.afflictions[held] = nil
    end
    ataxiaTemp.cureAsk = {}; expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe(""); ataxiaTemp.cureAsk = nil
    ataxiaTemp.supplies = {}; expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe(""); ataxiaTemp.supplies = nil
    expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(out()).toBe("ldeck list")
    expect(ldm.state.quietAt).toBe(NOW); expect(ldm.state.asking).toBeNil()
    NOW = NOW + 59; expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(#sent).toBe(1)
    -- No list came (a stun took it): asked three times, 60 s apart, then one line and no more.
    NOW = NOW + 1; ataxiaBasher_holdsMaran(); expect(#sent).toBe(2)
    NOW = NOW + 60; ataxiaBasher_holdsMaran(); expect(#sent).toBe(3)
    NOW = NOW + 59; ataxiaBasher_holdsMaran(); expect(heard("LDECK LIST gave no answer")).toBeFalse()
    NOW = NOW + 1; expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(#sent).toBe(3); expect(heard("LDECK LIST gave no answer")).toBeTrue()
    said = {}; NOW = NOW + 600; ataxiaBasher_holdsMaran(); expect(#sent).toBe(3); expect(#said).toBe(0)
    -- A list with no card in it is an answer.
    ataxiaTemp.maranAsk = nil; ataxiaBasher_ldeckListed(true); expect(ataxiaBasher_holdsMaran()).toBeFalse(); expect(#sent).toBe(3)
    ataxiaTemp.ldeckListAt, ataxiaTemp.maranAsk = nil, { n = 3, at = NOW, said = true }; sent = { "x" }
    ataxiaTemp.ldeckListed = { Matic = true }; expect(ataxiaBasher_holdsMaran()).toBeFalse()
    ataxiaTemp.ldeckListed.Maran = true; expect(ataxiaBasher_holdsMaran()).toBeTrue()
    ataxiaTemp.ldeckListed = nil
    ataxiaBasher_mnemLdeckConfirm("Matic"); expect(ataxiaBasher_holdsMaran()).toBeFalse()
    ataxiaBasher_mnemLdeckConfirm("Maran"); expect(ataxiaBasher_holdsMaran()).toBeTrue()
    ataxiaTemp.maranSeen = nil; ataxiaBasher_mnemLdeckRejected("Maran"); expect(ataxiaBasher_holdsMaran()).toBeTrue()
    ataxiaTemp.maranSeen = nil; gmcp.Char.Name.name = "Leviticus"
    expect(ataxiaBasher_holdsMaran()).toBeTrue(); expect(#sent).toBe(1)
  end)
end)

describe("what the package tells a new player", function()
  it("F3 before `abinstall` says so and starts nothing; with the lists it starts", function()
    world("Somebody")
    dofile(R .. "genrunning/004_Autobashing_Functions.lua")
    local events = {}
    raiseEvent = function(e) events[#events + 1] = e end
    ataxiaBasher = {}
    ataxiaBasher_manual()
    expect(heard("abinstall")).toBeTrue(); expect(#events).toBe(0); expect(ataxiaBasher.enabled).toBeNil()
    ataxiaBasher.targetList = {}
    ataxiaBasher_manual()
    expect(events[1]).toBe("basher enabled"); expect(ataxiaBasher.enabled).toBeTrue()
  end)
  it("the sync gives the login as its reason, not a player's blow", function()
    world("Somebody")
    dofile(R .. "ataxia/010_Curing_Sync.lua")
    classDetect = { attackerRecent = function() return true end, state = {} }
    ataxiaTemp.pveLoginAt = 4990
    local idle, why = ataxia_curingSyncIdle()
    expect(idle).toBeFalse(); expect(why).toBe("the first 60 s after a login")
    ataxiaTemp.playerHitAt = 4995
    idle, why = ataxia_curingSyncIdle()
    expect(why).toBe("a player hit us in the last 60 s")
  end)
  it("both separator commands warn about everything but the ;", function()
    for _, set in ipairs({ function(s) leviSetup.setupSeparator(s) end, function(s) alias("toggles_settings_etc/006_Set_Serverside_Separator.lua", s) end }) do
      world("Somebody")
      dofile(R .. "misc_scripts/020_Setup_Wizard.lua")
      said = {}; set(";;")
      expect(ataxia.settings.separator).toBe(";;"); expect(heard("Keep the ;")).toBeTrue()
      said = {}; set(";")
      expect(ataxia.settings.separator).toBe(";"); expect(heard("Keep the ;")).toBeFalse()
    end
  end)
  it("the way back that the warning names works in a Mudlet that cuts a typed line at each ;", function()
    for name, set in pairs({ ["levi setup separator (.+)"] = function(s) leviSetup.setupSeparator(s) end,
      ["aconfig separator (.+)"] = function(s) alias("toggles_settings_etc/006_Set_Serverside_Separator.lua", s) end }) do
      world("Somebody")
      dofile(R .. "misc_scripts/020_Setup_Wizard.lua")
      set("::")
      local back = leviSetup.SEPARATOR_WARNING:match("Back: <green>(.-)<")
      expect(back:find(";", 1, true)).toBeNil()
      said = {}
      set(back:match("^levi setup separator (.+)$")); expect(heard("Keep the ;")).toBeFalse(); expect(name .. ataxia.settings.separator).toBe(name .. ";")
      set("Default"); expect(name .. ataxia.settings.separator).toBe(name .. ";")
    end
  end)
  it("the default gold command is known with any separator; a command of the player's own stays", function()
    world("Somebody")
    ataxiaBasher.goldPack = "pack5"
    for _, old in ipairs({ "get gold;put gold in pack", "get gold;;put gold in pack", "get gold::put gold in pack" }) do
      ataxia.settings.goldcommand = old
      expect(ataxia_goldCommand()).toBe("get gold;put gold in pack5")
    end
    ataxia.settings.goldcommand = "get gold;put gold in hat"
    expect(ataxia_goldCommand()).toBe("get gold;put gold in hat")
  end)
  it("the pages state what the code does: the separator, the rounds, the install, the first start", function()
    local wizard, load1 = source(R .. "misc_scripts/020_Setup_Wizard.lua"), source(R .. "001_Save_Load_Settings.lua")
    for _, old in ipairs({ "Achaea default is", "Monk opt-in", "Monk: off by default", "curing (priorities" }) do
      expect(old .. tostring(wizard:find(old, 1, true))).toBe(old .. "nil")
    end
    expect(load1:find("fix that", 1, true)).toBeNil()
    expect(load1:find("this is your first start", 1, true) ~= nil).toBeTrue()
    expect(wizard:find("levi setup separator ;;", 1, true)).toBeNil()
    expect(wizard:find("not while a denizen of t", 1, true) ~= nil).toBeTrue()
    local lesson = source(R .. "misc_scripts/039_Tutorial_Start.lua")
    expect(lesson:find('{ "levi curing sync apply normal",', 1, true) ~= nil).toBeTrue()
    expect(lesson:find('{ "levi curing sync apply <set>",', 1, true) ~= nil).toBeTrue()
  end)
  it("`traits plan` with no list read names the command, not an empty need", function()
    world("Somebody")
    dofile(R .. "misc_scripts/060_Trait_Plans.lua")
    leviEcho = function(_, text) said[#said + 1] = text end
    traitPlans.show()
    expect(heard("HOLD<grey>, type <cyan>traits")).toBeTrue()
    expect(heard("needs ")).toBeFalse()
    leviEcho = nil
  end)
  -- THE GATES OF THIS SUBJECT. Each is a detector, tried on lines that it must report and on lines that it must not, and then run on the
  -- package. `code` is a body with its comments out and its strings kept: `send("say -- hm") if a == "Mhaldor"` is one whole line.
  local function strip(src)
    local o, i, n = {}, 1, #src
    while i <= n do
      local c = src:sub(i, i)
      local eq = src:match("^%[(=*)%[", i)
      if src:sub(i, i + 1) == "--" then
        local long = src:match("^%-%-%[(=*)%[", i)
        local _, e = src:find(long and ("]" .. long .. "]") or "\n", i, true)
        i = e and (long and e + 1 or e) or n + 1
      elseif c == '"' or c == "'" then
        local j = i + 1
        while j <= n and src:sub(j, j) ~= c and src:sub(j, j) ~= "\n" do j = j + (src:sub(j, j) == "\\" and 2 or 1) end
        o[#o + 1] = src:sub(i, j); i = j + 1
      elseif eq then
        local _, e = src:find("]" .. eq .. "]", i, true)
        o[#o + 1] = src:sub(i, e or n); i = (e or n) + 1
      else
        o[#o + 1] = c; i = i + 1
      end
    end
    return table.concat(o)
  end
  -- Both gates COUNT and do not look for a spelling (two reviews found forms that a list of spellings passed: a long string, `:starts(`, an id
  -- as a number). Each file that holds the name of the city, or a number of five or more digits, stands on a list with its count. A failure
  -- is a question to you: is it a list of cities, a room, a time? Then correct the list. An item, or a rule for one city? Then ask
  -- misc_scripts/038_Own_Items.lua.
  local function cityCount(code) return (select(2, code:lower():gsub("mhaldor", ""))) end
  -- Not counted: a colour (#112233), the digits behind a decimal point, the time in the name of a log (2026-11-06_135412), round thousands
  -- and a day in seconds (a limit, a time).
  local function numbersIn(code)
    local n, first, list = 0, nil, {}
    code = code:gsub("#%x%x%x%x%x%x", "#colour"):gsub("%d%d%d%d%-%d%d%-%d%d_%d%d%d%d%d%d", "0000-00-00_000000")
    for at, digits in code:gmatch("()(%d+)") do
      if #digits >= 5 and not code:sub(math.max(1, at - 2), at - 1):find("%d%.$") and not digits:find("000$") and digits ~= "86400" then
        n = n + 1; first = first or at; list[#list + 1] = digits
      end
    end
    return n, first, list
  end
  local function package(dirs, each)
    for _, dir in ipairs(dirs) do
      local files = luaFiles(dir)
      expect(#files > 100).toBeTrue()
      for _, f in ipairs(files) do
        local path = f:gsub("\\", "/"):match("levi_ataxia/(.+)$")
        each(strip(source(f):match("%]%]%-%-\n(.*)$") or ""), path:match("[^/]+$"), path)
      end
    end
  end
  it("the city gate sees the name in every kind of string and call, and not in a comment", function()
    for _, bad in ipairs({ 'if a == "Mhaldor" then', "if a == 'Mhaldor' then", 'if "Mhaldor" == a then', "if 'mhaldor' ~= a then",
      'send("say -- hm") if a == "Mhaldor" then', 'if area:find("Mhaldor") then', "if area:match('^Mhaldor') then", 'send("say Mhaldorians")',
      '--[[ x ]] if a == "Mhaldor" then', 'if city:starts("Mhaldor") then', 'if string.starts(city, "Mhaldor") then', 'if city == "Mhaldor (3)" then',
      'if area == "the City of Mhaldor" then', 'if string.find(gmcp.Char.Status.city:lower(), "mhaldor") then', 'if city == [[Mhaldor]] then',
      'if rex.match(city, [=[^Mhaldor]=]) then', 'send("pt Foe has entered Mhaldor")', 'local list = { "Ashtan", "MHALDOR" }', "if cities.Mhaldor then" }) do
      expect(bad .. cityCount(strip(bad))).toBe(bad .. 1)
    end
    for _, good in ipairs({ '-- if a == "Mhaldor"', '--[[ if a == "Mhaldor" ]] x = 1', '--[==[ Mhaldor ]] ]==] x = 1', "if a == ataxia_homeCity() then" }) do
      expect(good .. cityCount(strip(good))).toBe(good .. 0)
    end
  end)
  it("the name of a city stands only in the files that list the cities, with its count", function()
    -- 038 holds the maintainer's own city; the others have a list of cities, a colour for each, an example in a hint, or the harbour as a place.
    local LISTS = { ["038_Own_Items.lua"] = 2, ["001_Ataxia_NDB_Settings.lua"] = 1, ["005_ataxiaNDB_Display_API.lua"] = 6, ["006_ataxiaNDB_Success.lua"] = 1,
      ["003_Chat_Capture_Things.lua"] = 1, ["020_Setup_Wizard.lua"] = 4, ["019_Go_Wade.lua"] = 1, ["002_Locate_World.lua"] = 1, ["001_showChat.lua"] = 1,
      ["003_Wilderness_Exits.lua"] = 2, ["188_Show_Player_Count.lua"] = 1, ["189_Tracked_from_city.lua"] = 1, ["002_Set_Colours_of_Orgs.lua"] = 2 }
    local bad, got = {}, {}
    package({ "src_new/scripts/levi_ataxia/", T:match("^(.-levi_ataxia/)"), A:match("^(.-levi_ataxia/)") }, function(code, name)
      got[name] = (got[name] or 0) + cityCount(code)
    end)
    for name, n in pairs(got) do if n ~= (LISTS[name] or 0) then bad[#bad + 1] = name .. ": the city is named " .. n .. " times, the list says " .. (LISTS[name] or 0) end end
    for name in pairs(LISTS) do if not got[name] then bad[#bad + 1] = name .. ": on the list and not in the package" end end
    table.sort(bad)
    expect(table.concat(bad, "\n")).toBe("")
  end)
  it("the id gate sees a number however it is written, and no colour, comment or limit", function()
    for text, want in pairs({ ['send("wield staff569815")'] = 1, ['send("point bracers" .. "151113 at vines")'] = 1, ["send('give 31046 to 105817')"] = 2,
      ['expandAlias("goto 39952")'] = 1, ['if ataxia_ownOnly() then send("ok") end send("wield staff569815")'] = 1, ['send("wield " .. 569815)'] = 1,
      ['local BRACERS = 151113 send("point bracers" .. BRACERS)'] = 1, ["send([[wield 569815]])"] = 1, ['send("give Bob\'s 31046")'] = 1,
      ['send("give " .. 31046 .. " to " .. 105817)'] = 2, ["local room = 39952"] = 1, ['send("wield staff")'] = 0, ['-- send("wield staff569815")'] = 0,
      ['fg("#112233")'] = 0, ['fg("#b17575")'] = 0, ['say("2026-11-06_135412_Aegoth.log")'] = 0, ["local x = 0.123456"] = 0, ["if hp > 50000 then"] = 0, ["local DAY = 86400"] = 0 }) do
      expect(text .. numbersIn(strip(text))).toBe(text .. want)
    end
  end)
  it("each trigger and alias with an item id is on this list, with its count, and asks first whose it is", function()
    local KNOWN = { ["020_GET_SECURE_GOLD.lua"] = 2, ["085_Siren_Song.lua"] = 1, ["090_Armour_Paragons.lua"] = 3, ["091_death_horn.lua"] = 1,
      ["094_Reflections.lua"] = 1, ["095_Portal.lua"] = 1, ["096_Mage_PvE.lua"] = 3, ["097_Serpent_PvE.lua"] = 3, ["098_Shikudo_Pve.lua"] = 3,
      ["099_^pariahpve$.lua"] = 3, ["101_^stickpvp$.lua"] = 3, ["102_Class_PvP.lua"] = 3, ["012_STASH_GOLD.lua"] = 3, ["005_HIT_OFF.lua"] = 1,
      ["001_Creville_Surgeon.lua"] = 10, ["003_Escort_the_nurse.lua"] = 1, ["004_Prisoner_escort.lua"] = 2 }
    local bad, seen = {}, {}
    package({ A, T }, function(code, name)
      local n, first = numbersIn(code)
      if n == 0 then return end
      seen[name] = true
      local guard = code:find("ataxia_ownOnly(", 1, true) or code:find("ataxia_isMaintainer(", 1, true)
      if n ~= KNOWN[name] then bad[#bad + 1] = name .. ": " .. n .. " ids, the list says " .. tostring(KNOWN[name]) end
      if not guard or guard > first then bad[#bad + 1] = name .. ": an id before the question" end
    end)
    for name in pairs(KNOWN) do if not seen[name] then bad[#bad + 1] = name .. ": on the list and without an id" end end
    table.sort(bad)
    expect(table.concat(bad, "\n")).toBe("")
  end)
  it("each long number in a script is a known room, time or limit: a new one is asked whose it is", function()
    -- Whole files: 038 IS the list of the maintainer's items; the other two are tables of rooms and of map points.
    local TABLES = { ["misc_scripts/038_Own_Items.lua"] = true, ["genrunning/003_Engaged_Disengage.lua"] = true, ["wildwalker/008_New_script.lua"] = true }
    local KNOWN = {
      ["basher/001_Bashing_Functions.lua"] = "53454 61118", ["misc_scripts/024_Glass_Lily.lua"] = "68155",
      ["misc_scripts/020_Setup_Wizard.lua"] = "405403 398551 379683 87118 12345", -- examples in a hint
      ["misc_scripts/026_Fight_Log.lua"] = "1048576", ["misc_scripts/037_Tutorial.lua"] = "2147483648", ["misc_scripts/041_Tutorial_Wade.lua"] = "21722",
      ["misc_scripts/053_Fight_Share.lua"] = "1048576", ["misc_scripts/061_Share_Data.lua"] = "52711 16777216", ["mnemosyne/007_History.lua"] = "1797638400",
      ["mnemosyne/009_Swarm_Tactics.lua"] = "417868 151113", -- his bracers: ataxia_bracers asks whose they are
      ["mnemosyne/019_Go_Wade.lua"] = "21722 51188 68155 30417 12497 20725 38724 55282",
      ["gear_system/002_Armour_Paragons.lua"] = "424404 123456", -- a preference, used only when the player holds it; an example
      ["mage/007_Treaty_Run.lua"] = "33671", ["totem/001_Totem_Checker.lua"] = "10695 11920 21775 21777" }
    local bad = {}
    package({ "src_new/scripts/levi_ataxia/" }, function(code, _, path)
      local key = path:match("[^/]+/[^/]+$")
      if TABLES[key] then return end
      for _, digits in ipairs((select(3, numbersIn(code)))) do
        if not (" " .. (KNOWN[key] or "") .. " "):find(" " .. digits .. " ", 1, true) then
          bad[#bad + 1] = tostring(key) .. ": " .. digits .. " is not known. An item is asked in 038_Own_Items.lua; a room, a time or a limit goes on this list"
        end
      end
    end)
    table.sort(bad)
    expect(table.concat(bad, "\n")).toBe("")
  end)
  it("a line that named Leviticus's weapon is read for every weapon of that kind", function()
    local function fires(file, text)
      for _, q in ipairs(TL.patterns(T .. file)) do if q.type ~= 5 and TL.matches(q.pat, q.type, text) then return true end end
      return false
    end
    for _, r in ipairs({
      { "216_Wield_Morningstar.lua", "You begin to wield Matsuhama's morningstar in your left hand.", true },
      { "216_Wield_Morningstar.lua", "You begin to wield Rancor, a misshapen morningstar of brimstone in your left hand.", true },
      { "216_Wield_Morningstar.lua", "You begin to wield a Braincrusher flail in your left hand.", false },
      { "216_Wield_Morningstar.lua", "You begin to wield a steel morningstar in your right hand.", false },
      { "216_Wield_Morningstar.lua", "You start to wield a Mhaldorian morning star in your left hand.", true }, -- from empty hands; two words
      { "217_Wield_Flails.lua", "You start to wield a flail in your left hand.", true },
      { "217_Wield_Flails.lua", "You begin to wield a Braincrusher flail in your left hand.", true },
      { "217_Wield_Flails.lua", "You begin to wield an iron flail in your left hand.", true },
      { "217_Wield_Flails.lua", "You begin to wield a steel morningstar in your left hand.", false },
      { "142_HealthLeech.lua", "You whip Sentinel, a darkened-silver morningstar toward the right leg of Bob.", true },
      { "142_HealthLeech.lua", "You whip Reaver, a dark brass morningstar toward the torso of Bob.", true },
      { "142_HealthLeech.lua", "You whip a Mhaldorian morning star toward the left arm of Bob.", true },
      { "142_HealthLeech.lua", "You whip a Mhaldorian morning star toward the head of Bob.", true },
      { "486_Cull.lua", "You lay into Bob with a savage blow from a grotesque jade scythe splattered with gore.", true },
      { "486_Cull.lua", "You lay into Bob with a vicious blow from Agith'maal's ire.", true },
      { "486_Cull.lua", "You lay into Bob with a terrible blow from a steel scythe.", true },
      -- The parry of a Blademaster's and a Sword and Shield knight's target: another blade (KtdftABt.txt:119) in the captured rows.
      { "267_Torso_Parry.lua", "In a single motion, you draw Saosh's Vow from its scabbard and loose a vicious rising slash at Bob's torso.", true },
      { "268_Head_Parry.lua", "In a single motion, you draw Saosh's Vow from its scabbard and loose a vicious rising slash at Bob's head.", true },
      { "269_LegSlash_Left.lua", "With a smooth lunge to the left, you draw Saosh's Vow from its scabbard and deliver a powerful slash across Bob's legs.", true },
      { "270_LegSlash_Right.lua", "With a smooth lunge to the right, you draw Saosh's Vow from its scabbard and deliver a powerful slash across Bob's legs.", true },
      { "271_ArmSlash_Right.lua", "Spinning to the right as you draw Saosh's Vow from its sheath, you unleash a precise slash across Bob's arms.", true },
      { "272_ArmSlash_Left.lua", "Spinning to the left as you draw Saosh's Vow from its sheath, you unleash a precise slash across Bob's arms.", true },
      { "273_Compasss_Parry.lua", "Whispering a prayer to the northern wind, you draw Saosh's Vow and unleash a slash towards Bob's left leg.", true },
      { "269_LegSlash_Left.lua", "With a smooth lunge to the right, you draw Saosh's Vow from its scabbard and deliver a powerful slash across Bob's legs.", false },
      { "238_Right_Leg.lua", "You slice into the right leg of Bob with a steel longsword.", true },
      { "239_Left_Leg.lua", "You slice into the left leg of Bob with a steel longsword.", true },
      { "240_Right_Arm.lua", "You slice into the right arm of Bob with a steel longsword.", true },
      { "241_Torso_1.lua", "You slice into the torso of Bob with Valafar, a crimson-tinged hellforged longsword.", true },
      { "241_Torso_1.lua", "You slice into the torso of Bob with a steel longsword.", true },
      { "300_DW_Timestream.lua", "Agith'maal's ire has not had its timestream corrupted.", true },
      { "300_DW_Timestream.lua", "A steel scythe has not had its timestream corrupted.", true },
    }) do
      expect(r[1] .. r[2] .. tostring(fires(r[1], r[2]))).toBe(r[1] .. r[2] .. tostring(r[3]))
    end
    world("Somebody", "Runewarden")
    trigger("216_Wield_Morningstar.lua"); expect(wieldweapons).toBe("morningstars")
    trigger("217_Wield_Flails.lua"); expect(wieldweapons).toBe("flails")
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
for _, f in ipairs(fields) do f[1][f[2]] = f[3] end
if not ok then error(err, 0) end
