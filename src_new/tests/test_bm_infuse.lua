--- test_bm_infuse.lua -- Blademaster infuse vs damage-suppression affixes (v4.7.186)
--
-- The tower can suppress a damage type for a whole ripple ("Null Magic: All magic damage you
-- deal is reduced by 33%."). Shindo INFUSE chooses which damage type our slashes deal, so
-- unlike most affixes this one can simply be stepped around.
--
-- The trap the mapping exists to avoid: VOID deals MAGIC and ICE deals COLD. A "Null Magic"
-- ripple must move us off VOID -- not off some element called "magic", which does not exist.

require("mock_mudlet")

target = 7
ataxia = { settings = { separator = ";" }, vitals = { rage = 0, class = 10 }, defences = {} }
ataxiaBasher = { shielded = false, rageraze = false,
                 battlerage = { Blademaster = { raze = "shin shatter 7" } } }
ataxiaTemp = {}
gmcp = { Room = { Info = { area = "", num = 5 } },
         Char = { Status = { class = "Blademaster", level = "80 " } } }
function ataxiaEcho() end
-- The Bard path runs the shared battlerage assembler, which reads a pile of login-time
-- globals we do not care about here. Stub it, exactly as test_basher_runewarden.lua does.
-- Declared AFTER the dofile below would be too late for load order, so it is re-asserted
-- there: an earlier test file dofile-ing 001_Bashing_Functions.lua replaces this stub with
-- the real function, and files share one Lua state.
function ataxiaBasher_assembleBattlerage() return "" end

-- Minimal mnemosyne surface: the picker asks by damage TYPE, never by affix name.
ataxia.mnemosyne = {
  damageNulled = function(t)
    local n = ataxiaTemp and ataxiaTemp.mnemNulled
    return n and t and n[t:lower()] or nil
  end,
}

local ok = pcall(dofile, "src_new/scripts/levi_ataxia/levi/ataxia/basher/002_Class_Bashing.lua")
if not ok then error("Failed to load class-bashing file") end
-- Re-assert after the load (see above): whichever test file ran first may have pulled in
-- the real assembler, and we want the stub for the Bard command-shape assertions.
function ataxiaBasher_assembleBattlerage() return "" end

local function nullify(...)
  ataxiaTemp.mnemNulled = {}
  for _, t in ipairs({...}) do ataxiaTemp.mnemNulled[t] = 33 end
end

local function reset()
  ataxiaTemp = {}
  ataxiaBasher.bmInfusePrefs = nil
end

describe("ataxiaBasher_bmInfuse -- stepping around a suppressed damage type", function()
  -- LIGHTNING leads as of v4.7.269. The old head was `fire`, chosen in v4.7.186 only so
  -- introducing this function changed nothing versus the hardcoded `infuse fire` it replaced --
  -- never a damage judgement, and the class's own PvP offense infuses lightning throughout.
  it("uses LIGHTNING on a clean ripple", function()
    reset()
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)

  it("ignores an affix that suppresses a type we were not using", function()
    reset(); nullify("magic")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)

  it("moves off LIGHTNING when electricity is the suppressed type", function()
    reset(); nullify("electricity")
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
  end)

  -- The old head is now the first FALLBACK, which is the other half of the reorder.
  it("falls back to FIRE, then ICE, as each is suppressed in turn", function()
    reset(); nullify("electricity")
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
    reset(); nullify("electricity", "fire")
    expect(ataxiaBasher_bmInfuse()).toBe("ice")
  end)

  it("knows VOID deals MAGIC -- the mapping that makes this non-obvious", function()
    reset(); nullify("fire", "electricity", "cold")
    -- Only void is left, and it must be found by its DAMAGE TYPE, not its name.
    expect(ataxiaBasher_bmInfuse()).toBe("void")
    reset(); nullify("fire", "electricity", "cold", "magic")
    -- All suppressed: fall back to the HEAD of the order, never nil.
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)

  it("knows ICE deals COLD", function()
    reset(); nullify("electricity", "fire")
    expect(ataxiaBasher_bmInfuse()).toBe("ice")
  end)

  it("accepts the wording synonyms, since only 'magic' has been seen live", function()
    for _, word in ipairs({"electricity", "electric", "lightning"}) do
      reset(); nullify(word)
      expect(ataxiaBasher_bmInfuse()).toBe("fire") -- lightning suppressed -> next in order
    end
    for _, word in ipairs({"cold", "ice", "frost"}) do
      reset(); nullify("electricity", "fire", word)
      expect(ataxiaBasher_bmInfuse()).toBe("void")
    end
    for _, word in ipairs({"magic", "void"}) do
      reset(); nullify("electricity", "fire", "cold", word)
      expect(ataxiaBasher_bmInfuse()).toBe("lightning") -- nothing left; falls back to the head
    end
  end)

  it("is case-insensitive about the captured type", function()
    reset(); nullify("ELECTRICITY")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning") -- table key is lower-cased by the parser
    reset()
    ataxiaTemp.mnemNulled = { electricity = 33 }
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
  end)

  it("honours a custom preference order", function()
    reset()
    ataxiaBasher.bmInfusePrefs = { "ice", "fire" }
    expect(ataxiaBasher_bmInfuse()).toBe("ice")
    nullify("cold")
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
  end)

  it("never returns nil -- an empty infuse would break the attack string", function()
    reset()
    -- A garbage prefs list is the ONLY path that reaches the literal last resort, and it now
    -- matches the head of BM_INFUSE_ORDER rather than contradicting it.
    ataxiaBasher.bmInfusePrefs = {}
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    ataxiaBasher.bmInfusePrefs = { "nonsense" }
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)

  it("survives the mnemosyne module being absent entirely (out of the tower)", function()
    reset()
    local saved = ataxia.mnemosyne
    ataxia.mnemosyne = nil
    -- Restored via pcall so a FAILING assertion cannot leak `ataxia.mnemosyne = nil` into every
    -- suite after this one -- which is exactly what happened while updating these expectations.
    local ok, err = pcall(function() expect(ataxiaBasher_bmInfuse()).toBe("lightning") end)
    ataxia.mnemosyne = saved
    if not ok then error(err, 0) end
  end)
end)


-- ---------------------------------------------------------------------------
-- The Bard twin: FLICK is psychic, PUNCTUATE is not, so a psychic-nulling
-- ripple should flip the same branch the manual toggle already used.
-- ---------------------------------------------------------------------------
-- The resistance database's first consumers (v4.7.306). The database lives in basher/001, so the
-- query is stubbed here exactly as the affix query is: the picker asks by damage TYPE.
describe("a mastery that we hold goes first (v4.7.857)", function()
  local M = ataxia.mnemosyne
  local function hold(...)
    local held = {}
    for _, n in ipairs({...}) do held[n] = true end
    M._heldBoons = function() return held end
    ataxiaBasher.inMnemosyne = true
  end
  local function done() M._heldBoons = nil; ataxiaBasher.inMnemosyne = nil; ataxiaBasher_targetWeakTo, ataxiaBasher_targetResists = nil, nil; reset() end

  it("Cold Mastery means ice, in the spelling of a claim typed by hand too; every mastery has its element", function()
    reset()
    for boon, element in pairs({ ["Cold Mastery"] = "ice", ["cold Mastery"] = "ice", ["Fire Mastery"] = "fire", ["Arcane Mastery"] = "void",
                                 ["Electric Mastery"] = "lightning", ["Physical Mastery"] = "lightning" }) do
      hold(boon); expect(ataxiaBasher_bmInfuse()).toBe(element)
    end
    hold("Cold Mastery", "Fire Mastery"); expect(ataxiaBasher_bmInfuse()).toBe("fire") -- two held: our usual order
    done()
  end)

  it("not into a suppressed or resisted type, below a known weakness, not over his own list, and only in the tower", function()
    reset(); hold("Cold Mastery"); nullify("cold")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    reset(); ataxiaBasher_targetResists = function(t) return t == "cold" end
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    ataxiaBasher_targetResists = nil; ataxiaBasher_targetWeakTo = function(t) return t == "fire" end
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
    ataxiaBasher_targetWeakTo = nil; ataxiaBasher.bmInfusePrefs = { "void" }
    expect(ataxiaBasher_bmInfuse()).toBe("void")
    ataxiaBasher.bmInfusePrefs = nil; ataxiaBasher.inMnemosyne = false
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    done()
  end)
end)

describe("the denizen resistance database routes the infuse element (v4.7.306)", function()
  local realResists, realWeak = ataxiaBasher_targetResists, ataxiaBasher_targetWeakTo
  local resists, weak = {}, {}
  local function fake()
    ataxiaBasher_targetResists = function(t) return resists[t] == true end
    ataxiaBasher_targetWeakTo = function(t) return weak[t] == true end
  end
  local function restore() ataxiaBasher_targetResists, ataxiaBasher_targetWeakTo = realResists, realWeak end

  it("skips an element the mob resists, exactly like an affix-suppressed one", function()
    reset(); fake(); resists, weak = { electricity = true }, {}
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
    restore()
  end)

  it("a known weakness outranks the preference order outright", function()
    reset(); fake(); resists, weak = {}, { cold = true }
    expect(ataxiaBasher_bmInfuse()).toBe("ice")
    restore()
  end)

  it("a weakness to a type the ripple suppresses is not taken", function()
    reset(); fake(); resists, weak = {}, { cold = true }
    nullify("cold")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    restore()
  end)

  it("everything resisted still infuses the first preference -- a resisted infuse beats none", function()
    reset(); fake(); resists, weak = { electricity = true, fire = true, cold = true, magic = true }, {}
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    restore()
  end)

  it("an unknown mob changes nothing", function()
    reset(); fake(); resists, weak = {}, {}
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
    restore()
  end)
end)

describe("the Bard punctuates a mob CONSIDER showed to resist psychic (v4.7.306)", function()
  local realResists = ataxiaBasher_targetResists
  it("flick by default; punctuate once the database says psychic is resisted", function()
    gmcp.Char.Status.class = "Bard"
    ataxiaTemp = {}
    ataxia.bardStuff = { bashPunctuate = false }
    bardWarmarch = false
    ataxiaBasher.shielded = false
    ataxiaBasher_targetResists = function(t) return t == "psychic" end
    local cmd = ataxiaBasher_bardBashing()
    expect(cmd:find("blade punctuate", 1, true) ~= nil).toBeTrue()
    expect(cmd:find("blade flick", 1, true)).toBe(nil)
    ataxiaBasher_targetResists = function() return false end
    expect(ataxiaBasher_bardBashing():find("blade flick", 1, true) ~= nil).toBeTrue()
    ataxiaBasher_targetResists = realResists
  end)
end)

describe("Bard flick vs punctuate under a psychic-nulling affix (v4.7.187)", function()
  local function bardAtk()
    gmcp.Char.Status.class = "Bard"
    ataxia.bardStuff = ataxia.bardStuff or {}
    return ataxiaBasher_bardBashing()
  end
  local function reset2()
    ataxiaTemp = {}
    ataxia.bardStuff = { bashPunctuate = false }
    bardWarmarch = false
    ataxiaBasher.shielded = false
  end

  it("flicks by default -- psychic is fine on a clean ripple", function()
    reset2()
    local cmd = bardAtk()
    expect(cmd:find("blade flick", 1, true) ~= nil).toBeTrue()
  end)

  it("switches to PUNCTUATE when psychic damage is suppressed", function()
    reset2(); nullify("psychic")
    local cmd = bardAtk()
    expect(cmd:find("blade punctuate", 1, true) ~= nil).toBeTrue()
    expect(cmd:find("blade flick", 1, true)).toBe(nil)
  end)

  it("overrides the Warmarch flick, whose whole value is +100% PSYCHIC", function()
    reset2(); bardWarmarch = true
    expect(bardAtk():find("blade flick", 1, true) ~= nil).toBeTrue()
    nullify("psychic")
    expect(bardAtk():find("blade punctuate", 1, true) ~= nil).toBeTrue()
    bardWarmarch = false
  end)

  it("ignores an affix suppressing some OTHER damage type", function()
    reset2(); nullify("magic", "fire")
    expect(bardAtk():find("blade flick", 1, true) ~= nil).toBeTrue()
  end)

  it("leaves the manual toggle authoritative", function()
    reset2(); ataxia.bardStuff.bashPunctuate = true
    expect(bardAtk():find("blade punctuate", 1, true) ~= nil).toBeTrue()
  end)
end)


describe("Divine Thunder Cataclysm -- the EQ room nuke that rides the swing (v4.7.190)", function()
  local shin = 100
  local function setup(n)
    ataxiaTemp = {}
    ataxiaBasher.shielded = false
    ataxiaBasher.thunderstormAt, ataxiaBasher.thunderstormReserve = nil, nil
    mnemDivineThunder = true
    shin = 100
    blademaster = { getShin = function() return shin end }
    ataxia.mnemosyne._denizenCount = function() return n end
  end

  it("does nothing without the boon", function()
    setup(5); mnemDivineThunder = false
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")
  end)

  it("needs THREE denizens -- higher than the balance-spending crowd swings", function()
    setup(2)
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")
    setup(3)
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("shin thunderstorm;")
  end)

  it("needs the 30 shin, and honours a reserve for infuse/augment", function()
    setup(4); shin = 29
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")
    setup(4); shin = 30
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("shin thunderstorm;")
    setup(4); shin = 30; ataxiaBasher.thunderstormReserve = 10
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")
  end)

  it("honours its 4s cooldown, and the fire line restamps it from the LANDED moment", function()
    setup(4)
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("shin thunderstorm;")
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")  -- still cooling
    -- Renamed to bmShinStormAt in v4.7.195: thunderstorm and blizzard cost the same 30
    -- shin and the same 4s of equilibrium, so ONE stamp covers the shared slot.
    ataxiaTemp.bmShinStormAt = (getEpoch() - 5)         -- window elapsed
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("shin thunderstorm;")
    ataxiaBasher_bmThunderstormConfirm()                -- trigger 054's strike line
    expect(ataxiaTemp.bmShinStormAt).toBe(getEpoch())
  end)

  it("yields on a shielded round", function()
    setup(5); ataxiaBasher.shielded = true
    expect(ataxiaBasher_bmThunderstorm(";")).toBe("")
  end)

  it("RIDES the swing rather than replacing it -- it is equilibrium, not balance", function()
    setup(4)
    gmcp.Char.Status.class = "Blademaster"
    local cmd = ataxiaBasher_blademasterBashing()
    expect(cmd:find("shin thunderstorm", 1, true) ~= nil).toBeTrue()
    expect(cmd:find("drawslash", 1, true) ~= nil).toBeTrue()   -- the balance swing survives
    expect(cmd:find("shin thunderstorm") < cmd:find("drawslash")).toBeTrue()
  end)
end)


describe("the affix sentence pattern tolerates wording variation (v4.7.191)", function()
  -- Mirrors trigger mnemosyne/053. Lua patterns cannot express the real PCRE regex, so this
  -- asserts the DECISION the captured type drives, using the types the live rows yield.
  it("STEEL SKIN suppresses physical -- and physical is not an infusable type", function()
    reset(); nullify("physical")
    -- None of electricity/fire/cold/magic is nulled, so the infuse pick is untouched.
    -- Physical is what BM's UNENCHANTED damage is, which is why it never appears in BM_INFUSE:
    -- an affix on it cannot be stepped around by choosing a different element.
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)

  it("physical alongside an infusable type still moves the infuse", function()
    reset(); nullify("physical", "electricity")
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
  end)

  it("records every member of the family independently", function()
    reset(); nullify("magic", "psychic", "physical")
    local M = ataxia.mnemosyne
    expect(M.damageNulled("magic")).toBe(33)
    expect(M.damageNulled("psychic")).toBe(33)
    expect(M.damageNulled("physical")).toBe(33)
    expect(M.damageNulled("fire")).toBe(nil)
  end)
end)


describe("the four affixes seen live, by name (v4.7.192)", function()
  -- Null Magic (magic) / Blank Mind (psychic) / Steel Skin (physical) / Iceproof (cold).
  -- Only two of the four touch an infusable damage type, and that asymmetry is the point.
  it("ICEPROOF moves the infuse off ICE -- the first affix that actually hits the picker", function()
    reset(); nullify("cold")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning") -- lightning still first and unaffected
    reset(); nullify("electricity", "cold")
    expect(ataxiaBasher_bmInfuse()).toBe("fire")
    reset(); nullify("electricity", "fire", "cold")
    expect(ataxiaBasher_bmInfuse()).toBe("void")     -- must not fall back to the nulled ice
  end)

  it("NULL MAGIC moves it off VOID, not off some element named magic", function()
    reset(); nullify("electricity", "fire", "cold", "magic")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning") -- everything nulled: falls back to the head
    reset(); nullify("electricity", "fire", "magic")
    expect(ataxiaBasher_bmInfuse()).toBe("ice")
  end)

  it("STEEL SKIN and BLANK MIND do not touch the infuse -- neither type is infusable", function()
    reset(); nullify("physical", "psychic")
    expect(ataxiaBasher_bmInfuse()).toBe("lightning")
  end)
end)

-- Restore shared state for whoever runs after us (files share one Lua state).
target = nil
ataxiaTemp = {}

-- SONGSTEP: the dance is chosen from the numbers since 2026-12-15; its tests are in
-- test_bard_songstep_2026_12_15.lua (the count and ripple rules that were tested here are gone).

mnemSongstep = false
ataxia.mnemosyne = nil

bardWarmarch = false
bardWarmarch = false
mnemDivineThunder = false
blademaster = nil
