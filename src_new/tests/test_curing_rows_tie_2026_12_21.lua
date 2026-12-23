--- test_curing_rows_tie_2026_12_21.lua -- paralysis stands alone on the `knights` and `waterlord` curing sets.
--
-- 2026-12-16 (OURS, kb/raw/logs/ours/2026-12-16_085948_Arcturus.log, 296 s on `knights`): paralysis and nausea both stood
-- at 3 on the server, and with both on us the server ate for nausea 13 times of 15 (UNCHECKED). The rows of 011 are laid over the
-- game's own list of each set (kb/raw/live/2026-12-16_curingsets-read.txt), and nothing that is cured by eating may
-- share or beat the priority of paralysis, but for a short list with a reason. What is eaten comes from the game's
-- WHATCURES (kb/raw/live/whatcures.txt). docs/reviews/rca-knights-set-tie-2026-12-21.md

local before = { ataxiaCuringSync = ataxiaCuringSync }

ataxiaCuringSync = nil
dofile("src_new/scripts/levi_ataxia/levi/ataxia/ataxia/011_Curing_Class_Rows.lua")
local ROWS = ataxiaCuringSync.auditRows
ataxiaCuringSync = before.ataxiaCuringSync

local function linesOf(path)
  local f = assert(io.open(path, "r"))
  local out = {}
  for l in f:lines() do out[#out + 1] = (l:gsub("\r$", "")) end
  f:close()
  return out
end

local SETS, set, prio = {}, nil, nil
for _, l in ipairs(linesOf("kb/raw/live/2026-12-16_curingsets-read.txt")) do
  local name = l:match("^##SET (%S+)")
  if name then
    set, prio = {}, nil
    SETS[name] = set
  elseif l:match("^Affs with priority") then
    prio = nil
  elseif set then
    local n, rest = l:match("^(%d+):%s*(.*)$")
    if n then prio, l = tonumber(n), rest end
    if prio then for aff in l:gmatch("[%a]+") do set[aff] = prio end end
  end
end

local EATEN, eaten = {}, 0
for _, l in ipairs(linesOf("kb/raw/live/whatcures.txt")) do
  local aff, how = l:match("^The affliction '([^']+)' is cured by: (.*)$")
  if aff and how:find("Eat ", 1, true) then EATEN[(aff:gsub(" ", ""))] = true; eaten = eaten + 1 end
end

-- The threat matrix (kb/classes/threat-matrix.json) names no give of these for the class: they never compete in that fight.
local NOT_HIS = "the matrix names no give of it for this class"
local ALLOWED = {
  knights = {
    slickness = "a lock piece; the same bloodroot or magnesium cures it",
    scytherus = "it stops nothing, but each relapse is damage; the set's own value, left",
    peace = NOT_HIS, whisperingmadness = NOT_HIS, guilt = NOT_HIS, spiritburn = NOT_HIS, tenderskin = NOT_HIS,
  },
  waterlord = {
    slickness = "a lock piece; the same bloodroot or magnesium cures it",
    scytherus = NOT_HIS, peace = NOT_HIS, whisperingmadness = NOT_HIS, guilt = NOT_HIS, spiritburn = NOT_HIS, tenderskin = NOT_HIS,
    hypochondria = NOT_HIS,
  },
}

-- What shares or beats paralysis on a set with the package's rows applied.
local function rivals(name, rows)
  local have = {}
  for aff, p in pairs(SETS[name]) do have[aff] = p end
  for aff, row in pairs(rows or {}) do have[aff] = row.value end
  local out = {}
  for aff, p in pairs(have) do
    if aff ~= "paralysis" and EATEN[aff] and p <= have.paralysis then out[aff] = p end
  end
  return out, have
end

describe("paralysis stands alone on top of what a class gives by the mouth", function()
  it("the two evidence files read as the game printed them", function()
    local n = 0
    for _ in pairs(SETS) do n = n + 1 end
    expect(n).toBe(21)
    expect(SETS.knights.paralysis).toBe(3)
    expect(SETS.knights.nausea).toBe(3)            -- the tie of the finding
    expect(SETS.knights.asthma).toBe(7)
    expect(SETS.waterlord.paralysis).toBe(4)
    expect(SETS.waterlord.nausea).toBe(4)
    expect(SETS.waterlord.asthma).toBe(3)
    expect(eaten > 40).toBeTrue()
    for _, aff in ipairs({ "paralysis", "nausea", "asthma", "weariness", "stupidity", "slickness" }) do expect(EATEN[aff]).toBeTrue() end
  end)

  for _, name in ipairs({ "knights", "waterlord" }) do
    it(name .. ": nothing eaten shares or beats paralysis, but for the list with reasons", function()
      local out = rivals(name, ROWS[name])
      for aff, p in pairs(out) do
        if not ALLOWED[name][aff] then error(name .. ": " .. aff .. " stands at " .. p .. ", with or before paralysis") end
      end
      for aff in pairs(ALLOWED[name]) do
        if not out[aff] then error(name .. ": the exception " .. aff .. " is not needed any more") end
      end
    end)

    it(name .. ": without the rows the tie is there", function()
      expect(rivals(name, nil).nausea).toBe(SETS[name].nausea)
    end)
  end

  it("asthma stays before what is no lock piece, and after paralysis, on knights", function()
    local _, have = rivals("knights", ROWS.knights)
    expect(have.asthma > have.paralysis).toBeTrue()
    expect(have.asthma <= have.weariness).toBeTrue()
    expect(have.asthma < have.impatience).toBeTrue()
  end)

  it("each row names what the set held at the read", function()
    for name, rows in pairs(ROWS) do
      for aff, row in pairs(rows) do
        local was = tonumber(row.source:match("Was (%d+)$"))
        if was ~= SETS[name][aff] then error(name .. " " .. aff .. ": the source says " .. tostring(was) .. ", the read " .. tostring(SETS[name][aff])) end
      end
    end
  end)
end)
