-- test_boon_texts_2026_12_24.lua -- T107: 57 boon texts in the seed (010), what our code reads out of them (011, 014) and what Insidious changes (basher/001).
--
-- 39 of the texts are of Season 2 and have one source: the mark must stay until the game gave a text. "You deal 75% less damage" (Half Shell) was read as
-- +75% by the panel and the advisor. "Gain 50% damage for each missing life." (Redemption) was read by nothing.
-- REAL code: mnemosyne/002, 004, 007, 010, 011, 014, 015, 024, basher/001, misc_scripts/005. Every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
ataxia = { settings = { separator = ";" }, mnemosyne = {}, vitals = { rage = 100 }, afflictions = {}, defences = {}, armour = { classArmourType = {} } }
ataxiaBasher, ataxiaTemp, ataxiaWades = { inMnemosyne = true, enabled = true }, {}, nil
gmcp = { Room = { Info = { area = "", num = 5 } }, IRE = { Target = { Info = {} } },
  Char = { Status = { class = "Runewarden", level = "99 " }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } } }
target, battleRage_Timers, stormhammerTargets = 1, {}, {}
local out = {}
cecho = function(s) out[#out + 1] = s end
ataxiaEcho, ataxia_Echo = function() end, function() end
registerAnonymousEventHandler, killAnonymousEventHandler = function() return 1 end, function() return true end
tempTimer = function() return 1 end
getEpoch = function() return 5000 end
for _, f in ipairs({ "002_Reporter_API", "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos", "024_Boon_Use" }) do
  dofile(SCR .. "mnemosyne/" .. f .. ".lua")
end
dofile(SCR .. "misc_scripts/005_Tower_Boons.lua")
dofile(SCR .. "basher/001_Bashing_Functions.lua")
local M = ataxia.mnemosyne
M._historySave, M.echo, M.decho = function() end, function() end, function() end
local function library(lib)
  M.history = { run = 1, boonLibrary = lib or {}, offers = {}, claims = {}, affixes = {} }
  M._boonDbMerge(M.BOON_SEED)
  return M.history.boonLibrary
end

describe("the 57 texts in the seed (T107)", function()
  it("a text of Season 2 with one source is marked, until the game or the tracker's list gave one", function()
    local n = 0
    for name, row in pairs(M.BOON_SEED) do
      if row.single then n = n + 1; expect(#row.description > 20 and row.rarity ~= nil).toBeTrue() end
    end
    expect(n).toBe(39)
    local lib = library()
    expect(lib["Half Shell"].description).toBe(M.BOON_SEED["Half Shell"].description)
    expect(M.boonTextSingle("Half Shell")).toBeTrue()
    expect(M.boonTextSingle("Insidious")).toBeFalse()        -- the tracker's list of Season 3
    expect(M.boonTextSingle("Dose of Voyria")).toBeFalse()   -- read by us
    expect(M.boonTextSingle("no such boon")).toBeFalse()
    for _, mark in ipairs({ { "gameText", true }, { "contemplatedAt", 5 }, { "trackerText", true } }) do
      lib["Half Shell"].gameText, lib["Half Shell"].contemplatedAt, lib["Half Shell"].trackerText = nil, nil, nil
      lib["Half Shell"][mark[1]] = mark[2]
      expect(M.boonTextSingle("Half Shell")).toBeFalse()
    end
  end)

  it("mnem boondb says it beside the text, and only there", function()
    local lib = library()
    local function shown(filter) out = {}; M.reportBoonDb(filter); return table.concat(out) end
    expect(shown("Half Shell"):find("one source", 1, true) ~= nil).toBeTrue()
    lib["Half Shell"].gameText = true
    expect(shown("Half Shell"):find("one source", 1, true)).toBeNil()
    expect(shown("Insidious"):find("one source", 1, true)).toBeNil()
  end)

  -- The readiness check of a Bard (2026-12-24): "an additional 20% damage resistance" had no point, 27 against 169 for Onyx Scales with 15%.
  it("Name That Tune is 20% resistance to all damage, for a Bard only", function()
    local lib, savedClass, savedRun = library(), gmcp.Char.Status.class, M.run
    M.run = { active = true, ripple = 17, pendingMonsters = {}, lastOffered = {} }
    local function parts(class)
      gmcp.Char.Status.class = class
      local r = M.scoreBoon("Name That Tune", M._advisorContext(), M.BOON_WEIGHTS)
      local all = 0
      for _, p in ipairs(r.parts) do if p.why:find("+20% resistance to all damage", 1, true) then all = all + p.pts end end
      return all, r.score
    end
    local pts, score = parts("Bard")
    expect(pts).toBe(20 * M.BOON_WEIGHTS.resistAllPerPct * M.BOON_WEIGHTS.resistTop)
    expect((parts("Runewarden"))).toBe(0)
    local text = lib["Name That Tune"].description
    lib["Name That Tune"].description = "Your tune defence now provides an additional 20% resistance to all damage."
    local _, other = parts("Bard")
    lib["Name That Tune"].description = text
    expect(score).toBe(other)
    gmcp.Char.Status.class, M.run = savedClass, savedRun
  end)

  it("a text that we have stays: the seed fills a hole and overwrites nothing", function()
    local lib = library({ ["Insidious"] = { description = "SEEN BY US", rarity = "divine", gameText = true }, ["Redemption"] = { rarity = "divine" } })
    expect(lib["Insidious"].description).toBe("SEEN BY US")
    expect(lib["Redemption"].description).toBe("Gain 50% damage for each missing life.")
  end)

  it("a file whose text is the game's outranks the seed; its mark never goes beside the seed's own sentence", function()
    local lib = library()
    M._boonDbMerge({ ["Half Shell"] = { description = "READ BY US", rarity = "rare", maxEchoes = 2, gameText = true, seenSeason = M.season() } })
    expect(lib["Half Shell"].description).toBe("READ BY US"); expect(lib["Half Shell"].rarity).toBe("rare"); expect(lib["Half Shell"].maxEchoes).toBe(2)
    expect(M.boonTextSingle("Half Shell")).toBeFalse()
    M._boonDbMerge({ ["Half Shell"] = { description = "THE LIST", rarity = "epic", trackerText = true } })   -- worse than ours: nothing
    expect(lib["Half Shell"].description).toBe("READ BY US"); expect(lib["Half Shell"].rarity).toBe("rare"); expect(lib["Half Shell"].trackerText).toBeNil()
    M._boonDbMerge({ ["Dose of Voyria"] = { description = "THE LIST", trackerText = true } })
    expect(lib["Dose of Voyria"].description).toBe("THE LIST")
    M._boonDbMerge({ ["Sapwise"] = { description = "ANOTHER SEED", baseSeason = 3, baseDescription = "ANOTHER SEED" } })
    expect(lib["Sapwise"].description).toBe(M.BOON_SEED["Sapwise"].description); expect(lib["Sapwise"].baseSeason).toBeNil()
  end)

  -- The re-check of 2026-12-24: both marks are on a record that the pull wrote over a text of ours, and `seenSeason` said nothing about the text beside it.
  it("the season of a text counts: the game's of this season, the tracker's list, the game's of a season before, the seed", function()
    local S = M.season()
    local function rank(rec) rec.description = "x"; return M._boonTextRank(rec) end
    expect(rank({ gameText = true, seenSeason = S })).toBe(3)
    expect(rank({ gameText = true, trackerText = true, seenSeason = S - 1 })).toBe(2)
    expect(rank({ gameText = true, seenSeason = S - 1 })).toBe(1); expect(rank({ contemplatedAt = 5 })).toBe(1)
    expect(rank({})).toBe(0)
    local lib = library({ ["Dose of Voyria"] = { description = "LIST S3", rarity = "rare", gameText = true, trackerText = true } })
    M._boonDbMerge({ ["Dose of Voyria"] = { description = "GAME S2", rarity = "uncommon", gameText = true, seenSeason = S - 1 } })
    expect(lib["Dose of Voyria"].description).toBe("LIST S3"); expect(lib["Dose of Voyria"].rarity).toBe("rare"); expect(lib["Dose of Voyria"].seenSeason).toBeNil()
    M._boonDbMerge({ ["Dose of Voyria"] = { description = "GAME S3", rarity = "epic", gameText = true, seenSeason = S } })
    expect(lib["Dose of Voyria"].description).toBe("GAME S3"); expect(lib["Dose of Voyria"].trackerText).toBeNil() -- its marks came with it
    expect(M._boonTextRank(lib["Dose of Voyria"])).toBe(3)
  end)

  it("a better source brings its rarity with the same words too, and takes no value of ours from before the season", function()
    local lib = library()
    M._boonDbMerge({ ["Half Shell"] = { description = M.BOON_SEED["Half Shell"].description, rarity = "epic", trackerText = true } })
    expect(lib["Half Shell"].rarity).toBe("epic")
    lib["Dose of Voyria"] = { description = "GAME S2", gameText = true, seenSeason = 2, baseSeason = 3, baseDescription = "GAME S2", baseRarity = "rare" }
    M._boonDbMerge({ ["Dose of Voyria"] = { description = "LIST S3", trackerText = true } })
    expect(lib["Dose of Voyria"].description).toBe("LIST S3"); expect(lib["Dose of Voyria"].baseDescription).toBe("GAME S2"); expect(lib["Dose of Voyria"].baseSeason).toBe(3)
  end)

  it("an old text of ours is not marked as seen this season by a file", function()
    local S = M.season()
    local lib = library({ ["Sapwise"] = { description = "THE LIST", trackerText = true } })
    M._boonDbMerge({ ["Sapwise"] = { description = "GAME S2", gameText = true, seenSeason = S - 1, newSeason = S - 1, changedSeason = S - 1 } })
    expect(lib["Sapwise"].seenSeason).toBeNil(); expect(lib["Sapwise"].newSeason).toBeNil(); expect(lib["Sapwise"].changedSeason).toBeNil()
  end)

  it("nothing of such a row goes to the run tracker; the screen's own words do", function()
    local lib = library()
    local sent = M._enrichOffer({ { name = "Half Shell", description = "SCREEN" }, { name = "Insidious", description = "SCREEN" } })
    expect(sent[1].description).toBe("SCREEN"); expect(sent[1].rarity).toBeNil()
    expect(sent[2].rarity).toBe("divine")
    -- A boon screen teaches the text BEFORE its post, and names no rarity: the one beside it is still the seed's.
    M._learnBoon("Half Shell", "SCREEN", nil, nil, {})
    local function post() return M._enrichOffer({ { name = "Half Shell", description = "SCREEN" } })[1] end
    expect(M.boonTextSingle("Half Shell")).toBeFalse(); expect(post().rarity).toBeNil()
    M._learnBoon("Half Shell", nil, "epic", 4)                      -- the BOONS list and a claim: the game's
    expect(post().rarity).toBe("epic"); expect(post().num_echoes_possible).toBe(4)
    lib["Half Shell"].rarity, lib["Half Shell"].contemplatedAt = "rare", 5
    expect(post().rarity).toBe("rare")                               -- a contemplate says it, also when it is the same word
    lib["Half Shell"].contemplatedAt = nil
    expect(post().rarity).toBeNil()
    lib["Half Shell"].trackerText = true                             -- and so does the Season 3 list of the tracker
    expect(post().rarity).toBe("rare")
  end)

  it("a boon that came with Season 3 is NEW at its first sighting, also with our seed in the catalogue; an old one is not", function()
    local detect, season = M.detectSeason, M.season
    M.detectSeason, M.season = function() return 3 end, function() return 3 end
    local lib = library()
    local function first(name) M._learnBoon(name, M.BOON_SEED[name].description, M.BOON_SEED[name].rarity); return lib[name].newSeason end
    local new, old = first("Lucky Dice"), first("Dose of Voyria")
    lib["Redemption"].trackerText = true
    local listed = first("Redemption")
    M.detectSeason, M.season = detect, season
    expect(new).toBe(3); expect(old).toBeNil()
    expect(listed).toBeNil() -- the tracker's list had it in the catalogue before
    local n = 0
    for _, row in pairs(M.BOON_SEED) do if row.since then n = n + 1 end end
    expect(n).toBe(9)
  end)
end)

describe("a loss of damage is a loss (Half Shell)", function()
  local HALF = "While in the turtle morph, you deal 75% less damage but receive 40% less incoming damage."
  it("the parser reads it as -75%, and a gain beside it as before", function()
    local g = M._dmgGenericFrom(HALF)
    expect(g.pct).toBe(-75); expect(g.cond).toBe("While in the turtle morph")
    expect(M._dmgGenericFrom("You deal 10% reduced damage.").pct).toBe(-10)
    expect(M._dmgGenericFrom("You deal 12% increased damage, but you take 5% less damage from fire.").pct).toBe(12)
    expect(M._dmgGenericFrom("You deal 25% more damage but all mana costs now cost health.").pct).toBe(25)
  end)
  it("its condition is found beside a loss too", function()
    local e = M.offenceEffect("You deal 10% less damage and have 2% bonus critical chance while benefitting from the storm.")
    expect(e.all).toBeNil(); expect(#e.conds).toBe(2)
  end)
  it("the advisor charges it", function()
    library()
    M._heldBoons = function() return {} end
    M.run = { active = true, ripple = 40, pendingMonsters = {}, lastOffered = {} }
    local r = M.scoreBoon("Half Shell", M._advisorContext(), M.BOON_WEIGHTS)
    local pts
    for _, p in ipairs(r.parts) do if p.why:find("damage", 1, true) then pts = p.pts; expect(p.why:find("-75% damage", 1, true) ~= nil).toBeTrue() end end
    expect(pts < 0).toBeTrue()
  end)
end)

describe("the seed says what the game says now (Season 3)", function()
  it("the two sentences that nothing read: a bonus resistance, and a gain of more damage", function()
    expect(M._resistFrom(M.BOON_SEED["Sapwise"].description).Poison).toBe(10)
    expect(M._resistFrom("You gain 10% bonus speed and poison resistance.")).toBeNil()   -- "speed" is no type: not a list
    expect(M._dmgGenericFrom("You gain 25% more damage but you lose 1 constitution.").pct).toBe(25)
  end)
  it("Astronomical is a raise of maximum health for the advisor", function()
    library()
    M._heldBoons = function() return {} end
    M.run = { active = true, ripple = 40, pendingMonsters = {}, lastOffered = {} }
    local why = ""
    for _, p in ipairs(M.scoreBoon("Astronomical", M._advisorContext(), M.BOON_WEIGHTS).parts) do why = why .. p.why .. ";" end
    expect(why:find("+10% maximum health", 1, true) ~= nil).toBeTrue()
  end)
  it("a save of v4.7.847 with the old sentence is corrected; what the game said stays", function()
    local OLD = "Enhanced by astronomical energies, your health and mana are increased to 110% of their maximum."
    local lib = library({ ["Astronomical"] = { description = OLD, rarity = "rare" }, ["Stormkeeper"] = { description = "OURS", gameText = true } })
    M.history.boonSeedEpoch = "2026-12-24"
    M._boonSeedRetcon()
    expect(lib["Astronomical"].description).toBe(M.BOON_SEED["Astronomical"].description)
    expect(lib["Stormkeeper"].description).toBe("OURS")
  end)
end)

describe("Redemption pays for the lives that are gone", function()
  local TEXT = "Gain 50% damage for each missing life."
  local function pct(lives) M.run = { lives = lives }; return M._dmgScaledValue(M._dmgScaledFrom("Redemption", TEXT)) end
  it("three lives at the start (HELP 14.12); more than three is none missing; unknown is unknown", function()
    expect(M._dmgGenericFrom(TEXT)).toBeNil()
    expect(pct(3).pct).toBe(0); expect(pct(1).pct).toBe(100); expect(pct(5).pct).toBe(0)
    expect(pct(nil).pct).toBeNil(); expect(pct(nil).missing[1]).toBe("missing life")
  end)
  it("a life spent refreshes the panel, the same number again does not", function()
    local n, panel = 0, M.bonuses
    M.bonuses = { refresh = function() n = n + 1 end }
    M.run = {}
    M.onLivesLeft(3); M.onLivesLeft(3); M.onLivesLeft(2)
    M.bonuses = panel
    expect(n).toBe(2)
  end)
  it("the advisor counts the lives that are gone now, and nothing at three lives", function()
    library()
    local function points(lives)
      M.run = { active = true, ripple = 40, lives = lives, pendingMonsters = {}, lastOffered = {} }
      for _, p in ipairs(M.scoreBoon("Redemption", M._advisorContext(), M.BOON_WEIGHTS).parts) do
        if p.why:find("lives gone", 1, true) then return p.pts, p.why end
      end
      return 0
    end
    local two, why = points(1)
    expect(two).toBe(100 * M.BOON_WEIGHTS.damagePerPct); expect(why).toBe("+100% damage: 2 of our lives gone")
    expect((points(3))).toBe(0); expect((points(nil))).toBe(0)
  end)
end)

describe("Corruption pays for the permanent afflictions that we have", function()
  it("the count is this run's; the panel's flat parser stands down", function()
    library()
    local TEXT = "You deal 25% more damage for each permanent affliction you are suffering from."
    expect(M.BOON_SEED["Corruption"].description).toBe(TEXT)
    local perm, now = M.runPermanentAffs, { asthma = "Sickly", clumsiness = "Brute" }
    M.runPermanentAffs = function() return now end
    M.run = { active = true, ripple = 40, pendingMonsters = {}, lastOffered = {} }
    local function points()
      for _, p in ipairs(M.scoreBoon("Corruption", M._advisorContext(), M.BOON_WEIGHTS).parts) do
        if p.why:find("permanent afflictions on us", 1, true) then return p.pts, p.why end
      end
    end
    local two, why = points()
    now = {}
    local none = points()
    M.runPermanentAffs = perm
    expect(M._dmgGenericFrom(TEXT)).toBeNil()
    expect(two).toBe(50 * M.BOON_WEIGHTS.damagePerPct); expect(why).toBe("+50% damage: 2 permanent afflictions on us")
    expect(none).toBeNil() -- nothing now, so no points
  end)
end)

describe("our lives are read off WADE STATUS only", function()
  it("a tell that quotes the row sets nothing", function()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local pats = TL.patterns("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/076_Remaining_Lives.lua")
    expect(TL.anyMatches(pats, "Remaining lives:              2")).toBeTrue()
    expect(TL.anyMatches(pats, 'Someone tells you, "Remaining lives: 1"')).toBeFalse()
  end)
end)

describe("wordings that no pattern read (the re-check of 2026-12-24)", function()
  it("a bonus before the word resistance, for all damage too (Chiliad)", function()
    library(); M.history.claims = { { run = 1, name = "Chiliad", rarity = "epic", echoes = 1 } }
    local held = M._heldRunOn; M._heldRunOn = function() return true end
    expect(M.bonusTotals().resists.Fire).toBe(10)
    M._heldRunOn = held
    M.history.boonLibrary["X"] = { description = "You gain 10% bonus resistance to all damage.", rarity = "rare" }
    expect(table.concat(M.scoreBoon("X").effects, "; ")).toContain("+10% all resistance")
  end)
  it("gain N% increased damage; a bonus to one type; a critical hit chance; balance 20% faster", function()
    expect(M._dmgGenericFrom("Gain 15% increased damage but you are plagued with uncurable stupidity.").pct).toBe(15)
    expect(M.offenceEffect("Gain 15% increased damage but you are plagued with uncurable stupidity.").all).toBe(15)
    expect(M._dmgBoostFrom(M.BOON_SEED["Eternal Spark"].description).Fire).toBe(25)
    expect(M._dmgBoostFrom("You deal 10% bonus damage while mounted.")).toBeNil()
    expect(M.offenceEffect("You gain 2% bonus critical hit chance.").crit).toBe(2)
    expect(#M.offenceEffect(M.BOON_SEED["Wyvern's Ferocity"].description).conds).toBe(1)
    expect(M.offenceEffect("You recover balance 20% faster.").speed.pct).toBe(20)
  end)
end)

describe("a second shrine replaces the avatar and its boons (HELP 14.12)", function()
  local function sanctify(run, names)
    local list = {}
    for i, n in ipairs(names) do list[i] = { name = n } end
    M.history.run = run
    M._onShrineSanctified({ god = "X", list = list })
  end
  it("the boon of the shrine before is off; one that we claimed ourselves stays", function()
    local offer, report, inRun = M._offerAfterRipple, M._reportSanctified, M._inRun
    M._offerAfterRipple, M._reportSanctified, M._inRun = function() end, function() end, function() return true end
    library(); M.clearBoonFlags()
    M.latchBoonFlag("Splendour")
    sanctify(5, { "Insidious", "Redemption" })
    expect(mnemInsidious).toBeTrue()
    sanctify(5, { "Claws of Lycanthropy", "Fury of Lycanthropy", "Fangs of Lycanthropy" })
    expect(mnemInsidious).toBeFalse(); expect(mnemLycClaws).toBeTrue(); expect(mnemSplendour).toBeTrue()
    expect(M.history.avatar.god).toBe("X"); expect(#M.history.avatar.boons).toBe(3)
    sanctify(5, { "Insidious" })
    expect(mnemLycClaws).toBeFalse(); expect(mnemInsidious).toBeTrue()
    M._onShrineSanctified({ god = "Lupus" }, "Lupus"); M.onLupusAvatar()   -- the two lines of the game, with no preview read
    expect(mnemInsidious).toBeFalse(); expect(mnemLycFangs).toBeTrue()
    M.latchBoonFlag("Insidious"); sanctify(6, { "Font of Creation" })   -- another run: its avatar was cleared with the run
    expect(mnemInsidious).toBeTrue()
    M.clearBoonFlags()
    M._offerAfterRipple, M._reportSanctified, M._inRun = offer, report, inRun
  end)

  -- The re-check of 2026-12-24: the second look at a cut preview read nothing, and the one boon of the first look passed for the whole avatar.
  it("a preview read in part takes nothing off, and the new boons are saved", function()
    local offer, inRun, soon, saves = M._offerAfterRipple, M._inRun, M._historySaveSoon, 0
    M._offerAfterRipple, M._inRun, M._historySaveSoon = function() end, function() return true end, function() saves = saves + 1 end
    library(); M.clearBoonFlags()
    local shrine = { god = "Lupus" }
    ataxiaTemp.mnemShrine = shrine
    M._onShrineBoons({ { name = "Claws of Lycanthropy", description = "d", rarity = "divine" } }, shrine, false)   -- cut: it asks again in 2 s
    M._onShrineSanctified(shrine, "Lupus"); M.onLupusAvatar()
    M._onShrineBoons({}, shrine, false)
    expect(mnemLycClaws).toBeTrue(); expect(mnemLycFury).toBeTrue(); expect(mnemLycFangs).toBeTrue()
    expect(#M.history.avatar.boons).toBe(3); expect(saves > 0).toBeTrue()
    M.clearBoonFlags(); ataxiaTemp.mnemShrine = nil
    M._offerAfterRipple, M._inRun, M._historySaveSoon = offer, inRun, soon
  end)

  it("a sanctify takes the boons off that only the BOONS list gave, with their rows; one that we claimed on a screen stays", function()
    local inRun, font, lines = M._inRun, ataxia_fontLines, 0
    M._inRun, ataxia_fontLines = function() return false end, function() lines = lines + 1 end
    library(); M.clearBoonFlags()
    M.history.claims = { { run = 1, name = "Insidious", rarity = "divine" }, { run = 1, name = "Font of Creation", rarity = "divine" },
      { run = 1, name = "Splendour", rarity = "epic" }, { run = 0, name = "Insidious", rarity = "divine" } }
    for _, n in ipairs({ "Insidious", "Font of Creation", "Splendour" }) do M.latchBoonFlag(n) end
    lines, ataxiaTemp.mnemBoonsRelatched = 0, true
    M._onShrineSanctified(nil, "Miramar")                           -- a shrine that we did not see
    expect(mnemInsidious).toBeFalse(); expect(mnemFontOfCreation).toBeFalse(); expect(lines).toBe(1); expect(mnemSplendour).toBeTrue()
    expect(ataxiaTemp.mnemBoonsRelatched).toBeNil()                 -- so the next ripple asks for the list, which brings the new shrine's rows
    expect(#M.history.claims).toBe(2); expect(M.history.claims[1].name).toBe("Splendour"); expect(M.history.claims[2].run).toBe(0)
    expect(M._avatar()).toBe("Miramar")
    M.history.avatar.boons = { "Splendour" }                         -- a shrine gave it too: the one of the screen stays
    M._onShrineSanctified(nil, "Lupus")
    expect(mnemSplendour).toBeTrue()
    M.clearBoonFlags(); M._inRun, ataxia_fontLines = inRun, font
  end)

  it("the sanctify is read while a leave is only a guess; the mantle's beat ends, the panel is drawn again, and the god is the row's own", function()
    local auto, inRun, bonuses, drawn = M._auto, M._inRun, M.bonuses, 0
    M._auto, M._inRun = function() return false end, function() return false end
    library(); M.clearBoonFlags()
    M.history.avatar = { run = 1, god = "Lupus", boons = { "Insidious" } }; M.latchBoonFlag("Insidious")
    ataxiaTemp = { mnemLeaveGuess = 5, mnemShrine = { god = "Miramar" }, mnemMantle = { n = 1, at = 5000 } }
    ataxiaBasher.inMnemosyne = false
    M.bonuses = { refresh = function() drawn = drawn + 1 end }
    local ROW = "Clasping your palms together, you allow the weight of memory to mantle you in its ethereal embrace, offering a nod at a shrine to Artemis as you relax"
    M.onShrineLine(ROW)                                              -- we had read the arrival of another shrine
    expect(mnemInsidious).toBeFalse(); expect(ataxiaTemp.mnemMantle).toBeNil(); expect(drawn).toBe(1); expect(M.history.avatar.god).toBe("Artemis")
    ataxiaBasher.inMnemosyne, ataxiaTemp = true, {}
    M.clearBoonFlags(); M._auto, M._inRun, M.bonuses = auto, inRun, bonuses
  end)
end)

describe("Insidious: the battlerage attacks that hit go first", function()
  local valid, control = ataxiaBasher_validTargets, ataxiaBasher_controlFirst
  local function rage(class, held, n, timers, points, floor)
    gmcp.Char.Status.class, mnemInsidious, battleRage_Timers = class, held, timers or {}
    stormhammerTargets = {}
    for i = 1, n do stormhammerTargets[i] = i end
    ataxiaBasher_validTargets = function() return n end
    ataxiaTemp = {}
    ataxia.vitals.rage, ataxiaBasher.rageFloor = points or 100, floor
    ataxiaBasher.battlerage = { Serpent = { small = "thrash 1", large = "throatrip 1", special = "obliviate 1" },
      Shaman = { small = "curse 1 c", large = "invoke spirit 1", special = "invoke korkma 1" },
      Bard = { small = "moulinet 1", large = "howlslash 1", special = "play trill at 1" } }
    return ataxiaBasher_assembleBattlerage()
  end
  it("BOON CLAIM's flag is one of the list, so each end of a run clears it", function()
    expect(M.BOON_FLAGS["Insidious"]).toBe("mnemInsidious")
  end)
  it("the shared rotation, two denizens: throatrip, thrash, then obliviate; without the boon obliviate first", function()
    ataxiaBasher_controlFirst = function() return false end
    expect(rage("Serpent", nil, 2)).toBe("obliviate 1;")
    expect(rage("Serpent", true, 2)).toBe("throatrip 1;")
    expect(rage("Serpent", true, 2, { large = 1 })).toBe("thrash 1;")
    expect(rage("Serpent", true, 1)).toBe("throatrip 1;")
    expect(rage("Serpent", true, 2, { small = 1, large = 1 })).toBe("obliviate 1;")
  end)
  it("while the rage climbs the special waits for the big hit: it costs less and always came first", function()
    ataxiaBasher_controlFirst = function() return false end
    expect(rage("Serpent", nil, 2, { small = 1 }, 30)).toBe("obliviate 1;")
    expect(rage("Serpent", true, 2, { small = 1 }, 30)).toBe("")
    expect(rage("Serpent", true, 1, { small = 1 }, 30)).toBe("")
    local why = {}
    ataxiaWhy = { skip = function(name, reason, ...) why[#why + 1] = name .. ": " .. string.format(reason, ...) end }
    rage("Serpent", true, 2, { small = 1 }, 30)
    ataxiaWhy = nil
    expect(why[1]).toContain("battlerage: Insidious: the rage is kept for the big hit (36 rage)")   -- a wait says its reason (`why`)
    expect(rage("Serpent", true, 2, {}, 30)).toBe("thrash 1;")                       -- the small one waits for nothing
    expect(rage("Serpent", true, 2, { small = 1, large = 1 }, 30)).toBe("obliviate 1;")
    expect(rage("Shaman", true, 3, { small = 1 }, 32)).toBe("")
    expect(rage("Bard", true, 2, { small = 1 }, 34)).toBe("")
  end)
  it("no wait for a big hit that can never be paid: a floor above 64, or a level without one", function()
    expect(rage("Serpent", true, 2, { small = 1 }, 100, 70)).toBe("obliviate 1;")
    gmcp.Char.Status.level = "30 "
    expect(rage("Serpent", true, 2, { small = 1 }, 30)).toBe("obliviate 1;")
    gmcp.Char.Status.level = "99 "
  end)
  it("a free charge pays for the dearest ability", function()
    local free = ataxiaBasher_brFree
    ataxiaBasher_brFree = function() return true end
    expect(rage("Serpent", true, 2, {}, 10)).toBe("throatrip 1;")
    ataxiaBasher_brFree = free
  end)
  it("the crowd rotation, three denizens, and the Bard", function()
    ataxiaBasher_controlFirst = function() return false end
    expect(rage("Shaman", nil, 3):find("korkma", 1, true) ~= nil).toBeTrue()
    expect(rage("Shaman", true, 3)).toBe("invoke spirit 1;")
    expect(rage("Shaman", true, 3, { large = 1 })).toBe("curse 1 c;")
    expect(rage("Bard", nil, 2):find("play charm", 1, true) ~= nil).toBeTrue()
    expect(rage("Bard", true, 2)).toBe("howlslash 1;")
    -- both hits on cooldown: the crowd abilities are the last resort, but not behind a denizen with a doubled back bonus
    expect(rage("Bard", true, 2, { small = 1, large = 1 }):find("play charm", 1, true) ~= nil).toBeTrue()
    local back = ataxiaBasher_bardDoubledBack
    ataxiaBasher_bardDoubledBack = function() return true end
    expect(rage("Bard", true, 2, { small = 1, large = 1 })).toBe("")
    ataxiaBasher_bardDoubledBack = back
  end)
  it("a denizen on the control list keeps the control first, and outside the tower the flag does nothing", function()
    ataxiaBasher_controlFirst = function() return true end
    expect(rage("Serpent", true, 2)).toBe("obliviate 1;")
    ataxiaBasher_controlFirst = function() return false end
    rage("Serpent", true, 2)
    ataxiaTemp = { mnemOutside = true }
    expect(ataxiaBasher_rageHitsFirst()).toBeFalse()
  end)
  ataxiaBasher_validTargets, ataxiaBasher_controlFirst = valid, control
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then describe("test_boon_texts_2026_12_24", function() it("loads", function() error(err) end) end) end
