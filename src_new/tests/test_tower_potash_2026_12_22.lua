-- test_tower_potash_2026_12_22.lua -- v4.7.818: in the tower the server eats potash (or moss) under 90%, outside under 70% again.
-- REAL code: misc_scripts/004 (the lines), basher/001 (the ways out call it), 003_Install_System's helper is the same function.
require("mock_mudlet")

local before = {}
for k, v in pairs(_G) do before[k] = v end

local SCR = "src_new/scripts/levi_ataxia/levi/ataxia/"
local sent, rows, handlers, held = {}, {}, {}, {}
getEpoch = function() return 5000 end
send = function(c) sent[#sent + 1] = tostring(c) end
cecho = function() end
ataxiaEcho, leviEcho, ataxia_boxEcho, ataxia_saveSettings = cecho, cecho, cecho, cecho
ataxia_decision = function(sys, act, why) rows[#rows + 1] = sys .. "|" .. act .. "|" .. tostring(why) end
tempTimer = function() return 1 end
killTimer = function() return true end
registerAnonymousEventHandler = function(ev, fn) handlers[ev] = handlers[ev] or {}; table.insert(handlers[ev], fn); return 1 end
killAnonymousEventHandler = function() return true end
affed = function() return false end
target = nil

local ok, err = pcall(function()

ataxia = { settings = { sipping = {} }, afflictions = {}, vitals = {}, mnemosyne = { _heldBoons = function() return held end } }
ataxiaBasher, ataxiaTemp = { targetList = {} }, {}
dofile(SCR .. "misc_scripts/004_Retardation_Management.lua")

local function world(inside)
  sent, rows, held = {}, {}, {}
  ataxia.settings.sipping, ataxia.retardation, ataxia.mossRaised, ataxia.slowLinesOwed = {}, false, nil, nil
  ataxiaTemp = { riftContents = { potash = 5400 } }
  ataxiaBasher.inMnemosyne = inside
end
local function all() local t = table.concat(sent, "|"); sent = {}; return t end
local function wadeLine() for _, fn in ipairs(handlers["mnemosyne confirmed"]) do fn() end end
local HIGH, LOW = "curing mosshealth 90|curing mossmana 90", "curing mosshealth 70|curing mossmana 70"

describe("potash at 90% in the tower (v4.7.818)", function()
  it("on the way in once, not again at each wade line; on the sure way out back to 70", function()
    world(true); for _, fn in ipairs(handlers["mnemosyne entered"]) do fn() end
    expect(all()).toBe(HIGH); expect(ataxia.mossRaised).toBeTrue()
    wadeLine(); wadeLine(); expect(all()).toBe("")
    ataxiaBasher.inMnemosyne = false; ataxia_mossLines()
    expect(all()).toBe(LOW); expect(ataxia.mossRaised).toBeNil()
    ataxia_mossLines(); expect(all()).toBe("")
  end)
  it("outside nothing is sent, and the install's line is 70", function()
    world(false); wadeLine(); ataxia_mossLines(); expect(all()).toBe("")
    expect(ataxia_sipLine("mosshealth")).toBe(70); expect(ataxia_sipLine("siphealth")).toBe(80)
  end)
  it("the other two lines do not move in the tower", function()
    world(true); expect(ataxia_sipLine("siphealth")).toBe(80); expect(ataxia_sipLine("sipmana")).toBe(75)
  end)
  it("a guessed leave keeps it: we can be inside still", function()
    world(true); ataxia_mossLines(); all()
    ataxiaBasher.inMnemosyne = false; ataxiaTemp.mnemLeaveGuess = 1
    ataxia_mossLines(); expect(all()).toBe("")
    ataxiaTemp.mnemLeaveGuess = nil; ataxia_mossLines(); expect(all()).toBe(LOW)
  end)
  it("the player's own line wins, each key for itself", function()
    world(true); ataxia.settings.sipping.chosen = { mosshealth = 60 }
    ataxia_mossLines(); expect(all()).toBe("curing mosshealth 60|curing mossmana 90")
  end)
  it("Elixir Addict: potash gives nothing, so the line stays, and one claimed in the climb lowers it", function()
    world(true); held["Elixir Addict"] = true; wadeLine(); expect(all()).toBe("")
    world(true); wadeLine(); all(); held["Elixir Addict"] = true; wadeLine(); expect(all()).toBe(LOW)
    expect(rows[#rows]:find("Elixir Addict", 1, true) ~= nil).toBeTrue()
  end)
  it("little left in the rift: the line stays, irid moss counts too, and an unknown rift is no reason", function()
    world(true); ataxiaTemp.riftContents = { potash = 399 }; wadeLine(); expect(all()).toBe("")
    ataxiaTemp.riftContents = { potash = 300, ["irid moss"] = 200 }; wadeLine(); expect(all()).toBe(HIGH)
    world(true); ataxiaTemp.riftContents = nil; wadeLine(); expect(all()).toBe(HIGH)
  end)
  it("a slow owns the lines: none during it, the tower's at its end", function()
    world(true); wadeLine(); all()
    setRetardationSip(); all(); ataxia.retardation = true
    wadeLine(); expect(all()).toBe("")
    ataxia.retardation = false; setNormalSip()
    expect(all()).toBe("curing siphealth 80|curing sipmana 75|" .. HIGH)
    wadeLine(); expect(all()).toBe("")
  end)
  it("a restart in the tower: the login lowers a line that stayed raised, and inside the next wade line sends it again", function()
    world(false); ataxia.mossRaised = true; ataxia_slowLinesAtLogin(); expect(all()).toBe(LOW)
    ataxia_slowLinesAtLogin(); expect(all()).toBe("")
    world(true); ataxia.mossRaised = true; ataxiaTemp.mossSent = "90/90"
    ataxia_slowLinesAtLogin(); expect(all()).toBe(HIGH)
  end)
  it("a wrong guess of a leave, refuted by a wade line: nothing is sent, not 70 and then 90", function()
    dofile(SCR .. "basher/001_Bashing_Functions.lua")
    raiseEvent = function(ev) for _, fn in ipairs(handlers[ev] or {}) do fn() end end
    world(true); ataxia_mossLines(); all()
    ataxiaBasher.inMnemosyne = false; ataxiaTemp.mnemLeaveGuess = 1
    ataxiaBasher_mnemHere("wade status")
    expect(ataxiaBasher.inMnemosyne).toBeTrue(); expect(all()).toBe("")
    world(false); ataxiaBasher_mnemHere("wade status"); expect(all()).toBe(HIGH)
  end)
  it("a login that owes the lines after a slow sends them once", function()
    world(false); ataxia.mossRaised, ataxia.slowLinesOwed = true, true
    ataxia_slowLinesAtLogin()
    expect(all()).toBe("curing siphealth 80|curing sipmana 75|" .. LOW .. "|curing batch on")
    expect(ataxia.mossRaised).toBeNil()
  end)
  it("the ways out of the tower ask for it: when we are sure, and not on a guess", function()
    dofile(SCR .. "basher/001_Bashing_Functions.lua")
    raiseEvent = function() end
    ataxia.mnemosyne.clearTowerFlags = nil
    world(true); ataxia_mossLines(); all()
    ataxiaBasher.enabled = false
    ataxiaBasher_mnemLeft("no SURVEY reply"); expect(all()).toBe("")
    ataxiaBasher_mnemLeft("SURVEY: the Prime Material Plane"); expect(all()).toBe(LOW)
  end)
end)

end)

for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
