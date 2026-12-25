-- test_class_defup_notice_2026_12_21.lua -- after a class change by hand, one line names the class's defence profile
-- (deffing/002 ataxia_classDefupNotice). Real code: deffing/002 (systemDefup) and update_stuff/004 (the vitals, which
-- sees the class change). Every global is restored.

require("mock_mudlet")
local LEVI = "src_new/scripts/levi_ataxia/levi/ataxia/"

local before = {}
for k, v in pairs(_G) do before[k] = v end

local ok, err = pcall(function()

local NOW, timers, nextId, sent, said

local function advance(to)
  while true do
    local first
    for id, t in pairs(timers) do if t.at <= to and (not first or t.at < timers[first].at) then first = id end end
    if not first then break end
    local t = timers[first]
    timers[first] = nil
    NOW = math.max(NOW, t.at)
    if type(t.fn) == "function" then t.fn() end
  end
  NOW = to
end

local function lines()
  local out = {}
  for _, s in ipairs(said) do if s:find("no defences raised", 1, true) then out[#out + 1] = s end end
  return out
end

local function vitals()
  local V = gmcp.Char.Vitals
  V.hp, V.maxhp = "5000", "5000"
  ataxia_Vitals_Update()
end

local function switch(cls)
  gmcp.Char.Status.class = cls
  vitals()
end

local function reset()
  NOW, timers, nextId, sent, said = 1000, {}, 0, {}, {}
  getEpoch = function() return NOW end
  tempTimer = function(s, fn) nextId = nextId + 1; timers[nextId] = { at = NOW + s, fn = fn }; return nextId end
  killTimer = function(id) timers[id] = nil end
  send = function(c) sent[#sent + 1] = c end
  sendAll = function(c) sent[#sent + 1] = c end
  cecho = function() end
  ataxiaEcho = function(s) said[#said + 1] = tostring(s) end
  ataxia = { settings = { paused = false, separator = ";", defences = { current = "",
    defup = { rw = {}, bard = {}, serp = {}, alchemist = {}, hunt = {} }, keepup = {} } }, afflictions = {}, defences = {},
    vitals = { hp = 5000, maxhp = 5000, hpp = 100, mp = 100, maxmp = 100, bal = true, eq = true }, lowhpalert = 35 }
  ataxiaTemp = { class = "Runewarden" }
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  ataxiaGoWade = nil
  gmcp = { Room = { Info = { num = 1, area = "" } }, Char = { Status = { class = "Runewarden" }, Vitals = {
    hp = "5000", maxhp = "5000", mp = "100", maxmp = "100", ep = "100", maxep = "100", wp = "100", maxwp = "100",
    nl = "1", bal = "1", eq = "1", charstats = { "Bleed: 0" } } } }
  dofile(LEVI .. "deffing/002_Deffing_Up.lua")
  dofile(LEVI .. "update_stuff/004_ataxia_Vitals_Update.lua")
  ataxiagui_updateVitals, ataxiaBasher_alert, load_Combat_Tables = function() end, function() end, function() end
  ataxia_hiddenHpTick, ataxia_numbNoteDrop, ataxia_eqWatchTick, ataxia_curingOffWatch = nil, nil, nil, nil
  ataxia_pveFilterDefences, ataxia_metabolise = nil, nil
  isDefenceForCurrentClass = function() return true end
  checkSSCErrors = function() end
  ataxia_isClass = function(c) return gmcp.Char.Status.class:lower() == c end
end

-- systemDefup as Bard with a profile that does not carry the class's name, as the player does it.
local function usedAsBard()
  switch("Bard")
  systemDefup("hunt")
  switch("Runewarden")
  advance(NOW + 10)
  sent, said = {}, {}
end

describe("after a class change, one line names the profile; nothing is sent", function()
  it("3 s after the change: the last profile raised as that class", function()
    reset(); usedAsBard()
    switch("Bard")
    advance(NOW + 2.9)
    expect(#lines()).toBe(0)
    advance(NOW + 0.2)
    expect(table.concat(lines(), "|")).toBe("no defences raised for Bard: defup hunt")
    expect(#sent).toBe(0)
    advance(NOW + 60); vitals()
    expect(#lines()).toBe(1)
  end)

  it("the traits of the new class are read (misc_scripts/060); not at a login, where the class was not known", function()
    local n = 0
    reset(); traitPlans = { onClass = function() n = n + 1 end }
    switch("Bard"); expect(n).toBe(1); vitals(); expect(n).toBe(1)
    ataxiaTemp.class = nil; vitals(); expect(n).toBe(1)
    traitPlans = nil
  end)

  it("the hyena stays behind and the channels are not known (basher/005); not at a login, which calls her itself", function()
    reset(); ataxiaTemp.hellforge = { conqueror = true }
    vitals(); expect(ataxiaTemp.hyenaAway).toBeNil(); expect(ataxiaTemp.hellforge.conqueror).toBeTrue()
    switch("Infernal"); expect(ataxiaTemp.hyenaAway).toBeTrue(); expect(ataxiaTemp.hellforge).toBeNil(); expect(#sent).toBe(0)
    ataxiaTemp.class, ataxiaTemp.hyenaAway = nil, nil; vitals(); expect(ataxiaTemp.hyenaAway).toBeNil()
  end)

  it("with no memory: the profile of the class's name; none known gives nothing", function()
    reset()
    switch("Bard"); advance(NOW + 4)
    expect(table.concat(lines(), "|")).toBe("no defences raised for Bard: defup bard")
    said = {}
    switch("Magi"); advance(NOW + 4)
    expect(#lines()).toBe(0)
  end)

  it("two changes within 3 s name only the last class", function()
    reset()
    switch("Alchemist"); advance(NOW + 1); switch("Bard"); advance(NOW + 10)
    expect(table.concat(lines(), "|")).toBe("no defences raised for Bard: defup bard")
  end)

  it("nothing in a gowade run, in the tower, or when a profile went up meanwhile", function()
    for _, how in ipairs({ "gowade", "tower", "raised" }) do
      reset()
      if how == "gowade" then ataxiaTemp.goWade = { stage = "buff" } end
      if how == "tower" then ataxiaBasher.inMnemosyne = true end
      switch("Bard")
      if how == "raised" then systemDefup("bard") end
      advance(NOW + 10)
      expect(#lines()).toBe(0)
    end
  end)
end)

describe("a change of form raises the class's own profile (2026-12-23)", function()
  local DRAGON = "src_new/triggers/levi_ataxia/for_levi/leviticus/dragon/"
  local raised
  local function form(profiles)
    reset()
    ataxia.settings.defences.defup = profiles
    raised = {}
    local real = systemDefup
    systemDefup = function(p) if p ~= "none" then raised[#raised + 1] = p end; return real(p) end
    expandAlias = function(a) raised[#raised + 1] = "alias " .. a end
    traitPlans = nil
  end
  local function formed(cls) switch(cls); line = "Reveling in your total mastery"; dofile(DRAGON .. "008_FORMED.lua") end
  local function ceased(cls) switch(cls); line = "Your draconic form melts away, leaving you suddenly weaker and more vulnerable."; dofile(DRAGON .. "007_CEASE_FORM.lua") end

  it("Dragonform raises the profile 'dragon' or 'bdragon', whichever we have, for every colour", function()
    form({ rdwc = {}, dragon = {} }); formed("Blue Dragon"); expect(table.concat(raised, "|")).toBe("dragon")
    form({ rdwc = {}, bdragon = {}, dragon = {} }); formed("Green Dragon"); expect(table.concat(raised, "|")).toBe("bdragon")
  end)

  it("lesser form raises the profile that this class used last, not a fixed one, and calls the falcon back", function()
    form({ rdwc = {}, rdwb = {}, dragon = {} })
    systemDefup("rdwc"); formed("Blue Dragon"); raised, sent = {}, {}
    ceased("Runewarden")
    expect(table.concat(raised, "|")).toBe("rdwc"); expect(ataxia.settings.defences.current).toBe("rdwc")
    local falcon = false
    for _, c in ipairs(sent) do if c == "falcon recall" then falcon = true end end
    expect(falcon).toBe(true)
  end)

  it("no profile known: one line, no error; and nothing in a gowade run, which raises it later", function()
    form({ rdwc = {} }); formed("Blue Dragon"); expect(#raised).toBe(0)
    expect(table.concat(said, "|"):find("no defence profile for Blue Dragon", 1, true) ~= nil).toBe(true)
    form({ dragon = {} }); ataxiaTemp.goWade = { stage = "hoard" }; formed("Blue Dragon"); expect(#raised).toBe(0)
  end)

  it("the class still the old one on the Dragon's line: nothing is raised, and nothing saved for the old class", function()
    form({ rdwc = {}, dragon = {} }); systemDefup("rdwc"); raised = {}
    line = "Reveling in your total mastery"; dofile(DRAGON .. "008_FORMED.lua")
    expect(#raised).toBe(0); expect(ataxia.settings.defences.lastByClass.Runewarden).toBe("rdwc")
  end)

  it("a pet that attacks us is ordered passive, but not under disloyalty, where the game refuses it", function()
    for _, f in ipairs({ "372_Hyena_Turned_On_Us", "376_Falcon_Turned_On_Us" }) do
      for _, dis in ipairs({ false, true }) do
        form({}); ataxiaBasher.enabled = true; ataxia.afflictions.disloyalty = dis or nil
        dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/" .. f .. ".lua")
        expect(#sent).toBe(dis and 0 or 1)
      end
    end
  end)

  it("dra <colour> takes that colour and keeps it; dra alone uses it again", function()
    local A = "src_new/aliases/levi_ataxia/for_levi/levi_062424/041_DRAGONFORM.lua"
    form({}); ataxia.getMount = function() return "owl" end
    local function dra(colour) sent = {}; matches = { "dra", colour or "" }; dofile(A); return sent[1]:match(";(dragonform.*)$") end
    expect(dra()).toBe("dragonform"); expect(dra("blue")).toBe("dragonform blue"); expect(dra()).toBe("dragonform blue"); expect(dra("green")).toBe("dragonform green")
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err) end
