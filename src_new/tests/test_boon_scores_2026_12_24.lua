-- test_boon_scores_2026_12_24.lua -- the points of the boon advisor against what our wades measured (mnemosyne/010, 011, 014, 024).
--
-- Until 2026-12-24 maximum health, a dodge and The Human Spirit had 0 points, a 60 s resistance counted for the whole ripple, two boons that our own
-- attack ends counted as a full defence, and Fae-Lapse paid its rarity twice in the bands. The maintainer's own order must stay through all of it.
-- REAL code: mnemosyne/004, 007, 010, 011, 014, 015, 024. Every global is restored at the end.
require("mock_mudlet")
local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()
ataxia = { settings = {}, mnemosyne = {}, vitals = {}, afflictions = {}, defences = {},
  armour = { classArmourType = { Serpent = "scalemail", Runewarden = "fullplate" } } }
ataxiaBasher, ataxiaTemp = { inMnemosyne = true }, {}
ataxiaCape = nil
gmcp = { Char = { Status = { class = "Serpent" }, Vitals = { hp = 7000, maxhp = 7500, mp = 6000, maxmp = 6500 } } }
getEpoch = function() return 5000 end
for _, f in ipairs({ "004_Parsers", "007_History", "010_Boon_Seed", "011_Bonuses", "014_Boon_Advisor", "015_Boon_Combos", "024_Boon_Use" }) do
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/" .. f .. ".lua")
end
local M = ataxia.mnemosyne
local W = M.BOON_WEIGHTS
local held, ins = {}, {}
M._heldBoons = function() return held end
ataxiaWades = { insights = function() return ins end }

local function left(n)
  local t = {}
  for i = 1, 80 do t[tostring(i)] = n end
  return { screens = 10, offers = {}, remaining = t }
end
-- Our own shares: a Serpent has 58 ripples of 2 wades, a Runewarden 69 of 3.
local function data()
  ins = { boon_usage = {
    Serpent = { combo = left(13), damage = { { from = 1, n = 78, w = 2, share = { Physical = .51, Fire = .06, Magical = .03 } },
                                             { from = 11, n = 58, w = 2, share = { Physical = .46, Fire = .07, Magical = .03 } } } },
    Runewarden = { combo = left(13), damage = { { from = 1, n = 69, w = 3, share = { Physical = .45, Magical = .03 } } } } } }
end
local function at(class, ripple, have)
  held = {}
  for _, n in ipairs(have or {}) do held[n] = true end
  gmcp.Char.Status.class = class or "Serpent"
  M.run = { active = true, ripple = ripple or 12, pendingMonsters = {}, lastOffered = {} }
  return M._advisorContext()
end
local function score(name, class, ripple, have, screen)
  local ctx = at(class, ripple, have)
  local r = M.scoreBoon(name, ctx, W, screen)
  return r, M.bandOf(r, ctx, W, nil)
end
local function part(r, text)
  for _, p in ipairs(r.parts) do if p.why:find(text, 1, true) then return p.pts, p.why end end
end
local function order(names, class, ripple, bands, have)
  local out, rows = {}, M.rankOffer(names, at(class, ripple, have), W, bands)
  for i, r in ipairs(rows) do out[i] = r.name end
  return table.concat(out, " > "), rows
end
local BOTH = { true, false }

describe("maximum health and constitution have their measured worth (2026-12-24)", function()
  it("Legacy of Estach +14.5%, Health Reserves +5.4%, by the damage that this takes off", function()
    data()
    expect(M.BOON_SEED["Legacy of Estach"].description).toBe("Your maximum health is increased by 20%") -- the live text, so that these tests judge it
    local pts, why = part(score("Legacy of Estach"), "maximum health")
    expect(pts).toBe(114)                                                     -- 1 - 1/1.145 = 12.7% less, 9 points a percent
    expect(why).toBe("+20% maximum health: measured (2 claims) 14.5% more")
    expect(part(score("Health Reserves"), "maximum health")).toBe(46)
    -- An echo adds one more step of 10%, also when the screen's text says the total.
    expect(part(score("(ECHO) Health Reserves", nil, nil, { "Health Reserves" }, "Your maximum health is increased by 20%."), "maximum health")).toBe(46)
  end)
  it("a text with a condition and a top pick get none of it, a new boon the smaller share", function()
    data()
    local lib = M.boonInfo
    M.boonInfo = function(n)
      if n == "Zed" then return { description = "Your maximum health is increased by 20% while in Air Lord Form.", rarity = "rare", category = "Defence" } end
      if n == "Zoe" then return { description = "Your maximum health and mana are increased by 10%.", rarity = "rare", category = "Defence" } end
      return lib(n)
    end
    local okRun, zed, zoe, demise = pcall(function()
      return part(score("Zed"), "maximum health"), (part(score("Zoe"), "maximum health")),
        (part(score("Death's Demise", nil, 3, nil, "Your maximum health is increased by 33%, but you can no longer benefit from the life-stealing effect of a death cape."), "maximum health:"))
    end)
    M.boonInfo = lib
    if not okRun then error(zed, 0) end
    expect(zed).toBeNil()
    expect(zoe).toBe(46)
    expect(demise).toBeNil()
  end)
  it("one point of constitution is 20, also in Providence, and nothing where the boon does not work", function()
    data()
    W.constitutionPerPoint = 5                                                -- what an old save merges over the table at login
    expect(part(score("Indomitable"), "+1 constitution")).toBe(20)
    W.constitutionPerPoint = nil
    expect(part(score("Strength of Lessers"), "+5 constitution")).toBe(100)
    expect(part(score("Strength of Lessers", "Blue Dragon"), "constitution")).toBeNil()
    -- An echo's text is the total of two points: the copy that we hold has the first one.
    expect(part(score("(ECHO) Indomitable", nil, nil, { "Indomitable" }), "constitution")).toBe(20)
    local p = score("Providence")
    expect(part(p, "+4 constitution")).toBe(80)
    expect(part(p, "+4 dexterity")).toBe(4 * W.mainStatPerPoint)
    expect(part(p, "+4 strength")).toBe(4 * W.statPerPoint)
    expect(part(p, "+4 intelligence")).toBe(4 * W.statPerPoint)
  end)
  it("a point that a boon takes stays at 5: a stat traded away ranks over a permanent affliction, in both orders", function()
    data()
    expect(part(score("Silvestri's Grace"), "costs 1 constitution")).toBe(-5)
    for _, class in ipairs({ "Serpent", "Blademaster" }) do
      for _, bad in ipairs({ "Corrupted Breath", "Corrupted Flesh" }) do
        for _, bands in ipairs(BOTH) do expect((order({ bad, "Silvestri's Grace" }, class, 22, bands))).toBe("Silvestri's Grace > " .. bad) end
      end
    end
  end)
  it("Excellence and Good Jera hold a point of constitution too, and Serpentine its dexterity", function()
    data()
    expect(part(score("Excellence"), "+1 constitution")).toBe(20)
    expect(part(score("Excellence"), "+1 dexterity")).toBe(W.mainStatPerPoint)
    expect(part(score("Good Jera", "Runewarden"), "+1 constitution")).toBe(20)
    expect(part(score("Serpentine"), "+1 dexterity")).toBe(W.mainStatPerPoint)
    expect((order({ "Indomitable", "Excellence" }, "Serpent", 12, true))).toBe("Excellence > Indomitable")
    expect(M._statFrom("You gain 4 bonus constitution and intelligence while in Air Elemental Form.")).toBeNil()
  end)
  it("the higher price does not buy a permanent affliction: Snowflake stays under Restoration", function()
    data()
    for _, bands in ipairs(BOTH) do expect((order({ "Snowflake", "Restoration" }, "Serpent", 12, bands))).toBe("Restoration > Snowflake") end
  end)
end)

describe("the maintainer's order stays (2026-12-24)", function()
  it("Negotiator stands above Legacy of Estach and Providence, in both orders, and they keep their own order", function()
    data()
    for _, class in ipairs({ "Serpent", "Runewarden" }) do
      for _, bands in ipairs(BOTH) do
        for _, n in ipairs({ 9, 13, 26 }) do
          ins.boon_usage[class].combo = left(n)
          local got, rows = order({ "Providence", "Legacy of Estach", "Negotiator" }, class, 12, bands)
          expect(got).toBe("Negotiator > Legacy of Estach > Providence")
          if n < 26 then -- with 26 ripples left Negotiator is worth more by itself
            local key = bands and "inner" or "score"
            expect(rows[1].holdWhy).toBe("kept just over Legacy of Estach: the LEVI team ranks this one first")
            expect(rows[2].holdWhy).toBeNil()
            expect(rows[1][key] - rows[2][key]).toBe(1)
          end
        end
      end
    end
    -- No fifth claim comes any more, or only one: one more boon for the pick that it costs is no gain.
    for _, n in ipairs({ 4, 6 }) do
      ins.boon_usage.Serpent.combo = left(n)
      for _, bands in ipairs(BOTH) do expect((order({ "Legacy of Estach", "Negotiator" }, "Serpent", 12, bands))).toBe("Legacy of Estach > Negotiator") end
    end
  end)
  it("a third boon between the two never wins by it", function()
    data()
    for _, class in ipairs({ "Serpent", "Runewarden" }) do
      for _, bands in ipairs(BOTH) do
        for _, n in ipairs({ 4.8, 9, 13 }) do
          ins.boon_usage[class].combo = left(n)
          local got = order({ "Unhurried", "Negotiator", "Legacy of Estach" }, class, 50, bands)
          expect(got:match("^[^>]+")).toBe(n < 9 and "Legacy of Estach " or "Negotiator ")
          expect(got:find("Legacy of Estach.*Unhurried") ~= nil).toBeTrue()
        end
      end
    end
    -- The same for each placed boon: Scrula over Strength of Lessers over what stood between them.
    local got = order({ "Strength of Lessers", "Legacy of the Scrula", "Earthen Will" }, "Serpent", 12, false)
    expect(got).toBe("Legacy of the Scrula > Strength of Lessers > Earthen Will")
    -- Two placed boons over one keep their own order; a boon of another band moves none of them.
    expect((order({ "Strength of Lessers", "Legacy of the Scrula", "Roll Hide" }, "Serpent", 12, false))).toBe("Roll Hide > Legacy of the Scrula > Strength of Lessers")
    local apart, rows = order({ "Legacy of Estach", "Rage-Fuelled" }, "Serpent", 12, true)
    expect(apart).toBe("Legacy of Estach > Rage-Fuelled")
    expect(rows[2].holdWhy).toBeNil()
  end)
  it("nothing that these corrections raised passes Roll Hide, Forgeweaver, Legacy of the Scrula or Rage-Fuelled", function()
    data()
    ins.armour = { Serpent = { { from = 1, n = 275, measured = true, rows = { { now = { ["physical cutting"] = .28 }, change = -.05 } } } } }
    for _, placed in ipairs({ "Roll Hide", "Forgeweaver", "Legacy of the Scrula", "Rage-Fuelled", "Inevitable End" }) do
      for _, raised in ipairs({ "Health Reserves", "Strength of Lessers", "Earthen Will", "Battle-Scarred", "Indomitable" }) do
        for _, bands in ipairs(BOTH) do expect((order({ raised, placed }, "Serpent", 12, bands))).toBe(placed .. " > " .. raised) end
      end
    end
    -- Without it on the screen the boon has its full worth, and says nothing about a hold.
    local _, rows = order({ "Strength of Lessers", "Restoration" }, "Serpent", 12, true)
    expect(rows[1].inner).toBe(100)
    expect(rows[1].holdWhy).toBeNil()
  end)
  it("a boon that stood above it before the correction still does", function()
    data()
    -- A Runewarden's physical share comes from 3 wades: nothing is raised, so Earthen Will keeps its place.
    expect((order({ "Earthen Will", "Legacy of the Scrula" }, "Runewarden", 12, true))).toBe("Earthen Will > Legacy of the Scrula")
  end)
  it("the trial's other order starts from the plain score, and changes no row of the screen", function()
    data()
    local names = { "Legacy of Estach", "Negotiator", "Restoration" }
    local _, rows = order(names, "Serpent", 12, false)
    local kept, parts, over = rows[2].score, #rows[2].parts, rows[1].score
    expect(over - kept).toBe(1)
    local pick, _, best = M.otherRecommend(rows, at("Serpent", 12), W, true)
    expect(pick).toBe("Negotiator")
    expect(best.holdWhy).toBe("kept just over Legacy of Estach: the LEVI team ranks this one first") -- of its own order
    expect(best.score).toBe(rows[1].scoreFree)
    expect(rows[1].score).toBe(over)
    expect(rows[2].name .. " " .. rows[2].score .. " " .. #rows[2].parts).toBe("Legacy of Estach " .. kept .. " " .. parts)
    -- Back again: the same order as the first time, not one more step down.
    local _, again = order(names, "Serpent", 12, true)
    expect(M.otherRecommend(again, at("Serpent", 12), W, false)).toBe("Negotiator")
    -- By score it stands under Roll Hide; by the bands it is the legendary one, with all its points and no word of a hold.
    local plain = score("Legacy of Estach").score
    local byScore, list = order({ "Legacy of Estach", "Roll Hide" }, "Serpent", 12, false)
    expect(byScore).toBe("Roll Hide > Legacy of Estach")
    local other, _, row = M.otherRecommend(list, at("Serpent", 12), W, true)
    expect(other).toBe("Legacy of Estach")
    expect(row.score).toBe(plain)
    expect(row.holdWhy).toBeNil()
  end)
  it("the screen names the boon that the placed one stands over", function()
    data()
    local out, was = {}, { cecho = cecho, echo = M.echo, badge = M.rarityBadge, on = M.bandRankOn }
    cecho = function(s) out[#out + 1] = s end
    M.echo, M.rarityBadge, M.bandRankOn = cecho, function(s) return "[" .. s .. "]" end, function() return true, "setting" end
    at("Serpent", 12)
    local okRun, e = pcall(M.offerSummary, { "Legacy of Estach", "Negotiator", "Restoration" }, { noRecord = true })
    cecho, M.echo, M.rarityBadge, M.bandRankOn = was.cecho, was.echo, was.badge, was.on
    if not okRun then error(e, 0) end
    local text = table.concat(out)
    expect(text:find("RECOMMEND<reset> <gold>Negotiator", 1, true) ~= nil).toBeTrue()
    expect(text:find("+20% maximum health", 1, true) ~= nil).toBeTrue()
    expect(text:find("kept just over Legacy of Estach: the LEVI team ranks this one first", 1, true) ~= nil).toBeTrue()
  end)
  it("a pair with a raised member stands under it too, its two rows together", function()
    data()
    ins.boon_usage.Serpent.combo = left(16)
    local lib = M.boonInfo
    M.boonInfo = function(n)
      if n == "Ward" then return { description = "You are immune to the sensitivity affliction.", rarity = "common", category = "Defence" } end
      return lib(n)
    end
    local okRun, on, off, rows = pcall(function()
      local a, r = order({ "Snowflake", "Ward", "Negotiator" }, "Serpent", 5, true)
      return a, (order({ "Snowflake", "Ward", "Negotiator" }, "Serpent", 5, false)), r
    end)
    M.boonInfo = lib
    if not okRun then error(on, 0) end
    expect(on).toBe("Negotiator > Ward > Snowflake")
    expect(off).toBe("Negotiator > Ward > Snowflake")
    expect(rows[2].pairInner).toBe(rows[3].pairInner)
  end)
  -- No pair of the seed has a placed boon or The Human Spirit in it today (15 pairs), so each of them gets a text that makes one.
  local function pairOf(first, offers, bands)
    data()
    local lib = M.boonInfo
    M.boonInfo = function(n)
      local i = lib(n)
      if n ~= first then return i end
      local c = {}
      for k, v in pairs(i) do c[k] = v end
      c.description = i.description .. " You are immune to the sensitivity affliction."
      return c
    end
    local okRun, got, rows = pcall(order, offers, "Serpent", 5, bands)
    M.boonInfo = lib
    if not okRun then error(got, 0) end
    return got, rows
  end
  local function together(rows)
    for i = 1, 2 do
      expect(rows[i].pairOrder).toBe(i)
      expect(rows[i].holdWhy).toBeNil()
    end
    expect(rows[1].pairInner or rows[1].score).toBe(rows[2].pairInner or rows[2].score)
  end
  it("a placed boon that is one of a pair is not lifted alone", function()
    for _, bands in ipairs(BOTH) do
      local got, rows = pairOf("Roll Hide", { "Legacy of Estach", "Roll Hide", "Snowflake" }, bands)
      expect(got).toBe("Roll Hide > Snowflake > Legacy of Estach")
      together(rows)
    end
  end)
  it("The Human Spirit in a pair is not pushed down alone", function()
    for _, bands in ipairs(BOTH) do
      local got, rows = pairOf("The Human Spirit", { "Battle-Scarred", "The Human Spirit", "Snowflake" }, bands)
      expect(got).toBe("The Human Spirit > Snowflake > Battle-Scarred")            -- Snowflake alone on top would cost us the sensitivity
      together(rows)
    end
  end)
  it("Homebound for a Runewarden stands one point under Legacy of the Scrula, while the ride is on", function()
    data()
    local r, scrula = score("Homebound", "Runewarden"), score("Legacy of the Scrula", "Runewarden")
    expect(scrula.score - r.score).toBe(1)
    for _, bands in ipairs(BOTH) do expect((order({ "Homebound", "Legacy of the Scrula" }, "Runewarden", 12, bands))).toBe("Legacy of the Scrula > Homebound") end
    expect((order({ "Homebound", "Health Reserves" }, "Runewarden", 12, true))).toBe("Homebound > Health Reserves")
    expect(part(score("Homebound", "Serpent"), "ride home")).toBeNil()
    expect(part(score("Homebound", "Runewarden", 12, { "Homebound" }), "ride home")).toBeNil()
    for _, off in ipairs({ false, "sketch" }) do
      ataxia.settings.homeboundReturn = off
      local without = part(score("Homebound", "Runewarden"), "ride home")
      ataxia.settings.homeboundReturn = nil
      expect(without).toBeNil()
    end
  end)
end)

describe("a class's own shares of damage count from 30 ripples on (2026-12-24)", function()
  it("a Serpent with 2 wades: 15% physical for magical beats 25% magical for physical, and the screen says 2 wades", function()
    data()
    expect((order({ "Arcane Will", "Earthen Will" }, "Serpent", 12, true))).toBe("Earthen Will > Arcane Will")
    local r = score("Battle-Scarred")
    local pts, why = part(r, "+10% Physical resistance")
    expect(pts).toBe(41)                                                      -- 10 x (46% / a third) x 3
    expect(why).toBe("+10% Physical resistance, 46% of our damage, our no. 1 type, 2 wades")
    expect(table.concat(r.rates, "|"):find("physical: 46% of damage taken (58 ripples from ripple 11, 2 wades)", 1, true) ~= nil).toBeTrue()
  end)
  it("29 ripples are too few, a class with no row stays flat, and a row of 3 wades comes before a deeper one of 2", function()
    data()
    ins.boon_usage.Serpent.damage = { { from = 1, n = 29, w = 2, share = { Physical = .5 } } }
    expect(part(score("Battle-Scarred"), "+10% Physical resistance")).toBe(10)
    expect(part(score("Battle-Scarred", "Magi"), "+10% Physical resistance")).toBe(10)
    ins.boon_usage.Serpent.damage = { { from = 1, n = 90, w = 3, share = { Physical = .2, Fire = .8 } }, { from = 11, n = 40, w = 2, share = { Physical = .6 } } }
    expect(part(score("Battle-Scarred"), "20% of our damage") ~= nil).toBeTrue()
  end)
end)

describe("the last part of a combo carries the correction of its reward (2026-12-24)", function()
  it("Pavonian completes Astronomical: the reward's health does not lift it over a placed boon", function()
    data()
    local two, lib, was = { "Symbol of the Moon", "Symbol of the Sun" }, M.boonInfo, W.strongPick
    M.boonInfo = function(n) -- the live library's text: the seed has none
      if n == "Astronomical" then return { description = "Your maximum health and mana are increased by 10%.", rarity = "rare", category = "Defence" } end
      return lib(n)
    end
    local okRun, last, first, free, low = pcall(function()
      local function both()
        local t = {}
        for i, bands in ipairs(BOTH) do t[i] = (order({ "Legacy of the Scrula", "Pavonian" }, "Serpent", 12, bands, two)) end
        return table.concat(t, " | ")
      end
      local a, b, c = score("Pavonian", nil, nil, two).raised, score("Pavonian").raised or 0, both()
      W.strongPick = was + 50 -- now only the reward's health would lift it
      return a, b, c, both()
    end)
    M.boonInfo, W.strongPick = lib, was
    if not okRun then error(last, 0) end
    expect(math.floor(last + 0.5)).toBe(46)
    expect(first).toBe(0)
    expect(free).toBe("Pavonian > Legacy of the Scrula | Pavonian > Legacy of the Scrula") -- it stands there without these points too
    expect(low).toBe("Legacy of the Scrula > Pavonian | Legacy of the Scrula > Pavonian")
  end)
end)

describe("a dodge, a heal and 60 seconds count for what they do (2026-12-24)", function()
  it("a dodge counts by the attacks that it stopped, for the class that has the defence", function()
    data()
    local pts, why = part(score("Serpent's Grace"), "of the attacks")
    expect(pts).toBe(69)                                                      -- 233 of 3,021 = 7.7%, 9 points a percent
    expect(why).toBe("dodges 7.7% of the attacks (233 of 3021, one Bard wade)")
    expect(part(score("Flow State", "Bard"), "of the attacks")).toBe(69)
    expect(part(score("Serpent's Grace", "Runewarden"), "of the attacks")).toBeNil()
    expect(part(score("Serpent's Grace", nil, nil, { "Serpent's Grace" }), "of the attacks")).toBeNil()
    -- Our own count takes its place at 30 ripples, not before.
    ins.boon_usage.Serpent.dodge = { n = 29, dodges = 50, against = 1000 }
    expect(part(score("Serpent's Grace"), "of the attacks")).toBe(69)
    ins.boon_usage.Serpent.dodge.n = 30
    expect(part(score("Serpent's Grace"), "of the attacks")).toBe(45)
  end)
  it("The Human Spirit: its measured heal on the screen, few points, never above a physical resistance", function()
    data()
    local r = score("The Human Spirit")
    expect(part(r, "heals 16 to 31% of the damage we take")).toBe(18)
    expect(table.concat(r.effects, "|"):find("heals 16 to 31%", 1, true) ~= nil).toBeTrue()
    for _, class in ipairs({ "Serpent", "Runewarden", "Magi" }) do
      for _, name in ipairs({ "Battle-Scarred", "Earthen Will" }) do
        for _, bands in ipairs(BOTH) do expect((order({ "The Human Spirit", name }, class, 12, bands))).toBe(name .. " > The Human Spirit") end
      end
    end
  end)
  it("Furious Speed: 20% for the first 60 s of a ripple counts by the damage of those 60 s", function()
    data()
    local early, why = part(score("Furious Speed", nil, 1), "resistance to all damage")
    expect(why).toBe("+20% resistance to all damage for 60 s: 38% of our damage comes then")
    expect(early).toBe(68)
    ins.boon_usage.Serpent.combo = nil                                        -- the depth alone
    expect(part(score("Furious Speed", nil, 55), "resistance to all damage")).toBe(21)
    expect(part(score("Furious Speed"), "+30% damage in the first 60 s")).toBe(9)
    expect(part(score("Ogre's Defence"), "resistance to all damage")).toBe(90) -- all the time: as before
    -- a second copy adds 30% damage and no resistance: its text says the new sum
    local again = score("(ECHO) Furious Speed", nil, 20, { "Furious Speed" })
    expect(part(again, "resistance to all damage")).toBe(nil)
    expect(part(again, "+30% damage in the first 60 s")).toBe(9)
    expect(again.score < score("Mana Powered", nil, 20, { "Furious Speed" }).score).toBeTrue()
  end)
end)

-- The review of v4.7.846. Echo of Nemuritoaure holds us still for 7 s below 35% health, where our escape acts, and autopick takes the first of a screen.
describe("a boon that costs us something does not come first (2026-12-24)", function()
  it("Echo of Nemuritoaure stands at its flat weight for each class, however much physical damage we take", function()
    data()
    ins.boon_usage.Bard = { combo = left(13), damage = { { from = 1, n = 52, w = 1, share = { Physical = .57, Magical = .1 } } } }
    for _, class in ipairs({ "Serpent", "Bard", "Runewarden", "Magi" }) do
      for _, ripple in ipairs({ 9, 25, 33 }) do
        expect(score("Echo of Nemuritoaure", class, ripple).score).toBe(score("Echo of Nemuritoaure", "Magi", 9).score)
        for _, bands in ipairs(BOTH) do
          expect((order({ "Echo of Nemuritoaure", "Coarse Flesh", "Paean", "Restoration" }, class, ripple, bands)):find("^Echo")).toBeNil()
        end
      end
    end
    expect(part(score("Echo of Nemuritoaure"), "+25% Physical resistance") > 100).toBeTrue() -- the line on the screen stays
  end)
  it("The Human Spirit is not kept under it, and stands under a tumble that goes at once", function()
    data()
    for _, class in ipairs({ "Magi", "Serpent", "Runewarden" }) do
      for _, bands in ipairs(BOTH) do
        expect((order({ "The Human Spirit", "Echo of Nemuritoaure", "Restoration" }, class, 12, bands)):match("^[^>]+")).toBe("The Human Spirit ")
      end
    end
    -- Another band: no hold.
    local _, rows = order({ "The Human Spirit", "Echo of Nemuritoaure" }, "Magi", 12, true)
    expect(rows[1].holdWhy).toBeNil()
    for _, class in ipairs({ "Serpent", "Runewarden", "Bard" }) do -- a Bard's tumble has no number of ours
      for _, bands in ipairs(BOTH) do expect((order({ "The Human Spirit", "Acrobat" }, class, 11, bands))).toBe("Acrobat > The Human Spirit") end
    end
  end)
  it("a transfix stands under each boon that costs nothing, also in the score order (autopick took it over Fae-Lapse)", function()
    data()
    local lib = M.boonInfo
    M.boonInfo = function(n) -- the categories of the live library: 25 points against 17
      local seed = M.BOON_SEED[n]
      if not seed then return lib(n) end
      return { description = seed.description, rarity = seed.rarity, category = n == "Echo of Nemuritoaure" and "Defence" or "Utility" }
    end
    expect(score("Echo of Nemuritoaure").score > score("Timeless Speed").score).toBeTrue()
    for _, class in ipairs({ "Serpent", "Runewarden", "Bard" }) do
      for _, other in ipairs({ "Fae-Lapse", "Timeless Speed", "Unhurried" }) do
        for _, bands in ipairs(BOTH) do expect((order({ "Echo of Nemuritoaure", other }, class, 12, bands))).toBe(other .. " > Echo of Nemuritoaure") end
      end
    end
    M.boonInfo = lib
  end)
  it("Stoneform, Violent Impulse and Sohtanate's Suffering are no boons that take more than they give", function()
    data()
    local lib, rates = M.boonInfo, ataxiaWades.affRate
    local texts = {
      ["Stoneform"] = { description = "Gain 10% cutting resistance and the stonefist defence, but you lose 5% blunt resistance.", rarity = "common", category = "Defence" },
      ["Violent Impulse"] = { description = "Gain 30% bonus damage, but you take 10% additional physical damage.", rarity = "uncommon", category = "Offence" },
      ["Sohtanate's Suffering"] = { description = M.BOON_SEED["Sohtanate's Suffering"].description, rarity = "uncommon", category = "Defence" } }
    M.boonInfo = function(n) return texts[n] or lib(n) end
    ataxiaWades.affRate = function(aff) if aff == "stupidity" then return "x", 0.47, 200, 10, 0.47 end end
    local focus = {}
    ataxiaWades.focusRate = function(class) if focus[class] then return 7.1, 200, 10 end return 11.3, 99, 2 end
    local okRun, e = pcall(function()
      for _, class in ipairs({ "Serpent", "Bard", "Magi" }) do
        expect((select(2, score("Stoneform", class, 16)))).toBe(3)
        expect((select(2, score("Violent Impulse", class, 16)))).toBe(1)
        local r, band = score("Sohtanate's Suffering", class, 12)
        expect(part(r, "stupidity is muddled further")).toBeNil() -- no FOCUS rate of this class: no gain, no price
        expect(band).toBe(3)
      end
      focus.serpent = true
      expect(part(score("Sohtanate's Suffering"), "stupidity is muddled further") < 0).toBeTrue()
      local r = score("(ECHO) Sohtanate's Suffering", nil, nil, { "Sohtanate's Suffering" })
      expect(part(r, "stupidity is muddled further")).toBeNil()
    end)
    M.boonInfo, ataxiaWades.affRate, ataxiaWades.focusRate = lib, rates, nil
    if not okRun then error(e, 0) end
  end)
  it("a defence that takes more than it gives is costly, and a reroll is advised", function()
    data()
    local lib = M.boonInfo
    M.boonInfo = function(n) -- the live library's text: the seed has none
      if n == "Arcane Will" then return { description = "Gain 25% magical resistance, but lose 10% physical resistance.", rarity = "uncommon", category = "Defence" } end
      return lib(n)
    end
    local okRun, e = pcall(function()
      local r, band = score("Arcane Will", "Runewarden", 16)
      expect(part(r, "-10% Physical weakness") < 0).toBeTrue()
      expect(band).toBe(0.5)
      for _, other in ipairs({ "Crystal Blue Protection", "Restoration", "Hidden Gem" }) do
        expect((order({ "Arcane Will", other }, "Runewarden", 16, true))).toBe(other .. " > Arcane Will")
      end
      local _, rows = order({ "Arcane Will" }, "Runewarden", 16, true)
      expect((M.rerollAdvice(rows[1], false, 2, false, W))).toBeTrue()
      -- For a class that takes more magical damage than physical it is a defence.
      ins.boon_usage.Runewarden.damage[1].share = { Physical = .1, Magical = .5 }
      expect((select(2, score("Arcane Will", "Runewarden", 16)))).toBe(3)
    end)
    M.boonInfo = lib
    if not okRun then error(e, 0) end
  end)
  it("a boon of little use that costs nothing stands over a permanent affliction, in both orders", function()
    data()
    for _, bad in ipairs({ "Corrupted Mind", "Corrupted Cold", "Corrupted Breath" }) do
      for _, bands in ipairs(BOTH) do
        expect((order({ bad, "Crystal Blue Protection" }, "Magi", 16, bands))).toBe("Crystal Blue Protection > " .. bad)
        expect((order({ bad, "Icosse's Favour" }, "Magi", 16, bands))).toBe("Icosse's Favour > " .. bad)
      end
    end
  end)
end)

describe("boons that our own attack ends (2026-12-24)", function()
  it("Icosse's Favour is worth nothing, in the lowest usable band, and its points are taken back once", function()
    data()
    local r, band = score("Icosse's Favour")
    expect(r.score).toBe(0)
    expect(band).toBe(0.5)
    expect(part(r, "little use: our first attack ends the reflections (16 of 16 ripples)")).toBe(-5)
    expect(r.noUse).toBe("no automatic use yet: hold the first attack for 8 blows: it costs more than it saves")
    for _, bands in ipairs(BOTH) do expect((order({ "Icosse's Favour", "Hyperfixate" }, "Serpent", 12, bands))).toBe("Hyperfixate > Icosse's Favour") end
    -- The game writes another text: then we do not know, and it is a plain boon again.
    expect((score("Icosse's Favour", nil, nil, nil, "Your armour is 8% stronger.")).littleUse).toBeNil()
  end)
  it("Mind Palace is worth nothing: our first attack ends the curseward", function()
    data()
    local r, band = score("Mind Palace")
    expect(r.score).toBe(0)
    expect(band).toBe(0.5)
    expect(part(r, "little use: our first attack ends the curseward (54 of 54)") < 0).toBe(true)
    for _, bands in ipairs(BOTH) do expect((order({ "Mind Palace", "Hyperfixate" }, "Serpent", 12, bands))).toBe("Hyperfixate > Mind Palace") end
  end)
  it("Crystal Blue Protection: only the combo's points as a step to Mirror Calm, all of them when it completes it", function()
    data()
    local r, band = score("Crystal Blue Protection")
    expect(band).toBe(0.5)
    expect(r.score).toBe(part(r, "toward Mirror Calm"))
    expect(r.primary[1]).toBe("little use: our next attack ends the barrier in under 0.5 s (154 of 154)")
    local two, twoBand = score("Crystal Blue Protection", nil, nil, { "Ashaxei's Mirror" })
    expect(twoBand).toBe(0.5)
    expect(two.score).toBe(part(two, "toward Mirror Calm"))
    local full, fullBand = score("Crystal Blue Protection", nil, nil, { "Ashaxei's Mirror", "Shattered Glass" })
    expect(fullBand >= 3).toBeTrue()
    expect(part(full, "little use")).toBeNil()
    expect(full.score > 30 + W.comboCompletes).toBeTrue()
  end)
end)

describe("Fae-Lapse in the legendary band (2026-12-24)", function()
  it("its inner points are its denial, not its denial less the rarity that the band left out", function()
    data()
    ins.boon_usage.Serpent.denial = { held_n = 9, held_procs = 9, held_hits = 180, held_atk = 90 }
    local lib = M.boonInfo
    M.boonInfo = function(n) local t = {}; for k, v in pairs(lib(n) or {}) do t[k] = v end; if n == "Fae-Lapse" then t.rarity = "legendary" end; return t end
    local okRun, r, band, inner = pcall(function()
      local ctx = at("Serpent", 12)
      local row = M.scoreBoon("Fae-Lapse", ctx, W)
      return row, M.bandOf(row, ctx, W, nil)
    end)
    M.boonInfo = lib
    if not okRun then error(r, 0) end
    expect(band).toBe(4)
    expect(part(r, "hits denied")).toBe(27)                                   -- 9 of 180 x 0.6 = 3%, 9 points a percent
    expect(inner).toBe(27)                                                    -- until then -13: the +40 left out and the -40 counted
  end)
end)

-- A Monk's boons (board q34): 25% more on his whole combo scored like nothing at all, and the Way of the other school as well.
describe("the two Ways and Kai Unleashed for a Monk", function()
  local EMPTY, LONG = "Way of The Empty Hand", "Way of The Long Staff"
  it("the Way of his own school is worth the boons of a class's core, the other one less than nothing", function()
    data()
    local was = ataxiaBasher_monkSchool
    ataxiaBasher_monkSchool = function() return "tekura" end
    local own, other = part(score(EMPTY, "Monk"), "whole combo"), part(score(LONG, "Monk"), "you are Tekura")
    expect(own).toBe(W.classSynergy.strong); expect(other).toBe(W.classSynergy.bad)
    expect(score(EMPTY, "Monk").score > score(LONG, "Monk").score).toBeTrue()
    ataxiaBasher_monkSchool = function() return "shikudo" end
    expect(part(score(EMPTY, "Monk"), "you are Shikudo")).toBe(W.classSynergy.bad)
    expect(part(score(LONG, "Monk"), "whole combo")).toBe(W.classSynergy.strong)
    ataxiaBasher_monkSchool = function() return nil end
    expect(part(score(LONG, "Monk"), "for a Monk of Shikudo only")).toBe(W.classSynergy.some)
    ataxiaBasher_monkSchool = was
  end)
  it("another class that is asked about, and a class that is no Monk", function()
    data(); at("Serpent")
    local was = ataxiaBasher_monkSchool
    ataxiaBasher_monkSchool = function() return "shikudo" end   -- left over from the class before
    expect(M.classSynergyFor(EMPTY, "monk")[1]).toBe("some")
    ataxiaBasher_monkSchool = was
    expect(M.classSynergyFor(EMPTY, "Serpent")).toBeNil()
    expect(part(score(EMPTY, "Serpent"), "combo")).toBeNil()
  end)
  it("Kai Unleashed: the basher sends the choke by itself", function()
    data()
    expect(part(score("Kai Unleashed", "Monk"), "Kai choke hits every denizen")).toBe(W.classSynergy.strong)
  end)
end)

-- v4.7.860: the seed had no category for the Magi's own boons, so a heal counted 10 and not the 30 of a Defence. The categories are the game's, as
-- our recorded library has them.
describe("a Magi's own boons have the game's category (v4.7.860)", function()
  it("Hot Springs stands over an Evocation, whatever third boon is offered, in both orders", function()
    data(); ins.boon_usage.Magi = ins.boon_usage.Serpent
    expect(M.BOON_SEED["Hot Springs"].category).toBe("Defence")
    for _, n in ipairs({ "Aspect of Kkractle", "Boon of the Lord Dragon", "Gift of the Child Sorceress", "Master of Four", "Pure Mana", "Wild Magic", "Winter's Heart" }) do
      expect(M.BOON_SEED[n].category).toBe("Offence")
    end
    for _, third in ipairs({ "Acrobat", "Battle-Scarred", "Earthen Will", "Physical Mastery" }) do
      for _, evo in ipairs({ "Evocation of Fire", "Evocation of Water" }) do
        for _, bands in ipairs(BOTH) do
          local got = order({ evo, third, "Hot Springs" }, "Magi", 12, bands)
          expect(got:find("Hot Springs", 1, true) < got:find(evo, 1, true)).toBeTrue()
        end
      end
    end
  end)
end)

end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
