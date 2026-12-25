--- test_affix_registry.lua -- the Mnemosyne affix registry (mnemosyne/017, v4.7.511)
--
-- The user, 2026-11-21, with Ricketts, Splinterbark and Suffering of Abbadon on the wade status:
-- "What happened to us planning for the ongoing effects (affixes?) of the wading?"
--
-- Lines: the WADE STATUS rows are from kb/raw/live/2026-11-21_wade-status_ricketts-splinterbark-abbadon.txt;
-- the other affix sentences are from kb/raw/live/2026-11-23_mnemosyne-affix-library.txt.
-- Loads the real mnemosyne 001-005, 007, 017 and the real class cure (can(x)/003). Every global
-- this file sets is put back at the end, because all test files share one Lua state.

local mock = require("mock_mudlet")

local SAVED = {}
local function setGlobal(name, value)
  if SAVED[name] == nil then SAVED[name] = { v = _G[name] } end
  _G[name] = value
end

local clock = 5000
setGlobal("getEpoch", function() return clock end)
setGlobal("yajl", { to_string = function() return "JSON" end, to_value = function() return nil end })
setGlobal("postHTTP", function() end)
setGlobal("getHTTP", function() end)
setGlobal("ataxia", { settings = { separator = ";" }, vitals = {}, afflictions = {}, defences = {} })
setGlobal("ataxiaBasher", { enabled = true })
setGlobal("ataxiaTemp", {})
setGlobal("ataxiaTables", {})
setGlobal("gmcp", { Room = { Info = { area = "" } }, Char = { Status = { class = "Monk" } } })

for _, f in ipairs({
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/001_HTTP_Client.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/002_Reporter_API.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/003_Commands.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/004_Parsers.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/005_Ripple_Map.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/007_History.lua",
  "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/017_Affix_Registry.lua",
}) do
  local ok, err = pcall(dofile, f)
  if not ok then error("Failed to load " .. f .. ": " .. tostring(err)) end
end

local M = ataxia.mnemosyne

-- Verbatim rows (kb/raw/live/2026-11-21_wade-status_ricketts-splinterbark-abbadon.txt).
local ROWS = {
  "--------------------------------------------------------------------------------",
  "Suffering of Abbadon:    Slaying a denizen has a chance to evoke a memory of the Suffering God and spawn either a thornwall or gravehands in your location.",
  "Splinterbark:            Your tree tattoo is tainted with fell magic, causing you to bleed and suffer a random malady when touching it.",
  "Ricketts:                Attacking a denizen causes some of your limbs to break.",
}
-- kb/raw/live/2026-11-23_mnemosyne-affix-library.txt
local TENDERISED = "You suffer permanent tenderskin and permanent sensitivity."
local OUTCAST = "You suffer from permanent disloyalty."
-- kb/raw/live/2026-11-23_mnemosyne-affix-library.txt:10 (the text after "Bravado: ").
local BRAVADO = "You are perpetually reckless and unable to benefit from shields, prismatic barriers, or blood barriers."
local IMPASSE = "All denizens will block your movements."
local DEATHMARKED = "Defeating a denizen has a high chance to summon an elite Quisalis assassin to slay you."

local function reset()
  mock.reset()
  clock = clock + 100
  ataxia.settings = { separator = ";", reporting = { enabled = false, quiet = false } }
  ataxia.vitals = { hpp = 100 }
  ataxia.afflictions = {}
  ataxiaTemp = {}
  ataxiaBasher.inMnemosyne = true
  M.history = M.history or {}
  M.history.run = 900
  M.history.claims = {}
  M.history.affixes = {}
  M.history.library = M.history.library or {}
  M.history.boonLibrary = M.history.boonLibrary or {}
  M._boonLibGen = (M._boonLibGen or 0) + 1
  M.affixReset()
end

local function echoes(find)
  local n = 0
  for _, line in ipairs(mock.echoed_lines) do
    if line:find(find, 1, true) then n = n + 1 end
  end
  return n
end

-- Run the real "Ongoing effects:" handler over `lines`, with the capture stubbed to hand them over.
local function effectsBlock(lines)
  local savedCap, savedReport = M._captureLines, M.reportEffects
  local posted = 0
  M._captureLines = function(opts) opts.onDone(lines) end
  M.reportEffects = function() posted = posted + 1 end
  local ok, err = pcall(M.onEffectsHeader)
  M._captureLines, M.reportEffects = savedCap, savedReport
  assert(ok, err)
  return posted
end

-- T108. The sentences are the game's, from our archives of Season 2 and 3 (runs 19, 39 and 77 on) and kb/raw/live/2026-12-21_haemophiliac_death.txt.
local HAEMO_1 = "Defeating a denizen causes you to bleed significantly and your mana and willpower costs are increased by 20%."
local HAEMO_3 = "Defeating a denizen causes you to bleed significantly (unless you are bleeding for more than 25% of your maximum health already) and clotting no longer consumes willpower."

describe("the affix library keeps the newest sentence", function()
  local function withLibrary(fn)
    reset()
    local h = M.history
    local lib, seasons, before, set = h.library, h.librarySeason, h.libraryBefore, h.seasonSet
    h.library, h.librarySeason, h.libraryBefore, h.seasonSet = {}, {}, {}, 2
    local ok, err = pcall(fn, h)
    h.library, h.librarySeason, h.libraryBefore, h.seasonSet = lib, seasons, before, set
    assert(ok, err)
  end

  it("a new sentence replaces the old one, with its season, and the old one stays beside it", function()
    withLibrary(function(h)
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_1 } })
      expect(h.library.Haemophiliac).toBe(HAEMO_1)
      expect(h.librarySeason.Haemophiliac).toBe(2)
      expect(echoes("new sentence")).toBe(0)
      h.seasonSet = 3
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3 } })
      expect(h.library.Haemophiliac).toBe(HAEMO_3)
      expect(h.librarySeason.Haemophiliac).toBe(3)
      expect(h.libraryBefore.Haemophiliac.text).toBe(HAEMO_1)
      expect(h.libraryBefore.Haemophiliac.season).toBe(2)
      expect(echoes("new sentence")).toBe(1)
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3 } })
      expect(h.libraryBefore.Haemophiliac.text).toBe(HAEMO_1)
      expect(echoes("new sentence")).toBe(1)
      mock.echoed_lines = {}
      M.reportLibrary()
      expect(echoes("clotting no longer consumes willpower. (Season 3)")).toBe(1)
      expect(echoes("before (Season 2): " .. HAEMO_1)).toBe(1)
    end)
  end)

  it("a sentence cut by the capture replaces nothing, and the whole one replaces a cut one in silence", function()
    withLibrary(function(h)
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3:sub(1, 60) } })
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3 } })
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3:sub(1, 60) } })
      expect(h.library.Haemophiliac).toBe(HAEMO_3)
      expect(h.libraryBefore.Haemophiliac).toBeNil()
      expect(echoes("new sentence")).toBe(0)
    end)
  end)

  it("a row with no sentence never empties a known one, and a library from before this version has no season", function()
    withLibrary(function(h)
      h.library.Haemophiliac, h.librarySeason, h.libraryBefore = HAEMO_1, nil, nil
      M._recordAffixes({ { name = "Haemophiliac", description = "" }, { name = "Suppression" } })
      expect(h.library.Haemophiliac).toBe(HAEMO_1)
      expect(h.library.Suppression).toBe("")
      M._recordAffixes({ { name = "Haemophiliac", description = HAEMO_3 } })
      expect(h.library.Haemophiliac).toBe(HAEMO_3)
      expect(h.libraryBefore.Haemophiliac.season).toBeNil()
    end)
  end)
end)

describe("how many affixes a ripple has", function()
  it("one from 5, two from 10, three from 15; four, five and six from 100, 200 and 300", function()
    local got = {}
    for _, r in ipairs({ 4, 5, 9, 10, 14, 15, 99, 100, 199, 200, 299, 300 }) do got[#got + 1] = M.affixCountAt(r) end
    expect(table.concat(got, " ")).toBe("0 1 1 2 2 3 3 4 4 5 5 6")
    expect(M.affixCountAt(nil)).toBe(0)
  end)

  it("says once in a ripple that WADE STATUS shows another count", function()
    reset()
    local map, ripple = M.map, M.run.ripple
    M.map, M.run.ripple = { _ripple = 21 }, 21
    effectsBlock(ROWS)
    local whole = echoes("should have")
    effectsBlock({ ROWS[1], ROWS[2] })
    effectsBlock({ ROWS[1], ROWS[2] })
    local short = echoes("ripple 21 should have 3")
    M.map._ripple = 101
    effectsBlock(ROWS)
    local deep = echoes("ripple 101 should have 4")
    M.map._ripple = 21
    effectsBlock({ ROWS[1], ROWS[2] })
    M.affixReset()                                    -- another climb at the same ripple: said again
    effectsBlock({ ROWS[1], ROWS[2] })
    local again = echoes("ripple 21 should have 3")
    M.affixReset()
    M.onAffixesSeen({})                               -- no rows were read: that is no count
    local none = echoes("shows 0 ongoing")
    M.map, M.run.ripple = map, ripple
    expect(whole).toBe(0)
    expect(short).toBe(1)
    expect(deep).toBe(1)
    expect(again).toBe(3)
    expect(none).toBe(0)
  end)

  it("knows both spellings of Exsanguinate, and claims no response of ours", function()
    for _, name in ipairs({ "Exsanguinate", "Exsanguinated" }) do
      expect(M.AFFIX_REGISTRY[name].since).toBe(150)
      expect(M.AFFIX_REGISTRY[name].does).toBeNil()
    end
  end)
end)

describe("the run's affixes are read with telemetry OFF", function()
  it("the WADE STATUS rows land in the run set, and nothing is posted", function()
    reset()
    local posted = effectsBlock(ROWS)
    expect(M.runHasAffix("Ricketts")).toBeTrue()
    expect(M.runHasAffix("splinterbark")).toBeTrue()
    expect(M.runHasAffix("Suffering of Abbadon")).toBeTrue()
    expect(M.runHasAffix("Prey")).toBeFalse()
    expect(M.hasAffix("abbadon")).toBeTrue() -- the substring reader sees it too
    expect(posted).toBe(0)
  end)

  it("on a tracked run they join `mnem library` as well; with no run they join no old one (v4.7.568)", function()
    reset()
    local savedLib, savedActive = M.history.library, M.run.active
    M.history.library, M.run.active = {}, true
    local posted = effectsBlock(ROWS)
    local onRun, inLibrary = #M.history.affixes, next(M.history.library) ~= nil
    M.history.affixes, M.history.library, M.run.active = {}, {}, false
    effectsBlock(ROWS)
    local noRun = #M.history.affixes
    M.history.library, M.run.active = savedLib, savedActive
    expect(onRun).toBe(3)
    expect(inLibrary).toBeTrue()
    expect(noRun).toBe(0)
    expect(posted).toBe(0)
  end)

  it("outside the tower, with telemetry off, the block is not read", function()
    reset()
    ataxiaBasher.inMnemosyne = false
    effectsBlock(ROWS)
    expect(M.runHasAffix("Ricketts")).toBeFalse()
  end)

  it("a run reset forgets them", function()
    reset()
    effectsBlock(ROWS)
    M.affixReset()
    expect(M.runHasAffix("Ricketts")).toBeFalse()
  end)
end)

-- Run 265, 2026-12-03: ripple 16 had Endless Wrath, Last Word and Prey; ripple 17 had Meldscorned, Necromantic and Steel
-- Skin. "Prey: every denizen tracks a retreat" then refused each retreat and kite of ripple 17, and we died there twice.
describe("an affix ends with its ripple (v4.7.597)", function()
  local PREY = "All denizens are trackers and will chase should you flee."
  local function sent(cmd)
    local n = 0
    for _, c in ipairs(mock.sent_commands) do if c == cmd then n = n + 1 end end
    return n
  end
  -- "You wade N ripples deep": the real handler, with the parts that are not under test taken out.
  local function wade(n)
    local relatch, run, hist = M._relatchBoons, M.run.active, M.history.run
    M._relatchBoons, M.run.active = nil, true
    ataxiaBasher.inMnemosyne = true
    local ok, err = pcall(M.onRipple, n)
    M._relatchBoons, M.run.active, M.history.run = relatch, run, hist
    if not ok then error(err, 0) end
  end

  it("Prey of ripple 16 is gone at ripple 17, for both readers and the permanent afflictions", function()
    reset()
    wade(16)
    M.onAffixesSeen({ { name = "Prey", description = PREY }, { name = "Outcast", description = OUTCAST },
      { name = "Deathmarked", description = DEATHMARKED } })
    M.history.affixes = { { run = 900, name = "Prey", description = PREY } } -- the run's record keeps it
    expect(M.runHasAffix("Prey")).toBeTrue()
    expect(ataxia_permanentAff("disloyalty")).toBe("Outcast")
    wade(17)
    M.onAffixesSeen({ { name = "Steel Skin", description = "x" } })
    expect(M.runHasAffix("Prey")).toBeFalse()
    expect(M.hasAffix("prey")).toBeFalse()
    expect(M.runSpawnAffix()).toBeNil()
    expect(ataxia_permanentAff("disloyalty")).toBeNil()
    expect(M.runHasAffix("Steel Skin")).toBeTrue()
  end)

  it("a second WADE STATUS in the same ripple changes nothing", function()
    reset()
    wade(16)
    M.onAffixesSeen({ { name = "Prey", description = PREY } })
    M.onDelugeSeen()
    M.onSplinterbarkSeen()
    mock.sent_commands = {}
    wade(16)
    expect(M.runHasAffix("Prey")).toBeTrue()
    expect(mnemDeluge).toBeTrue()
    expect(M._treeCuringOff).toBeTrue()
    expect(sent("curing tree on")).toBe(0)
    wade(17)
  end)

  it("each flag of a status row goes off, and what it switched off in the game's curing comes back once", function()
    reset()
    wade(20)
    ataxia.settings.defences = { current = "tower", defup = { tower = { mindseye = true, moss = true } } }
    ataxiaTables.classDefences = { tattoos = { mindseye = true, moss = true, boar = true } }
    M.onHaemophiliacSeen(); M.onLastWordSeen(); M.onBravadoSeen(); M.onFamineSeen(); M.onDelugeSeen()
    M.onRimewroughtSeen(); M.onSplinterbarkSeen(); M.onDamageNulled("fire", 33)
    expect(mnemHaemophiliac and mnemLastWord and mnemBravado and mnemFamine and mnemDeluge and mnemRimewrought).toBeTrue()
    mock.sent_commands = {}
    wade(21)
    expect(mnemHaemophiliac or mnemLastWord or mnemBravado or mnemFamine or mnemDeluge or mnemRimewrought).toBeFalse()
    expect(M.damageNulled("fire")).toBeNil()
    expect(sent("curing tree on")).toBe(1)
    expect(sent("curing priority defence mindseye 25 moss 25")).toBe(1)
    mock.sent_commands = {}
    wade(22)
    expect(sent("curing tree on")).toBe(0)
  end)

  it("the underwater flag that the game's refusal sets (swarm S.onUnderwaterRefused) ends with the ripple, like Deluge's", function()
    reset()
    wade(30)
    mnemDeluge = true -- what "You cannot fly while under water." sets (009; its test is in test_swarm_tactics.lua)
    wade(30)
    expect(mnemDeluge).toBeTrue()
    wade(31)
    expect(mnemDeluge).toBeFalse()
  end)

  it("the same affix in a later ripple works again, and its line is said once for the run", function()
    reset()
    M.affixesOver(true)
    for _, n in ipairs({ 13, 14, 20 }) do
      wade(n)
      if n ~= 14 then M.onAffixesSeen({ { name = "Prey", description = PREY } }) end
    end
    expect(M.runHasAffix("Prey")).toBeTrue()
    expect(echoes("Affix <cyan>Prey<reset>: ")).toBe(1)
    M.affixesOver(true) -- a new run
    M.onAffixesSeen({ { name = "Prey", description = PREY } })
    expect(echoes("Affix <cyan>Prey<reset>: ")).toBe(2)
    M.affixesOver(true)
  end)
end)

describe("each new affix is announced once, with our response or none", function()
  it("a handled affix names what we do; an unhandled one says so with the game's sentence", function()
    reset()
    M.onAffixesSeen({ { name = "Splinterbark", description = "x" }, { name = "Impasse", description = IMPASSE } })
    expect(echoes("Splinterbark<reset>: curing tree off")).toBe(1)
    expect(echoes("Impasse<reset>: <red>no response in our code<reset> -- " .. IMPASSE)).toBe(1)
    M.onAffixesSeen({ { name = "Splinterbark", description = "x" }, { name = "Impasse", description = IMPASSE } })
    expect(echoes("Splinterbark<reset>:")).toBe(1)
    expect(echoes("Impasse<reset>:")).toBe(1)
  end)

  it("says nothing under mnem quiet", function()
    reset()
    ataxia.settings.reporting.quiet = true
    M.onAffixesSeen({ { name = "Impasse", description = IMPASSE } })
    expect(echoes("Impasse")).toBe(0)
  end)
end)

describe("an affix's permanent affliction is not a reason to cure", function()
  it("reads both afflictions of 'permanent X and permanent Y'", function()
    expect(table.concat(M._permanentAffsFrom(TENDERISED), ",")).toBe("tenderskin,sensitivity")
    expect(table.concat(M._permanentAffsFrom(OUTCAST), ",")).toBe("disloyalty")
  end)

  it("ataxia_permanentAff names the affix in the tower, and nil outside", function()
    reset()
    M.onAffixesSeen({ { name = "Tenderised Flesh", description = TENDERISED }, { name = "Outcast", description = OUTCAST } })
    expect(ataxia_permanentAff("tenderskin")).toBe("Tenderised Flesh")
    expect(ataxia_permanentAff("sensitivity")).toBe("Tenderised Flesh")
    expect(ataxia_permanentAff("disloyalty")).toBe("Outcast")
    expect(ataxia_permanentAff("paralysis")).toBeNil()
    ataxiaBasher.inMnemosyne = false
    expect(ataxia_permanentAff("tenderskin")).toBeNil()
  end)

  it("Bravado's 'perpetually reckless' makes recklessness permanent (2026-12-04, ripple 45)", function()
    expect(table.concat(M._permanentAffsFrom(BRAVADO), ",")).toBe("recklessness")
    -- Rimewrought (the same file, line 38) says "Perpetual" and names no affliction after it.
    expect(#M._permanentAffsFrom("Perpetual ice coats your body, rendering tattoos ineffective, and denizens cause additional freezing on their attacks.")).toBe(0)
    reset()
    M.onAffixesSeen({ { name = "Bravado", description = BRAVADO } })
    expect(ataxia_permanentAff("recklessness")).toBe("Bravado")
  end)

  -- 017 `wholeRipple` (2026-12-21): the affix's own name AND a phrase of its own sentence. The Season 3 texts are OURS, 2026-12-21.
  it("Apathetic, Rimewrought and Feeble Spirit keep their affliction for the ripple; no other name or text does", function()
    local APATHETIC = "You are plagued with indifference and your apathy reduces your critical hit damage by 33%."
    local rows = {
      { "Apathetic", "indifference", APATHETIC },
      { "Apathetic", "indifference", "You are plagued with indifference and your apathy reduces damage dealt by 20%." }, -- Season 2, library:7
      { "Rimewrought", "icefisted", "Perpetual ice coats your body, rendering tattoos ineffective, and denizens cause additional freezing on their attacks." },
      { "Feeble Spirit", "diminished", "You are permanently diminished and you take 40% more physical damage." },
    }
    for _, r in ipairs(rows) do
      reset()
      M.onAffixesSeen({ { name = r[1], description = r[3] } })
      expect(ataxia_permanentAff(r[2])).toBe(r[1])
      for _, aff in ipairs({ "hypochondria", "shadowmadness", "depression", "paralysis" }) do expect(ataxia_permanentAff(aff)).toBeNil() end
      reset() -- another affix with the same words, and this affix with other words
      M.onAffixesSeen({ { name = "Steel Skin", description = r[3] }, { name = r[1], description = "Something else." } })
      expect(ataxia_permanentAff(r[2])).toBeNil()
      expect(#M._permanentAffsFrom(r[3])).toBe(0) -- the reader of the boons did not change
    end
  end)

  it("an affix seen after the first read still counts (the cache follows the run set)", function()
    reset()
    expect(ataxia_permanentAff("disloyalty")).toBeNil()
    M.onAffixesSeen({ { name = "Outcast", description = OUTCAST } })
    expect(ataxia_permanentAff("disloyalty")).toBe("Outcast")
  end)
end)

describe("the spawn-on-kill hold", function()
  it("holds below 90% with Deathmarked, and names it", function()
    reset()
    M.onAffixesSeen({ { name = "Deathmarked", description = DEATHMARKED } })
    ataxia.vitals.hpp = 60
    local hold, name = M._spawnHold()
    expect(hold).toBeTrue()
    expect(name).toBe("Deathmarked")
    ataxia.vitals.hpp = 90
    expect((M._spawnHold())).toBeFalse()
  end)

  it("Suffering of Abbadon is a spawn affix too", function()
    reset()
    effectsBlock(ROWS)
    ataxia.vitals.hpp = 50
    local hold, name = M._spawnHold()
    expect(hold).toBeTrue()
    expect(name).toBe("Suffering of Abbadon")
  end)

  it("does not hold with no spawn affix, or outside the tower", function()
    reset()
    M.onAffixesSeen({ { name = "Impasse", description = IMPASSE } })
    ataxia.vitals.hpp = 10
    expect((M._spawnHold())).toBeFalse()
    M.onAffixesSeen({ { name = "Deathmarked", description = DEATHMARKED } })
    ataxiaBasher.inMnemosyne = false
    expect((M._spawnHold())).toBeFalse()
  end)
end)

-- ─── put the shared state back ──────────────────────────────────────────────

for name, rec in pairs(SAVED) do _G[name] = rec.v end
