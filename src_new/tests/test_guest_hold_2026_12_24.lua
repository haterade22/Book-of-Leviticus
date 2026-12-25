-- test_guest_hold_2026_12_24.lua -- no attack of ours on the whole room while Ironbeard is our guest: each of them asks, and before it stamps anything.
--
-- OURS, the raw wade record of 2026-12-23 16:13:44 (Serpent): our lightwall burned the whole room 0.5 s after his gift, and he struck us for 18 s.
-- REAL code: basher/001 and 002; for the census mnemosyne/010 and 024. The list of what asks: .claude/projects/basher/05-safety-systems.md, "No
-- attack on the whole room". His flag: test_wade_waits_glance_2026_12_21.lua. The hit and run: test_hit_and_run_2026_12_01.lua.

require("mock_mudlet")

local G0 = {}
for k, v in pairs(_G) do G0[k] = v end
local function restore()
  for k in pairs(_G) do if G0[k] == nil then _G[k] = nil end end
  for k, v in pairs(G0) do if rawget(_G, k) ~= v then _G[k] = v end end
end

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local HIM = 315982

local ok, err = pcall(function()
  local T0 = 1000000
  local clock = T0
  getEpoch = function() return clock end
  ataxiaEcho = function() end
  target = 42
  ataxia = { settings = { separator = ";" }, vitals = {}, defences = {}, afflictions = {}, mnemosyne = { _denizenCount = function() return 4 end } }
  ataxiaBasher, ataxiaTemp = { battlerage = {}, inMnemosyne = true, enabled = true }, {}
  gmcp = { Room = { Info = { num = 1, area = "" } }, Char = { Status = { class = "Infernal" }, Vitals = { maxmp = 9000, maxhp = 9000, hp = 9000, mp = 9000 } }, IRE = { Target = { Info = {} } } }
  for _, f in ipairs({ "basher/001_Bashing_Functions.lua", "basher/002_Class_Bashing.lua", "mnemosyne/010_Boon_Seed.lua", "mnemosyne/024_Boon_Use.lua" }) do
    local okF, errF = pcall(dofile, DIR .. f)
    if not okF then error("Failed to load " .. f .. ": " .. tostring(errF), 0) end
  end
  -- The rest of what each attack asks for is there: the joke is safe, the shin is full, the breath has its element, and we stand in a Tekura stance (vitals).
  ataxiaBasher_jesterJokeSafe = function() return true end
  ataxiaBasher_shinNow = function() return 100 end
  getDragonBreath = function() return "ice" end

  -- The name in the decision log, the flag, the question, what it answers without him, and the boon in the census (010, 024).
  local ASK = {
    { "thunderstorm", "mnemDivineThunder", function() return ataxiaBasher_bmThunderstorm(";") end, "shin thunderstorm;", "Divine Thunder Cataclysm" },
    { "blizzard", "mnemIcyHeart", function() return ataxiaBasher_bmBlizzard(";") end, "shin blizzard;", "Midnight Snow's Icy Heart" },
    { "deepfreeze", "mnemWintersHeart", function() return ataxiaBasher_winterDeepfreeze(";") end, "cast deepfreeze;", "Winter's Heart", "Gift of the Child Sorceress" },
    { "gravehands", "infArmyOfDead", function() return ataxiaBasher_infGravehands(";") end, "tyranny;", "Army of the Dead" },
    { "trample", "dragonRampage", function() return ataxiaBasher_dragonRampagePick() end, "trample", "Draconic Rampage" },
    { "tailsweep", "dragonSweep", function() return ataxiaBasher_dragonSweepPick() end, "tailsweep", "Draconic Sweep" },
    { "breathstorm", "dragonKrenindalan", function() return ataxiaBasher_dragonStormPick() end, true, "Krenindalan Storm" },
    { "incantation (spark)", "dragonSparkExtant", function() return ataxiaBasher_dragonSparkPick() end, true, "Spark Extant" },
    { "badjoke", "mnemToughCrowd", function() return ataxiaBasher_jesterBadjoke(";", false) end, "badjoke;", "Tough Crowd" },
    { "hellfumes", "mnemEvocationFire", function() return ataxiaBasher_magiHellfumes(";") end, "cast hellfumes;", "Evocation of Fire" },
    { "masteroffour", "mnemMasterOfFour", function() return ataxiaBasher_magiMasterOfFour(";") end, "simultaneity;", "Master of Four" },
    { "quake", "mnemEvocationEarth", function() return ataxiaBasher_magiQuake(";") end, "cast quake;", "Evocation of Earth" },
    { "flood", "mnemEvocationWater", function() return ataxiaBasher_magiFlood(";") end, "cast flood;", "Evocation of Water" },
    { "gust", "mnemEvocationAir", function() return ataxiaBasher_magiGust(";") end, "cast gust;", "Evocation of Air" },
    { "elemental surge", "magiKkractle", function() return ataxiaBasher_magiSurge(";") end, "elemental surge", "Aspect of Kkractle" },
    { "kai choke", "mnemKaiUnleashed", function() return ataxiaBasher_kaiUnleashedChoke(false) end, "kai choke 42; ", "Kai Unleashed" },
    { "educe salt", "mnemPurifyingSalt", function() return ataxiaBasher_alchemistSaltCrowd() end, true, "Purifying Salt" },
    { "flourish", "mnemDeadlyFlourish", function() return ataxiaBasher_bardFlourish() end, "blade flourish 42", "Deadly Flourish" },
    { "chrono distortion", "dwTimequake", function() return ataxiaBasher_dwTimequake(";") end, "chrono distortion boost;", "Timequake" },
    { "upheaval", "psionEarthquake", function() return ataxiaBasher_psionUpheaval(";") end, "enact upheaval;", "Earthquake" },
  }
  -- The other boons of this kind: where they ask, or why they do not.
  local ELSEWHERE = {
    ["Dead Breath"] = "ataxiaBasher_areaHeld: test_wade_waits_glance_2026_12_21.lua",
    ["Fury of Lycanthropy"] = "ataxiaBasher_areaHeld: test_lupus_avatar_2026_12_19.lua",
    ["Thunderclap"] = "ataxiaBasher_rwBisect: test_basher_runewarden.lua",
    ["Searing Light"] = "ataxiaBasher_searingLightwall: test_searing_light.lua",
    ["Psiwave"] = "psionTranscendSpend: test_basher_psion_boons.lua",
    ["Graveborn"] = "our normal attack sets it off; the hands themselves are not called beside him (gravehands)",
    ["Rivers of Blood"] = "CRUX LET ME of the defence routine (deffing/002), no attack of the basher",
  }
  local said
  local function vitals() ataxia.vitals = { mp = 9000, maxmp = 9000, hp = 9000, maxhp = 9000, hpp = 100, rage = 0, essence = 100, eq = true, bal = true, stance = "Scorpion" } end
  local function ask(row, guest, boon)
    said = nil
    ataxiaWhy = { skip = function(name, why, ...) if name == row[1] then said = select("#", ...) > 0 and string.format(why, ...) or why end end }
    ataxiaTemp = { giftGiver = guest }
    vitals()
    _G[row[2]] = boon ~= false
    local okA, cmd = pcall(row[3])
    _G[row[2]], ataxiaWhy = nil, nil
    if not okA then error(row[1] .. ": " .. tostring(cmd), 0) end
    return cmd
  end
  local function stamps()
    local out = {}
    for k in pairs(ataxiaTemp) do if k ~= "giftGiver" then out[#out + 1] = tostring(k) end end
    table.sort(out)
    return table.concat(out, ",")
  end

  describe("no attack on the whole room while Ironbeard is our guest", function()
    for _, row in ipairs(ASK) do
      it(row[1] .. ": goes without him; with him it waits, says so, and stamps nothing", function()
        expect(ask(row, nil)).toBe(row[4])
        local cmd = ask(row, HIM)
        expect(cmd == nil or cmd == "" or cmd == false).toBeTrue()
        expect(said).toBe("Ironbeard is our guest: it hits the whole room, and he strikes back")
        expect(stamps()).toBe("")
        ask(row, HIM, false) -- without the boon he is not the reason
        expect(said == nil or said:find("Ironbeard", 1, true) == nil).toBeTrue()
      end)
    end

    it("TYRANNY keeps its one cast for the room: it goes when he has gone", function()
      ask(ASK[4], HIM)
      expect(ataxiaTemp.infTyrannyRoom).toBeNil()
      expect(ask(ASK[4], nil)).toBe("tyranny;")
    end)

    it("a dragon's TAILSWEEP or TRAMPLE that is in its 3 s of flight is not sent again", function()
      dragonRampage, dragonSweep = true, true
      ataxiaTemp = { dragonRampagePendingAt = getEpoch() - 1, giftGiver = HIM }
      local held = ataxiaBasher_dragonAoeHeld()
      ataxiaTemp.giftGiver = nil
      local free = ataxiaBasher_dragonAoeHeld()
      dragonRampage, dragonSweep = nil, nil
      expect(held).toBeNil()
      expect(free).toBe("trample")
    end)

    it("the bad joke as a shield strip: not with Tough Crowd beside him; without the boon it hurts nobody and goes", function()
      local function strip(crowd, guest)
        ataxia.vitals, ataxiaTemp, mnemToughCrowd = { mp = 9000 }, { giftGiver = guest }, crowd
        local cmd = ataxiaBasher_jesterBadjoke(";", true)
        mnemToughCrowd = nil
        return cmd
      end
      expect(strip(true, HIM)).toBe("")
      expect(strip(false, HIM)).toBe("badjoke;")
      expect(strip(true, nil)).toBe("badjoke;")
    end)

    it("the FLOURISH for the footwork hits the room too while we hold its boon; without the boon it goes beside him", function()
      local pays = ataxiaBasher_bardFootworkFlourishPays
      ataxiaBasher_bardFootworkFlourishPays = function() return true end
      bardtempo = "front"
      local function flourish(boon)
        vitals()
        ataxiaTemp, mnemDeadlyFlourish = { giftGiver = HIM }, boon
        local cmd = ataxiaBasher_bardFlourish()
        mnemDeadlyFlourish = nil
        return cmd
      end
      local with, without = flourish(true), flourish(false)
      ataxiaBasher_bardFootworkFlourishPays, bardtempo = pays, nil
      expect(with).toBeNil()
      expect(without).toBe("blade flourish 42")
    end)

    it("a surge is no hit of a pull or of the kite beside him", function()
      magiKkractle, ataxiaTemp = true, {}
      local free = ataxiaBasher_magiSurgeReady(3)
      ataxiaTemp.giftGiver = HIM
      local held = ataxiaBasher_magiSurgeReady(3)
      magiKkractle = nil
      expect(free).toBeTrue()
      expect(held).toBeFalse()
    end)
  end)

  describe("his arrival takes a queued attack out of the queue: what it stamped is given back", function()
    -- picked, he comes 1 s later (update_stuff/003 calls ataxiaBasher_guestCame), he goes 20 s after that: { the row of ASK, the line of the game that says it ran }
    local function ranAt(key) return function() ataxiaTemp[key] = clock end end
    local PICKED = {
      { ASK[5], ataxiaBasher_dragonRampageProc }, { ASK[6], ataxiaBasher_dragonSweepProc }, { ASK[7], ataxiaBasher_dragonStormMark },
      { ASK[13], ranAt("floodCastAt") }, { ASK[14], ranAt("gustCastAt") },
    }
    local function visit(row, ran)
      clock = T0
      expect(ask(row, nil)).toBe(row[4]) -- picked and stamped
      clock = T0 + 0.5
      if ran then ran() end
      clock = T0 + 1
      ataxiaTemp.giftGiver = HIM
      ataxiaBasher_guestCame()
      clock, ataxiaTemp.giftGiver = T0 + 21, nil
      _G[row[2]] = true
      local cmd = row[3]()
      _G[row[2]], clock = nil, T0
      return cmd
    end
    for _, p in ipairs(PICKED) do
      it(p[1][1] .. ": it goes again when he has gone; one that ran before he came stays used", function()
        expect(visit(p[1])).toBe(p[1][4])
        local after = visit(p[1], p[2])
        expect(after == nil or after == "" or after == false).toBeTrue()
      end)
    end

    it("the footwork FLOURISH: the visit to the front is not spent; one that landed spent it", function()
      local pays = ataxiaBasher_bardFootworkFlourishPays
      ataxiaBasher_bardFootworkFlourishPays = function() return true end
      bardtempo, ataxia.mnemosyne._denizenCount = "front", function() return 1 end -- one denizen: the boon alone gives no flourish
      local again, landed = visit(ASK[18]), visit(ASK[18], ataxiaBasher_bardFlourishConfirm)
      ataxiaBasher_bardFootworkFlourishPays, bardtempo, ataxia.mnemosyne._denizenCount = pays, nil, function() return 4 end
      expect(again).toBe("blade flourish 42")
      expect(landed).toBeNil()
    end)

    it("a stamp that is older than its replay is no queued cast: it stays", function()
      ataxiaTemp = { dragonStormRoom = 1, dragonStormAt = T0 - 5, dragonStormPendingAt = T0 - 5, dragonRampageAt = T0 - 5, dragonRampagePendingAt = T0 - 5 }
      ataxiaBasher_guestCame()
      expect(ataxiaTemp.dragonStormRoom).toBe(1)
      expect(ataxiaTemp.dragonRampageAt).toBe(T0 - 5)
      ataxiaTemp = {}
      ataxiaBasher_guestCame() -- and nothing stamped is no error
      expect(next(ataxiaTemp)).toBeNil()
    end)
  end)

  describe("a hit that was kept for the way in, with him in there", function()
    -- class, the kept hit, what is left of it beside him (nil: nothing, it was an attack on the room), the flag that makes it one; `free`: what goes in
    -- when he is not there, `bare`: beside him without the flag (both: the kept hit itself), `on`: a flag that the hit needs at any time
    local KEPT = {
      { "Magi", "wield left staff1;elemental surge", nil, on = "magiKkractle" },
      { "Magi", "cast deepfreeze", nil },
      { "Magi", "simultaneity", nil },
      { "Magi", "cast hellfumes", nil },
      { "Magi", "cast quake", nil },
      { "Magi", "cast flood", nil },
      { "Magi", "cast gust", nil },
      { "Alchemist", "wield shield;educe salt", nil },
      { "Blue Dragon", "summon ice;breathstorm", nil },
      { "Blue Dragon", "tailsweep", nil },
      { "Blue Dragon", "trample", nil },
      { "Blue Dragon", "incantation 9001", nil, "dragonSparkExtant" },
      { "Infernal", "arc", nil },
      { "Infernal", "belch", nil },
      { "Runewarden", "bisect 9001", nil, "mnemThunderclap" },
      { "Bard", "wield right rapier;wield left shield;blade flourish 9001", nil, "mnemDeadlyFlourish",
        bare = "wield right rapier;wield left shield;blade flick 9001 nomos" }, -- without the boon it does no harm (ataxiaBasher_bardKept)
      { "Depthswalker", "chrono distortion boost;shadow reap 9001", "shadow reap 9001", free = "shadow reap 9001" }, -- once in a room (ataxiaBasher_dwKept)
      { "Psion", "psi radiate;weave deathblow 9001", "weave deathblow 9001" },
      { "Psion", "enact upheaval;weave deathblow 9001", "weave deathblow 9001" },
      { "Runewarden", "sketch sowulu on ground;slash 9001", "slash 9001" },
      { "Serpent", "conjure lightwall north;bite 9001", "bite 9001" },
      { "Serpent", "reap 9001;bite 9001", "bite 9001" },
      { "Blademaster", "shin thunderstorm;infuse lightning;drawslash 9001", "infuse lightning;drawslash 9001" },
      { "Blademaster", "shin blizzard;infuse lightning;drawslash 9001", "infuse lightning;drawslash 9001" },
      { "Monk", "kai choke 9001;combo 9001 sdk ucp ucp", "combo 9001 sdk ucp ucp" },
      { "Jester", "badjoke;bop 9001", "bop 9001", "mnemToughCrowd" },
      { "Jester", "wield blackjack;wield shield;badjoke", nil, "mnemToughCrowd" }, -- a weapon in the hand is no hit: we would go in and strike nobody
    }
    local function refresh(row, guest, boon)
      gmcp.Char.Status.class, ataxiaTemp = row[1], {}
      vitals()
      ataxia.vitals.rage = 100 -- for the REAP
      if row[4] then _G[row[4]] = boon end
      local was = row.on and _G[row.on]
      if row.on then _G[row.on] = true end
      local cmd, why = ataxiaBasher_refreshHit(row[2], 0, 9001, guest)
      if row[4] then _G[row[4]] = nil end
      if row.on then _G[row.on] = was end
      gmcp.Char.Status.class = "Infernal"
      return cmd, why
    end
    for _, row in ipairs(KEPT) do
      it(row[1] .. ": " .. row[2] .. (row[3] and " goes as " .. row[3] or " does not go"), function()
        local cmd, why = refresh(row, true, true)
        expect(cmd).toBe(row[3])
        expect(tostring(why):find("Ironbeard is a guest in there", 1, true) ~= nil).toBeTrue()
        expect((refresh(row, false, true))).toBe(row.free or row[2])
        if row[4] then expect((refresh(row, true, false))).toBe(row.bare or row[2]) end -- without its boon it hits one denizen
      end)
    end
  end)

  it("a kept tyranny or the hands of the grave: they stand once in a room (q37), so the blow in their place goes, guest or not", function()
    for _, guest in ipairs({ true, false }) do
      gmcp.Char.Status.class, ataxia.vitals.knight = "Infernal", "Dual Cutting"
      expect((ataxiaBasher_refreshHit("tyranny", 0, 9001, guest))).toBe("dsl 9001")
      gmcp.Char.Status.class = "Apostate"
      expect((ataxiaBasher_refreshHit("decay 9001;summon hands of the grave", 0, 9001, guest))).toBe("decay 9001;deadeyes 9001 bleed bleed")
      gmcp.Char.Status.class, ataxia.vitals.knight = "Infernal", nil
    end
  end)

  describe("the census of the boons knows no other attack of ours on the whole room", function()
    it("each boon that we use and that hits all denizens asks above, or its place is named", function()
      local named, missing, n = {}, {}, 0
      for _, row in ipairs(ASK) do for i = 5, #row do named[row[i]] = true end end
      for _, seed in ipairs({ ataxia.mnemosyne.BOON_SEED, ataxia.mnemosyne.BOON_COMBO_RECIPES }) do
        for name, row in pairs(seed) do
          local text = tostring(row.description or ""):lower()
          if ataxiaBoonUse.CENSUS[name] == "H" and text:find("all [%a ]*denizens") and (text:find("damag", 1, true) or text:find("hits", 1, true)) then
            n = n + 1
            if not named[name] and not ELSEWHERE[name] then missing[#missing + 1] = name end
          end
        end
      end
      table.sort(missing)
      expect(table.concat(missing, ", ")).toBe("")
      expect(n >= 28).toBeTrue() -- 28 on 2026-12-24: a text that this pattern does not read any more would pass in silence
    end)
  end)
end)

restore()
if not ok then error(err, 0) end
