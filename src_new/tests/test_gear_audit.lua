--- test_gear_audit.lua - Gear Audit summarizer, scoring and table-wrap helpers
-- Covers the pure logic and the layout of every view (what cecho gets); how it looks in the real main window is a live check.

local GEAR_AUDIT = "src_new/scripts/levi_ataxia/levi/levi_scripts/gear_system/001_Gear_Audit.lua"

-- The file registers event handlers at load; the mock supplies those stubs.
dofile(GEAR_AUDIT)

--------------------------------------------------------------------------------
-- wrapText
--------------------------------------------------------------------------------

describe("gearAudit.wrapText", function()
  it("returns a single line when the text fits", function()
    local lines = gearAudit.wrapText("+7% Dmg", 40)
    expect(#lines).toBe(1)
    expect(lines[1]).toBe("+7% Dmg")
  end)

  it("wraps on word boundaries without exceeding the width", function()
    local text = "Your attacks will deal 20% bonus damage to denizens"
    local lines = gearAudit.wrapText(text, 20)
    expect(#lines).toBeGreaterThan(1)
    for _, l in ipairs(lines) do
      expect(#l <= 20).toBeTrue()
    end
    expect(table.concat(lines, " ")).toBe(text)
  end)

  it("fills a line exactly at the width boundary", function()
    -- "abcde fghij" is exactly 11 chars
    local lines = gearAudit.wrapText("abcde fghij", 11)
    expect(#lines).toBe(1)
    local tight = gearAudit.wrapText("abcde fghij", 10)
    expect(#tight).toBe(2)
  end)

  it("hard-splits a word longer than the column", function()
    local lines = gearAudit.wrapText("supercalifragilistic", 6)
    expect(#lines).toBe(4)
    expect(lines[1]).toBe("superc")
    expect(table.concat(lines, "")).toBe("supercalifragilistic")
  end)

  it("keeps preceding text when a hard-split word follows", function()
    local lines = gearAudit.wrapText("hi supercalifragilistic", 6)
    expect(lines[1]).toBe("hi")
    expect(lines[2]).toBe("superc")
  end)

  it("returns one empty line for empty or nil input", function()
    expect(#gearAudit.wrapText("", 20)).toBe(1)
    expect(gearAudit.wrapText("", 20)[1]).toBe("")
    expect(#gearAudit.wrapText(nil, 20)).toBe(1)
  end)
end)

--------------------------------------------------------------------------------
-- The display (2026-12-17): the layout of every view. The rules are in the gear-audit README,
-- "How the display reads". Each test below was broken back once: see the CHANGELOG entry.
--------------------------------------------------------------------------------

local function shown(fn)
  -- What a command prints, as colour-tagged text and as plain lines. Restores cecho/echo/send.
  local keep = { cecho = cecho, echo = echo, decho = decho, send = send }
  local out, sent = {}, {}
  cecho = function(t) out[#out + 1] = t end
  echo, decho = cecho, cecho
  send = function(c) sent[#sent + 1] = c end
  local ok, err = pcall(fn)
  cecho, echo, decho, send = keep.cecho, keep.echo, keep.decho, keep.send
  if not ok then error(err, 2) end
  local raw = table.concat(out)
  local lines = {}
  for ln in (raw:gsub("<[%w_]+>", "") .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = ln end
  return raw, lines, sent
end

local function gearOf(over)
  local g = { id = 100, name = "Test boots", slot = "feet", rarity = "common", set = "Test Set", setCode = "test",
    monthsLeft = 20, monthsMax = 60, worn = false, status = "unequipped", listEffect = "celerity 1",
    effects = { "While you have any amount of stored battlerage, increases your celerity by 1.",
                "This effect requires you to be within an underground environment." } }
  for k, v in pairs(over or {}) do g[k] = v end
  return g
end

local LONG = "When struck by a denizen in the deepest rooms of the tower, you have a chance to be amazed by a very long "
  .. "sentence that no pattern knows and that must reach the player word for word, however long it is."

-- A small audit: summarised effects, a raw one, a worn piece, a trinket with no set, a piece with no effects.
local function withAudit(fn)
  local keepData, keepAudit, keepWidth = gearAudit.data, gearAudit.audit, gearAudit.config.display.width
  gearAudit.data = {
    [5]     = gearOf({ id = 5, slot = "head", worn = true, rarity = "rare", monthsLeft = 134, monthsMax = 155,
                       effects = { "Your attacks will deal an additional 7% damage." }, listEffect = "damage 7%" }),
    [24885] = gearOf({ id = 24885, slot = "chest", effects = { "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more." } }),
    [1273]  = gearOf({ id = 1273, slot = "hands", set = "Zeta Set", effects = { LONG }, listEffect = "amazed" }),
    [126]   = gearOf({ id = 126 }),
    [7]     = gearOf({ id = 7, slot = "trinket", set = nil, effects = { "Your attacks will deal an additional 4% damage as poison." } }),
    [8]     = gearOf({ id = 8, slot = "head", effects = {}, listEffect = "mystery 3%" }),
  }
  gearAudit.audit = { complete = true, misses = 0 }
  gearAudit.config.display.width = 110
  local ok, err = pcall(fn)
  gearAudit.data, gearAudit.audit, gearAudit.config.display.width = keepData, keepAudit, keepWidth
  if not ok then error(err, 0) end
end

-- One piece that goes, one that waits, one under the junk tag, and the one that stays.
local function planOf(id, keeper, set)
  local gear, stays = gearAudit.data[id], gearAudit.data[keeper]
  local function sc() return { gear = gear, keeper = stays, slot = "feet", set = gear.set, score = 4, bisScore = 8, worth = 13, category = gearAudit.CATEGORIES[1] } end
  return { go = { sc() }, wait = { sc() }, junk = { sc() }, outside = { gear }, kept = { { gear = gear, why = "with an effect that LEVI cannot score" } },
    named = { { gear = gear, why = "the best of its kind in its set, slot and category" } }, count = 3, blocked = true, filter = set,
    held = { ["equipped"] = 1 }, better = { { gear = gear, worn = stays } }, stay = 1,
    have = 990, cap = 999, goWorth = 13, junkWorth = 13, waitWorth = 13, total = 1016, tooMuch = true }
end

local function dataRows(lines)
  -- The rows of the list: they start with a worn mark or a space, then the id.
  local rows = {}
  for _, ln in ipairs(lines) do
    local mark, id = ln:match("^([%* ])%s*(%d+)%s%s")
    if id then rows[#rows + 1] = { ln = ln, id = id } end
  end
  return rows
end

describe("the display: every command renders", function()
  it("each view prints something, in pure ASCII, within the width of a row", function()
    withAudit(function()
      for _, cmd in ipairs({ "show", "set test", "slot head", "effect celerity", "detail 126", "detail 8", "bis", "bis head",
                             "cat", "score 24885", "score 8", "help", "status", "set nothing", "slot", "bis wings" }) do
        local raw, lines = shown(function() gearAudit.command(cmd) end)
        expect(#lines > 0 and raw ~= "").toBeTrue()
        expect(raw:find("[\128-\255]") == nil).toBeTrue()
        for _, ln in ipairs(lines) do
          if #ln > 110 then error(cmd .. ": a line of " .. #ln .. " characters: " .. ln) end
        end
      end
    end)
  end)

  it("the junk view and the pinned width", function()
    withAudit(function()
      local raw, lines = shown(function() gearAudit.showScrap(planOf(126, 5, ("a"):rep(40))) end)
      expect(raw:find("[\128-\255]") == nil).toBeTrue()
      expect(raw).toContain("TEST SET -- FEET, DAMAGE")
      for _, ln in ipairs(lines) do if #ln > 110 then error("a line of " .. #ln .. ": " .. ln) end end
      gearAudit.config.display.width = 100
      for _, cmd in ipairs({ "show", "bis", "cat" }) do
        local _, ls = shown(function() gearAudit.command(cmd) end)
        for _, ln in ipairs(ls) do expect(#ln <= 100).toBeTrue() end
      end
    end)
  end)

  it("the headline of a view is a leviEcho line with the gear tag and the count", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("show") end)
      expect(lines[2]:find("^%(LEVI%): %[gear%] GEAR LIST %-%- 6 pieces") ~= nil).toBeTrue()
      local _, one = shown(function() gearAudit.command("set zeta") end)
      expect(one[2]).toContain("set 'zeta': 1 of 6 pieces")
    end)
  end)
end)

describe("the display: the list is a table that lines up", function()
  it("the id, the score and the effect end and start in the same columns on every row", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("show") end)
      local rows = dataRows(lines)
      expect(#rows).toBe(6)
      local header
      for _, ln in ipairs(lines) do if ln:find("EFFECT", 1, true) then header = ln end end
      local idEnd = header:find("ID", 1, true) + 1
      local scoreEnd = header:find("SCORE", 1, true) + 4
      local effectCol = header:find("EFFECT", 1, true)
      for _, r in ipairs(rows) do
        expect(r.ln:find(r.id, 1, true) + #r.id - 1).toBe(idEnd)
        -- the score (or the "-") ends on the SCORE column; the effect or its "?" starts two columns later
        expect(r.ln:sub(scoreEnd + 1, scoreEnd + 1)).toBe(" ")
        expect(r.ln:sub(scoreEnd, scoreEnd) ~= " ").toBeTrue()
        expect(r.ln:sub(effectCol, effectCol) ~= " ").toBeTrue()
      end
    end)
  end)

  it("a piece whose effect gives no points shows a dash, not 0.0", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("show") end)
      for _, r in ipairs(dataRows(lines)) do
        if r.id == "1273" then expect(r.ln:find(" %- %?") ~= nil).toBeTrue() end
        if r.id == "24885" then expect(r.ln:find("230.0", 1, true) ~= nil).toBeTrue() end
      end
    end)
  end)

  it("a worn piece has the star, the others none, and the blocks are the sets", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("show") end)
      local rows = dataRows(lines)
      local stars = 0
      for _, r in ipairs(rows) do if r.ln:sub(1, 1) == "*" then stars = stars + 1 end end
      expect(stars).toBe(1)
      local text = table.concat(lines, "\n")
      expect(text).toContain("ZETA SET 1")
      expect(text).toContain("TEST SET 4")
      expect(text).toContain("TRINKETS (NO SET) 1")
      expect(text:find("TEST SET") < text:find("ZETA SET")).toBeTrue()
      expect(text:find("ZETA SET") < text:find("TRINKETS")).toBeTrue() -- the pieces with no set come last, whatever the name sorts to
    end)
  end)
end)

describe("the display never cuts an effect without saying so", function()
  it("an effect with no short form is printed whole, behind a gold question mark", function()
    withAudit(function()
      for _, cmd in ipairs({ "show", "bis", "cat" }) do
        local raw, lines = shown(function() gearAudit.command(cmd) end)
        if cmd ~= "cat" then -- the cat view lists only pieces that score
          local flat = {}
          for _, ln in ipairs(lines) do flat[#flat + 1] = (ln:gsub("^%s*%d*%s*[%a/%.%-]*%s*", "")) end
          local words = {}
          for w in LONG:gmatch("%S+") do words[#words + 1] = w end
          local seen = table.concat(lines, " ")
          local pos = 1
          for _, w in ipairs(words) do
            local a, b = seen:find(w, pos, true)
            if not a then error(cmd .. ": the word '" .. w .. "' is missing from the effect") end
            pos = b + 1
          end
          expect(raw).toContain("<gold>?")
        end
      end
    end)
  end)

  it("a piece with no probe shows the list's phrase and says so", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("show") end)
      expect(table.concat(lines, "\n")).toContain("mystery 3% (list only)")
    end)
  end)

  it("the detail view holds every sentence of the game, wrapped and never cut", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("detail 1273") end)
      local seen = table.concat(lines, " "):gsub("%s+", " ")
      local want = LONG:gsub("%s+", " ")
      expect(seen:find(want:sub(1, 60), 1, true) ~= nil or seen:find("When struck by a denizen", 1, true) ~= nil).toBeTrue()
      -- every word, in order
      local pos = 1
      for w in want:gmatch("%S+") do
        local a, b = seen:find(w, pos, true)
        if not a then error("the detail view lost the word '" .. w .. "'") end
        pos = b + 1
      end
      local _, two = shown(function() gearAudit.command("detail 126") end)
      local t = table.concat(two, " ")
      expect(t).toContain("increases your celerity by 1.")
      expect(t).toContain("underground environment.")
    end)
  end)

  it("a short form that repeats the stored-battlerage clause is trimmed, never one that has no twin", function()
    local g = gearOf({ effects = { "While you have any amount of stored battlerage, increases your celerity by 1.",
                                   "This effect requires you to be within an underground environment." } })
    local brief, raw = gearAudit.briefEffect(g)
    expect(brief).toBe("Celerity +1 w/BR (Underground)")
    expect(raw).toBe(false)
    local only = gearOf({ effects = { "While you have any amount of stored battlerage, your endurance will regenerate 16% faster." } })
    expect(gearAudit.briefEffect(only)).toBe("w/BR: your endurance will regenerate 16% faster")
    local unknown = gearOf({ effects = { LONG } })
    local text, isRaw = gearAudit.briefEffect(unknown)
    expect(text).toBe(LONG)
    expect(isRaw).toBeTrue()
  end)

  it("an afflict chance does not print its tail as '2% the'", function()
    local s = gearAudit.summarizeEffect({ "When struck by a denizen, you have a 2% chance to afflict them with the weakness affliction. "
      .. "This effect has a 20 second cooldown before it can trigger again." })
    expect(s:find("2%% the") == nil).toBeTrue()
    expect(s).toContain("weakness")
  end)
end)

describe("the display: the best-in-slot and score views", function()
  it("the BiS view names the set once, tags the rank in words and ends with the legend and the next commands", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("bis") end)
      local text = table.concat(lines, "\n")
      expect(text).toContain("BiS")
      expect(text).toContain("best overall 5")
      expect(text).toContain("worn")
      expect(text).toContain("Next: gearaudit score ID")
      -- the set's name stands once per block, never on each row
      local _, n = text:gsub("TEST SET", "")
      expect(n).toBe(3) -- head (two pieces, one block), chest and feet
    end)
  end)

  it("the score view lists the stats in columns and shows the multiplier that was applied", function()
    withAudit(function()
      local _, lines = shown(function() gearAudit.command("score 126") end)
      local text = table.concat(lines, "\n")
      expect(text).toContain("STAT")
      expect(text).toContain("MULT")
      expect(text).toContain("points x0.5")
      expect(text).toContain("TOTAL")
    end)
  end)
end)

describe("the display: text of the player and of the game is safe in an echo", function()
  it("a '<' in a set, a name or a filter starts no colour tag, in every view", function()
    withAudit(function()
      gearAudit.data[126].set = "Bad <red>Set"
      gearAudit.data[126].name = "Bad <red>Name"
      gearAudit.data[5].set = "Bad <red>Set"
      for _, cmd in ipairs({ "show", "set <red>", "bis", "cat", "detail 126", "score 126", "slot <red>", "effect <red>" }) do
        local raw = shown(function() gearAudit.command(cmd) end)
        expect(raw:lower():find("bad <red>", 1, true) == nil).toBeTrue()
        expect(raw:lower():find("<red>", 1, true) == nil).toBeTrue()
      end
      local raw = shown(function()
        gearAudit.showScrap(planOf(126, 5))
      end)
      expect(raw:lower():find("<red>", 1, true) == nil).toBeTrue()
    end)
  end)

  it("a long filter and all eleven slots stay inside one row", function()
    withAudit(function()
      local long = string.rep("x", 90)
      for _, cmd in ipairs({ "set " .. long, "slot " .. long, "effect " .. long, "bis " .. long }) do
        local _, lines = shown(function() gearAudit.command(cmd) end)
        for _, ln in ipairs(lines) do
          if #ln > 110 then error(cmd:sub(1, 12) .. ": a line of " .. #ln .. ": " .. ln) end
        end
      end
      local n = 0
      for _, slot in ipairs({ "head", "chest", "arms", "hands", "waist", "legs", "feet", "back", "neck", "ring", "trinket" }) do
        n = n + 1
        gearAudit.data[1000 + n] = gearOf({ id = 1000 + n, slot = slot, set = "Set " .. n })
      end
      local _, lines = shown(function() gearAudit.command("bis " .. long) end)
      expect(table.concat(lines, "\n")).toContain("Slots: head, chest, arms, hands, waist, legs, feet, back, neck, ring, trinket")
      for _, cmd in ipairs({ "bis", "show", "cat" }) do
        local _, ls = shown(function() gearAudit.command(cmd) end)
        for _, ln in ipairs(ls) do expect(#ln <= 110).toBeTrue() end
      end
    end)
  end)
end)

describe("the display: one colour, one meaning", function()
  it("the BiS tag is white (the word says it); green stays the worn star", function()
    withAudit(function()
      local raw = shown(function() gearAudit.command("bis") end)
      expect(raw:find("<white>BiS", 1, true) ~= nil).toBeTrue()
      expect(raw:find("<green>BiS", 1, true) == nil).toBeTrue()
      expect(raw:find("<green>*", 1, true) ~= nil).toBeTrue()
    end)
  end)
end)

describe("the score view's multiplier is the one calculateScore applies", function()
  local cases = {
    { "battlerage share, no place", { "Your battlerage does an odd thing for you.", "This effect requires calm." }, "points x0.7" },
    { "a place outranks the battlerage share", { "While you have any amount of stored battlerage, your hat will sing 16% faster.",
      "This effect requires you to be within an underground environment." }, "points x0.5" },
  }
  for _, c in ipairs(cases) do
    it(c[1] .. " (an empty breakdown)", function()
      withAudit(function()
        gearAudit.data[77] = gearOf({ id = 77, effects = c[2] })
        local _, breakdown = gearAudit.scoreItem(77)
        expect(#breakdown).toBe(0)
        local _, lines = shown(function() gearAudit.command("score 77") end)
        expect(table.concat(lines, "\n")).toContain(c[3])
      end)
    end)
  end
end)

describe("scrap SET and set <name> match the same way", function()
  it("a '(' in the word is plain text for both", function()
    withAudit(function()
      gearAudit.data[126].set = "Odd (Set"
      local ok = pcall(function() gearAudit.getBisBySlot("(") end)
      expect(ok).toBeTrue()
      local by = gearAudit.getBisBySlot("(")
      local n = 0
      for _, items in pairs(by) do n = n + #items end
      expect(n).toBe(1)
      local _, lines = shown(function() gearAudit.command("set (") end)
      expect(table.concat(lines, "\n")).toContain("set '(': 1 of 6 pieces")
    end)
  end)
end)

describe("the display through the real leviEcho (047_Style.lua)", function()
  it("a headline carries the prefix and the gear tag from the style module", function()
    local keep = leviEcho
    local ok, err = pcall(function()
      dofile("src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/047_Style.lua")
      expect(type(leviEcho)).toBe("function")
      withAudit(function()
        local raw, lines = shown(function() gearAudit.command("show") end)
        expect(lines[2]:find("^%(LEVI%): %[gear%] GEAR LIST %-%- 6 pieces") ~= nil).toBeTrue()
        expect(raw).toContain("[gear]")
        expect(raw:find("[\128-\255]") == nil).toBeTrue()
      end)
    end)
    leviEcho = keep
    if not ok then error(err, 0) end
  end)
end)

describe("a save from before the probe (no rarity, set or months) goes through every view", function()
  it("renders each command, never errors, and says '?' where it does not know", function()
    local keepData, keepAudit, keepWidth = gearAudit.data, gearAudit.audit, gearAudit.config.display.width
    gearAudit.data = {
      [1] = { id = 1, slot = "head", effects = { "Your attacks will deal an additional 3% damage." } },
      [2] = { id = 2, effects = { LONG } },
      [3] = { id = 3, slot = "feet" },
      [4] = { id = 4, slot = "hands", effects = {}, listEffect = "celerity 1" },
    }
    gearAudit.audit = { complete = true, misses = 0 }
    gearAudit.config.display.width = 110
    local ok, err = pcall(function()
      for _, cmd in ipairs({ "show", "set x", "slot head", "effect damage", "detail 1", "detail 2", "detail 3", "bis", "bis head",
                             "cat", "score 1", "score 2", "score 3", "score 4", "help", "status" }) do
        local raw, lines = shown(function() gearAudit.command(cmd) end)
        expect(raw ~= "").toBeTrue()
        for _, ln in ipairs(lines) do
          if #ln > 110 then error(cmd .. ": a line of " .. #ln) end
        end
      end
      shown(function() gearAudit.showScrap(planOf(3, 1)) end)
      local _, lines = shown(function() gearAudit.command("show") end)
      expect(table.concat(lines, "\n")).toContain("?/?")
    end)
    gearAudit.data, gearAudit.audit, gearAudit.config.display.width = keepData, keepAudit, keepWidth
    if not ok then error(err, 0) end
  end)
end)

--------------------------------------------------------------------------------
-- consoleWidth
--------------------------------------------------------------------------------

describe("gearAudit.consoleWidth", function()
  it("honours a pinned width", function()
    gearAudit.config.display.width = 90
    expect(gearAudit.consoleWidth()).toBe(90)
    gearAudit.config.display.width = nil
  end)

  it("falls back when getColumnCount is unavailable", function()
    expect(gearAudit.consoleWidth()).toBe(gearAudit.config.display.fallback)
  end)
end)

--------------------------------------------------------------------------------
-- summarizeEffect - existing patterns still work
--------------------------------------------------------------------------------

describe("gearAudit.summarizeEffect - existing patterns", function()
  it("summarizes additional damage", function()
    expect(gearAudit.summarizeEffect({"Your attacks will deal an additional 7% damage."}))
      .toBe("+7% Dmg")
  end)

  it("summarizes celerity with battlerage condition", function()
    local s = gearAudit.summarizeEffect({
      "While you have stored battlerage, this increases your celerity by 2.",
      "This requires you to have battlerage.",
    })
    expect(s).toContain("Celerity +2 w/BR")
    expect(s).toContain("(Battlerage)")
  end)

  it("does not swallow following sentences in the ignore-resistance pattern", function()
    local s = gearAudit.summarizeEffect({
      "Your attacks ignore 8% of a denizen's physical blunt resistance.",
      "Your attacks will deal 12% bonus damage to denizens.",
    })
    expect(s).toContain("Ignore 8% Phys blunt")
    -- the greedy (.+) regression pulled the whole second sentence into the type
    expect(s:find("resistance%.") == nil).toBeTrue()
  end)

  it("keeps the full chance-effect clause", function()
    local s = gearAudit.summarizeEffect({
      "When struck, you have a 5% chance to trigger a defence when one is stripped.",
    })
    expect(s).toContain("trigger a defence when one is stripped")
  end)
end)

--------------------------------------------------------------------------------
-- summarizeEffect - new patterns
--------------------------------------------------------------------------------

describe("gearAudit.summarizeEffect - new patterns", function()
  local cases = {
    {"Your attacks will deal 20% bonus damage to denizens.", "+20% Bonus Dmg"},
    {"Your attacks will generate 16% more rage.", "+16% Rage Gen"},
    {"Causes you to generate 10% less rage.", "-10% Rage Gen"},
    {"Your battlerage abilities will deal 18% more damage.", "+18% BR Dmg"},
    {"Your battlerage abilities will generate 12% more rage.", "+12% BR Rage"},
    {"Increases the damage of your critical hits by 14%.", "+14% Crit Dmg"},
    {"Increases your chance to deal a critical hit by 9%.", "+9% Crit Chance"},
    {"You will lose 5% less experience upon death.", "-5% XP Loss"},
  }

  for _, case in ipairs(cases) do
    it("summarizes: " .. case[1], function()
      expect(gearAudit.summarizeEffect({case[1]})).toContain(case[2])
    end)
  end

  -- REQUIREMENT CHANGED v4.7.226: the label is now COMPACT rather than the game's full
  -- sentence -- these rows were long enough to wrap every crit item onto two lines in the
  -- audit table, and the column exists to be scanned. The effect is still tagged from its own
  -- wording, so lifesteal is never mislabelled as a DoT.
  it("tags an on-crit lifesteal clause without calling it a DoT", function()
    expect(gearAudit.summarizeEffect({"When you critically strike, 16% of the damage is returned as health."}))
      .toBe("Crit: 16% as health")
  end)

  it("labels a stored-battlerage clause", function()
    expect(gearAudit.summarizeEffect({"While you have any amount of stored battlerage, your health is boosted."}))
      .toContain("w/BR:")
  end)

  it("labels a bleed clause", function()
    expect(gearAudit.summarizeEffect({"When sustaining bleeding from your attacks, denizens take 8% more damage."}))
      .toContain("Bleed:")
  end)

  it("prefers the rage penalty over the bonus form", function()
    local s = gearAudit.summarizeEffect({"Causes you to generate 13% less rage."})
    expect(s).toContain("-13% Rage Gen")
    expect(s:find("+13") == nil).toBeTrue()
  end)
end)

--------------------------------------------------------------------------------
-- summarizeEffect - fallback
--------------------------------------------------------------------------------

describe("gearAudit.summarizeEffect - fallback", function()
  it("returns the full raw text with no truncation marker", function()
    local raw = "Your journey through the Halls of the Dead is measurably shorter than it once was."
    local s = gearAudit.summarizeEffect({raw})
    expect(s).toBe(raw)
    expect(s:find("%.%.$") == nil).toBeTrue()
  end)

  it("joins every raw effect line", function()
    local s = gearAudit.summarizeEffect({"Line one of nonsense.", "Line two of nonsense."})
    expect(s).toContain("Line one of nonsense.")
    expect(s).toContain("Line two of nonsense.")
  end)

  it("returns empty string for no effects", function()
    expect(gearAudit.summarizeEffect({})).toBe("")
    expect(gearAudit.summarizeEffect(nil)).toBe("")
  end)
end)

--------------------------------------------------------------------------------
-- scoreEffect / calculateScore
--------------------------------------------------------------------------------

describe("gearAudit.scoreEffect - new stats", function()
  it("extracts bonus damage", function()
    expect(gearAudit.scoreEffect({"Your attacks will deal 23% bonus damage to denizens."}).bonusDmgPct)
      .toBe(23)
  end)

  it("extracts crit damage and crit chance", function()
    expect(gearAudit.scoreEffect({"Increases the damage of your critical hits by 14%."}).critDmgPct).toBe(14)
    expect(gearAudit.scoreEffect({"Increases your chance to deal a critical hit by 9%."}).critChancePct).toBe(9)
  end)

  it("extracts battlerage damage and rage generation", function()
    expect(gearAudit.scoreEffect({"Your battlerage abilities will deal 18% more damage."}).brDmgPct).toBe(18)
    expect(gearAudit.scoreEffect({"Your battlerage abilities will generate 12% more rage."}).brRageGenPct).toBe(12)
    expect(gearAudit.scoreEffect({"Your attacks will generate 16% more rage."}).rageGenPct).toBe(16)
  end)

  it("scores a rage penalty negatively", function()
    expect(gearAudit.scoreEffect({"Causes you to generate 10% less rage."}).rageGenPct).toBe(-10)
  end)

  it("only scores bleed when a number is present", function()
    expect(gearAudit.scoreEffect({"When sustaining bleeding from your attacks, denizens take 8% more damage."}).bleedDmgPct)
      .toBe(8)
    expect(gearAudit.scoreEffect({"When sustaining bleeding from your attacks, denizens flee."}).bleedDmgPct)
      .toBeNil()
  end)
end)

describe("gearAudit.calculateScore - new stats", function()
  it("gives bonus damage the same weight as additional damage", function()
    local bonus = gearAudit.calculateScore(gearAudit.scoreEffect(
      {"Your attacks will deal 10% bonus damage to denizens."}))
    local additional = gearAudit.calculateScore(gearAudit.scoreEffect(
      {"Your attacks will deal an additional 10% damage."}))
    expect(bonus).toBe(additional)
  end)

  it("lists new stats in the breakdown", function()
    local _, breakdown = gearAudit.calculateScore(gearAudit.scoreEffect(
      {"Increases the damage of your critical hits by 14%."}))
    expect(#breakdown).toBe(1)
    expect(breakdown[1].stat).toBe("Crit Damage")
    expect(breakdown[1].points).toBeGreaterThan(0)
  end)

  it("subtracts points for a rage penalty", function()
    local score = gearAudit.calculateScore(gearAudit.scoreEffect(
      {"Causes you to generate 10% less rage."}))
    expect(score).toBeLessThan(0)
  end)

  it("still applies the battlerage conditional multiplier", function()
    local w = gearAudit.config.bisWeights
    local scored = gearAudit.scoreEffect({
      "Your battlerage abilities will deal 10% more damage.",
      "This requires you to have stored battlerage.",
    })
    expect(scored.brCondition).toBeTrue()
    local score = gearAudit.calculateScore(scored)
    expect(score).toBe(10 * w.brDmgPct * w.brMult)
  end)

  it("still applies the location conditional multiplier", function()
    local w = gearAudit.config.bisWeights
    local scored = gearAudit.scoreEffect({
      "Your attacks will deal 10% bonus damage to denizens.",
      "This requires you to be within an underground location.",
    })
    expect(scored.conditional).toBeTrue()
    local score = gearAudit.calculateScore(scored)
    expect(score).toBe(10 * w.bonusDmgPct * w.conditionalMult)
  end)
end)

--------------------------------------------------------------------------------
-- Previously UNSCORED effect families (v4.7.226)
--------------------------------------------------------------------------------
-- Found by scoring the user's real 178-item audit: "your battlerage abilities will cool down
-- X% faster" had NO pattern anywhere in the file, and the crit-on-strike DoT was recognised by
-- the summariser but had no scoring stat. Both therefore scored ZERO -- so ~35 of 178 items
-- ranked below a +1% crit trinket, fell outside keepPerSet, and would have been listed by
-- `gearaudit scrap`, which destroyed gear until 2026-12-15 (now it marks it as junk).

describe("battlerage cooldown is scored", function()
  local w = gearAudit.config.bisWeights

  it("scores the reduction rather than ignoring it", function()
    local scored = gearAudit.scoreEffect({ "Your battlerage abilities will cool down 21% faster." })
    expect(scored.brCooldownPct).toBe(21)
    expect(gearAudit.calculateScore(scored)).toBe(21 * w.brCooldownPct)
  end)

  -- The Mnemosyne clause is NAMED but deliberately NOT discounted: every other condition here
  -- is a place you pass through, whereas the tower is where this character bashes, so applying
  -- conditionalMult would under-rate the gear precisely where it is worn.
  it("names the Mnemosyne restriction without discounting it", function()
    local scored = gearAudit.scoreEffect({
      "Your battlerage abilities will cool down 21% faster. This effect persists only within the waters of the Mnemosyne." })
    expect(scored.condition).toBe("Mnemosyne")
    expect(scored.conditional).toBe(nil)
    expect(gearAudit.calculateScore(scored)).toBe(21 * w.brCooldownPct)
  end)

  -- The last unscored family in the Mnemosyne set: ~11 head pieces offered only mana regen and
  -- ranked at zero. Denizen-type resistance ("+6% vs priest") turned out to be scored already
  -- -- an earlier probe of mine used the wrong wording and wrongly accused it.
  it("scores mana regen, below HP regen but not at zero", function()
    local scored = gearAudit.scoreEffect({
      "While you have any amount of stored battlerage, your mana will regenerate 42% faster." })
    expect(scored.manaRegenPct).toBe(42)
    expect(gearAudit.calculateScore(scored)).toBe(42 * w.manaRegenPct)
    expect(w.manaRegenPct < w.hpRegenPct).toBeTrue()
  end)

  it("still scores denizen-type resistance (it always did)", function()
    local scored = gearAudit.scoreEffect({ "You gain 6% resistance against priest denizens." })
    expect(gearAudit.calculateScore(scored)).toBe(6 * w.resistPct)
  end)

  it("scores the crit-on-strike DoT the summariser already recognised", function()
    local scored = gearAudit.scoreEffect({
      "When you critically strike, 17% of the damage will be dealt as an additional DoT over the next few seconds." })
    expect(scored.critDotPct).toBe(17)
    expect(gearAudit.calculateScore(scored)).toBe(17 * w.critDotPct)
  end)
end)

--------------------------------------------------------------------------------
-- Compact summaries
--------------------------------------------------------------------------------
-- These three used to splice the game's own clause onto a label -- "Bleed: a denizen, you will
-- automatically clot 18% of it" -- which is ungrammatical AND long enough to wrap every such
-- row onto two lines. The column exists to be scanned.

describe("effect summaries are compact", function()
  local function sum(text)
    return gearAudit.summarizeEffect({ text })
  end

  it("compacts the auto-clot clause", function()
    expect(sum("When sustaining bleeding from a denizen, you will automatically clot 18% of it."))
      .toBe("Auto-clot 18%")
  end)

  it("compacts the execute clause", function()
    expect(sum("When striking a denizen below a third of their health, you deal 11% bonus damage."))
      .toBe("Execute +11%")
  end)

  it("compacts the crit DoT clause", function()
    expect(sum("When you critically strike, 17% of the damage will be dealt as an additional DoT over the next few seconds."))
      .toBe("Crit: 17% as DoT")
  end)

  -- Was not summarised AT ALL, so the full two-sentence effect printed verbatim -- the single
  -- biggest cause of wrapping across ~20 chest pieces.
  it("summarises battlerage cooldown, and marks the Mnemosyne restriction", function()
    expect(sum("Your battlerage abilities will cool down 19% faster. This effect persists only within the waters of the Mnemosyne."))
      .toBe("BR cooldown -19% (Mnem)")
    expect(sum("Your battlerage abilities will cool down 11% faster.")).toBe("BR cooldown -11%")
  end)
end)

--------------------------------------------------------------------------------
-- Best in slot PER CATEGORY
--------------------------------------------------------------------------------
-- User: "Best damage, rage generation, defensive stuff, etc per slot." The single-score BiS
-- hid the real decision: one chest slot holds three genuinely different pieces, and collapsing
-- them into one number says which the WEIGHTS prefer, not which to wear.

describe("gearAudit.bisByCategory", function()
  -- The user's own chest and feet items, verbatim.
  local function fixture()
    gearAudit.data = {
      [20271] = { slot = "chest", effects = { "Your attacks will deal 23% bonus damage." } },
      [15772] = { slot = "chest", effects = { "Your attacks will generate 16% more rage." } },
      [21121] = { slot = "chest", effects = {
        "Your battlerage abilities will cool down 21% faster. This effect persists only within the waters of the Mnemosyne." } },
      [1435]  = { slot = "chest", effects = { "Your battlerage abilities will cool down 20% faster." } },
      [16085] = { slot = "feet",  effects = {
        "When sustaining bleeding from a denizen, you will automatically clot 24% of it." } },
    }
  end

  it("names a different winner per category in the same slot", function()
    fixture()
    local bis = gearAudit.bisByCategory(3)
    expect(bis.chest.damage[1].id).toBe(20271)  -- +23% bonus damage
    expect(bis.chest.rage[1].id).toBe(21121)    -- -21% BR cooldown beats -20% and +16% rage
    -- ...and the damage piece is NOT a rage candidate at all, nor the reverse.
    for _, it in ipairs(bis.chest.rage) do expect(it.id ~= 20271).toBeTrue() end
    for _, it in ipairs(bis.chest.damage) do expect(it.id ~= 15772).toBeTrue() end
  end)

  it("only lists an item under a category it actually contributes to", function()
    fixture()
    local bis = gearAudit.bisByCategory(3)
    expect(bis.chest.defence).toBe(nil)         -- no chest piece is defensive
    expect(bis.feet.defence[1].id).toBe(16085)  -- auto-clot is defensive, not damage
    expect(bis.feet.damage).toBe(nil)
  end)

  it("caps each category at topN and sorts descending", function()
    fixture()
    local bis = gearAudit.bisByCategory(1)
    expect(#bis.chest.rage).toBe(1)
    expect(bis.chest.rage[1].id).toBe(21121)
  end)

  -- A category score is a strict SUBSET of the total, so the parts can never exceed the whole.
  -- Two implementations of the same sum drift; this is what catches it if they ever do.
  it("category scores sum to no more than the item total", function()
    fixture()
    for _, gear in pairs(gearAudit.data) do
      local scored = gearAudit.scoreEffect(gear.effects)
      local total = gearAudit.calculateScore(scored)
      local parts = 0
      for _, cat in ipairs(gearAudit.CATEGORIES) do
        parts = parts + gearAudit.categoryScore(scored, cat.key)
      end
      expect(parts <= total + 0.001).toBeTrue()
    end
  end)
end)


--------------------------------------------------------------------------------
-- THE INVARIANT: summarised implies scored (v4.7.227)
--------------------------------------------------------------------------------
-- The crit-DoT bug existed because the SUMMARISER recognised an effect and the SCORER did
-- not. Nothing was wrong with either in isolation: the audit table showed the effect, so it
-- looked handled, while the ranker read it as worthless -- and `gearaudit scrap` destroys what
-- ranks low. The two are separate pattern sets that can drift apart silently.
--
-- So this asserts the relationship rather than the individual patterns: an effect the
-- summariser labels must also produce a non-zero score. Cases are the real game wordings for
-- every family the Mnemosyne set actually contains.
describe("every summarised effect is also scored", function()
  local CASES = {
    "Your attacks will deal 23% bonus damage to denizens.",
    "Your attacks will generate 16% more rage.",
    "Your battlerage abilities will cool down 21% faster. This effect persists only within the waters of the Mnemosyne.",
    "When sustaining bleeding from a denizen, you will automatically clot 24% of it.",
    "You gain 6% resistance against priest denizens.",
    "When you critically strike, 17% of the damage will be dealt as an additional DoT over the next few seconds.",
    "Increases the damage of your critical strikes by 4%.",
    "Increases your chance to deal a critical strike by 3%.",
    "While you have any amount of stored battlerage, your health will regenerate 37% faster.",
    "While you have any amount of stored battlerage, your mana will regenerate 42% faster.",
  }

  for _, text in ipairs(CASES) do
    it("scores: " .. text:sub(1, 46), function()
      local summary = gearAudit.summarizeEffect({ text })
      -- Guard the guard: a case the summariser cannot label proves nothing about the scorer.
      expect(summary ~= nil and summary ~= "").toBeTrue()
      local score = gearAudit.calculateScore(gearAudit.scoreEffect({ text }))
      expect(score > 0).toBeTrue()
    end)
  end
end)

--------------------------------------------------------------------------------
-- Rage threshold read from the game's TOTAL BONUSES summary (v4.7.231)
--------------------------------------------------------------------------------
-- "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more."
-- That IS the rage floor. `bash floor 40` was a manual restatement of a number the game
-- already prints, and a manual restatement goes stale the moment the gear changes.

describe("gearAudit.parseRageThreshold", function()
  it("reads the percentage and the threshold from the real line", function()
    local pct, rage = gearAudit.parseRageThreshold(
      "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.")
    expect(pct).toBe(23)
    expect(rage).toBe(40)
  end)

  it("ignores a bonus-damage line with no threshold", function()
    expect(gearAudit.parseRageThreshold("Your attacks will deal 23% bonus damage.")).toBe(nil)
    expect(gearAudit.parseRageThreshold("You gain 6% resistance against physical blunt damage.")).toBe(nil)
    expect(gearAudit.parseRageThreshold(nil)).toBe(nil)
  end)
end)

describe("gearAudit.applyRageThreshold", function()
  local function reset()
    ataxiaBasher = ataxiaBasher or {}
    ataxiaBasher.rageFloor = nil
    gearAudit.totals = {}
  end

  it("sets the rage floor from the summary, with no user input", function()
    reset()
    expect(gearAudit.applyRageThreshold(
      "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.")).toBe(40)
    expect(ataxiaBasher.rageFloor).toBe(40)
    expect(gearAudit.totals.bonusDmgPct).toBe(23)
    expect(gearAudit.totals.rageThreshold).toBe(40)
  end)

  -- Gear changes; the floor must follow rather than keep the old number.
  it("follows a gear swap to a different threshold", function()
    reset()
    gearAudit.applyRageThreshold("Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.")
    gearAudit.applyRageThreshold("Your attacks will deal 18% bonus damage so long as you have 25 battlerage or more.")
    expect(ataxiaBasher.rageFloor).toBe(25)
  end)

  -- Mirrors the `bash floor` alias cap: rage caps at 100 and the priciest gated ability costs
  -- 54 under rageraze, so a floor above 46 makes it unaffordable forever -- and a rotation
  -- banking for an unaffordable cast stops producing battlerage entirely.
  it("caps an absurd threshold rather than wedging the rotation", function()
    reset()
    expect(gearAudit.applyRageThreshold(
      "Your attacks will deal 99% bonus damage so long as you have 80 battlerage or more.")).toBe(46)
    expect(ataxiaBasher.rageFloor).toBe(46)
  end)

  it("does nothing for a line that names no threshold", function()
    reset()
    expect(gearAudit.applyRageThreshold("Your attacks will deal 23% bonus damage.")).toBe(nil)
    expect(ataxiaBasher.rageFloor).toBe(nil)
  end)

  -- The summary is re-printed every time it is asked for; re-applying the SAME value must not
  -- re-announce it, or a routine gear check spams the screen.
  it("is silent when the floor is already correct", function()
    reset()
    local said = 0
    local realEcho = gearAudit.echo
    gearAudit.echo = function() said = said + 1 end
    gearAudit.applyRageThreshold("Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.")
    gearAudit.applyRageThreshold("Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more.")
    gearAudit.echo = realEcho
    expect(said).toBe(1)
    expect(ataxiaBasher.rageFloor).toBe(40)
  end)
end)

--------------------------------------------------------------------------------
-- THE GAME'S NEW GEAR OUTPUT (ANNOUNCE #5873, captured 2026-12-15)
--------------------------------------------------------------------------------
-- The real answers, through the real trigger patterns (trigger_lib) and the real audit. The game below
-- answers GEAR LIST ALL with the captured list, and GEAR PROBE 16085 and 11206 with the captured
-- answers; the other probes have the captured layout, the list's own values, and an effect wording that
-- is on file (or one that no pattern reads).

local TL = dofile("src_new/tests/trigger_lib.lua")
local RAW = "kb/raw/live/gear_list_probe_help_2026-12-15.txt"
local FLOOR_TRIGGER = "src_new/triggers/levi_ataxia/for_levi/leviticus/380_Gear_Rage_Threshold.lua"

local raw = {}
do
  local f = assert(io.open(RAW, "rb")); local src = f:read("*a"); f:close()
  for ln in (src .. "\n"):gmatch("([^\n]*)\n") do raw[#raw + 1] = (ln:gsub("\r$", "")) end
end
local function cut(first, last) -- the raw lines from the one that starts `first` to the one that starts `last`
  local out, on = {}, false
  for _, ln in ipairs(raw) do
    if ln:sub(1, #first) == first then on = true end
    if on then out[#out + 1] = ln end
    if on and ln:sub(1, #last) == last then return out end
  end
  error("not in the raw file: " .. first)
end
local LIST = cut("ID      Effect", "You possess")
local PROBES = {
  [16085] = cut("Some dungeoneer's boots of cauterising:", "[Mark as junk]"),
  [11206] = cut("A dungeoneer's chestplate of enraged thresholds:", "[Equip] [Mark as junk]"),
}
local ROWS = {}
for _, ln in ipairs(LIST) do if ln:match("^%*?%d") then ROWS[#ROWS + 1] = ln end end

-- The wordings on file for the list's effects (kb/raw/live above, and the maintainer's own audit of
-- 2026-08, quoted in the tests above). { the list's words, the probe's sentence with %s for the number }
local WORDED = {
  ["cauterise"] = "When sustaining bleeding from a denizen, you will automatically clot %s%% of it.",
  ["rage damage (40+)"] = "Your attacks will deal %s%% bonus damage so long as you have 40 battlerage or more.",
  ["rage cooldown"] = "Your battlerage abilities will cool down %s%% faster.",
  ["crit bleed"] = "When you critically strike, %s%% of the damage will be dealt as an additional DoT over the next few seconds.",
  ["health regen"] = "While you have any amount of stored battlerage, your health will regenerate %s%% faster.",
  ["[type] resist"] = "You gain %s%% resistance against <type> denizens.",
  -- kb/raw/live/gear_probes_trinket_celerity_2026-12-15.txt
  ["celerity"] = "While you have any amount of stored battlerage, increases your celerity by %s.",
  ["poison damage"] = "Your attacks will deal an additional %s%% damage as poison.",
  ["cutting damage"] = "Your attacks will deal an additional %s%% damage as physical cutting.",
  ["[type] damage"] = "Your attacks will deal an additional %s%% damage as damage based on the triggering attack against those of the <type> race.",
}
-- The families of the list whose wording is in the evidence file of 2026-12-21 only. In a session on the OLD list their probes
-- say a sentence that nobody has written down, so that the tests keep pieces that LEVI cannot score. The real ones: "THE MAINTAINER'S REAL GEAR".
local UNWORDED = { "afflict weakness", "berserker", "cold resist", "cutting burst", "endurance regen", "entangle resist",
  "faster respawn", "heal on kill", "loki insight", "max health", "physical resist", "psychic damage", "slower respawn",
  "stagger", "willpower regen" }
local function family(row)
  local name, n = row.listEffect:match("^(.-)%s+(%d+)%%?$")
  return (name:gsub("^%[.-%]", "[type]")), n
end

local MNEM = "This effect persists only within the waters of the Mnemosyne."
-- `o` changes one thing of the answer: a field's value, or `false` to leave the field out.
local function probeOf(row, o)
  o = o or {}
  local fam, n = family(row)
  local words = WORDED[fam]
  local effects = o.effects or { words and (words:format(n):gsub("<type>", row.denizenType or "")) or ("Nobody has written down what " .. n .. " does.") }
  if row.constraint == "mnemosyne" and not o.effects then effects[2] = MNEM end
  local out = { (o.name or "A piece of " .. row.slot .. " gear") .. ":", ("-"):rep(80), "Worn and scuffed, it has seen better years.", "" }
  local function field(key, pad, value)
    if o[key] ~= nil then value = o[key] end
    if value then out[#out + 1] = key .. ":" .. (" "):rep(pad) .. value end
  end
  field("Set", 21, row.setCode ~= "none" and "The Set of " .. row.setCode .. " (" .. row.setCode .. ")")
  field("Status", 18, row.worn and "equipped" or "unequipped")
  field("Slot", 20, row.slot)
  field("Rarity", 18, row.rarity)
  field("Decay time", 14, row.monthsLeft .. "/" .. row.monthsMax .. " months")
  field("Restorations made", 7, "0/3")
  if o.tag then field("Tagged as", 15, o.tag) end
  if o.field then out[#out + 1] = o.field end
  out[#out + 1] = "Effects:"
  out[#out + 1] = ("-"):rep(80)
  for _, e in ipairs(effects) do out[#out + 1] = e end
  out[#out + 1] = ("-"):rep(80)
  out[#out + 1] = ""
  if o.links ~= false then out[#out + 1] = o.links or (row.worn and "[Mark as junk]" or "[Equip] [Mark as junk]") end
  if o.after then out[#out + 1] = o.after end
  return out
end
local PROMPT = "05:11:25:946 [8457] [100] |(<name>)|[]  "
local MORE = "[Type MORE if you wish to continue reading. (40% shown)]"
local function join(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    for _, ln in ipairs(type(part) == "table" and part or { part }) do out[#out + 1] = ln end
  end
  return out
end

-- One game session. g.list / g.answers[id] (a table of lines, or false for silence) change what the
-- game says; g.run() lets it answer until it has nothing more to say.
local function session(fn)
  local names = { "tempRegexTrigger", "tempTrigger", "killTrigger", "tempTimer", "killTimer", "send", "cecho", "echo",
    "registerAnonymousEventHandler", "killAnonymousEventHandler", "getMudletHomeDir", "line", "matches", "isPrompt", "deepcopy", "_ataxia_backup", "ataxiaBasher", "getEpoch",
    "gmcp", "ataxia", "ataxiaNightly" }
  local keep = {}
  for _, n in ipairs(names) do keep[n] = rawget(_G, n) end
  local keepSave, keepLoad, keepExists = table.save, table.load, io.exists
  local G = gearAudit
  local keepG = { state = G.state, data = G.data, audit = G.audit, totals = G.totals,
    probeStatus = G.probeStatus, handlers = G.handlers, restoreRate = G.restoreRate }
  local keepWidth = G.config.display.width

  local g = { sends = {}, said = {}, list = LIST, answers = {}, disk = nil, saves = 0, clock = 100, handlers = {}, on = {},
    files = {}, hide = {}, junked = {}, untagged = {}, gone = {}, months = {}, ephemera = nil, rate = 1, balanceTicks = 2, down = 0 }
  local triggers, timers, outbox, nid = {}, {}, {}, 0
  local function copy(t)
    if type(t) ~= "table" then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = copy(v) end
    return o
  end
  local function arm(pat, f, typ) nid = nid + 1; triggers[nid] = { pat = pat, f = f, typ = typ }; return nid end
  tempRegexTrigger = function(pat, f) return arm(pat, f, 1) end
  tempTrigger = function(pat, f) return arm(pat, f, 0) end
  killTrigger = function(id) triggers[id] = nil end
  tempTimer = function(d, f) nid = nid + 1; timers[nid] = { d = d, f = f }; return nid end
  killTimer = function(id) timers[id] = nil end
  send = function(c) g.sends[#g.sends + 1] = c; outbox[#outbox + 1] = c end
  cecho = function(t) g.said[#g.said + 1] = (t:gsub("<[%w_]+>", "")) end
  echo = function(t) g.said[#g.said + 1] = t end
  registerAnonymousEventHandler = function(e, f) nid = nid + 1; g.handlers[nid], g.on[e] = e, f; return nid end
  killAnonymousEventHandler = function(id) g.handlers[id] = nil end
  getMudletHomeDir = function() return "." end
  getEpoch = function() return g.clock end
  isPrompt = function() return line:find("%[%d+%] %[%d+%] |") ~= nil end
  deepcopy = copy
  table.save = function(path, t) g.files[path] = true; g.disk = copy(t); g.saves = g.saves + 1 end
  table.load = function(_, t) for k, v in pairs(copy(g.disk or {})) do t[k] = v end end
  io.exists = function() return g.disk ~= nil end
  _ataxia_backup, ataxiaBasher, ataxia, ataxiaNightly = {}, {}, {}, nil
  gmcp = { Char = { Vitals = { bal = "1", eq = "1" } } }
  G.init(); G.data, G.audit, G.totals, G.probeStatus, G.handlers, G.restoreRate = {}, nil, {}, nil, {}, nil

  local floorPats = TL.patterns(FLOOR_TRIGGER)
  local floorBody
  do
    local f = assert(io.open(FLOOR_TRIGGER)); floorBody = assert(loadstring(f:read("*a"))); f:close()
  end
  function g.feed(ln)
    if ln == "" then return end
    line = ln
    for _, p in ipairs(floorPats) do -- the permanent trigger, with Mudlet's own prompt pattern (type 7)
      local hit
      if p.type == 7 then hit = isPrompt() else hit = TL.matches(p.pat, p.type, ln) end
      if hit then floorBody(); break end
    end
    local ids = {}
    for id in pairs(triggers) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
      local t = triggers[id]
      if t and TL.matches(t.pat, t.typ, ln) then matches = { ln }; t.f() end
    end
  end
  -- THE GAME'S OWN BOOKS: which piece has the junk tag, which is gone, months, ephemera. GEAR LIST ALL prints them, in the
  -- captured form. The answers to GEAR JUNK, to the CONFIRM and to GEAR RESTORE are not captured: the game says nothing here.
  local function idIn(ln) return tonumber(ln:match("^%*?(%d+) ")) end
  local JUNK_HEAD = "Junk (GEAR CLEANUP JUNK to scrap):"
  local function bookList()
    local out, tagged, below = {}, {}, false
    for i, ln in ipairs(g.list or {}) do
      local id = idIn(ln)
      if ln == JUNK_HEAD then below = true
      elseif below and not id and ln:find(":$") then tagged[#tagged + 1] = ln -- a heading below the junk
      elseif id then
        if g.months[id] then ln = ln:gsub("%d+(/%d+)%s*$", g.months[id] .. "%1") end
        if not g.gone[id] and not g.hide[id] then table.insert(((below and not g.untagged[id]) or g.junked[id]) and tagged or out, ln) end
      elseif ln:find("^You possess ") then
        if g.ephemera then ln = ln:gsub("possess %d+", "possess " .. g.ephemera) end
        out[#out + 1] = ln
      else
        if i > 2 and ln:find("^%-%-%-%-%-") and #tagged > 0 then
          out[#out + 1] = JUNK_HEAD
          for _, t in ipairs(tagged) do out[#out + 1] = t end
          tagged, below = {}, false
        end
        out[#out + 1] = ln
      end
    end
    return out
  end
  function g.rows() local h = g.hide; g.hide = {}; local out = bookList(); g.hide = h; return out end -- the whole truth
  local function junkRows()
    local rows, below = {}, false
    for _, ln in ipairs(g.rows()) do
      if ln == JUNK_HEAD then below = true
      elseif below and idIn(ln) and ln:sub(1, 1) ~= "*" then
        rows[#rows + 1] = { id = idIn(ln), worth = math.floor(tonumber(ln:match("(%d+)/%d+%s*$")) * 2 / 3) }
      end
    end
    return rows
  end
  local function held() -- what the last line of the list says
    for _, ln in ipairs(bookList()) do local n = ln:match("^You possess (%d+)"); if n then return tonumber(n) end end
  end
  local function books(c)
    local ids = c:match("^GEAR JUNK ([%d ]+)$")
    if ids then
      for id in ids:gmatch("%d+") do g.junked[tonumber(id)] = true end
      if g.onJunk then g.onJunk() end
      return {}
    elseif c:match("^GEAR UNTAG [%d ]+$") then -- HELP GEAR: "GEAR UNTAG 5 6 1"
      if g.deafToUntag then return {} end
      for id in c:gmatch("%d+") do g.junked[tonumber(id)] = nil; g.untagged[tonumber(id)] = true end
      return {}
    elseif c == "GEAR CLEANUP JUNK" then
      local rows, sum = junkRows(), 0
      local out = { "Cleaning up your junk would scrap " .. #rows .. " pieces of gear:" }
      for _, r in ipairs(rows) do out[#out + 1] = "   a piece of gear (#" .. r.id .. "), worth " .. r.worth; sum = sum + r.worth end
      out[#out + 1] = "Together they are worth " .. sum .. " arcane ephemera."
      out[#out + 1] = "Enter GEAR CLEANUP JUNK CONFIRM to scrap them."
      if g.onCleanup then g.onCleanup(out) end
      return out
    elseif c == "GEAR CLEANUP JUNK CONFIRM" then
      local sum = held()
      for _, r in ipairs(junkRows()) do g.gone[r.id] = true; sum = sum + r.worth end
      g.ephemera = math.min(sum, 999)
      if g.onConfirm then g.onConfirm() end
      return {}
    end
    local id = tonumber(c:match("^GEAR RESTORE (%d+)$"))
    if id then
      if g.onRestore then return g.onRestore() end
      for _, ln in ipairs(bookList()) do
        if idIn(ln) == id then
          local left, max = ln:match("(%d+)/(%d+)%s*$")
          g.months[id] = tonumber(left) + tonumber(max)
          g.ephemera = held() - math.ceil(tonumber(max) * g.rate)
        end
      end
      gmcp.Char.Vitals.bal, g.down = "0", g.balanceTicks
      if g.afterRestore then g.afterRestore() end
      return {}
    end
  end
  function g.offline() outbox = {} end -- the connection is gone: what was sent is not answered
  local rest
  local function answer(c)
    local id = tonumber(c:match("^GEAR PROBE (%d+)$"))
    local out
    if g.onCommand then g.onCommand(c) end -- the world moves between two answers of the game
    if c == "GEAR LIST ALL" then out = bookList()
    elseif id and g.answers[id] ~= nil then out = g.answers[id]
    elseif id and PROBES[id] then out = PROBES[id]
    elseif id then
      for _, ln in ipairs(g.list or {}) do
        local row = G.parseListRow(ln)
        if row and row.id == id then out = probeOf(row) end
      end
    else out = books(c)
    end
    g.clock = g.clock + 1
    if c == "MORE" then out, rest = rest, nil end -- the game holds the next page until MORE
    for i, ln in ipairs(out or {}) do
      g.feed(ln)
      if ln == MORE then
        rest = {}
        for j = i + 1, #out do rest[#rest + 1] = out[j] end
        break
      end
    end
    g.feed(PROMPT)
  end
  -- Fire the armed timers of at most `limit` seconds (the watchdogs are 10 s and 60 s).
  function g.tick(limit)
    local ids = {}
    for id, t in pairs(timers) do if t.d <= limit then ids[#ids + 1] = id end end
    table.sort(ids)
    if g.down > 0 then g.down = g.down - 1; if g.down == 0 then gmcp.Char.Vitals.bal = "1" end end
    for _, id in ipairs(ids) do local t = timers[id]; timers[id] = nil; if t then t.f() end end
    return #ids > 0
  end
  function g.step(limit)
    if #outbox > 0 then answer(table.remove(outbox, 1)); return true end
    return g.tick(limit or 5)
  end
  function g.run(limit)
    for _ = 1, 3000 do if not g.step(limit) then return end end
    error("the audit does not end")
  end
  function g.untilSent(pattern) -- step until such a command went out, and fail when none does
    for _ = 1, 500 do
      for i = math.max(1, #g.sends - 1), #g.sends do if g.sends[i]:find(pattern) then return end end
      g.step()
    end
    error("never sent: " .. pattern)
  end
  function g.junk() -- the GEAR JUNK commands; a command that no scrap has any business with is an error
    local out = {}
    for _, c in ipairs(g.sends) do
      if c:match("^GEAR JUNK [%d ]+$") then out[#out + 1] = c
      elseif c ~= "GEAR LIST ALL" and c ~= "MORE" and not c:match("^GEAR PROBE %d+$") and not c:match("^GEAR CLEANUP JUNK")
        and not c:match("^GEAR UNTAG [%d ]+$") then error("sent: " .. c) end
    end
    return out
  end
  function g.confirms() -- how many commands went out that destroy gear, whatever their words
    local n = 0
    for _, c in ipairs(g.sends) do if c:upper():find("CONFIRM") or c:upper():find("GEAR SCRAP") then n = n + 1 end end
    return n
  end
  function g.armed() return (next(triggers) ~= nil) or (next(timers) ~= nil) end
  function g.text() return table.concat(g.said, "\n") end
  function g.after(n) local o = {}; for i = n + 1, #g.sends do o[#o + 1] = g.sends[i] end; return o end

  local ok, err = pcall(fn, g, G)
  table.save, table.load, io.exists = keepSave, keepLoad, keepExists
  for _, n in ipairs(names) do rawset(_G, n, keep[n]) end
  for _, k in ipairs({ "state", "data", "audit", "totals", "probeStatus", "handlers", "restoreRate" }) do G[k] = keepG[k] end
  G.config.display.width = keepWidth
  if not ok then error(err, 0) end
end
local function has(text, want) return text:find(want, 1, true) ~= nil end
local OLD = { [1] = { id = 1, slot = "head", effects = { "Your attacks will deal 9% bonus damage." }, name = "an old friend" } }

describe("GEAR LIST ALL, the list of 2026-12-15", function()
  it("reads every row of the captured list", function()
    expect(#ROWS).toBe(48)
    for _, ln in ipairs(ROWS) do
      local row = gearAudit.parseListRow(ln)
      if not row then error("unread: " .. ln) end
      expect(row.listEffect:find("%d") ~= nil).toBeTrue()
    end
  end)

  it("reads each column", function()
    local function row(id)
      for _, ln in ipairs(ROWS) do local r = gearAudit.parseListRow(ln); if r.id == id then return r end end
    end
    local r = row(16085)
    expect(r.worn).toBeTrue(); expect(r.rarity).toBe("rare"); expect(r.listEffect).toBe("cauterise 24%")
    expect(r.constraint).toBe("mnemosyne"); expect(r.slot).toBe("feet"); expect(r.setCode).toBe("dungeoneer")
    expect(r.monthsLeft).toBe(136); expect(r.monthsMax).toBe(155)
    r = row(3583) -- (rare), two-word effect, two-word constraint cut at the column
    expect(r.rarity).toBe("rare"); expect(r.listEffect).toBe("endurance regen 16%")
    expect(r.constraint).toBe("moghedu underg"); expect(r.slot).toBe("head")
    r = row(5057)
    expect(r.worn).toBeFalse(); expect(r.rarity).toBe("common"); expect(r.denizenType).toBe("Buckawn")
    expect(r.listEffect).toBe("[Buckawn] damage 7%"); expect(r.constraint).toBeNil()
    r = row(11206)
    expect(r.listEffect).toBe("rage damage (40+) 23%"); expect(r.constraint).toBe("mnemosyne")
    r = row(5511)
    expect(r.worn).toBeTrue(); expect(r.slot).toBe("trinket"); expect(r.setCode).toBe("none")
    expect(r.monthsLeft).toBe(4); expect(r.monthsMax).toBe(35)
  end)

  it("splits effect and constraint at the header's column when only one space is left", function()
    local r = gearAudit.parseListRow("3583    (rare) endurance regen 16%xx moghedu underg head     moghedu    50/83", 38)
    expect(r.listEffect).toBe("endurance regen 16%xx"); expect(r.constraint).toBe("moghedu underg")
  end)

  it("takes [x] for a denizen type only before damage and resist", function()
    local odd = gearAudit.parseListRow("105     [clot] cauterise 20%         mnemosyne      feet     dungeoneer 50/60")
    expect(odd.denizenType).toBeNil(); expect(odd.word).toBe("clot")
    local resist = gearAudit.parseListRow("15693   [Undead] resist 6%           -              chest    istarion   35/48")
    expect(resist.denizenType).toBe("Undead"); expect(resist.word).toBeNil()
  end)

  it("reads (remnant), and no other mark in brackets", function()
    expect(gearAudit.parseListRow("16568   (remnant) cold resist 5%     -              chest    waterplane 38/49").rarity).toBe("remnant")
    expect(gearAudit.parseListRow("16568   (other) cold resist 3%       -              chest    waterplane 38/49")).toBeNil()
  end)
end)

describe("a whole audit on the captured answers", function()
  it("keeps all 48 pieces, with the two captured probes word for word, and saves them", function()
    session(function(g, G)
      G.command("")
      expect(g.sends[1]).toBe("GEAR LIST ALL")
      g.run()
      expect(G.tableSize(G.data)).toBe(48)
      local b = G.data[16085]
      expect(b.name).toBe("Some dungeoneer's boots of cauterising")
      expect(b.set).toBe("Dungeoneer's Accoutrements of the Mnemosyne"); expect(b.setCode).toBe("dungeoneer")
      expect(b.status).toBe("equipped"); expect(b.worn).toBeTrue(); expect(b.rarity).toBe("rare")
      expect(b.monthsLeft).toBe(136); expect(b.monthsMax).toBe(155)
      expect(#b.effects).toBe(2); expect(b.effects[2]).toBe(MNEM)
      expect(b.links).toBe("[Mark as junk]"); expect(b.unknownFields).toBeNil()
      local c = G.data[11206]
      expect(c.status).toBe("unequipped"); expect(c.worn).toBeFalse(); expect(c.links).toBe("[Equip] [Mark as junk]")
      expect(G.scoreItem(11206)).toBe(230)
      expect(G.audit.complete).toBeTrue()
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      expect(G.tableSize(g.disk)).toBe(48); expect(G.tableSize(_ataxia_backup.gearaudit)).toBe(48)
    end)
  end)

  it("goes on past the pager, in the list and in a probe", function()
    session(function(g, G)
      local more = {}
      for i, ln in ipairs(LIST) do more[#more + 1] = ln; if i == 20 or i == 40 then more[#more + 1] = MORE end end
      g.list = more
      g.answers[16085] = {}
      for i, ln in ipairs(PROBES[16085]) do -- the page ends between the two effect lines
        if ln == MNEM then table.insert(g.answers[16085], MORE) end
        table.insert(g.answers[16085], ln)
      end
      G.start(); g.run()
      local n = 0
      for _, c in ipairs(g.sends) do if c == "MORE" then n = n + 1 end end
      expect(n).toBe(3)
      expect(G.tableSize(G.data)).toBe(48); expect(#G.data[16085].effects).toBe(2)
      for _, gear in pairs(G.data) do expect(gear.group).toBeNil() end
      expect(G.audit.complete).toBeTrue()
    end)
  end)

  it("a chat line while a page waits is no heading, and no row", function()
    session(function(g, G)
      G.start()
      for i = 1, 20 do g.feed(LIST[i]) end
      g.feed(MORE); g.feed(PROMPT)
      g.feed("500 gold sovereigns lie here, says Bob."); g.feed(PROMPT)
      g.feed("Bob waves."); g.feed(PROMPT)
      for i = 21, #LIST do g.feed(LIST[i]) end
      expect(#G.state.unread).toBe(0)
      expect(G.tableSize(G.state.staged)).toBe(48)
      for _, row in pairs(G.state.staged) do expect(row.group).toBeNil() end
    end)
  end)
end)

-- The load of the script into an open client, in the middle of an audit.
describe("a reload during an audit", function()
  local function reloadWhen(phase)
    session(function(g, G)
      G.data = OLD
      G.start()
      if phase == "LISTING" then for i = 1, 12 do g.feed(LIST[i]) end
      else while #g.sends < 6 do g.step() end end
      expect(G.state.phase).toBe(phase)
      dofile(GEAR_AUDIT)
      expect(g.armed()).toBeFalse() -- no trigger and no timer of the old copy
      expect(G.state.phase).toBe("IDLE")
      expect(G.data[1].name).toBe("an old friend")
      expect(has(g.text(), "loaded again")).toBeTrue()
      dofile(GEAR_AUDIT)
      local handlers = 0
      for _ in pairs(g.handlers) do handlers = handlers + 1 end
      expect(handlers).toBe(2)

      g.sends = {}; g.run() -- what the old copy still had in the air
      g.sends = {}
      G.start(); g.run()
      expect(#g.sends).toBe(49) -- one list and 48 probes
      expect(G.tableSize(G.data)).toBe(48)
      for id, gear in pairs(G.data) do
        if not gear.effects or #gear.effects == 0 then error("no effects: " .. id) end
      end
    end)
  end
  it("while LISTING leaves nothing behind, and the next audit is whole", function() reloadWhen("LISTING") end)
  it("while PROBING leaves nothing behind, and the next audit is whole", function() reloadWhen("PROBING") end)
end)

describe("an audit that fails replaces nothing", function()
  local function kept(prepare, act, said)
    session(function(g, G)
      G.data = OLD
      g.disk = { [1] = { id = 1 } }; _ataxia_backup.gearaudit = { [1] = { id = 1 } }
      if prepare then prepare(g) end
      G.start()
      act(g, G)
      expect(G.state.phase).toBe("IDLE")
      expect(g.armed()).toBeFalse()
      expect(G.data[1] and G.data[1].name).toBe("an old friend")
      expect(G.tableSize(G.data)).toBe(1)
      expect(g.saves).toBe(0)
      expect(G.tableSize(g.disk)).toBe(1); expect(G.tableSize(_ataxia_backup.gearaudit)).toBe(1)
      if not has(g.text(), said) then error("not said: " .. said .. "\n" .. g.text()) end
    end)
  end

  it("a list with no row that we can read", function()
    local before = "*3546   a fallen adventurer's cuirass  common   chest    adventurer  1" -- the list of before 2026-12-14
    kept(function(g) g.list = { LIST[1], LIST[2], before, LIST[#LIST] }; g.answers[3546] = false end,
      function(g) g.run() g.run(10) end, before)
    kept(function(g) g.list = { LIST[1], LIST[2], LIST[2], LIST[#LIST] } end, function(g) g.run() end, "no gear that LEVI can read")
  end)
  it("a list that never ends", function()
    kept(function(g) g.list = { LIST[1], LIST[2], LIST[3] } end, function(g) g.run(); g.tick(60) end, "did not end in 60 seconds")
  end)
  it("gearaudit stop in the middle of the probes", function()
    kept(nil, function(g, G)
      while #g.sends < 6 do g.step() end
      expect(G.state.phase).toBe("PROBING"); expect(G.state.currentProbeIndex).toBe(5)
      G.command("stop")
      g.run()
      expect(#g.sends).toBe(6)
    end, "you stopped it")
  end)
  it("three probes in a row with no answer", function()
    kept(function(g) for _, ln in ipairs(ROWS) do g.answers[gearAudit.parseListRow(ln).id] = false end end,
      function(g, G) g.run(); for _ = 1, 3 do g.tick(10) end; expect(#g.sends).toBe(4) end, "3 pieces in a row")
  end)
  it("a disconnect", function()
    local handlers = {}
    local real = registerAnonymousEventHandler
    registerAnonymousEventHandler = function(e, f) handlers[e] = f; return 1 end
    local keep = gearAudit; gearAudit = nil
    dofile(GEAR_AUDIT)
    registerAnonymousEventHandler = real
    local ok, err = pcall(kept, nil, function(g)
      while #g.sends < 6 do g.step() end
      gearAudit.audit = { complete = true } -- an audit of earlier in this session
      handlers.sysDisconnectionEvent()
      expect(gearAudit.audit).toBeNil()
    end, "disconnected")
    gearAudit = keep
    if not ok then error(err, 0) end
  end)

  -- The look of a tagged or a junk row is NOT known. These are made up, to be unreadable.
  local ODD = "16568   (zzz) cold resist 3%         -              chest    waterplane 38/49"
  local function with(odd)
    local out = {}
    for _, ln in ipairs(LIST) do out[#out + 1] = ln:match("^16568") and odd or ln end
    return out
  end
  it("one unread row among 47 good ones: it is shown word for word, with its probe", function()
    kept(function(g)
      g.list = with(ODD)
      g.answers[16568] = probeOf(gearAudit.parseListRow((ODD:gsub("%(zzz%)", "      "))), { field = "Tagged:                  <red> thing" })
    end, function(g, G)
      g.run()
      expect(#g.sends).toBe(2) -- the list, and the probe of that one piece
      expect(has(g.text(), ODD)).toBeTrue()
      expect(has(g.text(), "Tagged:                  <red> thing")).toBeTrue()
    end, "1 row(s) of GEAR LIST ALL did not parse")
  end)
  it("an unread row that gives no id", function()
    kept(function(g) g.list = with("(junk) cold resist 3%                -              chest    waterplane 38/49") end,
      function(g) g.run(); expect(#g.sends).toBe(1) end, "(junk) cold resist 3%")
  end)
  it("probes at most five of the unread rows", function()
    kept(function(g)
      g.list = {}
      for _, ln in ipairs(LIST) do g.list[#g.list + 1] = (ln:gsub("^(%*?%d+)%s+", "%1   (zzz) ")) end
    end, function(g) g.run(); g.run(10); expect(#g.sends).toBe(6) end, "48 row(s)")
  end)

  it("an empty table is never saved", function()
    session(function(g, G)
      G.command("save")
      expect(g.saves).toBe(0)
    end)
  end)
  it("a file that reads back empty leaves the profile backup", function()
    session(function(g, G)
      G.data = OLD
      _ataxia_backup.gearaudit = { [7] = { id = 7 } }
      table.load = function() end
      G.save()
      expect(_ataxia_backup.gearaudit[7] ~= nil).toBeTrue()
    end)
  end)
  it("an empty file, and a file that does not load, fall back to the profile backup", function()
    for _, broken in ipairs({ false, true }) do
      session(function(g, G)
        g.disk = {}; _ataxia_backup.gearaudit = OLD
        if broken then table.load = function(_, t) t[9] = { id = 9 }; error("unexpected symbol near '<eof>'") end end
        G.load()
        expect(G.data[1] and G.data[1].name).toBe("an old friend"); expect(G.data[9]).toBeNil()
      end)
    end
  end)
end)

describe("only our whole list is the list", function()
  local FEET = { LIST[1], LIST[2] }
  for _, ln in ipairs(ROWS) do if gearAudit.parseListRow(ln).slot == "feet" then FEET[#FEET + 1] = ln end end
  FEET[#FEET + 1] = LIST[2]
  local KNOWN = { [1] = { id = 1, slot = "head", worn = false } }

  it("reads no row before the header", function()
    session(function(g, G)
      G.start()
      g.feed(ROWS[1]); g.feed("17 men walk by.")
      expect(G.tableSize(G.state.staged)).toBe(0); expect(#G.state.heldUnread).toBe(0)
    end)
  end)
  it("an answer to GEAR LIST FEET that came first is thrown away, with or without its last line", function()
    for _, last in ipairs({ {}, { LIST[#LIST] } }) do
      session(function(g, G)
        G.data = KNOWN
        local sold = "99999   celerity 2                   -              feet     moghedu    2/66" -- gone before the second list
        g.list = join(FEET, sold, last, PROMPT, LIST)
        G.start(); g.run()
        expect(G.tableSize(G.data)).toBe(48); expect(G.data[1]).toBeNil()
        expect(#g.sends).toBe(49)
      end)
    end
  end)
  it("a list of one slot is refused when we know gear of another slot", function()
    session(function(g, G)
      G.data = KNOWN
      g.list = join(FEET, LIST[#LIST])
      G.start(); g.run()
      expect(G.data).toBe(KNOWN); expect(g.saves).toBe(0); expect(#g.sends).toBe(1)
      expect(has(g.text(), "gearaudit clear")).toBeTrue()
    end)
  end)
  it("a list of worn gear only is refused when we know gear that we do not wear", function()
    session(function(g, G)
      G.data = KNOWN
      g.list = { LIST[1], LIST[2] }
      for _, ln in ipairs(ROWS) do if ln:sub(1, 1) == "*" then g.list[#g.list + 1] = ln end end
      g.list[#g.list + 1] = LIST[#LIST]
      G.start(); g.run()
      expect(G.data).toBe(KNOWN)
    end)
  end)
  it("a list that comes during the probes stops the audit", function()
    session(function(g, G)
      G.data = KNOWN
      G.start()
      while #g.sends < 6 do g.step() end
      g.feed(LIST[1])
      expect(G.state.phase).toBe("IDLE"); expect(G.data).toBe(KNOWN)
    end)
  end)
  it("a heading above the header counts for the rows below it; a chat line before the prompt does not", function()
    session(function(g, G)
      g.list = join("-- made up heading --", LIST)
      G.start(); g.run()
      expect(G.data[5057].group).toBe("-- made up heading --")
    end)
    session(function(g, G)
      g.list = join("Bob waves.", PROMPT, LIST)
      G.start(); g.run()
      expect(G.tableSize(G.data)).toBe(48); expect(G.data[5057].group).toBeNil()
    end)
  end)
end)

describe("a probe answer must be the piece's own", function()
  local ROW = gearAudit.parseListRow("101     cauterise 24%                mnemosyne      feet     dungeoneer 50/60")
  local HEAD, FOOT = { LIST[1], LIST[2] }, { LIST[2], LIST[#LIST] }
  local function audit(g, G, answer)
    g.list = join(HEAD, "101     cauterise 24%                mnemosyne      feet     dungeoneer 50/60", ROWS[9], FOOT)
    g.answers[101] = answer
    G.start(); g.run(); g.run(10)
    return G.data[101]
  end
  local WRONG = {
    ["the slot"] = { Slot = "chest" }, ["no slot"] = { Slot = false },
    ["the rarity"] = { Rarity = "rare" }, ["no rarity"] = { Rarity = false },
    ["the set"] = { Set = "The Set of istarion (istarion)" }, ["no set"] = { Set = false },
    ["the months left"] = { ["Decay time"] = "48/60 months" }, ["the maximum months"] = { ["Decay time"] = "50/61 months" },
    ["no decay time"] = { ["Decay time"] = false },
    ["worn"] = { Status = "equipped" }, ["no status"] = { Status = false },
  }
  for what, o in pairs(WRONG) do
    it("refuses it for " .. what, function()
      session(function(g, G)
        local gear = audit(g, G, probeOf(ROW, o))
        expect(gear.effects).toBeNil(); expect(gear.stale).toBeTrue()
        expect(G.audit.complete).toBeFalse(); expect(G.audit.misses).toBe(1)
      end)
    end)
  end
  it("takes the right one, also behind a wrong one", function()
    session(function(g, G)
      local gear = audit(g, G, join(probeOf(ROW, { Slot = "chest", effects = { "Your attacks will deal 24% bonus damage." } }), PROMPT, probeOf(ROW)))
      expect(gear.effects[1]).toBe("When sustaining bleeding from a denizen, you will automatically clot 24% of it.")
      expect(G.audit.complete).toBeTrue()
    end)
  end)
  it("a block with no fields is no answer", function()
    session(function(g, G)
      local rule = ("-"):rep(80)
      expect(audit(g, G, { "Gear Trading:", rule, "Effects:", rule, "Your attacks will deal 24% bonus damage.", rule }).effects).toBeNil()
    end)
  end)
  it("the number of the list must be in the effect", function()
    session(function(g, G)
      local gear = audit(g, G, probeOf(ROW, { effects = { "When sustaining bleeding from a denizen, you will automatically clot 124% of it." } }))
      expect(gear.effects).toBeNil(); expect(G.audit.misses).toBe(1)
    end)
  end)
  it("a piece with no answer keeps what was known, and gearaudit scrap is off", function()
    session(function(g, G)
      G.data = { [101] = { id = 101, name = "old boots", effects = { "You will lose 5% less experience." } } }
      local gear = audit(g, G, false)
      expect(gear.name).toBe("old boots"); expect(gear.slot).toBe("feet"); expect(#gear.effects).toBe(1)
      expect(has(g.text(), "No good GEAR PROBE answer for 101")).toBeTrue()
      G.command("scrap"); g.run()
      expect(#g.junk()).toBe(0); expect(has(g.said[#g.said], "incomplete")).toBeTrue()
    end)
  end)
  it("two silent, one good, two silent: the audit goes on", function()
    session(function(g, G)
      for _, i in ipairs({ 1, 2, 4, 5 }) do g.answers[gearAudit.parseListRow(ROWS[i]).id] = false end
      G.start()
      for _ = 1, 6 do g.run(); g.tick(10) end
      expect(G.state.phase).toBe("IDLE"); expect(G.tableSize(G.data)).toBe(48); expect(G.audit.misses).toBe(4)
    end)
  end)
end)

describe("gearaudit scrap go: what it marks", function()
  -- Feet rows of one set and one category (cauterise), so that the best one stays and the rest is scrap.
  local function feet(id, n, mark, months) return ("%-8s%-29s%-15s%-9s%-11s%s"):format(mark or id, "cauterise " .. n .. "%", "mnemosyne", "feet", "dungeoneer", months or "50/60") end
  local function listOf(rows) return join(LIST[1], LIST[2], rows, LIST[2], LIST[#LIST]) end
  local function audited(g, G, rows)
    g.list = listOf(rows)
    G.start(); g.run(); g.run(10)
  end
  local function scrap(g, G, args) G.command("scrap" .. (args or " go")); g.run(); return g.junk() end
  local FIVE = { feet(101, 24), feet(102, 23), feet(103, 22), feet(104, 21), feet(105, 20) }
  local function five(i, ln) local o = join(FIVE); o[i] = ln; return o end -- nil takes the row away at the end

  it("sends GEAR JUNK with the ids, the worst first, and keeps the best", function()
    session(function(g, G)
      audited(g, G, FIVE)
      local sent = scrap(g, G)
      expect(#sent).toBe(1); expect(sent[1]).toBe("GEAR JUNK 105 104 103 102")
      expect(g.confirms()).toBe(1)
      expect(G.tableSize(G.data)).toBe(1); expect(G.data[101] ~= nil).toBeTrue()
      expect(g.armed()).toBeFalse()
    end)
  end)
  it("takes 20 ids in one command", function()
    session(function(g, G)
      local rows = {}
      for i = 1, 28 do rows[i] = feet(200 + i, 30 + i, nil, "9/60") end
      audited(g, G, rows)
      local sent = scrap(g, G)
      expect(#sent).toBe(2)
      local _, a = sent[1]:gsub("%d+", ""); local _, b = sent[2]:gsub("%d+", "")
      expect(a).toBe(20); expect(b).toBe(7)
      expect(G.tableSize(G.data)).toBe(1); expect(G.data[228] ~= nil).toBeTrue()
    end)
  end)

  it("refuses without an audit of this session, after a load, and after gearaudit clear; restore too", function()
    session(function(g, G)
      g.disk = OLD; G.load(); scrap(g, G)
      expect(#g.sends).toBe(0); expect(has(g.said[#g.said], "not from this session")).toBeTrue()
      for _, command in ipairs({ "load", "clear" }) do
        G.data = {}
        audited(g, G, FIVE)
        expect(G.audit.complete).toBeTrue()
        local n = #g.sends
        for _, ask in ipairs({ "scrap", "scrap go", "restore", "restore go" }) do
          G.command(command); G.command(ask); g.run()
          expect(#g.after(n)).toBe(0); expect(has(g.said[#g.said], "not from this session")).toBeTrue()
        end
      end
    end)
  end)
  it("refuses while an audit runs", function()
    session(function(g, G)
      audited(g, G, FIVE)
      G.start()
      local n = #g.sends
      G.command("scrap go"); G.command("restore go")
      expect(#g.after(n)).toBe(0)
    end)
  end)

  -- The gear changed between the audit and the command.
  local function later(why, rows, sent)
    it("reads the list again: " .. why, function()
      session(function(g, G)
        audited(g, G, FIVE)
        g.list = listOf(rows)
        local got = scrap(g, G)
        expect(got[1]).toBe(sent); expect(#got).toBe(sent and 1 or 0)
        expect(g.confirms()).toBe(sent and 1 or 0)
      end)
    end)
  end
  later("a piece that we wear now is not marked, and takes the place of the group", five(1, feet(101, 24, "*101")), "GEAR JUNK 105 104 103 102")
  later("the worst one is worn now: the best unworn is better, so nothing better goes", five(5, feet(105, 20, "*105")), nil)
  later("a piece that is gone is not marked", { FIVE[1], FIVE[2], FIVE[3], FIVE[4] }, "GEAR JUNK 104 103 102")
  later("a piece with a new effect is not marked", five(5, (FIVE[5]:gsub("20%%", "19%%"))), "GEAR JUNK 104 103 102")
  later("a piece with a new rarity is not marked", five(5, (FIVE[5]:gsub("cauterise 20%%       ", "(rare) cauterise 20%%"))), "GEAR JUNK 104 103 102")
  later("a restored piece is not marked", five(5, feet(105, 20, nil, "60/60")), "GEAR JUNK 104 103 102")
  later("a month went by", five(5, feet(105, 20, nil, "49/60")), "GEAR JUNK 105 104 103 102")
  later("with the best piece gone, the next one stays", { FIVE[2], FIVE[3], FIVE[4], FIVE[5] }, "GEAR JUNK 105 104 103")
  later("a piece under a tag of the player is not marked", { "Keep:", FIVE[5], "Untagged:", FIVE[1], FIVE[2], FIVE[3], FIVE[4] }, "GEAR JUNK 104 103 102")
  later("a row that does not parse stops it", five(5, (FIVE[5]:gsub("cauterise", "(zzz) caut"))), nil)
  it("a list that does not end marks nothing", function()
    session(function(g, G)
      audited(g, G, FIVE)
      g.list = { LIST[1] }
      G.command("scrap go"); g.run(); g.tick(60)
      expect(#g.junk()).toBe(0); expect(G.state.phase).toBe("IDLE"); expect(has(g.said[#g.said], "Nothing scrapped")).toBeTrue()
    end)
  end)

  it("an error in the plan ends the run with a reason, not stuck at LISTING", function()
    session(function(g, G)
      audited(g, G, FIVE)
      local real = G.scrapPlan
      G.scrapPlan = function() error("boom") end
      local ok, err = pcall(function() G.command("scrap go"); g.run() end)
      G.scrapPlan = real
      expect(ok).toBeTrue(); expect(err).toBe(nil)
      expect(G.state.phase).toBe("IDLE"); expect(#g.junk()).toBe(0)
      expect(has(g.text(), "the scrap plan failed")).toBeTrue()
    end)
  end)

  -- One piece, the worst of five, with one thing that is not ordinary.
  local function leaves(why, rows, answer, reason)
    it("leaves alone " .. why, function()
      session(function(g, G)
        if answer then g.answers[105] = answer end
        audited(g, G, rows)
        local sent = scrap(g, G)
        expect(sent[1]).toBe("GEAR JUNK 104 103 102"); expect(#sent).toBe(1)
        expect(G.data[105] ~= nil).toBeTrue()
        if not has((g.text():gsub("%s+", " ")), reason) then error("no reason: " .. reason .. "\n" .. g.text()) end
      end)
    end)
  end
  local function worst(o) return probeOf(gearAudit.parseListRow(FIVE[5]), o) end
  local CAUT = "When sustaining bleeding from a denizen, you will automatically clot 20% of it."
  leaves("a status that is not plain unequipped", FIVE, worst({ Status = "unequipped, preserved" }), "not plain 'unequipped'")
  leaves("a probe with a tag of the player", FIVE, worst({ tag = "pvp" }), "1 under a tag of your own")
  leaves("a probe with a field that we do not know", FIVE, worst({ field = "Blessed: yes" }), "a probe line that LEVI does not know")
  leaves("a probe with a line after its links", FIVE, worst({ after = "This piece is preserved." }), "a probe line that LEVI does not know")
  leaves("a probe with no links", FIVE, worst({ links = false }), "no 'Mark as junk'")
  leaves("a probe that does not offer Mark as junk", FIVE, worst({ links = "[Equip]" }), "no 'Mark as junk'")
  leaves("a probe with a link that we do not know", FIVE, worst({ links = "[Equip] [Unpreserve] [Mark as junk]" }), "a probe link that LEVI does not know")
  leaves("an effect with no pattern", FIVE, worst({ effects = { "Your 20% is a riddle." } }), "an effect that LEVI cannot score")
  leaves("an effect read in part only", FIVE, worst({ effects = { CAUT, "Your hat sings.", MNEM } }), "an effect that LEVI cannot score")
  leaves("a piece with two effects that give points", FIVE,
    worst({ effects = { CAUT, "Your willpower will regenerate 9% faster.", MNEM } }), "1 with more than one effect")
  leaves("a piece with the same kind of effect twice", FIVE,
    worst({ effects = { "You gain 20% resistance against fire damage.", "You gain 9% resistance against cold damage.", MNEM } }), "1 with more than one effect")
  leaves("a number with a decimal point", FIVE,
    worst({ effects = { "Increases your chance to deal critical strikes by 7.20%." } }), "an effect that LEVI cannot score")
  leaves("an effect with a line of somebody else in it", FIVE,
    worst({ effects = { CAUT, 'Bob says, "Your attacks will deal 50% bonus damage."', MNEM } }), "an effect that LEVI cannot score")
  leaves("a [word] with no damage or resist after it", five(5, (FIVE[5]:gsub("cauterise 20%%   ", "[clot] caut 20%%  "))), worst(), "a [word] that is no denizen type")
  leaves("a [word] that its effect does not know", five(5, (FIVE[5]:gsub("cauterise 20%%     ", "[pvp] damage 20%%  "))), worst(), "a [word] that is no denizen type")
  leaves("a piece below a line that is no row", { FIVE[1], FIVE[2], FIVE[3], FIVE[4], "-- made up --", FIVE[5] }, nil, "1 under a tag of your own")

  it("a piece that was not read whole is held, a plain one is not", function()
    local function piece(stale)
      return { id = 1, slot = "feet", status = "unequipped", links = "[Equip] [Mark as junk]", effects = { CAUT }, stale = stale }
    end
    expect(gearAudit.heldBack(piece())).toBeNil()
    expect(has(gearAudit.heldBack(piece(true)), "not read whole")).toBeTrue()
  end)
  it("a piece left alone takes no place", function()
    session(function(g, G)
      g.answers[101] = probeOf(G.parseListRow(FIVE[1]), { Status = "unequipped, odd" })
      audited(g, G, FIVE)
      expect(scrap(g, G)[1]).toBe("GEAR JUNK 105 104 103") -- 102 is the one that stays
      expect(G.data[101] ~= nil and G.data[102] ~= nil).toBeTrue()
    end)
  end)
end)

local function keys(t) local o = {}; for k in pairs(t) do o[#o + 1] = k end; table.sort(o); return table.concat(o, " ") end
describe("the keep rule: one of each set, slot and category", function()
  local function piece(id, slot, set, text, over)
    local g = { id = id, slot = slot, set = set, setCode = set, status = "unequipped", worn = false, links = "[Equip] [Mark as junk]",
      effects = { text }, rarity = "common", monthsLeft = 10, monthsMax = 60 }
    for k, v in pairs(over or {}) do g[k] = v end
    return g
  end
  local function goes(...)
    local data = {}
    for _, p in ipairs({ ... }) do data[p.id] = p end
    local scraps, held, plan = gearAudit.getScrapRecommendations(nil, data)
    local ids = {}
    for _, s in ipairs(scraps) do ids[#ids + 1] = s.gear.id end
    table.sort(ids)
    return table.concat(ids, " "), plan, scraps, held
  end
  local function dmg(n) return "Your attacks will deal an additional " .. n .. "% damage." end
  local RAGE = "Your battlerage abilities will cool down 11% faster."
  local WORN = { worn = true, status = "equipped", links = "[Mark as junk]" }

  it("two categories in one set and slot do not compete", function()
    expect((goes(piece(1, "head", "A", dmg(5)), piece(2, "head", "A", RAGE)))).toBe("")
    expect((goes(piece(1, "head", "A", dmg(5)), piece(2, "head", "A", dmg(4))))).toBe("2")
  end)
  it("two sets, and two slots, do not compete", function()
    expect((goes(piece(1, "head", "A", dmg(5)), piece(2, "head", "B", dmg(4)), piece(3, "feet", "A", dmg(3))))).toBe("")
  end)
  it("a constraint is another kind: the piece for a place has its own place (2026-12-21)", function()
    expect((goes(piece(1, "feet", "A", dmg(5)), piece(2, "feet", "A", dmg(6), { constraint = "desert" })))).toBe("")
    expect((goes(piece(1, "feet", "A", dmg(5), { constraint = "desert" }), piece(2, "feet", "A", dmg(3), { constraint = "desert" })))).toBe("2")
  end)
  it("trinkets have no set: one for each category", function()
    expect((goes(piece(1, "trinket", nil, dmg(3)), piece(2, "trinket", nil, dmg(2)),
      piece(3, "trinket", nil, "You gain 7% resistance against fire damage.")))).toBe("2")
  end)
  it("a worn piece stays and takes the place: a worse one goes, and an equal one that is soon gone", function()
    local ids, plan, scraps = goes(piece(9, "head", "A", dmg(5), WORN), piece(1, "head", "A", dmg(5), { monthsLeft = 9 }), piece(2, "head", "A", dmg(4)))
    expect(ids).toBe("1 2"); expect(scraps[1].keeper.id).toBe(9); expect(#plan.better).toBe(0)
  end)
  it("an equal piece that is rarer or lasts longer than the worn one is never scrap, and it is named", function()
    -- the real pair: 8360 (55/68) and 5457 (56/60), both rage cooldown 11%; here 8360 is worn and has one month left
    local worn = piece(8360, "head", "A", RAGE, { worn = true, status = "equipped", links = "[Mark as junk]", monthsLeft = 1, monthsMax = 68 })
    local ids, plan = goes(worn, piece(5457, "head", "A", RAGE, { monthsLeft = 56 }))
    expect(ids).toBe(""); expect(plan.better[1].gear.id).toBe(5457); expect(plan.better[1].worn.id).toBe(8360)
    ids, plan = goes(piece(9, "head", "A", dmg(5), WORN), piece(1, "head", "A", dmg(5), { rarity = "rare", monthsLeft = 2 }))
    expect(ids).toBe(""); expect(#plan.better).toBe(1)
  end)
  local function race(n, who) return "Your attacks will deal an additional " .. n .. "% damage as damage based on the triggering attack against those of the " .. who .. " race." end
  local function glove(id, n, who, over)
    local o = { denizenType = who }
    for k, v in pairs(over or {}) do o[k] = v end
    return piece(id, "hands", "A", race(n, who), o)
  end
  it("the scrap view shows each kind's own keeper: Buckawn 7% and 5%, Gnoll 3% and 2%", function()
    local _, _, scraps = goes(glove(1, 7, "Buckawn"), glove(2, 5, "Buckawn"), glove(3, 3, "Gnoll"), glove(4, 2, "Gnoll"))
    expect(#scraps).toBe(2)
    local plan = { go = scraps, wait = {}, junk = {}, outside = {}, kept = {}, named = {}, count = 2, blocked = false, held = {}, better = {}, stay = 2,
      have = 0, cap = 999, goWorth = 0, junkWorth = 0, waitWorth = 0, total = 0, tooMuch = false }
    local raw = shown(function() gearAudit.showScrap(plan) end)
    local text = raw:gsub("<[%w_]+>", "")
    -- two blocks, each with its own keeper and its own goer
    local first, second = text:find("stays +1 "), text:find("stays +3 ")
    expect(first ~= nil and second ~= nil).toBeTrue()
    local lo, hi = math.min(first, second), math.max(first, second)
    local blockOf1, blockOf3 = text:sub(lo, hi - 1), text:sub(hi)
    if first > second then blockOf1, blockOf3 = blockOf3, blockOf1 end
    expect(blockOf1:find("goes +2 ") ~= nil and blockOf1:find("goes +4 ") == nil).toBeTrue()
    expect(blockOf3:find("goes +4 ") ~= nil and blockOf3:find("goes +2 ") == nil).toBeTrue()
  end)
  it("each kind keeps its own best: another denizen type is no rival, a worse one of the same type goes", function()
    local ids, plan = goes(glove(1, 7, "Buckawn", { monthsLeft = 38 }), glove(2, 7, "Mhun", { monthsLeft = 35 }), glove(3, 2, "Gnoll"), glove(4, 7, "Buckawn"))
    expect(ids).toBe("4") -- 4 is a shorter twin of 1; Mhun and Gnoll are kinds of their own
    ids, plan = goes(glove(9, 7, "Buckawn", WORN), glove(2, 7, "Mhun"), glove(3, 2, "Gnoll"))
    expect(ids).toBe(""); expect(#plan.better).toBe(0); expect(plan.stay).toBe(2)
  end)
  it("Gnoll 2% stays beside Buckawn 7%; two Gnoll pieces 2% and 3%: the 2% goes for the 3%", function()
    local ids = goes(glove(1, 7, "Buckawn"), glove(2, 2, "Gnoll"))
    expect(ids).toBe("")
    local plan, scraps
    ids, plan, scraps = goes(glove(1, 7, "Buckawn"), glove(2, 2, "Gnoll"), glove(3, 3, "Gnoll"))
    expect(ids).toBe("2"); expect(scraps[1].keeper.id).toBe(3)
  end)
  it("another place is another kind: both stay, a worse one of the same place goes", function()
    local CEL = "While you have any amount of stored battlerage, increases your celerity by 1."
    local ids = goes(piece(1, "feet", "A", CEL, { constraint = "ocean", monthsLeft = 56 }), piece(2, "feet", "A", CEL, { constraint = "urban" }),
      piece(3, "feet", "A", CEL, { constraint = "ocean" }))
    expect(ids).toBe("3")
  end)
  it("another stat, damage type or resistance is another kind: psychic and cutting trinkets both stay", function()
    local function resist(n, what) return "You gain " .. n .. "% resistance against " .. what .. " damage." end
    local ids = goes(piece(1, "trinket", nil, resist(7, "fire"), { monthsLeft = 50 }), piece(2, "trinket", nil, resist(7, "cold")),
      piece(3, "trinket", nil, resist(6, "cold")), piece(4, "trinket", nil, resist(7, "fire")))
    expect(ids).toBe("3 4")
    ids = goes(piece(1, "head", "A", "Your willpower will regenerate 9% faster.", { monthsLeft = 50 }), piece(2, "head", "A", "Your endurance will regenerate 9% faster."))
    expect(ids).toBe("")
    local function dtype(n, what) return "Your attacks will deal an additional " .. n .. "% " .. what .. " damage." end
    ids = goes(piece(10588, "trinket", nil, dtype(2, "psychic")), piece(11866, "trinket", nil, dtype(3, "cutting")))
    expect(ids).toBe("")
  end)
  it("a worn piece that is not the one of the audit any more takes no place", function()
    expect((goes(piece(9, "head", "A", dmg(9), { worn = true, stale = true, status = "equipped" }), piece(1, "head", "A", dmg(4)), piece(2, "head", "A", dmg(3))))).toBe("2")
  end)
  it("a worn piece with two effects takes no place: LEVI cannot compare with it", function()
    local both = piece(9, "head", "A", dmg(5), WORN)
    both.effects = { dmg(5), "Your health will regenerate 9% faster." } -- a damage piece still: 50 points of 72.5
    expect((goes(both, piece(1, "head", "A", dmg(4)), piece(2, "head", "A", dmg(3))))).toBe("2")
  end)
  it("a piece that is better than the worn one is never scrap, and it is named", function()
    local ids, plan = goes(piece(9, "head", "A", dmg(5), WORN), piece(1, "head", "A", dmg(8)), piece(2, "head", "A", dmg(4)))
    expect(ids).toBe("2"); expect(#plan.better).toBe(1)
    expect(plan.better[1].gear.id).toBe(1); expect(plan.better[1].worn.id).toBe(9)
  end)
  local function keptText(plan) local o = {}; for _, k in ipairs(plan.kept) do o[#o + 1] = k.gear.id .. " " .. k.why end; return table.concat(o, "|") end
  local JUNKED = { junk = true, tag = "junk", links = "[Equip]" }
  local function under(p, over) for k, v in pairs(JUNKED) do p[k] = v end; for k, v in pairs(over or {}) do p[k] = v end; return p end
  it("the junk tag changes nothing: the best stays also with the tag, and is named", function()
    local ids, plan = goes(under(piece(1, "head", "A", dmg(9))), piece(2, "head", "A", dmg(5)), under(piece(3, "head", "A", dmg(4))))
    expect(ids).toBe("2 3"); expect(keptText(plan)).toBe("1 the best of its kind in its set, slot and category"); expect(plan.stay).toBe(0)
  end)
  it("each reason to keep a piece holds under the junk tag too", function()
    local _, plan, _, held = goes(piece(9, "head", "A", dmg(5), WORN), under(piece(1, "head", "A", dmg(8))), under(piece(2, "head", "A", "Your hat sings 3% louder.")),
      under(piece(3, "head", "A", dmg(9)), { effects = { dmg(9), RAGE } }), under(piece(4, "head", "A", "Your attacks will deal 5% bonus damage.")),
      under(piece(5, "head", nil, dmg(1))))
    expect(keptText(plan)).toBe("1 better or lasts longer than 9, which you wear|2 with an effect that LEVI cannot score"
      .. "|3 with more than one effect, which LEVI cannot compare|4 the best of its kind in its set, slot and category|5 with no set or no category")
    expect(keys(held)).toBe("equipped"); expect(#plan.better).toBe(0) -- 4 is a kind of its own now, and takes its own place
  end)
  it("the best burst of a group stays, whatever its percent (the old hands rule is gone)", function()
    local burst = "Your attacks will deal an additional burst of %d%% physical cutting damage. This effect has a 10 second cooldown before it can trigger again."
    expect((goes(piece(1, "hands", "A", burst:format(11)), piece(2, "hands", "A", burst:format(10))))).toBe("2")
    -- twice as hard and half as often: as many points in the same sentence, so the one that lasts longer stays
    expect((goes(piece(1, "hands", "A", burst:format(10), { monthsLeft = 50 }), piece(2, "hands", "A", (burst:format(20):gsub("10 second", "20 second")))))).toBe("2")
    expect(gearAudit.config.slotRules).toBeNil()
  end)
  it("a piece with no known set competes with nobody", function()
    local ids, _, _, held = goes(piece(1, "head", nil, dmg(5)), piece(2, "head", nil, dmg(4)))
    expect(ids).toBe(""); expect(held["with no set or no category"]).toBe(2)
  end)
  it("a load of the script takes the number of the script, not an old one", function()
    local keep = gearAudit.config
    gearAudit.config = { keepPerSet = 3, slotRules = { hands = { minBurstPct = 15 } }, display = {} }
    local ok, err = pcall(function()
      session(function(_, G) dofile(GEAR_AUDIT); expect(G.config.keepPerSet).toBe(1); expect(G.config.slotRules).toBeNil() end)
    end)
    gearAudit.config = keep
    if not ok then error(err, 0) end
  end)
  it("the BIS view's KEEP is this rule", function()
    local keepData, keepWidth = gearAudit.data, gearAudit.config.display.width
    gearAudit.config.display.width = 110
    gearAudit.data = { [1] = piece(1, "head", "A", dmg(9)), [2] = piece(2, "head", "A", dmg(8)), [3] = piece(3, "head", "A", RAGE) }
    local ok, err = pcall(function()
      local _, lines = shown(function() gearAudit.command("bis") end)
      local text = table.concat(lines, "\n")
      expect(text:find("BiS%s+1 ") ~= nil).toBeTrue()
      expect(text:find("LOW%s+2 ") ~= nil).toBeTrue()
      expect(text:find("KEEP%s+3 ") ~= nil).toBeTrue()
    end)
    gearAudit.data, gearAudit.config.display.width = keepData, keepWidth
    if not ok then error(err, 0) end
  end)
end)

--------------------------------------------------------------------------------
-- THE MAINTAINER'S REAL GEAR OF 2026-12-21 (kb/raw/live/2026-12-21_gear_junk_restore.txt)
--------------------------------------------------------------------------------
-- The list, two whole probes, the answer of GEAR CLEANUP JUNK, and the game's sentences of 52 pieces.
local R21 = { lines = {}, pieces = {}, cleanup = {}, rows = {} }
do
  local f = assert(io.open("kb/raw/live/2026-12-21_gear_junk_restore.txt", "rb"))
  local src = f:read("*a"):gsub("\r", ""); f:close()
  for ln in (src .. "\n"):gmatch("([^\n]*)\n") do R21.lines[#R21.lines + 1] = ln end
  local function part(first, last)
    local out, on = {}, false
    for _, ln in ipairs(R21.lines) do
      if ln:sub(1, #first) == first then on = true end
      if on then out[#out + 1] = ln end
      if on and ln:sub(1, #last) == last then return out end
    end
    error("not in the raw file: " .. first)
  end
  R21.list = part("ID      Effect", "You possess")
  R21.cleanup = part("Cleaning up your junk", "Enter GEAR CLEANUP")
  R21.worn, R21.junk = part("Some dungeoneer's gloves of temporal atrophy:", "[Mark as junk]"), part("Fallen adventurer's boots of the blighted", "[Equip]")
  local now
  for _, ln in ipairs(R21.lines) do
    local id, name, set, slot, effect, constraint = ln:match("^(%d+) | (.-) | (.-) | (%a+) | (.-) | (.+)$")
    if id then
      now = { id = tonumber(id), name = name, set = set, slot = slot, listEffect = effect, constraint = constraint ~= "nil" and constraint or nil,
        denizenType = effect:match("^%[(.-)%]"), effects = {} }
      R21.pieces[#R21.pieces + 1] = now; R21.pieces[now.id] = now
    elseif now and ln:match("^    %S") then
      now.effects[#now.effects + 1] = ln:match("^%s+(.-)%s*$")
    end
  end
  for _, ln in ipairs(R21.list) do if ln:match("^%*?%d") then R21.rows[#R21.rows + 1] = ln end end
end
-- The game answers with that list, and each probe says the sentence of that piece.
local function real(g, G)
  g.list = R21.list
  local junk = false
  for _, ln in ipairs(R21.list) do
    if ln:find("^Junk %(") then junk = true end
    local row = G.parseListRow(ln)
    if row then
      local p = assert(R21.pieces[row.id], "no sentence for " .. row.id)
      g.answers[row.id] = probeOf(row, { name = p.name .. (junk and " (JUNK)" or ""), effects = p.effects,
        Set = p.set ~= "nil" and (p.set .. " (" .. row.setCode .. ")") or false, tag = junk and "junk" or nil, links = junk and "[Equip]" or nil })
    end
  end
  g.answers[16213], g.answers[126] = R21.worn, R21.junk -- word for word
end
local JUNK = { 126, 15697, 16874 } -- under the junk tag in the list
local TAGGED = {} -- under the junk tag, and the rule lets them go: none since 2026-12-21 (each kind keeps its own best; 15697 and 16874 are the best of their kinds)
-- Each kind keeps its own best (2026-12-21): celerity in the ocean, the desert and a city, [Buckawn] 7% beside [Gnoll] 2%, psychic beside cutting.
local STAYS = { 126, 144, 1273, 1504, 2054, 2776, 2840, 3583, 4484, 5057, 5111, 5447, 5457, 6724, 7295, 7813, 10588, 11866, 13123, 13232, 15626, 15693, 15697,
  16085, 16183, 16213, 16347, 16348, 16540, 16874, 17213, 19041, 20134, 20136, 24885 }
local GOES = { 2814, 5515, 5546, 6904, 7414, 8360, 11582, 13130, 13285, 15142, 19789 }
local TOTAL14 = 480 -- ephemera held (120) + worth of the 14 pieces that `go tagged` takes
local function sorted(t) local o = {}; for _, v in pairs(t) do o[#o + 1] = v end; table.sort(o); return table.concat(o, " ") end
local function idsOf(list, f) local o = {}; for _, x in ipairs(list) do o[#o + 1] = f and f(x) or x.id end; table.sort(o); return table.concat(o, " ") end

describe("the list and the probes of 2026-12-21", function()
  local function listed(change, check)
    session(function(g, G)
      g.list = join(R21.list)
      if change then g.list = change(g.list) end
      G.readList(function() end); g.run()
      check(G.state, G)
    end)
  end
  it("reads 46 rows; 'Untagged:' is no tag, and the three below the game's junk heading are junk", function()
    listed(nil, function(st, G)
      expect(G.tableSize(st.staged)).toBe(46); expect(#st.unread).toBe(0)
      local junk = {}
      for id, row in pairs(st.staged) do
        expect(row.group).toBeNil()
        if row.junk then junk[#junk + 1] = id end
      end
      expect(sorted(junk)).toBe(sorted(JUNK))
      expect(st.ephemera).toBe(120); expect(st.ephemeraCap).toBe(999)
    end)
  end)
  it("the junk heading holds behind the pager, also when the page ends on it", function()
    for _, after in ipairs({ "^Junk %(", "^15697", "^6904" }) do
      listed(function(l)
        local out = {}
        for _, ln in ipairs(l) do out[#out + 1] = ln; if ln:find(after) then out[#out + 1] = MORE end end
        return out
      end, function(st)
        for _, id in ipairs(JUNK) do expect(st.staged[id].junk).toBeTrue() end
        expect(st.staged[6904].junk).toBeNil(); expect(st.staged[6904].group).toBeNil()
      end)
    end
  end)
  it("any other heading is a tag of the player, also below the junk", function()
    listed(function(l)
      local out = {}
      for _, ln in ipairs(l) do
        if ln == "Untagged:" then out[#out + 1] = "hunting:"; out[#out + 1] = "101     cauterise 24%                mnemosyne      feet     dungeoneer 50/60" end
        if ln:find("^126 ") then out[#out + 1] = "zz:" end
        out[#out + 1] = ln
      end
      return out
    end, function(st)
      expect(st.staged[101].group).toBe("hunting:"); expect(st.staged[5057].group).toBeNil()
      expect(st.staged[126].group).toBe("zz:"); expect(st.staged[126].junk).toBeNil()
      expect(st.staged[15697].junk).toBeTrue()
    end)
  end)
  it("the audit takes the two captured probes word for word: the junk mark, the tag, the restorations", function()
    session(function(g, G)
      real(g, G); G.start(); g.run()
      expect(G.audit.complete).toBeTrue(); expect(G.tableSize(G.data)).toBe(46)
      local j, w = G.data[126], G.data[16213]
      expect(j.name).toBe("Fallen adventurer's boots of the blighted traveller"); expect(j.tag).toBe("junk"); expect(j.junk).toBeTrue()
      expect(j.unknownFields).toBeNil(); expect(j.links).toBe("[Equip]")
      expect(w.restored).toBe(0); expect(w.worn).toBeTrue(); expect(w.tag).toBeNil(); expect(w.monthsLeft).toBe(8)
      local _, lines = shown(function() G.command("show") end)
      expect(table.concat(lines, "\n"):find("\nj +126 ") ~= nil).toBeTrue()
      local _, d = shown(function() G.command("detail 126") end)
      expect(table.concat(d, "\n")).toContain("tag junk")
    end)
  end)
end)

describe("the game's sentences of 2026-12-21: each one is read, scored and shown short", function()
  local CATEGORY = {
    ["celerity"] = "damage", ["crit bleed"] = "damage", ["[type] damage"] = "damage", ["cutting burst"] = "damage", ["berserker"] = "damage",
    ["low-health damage"] = "damage", ["psychic damage"] = "damage", ["cutting damage"] = "damage", ["rage damage (40+)"] = "damage",
    ["afflict weakness"] = "defence", ["heal on kill"] = "defence", ["health regen"] = "defence", ["endurance regen"] = "defence",
    ["willpower regen"] = "defence", ["max health"] = "defence", ["fire resist"] = "defence", ["cold resist"] = "defence",
    ["[type] resist"] = "defence", ["entangle resist"] = "defence", ["physical resist"] = "defence", ["stagger"] = "defence",
    ["cauterise"] = "defence", ["loki insight"] = "defence", ["rage cooldown"] = "rage", ["faster respawn"] = "other", ["slower respawn"] = "other",
  }
  it("holds 52 pieces of 26 families", function()
    expect(#R21.pieces).toBe(52)
    local seen = {}
    for _, p in ipairs(R21.pieces) do seen[(family(p))] = true end
    local n = 0
    for fam in pairs(seen) do n = n + 1; if not CATEGORY[fam] then error("no category: " .. fam) end end
    expect(n).toBe(26)
  end)
  for _, p in ipairs(R21.pieces) do
    it(p.id .. " " .. p.listEffect .. " (" .. (p.constraint or "-") .. ")", function()
      local left = gearAudit.unreadEffects(p)
      if #left > 0 then error("unread: " .. left[1]) end
      expect(gearAudit.effectCount(p)).toBe(1) -- no piece that we hold has two
      local scored = gearAudit.scoreGear(p)
      expect((gearAudit.calculateScore(scored)) > 0).toBeTrue()
      expect(gearAudit.categoryOf(scored).key).toBe(CATEGORY[(family(p))])
      -- the number of the list is in the short form, and the short form is no whole sentence
      local brief, raw = gearAudit.briefEffect(p)
      expect(raw).toBe(false); expect(brief:find((p.listEffect:match("(%d+)%%?$"))) ~= nil).toBeTrue()
      -- a place or a denizen type counts half, the Mnemosyne does not
      expect(scored.conditional == true).toBe((p.constraint ~= nil and p.constraint ~= "mnemosyne") or p.denizenType ~= nil)
    end)
  end
  it("a place limit is read without the list's column too", function()
    for _, id in ipairs({ 144, 11582, 17213, 126, 7813 }) do
      local scored = gearAudit.scoreEffect(R21.pieces[id].effects)
      expect(scored.condition ~= nil and scored.conditional).toBeTrue()
    end
  end)
  it("the points: berserker less its price, half for the slower of two alike", function()
    local function points(id) return (gearAudit.calculateScore(gearAudit.scoreGear(R21.pieces[id]))) end
    expect(points(16183)).toBe(6 * 10 - 6 * 2)
    expect(points(20134)).toBe(22); expect(points(1504)).toBe(8); expect(points(16348)).toBe(7)
    expect(points(5057)).toBe(35); expect(points(2776)).toBe(4); expect(points(13123)).toBe(2)
  end)
  it("a sentence that nobody has captured is still left alone", function()
    local p = {}
    for k, v in pairs(R21.pieces[1504]) do p[k] = v end
    p.status, p.links = "unequipped", "[Equip] [Mark as junk]"
    expect(gearAudit.heldBack(p)).toBeNil()
    for _, odd in ipairs({ "When you slay a denizen, you will dance for 4% of a day.", "When struck by a denizen, you have a 2% chance to afflict them with the clumsiness affliction.",
      "This effect has a 20 second cooldown before it can sing.", "4% of all hats will instead be taken over time." }) do
      p.effects = { R21.pieces[1504].effects[1], odd }
      expect(has(gearAudit.heldBack(p) or "", "cannot score")).toBeTrue()
    end
  end)
end)

describe("gearaudit scrap on the maintainer's gear", function()
  local function asIs(g, G) real(g, G); G.start(); g.run(); expect(G.audit.complete).toBeTrue() end
  -- The same with the junk tag off 126, which the keep rule keeps: then nothing stands in the way of `go`.
  local function audited(g, G) for _, id in ipairs(JUNK) do g.untagged[id] = true end; asIs(g, G) end
  local FLOW = { "GEAR LIST ALL", "GEAR JUNK", "GEAR LIST ALL", "GEAR CLEANUP JUNK", "GEAR LIST ALL", "GEAR CLEANUP JUNK CONFIRM", "GEAR LIST ALL" }

  it("exactly these 35 stay, these 11 go; 126, 15697 and 16874 stand under the junk tag though the rule keeps them (each kind keeps its own best)", function()
    session(function(g, G)
      asIs(g, G)
      G.readList(function() end); g.run()
      local plan = G.scrapPlan(nil, G.state)
      expect(idsOf(plan.go, function(s) return s.gear.id end)).toBe(sorted(GOES))
      expect(idsOf(plan.junk, function(s) return s.gear.id end)).toBe(sorted(TAGGED))
      expect(idsOf(plan.kept, function(k) return k.gear.id end)).toBe("126 15697 16874")
      for _, k in ipairs(plan.kept) do expect(k.why).toBe("the best of its kind in its set, slot and category") end
      expect(plan.blocked).toBeTrue()
      expect(plan.stay + #plan.kept + 5).toBe(#STAYS) -- and the five that we wear
      expect(#STAYS + #GOES + #TAGGED).toBe(46)
      expect(plan.goWorth).toBe(329); expect(plan.junkWorth).toBe(0); expect(plan.total).toBe(449); expect(plan.count).toBe(11)
      expect(#plan.wait).toBe(0); expect(#plan.better).toBe(0)
      expect(keys(plan.held)).toBe("equipped") -- nothing is left alone for another reason
      -- what stays instead
      local keeper = {}
      for _, s in ipairs(join(plan.go, plan.junk)) do keeper[s.gear.id] = s.keeper.id; expect(s.keeper.setCode).toBe(s.gear.setCode); expect(s.keeper.slot).toBe(s.gear.slot) end
      expect(keeper[11582]).toBe(19041); expect(keeper[8360]).toBe(5457); expect(keeper[15142]).toBe(1504)
      expect(keeper[6904]).toBe(16348); expect(keeper[19789]).toBe(1504)
      -- the pieces of another kind that the old rule scrapped stay: [Gnoll] 2% beside [Buckawn] 7%, psychic beside cutting
      for _, id in ipairs({ 7295, 10588, 20134, 16348, 15697, 16874 }) do expect(keeper[id]).toBeNil() end
      -- with the explicit yes 126 goes too
      plan = G.scrapPlan(nil, G.state, true)
      expect(#plan.kept).toBe(0); expect(idsOf(plan.named, function(k) return k.gear.id end)).toBe("126 15697 16874"); expect(plan.count).toBe(14); expect(plan.total).toBe(TOTAL14); expect(plan.blocked).toBeFalse()
    end)
  end)
  it("as the list is, `scrap go` sends nothing, and names 126, 15697 and 16874 with both commands", function()
    session(function(g, G)
      asIs(g, G)
      local n = #g.sends
      G.command("scrap go"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL")
      local text = g.text()
      expect(has(text, "SCRAP -- nothing goes yet")).toBeTrue(); expect(has(text, "UNDER THE JUNK TAG, BUT THE KEEP RULE KEEPS THEM")).toBeTrue()
      expect(has(text, "the best of its kind in its set, slot and category; GEAR UNTAG 126 keeps it")).toBeTrue()
      expect(has(text, "Nothing scrapped: 3 piece(s) have the junk tag, but the keep rule keeps them")).toBeTrue()
      expect(has(text, "GEAR UNTAG 126 15697 16874")).toBeTrue(); expect(has(text, "gearaudit scrap go tagged")).toBeTrue()
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      -- `tagged` alone only shows
      n = #g.sends
      G.command("scrap tagged"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL"); expect(has(g.text(), "SCRAP -- 14 pieces go (3 had the junk tag before)")).toBeTrue()
      expect(has(g.text(), "AND YOU SAID 'tagged'")).toBeTrue(); expect(has(g.text(), "Next: gearaudit scrap go tagged")).toBeTrue()
      G.command("scrap GO Tagged"); g.run()
      expect(keys(g.gone)).toBe(sorted(join(GOES, JUNK)))
      expect(has(g.text(), "DONE -- 14 pieces scrapped; ephemera 120 -> 480 (the game named 360); 32 pieces left.")).toBeTrue()
    end)
  end)
  it("the worth of a piece is the game's own, for the three rows on file", function()
    session(function(g, G)
      local n = 0
      for _, ln in ipairs(R21.cleanup) do
        local id, worth = ln:match("%(#(%d+)%), worth (%d+)")
        for _, r in ipairs(id and R21.rows or {}) do
          local row = G.parseListRow(r)
          if row.id == tonumber(id) then n = n + 1; expect(G.worthOf(row)).toBe(tonumber(worth)) end
        end
      end
      expect(n).toBe(3)
    end)
  end)
  it("gearaudit scrap alone sends GEAR LIST ALL and nothing else, and shows each piece", function()
    session(function(g, G)
      audited(g, G)
      G.config.display.width = 110
      local n, m = #g.sends, #g.said
      G.command("scrap"); g.run()
      G.config.display.width = nil
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL")
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      local text = table.concat(g.said, "", m + 1)
      for _, id in ipairs(join(GOES, TAGGED)) do if not text:find("goes +" .. id .. " ") then error("not shown: " .. id) end end
      expect(text:find("stays +1504 ") ~= nil).toBeTrue(); expect(text:find("%*stays") == nil).toBeTrue()
      expect(has(text, "SCRAP -- 11 pieces go")).toBeTrue(); expect(has(text, "had the junk tag before")).toBeFalse()
      expect(has(text, "329 from 11 pieces + 120 held = 449 of 999")).toBeTrue()
      expect(has(text, "YOUR CHOICE")).toBeFalse() -- the section is gone: another kind has its own place
      -- the pieces of another kind that the old rule scrapped are not shown as going
      for _, id in ipairs({ 7295, 10588, 20134, 16348 }) do if text:find("goes +" .. id .. " ") then error("goes: " .. id) end end
      expect(has(text, "gearaudit scrap go")).toBeTrue()
      expect(text:find("[\128-\255]") == nil).toBeTrue()
      for ln in (text .. "\n"):gmatch("([^\n]*)\n") do if #ln > 110 then error("a line of " .. #ln .. ": " .. ln) end end
    end)
  end)
  it("gearaudit scrap go: list, tag, list, cleanup, list, confirm, list; 35 pieces and 449 ephemera are left", function()
    session(function(g, G)
      audited(g, G)
      local n = #g.sends
      G.command("scrap go"); g.run()
      local flow = {}
      for _, c in ipairs(g.after(n)) do flow[#flow + 1] = (c:gsub("^(GEAR JUNK).*", "%1")) end
      expect(table.concat(flow, "|")).toBe(table.concat(FLOW, "|"))
      local tagged = {}
      for id in g.junk()[1]:gmatch("%d+") do tagged[#tagged + 1] = tonumber(id) end
      expect(sorted(tagged)).toBe(sorted(GOES))
      expect(keys(g.gone)).toBe(sorted(join(GOES, TAGGED)))
      expect(keys(G.data)).toBe(sorted(STAYS)); expect(keys(g.disk)).toBe(sorted(STAYS))
      expect(keys(g.files)).toBe("." .. package.config:sub(1, 1) .. "gearaudit") -- one file; nobody writes down who gave a tag
      expect(has(g.text(), "DONE -- 11 pieces scrapped; ephemera 120 -> 449 (the game named 329); 35 pieces left.")).toBeTrue()
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      -- and a second time there is nothing
      n = #g.sends
      G.command("scrap go"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL"); expect(has(g.text(), "Nothing to scrap")).toBeTrue()
    end)
  end)
  it("a set alone: only its pieces, and never while a piece outside it has the junk tag; a name that no set has does nothing", function()
    session(function(g, G)
      g.untagged[126] = true; asIs(g, G) -- 15697 and 16874 keep the tag of the list
      local n = #g.sends
      G.command("scrap nosuchset go"); g.run()
      expect(#g.after(n)).toBe(0); expect(has(g.text(), "no set in the audit has 'nosuchset'")).toBeTrue()
      G.command("scrap kelstaad"); g.run() -- the short name of the list
      expect(#g.junk()).toBe(0); expect(has(g.text(), "SCRAP, only set 'kelstaad' -- nothing goes yet")).toBeTrue()
      expect(has(g.text(), "gearaudit scrap kelstaad go")).toBeFalse() -- no command is offered that refuses
      n = #g.sends
      G.command("scrap Interceptor's Investiture GO"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL")
      expect(has(g.text(), "Nothing scrapped: 2 piece(s) outside this set have the junk tag")).toBeTrue()
      expect(has(g.text(), "GEAR UNTAG 15697 16874")).toBeTrue()
      n = #g.sends
      G.command("scrap kelstaad go tagged"); g.run() -- the yes is for that set only
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL")
      send("GEAR UNTAG 15697 16874"); g.run()
      G.command("scrap Interceptor's Investiture GO"); g.run()
      expect(g.text():find("SCRAP, only set 'Interceptor's Invest[^']*' %-%- 3 pieces go") ~= nil).toBeTrue()
      expect(g.junk()[1]).toBe("GEAR JUNK 6904 11582 13130")
      expect(keys(g.gone)).toBe(sorted({ 11582, 6904, 13130 }))
    end)
  end)
  it("only pieces that the player tagged: no GEAR JUNK, and the same checks", function()
    session(function(g, G)
      audited(g, G)
      for _, id in ipairs(GOES) do g.junked[id] = true end -- the player tagged them all
      G.command("scrap go"); g.run()
      expect(#g.junk()).toBe(0); expect(g.confirms()).toBe(1); expect(keys(g.gone)).toBe(sorted(GOES))
    end)
  end)

  -- The most ephemera that we can hold
  it("at the cap the pieces of the lowest worth wait", function()
    session(function(g, G)
      g.ephemera = 700; audited(g, G)
      G.command("scrap"); g.run()
      expect(has(g.text(), "WAIT")).toBeTrue(); expect(has(g.text(), "This run does not scrap them.")).toBeTrue()
      G.command("scrap go"); g.run()
      -- 700 + 329 = 1029: the lowest worth waits until the sum is 999 or less
      expect(g.confirms()).toBe(1); expect(g.ephemera <= 999).toBeTrue()
      local lowestGone, highestLeft = 999, 0
      for _, id in ipairs(GOES) do
        local worth = G.worthOf(G.parseListRow(({ (function() for _, r in ipairs(R21.rows) do if r:match("^%*?(%d+)") == tostring(id) then return r end end end)() })[1]))
        if g.gone[id] then lowestGone = math.min(lowestGone, worth) else highestLeft = math.max(highestLeft, worth) end
      end
      expect(highestLeft > 0 and highestLeft <= lowestGone).toBeTrue()
      expect(g.ephemera + 34 > 999).toBeTrue() -- and no more waits than must
    end)
  end)
  it("with no room for the player's own junk nothing goes", function()
    session(function(g, G)
      g.ephemera = 980; audited(g, G)
      for _, id in ipairs(GOES) do g.junked[id] = true end -- the player's own junk: 329 more than the 19 that fit
      local n = #g.sends
      G.command("scrap"); g.run(); expect(has(g.text(), "SCRAP -- nothing goes yet")).toBeTrue()
      n = #g.sends
      G.command("scrap go"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL"); expect(has(g.text(), "FULL")).toBeTrue()
      expect(has(g.text(), "no room for the ephemera")).toBeTrue()
    end)
  end)

  -- NO CONFIRM. Each case changes one thing of what the game says.
  local function stops(why, arrange, said, act)
    it("sends no CONFIRM: " .. why, function()
      session(function(g, G)
        audited(g, G)
        arrange(g, G)
        G.command("scrap go")
        if act then act(g, G) else g.run() end
        expect(g.confirms()).toBe(0); expect(keys(g.gone)).toBe("")
        expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
        expect(G.tableSize(G.data)).toBe(46)
        if not has(g.text(), said) then error("not said: " .. said .. "\n" .. table.concat(g.said, "\n", math.max(1, #g.said - 8))) end
        expect(has(g.text(), "Nothing scrapped")).toBeTrue(); expect(has(g.text(), "takes the junk tag off the 11 piece(s) of this run")).toBeTrue()
        local off = {}
        for _, c in ipairs(g.sends) do if c:find("^GEAR UNTAG") then for id in c:gmatch("%d+") do off[#off + 1] = tonumber(id) end end end
        expect(sorted(off)).toBe(sorted(GOES)) -- the pieces of this run, and none of the player's own junk
        for _, id in ipairs(GOES) do if g.junked[id] then error("still tagged: " .. id) end end
      end)
    end)
  end
  local function cleanup(change) return function(g) g.onCleanup = change end end
  stops("another piece has the junk tag after GEAR JUNK", function(g) g.onJunk = function() g.junked[5057] = true end end,
    "the junk tag is on #5057 too")
  stops("a piece of ours did not get the tag", function(g) g.onJunk = function() g.junked[8360] = nil end end, "does not show #8360")
  stops("a piece of ours was put on in between", function(g)
    g.onJunk = function() g.list = join(g.list); for i, ln in ipairs(g.list) do if ln:find("^8360 ") then g.list[i] = "*" .. ln:gsub("^8360 ", "8360") end end end
  end, "you wear #8360 now")
  stops("a piece of ours is another one now", function(g)
    g.onJunk = function() g.list = join(g.list); for i, ln in ipairs(g.list) do if ln:find("^8360 ") then g.list[i] = ln:gsub("55/68", "68/68") end end end
  end, "#8360 is not the piece any more")
  stops("the second list has a row that does not parse", function(g)
    g.onJunk = function() g.list = join(g.list); for i, ln in ipairs(g.list) do if ln:find("^5111 ") then g.list[i] = ln:gsub("max health", "(z) health") end end end
  end, "did not parse")
  stops("the cleanup names a piece that we did not choose", cleanup(function(l)
    table.insert(l, 2, "   A regal crown (#9382), worth 5"); l[1] = l[1]:gsub("11", "12")
    for i, ln in ipairs(l) do l[i] = ln:gsub("worth 329 ", "worth 334 ") end
  end), "the game would also scrap #9382")
  stops("the cleanup names a piece that we wear", cleanup(function(l)
    table.insert(l, 2, "   some dungeoneer's gloves (#16213), worth 5"); l[1] = l[1]:gsub("11", "12")
    for i, ln in ipairs(l) do l[i] = ln:gsub("worth 329 ", "worth 334 ") end
  end), "the game would also scrap #16213")
  stops("the cleanup leaves one of ours out", cleanup(function(l)
    for i, ln in ipairs(l) do if ln:find("#8360", 1, true) then table.remove(l, i); break end end
    l[1] = l[1]:gsub("11", "10")
    for i, ln in ipairs(l) do l[i] = ln:gsub("worth 329 ", "worth 293 ") end
  end), "the game would not scrap #8360")
  stops("the number of pieces does not fit", cleanup(function(l) l[1] = l[1]:gsub("11", "12") end), "the game counts 12 pieces and names 11")
  stops("the sum does not fit", cleanup(function(l) for i, ln in ipairs(l) do l[i] = ln:gsub("worth 329 ", "worth 600 ") end end), "the game's sum")
  stops("there is no sum", cleanup(function(l) for i, ln in ipairs(l) do if ln:find("^Together") then table.remove(l, i) end end end), "the game's sum")
  stops("a piece stands there twice", cleanup(function(l) l[3] = l[2] end), "twice")
  stops("a line before the pieces that we do not know", cleanup(function(l) table.insert(l, 1, "(made up) You hold too much.") end), "(made up) You hold too much.")
  stops("a line between them", cleanup(function(l) table.insert(l, 5, "(made up) Some will be wasted.") end), "(made up) Some will be wasted.")
  stops("a warning after the last line", cleanup(function(l) l[#l + 1] = "(made up) 100 ephemera would be wasted." end), "(made up) 100 ephemera would be wasted.")
  stops("the answer has no last line", cleanup(function(l) table.remove(l) end), "did not end as LEVI knows it")
  stops("the game pays more than we can hold", cleanup(function(l)
    l[2] = l[2]:gsub("worth (%d+)", function(w) return "worth " .. (tonumber(w) + 600) end)
    for i, ln in ipairs(l) do l[i] = ln:gsub("worth 329 ", "worth 929 ") end
  end), "pass 999")
  stops("the cleanup gives no answer", cleanup(function(l) for i = #l, 1, -1 do l[i] = nil end end), "gave no answer that LEVI knows in 10 seconds",
    function(g) g.run(); g.tick(10); g.run() end)
  stops("gearaudit stop before the answer", function() end, "you stopped it", function(g, G)
    g.untilSent("^GEAR CLEANUP JUNK$")
    G.command("stop"); g.run()
  end)
  stops("gearaudit stop while the list is read again", function() end, "you stopped it", function(g, G)
    g.untilSent("^GEAR JUNK")
    G.command("stop"); g.run()
  end)

  -- THE GATE, directly before the CONFIRM: the world changes after GEAR CLEANUP JUNK has answered
  local function late(change) return function(g) g.onCleanup = function() change(g) end end end
  local function edit(g, id, from, to)
    g.list = join(g.list)
    for i, ln in ipairs(g.list) do if ln:find("^%*?" .. id .. " ") then g.list[i] = (ln:gsub(from, to)); if g.list[i] == ln then error("no change: " .. id) end end end
  end
  stops("the keeper is gone", late(function(g) local l = {}; for _, ln in ipairs(g.list) do if not ln:find("^5457 ") then l[#l + 1] = ln end end; g.list = l end), "the list does not show #5457 any more")
  stops("the keeper has the junk tag", late(function(g) g.junked[5457] = true end), "the junk tag is on #5457 too")
  stops("the keeper was transformed", late(function(g) edit(g, 5457, "rage cooldown 11%%", "rage cooldown 12%%") end), "the better piece that stays instead of #8360 is gone, tagged or changed")
  stops("the keeper moved to another set", late(function(g) edit(g, 5457, "istarion  ", "moghedu   ") end), "the better piece that stays instead of #8360")
  stops("the keeper lasts less than its twin now", late(function(g) edit(g, 5457, "56/60", "20/60") end), "the better piece that stays instead of #8360")
  stops("a piece that goes was transformed", late(function(g) edit(g, 8360, "11%%", "12%%") end), "#8360 is not the piece any more")
  stops("a piece that goes was put on", late(function(g) edit(g, 8360, "^8360 ", "*8360") end), "you wear #8360 now")
  stops("a piece that goes lost its tag", late(function(g) g.junked[8360] = nil end), "the list does not show #8360 under the junk tag")
  stops("another piece got the junk tag", late(function(g) g.junked[144] = true end), "the junk tag is on #144 too")
  stops("the list lacks rows (a filter)", late(function(g) g.hide = { [144] = true, [1273] = true } end), "the list does not show #144, #1273 any more")
  stops("the ephemera went up", late(function(g) g.ephemera = 700 end), "pass 999")
  it("the gate counts the rows: more or fewer than the headline is no", function()
    session(function(g, G)
      audited(g, G)
      local job
      local gate = G.scrapGate
      G.scrapGate = function(j, staged) job = j; j.count = j.count + 1; return gate(j, staged) end
      G.command("scrap go"); g.run()
      G.scrapGate = gate
      expect(g.confirms()).toBe(0); expect(job.count).toBe(12)
      expect(has(g.text(), "the list has 11 pieces under the junk tag, and this run showed 12")).toBeTrue()
    end)
  end)
  it("the gate refuses a keeper of another kind: 5057 [Buckawn] does not hold the place of 7295 [Gnoll], nor 11866 that of 10588", function()
    session(function(g, G)
      audited(g, G)
      G.readList(function() end); g.run()
      local staged = G.state.staged
      for _, c in ipairs({ { 7295, 5057 }, { 10588, 11866 } }) do
        local list = { [c[1]] = staged[c[1]], [c[2]] = staged[c[2]] }
        local job = { start = list, going = { [c[1]] = { keeper = c[2] } }, count = 1 }
        staged[c[1]].junk = true
        expect(has(G.scrapGate(job, list) or "", "instead of #" .. c[1])).toBeTrue()
        staged[c[1]].junk = nil
      end
      -- the same pair of one kind passes: 8360 and 5457
      local list = { [8360] = staged[8360], [5457] = staged[5457] }
      staged[8360].junk = true
      expect(G.scrapGate({ start = list, going = { [8360] = { keeper = 5457 } }, count = 1 }, list)).toBeNil()
      staged[8360].junk = nil
    end)
  end)
  it("a keeper under the junk tag holds no place, whatever else is right", function()
    session(function(g, G)
      audited(g, G)
      G.readList(function() end); g.run()
      local staged = G.state.staged
      local list = { [8360] = staged[8360], [5457] = staged[5457] }
      local job = { start = list, going = { [8360] = { keeper = 5457 } }, count = 1 }
      staged[8360].junk = true
      expect(G.scrapGate(job, list)).toBeNil()
      staged[5457].junk, job.going[5457], job.count = true, { named = true }, 2
      expect(has(G.scrapGate(job, list), "instead of #8360")).toBeTrue()
    end)
  end)

  it("a long answer behind the pager, and a chat line before it, are read", function()
    session(function(g, G)
      audited(g, G)
      g.onCleanup = function(l) table.insert(l, 1, "Bob waves."); table.insert(l, 2, PROMPT); table.insert(l, 9, MORE) end
      G.command("scrap go"); g.run()
      expect(g.confirms()).toBe(1); expect(keys(G.data)).toBe(sorted(STAYS))
    end)
  end)
  it("one piece: a sum in other words, or none, is taken", function()
    for _, last in ipairs({ "It is worth 36 arcane ephemera.", false }) do
      session(function(g, G)
        audited(g, G)
        g.junked = { [8360] = true }; g.list = {}
        for _, ln in ipairs(R21.list) do if not ln:find("^126 ") then g.list[#g.list + 1] = ln end end
        for _, id in ipairs(GOES) do if id ~= 8360 then g.gone[id] = true end end -- the player's own tag on the one that is left
        g.onCleanup = function(l)
          l[1] = "Cleaning up your junk would scrap 1 piece of gear:"
          for i, ln in ipairs(l) do if ln:find("^Together") then if last then l[i] = last else table.remove(l, i) end end end
          l[#l] = "Enter GEAR CLEANUP JUNK CONFIRM to scrap it."
        end
        G.command("scrap go"); g.run()
        expect(g.confirms()).toBe(1); expect(keys(g.gone)).toBe(sorted(GOES))
      end)
    end
  end)

  -- After the CONFIRM the list is the judge
  it("a CONFIRM that the game does not obey is no DONE", function()
    session(function(g, G)
      audited(g, G)
      g.onConfirm = function() g.gone = {}; g.ephemera = 120 end
      G.command("scrap go"); g.run()
      expect(has(g.text(), "FAILED -- 0 pieces scrapped")).toBeTrue(); expect(has(g.text(), "DONE")).toBeFalse()
      expect(G.tableSize(G.data)).toBe(46)
      local all = {}
      for _, id in ipairs(join(GOES, TAGGED)) do all[#all + 1] = id end
      table.sort(all)
      expect(has(g.text(), "Still under the junk tag. To take it off:")).toBeTrue()
      expect(has(g.text(), "GEAR UNTAG " .. table.concat(all, " "))).toBeTrue() -- 11 ids: one command
    end)
  end)
  it("a list after the CONFIRM that lacks other pieces proves nothing: no DONE, no row deleted, nothing saved", function()
    for _, how in ipairs({ "gone", "hide", "feet" }) do
      session(function(g, G)
        audited(g, G)
        local saves = g.saves
        g.onConfirm = function()
          if how == "feet" then -- GEAR LIST FEET
            for _, ln in ipairs(R21.list) do local row = G.parseListRow(ln); if row and row.slot ~= "feet" then g.hide[row.id] = true end end
          else g[how][5057], g[how][144] = true, true end
        end
        G.command("scrap go"); g.run()
        local text = g.text()
        expect(has(text, "NOT SURE")).toBeTrue(); expect(has(text, "DONE --")).toBeFalse(); expect(has(text, "ERROR")).toBeFalse()
        if how ~= "feet" then expect(has(text, "the list after it does not show #144, #5057")).toBeTrue() end
        expect(has(text, "Look at GEAR LIST ALL")).toBeTrue()
        expect(G.tableSize(G.data)).toBe(46); expect(g.saves).toBe(saves); expect(G.audit).toBeNil(); expect(G.state.phase).toBe("IDLE")
      end)
    end
  end)
  it("a piece that was gone before the scrap began is no error, and only what this run destroyed leaves the audit", function()
    session(function(g, G)
      audited(g, G)
      g.gone[5057] = true -- given away after the audit
      G.command("scrap go"); g.run()
      expect(has(g.text(), "DONE --")).toBeTrue(); expect(has(g.text(), "ERROR")).toBeFalse(); expect(has(g.text(), "NOT SURE")).toBeFalse()
      expect(keys(G.data)).toBe(sorted(STAYS)); expect(g.gone[20136]).toBeNil() -- now 20136 is the best of its group
    end)
  end)
  it("a worn piece that the audit does not know as it is now: nothing is judged", function()
    for _, c in ipairs({ { "cutting damage 3%%  ", "psychic damage 1%%  " }, { "trinket  none    ", "feet     istarion" }, { "^%*11866", "*11867" } }) do
      for _, command in ipairs({ "scrap", "scrap go", "scrap go tagged" }) do
        session(function(g, G)
          audited(g, G)
          edit(g, 11866, c[1], c[2])
          local n = #g.sends
          G.command(command); g.run()
          expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL"); expect(has(g.text(), "the audit does not know it as it is now. Type gearaudit again.")).toBeTrue()
        end)
      end
    end
  end)
  it("a restore of a worn piece changes only its months: it still holds its place", function()
    session(function(g, G)
      -- 5457 is worn here: it holds the place of 8360 (the same sentence, shorter lived)
      local keep = R21.list
      R21.list = join(keep)
      for i, ln in ipairs(R21.list) do if ln:find("^5457 ") then R21.list[i] = (ln:gsub("^5457 ", "*5457")) end end
      local ok, err = pcall(function() audited(g, G) end)
      R21.list = keep
      if not ok then error(err, 0) end
      expect(G.data[5457].worn).toBeTrue()
      g.months[5457] = 71
      G.command("scrap go"); g.run()
      expect(g.gone[8360]).toBeTrue(); expect(g.confirms()).toBe(1)
    end)
  end)
  it("gearaudit clear and load wait until the run is done", function()
    for _, command in ipairs({ "clear", "load" }) do
      session(function(g, G)
        audited(g, G)
        g.disk = OLD
        G.command("scrap go"); g.untilSent("^GEAR CLEANUP JUNK$")
        G.command(command)
        expect(has(g.said[#g.said], "Not now")).toBeTrue(); expect(G.tableSize(G.data)).toBe(46)
        g.run()
        expect(has(g.text(), "DONE -- 11 pieces scrapped")).toBeTrue(); expect(has(g.text(), "ERROR")).toBeFalse()
        G.command(command) -- idle again
        expect(has(g.said[#g.said], command == "clear" and "Cleared" or "Loaded 35")).toBeTrue()
      end)
    end
  end)

  -- A TAG THAT WAS LEFT BEHIND. LEVI remembers none: the keep rule judges a tagged piece like any other one.
  local function sentUntag(g, n)
    local out = {}
    for _, c in ipairs(g.after(n)) do if c:find("^GEAR UNTAG") then out[#out + 1] = c end end
    return table.concat(out, "|")
  end
  -- The connection is lost after GEAR JUNK: the 11 keep the tag.
  local function cutOff(g, G)
    dofile(GEAR_AUDIT) -- the real handler of the disconnect
    audited(g, G)
    G.command("scrap go"); g.untilSent("^GEAR JUNK"); g.step() -- the game tagged them
    local n = #g.sends
    g.offline(); g.on.sysDisconnectionEvent()
    expect(#g.after(n)).toBe(0); expect(has(g.text(), "11 piece(s) may have the junk tag from this run. To take it off:")).toBeTrue()
    expect(has(g.text(), "GEAR UNTAG 2814 5515")).toBeTrue()
    expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
  end
  local function auditAgain(g, G) G.start(); g.run(); expect(G.audit.complete).toBeTrue() end
  it("after a disconnect the next run judges the tagged pieces again, and they go", function()
    session(function(g, G)
      cutOff(g, G); auditAgain(g, G)
      local n = #g.sends
      G.command("scrap go"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL|GEAR LIST ALL|GEAR CLEANUP JUNK|GEAR LIST ALL|GEAR CLEANUP JUNK CONFIRM|GEAR LIST ALL")
      expect(keys(G.data)).toBe(sorted(STAYS))
    end)
  end)
  -- The best of a group with a leftover tag: 8360 when 5457 is gone. `between` = what happens before `go`
  local function leftover(how, between)
    it("a leftover tag on the best of its group: no CONFIRM " .. how, function()
      for _, c in ipairs({ { 8360, 5457 } }) do
        for _, command in ipairs({ "scrap go", "scrap istarion go", "scrap go" }) do
          session(function(g, G)
            between(g, G, c[1], c[2])
            local n = #g.sends
            G.command(command); g.run()
            if #g.after(n) ~= 1 then error(command .. " sent " .. #g.after(n) .. "\n" .. table.concat(g.said, "\n", #g.said - 3)) end
            expect(g.confirms()).toBe(0); expect(g.gone[c[1]]).toBeNil()
            if not (has(g.text(), "GEAR UNTAG " .. c[1] .. " keeps it") or has(g.text(), "outside this set have the junk tag")) then error("not named: " .. c[1]) end
          end)
        end
      end
    end)
  end
  leftover("in the same session", function(g, G, id, better) audited(g, G); g.junked[id], g.gone[better] = true, true end)
  leftover("after a client restart", function(g, G, id, better)
    cutOff(g, G); g.gone[better] = true
    G.data, G.audit = {}, nil; G.load(); auditAgain(g, G)
    expect(g.junked[id]).toBeTrue()
  end)
  leftover("after a list with a filter", function(g, G, id, better)
    audited(g, G); g.junked[id], g.gone[better] = true, true
    g.hide = { [id] = true, [144] = true }; G.command("scrap"); g.run(); g.hide = {}
  end)
  leftover("in a run whose own list lacks the better one", function(g, G, id, better) audited(g, G); g.junked[id], g.hide[better] = true, true end)
  leftover("after an audit of another character", function(g, G, id, better)
    audited(g, G); g.junked[id], g.gone[better] = true, true
    g.list, g.answers = LIST, {}; auditAgain(g, G); expect(G.data[9916] ~= nil).toBeTrue()
    real(g, G); auditAgain(g, G); expect(G.data[9916]).toBeNil()
  end)
  it("GEAR JUNK of the player on the best of its own kind: `go` refuses with the two commands, `go tagged` scraps it", function()
    session(function(g, G)
      audited(g, G)
      send("GEAR JUNK 20136"); g.run() -- [Gnoll]-like kind of its own: no other piece of its kind is better
      local n = #g.sends
      G.command("scrap go"); g.run()
      expect(#g.after(n)).toBe(1); expect(g.confirms()).toBe(0)
      expect(has(g.text(), "the best of its kind in its set, slot and category; GEAR UNTAG 20136 keeps it")).toBeTrue(); expect(has(g.text(), "gearaudit scrap go tagged")).toBeTrue()
      G.command("scrap go tagged"); g.run()
      expect(keys(g.gone)).toBe(sorted(join(GOES, { 20136 }))); expect(has(g.text(), "SCRAP -- 12 pieces go (1 had the junk tag before)")).toBeTrue()
    end)
  end)
  it("`go tagged` on the best of a group: the next best one stays, and no untagged piece goes for it", function()
    session(function(g, G)
      audited(g, G)
      g.junked[1504], g.junked[15142] = true, true -- heal on kill 4%, and a 3%; the two others are 3% and 1%
      G.command("scrap go tagged"); g.run()
      expect(g.gone[1504] and g.gone[15142] and g.gone[19789]).toBeTrue(); expect(g.gone[7414]).toBeNil()
    end)
  end)
  it("a worn piece with the junk tag stops it, also with `tagged`", function()
    session(function(g, G)
      audited(g, G)
      g.junked[11866] = true
      local n = #g.sends
      G.command("scrap go"); g.run(); G.command("scrap go tagged"); g.run()
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL|GEAR LIST ALL") -- before any tag goes out
      expect(g.confirms()).toBe(0); expect(has(g.text(), "you wear it; GEAR UNTAG 11866 keeps it")).toBeTrue()
    end)
  end)
  it("a piece under the junk tag that is newer than the audit, or changed, is named too", function()
    session(function(g, G)
      audited(g, G)
      edit(g, 7414, "^7414 ", "7415 "); edit(g, 19789, "63/70", "70/70"); g.junked[7415], g.junked[19789] = true, true
      G.command("scrap go"); g.run()
      expect(g.confirms()).toBe(0); expect(has(g.text(), "newer than the audit; GEAR UNTAG 7415 keeps it")).toBeTrue()
      expect(has(g.text(), "changed since the audit; GEAR UNTAG 19789 keeps it")).toBeTrue()
      G.command("scrap go tagged"); g.run()
      expect(g.gone[7415] and g.gone[19789]).toBeTrue()
    end)
  end)
  it("a stopped run looks once whether its tags came off, and names those that did not", function()
    session(function(g, G)
      audited(g, G)
      g.deafToUntag = true
      G.command("scrap go"); g.untilSent("^GEAR CLEANUP JUNK$")
      local n = #g.sends
      G.command("stop"); g.run()
      expect(table.concat(g.after(n), "|"):gsub(" [%d ]+", "")).toBe("GEAR UNTAG|GEAR LIST ALL")
      expect(has(g.text(), "11 piece(s) still have the junk tag. To take it off:")).toBeTrue(); expect(has(g.text(), "GEAR UNTAG 2814 5515")).toBeTrue()
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
    end)
    session(function(g, G) -- and when that list does not come
      audited(g, G)
      G.command("scrap go"); g.untilSent("^GEAR CLEANUP JUNK$")
      g.list = { R21.list[1] }
      G.command("stop"); g.run(); g.tick(60)
      expect(has(g.text(), "may still have the junk tag: LEVI did not see the list.")).toBeTrue(); expect(G.state.phase).toBe("IDLE")
    end)
  end)

  -- A load of the scripts into the open client, in the middle of a run
  it("a reload after GEAR JUNK takes the tags off and says so", function()
    for _, at in ipairs({ "^GEAR JUNK", "^GEAR CLEANUP JUNK$" }) do
      session(function(g, G)
        audited(g, G)
        G.command("scrap go"); g.untilSent(at)
        local n = #g.sends
        dofile(GEAR_AUDIT); g.run()
        expect(has(g.text(), "Nothing scrapped: the scripts were loaded again.")).toBeTrue()
        expect(sentUntag(g, n) ~= "").toBeTrue(); expect(g.confirms()).toBe(0)
        for _, id in ipairs(GOES) do if g.junked[id] then error("still tagged: " .. id) end end
        expect(g.armed()).toBeFalse(); expect(G.state.phase).toBe("IDLE")
      end)
    end
  end)
  it("a reload after the CONFIRM says that LEVI is not sure", function()
    session(function(g, G)
      audited(g, G)
      G.command("scrap go"); g.untilSent("CONFIRM$")
      local n = #g.sends
      dofile(GEAR_AUDIT)
      expect(has(g.text(), "NOT SURE")).toBeTrue(); expect(#g.after(n)).toBe(0); expect(has(g.text(), "Nothing scrapped")).toBeFalse()
    end)
  end)
  it("a job of another version that cannot answer says it in general words", function()
    session(function(g, G)
      G.state.phase, G.state.job = "LISTING", { onFail = function() error("old") end }
      dofile(GEAR_AUDIT)
      expect(has(g.text(), "A scrap or a restore was running")).toBeTrue()
    end)
  end)
  -- ANY LIST, ANY EVENT. Small lists with few sets, slots, numbers and kinds, so that ties and near ties are common; one event at
  -- a random answer of the game; then a second run. At each CONFIRM the game's own books are judged by a score of our own.
  it("200 random lists: no worn piece goes, and what goes has a better one that stays, or the player named it", function()
    local seed = 20261221
    local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n + 1 end
    local KIND = { { "cutting damage", 10, "damage" }, { "poison damage", 10, "damage" }, { "[Mhun] damage", 5, "damage" }, { "[Buckawn] damage", 5, "damage" },
      { "rage cooldown", 2.5, "rage" }, { "cauterise", 2, "defence" } }
    local SETS, SLOTS = { "kelstaad", "istarion" }, { "feet", "hands" }
    local function rowOf(id, worn)
      return ("%-8s%-29s%-15s%-9s%-11s%s"):format((worn and "*" or "") .. id, KIND[rnd(#KIND)][1] .. " " .. (rnd(3) + 3) .. "%", "-", SLOTS[rnd(2)], SETS[rnd(2)], rnd(3) * 10 .. "/60")
    end
    local function judge(ln) -- group (set, slot, category AND kind: the effect words) and points of a row, from its own words
      local worn, id, effect, n, slot, set = ln:match("^(%*?)(%d+)%s+(%S.-) (%d+)%%%s+%-%s+(%a+)%s+(%a+)")
      if not id then return nil end
      for _, k in ipairs(KIND) do if k[1] == effect then return { id = tonumber(id), worn = worn ~= "", group = set .. slot .. k[3] .. "|" .. k[1], points = n * k[2] } end end
      error("a row that the test cannot read: " .. ln)
    end
    local confirms, gone, named, stopped = 0, 0, 0, 0
    for case = 1, 200 do
      session(function(g, G)
        local rows, ids, worn, inWorn = {}, {}, {}, {}
        for i = 1, 4 + rnd(8) do
          ids[i] = 100 + i
          local ln = rowOf(ids[i], false)
          local slot = ln:match(" (%a+) +%a+ +%d+/60$")
          if rnd(4) == 1 and not inWorn[slot] then inWorn[slot] = true; ln = "*" .. ln:sub(1, 3) .. ln:sub(5) end
          rows[i] = ln
          if rnd(6) == 1 then g.junked[ids[i]] = true end
        end
        g.list = join(LIST[1], LIST[2], rows, LIST[2], LIST[#LIST])
        G.start(); g.run(); g.run(10)
        if not (G.audit and G.audit.complete) then error("case " .. case .. ": no audit") end
        local function anyId() return ids[rnd(#ids)] end
        local function change(id, f) g.list = join(g.list); for i, ln in ipairs(g.list) do if ln:find("^%*?" .. id .. " ") then g.list[i] = f(ln) end end end
        local events = {
          function() G.command("stop"); stopped = stopped + 1 end,
          function() g.hide = { [anyId()] = true, [anyId()] = true } end,
          function() g.gone[anyId()] = true end,
          function() g.junked[anyId()] = true end,
          function() g.junked[anyId()] = nil end,
          function() change(anyId(), function(ln) return (ln:gsub(" %d%%", " " .. (rnd(3) + 3) .. "%%", 1)) end) end,
          function() change(anyId(), function(ln) return ln:sub(1, 1) == "*" and ln:sub(2, 4) .. " " .. ln:sub(5) or "*" .. ln:sub(1, 3) .. ln:sub(5) end) end,
          function() g.offline(); if G.state.phase ~= "IDLE" then G.fail("disconnected.", true) end end,
          function() end,
        }
        for run = 1, 2 do
          local tagged, before, event, at, k, last = rnd(3) == 1, nil, events[rnd(#events)], rnd(7), 0, nil
          if run == 2 then event = events[#events]; g.hide = {} end
          local destroyed = {}
          g.onCommand = function(c)
            k = k + 1
            if k == at and not c:find("CONFIRM") then event() elseif k == at + 1 then g.hide = {} end
            if not before then before = {}; for id in pairs(g.junked) do before[id] = true end end
            if not c:find("CONFIRM") then return end
            confirms = confirms + 1
            local below, doomed, stays = false, {}, {}
            for _, ln in ipairs(g.rows()) do
              if ln:find("^Junk %(") then below = true end
              local p = judge(ln)
              if p and below then
                if p.worn then error("case " .. case .. ": a worn piece has the tag at the CONFIRM: " .. p.id) end
                doomed[#doomed + 1] = p
              elseif p then stays[#stays + 1] = p end
            end
            for _, d in ipairs(doomed) do
              local ok = false
              for _, s in ipairs(stays) do if s.group == d.group and s.points >= d.points then ok = true end end
              gone = gone + 1; destroyed[d.id] = true
              if not ok then
                if not (tagged and before[d.id]) then error("case " .. case .. ": " .. d.id .. " went, and nothing as good stays\n" .. table.concat(g.rows(), "\n")) end
                named = named + 1
              end
            end
          end
          local had, was = {}, #g.sends
          for id in pairs(G.data) do had[id] = true end
          G.command("scrap go" .. (tagged and " tagged" or "")); g.run(); g.run(10)
          if G.state.phase ~= "IDLE" then g.tick(60); g.run(10) end
          if G.state.phase ~= "IDLE" or g.armed() then error("case " .. case .. ": it still runs") end
          for id in pairs(had) do if not G.data[id] and not destroyed[id] then error("case " .. case .. ": " .. id .. " left the audit, and nobody destroyed it") end end
          g.onCommand = nil
        end
      end)
    end
    -- the cases say something: pieces went, some by name only, and runs were stopped
    if confirms < 40 or gone < 120 or named < 10 or stopped < 3 then error(("too tame: %d confirms, %d gone, %d named, %d stopped"):format(confirms, gone, named, stopped)) end
  end)
  it("no list after the CONFIRM: it says that it is not sure, and the audit no longer counts", function()
    session(function(g, G)
      audited(g, G)
      g.onConfirm = function() g.list = { R21.list[1] } end
      G.command("scrap go"); g.run(); g.tick(60)
      expect(has(g.text(), "NOT SURE")).toBeTrue(); expect(has(g.text(), "Nothing scrapped")).toBeFalse()
      expect(G.audit).toBeNil(); expect(G.state.phase).toBe("IDLE")
    end)
  end)
end)

describe("gearaudit restore", function()
  local ORDER = { 16213, 2840, 11866, 24885, 16085 }
  local function audited(g, G) real(g, G); G.start(); g.run() end
  local function restores(g, n)
    local out = {}
    for _, c in ipairs(g.after(n)) do
      if c:find("^GEAR RESTORE") then out[#out + 1] = c elseif c ~= "GEAR LIST ALL" then error("sent: " .. c) end
    end
    return table.concat(out, "|")
  end

  it("alone it sends GEAR LIST ALL only, and shows the worn pieces, the fewest months first", function()
    session(function(g, G)
      audited(g, G)
      G.config.display.width = 110
      local n, m = #g.sends, #g.said
      G.command("restore"); g.run()
      G.config.display.width = nil
      expect(table.concat(g.after(n), "|")).toBe("GEAR LIST ALL"); expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      local text, at = table.concat(g.said, "", m + 1), 1
      for _, id in ipairs(ORDER) do
        at = text:find("\n +" .. id .. " ", at)
        if not at then error("not in this order: " .. id) end
      end
      expect(text:find("16213  hands    +8/112 +0/3 +112%? +yes") ~= nil).toBeTrue()
      expect(text:find("2840  head     +9/88 +0/3 +88%? +unsure") ~= nil).toBeTrue()
      expect(has(text, "120 held of 999 at most; by the estimate it pays for 1 of 5 (112)")).toBeTrue()
      expect(has(text, "an ESTIMATE")).toBeTrue()
      expect(has(text, "the estimate for 2840 (88) is above what is left. To try it all the same: GEAR RESTORE 2840")).toBeTrue()
      expect(has(text, "5057")).toBeFalse()
      expect(text:find("[\128-\255]") == nil).toBeTrue()
      for ln in (text .. "\n"):gmatch("([^\n]*)\n") do if #ln > 110 then error("a line of " .. #ln .. ": " .. ln) end end
    end)
  end)
  it("restore go: one at a time, stops at the first that is not paid for, and learns the price", function()
    session(function(g, G)
      audited(g, G)
      local n = #g.sends
      G.command("restore go"); g.run()
      expect(restores(g, n)).toBe("GEAR RESTORE 16213")
      expect(g.ephemera).toBe(8); expect(G.data[16213].monthsLeft).toBe(120); expect(G.data[16213].restored).toBe(1)
      expect(G.restoreRate).toBe(1)
      expect(has(g.text(), "8 -> 120 months for 112 ephemera (1.00 a month of the maximum); 8 held.")).toBeTrue()
      expect(has(g.text(), "the next one, 2840, costs 88 and you hold 8")).toBeTrue()
      expect(has(g.text(), "1 piece restored for 112 ephemera")).toBeTrue()
      expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      expect(g.disk[16213].restored).toBe(1)
    end)
  end)
  it("while the price is an estimate it claims nothing, and names the command to try", function()
    session(function(g, G)
      g.ephemera = 100; audited(g, G)
      local n = #g.sends
      G.command("restore go"); g.run()
      expect(restores(g, n)).toBe("")
      expect(has(g.text(), "LEVI stops at 16213: its ESTIMATE of 112 is above the 100 that you hold. The real price is not known. To try it: GEAR RESTORE 16213.")).toBeTrue()
      expect(has(g.text(), "costs 112")).toBeFalse()
    end)
  end)
  it("a reload after GEAR RESTORE says which one went out", function()
    session(function(g, G)
      audited(g, G)
      G.command("restore go"); g.untilSent("^GEAR RESTORE 16213$")
      dofile(GEAR_AUDIT)
      expect(has(g.text(), "STOPPED -- the scripts were loaded again.")).toBeTrue(); expect(has(g.text(), "GEAR RESTORE 16213 went out")).toBeTrue()
    end)
  end)
  it("with enough of it, each worn piece once, in order, and never an unworn one", function()
    session(function(g, G)
      g.ephemera = 657; audited(g, G)
      local n = #g.sends
      G.command("restore go"); g.run()
      expect(restores(g, n)).toBe("GEAR RESTORE " .. table.concat(ORDER, "|GEAR RESTORE "))
      expect(g.ephemera).toBe(657 - 464); expect(has(g.text(), "no piece that you wear can be restored now")).toBeTrue()
    end)
  end)
  it("another price than the estimate counts for the next piece, and for the next look", function()
    session(function(g, G)
      g.ephemera, g.rate = 210, 0.5; audited(g, G)
      local n = #g.sends
      G.command("restore go"); g.run()
      expect(restores(g, n)).toBe("GEAR RESTORE 16213|GEAR RESTORE 2840|GEAR RESTORE 11866|GEAR RESTORE 24885") -- 56 + 44 + 21 + 34 = 155, then 78 of 55
      expect(has(g.text(), "costs 78 and you hold 55")).toBeTrue()
      local m = #g.said
      G.command("restore"); g.run()
      local text = table.concat(g.said, "\n", m + 1)
      expect(has(text, "0.50 ephemera for each month")).toBeTrue(); expect(has(text, "ESTIMATE")).toBeFalse()
    end)
  end)
  it("waits for the balance before the next command", function()
    session(function(g, G)
      g.ephemera = 657; audited(g, G)
      g.balanceTicks = 6
      G.command("restore go")
      g.untilSent("^GEAR RESTORE 16213$")
      local n = #g.sends
      g.step() -- the game takes it
      for _ = 1, 4 do g.step(); expect(gmcp.Char.Vitals.bal).toBe("0"); expect(#g.after(n)).toBe(0) end
      g.run()
      expect(restores(g, n):find("^GEAR RESTORE 2840|") ~= nil).toBeTrue()
    end)
  end)
  it("skips a piece at its maximum and one with three restorations", function()
    session(function(g, G)
      g.ephemera = 657; audited(g, G)
      G.data[16213].restored = 3
      g.list = join(R21.list)
      for i, ln in ipairs(g.list) do if ln:find("^%*2840") then g.list[i] = ln:gsub(" 9/88", " 90/88") end end
      local n = #g.sends
      G.command("restore"); g.run()
      expect(has(g.text(), "used up")).toBeTrue(); expect(g.text():find("90/88 +0/3 +88%? +full") ~= nil).toBeTrue()
      G.command("restore go"); g.run()
      expect(restores(g, n)).toBe("GEAR RESTORE 11866|GEAR RESTORE 24885|GEAR RESTORE 16085")
    end)
  end)

  local function refuses(why, arrange, said)
    it("sends nothing " .. why, function()
      session(function(g, G)
        audited(g, G)
        arrange(g, G)
        local n = #g.sends
        G.command("restore go"); g.run()
        expect(#g.after(n)).toBe(0); expect(has(g.said[#g.said], said)).toBeTrue()
      end)
    end)
  end
  refuses("in the tower", function() ataxiaBasher.inMnemosyne = true end, "in the tower")
  refuses("in a wade", function() ataxiaNightly = { inWade = function() return true end } end, "in the tower")
  refuses("while the basher is on", function() ataxiaBasher.enabled = true end, "the basher is on")
  refuses("in a fight", function() ataxiaNightly = { inFight = function() return true end } end, "a fight is on")
  refuses("while prone", function() ataxia = { afflictions = { prone = true } } end, "prone")

  local function stopsAfter(why, arrange, said, act)
    it("stops after the first: " .. why, function()
      session(function(g, G)
        g.ephemera = 657; audited(g, G)
        arrange(g, G)
        local n = #g.sends
        G.command("restore go")
        if act then act(g, G) end
        g.run()
        expect(restores(g, n)).toBe("GEAR RESTORE 16213")
        if not has(g.text(), said) then error("not said: " .. said .. "\n" .. table.concat(g.said, "\n", #g.said - 6)) end
        expect(G.state.phase).toBe("IDLE"); expect(g.armed()).toBeFalse()
      end)
    end)
  end
  stopsAfter("the game did nothing, and its words are shown", function(g)
    g.onRestore = function() return { "(made up) You cannot do that." } end
  end, "(made up) You cannot do that.")
  stopsAfter("the months went up and no ephemera went", function(g) g.rate = 0 end, "that is no restore")
  stopsAfter("the ephemera went and no month came", function(g)
    g.onRestore = function() g.ephemera = g.ephemera - 112; return {} end
  end, "that is no restore")
  stopsAfter("the piece is not worn any more", function(g)
    g.onRestore = function() g.list = join(g.list); for i, ln in ipairs(g.list) do if ln:find("^%*16213") then g.list[i] = ln:gsub("^%*16213", "16213 ") end end; return {} end
  end, "no longer in the list as a piece that you wear")
  stopsAfter("a fight began", function(g)
    g.afterRestore = function() ataxiaNightly = { inFight = function() return true end } end
  end, "a fight is on")
  stopsAfter("gearaudit stop", function() end, "you stopped it", function(g, G)
    g.untilSent("^GEAR RESTORE 16213$")
    g.step(); G.command("stop")
  end)
  stopsAfter("the balance does not come back", function(g) g.balanceTicks = 10000 end, "did not come back in 20 seconds")
  it("sends no restore without balance or equilibrium", function()
    for _, v in ipairs({ { bal = "0", eq = "1" }, { bal = "1", eq = "0" } }) do
      session(function(g, G)
        audited(g, G)
        gmcp = { Char = { Vitals = v } }
        local n = #g.sends
        G.command("restore go"); g.run()
        expect(restores(g, n)).toBe(""); expect(has(g.text(), "did not come back")).toBeTrue()
      end)
    end
  end)
  it("takes no other word", function()
    session(function(g, G)
      audited(g, G)
      local n = #g.sends
      G.command("restore 5057"); g.run()
      expect(#g.after(n)).toBe(0); expect(has(g.said[#g.said], "Usage")).toBeTrue()
    end)
  end)
end)

describe("what an effect says is read line by line", function()
  local DMG = "Your attacks will deal 10% bonus damage."
  it("a line of somebody else gives no points", function()
    for _, chat in ipairs({ 'Bob says, "Your attacks will deal 50% bonus damage."', "Bob nods. Your attacks will deal 50% bonus damage.",
      "(Market): Bob says, \"Increases your chance to deal a critical hit by 9%.\"" }) do
      local good, bad = gearAudit.effectLines({ DMG, chat })
      expect(#good).toBe(1); expect(bad[1]).toBe(chat)
      expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = { chat } }))).toBe(0)
    end
  end)
  it("a sentence on two lines is whole", function()
    local two = { "When sustaining bleeding from a denizen, you will", "automatically clot 24% of it." }
    expect(#gearAudit.unreadEffects({ effects = two })).toBe(0)
  end)
  it("one known limit does not answer for another one", function()
    local odd = "This effect persists only on a Tuesday."
    expect(#gearAudit.unreadEffects({ effects = { DMG, MNEM }, constraint = "mnemosyne" })).toBe(0)
    expect(#gearAudit.unreadEffects({ effects = { DMG, MNEM, odd }, constraint = "mnemosyne" })).toBe(1)
    expect(#gearAudit.unreadEffects({ effects = { DMG, odd }, constraint = "desert" })).toBe(0)
    expect(#gearAudit.unreadEffects({ effects = { DMG, odd, "This effect persists only at sea." }, constraint = "desert" })).toBe(1)
  end)
end)

describe("the score of a piece knows the list's limits", function()
  local DMG = { "Your attacks will deal 10% bonus damage." }
  it("discounts a place and a denizen type, and not the Mnemosyne", function()
    local full = gearAudit.calculateScore(gearAudit.scoreGear({ effects = DMG }))
    expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = DMG, constraint = "desert" }))).toBe(full / 2)
    expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = DMG, denizenType = "Gnoll" }))).toBe(full / 2)
    expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = DMG, constraint = "mnemosyne" }))).toBe(full)
    -- both: the Mnemosyne is no discount, the denizen type is
    expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = DMG, constraint = "mnemosyne", denizenType = "Gnoll" }))).toBe(full / 2)
    expect(gearAudit.calculateScore(gearAudit.scoreGear({ effects = { DMG[1], MNEM }, denizenType = "Gnoll" }))).toBe(full / 2)
  end)
  it("at equal score the rarer piece is first, then the one that lasts longer", function()
    session(function(_, G)
      G.data = {
        [1] = { id = 1, slot = "chest", effects = DMG, rarity = "common", monthsLeft = 60 },
        [2] = { id = 2, slot = "chest", effects = DMG, rarity = "rare", monthsLeft = 5 },
        [3] = { id = 3, slot = "chest", effects = DMG, rarity = "common", monthsLeft = 2 },
      }
      local items = G.getBisBySlot().chest
      expect(items[1].gear.id).toBe(2); expect(items[2].gear.id).toBe(1); expect(items[3].gear.id).toBe(3)
    end)
  end)
end)

-- The real answers of 2026-12-15 06:02, each with its own row of the captured list.
describe("the probes of a trinket, of celerity boots and of a denizen race", function()
  local answers, ids = {}, { 5511, 11866, 9916, 126, 5057, 2776 }
  do
    local f = assert(io.open("kb/raw/live/gear_probes_trinket_celerity_2026-12-15.txt", "rb"))
    local src = f:read("*a"):gsub("\r", ""); f:close()
    local n, block = 0, {}
    for ln in src:gmatch("[^\n]+") do
      if not ln:find("^#") then
        block[#block + 1] = ln
        if ln:find("[Mark as junk]", 1, true) then n = n + 1; answers[ids[n]], block = block, {} end
      end
    end
  end
  local function audited(change)
    local got
    session(function(g)
      g.list = { LIST[1], LIST[2] }
      for _, ln in ipairs(ROWS) do
        local id = gearAudit.parseListRow(ln).id
        if answers[id] then g.list[#g.list + 1] = ln; g.answers[id] = answers[id] end
      end
      g.list[#g.list + 1] = LIST[#LIST - 1]
      g.list[#g.list + 1] = LIST[#LIST]
      if change then change(g) end
      gearAudit.start(); g.run()
      got = { data = gearAudit.data, complete = gearAudit.audit and gearAudit.audit.complete, saves = g.saves }
    end)
    return got
  end
  local function points(gear) return (gearAudit.calculateScore(gearAudit.scoreGear(gear))) end

  it("are all accepted, the trinkets without a Set line too", function()
    local got = audited()
    for _, id in ipairs(ids) do expect(got.data[id] ~= nil and #(got.data[id].effects or {}) > 0).toBeTrue() end
    expect(got.complete).toBeTrue()
  end)
  it("a place limit on celerity counts half, not the battlerage share", function()
    local got = audited()
    expect(points(got.data[9916])).toBe(8)
    expect(points(got.data[126])).toBe(4)
    expect(gearAudit.summarizeEffect(got.data[126].effects):find("(Blighted)", 1, true) ~= nil).toBeTrue()
  end)
  it("an answer of one month less is still this piece; two less is not", function()
    local function older(by)
      return audited(function(g)
        local t = {}
        for i, ln in ipairs(answers[5057]) do t[i] = ln:gsub("44/47 months", (44 - by) .. "/47 months") end
        g.answers[5057] = t
      end)
    end
    expect(older(1).complete).toBeTrue()
    expect(older(2).complete == true).toBe(false)
  end)
  it("a row with unknown marks at both ends replaces nothing", function()
    local got = audited(function(g) g.list[3] = "!" .. g.list[3] .. " [junk]" end)
    expect(got.saves).toBe(0)
  end)
end)

describe("the effect families of the captured list", function()
  local seen = {}
  for _, ln in ipairs(ROWS) do local row = gearAudit.parseListRow(ln); seen[(family(row))] = row end
  it("each has a wording on file, or stands in the list of those that have none", function()
    local none = {}
    for _, f in ipairs(UNWORDED) do none[f] = true; expect(seen[f] ~= nil).toBeTrue() end
    for f in pairs(seen) do
      if (WORDED[f] ~= nil) == (none[f] == true) then error("family: " .. f) end
    end
  end)
  for fam, words in pairs(WORDED) do
    it("summarised implies scored, and read whole: " .. fam, function()
      local text = words:format("12"):gsub("<type>", "undead")
      expect(gearAudit.summarizeEffect({ text }) ~= text).toBeTrue()
      expect((gearAudit.calculateScore(gearAudit.scoreEffect({ text }))) > 0).toBeTrue()
      expect(#gearAudit.unreadEffects({ effects = { text, MNEM } })).toBe(0)
    end)
  end
end)

describe("the rage floor comes from gear that we wear", function()
  local SUMMARY = "Your attacks will deal 23% bonus damage so long as you have 40 battlerage or more."
  local function floorAfter(lines, act)
    local got
    session(function(g)
      for _, ln in ipairs(lines) do g.feed(ln) end
      if act then act(g) end
      got = ataxiaBasher.rageFloor
    end)
    return got
  end
  it("a probe of an unequipped piece does not set it", function()
    expect(floorAfter(PROBES[11206])).toBeNil()
  end)
  it("nor when a page ends inside the probe, whatever the time", function()
    local paged = {}
    for _, ln in ipairs(PROBES[11206]) do
      if ln == "Effects:" then paged = join(paged, MORE, PROMPT) end
      paged[#paged + 1] = ln
    end
    session(function(g)
      for _, ln in ipairs(paged) do g.clock = g.clock + 3; g.feed(ln) end
      expect(ataxiaBasher.rageFloor).toBeNil()
    end)
  end)
  it("nor when its status says more", function()
    local odd = {}
    for i, ln in ipairs(PROBES[11206]) do odd[i] = (ln:gsub("unequipped", "preserved, unequipped")) end
    expect(floorAfter(odd)).toBeNil()
  end)
  it("a probe of an equipped piece does, and so does the summary with no Status line", function()
    local worn = {}
    for i, ln in ipairs(PROBES[11206]) do worn[i] = (ln:gsub("unequipped", "equipped")) end
    expect(floorAfter(worn)).toBe(40)
    expect(floorAfter({ SUMMARY })).toBe(40)
  end)
  it("the summary counts right after a probe of an unequipped piece", function()
    local other = {} -- a probe whose effect names no threshold
    for _, ln in ipairs(PROBES[11206]) do if ln ~= SUMMARY then other[#other + 1] = ln end end
    expect(floorAfter(join(other, SUMMARY))).toBe(40) -- its closing rule ended it
    expect(floorAfter({ "Status:                  unequipped", PROMPT, SUMMARY })).toBe(40) -- the prompt ended it
  end)
  it("a chat that quotes the sentence does not set it", function()
    local quote = 'Bob tells you, "' .. SUMMARY .. '"'
    expect(gearAudit.parseRageThreshold(quote)).toBeNil()
    for _, p in ipairs(TL.patterns(FLOOR_TRIGGER)) do
      if p.type ~= 7 then expect(TL.matches(p.pat, p.type, quote)).toBeFalse() end
    end
    expect(floorAfter({ 'Bob tells you, "' .. SUMMARY .. '"', "(Market): Bob says, \"" .. SUMMARY .. "\"" })).toBeNil()
  end)
  local TOWER = "This effect persists only within the waters of the Mnemosyne."
  -- Feeds as Mudlet does: the game line counter first, then trigger 380. Returns the floor and its tower-only mark.
  local function marked(lines, saved)
    local floor, mark
    local keepTemp = ataxiaTemp
    ataxiaTemp = { gameLine = 0 }
    session(function(g)
      for k, v in pairs(saved or {}) do ataxiaBasher[k] = v end
      for _, ln in ipairs(lines) do ataxiaTemp.gameLine = ataxiaTemp.gameLine + 1; g.feed(ln) end
      floor, mark = ataxiaBasher.rageFloor, ataxiaBasher.rageFloorTower
    end)
    ataxiaTemp = keepTemp
    return floor, mark
  end
  it("the tower-only line right after the sentence marks the floor", function()
    local floor, mark = marked({ SUMMARY, TOWER })
    expect(floor).toBe(40); expect(mark).toBe(true)
  end)
  it("without that line, or with it further down, there is no mark", function()
    expect(select(2, marked({ SUMMARY }))).toBeNil()
    expect(select(2, marked({ SUMMARY, "You gain 6% resistance against physical blunt damage.", TOWER }))).toBeNil()
  end)
  it("a piece without the limit clears the mark", function()
    local _, mark = marked({ SUMMARY }, { rageFloor = 40, rageFloorTower = true })
    expect(mark).toBeNil()
  end)
  it("the unequipped piece's limit marks nothing", function()
    local _, mark = marked({ "Status:                  unequipped", SUMMARY, TOWER }, { rageFloor = 25 })
    expect(mark).toBeNil()
  end)
  it("a saved floor without a mark is judged once from the worn chest piece", function()
    local function judge(saved, gear)
      local mark, checked
      session(function(_, G)
        for k, v in pairs(saved) do ataxiaBasher[k] = v end
        G.data = { [24885] = gear }
        G.markTowerFloor()
        mark, checked = ataxiaBasher.rageFloorTower, ataxiaBasher.rageFloorTowerChecked
      end)
      return mark, checked
    end
    local chest = { worn = true, slot = "chest", constraint = "mnemosyne", effects = { SUMMARY, TOWER } }
    expect(judge({ rageFloor = 40 }, chest)).toBe(true)
    expect(judge({ rageFloor = 25 }, chest)).toBeNil() -- a floor of another number is the player's own
    expect(judge({ rageFloor = 40, rageFloorTowerChecked = true }, chest)).toBeNil()
    expect(judge({ rageFloor = 40 }, { worn = false, slot = "chest", constraint = "mnemosyne", effects = { SUMMARY } })).toBeNil()
  end)
  it("an audit sets nothing, whatever it probes", function()
    session(function(g, G)
      ataxiaBasher.rageFloor = 25
      G.start(); g.run() -- 24885 is worn and says 40
      expect(G.data[24885].worn).toBeTrue()
      expect(ataxiaBasher.rageFloor).toBe(25)
    end)
  end)
end)
