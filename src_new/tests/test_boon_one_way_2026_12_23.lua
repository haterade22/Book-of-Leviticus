-- test_boon_one_way_2026_12_23.lua -- v4.7.837: a boon's conflict list works one way, and the Soul boons are weighed (mnemosyne/004, 014, 015).
--
-- OURS (kb/mechanics/mnemosyne-boons.md, "One-way conflicts"): with Self-Preservation held the game still offered Careless Whisperer, and took the
-- claim; Truther and Careless Whisperer name each other, and neither came after the other.
-- REAL code: mnemosyne/004, 007, 010, 011, 014, 015. One Lua state: every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
ataxia = { settings = {}, mnemosyne = {}, vitals = {}, afflictions = {} }
ataxiaBasher, ataxiaTemp = { inMnemosyne = true }, {}
ataxiaCape = nil
gmcp = { Char = { Status = { class = "Runewarden" }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } } }
getEpoch = function() return 5000 end
for _, f in ipairs({ "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
local CW, SP, TR = "Careless Whisperer", "Self-Preservation", "Truther"
local held = {}
M._heldBoons = function() return held end

local function usage(ripple, left, offers)
  ataxiaWades = { insights = function()
    return { boon_usage = { runewarden = { combo = { screens = 100, remaining = { [tostring(ripple)] = left }, offers = offers or {} } } } }
  end }
end
local function library()
  M.history = M.history or {}
  M.history.boonLibrary = {
    [CW] = { description = "You are immune to masochism, hallucinations, and paranoia.", category = "Utility", rarity = "rare",
             contemplatedAt = os.time(), conflictsWith = { SP, TR } },
    [SP] = { description = "You are immune to the masochism affliction.", category = "Utility", rarity = "common", contemplatedAt = os.time() },
    [TR] = { description = "You are immune to the paranoia and hallucinations afflictions.", category = "Utility", rarity = "common",
             contemplatedAt = os.time(), conflictsWith = { CW } },
    ["Steel Soul"] = { description = "Gain immunity to physical damage for 60 seconds at the start of each new ripple.", category = "Defence",
             rarity = "rare", unlocksFrom = { "Battle-Scarred", "Physical Mastery", SP }, contemplatedAt = os.time() },
  }
end
local function score(name, have, ripple)
  held = {}
  for _, n in ipairs(have or {}) do held[n] = true end
  M.run = { active = true, ripple = ripple or 10, pendingMonsters = {}, lastOffered = {} }
  return M.scoreBoon(name, M._advisorContext(), W)
end
local function part(r, text)
  for _, p in ipairs(r.parts) do if p.why:find(text, 1, true) then return p.pts end end
end

describe("a conflict list works one way (v4.7.837)", function()
  it("Self-Preservation held does not block Careless Whisperer; Truther held does", function()
    library(); usage(10, 20)
    expect(score(CW, { SP }).blocked).toBeNil()
    expect(score(CW, { TR }).blocked).toBe("conflicts with Truther")
  end)

  it("a part that is locked from one side keeps a lower chance, not none", function()
    library(); usage(10, 20, { [SP] = 2 })
    local function chance(have)
      for _, l in ipairs(score("Physical Mastery", have).primary) do
        local n = l:match("Steel Soul: needs .-about (%d+)%% to see it")
        if n then return tonumber(n) end
      end
    end
    local free, soft = chance({ "Battle-Scarred" }), chance({ "Battle-Scarred", CW })
    expect(free).toBe(33)                                          -- 1 - 0.98^20
    expect(soft).toBe(21)                                          -- the rate x 14/24.2
    M.history.boonLibrary[SP].conflictsWith = { CW }
    expect((table.concat(score("Physical Mastery", { "Battle-Scarred", CW }).primary, "|"):find("locked out by Careless Whisperer", 1, true)) ~= nil).toBeTrue()
  end)

  it("CONTEMPLATE's own line: red only for a held boon that rules this one out", function()
    library()
    local add, got = M._calloutAdd
    M._calloutAdd = function(_, text, hit) got = { text, hit } end
    held = { [SP] = true, [TR] = true }
    M.history.boonLibrary[SP].conflictsWith = { "Zed" }
    ataxiaTemp.boonFlight = { name = CW }
    M.onConflictsLine("Self-Preservation")
    local a = got
    M.onConflictsLine("Truther")
    local b = got
    ataxiaTemp.boonFlight, ataxiaTemp.contemplating = nil, "Dull"  -- typed by hand: the last name that we read ourselves is not the subject
    M.onConflictsLine("Truther")
    expect(got[2]).toBeTrue()
    expect(got[1]:find("<red>Truther", 1, true) ~= nil).toBeTrue()
    M._calloutAdd, ataxiaTemp.contemplating = add, nil
    expect(a[2]).toBeFalse()
    expect(b[2]).toBeTrue()
  end)

  it("Self-Preservation on the screen after Careless Whisperer is no dead pick: the game offers it, and took such claims", function()
    library(); usage(10, 20)
    expect(score(SP, { CW }).blocked).toBeNil()
    M.history.boonLibrary[SP].contemplatedAt = nil                 -- its own block not read: blocked as before
    expect(score(SP, { CW }).blocked).toBe("conflicts with Careless Whisperer")
  end)

  it("a block read before the season began says nothing: the pair counts both ways again", function()
    library(); usage(10, 20)
    local real = M._needsContemplate
    M._needsContemplate = function(rec) return rec.contemplatedAt == nil or rec.old == true end
    M.history.boonLibrary[SP].old = true
    local blocked = score(CW, { SP }).blocked
    local s = M._fmtConflicts({ SP }, { [SP] = true })
    M._needsContemplate = real
    expect(blocked).toBe("conflicts with Self-Preservation")
    expect(s:find("<red>Self-Preservation", 1, true) ~= nil).toBeTrue()
  end)

  it("a held boon whose list names another one only goes together with this one", function()
    library()
    M.history.boonLibrary[SP].conflictsWith = { "Zed" }
    expect(M._fmtConflicts({ SP }, { [SP] = true }, nil, CW):find("you can have both", 1, true) ~= nil).toBeTrue()
    expect(M._fmtConflicts({ CW }, { [CW] = true }, nil, TR):find("<red>Careless Whisperer", 1, true) ~= nil).toBeTrue()
  end)

  it("the seed does not give back a conflict that the game removed", function()
    library()
    M.history.boonLibrary[CW].conflictsWith = nil
    M._boonDbMerge({ [CW] = { conflictsWith = { TR } } })
    expect(M.history.boonLibrary[CW].conflictsWith).toBeNil()
    M.history.boonLibrary[CW].contemplatedAt = nil
    M._boonDbMerge({ [CW] = { conflictsWith = { TR } } })
    expect(M.history.boonLibrary[CW].conflictsWith[1]).toBe(TR)
  end)

  it("a re-read that never gets its turn still prints the summary", function()
    library()
    local summary, saved, timer = 0, M.offerSummary, tempTimer
    M.offerSummary = function() summary = summary + 1 end
    tempTimer = function(_, f) f() end
    M._capturing = "something else"
    M._boonFillNext({ CW }, 1, 0, { auto = true, offered = { { name = CW } }, meta = { [CW] = true } })
    M._capturing = nil
    M.offerSummary, tempTimer = saved, timer
    expect(summary).toBe(1)
  end)

  it("a boon whose own block was never read counts both ways", function()
    library(); usage(10, 20)
    M.history.boonLibrary[SP].contemplatedAt = nil
    expect(score(CW, { SP }).blocked).toBe("conflicts with Self-Preservation")
  end)

  it("what a pick locks out: its own list, and not the boon that only names it", function()
    library(); usage(10, 20)
    expect(table.concat(score(CW).conflicts, ",")).toBe("Self-Preservation,Truther")
    expect(#score(SP).conflicts).toBe(0)
  end)

  it("the screen says that you can have both, not a red conflict", function()
    library()
    local s = M._fmtConflicts({ SP, TR }, { [SP] = true, [TR] = true })
    expect(s:find("<gold>Self-Preservation<reset> (you have it already: you can have both)", 1, true) ~= nil).toBeTrue()
    expect(s:find("<red>Truther<reset> (you have it)", 1, true) ~= nil).toBeTrue()
  end)

  it("a combo goal is locked only by a boon that keeps its part off", function()
    library()
    local function lockedBy(have)
      for _, g in ipairs(M.comboGoals(have)) do if g.reward == "Steel Soul" then return g.lockedBy or "open" end end
    end
    local have = { ["Battle-Scarred"] = true, [CW] = true }
    expect(lockedBy(have)).toBe("open")                            -- one side names the other: it still came, 14 times
    M.history.boonLibrary[SP].conflictsWith = { CW }
    expect(lockedBy(have)).toBe(CW)                                -- both sides
    M.history.boonLibrary[CW].conflictsWith = nil
    expect(lockedBy(have)).toBe("open")
  end)

  it("Careless Whisperer first costs the chance of Steel Soul, and names the order", function()
    library(); usage(10, 20, { [SP] = 5 })
    local two = { "Battle-Scarred", "Physical Mastery" }
    local r = score(CW, two)
    local lost = part(r, "but it can lock out Self-Preservation, a part of Steel Soul")
    expect(lost ~= nil and lost < 0).toBeTrue()
    expect(lost >= -W.comboStep * 5).toBeTrue()
    expect(table.concat(r.effects, "|"):find("Self-Preservation first, and you can have both", 1, true) ~= nil).toBeTrue()
    usage(10, 20, { [SP] = 90, [two[1]] = 90, [two[2]] = 90 })
    expect(part(score(CW), "lock out")).toBeNil()                               -- no part held: nothing to lose yet
    expect(part(score(CW, { two[1], two[2], SP }), "lock out")).toBeNil()       -- the part is held already
    usage(10, 20)                                                                 -- never offered: no chance, no price
    local quiet = score(CW, two)
    expect(part(quiet, "lock out")).toBeNil()
    expect(table.concat(quiet.effects, "|"):find("Self-Preservation first, and you can have both", 1, true) ~= nil).toBeTrue() -- the order is said all the same
  end)

  it("an echo of a held boon changes no lock, so it costs nothing", function()
    library(); usage(10, 20, { [SP] = 5 })
    expect(part(score(CW, { "Battle-Scarred", "Physical Mastery" }), "lock out") ~= nil).toBeTrue()
    local r = score("(ECHO) " .. CW, { "Battle-Scarred", "Physical Mastery", CW })
    expect(r.echo).toBeTrue()
    expect(part(r, "lock out")).toBeNil()
    expect(table.concat(r.effects, "|"):find("off later screens", 1, true)).toBeNil()
  end)

  it("a combo that a held boon has ended already is no loss", function()
    library(); usage(10, 20, { [SP] = 5, ["Physical Mastery"] = 5 })
    M.history.boonLibrary["Physical Mastery"] = { description = "x", category = "Offence", rarity = "common", contemplatedAt = os.time(), conflictsWith = { "Zed" } }
    M.history.boonLibrary["Zed"] = { description = "y", category = "Offence", rarity = "common", contemplatedAt = os.time(), conflictsWith = { "Physical Mastery" } }
    expect(table.concat(score(CW, { "Battle-Scarred" }).effects, "|"):find("off later screens", 1, true) ~= nil).toBeTrue()
    expect(table.concat(score(CW, { "Battle-Scarred", "Zed" }).effects, "|"):find("off later screens", 1, true)).toBeNil()
  end)

  it("a boon of a conflict pair is read again after a day, also the one whose own list is empty; another boon is not", function()
    library()
    local asked
    local fill, busy = M._boonFillNext, M._fillBusy
    M._boonFillNext = function(todo) asked = table.concat(todo, ",") end
    M._fillBusy = function() return false end
    M._capturing = nil
    local two = os.time() - 2 * 86400
    M.history.boonLibrary["Plain"] = { description = "d" }
    for _, n in ipairs({ CW, SP, "Plain" }) do
      M.history.boonLibrary[n].contemplatedAt, M.history.boonLibrary[n].gameText = two, true
    end
    local start = M._needsContemplate(M.history.boonLibrary[SP])
    M._boonScreenContemplate({ { name = CW }, { name = SP }, { name = "Plain" } })
    local first = asked
    asked = nil
    M.history.boonLibrary[CW].contemplatedAt = os.time()
    M._boonScreenContemplate({ { name = CW } })
    M._boonFillNext, M._fillBusy = fill, busy
    expect(start).toBeFalse()
    expect(first).toBe(CW .. "," .. SP)
    expect(asked).toBeNil()
  end)
end)

describe("the Soul boons (v4.7.837)", function()
  it("Steel Soul's points fall with the depth, and have a cap", function()
    library(); usage(5, 30)
    expect(part(score("Steel Soul", {}, 5), "of the damage we take (physical")).toBe(W.survivalMost)
    usage(45, 10)
    local deep = part(score("Steel Soul", {}, 45), "of the damage we take (physical")
    -- ripples 45 to 50 at 7.4%, 51 to 54 at 0.2%, three points a percent
    expect(math.abs(deep - (6 * 7.4 + 4 * 0.2) / 10 * W.resistAllPerPct) < 1).toBeTrue() -- the score is in whole points
  end)

  it("every Soul's wording is known, and a type that hardly hits us gives little", function()
    library(); usage(5, 1)
    for name, kind in pairs({ ["Lightning Soul"] = "electric", ["Flame Soul"] = "fire", ["Frost Soul"] = "cold", ["Psychic Soul"] = "psychic",
                              ["Vapour Soul"] = "asphyxiation", ["Arcane Soul"] = "magic", ["Venom Soul"] = "poison" }) do
      local r = score(name, {}, 5)
      expect(table.concat(r.effects, "|"):find("no " .. kind .. " damage in the first 60 s", 1, true) ~= nil).toBeTrue()
      expect((part(r, "of the damage we take (" .. kind) or 0) < 10).toBeTrue() -- under half a point adds no part
    end
    expect(M.startDamageShare("sonic", { ripple = 5 })).toBeNil()
  end)

  it("without a count of the ripples left it takes this ripple", function()
    ataxiaWades = nil
    expect(M.startDamageShare("physical", { ripple = 35 })).toBe(21.2)
  end)
end)
end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
