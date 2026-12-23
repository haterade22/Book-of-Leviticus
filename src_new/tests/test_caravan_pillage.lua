--- test_caravan_pillage.lua -- `pillage`: the caravan pillage loop (misc_scripts/051_Caravan_Pillage.lua, the alias 209_Pillage,
--- the trigger misc_alerts/011_Caravan_Pillage.lua). The game lines are the maintainer's own client, 2026-12-16
--- (kb/raw/live/2026-12-16_caravan-pillage.txt). Runs the real alias body, the real script and the real trigger patterns.
--- Every global this file replaces is restored at the end (one shared Lua state for all test files).

local L = dofile("src_new/tests/trigger_lib.lua")
local SCRIPT = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/051_Caravan_Pillage.lua"
local ALIAS = "src_new/aliases/levi_ataxia/for_levi/levi_062424/209_Pillage.lua"
local TRIG = "src_new/triggers/levi_ataxia/for_levi/leviticus/misc_alerts/011_Caravan_Pillage.lua"

local BEGIN = "You begin rifling through the caravan's cargo."
local TAKE = "You make off with 24 coal and 4 iron from the caravan's cargo, scattering and ruining much of the rest."
local TAKE2 = "You make off with 10 coal, 3 gold, and 2 silverore from the caravan's cargo, scattering and ruining much of the rest."
local HUSK = "Tabethys strips the caravan of the last of its cargo, leaving it an empty husk."

local SAVED = {}
for _, f in ipairs({ "send", "leviEcho", "tempTimer", "killTimer", "registerAnonymousEventHandler", "killAnonymousEventHandler",
  "gmcp", "matches", "line", "ataxiaTemp", "getEpoch" }) do SAVED[f] = { v = _G[f] } end
for k in pairs(_G) do if k:match("^leviCaravan_") then SAVED[k] = { v = _G[k] } end end

local function slurp(path) local f = assert(io.open(path, "r")); local s = f:read("*a"); f:close(); return s end
local function body(path)
  local src = assert(slurp(path):match("%]%]%-%-\r?\n(.*)$"), "no YAML header in " .. path)
  return assert((loadstring or load)(src, "=" .. path))
end
local aliasBody = body(ALIAS)
local trigBody = body(TRIG)
local ALIAS_RX = assert(slurp(ALIAS):match("\nregex: '([^']+)'"))

local sent, echoes, timers, handlers, nextId, clock
local function reset()
  sent, echoes, timers, handlers, nextId, clock = {}, {}, {}, {}, 0, 1000
  ataxiaTemp = {}
  gmcp = { Room = { Info = { num = 100 } }, Char = { Vitals = { hp = "5000", maxhp = "5000" } } }
  getEpoch = function() return clock end
  send = function(c) sent[#sent + 1] = c end
  leviEcho = function(_, m) echoes[#echoes + 1] = m end
  tempTimer = function(sec, fn) nextId = nextId + 1; timers[nextId] = { sec = sec, fn = fn }; return nextId end
  killTimer = function(id) timers[id] = nil end
  registerAnonymousEventHandler = function(ev, fn) nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId end
  killAnonymousEventHandler = function(id) handlers[id] = nil end
  dofile(SCRIPT)
end
local function hits(row)
  for _, p in ipairs(L.patterns(TRIG)) do if L.matches(p.pat, p.type, row) then return true end end
  return false
end
local function alias(arg) matches = { "pillage" .. (arg and (" " .. arg) or ""), arg }; aliasBody() end
-- a game line reaches the trigger body only when one of its patterns matches (as in Mudlet)
local function game(text) if hits(text) then line = text; trigBody(); line = nil end end
local function fire(ev, ...)
  for _, h in pairs(handlers) do if h.ev == ev then _G[h.fn](ev, ...) end end
end
local function hp(n) gmcp.Char.Vitals.hp = tostring(n); fire("gmcp.Char.Vitals") end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function said() return table.concat(echoes, " | ") end
local function saidHas(sub) return said():find(sub, 1, true) ~= nil end
local function running() return ataxiaTemp.caravan.active end

describe("the pillage patterns", function()
  it("match the captured lines, also on the first wrapped row", function()
    for _, row in ipairs({ BEGIN, TAKE, TAKE2, HUSK }) do
      expect(hits(row)).toBeTrue()
      expect(hits(L.wrap(row, 120)[1])).toBeTrue()
    end
  end)
  it("leave another player's pillage lines alone", function()
    expect(hits("Tabethys begins rifling through the caravan's cargo.")).toBeFalse()
    expect(hits("Tabethys makes off with a portion of the caravan's cargo, scattering and ruining much of the rest.")).toBeFalse()
  end)
end)

describe("the pillage alias regex", function()
  local function takes(text) local ok, r = pcall(L.matches, ALIAS_RX, 1, text); assert(ok, r); return r end
  it("takes the four forms and the bare word", function()
    for _, t in ipairs({ "pillage", "pillage stop", "pillage status", "pillage fight on", "pillage fight off" }) do
      expect(takes(t)).toBeTrue()
    end
  end)
  it("takes nothing else", function()
    for _, t in ipairs({ "pillager", "pillage go", "pillage stopx", "pillage  stop", "xpillage", "pillage fight", "pillage stop now" }) do
      expect(takes(t)).toBeFalse()
    end
  end)
end)

describe("pillage: the loop", function()
  it("start sends one queued pillage (never addclearfull) and arms the watchdog and three handlers", function()
    reset(); alias()
    expect(table.concat(sent, "|")).toBe("queue add bal caravan pillage")
    expect(count(timers)).toBe(1)
    expect(timers[next(timers)].sec).toBe(30)
    expect(count(handlers)).toBe(3)
    alias()   -- a second press does not send again
    expect(#sent).toBe(1)
    expect(saidHas("already running")).toBeTrue()
  end)

  it("a take is recorded, summed over takes, and the next pillage is sent", function()
    reset(); alias(); game(BEGIN); game(TAKE); game(TAKE2)
    expect(#sent).toBe(3)
    expect(ataxiaTemp.caravan.takes).toBe(2)
    expect(ataxiaTemp.caravan.totals.coal).toBe(34)
    expect(ataxiaTemp.caravan.totals.iron).toBe(4)
    expect(ataxiaTemp.caravan.totals.gold).toBe(3)
    expect(ataxiaTemp.caravan.totals.silverore).toBe(2)
    expect(running()).toBeTrue()
  end)

  it("a make-off line that is not from the caravan's cargo is not a take", function()
    reset(); alias(); game(BEGIN); game("You make off with 3 coal.")
    expect(ataxiaTemp.caravan.takes).toBe(0)
    expect(#sent).toBe(1)
  end)

  it("stops on the empty husk, with the reason and the sum; nothing is left running", function()
    reset(); alias(); game(BEGIN); game(TAKE); game(HUSK)
    expect(running()).toBeFalse()
    expect(saidHas("empty husk")).toBeTrue()
    expect(saidHas("24 coal")).toBeTrue()
    expect(count(timers)).toBe(0)
    expect(count(handlers)).toBe(0)
    game(TAKE)   -- a take after the stop sends nothing
    expect(#sent).toBe(2)
  end)

  it("stops on pillage stop; a stop while nothing runs says so", function()
    reset(); alias(); game(BEGIN); alias("stop")
    expect(running()).toBeFalse()
    expect(saidHas("pillage stop")).toBeTrue()
    expect(saidHas("may still wait")).toBeFalse()   -- the begin line came: nothing is queued
    expect(count(timers)).toBe(0)
    alias("stop")
    expect(saidHas("not running")).toBeTrue()
  end)

  it("status shows the state; a reload ends a running loop", function()
    reset(); alias(); game(TAKE); alias("status")
    expect(saidHas("RUNNING")).toBeTrue()
    expect(saidHas("24 coal")).toBeTrue()
    local keep = ataxiaTemp
    dofile(SCRIPT)   -- the reload
    expect(keep.caravan.active).toBeFalse()
    expect(saidHas("reloaded")).toBeTrue()
  end)
end)

describe("pillage: the room", function()
  it("stops when the room changes, not when the same room is sent again", function()
    reset(); alias(); fire("gmcp.Room.Info")
    expect(running()).toBeTrue()
    gmcp.Room.Info.num = 101; fire("gmcp.Room.Info")
    expect(running()).toBeFalse()
    expect(saidHas("left the room")).toBeTrue()
  end)

  it("with no room known at the start, the first Room.Info only sets the room", function()
    reset(); gmcp.Room = nil; alias()
    expect(ataxiaTemp.caravan.room).toBeNil()
    gmcp.Room = { Info = { num = 100 } }; fire("gmcp.Room.Info")
    expect(running()).toBeTrue()
    expect(ataxiaTemp.caravan.room).toBe(100)
    gmcp.Room.Info.num = 101; fire("gmcp.Room.Info")
    expect(running()).toBeFalse()
  end)

  it("the room is read from gmcp at the start", function()
    reset(); alias()
    expect(ataxiaTemp.caravan.room).toBe(100)
  end)
end)

describe("pillage: the fight guard", function()
  it("PRIMARY: a player attacks us (the attacker-detected event of the fight log): stop, named", function()
    reset(); alias(); fire("attacker class detected", "Tabethys", "Serpent")
    expect(running()).toBeFalse()
    expect(saidHas("a player attacked us (Tabethys, Serpent")).toBeTrue()
    expect(saidHas("fight log")).toBeTrue()
  end)

  it("the event is registered under its exact name", function()
    reset(); alias()
    local found = false
    for _, h in pairs(handlers) do if h.ev == "attacker class detected" and h.fn == "leviCaravan_onAttacker" then found = true end end
    expect(found).toBeTrue()
  end)

  it("with the guard off, an attacker does not stop it", function()
    reset(); alias("fight off"); alias(); fire("attacker class detected", "Tabethys", "Serpent")
    expect(running()).toBeTrue()
    hp(1000)
    expect(running()).toBeTrue()
  end)

  it("a stopped loop ignores the event", function()
    reset(); alias(); alias("stop"); local n = #echoes
    leviCaravan_onAttacker("attacker class detected", "X", "Y")
    expect(#echoes).toBe(n)
  end)

  it("BACKSTOP: 3% five times within 10 s stops at the fifth (15% exactly), not before", function()
    reset(); alias()
    for i = 1, 4 do clock = clock + 1; hp(5000 - 150 * i); expect(running()).toBeTrue() end
    clock = clock + 1; hp(5000 - 150 * 5)
    expect(running()).toBeFalse()
    expect(saidHas("health backstop")).toBeTrue()
    expect(saidHas("15% or more) within 10 s")).toBeTrue()
  end)

  it("BACKSTOP: 14.9% does not stop; 15.0% does", function()
    reset(); alias(); hp(4255)
    expect(running()).toBeTrue()
    hp(4250)
    expect(running()).toBeFalse()
  end)

  it("a single 5% hit (a falcon) does not stop it", function()
    reset(); alias(); hp(4750)
    expect(running()).toBeTrue()
    hp(4750); hp(4760)
    expect(running()).toBeTrue()
  end)

  it("losses more than 10 s apart do not add up; at exactly 10 s they do", function()
    reset(); alias(); hp(4400)   -- 12% at t=0
    expect(running()).toBeTrue()
    clock = clock + 11; hp(4250)   -- the 5000 seed is 11 s old: gone; peak is 4400, 3% more
    expect(running()).toBeTrue()
    reset(); alias(); clock = clock + 10; hp(4250)   -- peak 5000 is exactly 10 s old: it counts
    expect(running()).toBeFalse()
    reset(); alias(); hp(5000); clock = clock + 11; hp(4250)   -- 11 s old: gone
    expect(running()).toBeTrue()
  end)
end)

describe("pillage: a pillage still queued from the last run", function()
  it("a stop before the begin line leaves a pending pillage, and says so", function()
    reset(); alias(); alias("stop")
    expect(saidHas("may still wait")).toBeTrue()
  end)

  it("the next start sends no second one for 25 s and says why", function()
    reset(); alias(); alias("stop"); clock = clock + 24; echoes = {}; alias()
    expect(#sent).toBe(1)
    expect(saidHas("not sending another")).toBeTrue()
    expect(running()).toBeTrue()
    expect(count(timers)).toBe(1)
  end)

  it("after 25 s it sends again", function()
    reset(); alias(); alias("stop"); clock = clock + 25; alias()
    expect(#sent).toBe(2)
  end)

  it("when the queued pillage runs (its begin line), the loop carries on from its take, with one send only", function()
    reset(); alias(); alias("stop"); clock = clock + 5; alias(); game(BEGIN); game(TAKE)
    expect(#sent).toBe(2)   -- the first send and the one after the take
    expect(ataxiaTemp.caravan.takes).toBe(1)
  end)

  it("a begin line while stopped clears it: the next start sends at once", function()
    reset(); alias(); alias("stop"); game(BEGIN); clock = clock + 1; alias()
    expect(#sent).toBe(2)
  end)

  it("a stop after the begin line leaves nothing pending", function()
    reset(); alias(); game(BEGIN); alias("stop"); alias()
    expect(#sent).toBe(2)
  end)
end)

for f, s in pairs(SAVED) do _G[f] = s.v end
