-- test_icefist_tattoos_2026_12_19.lua -- icefisted: every tattoo touch waits, and blind we cure the blindness.
-- The maintainer, 2026-12-19, after a death while icefisted and blind: "When we are icefisted we cannot use tattoos, so we have
-- to cure blindness to see!" and "Anything that has us touching a tattoo needs to be paused until icefist is gone and then put
-- back up." REAL code: basher/001 (ataxiaBasher_tattoosDead, ataxia_tattooFilter, ataxia_sendTattoo), deffing/007
-- (ataxia_blindCureTick), triggers 827 and 828 on their game lines (kb/raw/live/affliction_show/icefisted.txt and the
-- maintainer's paste). Every global and field this file sets is put back at the end.

require("mock_mudlet")
local TL = dofile("src_new/tests/trigger_lib.lua")

local before = {}
for k, v in pairs(_G) do before[k] = v end
ataxia = ataxia or {}
ataxiaBasher = ataxiaBasher or {}
ataxiaTemp = ataxiaTemp or {}
local keep = { aff = ataxia.afflictions, def = ataxia.defences, set = ataxia.settings, inM = ataxiaBasher.inMnemosyne,
  ice = ataxiaTemp.icefistedAt, blind = ataxiaTemp.blindCureAt }

local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local function read(p) local f = assert(io.open(p, "r"), p); local s = f:read("*a"); f:close(); return s end
local function fire(file, text)
  local m = TL.captures(TL.patterns(T .. file), text)
  assert(m, file .. " does not take: " .. text)
  line, matches = text, m
  assert((loadstring or load)(read(T .. file):match("%]%]%-%-\r?\n(.*)$"), "=" .. file))()
end

local clock, sent, echoed
local function setup()
  get_Battlerage = function() end
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/basher/001_Bashing_Functions.lua")
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/deffing/007_Sense_Keepers.lua")
  clock, sent, echoed = 1000, {}, {}
  getEpoch = function() return clock end
  send = function(c) sent[#sent + 1] = c end
  leviEcho = function(tag, text) echoed[#echoed + 1] = tag .. ": " .. text end
  leviDebug = function() end
  ataxia.afflictions, ataxia.defences, ataxia.settings = {}, {}, {}
  ataxiaBasher.inMnemosyne = false
  mnemRimewrought = nil
  ataxiaTemp.icefistedAt, ataxiaTemp.blindCureAt = nil, nil
end

describe("icefisted: the tattoo touches wait", function()
  it("drops only the tattoo touches while icefisted, and nothing when not", function()
    setup()
    expect(ataxiaBasher_tattoosDead()).toBe(false)
    expect(ataxia_tattooFilter("cq all;touch shield")).toBe("cq all;touch shield")
    ataxia.afflictions.icefisted = true
    expect(ataxiaBasher_tattoosDead()).toBe(true)
    expect(ataxia_tattooFilter("cq all;touch shield")).toBe("cq all")
    expect(ataxia_tattooFilter("cq all;endure;touch shield")).toBe("cq all;endure")
    expect(ataxia_tattooFilter("touch tree")).toBeNil()
    expect(ataxia_tattooFilter("touch portal")).toBe("touch portal") -- not a tattoo
    expect(ataxia_sendTattoo("touch tree")).toBeNil()
    ataxia_sendTattoo("cq all;touch shield")
    expect(#sent).toBe(1); expect(sent[1]).toBe("cq all")
    expect(ataxiaBasher_tattoosWhy()).toBe("icefisted: no tattoo works until the rime falls away")
  end)

  it("Mudlet's own send refuses a nil second argument: a touch goes with none, and an echo of ours is passed on", function()
    setup()
    local args = {}
    send = function(c, ...)
      if select("#", ...) > 0 and type((...)) ~= "boolean" then error("send: bad argument #2 type") end
      sent[#sent + 1] = c; args[#args + 1] = select("#", ...) > 0 and tostring((...)) or "none"
    end
    expect(ataxia_sendTattoo("touch tree")).toBe("touch tree")
    expect(ataxia_sendTattoo("cq all;touch shield", false)).toBe("cq all;touch shield")
    expect(table.concat(sent, "|")).toBe("touch tree|cq all;touch shield")
    expect(table.concat(args, "|")).toBe("none|false")
  end)

  it("the refusal line holds the touches for 15 s, and the expire line ends the hold at once", function()
    setup()
    fire("827_Icefist_Refusal.lua", "The thick rime of ice covering your skin prevents your tattoos from activating.")
    expect(ataxiaBasher_tattoosDead()).toBe(true)
    expect(#echoed).toBe(1)
    fire("827_Icefist_Refusal.lua", "The thick rime of ice covering your skin prevents your tattoos from activating.")
    expect(#echoed).toBe(1) -- one line per icefist
    clock = clock + 14
    expect(ataxiaBasher_tattoosDead()).toBe(true)
    fire("828_Icefist_Ends.lua", "The rime of ice covering your body cracks and falls away in glassy shards.")
    expect(ataxiaBasher_tattoosDead()).toBe(false)
    expect(ataxia_tattooFilter("touch shield")).toBe("touch shield") -- back up
    fire("827_Icefist_Refusal.lua", "The thick rime of ice covering your skin prevents your tattoos from activating.")
    clock = clock + 16
    expect(ataxiaBasher_tattoosDead()).toBe(false) -- the stamp alone lapses after 15 s (BASE)
  end)

  it("blind with no tattoos: applies epidermal to the head, once per 2 s, and not while mindseye can be touched", function()
    setup()
    ataxia.defences.blindness = true
    expect((ataxia_blindCureTick())).toBe(false) -- mindseye can still come up
    ataxia.afflictions.icefisted = true
    expect(ataxia_blindCureTick()).toBe(true)
    expect(sent[#sent]).toBe("apply epidermal to head")
    expect((ataxia_blindCureTick())).toBe(false)
    clock = clock + 2
    expect(ataxia_blindCureTick()).toBe(true)
    ataxia.defences.mindseye = true
    clock = clock + 3
    expect((ataxia_blindCureTick())).toBe(false)
  end)

  it("the mindseye keeper does not touch while icefisted", function()
    setup()
    ataxia.defences.blindness = true
    ataxia.afflictions.icefisted = true
    ataxia_senseKeepTick()
    for _, c in ipairs(sent) do expect(c == "touch mindseye").toBe(false) end
    expect(sent[#sent]).toBe("apply epidermal to head")
  end)

  it("takes the kept tattoo defences off the server's keepup while icefisted, and puts them back after", function()
    setup()
    local prio = {}
    local keepPrio = ataxia_sendCuringPriority
    ataxia_sendCuringPriority = function(c) prio[#prio + 1] = c end
    ataxia.settings.defences = { current = "bash", keepup = { bash = { mindseye = true, cloak = true, rebounding = true } } }
    expect(ataxia_tattooKeepupTick()).toBe(false)
    ataxia.afflictions.icefisted = true
    expect(ataxia_tattooKeepupTick()).toBe(true)
    expect(prio[1]).toBe("curing priority defence cloak reset")
    expect(prio[2]).toBe("curing priority defence mindseye reset")
    expect(#prio).toBe(2) -- rebounding is no tattoo
    expect(ataxia_tattooKeepupTick()).toBe(false) -- once
    ataxia.afflictions.icefisted = nil
    expect(ataxia_tattooKeepupTick()).toBe(true)
    expect(prio[3]).toBe("curing priority defence cloak 25")
    expect(prio[4]).toBe("curing priority defence mindseye 25")
    ataxia_sendCuringPriority = keepPrio
  end)
end)

ataxia.afflictions, ataxia.defences, ataxia.settings, ataxiaBasher.inMnemosyne = keep.aff, keep.def, keep.set, keep.inM
ataxiaTemp.icefistedAt, ataxiaTemp.blindCureAt = keep.ice, keep.blind
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
