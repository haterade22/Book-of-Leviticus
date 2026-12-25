-- test_denizen_blows.lua -- what a denizen does to us (basher/020 data, basher/021 ataxiaMobs).
--
-- Loads the REAL generated table and the REAL logic. The numbers that a test needs come from the table itself (it changes at each
-- export), or from a small table that the test puts in. Every global this file replaces is restored at the end.

require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/basher/"
local said, timers, handlers = {}, {}, {}
leviEcho = function(tag, text) said[#said + 1] = "[" .. tostring(tag) .. "] " .. tostring(text):gsub("<[%w_]+>", "") end
tempTimer = function(_, fn) timers[#timers + 1] = fn; return #timers end
registerAnonymousEventHandler = function(ev, fn) handlers[#handlers + 1] = { ev = ev, fn = fn }; return #handlers end
killAnonymousEventHandler = function(id) if handlers[id] then handlers[id].ev = "" end end
ataxia_saveSettings = function() end
ataxiaBasher_isOwnDenizen = function(name) return name:find("falcon") ~= nil end

ataxiaMobs = nil
ataxiaTemp = {}
ataxiaBasher = { inMnemosyne = true }
ataxia = { vitals = { maxhp = 12000 }, denizensHere = {}, mnemosyne = { run = { ripple = 36 } } }
gmcp = { Char = { Items = {} } }
dofile(DIR .. "020_Denizen_Blows_Data.lua")
dofile(DIR .. "021_Denizen_Blows.lua")
local B = ataxiaMobs
local realData, realEffects, realRhythm = B.data, B.effects, B.RHYTHM

local function reset(ripple)
  said, timers = {}, {}
  ataxiaTemp.mobBlows, ataxiaTemp.mnemAffixes = nil, nil
  ataxiaBasher.inMnemosyne, ataxiaBasher.mobWarn = true, nil
  ataxia.vitals.maxhp, ataxia.denizensHere = 12000, {}
  ataxia.mnemosyne.run.ripple = ripple or 25        -- +190: near the level of the table
  B.data = {
    ["lesser water elemental"] = { n = 95, b = 1400, m = 3000, mk = "cold", x = 1.2, e = 2, r = 2600, rk = "cold",
      t = { cold = { 2600, 3000, 60 }, asphyxiation = { 1400, 1500, 25 }, blunt = { 900, 1000, 15 } }, a = { "asthma" } },
    ["frost elemental"] = { n = 120, b = 1800, rough = true, t = { cold = { 1800, false, 80 } } },
    ["imp"] = { n = 50, b = 500, m = 600, x = 0.4, t = { fire = { 500, 600, 100 } } },
  }
  B.effects = { Blazing = { p = 0.1, a = { "burning" }, b = 800, t = "fire", e = 5 }, Meldscorned = { p = 0.86, a = { "depression" } },
    Deluge = { f = { cold = 1.3 } } }
end
local function teach(n, factor, kind)
  for _ = 1, n do
    local t = { cold = 2600, ["physical blunt"] = 900 }
    B.learn("lesser water elemental", t[kind] * factor * (B.expect("lesser water elemental").types[kind].blow / t[kind]) / B.factor(kind == "cold" and "other" or "physical"), kind)
  end
end
local function near(a, b) return math.abs(a - b) < 1e-6 * math.max(1, math.abs(b)) end

describe("the generated table", function()
  it("has the fields that 021 reads, in each row", function()
    local n = 0
    for name, r in pairs(realData) do
      n = n + 1
      local good = name == name:lower() and type(r.n) == "number" and type(r.b) == "number" and type(r.t) == "table" and next(r.t) ~= nil
        and (r.rough or (type(r.m) == "number" and type(r.x) == "number"))
      if not good then error("row " .. name) end
      B.data, B.effects = realData, realEffects
      local e = B.expect(name)
      if not (e and e.blow > 0 and e.big >= e.blow * 0.999) then error("expect " .. name) end
    end
    expect(n > 50).toBeTrue()
  end)

  it("knows the lesser water elemental: cold, for the whole room", function()
    B.data, B.effects = realData, realEffects
    ataxiaTemp.mnemAffixes = nil
    local e = B.expect("a lesser water elemental", 36)
    expect(B.mainType(e)).toBe("cold")
    expect(e.room > 2000).toBeTrue()
    expect(e.everyKnown).toBeTrue()
  end)
end)

describe("ataxiaMobs.expect", function()
  it("gives nil for a denizen that we have not measured", function()
    reset()
    expect(B.expect("a tiny mouse")).toBeNil()
    expect(B.expect(nil)).toBeNil()
  end)

  it("takes the name as the room says it, and the types as the game prints them", function()
    reset()
    local e = B.expect("A lesser water elemental")
    expect(e.types["physical blunt"] ~= nil).toBeTrue()
    expect(e.types.blunt).toBeNil()
  end)

  it("knows the level row of each ripple", function()
    -- WADE STATUS, kb/raw/live: ripple 43 = 330, 36 = 280, 12 = 85, 38 = 290; tools/test_mob_db.py has the same list
    local got = {}
    for _, r in ipairs({ 43, 36, 12, 38, 1, 2, 5, 10, 48, 14, 24, 0 }) do got[#got + 1] = B.level(r) end
    expect(table.concat(got, " ")).toBe("330 280 85 290 0 5 30 70 370 95 175 0")
  end)

  it("grows cold with the level, and blunt by its own growth", function()
    reset()
    B.GROWTH = { physical = 0, other = 0.004 }
    local a, b = B.expect("lesser water elemental", 25), B.expect("lesser water elemental", 40)
    expect(near(b.types.cold.blow / a.types.cold.blow, (1 + 0.004 * 310) / (1 + 0.004 * 190))).toBeTrue()
    expect(near(b.types["physical blunt"].blow, a.types["physical blunt"].blow)).toBeTrue()
  end)

  it("attacks faster from ripple 40 on, also a denizen whose own rhythm we do not know", function()
    reset()
    B.RHYTHM = { [6] = 2, [7] = 2, [8] = 1.5 }
    local at = function(name, r) return B.expect(name, r).every end
    expect(at("lesser water elemental", 36)).toBe(2)
    expect(at("lesser water elemental", 40)).toBe(1.5)
    expect(at("lesser water elemental", 55)).toBe(1.5)
    expect(at("imp", 44)).toBe(1.5)
    expect(at("imp", 3)).toBe(2)
    expect(B.expect("imp").everyKnown).toBeFalse()
    expect(B.expect("lesser water elemental", 36).everyKnown).toBeTrue()
    expect(B.expect("lesser water elemental", 25).everyKnown).toBeFalse()     -- below ripple 30 nobody's beat is measured
  end)

  it("v4.7.847: a fast kind does not slow down at the low ripples, and speeds up at 50 with the others", function()
    reset()
    local rhythm = B.RHYTHM
    B.RHYTHM = { [1] = 3, [2] = 2.5, [6] = 2, [10] = 1.5 }
    B.data["lesser water elemental"].e = 2
    local at = function(r) return B.expect("lesser water elemental", r).every end
    expect(at(7)).toBe(3)
    B.data["lesser water elemental"].q = true
    expect(at(7)).toBe(2)
    expect(at(12)).toBe(2)
    expect(at(33)).toBe(2)
    expect(at(55)).toBe(1.5)
    -- the shipped table: Duke Semiro attacks every 2.0 s at ripple 5 to 9 (35 lone gaps, OURS) and at 30 (it said 1.4)
    B.data, B.effects, B.RHYTHM = realData, realEffects, realRhythm
    for _, r in ipairs({ 7, 33 }) do expect(math.abs(B.expect("Duke Semiro", r).every - 2) < 0.1).toBeTrue() end
    B.RHYTHM = rhythm
  end)

  it("puts Deluge on the cold only, and only while it is on", function()
    reset()
    local dry = B.expect("lesser water elemental")
    ataxiaTemp.mnemAffixes = { Deluge = "All rooms are underwater." }
    local wet = B.expect("lesser water elemental")
    expect(near(wet.types.cold.blow, dry.types.cold.blow * 1.3)).toBeTrue()
    expect(near(wet.types.asphyxiation.blow, dry.types.asphyxiation.blow)).toBeTrue()
  end)

  -- T109: both were in no blow, so a room of ripple 50 to 100 looked safer than it was.
  it("counts Feeble Spirit on the physical blows and Prey on the Weak on all but the unblockable, from the shipped table", function()
    reset()
    B.effects = realEffects
    B.data["lesser water elemental"].t.unblockable = { 700, 700, 1 }
    local function blows(affixes)
      ataxiaTemp.mnemAffixes = affixes
      return B.expect("lesser water elemental").types
    end
    local none = blows({})
    local feeble, prey = blows({ ["Feeble Spirit"] = "" }), blows({ ["Prey on the Weak"] = "" })
    expect(near(feeble["physical blunt"].blow, none["physical blunt"].blow * 1.4)).toBeTrue()
    expect(near(feeble.cold.blow, none.cold.blow)).toBeTrue()
    expect(near(prey["physical blunt"].blow, none["physical blunt"].blow * 1.25)).toBeTrue()
    expect(near(prey.cold.blow, none.cold.blow * 1.25)).toBeTrue()
    expect(near(prey.unblockable.blow, none.unblockable.blow)).toBeTrue()
    expect(near(blows({ Prey = "" }).cold.blow, none.cold.blow)).toBeTrue()       -- another affix: the denizens follow
    ataxiaBasher.inMnemosyne = false                                              -- out of the tower by a way that nothing read
    expect(near(blows({ ["Prey on the Weak"] = "" }).cold.blow, none.cold.blow)).toBeTrue()
    ataxiaTemp.mnemLeaveGuess = 5                                                 -- three silent SURVEYs under a stun: we are still in there
    expect(near(blows({ ["Prey on the Weak"] = "" }).cold.blow, none.cold.blow * 1.25)).toBeTrue()
    ataxiaTemp.mnemLeaveGuess = nil
  end)

  it("keeps the denizen's own afflictions apart from what the effects add now", function()
    reset()
    expect(#B.expect("imp").effects).toBe(0)
    ataxiaTemp.mnemAffixes = { Meldscorned = "", Blazing = "", Prey = "" }
    local e = B.expect("lesser water elemental")
    expect(table.concat(e.affs, ",")).toBe("asthma")
    expect(#e.effects).toBe(2)
    expect(e.effects[1].name .. e.effects[1].every .. e.effects[1].kind).toBe("Blazing5fire")
    expect(e.effects[2].affs[1]).toBe("depression")
  end)
end)

describe("this player's factor", function()
  it("is 1 and not sure until enough hits came, then the middle of them", function()
    reset()
    teach(B.LEAST - 1, 2, "cold")
    expect(B.factor("other")).toBe(1)
    expect(B.expect("lesser water elemental").sure).toBeFalse()
    teach(1, 2, "cold")
    expect(near((B.factor("other")), 2)).toBeTrue()
    expect(B.expect("lesser water elemental").sure).toBeFalse() -- it also cuts, and no blow of that kind came yet
    teach(B.LEAST, 0.5, "physical blunt")
    expect(near((B.factor("physical")), 0.5)).toBeTrue()
    expect(B.expect("lesser water elemental").sure).toBeTrue()
  end)

  it("learns nothing from bleeding, an unknown denizen, a rough row or another type", function()
    reset()
    expect(B.learn("lesser water elemental", 20, "raw")).toBeNil()
    expect(B.learn("tiny mouse", 20, "cold")).toBeNil()
    expect(B.learn("frost elemental", 900, "cold")).toBeNil()
    expect(B.learn("lesser water elemental", 555, "fire")).toBeNil()
    expect(B.learn("?", 555, "fire")).toBeNil()
  end)

  it("takes a hit from the game's line only when the line names the denizen", function()
    reset()
    local line = "A lesser water elemental rears up, sending a wave of freezing spray in all directions."
    ataxiaBasher_attackLineBefore = function() return line end
    ataxiaBasher_shieldHitWho = function() return "lesser water elemental" end     -- as with one denizen in the room: it gets every hit
    expect(type(B.onHit("2600", "cold"))).toBe("number")
    line = "The roaring inferno engulfs you as you fight to find a way out."
    expect(B.onHit("2600", "cold")).toBeNil()
    line = "The elemental convulses."                                              -- its last word is enough (basher/001)
    expect(type(B.onHit("2600", "cold"))).toBe("number")
    line = nil
    expect(B.onHit("2600", "cold")).toBeNil()
    local _, n = B.factor("other")
    expect(n).toBe(2)
  end)

  it("learns nothing from a hit outside the tower", function()
    reset()
    ataxiaBasher_attackLineBefore = function() return "A lesser water elemental lunges forward." end
    ataxiaBasher_shieldHitWho = function() return "lesser water elemental" end
    ataxiaBasher.inMnemosyne = false
    expect(B.onHit("2600", "cold")).toBeNil()
    local _, n = B.factor("other")
    expect(n).toBe(0)
  end)

  it("scales the blow of an effect to this player too", function()
    reset()
    ataxiaTemp.mnemAffixes = { Blazing = "" }
    expect(B.expect("imp").effects[1].blow).toBe(800)
    local v = {}
    for i = 1, B.LEAST do v[i] = 0.5 end
    ataxiaTemp.mobBlows = { other = v }
    expect(B.expect("imp").effects[1].blow).toBe(400)
  end)

  it("learns nothing before the ripple is known", function()
    reset(0)
    ataxia.mnemosyne.run.ripple = 0
    expect(B.learn("lesser water elemental", 2600, "cold")).toBeNil()
  end)

  it("scales the biggest blow by its own type, not by the mean of all", function()
    reset()
    B.data["undead colonel"] = { n = 87, b = 1100, m = 4400, mk = "unblockable", x = 1, t = { unblockable = { 3000, 4400, 70 }, cutting = { 500, 900, 30 } } }
    local v = {}
    for i = 1, B.LEAST do v[i] = 0.5 end
    ataxiaTemp.mobBlows = { physical = v }
    local e = B.expect("undead colonel")
    expect(near(e.big, 4400)).toBeTrue()                  -- no armour cuts it
    expect(e.bigKind).toBe("unblockable")
    ataxiaTemp.mnemAffixes = { Deluge = "" }
    local w = B.expect("lesser water elemental")
    expect(near(w.big, w.types.cold.big)).toBeTrue()
    expect(near(w.room, w.types.cold.blow)).toBeTrue()
  end)

  it("keeps the last hits only", function()
    reset()
    teach(B.KEEP, 2, "cold")
    teach(B.KEEP, 1, "cold")
    local f, n = B.factor("other")
    expect(near(f, 1)).toBeTrue()
    expect(n).toBe(B.KEEP)
  end)
end)

describe("the DANGER line", function()
  local function sure() teach(B.LEAST, 1, "cold"); teach(B.LEAST, 1, "physical blunt") end

  it("says no number before it knows this player's armour", function()
    reset()
    ataxia.vitals.maxhp = 6000
    local text = B.danger({ ["lesser water elemental"] = 1 }, 6000)
    expect(text:find("the worst is cold", 1, true) ~= nil).toBeTrue()
    expect(text:find("%d%%<reset> health") == nil).toBeTrue()
  end)

  it("says the blow, the part of our health, the room and the rhythm", function()
    reset()
    sure()
    local text = B.danger({ ["lesser water elemental"] = 2 }, 8000):gsub("<[%w_]+>", "")
    expect(text:find("DANGER -- 2 x lesser water elemental: up to 2,9", 1, true) ~= nil).toBeTrue()
    expect(text:find("cold = 37% health, WHOLE ROOM, about every 2.0 s; 172% in 10 s.", 1, true) ~= nil).toBeTrue()
    expect(#text < 115).toBeTrue()
  end)

  it("says nothing of a denizen that is not dangerous, and says why", function()
    reset()
    local text, why = B.danger({ imp = 1 }, 12000)
    expect(text).toBeNil()
    expect(why:find("10 s of the room are", 1, true) ~= nil).toBeTrue()
  end)

  it("counts the tick of an effect that is on now, and names it", function()
    reset()
    sure()
    B.ONE = 1000
    local hp = 8000                                    -- 10 s: 2 x 1,400 x 5 = about 13,600 x 0.97; one elemental alone is 87%
    local alone = B.danger({ ["lesser water elemental"] = 1 }, hp)
    ataxiaTemp.mnemAffixes = { Blazing = "All rooms are on fire." }
    local burning = B.danger({ ["lesser water elemental"] = 1 }, hp)
    B.ONE = 30
    expect(alone).toBeNil()
    expect(burning:find("+ Blazing 800 fire; <white>1", 1, true) ~= nil).toBeTrue()
  end)

  -- 2026-12-15, the review: in 18 of 30 recorded rooms that took all our health in 10 s no single name did, so no line came.
  -- One of them was a greater and a lesser water elemental in the ripple where we died twice.
  it("adds up everybody in the room, the effects one time, and names the worst", function()
    reset()
    sure()
    B.ONE = 1000
    B.data["greater water elemental"] = { n = 15, b = 1700, m = 2500, mk = "cold", x = 1.4, e = 2, t = { cold = { 1700, 2500, 100 } } }
    ataxiaTemp.mnemAffixes = { Blazing = "All rooms are on fire." }
    local hp = 12000
    local lesser, greater = B.room({ ["lesser water elemental"] = 1 }, hp), B.room({ ["greater water elemental"] = 1 }, hp)
    local both = B.room({ ["lesser water elemental"] = 1, ["greater water elemental"] = 1 }, hp)
    local tick = 800 * 10 / 5 / hp * 100
    expect(lesser.ten < B.TEN and greater.ten < B.TEN).toBeTrue()
    expect(near(both.ten, lesser.ten + greater.ten - tick)).toBeTrue()
    expect(#both.ticks).toBe(1)
    local text = B.danger({ ["lesser water elemental"] = 1, ["greater water elemental"] = 1, imp = 1 }, hp):gsub("<[%w_]+>", "")
    B.ONE = 30
    expect(text:find("DANGER -- greater water elemental (+2): up to ", 1, true) ~= nil).toBeTrue()
    expect(text:find(" in 10 s.", 1, true) ~= nil).toBeTrue()
  end)

  it("names the one with the biggest blow when one blow alone is worth the line", function()
    reset()
    sure()
    local r = B.room({ imp = 9, ["lesser water elemental"] = 1 }, 8000)
    expect(r.worst.key).toBe("lesser water elemental")
    expect(r.ten > B.TEN).toBeTrue()
  end)

  it("says why when nobody in the room is measured, and keeps the unmeasured out of the sum", function()
    reset()
    local text, why = B.danger({ ["tiny mouse"] = 2 }, 12000)
    expect(text).toBeNil()
    expect(why).toBe("nobody here is measured")
    local r = B.room({ ["tiny mouse"] = 2, imp = 1 }, 12000)
    expect(r.unknown .. " " .. r.count).toBe("2 1")
  end)
end)

describe("a room list and an arrival", function()
  local function event(name, location)
    local row = { location = location or "room", items = {}, item = {} }
    gmcp.Char.Items = { List = row, Add = row }
    for _, h in ipairs(handlers) do if h.ev == name then h.fn(name) end end
    local run = timers
    timers = {}
    for _, fn in ipairs(run) do fn() end
  end

  it("says it once for a denizen in a ripple, again when more of them came, and again in the next ripple", function()
    reset()
    ataxia.vitals.maxhp = 6000
    ataxia.denizensHere = { [1] = "a lesser water elemental" }
    event("gmcp.Char.Items.List")
    event("gmcp.Char.Items.List")
    expect(#said).toBe(1)
    ataxia.denizensHere[2] = "a lesser water elemental"
    event("gmcp.Char.Items.Add")
    expect(#said).toBe(2)
    expect(said[2]:find("2 x lesser water elemental", 1, true) ~= nil).toBeTrue()
    ataxia.mnemosyne.run.ripple = 26
    event("gmcp.Char.Items.List")
    expect(#said).toBe(3)
  end)

  it("says ONE line for a room of several names, and none for a part of that room", function()
    reset()
    ataxia.vitals.maxhp = 6000
    ataxia.denizensHere = { [1] = "a lesser water elemental", [2] = "an imp", [3] = "an imp" }
    event("gmcp.Char.Items.List")
    expect(#said).toBe(1)
    ataxia.denizensHere = { [1] = "a lesser water elemental", [2] = "an imp" }
    event("gmcp.Char.Items.List")
    expect(#said).toBe(1)
    ataxia.denizensHere = { [4] = "a lesser water elemental", [5] = "a frost elemental" }
    event("gmcp.Char.Items.List")
    expect(#said).toBe(2)
  end)

  it("does not count our own falcon", function()
    reset()
    ataxia.vitals.maxhp = 6000
    B.data["razor-beaked falcon"] = B.data["lesser water elemental"]
    ataxia.denizensHere = { [1] = "a razor-beaked falcon" }
    event("gmcp.Char.Items.List")
    expect(#said).toBe(0)
  end)

  it("looks one time for the many events of one arrival", function()
    reset()
    gmcp.Char.Items = { List = { location = "room" }, Add = { location = "room" } }
    for _ = 1, 3 do for _, h in ipairs(handlers) do if h.fn and h.ev ~= "" then h.fn(h.ev) end end end
    expect(#timers).toBe(1)
  end)

  it("is silent outside the tower, when it is off, and for another list", function()
    reset()
    ataxia.vitals.maxhp = 6000
    ataxia.denizensHere = { [1] = "a lesser water elemental" }
    event("gmcp.Char.Items.List", "inv")
    ataxiaBasher.inMnemosyne = false
    event("gmcp.Char.Items.List")
    ataxiaBasher.inMnemosyne = true
    B.command("off")
    said = {}
    event("gmcp.Char.Items.List")
    expect(#said).toBe(0)
    B.command("on")
    event("gmcp.Char.Items.List")
    expect(said[#said]:find("DANGER", 1, true) ~= nil).toBeTrue()
  end)

  it("says a fault once and goes on", function()
    reset()
    ataxia.denizensHere = { [1] = "a lesser water elemental" }
    local real = B.danger
    B.danger = function() error("boom") end
    event("gmcp.Char.Items.List")
    event("gmcp.Char.Items.List")
    B.danger = real
    expect(#said).toBe(1)
    expect(said[1]:find("boom", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("mnem mob", function()
  it("finds a denizen by a part of its name and shows the effects of this ripple beside it", function()
    reset()
    ataxiaTemp.mnemAffixes = { Blazing = "", Meldscorned = "" }
    expect(B.command("water")).toBeTrue()
    expect(said[1]:find("[mnem] lesser water elemental -- cold 60%", 1, true) ~= nil).toBeTrue()
    expect(said[1]:find("gives asthma", 1, true) ~= nil).toBeTrue()
    expect(said[2]:find("Blazing: 800 fire every 5 s, burning; Meldscorned: depression", 1, true) ~= nil).toBeTrue()
  end)

  it("answers when nothing fits, and with no name", function()
    reset()
    expect(B.command("mouse")).toBeFalse()
    expect(said[1]:find("no measured denizen", 1, true) ~= nil).toBeTrue()
    B.command("")
    expect(said[2]:find("3 measured", 1, true) ~= nil).toBeTrue()
  end)
end)

describe("a reload", function()
  it("takes its old handlers off", function()
    dofile(DIR .. "021_Denizen_Blows.lua")
    local live = 0
    for _, h in ipairs(handlers) do if h.ev ~= "" then live = live + 1 end end
    expect(live).toBe(2)
  end)

  it("forgets a look that was still to come: its timer is gone with the old script", function()
    reset()
    ataxia.vitals.maxhp = 6000
    ataxiaTemp.mobBlows = { due = true }                  -- a room list came right before the reload
    dofile(DIR .. "021_Denizen_Blows.lua")
    ataxia.denizensHere = { [1] = "a lesser water elemental" }
    gmcp.Char.Items = { List = { location = "room" } }
    for _, h in ipairs(handlers) do if h.ev == "gmcp.Char.Items.List" then h.fn(h.ev) end end
    expect(#timers).toBe(1)
  end)
end)

describe("the two ways in", function()
  it("trigger 351: the game's damage line reaches the table", function()
    reset()
    local path = "src_new/triggers/levi_ataxia/for_levi/leviticus/351_Health_Lost_By_Type.lua"
    local TL = dofile("src_new/tests/trigger_lib.lua")
    local caps = TL.captures(TL.patterns(path), "Health lost: 2600 (cold).")
    expect(caps ~= nil).toBeTrue()
    ataxiaBasher_attackLineBefore = function() return "A lesser water elemental rears up and crashes down on itself." end
    ataxiaBasher_shieldHitWho = function() return "lesser water elemental" end
    ataxiaWades, ataxia_hiddenHpTyped = nil, nil
    bashStats = bashStats or {}
    matches = caps
    dofile(path)
    local _, n = B.factor("other")
    expect(n).toBe(1)
  end)

  it("mnem mob: the command of the tower reaches it", function()
    reset()
    local path = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/003_Commands.lua"
    local keep = ataxia.mnemosyne
    ataxia.mnemosyne = { run = { ripple = 25 }, echo = function() end, _cfg = function() return {} end }
    dofile(path)
    ataxia.mnemosyne.command("mob water")
    ataxia.mnemosyne = keep
    expect(said[1]:find("[mnem] lesser water elemental", 1, true) ~= nil).toBeTrue()
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
