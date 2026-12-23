--- test_s3_recontemplate_2026_12_19.lua -- Season 3 began 2026-12-19 00:00 GMT and changed boons. An offered
--- boon whose last contemplate is older than the latest season start is contemplated once more; one
--- contemplated since is not; a never-contemplated one still is. `contemplatedAt` is `os.time()` and the
--- season start is a GMT epoch constant (007 SEASON_STARTS): both are epoch seconds, so they compare directly.
--- Maintainer, 2026-12-19: "We may need to contemplate all boons again to ensure we captured them correctly."

yajl = yajl or { to_string = function() return "JSON" end, to_value = function() return nil end }
postHTTP = postHTTP or function() end
getHTTP = getHTTP or function() end
ataxia = ataxia or {}
ataxia.settings = ataxia.settings or {}
ataxiaTemp = ataxiaTemp or {}

local DIR = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/"
for _, f in ipairs({ "001_HTTP_Client.lua", "002_Reporter_API.lua", "003_Commands.lua", "004_Parsers.lua",
                     "007_History.lua" }) do
  dofile(DIR .. f)
end
local M = ataxia.mnemosyne
M.history = M.history or {}

local START = M.seasonStarts()[#M.seasonStarts()].at -- the latest start: 2026-12-19 00:00 GMT

-- Records the contemplates one chain sends; each capture answers with a whole block, timers run in order.
local function run(lib, offer)
  local asked, queue = {}, {}
  local realCap, realTimer, realSend, realSave, realEcho = M._captureContemplate, tempTimer, send, M._historySave, M.echo
  local realBusy, savedLib = M._fillBusyAt, M.history.boonLibrary
  M._fillBusyAt, M._capturing = nil, false
  M._captureContemplate = function(cb)
    cb(M._parseContemplate({ "Rarity: common", "Some text.", "", '"Q."' }))
  end
  tempTimer = function(_, f) queue[#queue + 1] = f; return #queue end
  send = function(c) local n = c:match("^boon contemplate (.+)$"); if n then asked[#asked + 1] = n end end
  M._historySave = function() end
  M.echo = function() end
  M.history.boonLibrary = lib
  local ok, err = pcall(function()
    M._boonScreenContemplate(offer)
    local guard = 0
    while #queue > 0 and guard < 200 do guard = guard + 1; table.remove(queue, 1)() end
  end)
  local after = M.history.boonLibrary
  M.history.boonLibrary = savedLib
  M._captureContemplate, tempTimer, send, M._historySave, M.echo = realCap, realTimer, realSend, realSave, realEcho
  M._fillBusyAt = realBusy
  if not ok then error(err, 0) end
  return asked, after
end

describe("Season 3 re-contemplate of offered boons (2026-12-19)", function()
  it("a boon contemplated before the season start and offered now is contemplated", function()
    local asked = run({ ["Old Boon"] = { description = "d", contemplatedAt = START - 100 } }, { { name = "Old Boon" } })
    expect(table.concat(asked, ",")).toBe("Old Boon")
  end)

  it("a boon contemplated after the season start is not asked again", function()
    local asked = run({ ["New Boon"] = { description = "d", contemplatedAt = START + 100 } }, { { name = "New Boon" } })
    expect(#asked).toBe(0)
  end)

  it("a never-contemplated boon is still contemplated, and a legacy comboChecked one counts as old", function()
    local asked = run({ ["Never Boon"] = { description = "d" }, ["Legacy Boon"] = { description = "d", comboChecked = true } },
      { { name = "Never Boon" }, { name = "Legacy Boon" } })
    expect(table.concat(asked, ",")).toBe("Never Boon,Legacy Boon")
  end)

  it("the contemplate stamps contemplatedAt at or after the start, so it is not asked again", function()
    local lib = { ["Old Boon"] = { description = "d", contemplatedAt = START - 100 } }
    local asked, after = run(lib, { { name = "Old Boon" } })
    expect(#asked).toBe(1)
    expect(after["Old Boon"].contemplatedAt >= START).toBeTrue()
    local again = run(after, { { name = "Old Boon" } })
    expect(#again).toBe(0)
  end)

  it("mnem boonfill ordering: never first, then pre-season, then this season", function()
    local lib = {
      ["C"] = { description = "d", contemplatedAt = START + 10 },
      ["B"] = { description = "d", contemplatedAt = START - 10 },
      ["A"] = { description = "d" },
    }
    local saved = M.history.boonLibrary
    M.history.boonLibrary = lib
    local gaps = M.boonMetaGaps()
    M.history.boonLibrary = saved
    expect(table.concat(gaps, ",")).toBe("A,B,C")
  end)

  it("a season start announced ahead makes no contemplate stale before it comes (review of v4.7.758)", function()
    local old = M._setSeasonStarts({ { season = 3, at = START }, { season = 4, at = os.time() + 86400 } })
    local ok, asked = pcall(run, { ["New Boon"] = { description = "d", contemplatedAt = START + 100 } }, { { name = "New Boon" } })
    M._setSeasonStarts(old)
    if not ok then error(asked, 0) end
    expect(#asked).toBe(0)
  end)

  it("mnem boonfill 1 takes the oldest contemplate of one rank, not the first on the screen", function()
    local asked, queue = {}, {}
    local real = { M._captureContemplate, tempTimer, send, M._historySave, M.echo, M._fillBusyAt, M.history.boonLibrary,
                   M._offeredNow, ataxiaBasher }
    M._fillBusyAt, M._capturing = nil, false
    M._captureContemplate = function(cb) cb(M._parseContemplate({ "Rarity: common", "Some text.", "", '"Q."' })) end
    tempTimer = function(_, f) queue[#queue + 1] = f; return #queue end
    send = function(c) local n = c:match("^boon contemplate (.+)$"); if n then asked[#asked + 1] = n end end
    M._historySave, M.echo = function() end, function() end
    M.history.boonLibrary = { ["Alpha"] = { description = "d", contemplatedAt = START + 500 },
                              ["Beta"] = { description = "d", contemplatedAt = START + 10 } }
    M._offeredNow = function() return { "Alpha", "Beta" } end
    ataxiaBasher = { inMnemosyne = true }
    local ok, err = pcall(function()
      M.boonFill("1")
      local guard = 0
      while #queue > 0 and guard < 200 do guard = guard + 1; table.remove(queue, 1)() end
    end)
    M._captureContemplate, tempTimer, send, M._historySave, M.echo, M._fillBusyAt, M.history.boonLibrary,
      M._offeredNow, ataxiaBasher = real[1], real[2], real[3], real[4], real[5], real[6], real[7], real[8], real[9]
    if not ok then error(err, 0) end
    expect(table.concat(asked, ",")).toBe("Beta")
  end)

  it("a new run clears the last run's Divinity (review of v4.7.758)", function()
    local realRun, realSave = M.run, M._historySave
    M._historySave = function() end
    M.run = { divinity = 20 }
    local ok, err = pcall(M._resetRun)
    local d = M.run and M.run.divinity
    M.run, M._historySave = realRun, realSave
    if not ok then error(err, 0) end
    expect(d).toBe(nil)
  end)
end)
