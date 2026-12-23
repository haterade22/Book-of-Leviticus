--- test_serpent_secrete_echo.lua -- our "You secrete <venom> and deftly bring <weapon> ..." lines become ONE
--- "(LEVI): [serpent] Secreting Paralysis + Clumsiness" line (serpent/025 + the script serpent/005), and our
--- Serpent attack lines are painted LANDED (highlighting/083). The maintainer, 2026-12-17.
--- Lines are verbatim: kb/raw/logs/ours/2026-11-07_164635_Saibel.log:352-358, :440-449 and :300.
--- Break-backs: delete the merge branch -> the DSTAB test sees two echoes; make 025 return before the script ->
--- the gag test fails; drop a pattern of 083 -> its own-line test fails.

local before = {}
for k, v in pairs(_G) do before[k] = v end
local ok, err = pcall(function()
local L = dofile("src_new/tests/trigger_lib.lua")
local T = "src_new/triggers/levi_ataxia/for_levi/leviticus/"
local GAG = T .. "serpent/025_Secrete_Replace.lua"
local HL = T .. "highlighting/083_Serpent_Own_Attack.lua"
local READER = T .. "633_Weapon_Envenomed.lua"

-- A buffer of rows. The cursor row is where creplace/deleteLine act (as in Mudlet after moveCursor).
local buf, cursor, trigRow, now, painted
local function setup()
  buf, cursor, trigRow, now, painted = {}, 0, 0, 100, {}
  getLineNumber = function() return trigRow end
  getEpoch = function() return now end
  selectCurrentLine = function() end
  moveCursor = function(_, r) cursor = r end
  moveCursorEnd = function() cursor = trigRow end
  creplace = function(text) buf[cursor] = text end
  deleteLine = function() buf[cursor] = nil end
  selectString = function() return 0 end
  fg = function(c) painted.fg = c end
  setBold = function(b) painted.bold = b end
  deselect = function() end
  resetFormat = function() end
  ataxiaTemp = {}
  serpent = nil
  ataxiagui = { style = { TEXT = { body = "NavajoWhite", value = "white" },
    prefix = function(tag) return "(LEVI): [" .. tag .. "] " end } }
  dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/047_Style.lua")  -- the real prefix and leviHighlight
  dofile("src_new/scripts/levi_ataxia/levi/levi_scripts/serpent/005_Secrete_Echo.lua")
  serpent.VENOM_TO_AFF = { curare = "paralysis", xentio = "clumsiness", eurypteria = "recklessness",
    gecko = "slickness", loki = "random" }
end

-- Feed one game line to the 025 trigger the way Mudlet does: the next row, the cursor on it.
local function game(text)
  trigRow = trigRow + 1
  cursor = trigRow
  buf[trigRow] = text
  local m = L.captures(L.patterns(GAG), text)
  if not m then return false end
  matches, line = m, text
  dofile(GAG)
  cursor = trigRow
  return true
end
local function shown()
  local out = {}
  for r = 1, trigRow do if buf[r] then out[#out + 1] = (buf[r]:gsub("<[^>]*>", "")) end end
  return out
end

local function sec(v, w) return "You secrete " .. v .. " and deftly bring " .. (w or "Thoth's fang") ..
  " to your mouth, letting the venom drip upon it." end

describe("the secrete gag: one line per round", function()
  it("a DSTAB's two secretes become one line, in place, before the prick", function()
    setup()
    game("P H: Full")
    game(sec("curare")); game(sec("xentio"))
    game("You quickly prick Saibel with your dirk.")
    local s = shown()
    expect(#s).toBe(3)
    expect(s[2]).toBe("(LEVI): [serpent] Secreting Paralysis + Clumsiness")
    expect(s[3]).toBe("You quickly prick Saibel with your dirk.")
  end)
  it("a flay's single secrete names one affliction (the Scourge line)", function()
    setup()
    game(sec("curare", "Elentari's Scourge"))
    expect(shown()[1]).toBe("(LEVI): [serpent] Secreting Paralysis")
  end)
  it("two rounds make two lines", function()
    setup()
    game(sec("curare")); game(sec("eurypteria")); game("You quickly prick Saibel with your dirk.")
    now = now + 2
    game(sec("curare")); game(sec("gecko")); game("You quickly prick Saibel with your dirk.")
    local s = shown()
    expect(s[1]).toBe("(LEVI): [serpent] Secreting Paralysis + Recklessness")
    expect(s[3]).toBe("(LEVI): [serpent] Secreting Paralysis + Slickness")
    expect(#s).toBe(4)
  end)
  it("a venom with no affliction prints its venom name; an unmapped one falls back to venom_to_aff or its name", function()
    setup()
    game(sec("camus"))
    expect(shown()[1]).toBe("(LEVI): [serpent] Secreting Camus")
    setup(); venom_to_aff = function(v) return v == "larkspur" and "dizziness" or nil end
    game(sec("larkspur")); expect(shown()[1]).toBe("(LEVI): [serpent] Secreting Dizziness")
    venom_to_aff = nil
  end)
  it("any weapon and any venom match; another player's secrete does not", function()
    local p = L.patterns(GAG)
    expect(L.captures(p, sec("kalmia", "a whip of fire")) ~= nil).toBeTrue()
    expect(L.captures(p, "Saibel secretes curare and deftly brings her dirk to her mouth.") == nil).toBeTrue()
    expect(L.captures(p, sec("curare"):sub(1, 60)) ~= nil).toBeTrue() -- the early phrase fits a wrapped first row
  end)
end)

describe("the other readers of the secrete line still fire", function()
  it("633_Weapon_Envenomed matches the same lines, and its body runs with the line text intact", function()
    setup()
    local text = sec("curare")
    expect(L.captures(L.patterns(READER), text) ~= nil).toBeTrue()
    game(text)
    ataxiaTemp.hitCount = 5
    matches, line = L.captures(L.patterns(READER), text), text
    dofile(READER)
    expect(ataxiaTemp.hitCount).toBe(0)
  end)
  it("the only triggers that name the line are 025 and 633 (the old 005/006 are gone)", function()
    local text, readers = sec("curare"), {}
    local p = io.popen('git ls-files -co --exclude-standard src_new/triggers')
    for f in p:lines() do
      if f:match("%.lua$") then
        local okp, pats = pcall(L.patterns, f)
        if okp then
          for _, x in ipairs(pats) do
            local okm, hit = pcall(L.matches, x.pat, x.type, text)
            if not x.pat:lower():find("secrete", 1, true) then okm = false end -- catch-alls (^.*$, game line counter) read every line
            if okm and hit then readers[#readers + 1] = f:match("[^/]+$"); break end
          end
        end
      end
    end
    p:close()
    table.sort(readers)
    expect(table.concat(readers, ",")).toBe("025_Secrete_Replace.lua,633_Weapon_Envenomed.lua")
  end)
end)

describe("our Serpent attack lines are painted LANDED", function()
  local lines = {
    "You quickly prick Saibel with your dirk.",
    "Striking like a snake, you prick Saibel a second time with your dirk.",
    "You flay away Mizik's aura of rebounding defence.",
    "You flay away Crixos's shield defence.",
    "You try to flay a non-existent aura of rebounding from Saibel.",
    "You flay the metallic coating from Saibel.",
    "With your victim exposed, you crack Elentari's Scourge back for a second assault.",
  }
  for _, text in ipairs(lines) do
    it("paints: " .. text, function()
      setup()
      local m = L.captures(L.patterns(HL), text)
      expect(m ~= nil).toBeTrue()
      line = text
      dofile(HL)
      expect(painted.fg).toBe("chartreuse")
      expect(painted.bold).toBe(true)
    end)
  end
  it("leaves the target's and the others' lines alone", function()
    local p = L.patterns(HL)
    expect(L.captures(p, "Saibel quickly pricks you with her dirk.") == nil).toBeTrue()
    expect(L.captures(p, "You are struck by a quickly moving thing.") == nil).toBeTrue()
    expect(L.captures(p, "Saibel flays away your shield defence.") == nil).toBeTrue()
  end)
  it("the real leviHighlight paints a game line chartreuse bold (the prefix of tarGained is not selected)", function()
    setup()
    expect(leviHighlight("landed", "You quickly prick Saibel with your dirk.")).toBeTrue()
    expect(painted.fg).toBe("chartreuse")
  end)
end)
end)
for k in pairs(_G) do if before[k] == nil then _G[k] = nil end end
for k, v in pairs(before) do _G[k] = v end
if not ok then error(err, 0) end
