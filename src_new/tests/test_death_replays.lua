-- test_death_replays.lua -- every death replay scenario in src_new/tests/replay/scenarios/ (README.md in that folder).
--
-- A scenario feeds the log of one analysed wade death through the REAL tower code (src_new/tests/replay/harness.lua) and
-- states, as properties, what a correct system does at the moment the analysis says the fight was lost. Three kinds:
--   ANCHOR   passes on every branch: the replay reached the live situation (else the replay is not faithful).
--   property the fix's claim. Passes, or is listed in replay/known_open.lua and then must FAIL with the listed phrase:
--            "OPEN (reproduces the death)". A listed property that passes fails the test: the fix landed, delete the
--            entry. A listed property that fails for another reason fails the test: the replay no longer reproduces.
-- Each scenario runs once; its checks become the `it` rows below. The harness restores every global it replaced.
local H = dofile("src_new/tests/replay/harness.lua")
local OPEN = dofile("src_new/tests/replay/known_open.lua")

local DIR = "src_new/tests/replay/scenarios"
local function scenarioFiles()
  local files = {}
  local handle = io.popen('find ' .. DIR .. ' -name "*.lua" 2>/dev/null || dir /b /s src_new\\tests\\replay\\scenarios\\*.lua 2>nul')
  if handle then
    for file in handle:lines() do
      file = file:gsub("\\", "/"):gsub("%s+$", "")
      local id = file:match("([^/]+)%.lua$")
      if id then files[#files + 1] = { id = id, path = DIR .. "/" .. id .. ".lua" } end
    end
    handle:close()
  end
  table.sort(files, function(a, b) return a.id < b.id end)
  return files
end

local files = scenarioFiles()

describe("death replays: the harness", function()
  -- Review of 2064de23: the phrase was found anywhere in the detail, and the detail dumps old log rows.
  it("a known-open phrase is matched against the REASON only, never the context", function()
    local c = { pass = false, reason = "no tumble: a new reason", context = "old rows: cannot leave this room -- the explorer is off" }
    expect(H.openVerdict(c, "the explorer is off")).toBe("other")
    c.reason = "no tumble; DANGER: cannot leave this room -- the explorer is off."
    expect(H.openVerdict(c, "the explorer is off")).toBe("reproduces")
    expect(H.openVerdict({ pass = true, reason = "x" }, "x")).toBe("fixed")
    expect(H.openVerdict(nil, "x")).toBe("unjudged")
  end)
  it("a move through a door is found in every command form, and a look or a wall is none", function()
    local rec = { sends = {} }
    local function sent(cmd, room) rec.sends[#rec.sends + 1] = { t = H.BASE + 10, cmd = cmd, room = room or 69942 } end
    local function n() return #H.movesThrough(rec, nil, nil, 69942, "se") end
    for _, cmd in ipairs({ "se", "southeast", "tumble se", "leap southeast", "queue addclear free stand;tumble se",
                           "setalias lvmove stand/se/garrote 1/stand/tumble nw", "backflip se" }) do
      rec.sends = {}
      sent(cmd)
      if n() ~= 1 then error("not seen as a move se: " .. cmd, 0) end
    end
    for _, cmd in ipairs({ "glance se", "conjure lightwall se", "point bracers417868 se", "queue addclear free lvmove",
                           "tumble sw", "queue addclearfull freestand stand;bite 247952" }) do
      rec.sends = {}
      sent(cmd)
      if n() ~= 0 then error("seen as a move se: " .. cmd, 0) end
    end
    rec.sends = {}
    sent("tumble se", 70035)
    expect(n()).toBe(0) -- sent from another room
  end)
  -- 154419's property must not pass on a replay that sent nothing and decided nothing, nor on a plain step back in.
  it("154419: a stalled replay, or a plain step back into 70035, does not pass as the fix", function()
    local scn = dofile(DIR .. "/2026-12-14_154419.lua")
    local prop
    for _, p in ipairs(scn.properties) do
      if not p.anchor and p.name:find("does not go back into icy 70035", 1, true) then prop = p end
    end
    local ctx = { H = H }
    local empty = { sends = {}, rows = {}, echoes = {} }
    expect(prop.check(empty, ctx)).toBeFalse()
    local stepped = { echoes = {}, rows = { { t = H.BASE + H.secs("15:44:08.000"), sys = "swarm", act = "back in", why = "x" } },
                      sends = { { t = H.BASE + H.secs("15:44:08.494"), cmd = "se", room = 69942 } } }
    local ok, reason = prop.check(stepped, ctx)
    expect(ok).toBeFalse()
    expect(reason).toContain("back into 70035")
    stepped.sends[1].cmd = "glance se"
    expect(prop.check(stepped, ctx)).toBeTrue()
  end)
  -- The harness's helpers each have one definition (review of 2064de23: H.echoes was defined three times).
  it("each harness function is defined once", function()
    local fh = assert(io.open("src_new/tests/replay/harness.lua", "r"))
    local src = fh:read("*a")
    fh:close()
    local seen = {}
    for name in src:gmatch("\nfunction H%.([%w_]+)") do
      if seen[name] then error("H." .. name .. " is defined more than once", 0) end
      seen[name] = true
    end
  end)

  it("finds the scenarios (" .. #files .. ")", function()
    expect(#files > 0).toBeTrue()
  end)
  -- The harness runs each trigger's body with a Lua form of its pattern: the file must still have that pattern.
  it("each replayed trigger still has the pattern the harness matches", function()
    for _, t in ipairs(H.TRIGGERS) do
      local _, src = H.triggerBody(t.file)
      if not src:find(t.pcre, 1, true) then error(t.file .. " no longer has the pattern " .. t.pcre, 0) end
    end
  end)
  it("every known-open entry names a scenario that exists", function()
    local have = {}
    for _, f in ipairs(files) do have[f.id] = true end
    for id in pairs(OPEN) do
      if not have[id] then error("replay/known_open.lua names " .. id .. ", which has no scenario", 0) end
    end
  end)
end)

for _, f in ipairs(files) do
  describe("death replay " .. f.id, function()
    local okLoad, scn = pcall(dofile, f.path)
    if not okLoad then
      it("loads", function() error(tostring(scn), 0) end)
      return
    end
    if scn.draft then
      it("is finished (no `draft = true`)", function()
        error(f.id .. " is a draft: write its properties and delete `draft = true` (replay/README.md)", 0)
      end)
      return
    end
    local open = OPEN[f.id] or {}
    local rec = H.run(scn)

    it("runs with no error in the real code or the harness", function()
      if #rec.errors > 0 then error(table.concat(rec.errors, "\n        "), 0) end
    end)

    local judged = {}
    for _, c in ipairs(rec.checks) do judged[c.name] = c end
    local named = {}
    for _, p in ipairs(scn.properties or {}) do
      named[p.name] = true
      local c = judged[p.name]
      local phrase = open[p.name]
      if p.anchor then
        it("ANCHOR: " .. p.name, function()
          if not c then error("never judged (its time is after the last event?)", 0) end
          if not c.pass then error("the replay did not reach the live situation: " .. tostring(c.detail), 0) end
        end)
      elseif phrase then
        it("OPEN (reproduces the death): " .. p.name, function()
          local v = H.openVerdict(c, phrase)
          if v == "unjudged" then error("never judged", 0) end
          if v == "fixed" then
            error("now passes (" .. tostring(c.reason) .. "): the fix landed -- delete this entry from replay/known_open.lua", 0)
          end
          if v == "other" then
            error("fails, but its reason is not \"" .. phrase .. "\": " .. tostring(c.reason), 0)
          end
          print("        OPEN (reproduces the death): " .. tostring(c.reason))
        end)
      else
        it(p.name, function()
          if not c then error("never judged", 0) end
          if not c.pass then error(tostring(c.detail), 0) end
        end)
      end
    end
    it("its known-open entries name properties it has", function()
      for name in pairs(open) do
        if not named[name] then error("replay/known_open.lua names a property this scenario does not have: " .. name, 0) end
      end
    end)
  end)
end
