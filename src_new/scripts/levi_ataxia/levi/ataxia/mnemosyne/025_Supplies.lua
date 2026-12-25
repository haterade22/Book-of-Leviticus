--[[mudlet
type: script
name: Supplies
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    ============================================================================
    SUPPLIES: do we have the cures for one long wade? (`levi supplies`, and `gowade` first)
    ============================================================================
    The maintainer, 2026-12-16: before `gowade` leaves, check that we have enough herbs, minerals, salves
    and elixirs to last, compared with the maximum that the game and our artefacts allow. This is stage A:
    it only ASKS the game (ELIXSUM, IR) and reads; it buys nothing. Doc: .claude/projects/supplies/README.md.

    What it compares, for each cure that our wades used (SUP.NEED):
      - a herb or a mineral: the count in the rift.
        max = 2500 (HELP 7.14) x the rift vault (rift_expand: x2, x4; Prospero's Greater Vault is x4).
      - an elixir or a salve: the sips in our VIALS (ELIXSUM). A vial holds 200 sips (HELP 18.10.13), so max = vials x 200.
        An empty vial refills itself from the rift while the rift has that fluid ("You quickly refill a stygian vial with a caloric
        salve from your rift"; OURS, 16 times in the wade records of 2026-12-21 to 23: mending 7, caloric 5, health 3, immunity 1). So what a
        wade can drink is the vials AND the rift; with no vial for it, nothing.
        The rift's reserve is shown beside it: max 2000 sips of health and mana, 1000 of the others (HELP 7.14),
        x the faucet (fluid_expansion: x2, x3, x4; the Phaestean Faucet is x4).
      The live rift of 2026-12-16 agrees: bisemutum 10000, mana 8000, epidermal 4000, none above.

    need   = one long wade: tools/supply_use.py (the highest use per hour of any raw wade record x the longest of the
             last 10 wades, without its long pauses). It is OUR use: below it the maintainer's `gowade` stops before it leaves (`gowade force`
             wades anyway); any other player gets the table as advice (019, S.supplies).
             Potash was the most that a replay at the 90% line gave (340 an hour); seven records with that line (v4.7.818 and later) use 291 at most.
    target = 2 x need, but never more than the rift holds. "short" is what is missing to it.
    prices = the cheapest row of the last `DIRECTORY <item>`, typed by the player or asked by `levi restock ... cures` (026).
             A tun's price is per refill of 200 sips (HELP 6.8.5). DIRECTORY <fluid> lists the tuns of that fluid only (OURS, live
             check 217, 2026-12-21). Saved in <profile>/levi_supplies.lua.
    100 ripples (SUP.DEEP): for a fluid the table also says how the vials and the rift stand against that plan.

    Session state: ataxiaTemp.supplies (the asking in flight) and ataxiaTemp.supplyDir (a DIRECTORY listing).
]]--

ataxiaSupplies = ataxiaSupplies or {}
ataxiaTemp = ataxiaTemp or {}
local SUP = ataxiaSupplies

SUP.VIAL_SIPS  = 200                                   -- HELP 18.10.13 "Vials hold 200 sips."
SUP.RIFT_SOLID = 2500                                  -- HELP 7.14: each herb, commodity, reagent, crystal
SUP.RIFT_HM    = 2000                                  -- HELP 7.14: sips of health and mana
SUP.RIFT_FLUID = 1000                                  -- HELP 7.14: most curatives and other fluids
SUP.VAULT  = { 2, 4 }                                  -- rift_expand by level: lesser x2, greater x4 (item catalog)
SUP.FAUCET = { 2, 3, 4 }                               -- fluid_expansion by level: tap x2, spigot x3, faucet x4
SUP.WAIT   = 6                                         -- seconds for each answer; IR is sent after ELIXSUM
SUP.FILL   = 200                                       -- sips in one refill from a tun (HELP 6.8.5, 7.15)
SUP.LONG_HOURS = 5.74                                   -- wade 213 (Runewarden, ripples 1-76), its four pauses of more than an hour not counted
-- tools/supply_use.py --lua, 2026-12-24: for each cure the highest use an hour of any record, nine of 2026-12-21 to 24 (Runewarden 6, Serpent 3) and
-- three of 2026-12-15 (Runewarden 2, Bard 1). Units: sips for a fluid, items for a herb or a mineral.
SUP.NEED = {
  antimony = 341, argentum = 303, arsenic = 196, aurum = 600, calamine = 247, calcite = 4, caloric = 871, cinnabar = 6, cuprum = 125, epidermal = 509,
  ferrum = 1009, frost = 22, health = 1347, immunity = 109, levitation = 15, magnesium = 274, malachite = 40, mana = 839,
  mending = 1862, plumbum = 925, potash = 1673, quartz = 17, quicksilver = 125, realgar = 27, restoration = 87, speed = 32,
  stannum = 170, venom = 24,
}
-- One wade of 100 ripples, in sips: an ESTIMATE from the use by depth, never under one long wade. Its numbers and why: .claude/projects/supplies/README.md, "The
-- use by depth, and a wade of 100 ripples". `levi restock ... cures` fills the emptiest of these first.
SUP.DEEP = {
  mending = 3500, caloric = 2500, health = 2500, mana = 2000, epidermal = 600, immunity = 200, restoration = 150, speed = 100,
  frost = 100, venom = 100, levitation = 100,
}
SUP.DIR_WAIT  = 5                                      -- seconds for the rows of a DIRECTORY
SUP.GMCP_WAIT = 0.5                                    -- seconds for GMCP's rift list (it came within 0.06 s, 2026-12-21)
-- The curing herbs (rift/002): no wade of ours used one (we cure with minerals), so they never block; one line names them.
SUP.HERBS = { "ash", "bayberry", "bellwort", "bloodroot", "cohosh", "elm", "ginger", "ginseng", "goldenseal", "hawthorn",
  "kelp", "kola", "lobelia", "skullcap", "valerian", "sileris", "irid", "pear" }
SUP.HM = { health = true, mana = true }
function ataxiaSupplies_isHerb(name)
  for _, h in ipairs(SUP.HERBS) do if h == name then return true end end
  return false
end

local function say(text)
  if leviEcho then leviEcho("supply", text) elseif ataxiaEcho then ataxiaEcho(text) end
end
local function row(text) if cecho then cecho("\n" .. text) end end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

---------------------------------------------------------------------------
-- Saved prices
---------------------------------------------------------------------------
local function file() return getMudletHomeDir() .. "/levi_supplies.lua" end
function ataxiaSupplies_load()
  local t = {}
  local ok = pcall(table.load, file(), t)
  SUP.data = (ok and type(t) == "table") and t or {}
  SUP.data.prices = SUP.data.prices or {}
end
local function save()
  local ok, e = pcall(table.save, file(), SUP.data)
  if not ok then say("PRICE -- not saved to " .. file() .. ": " .. tostring(e)) end
  return ok
end
if not SUP.data then ataxiaSupplies_load() end

---------------------------------------------------------------------------
-- Parsers (pure: rows in, tables out)
---------------------------------------------------------------------------
local RULE = "^%-%-%-%-%-%-%-%-%-%-"

-- ELIXSUM's name -> our key: "an elixir of health" -> health, "a salve of mending" -> mending,
-- "an epidermal salve" -> epidermal, "nothing" -> _empty. Anything else keeps its whole name.
function ataxiaSupplies_fluidKey(name)
  local n = trim(name):lower()
  if n == "nothing" then return "_empty" end
  return n:match("^an? elixir of (%a+)$") or n:match("^an? salve of (%a+)$") or n:match("^an? (%a+) salve$") or n
end

-- One ELIXSUM row -> key, sips, vials; nil for the header, a rule or anything else.
function ataxiaSupplies_parseElixRow(line)
  local name, sips, vials = (line or ""):match("^(%S.-)%s%s+(%d+)%s+(%d+)%s*$")
  if not name then return nil end
  return ataxiaSupplies_fluidKey(name), tonumber(sips), tonumber(vials)
end

-- The cells of one IR row -> { {count, name}, ... }: "[ 1347] ash   [  145] bayberry ..."
function ataxiaSupplies_parseRiftRow(line)
  local out = {}
  for n, name in (line or ""):gmatch("%[%s*(%d+)%]%s+([^%[]+)") do out[#out + 1] = { tonumber(n), trim(name) } end
  return out
end

-- A reader of the game's rows. feed(line) for every row; .elix and .rift fill in, .elixDone and .riftDone say
-- when each answer ended. The rift's sections are kept: { [name] = { count, section } }.
-- feed() returns "more" on the game's pager line ("[Type MORE if you wish to continue reading. (99% shown)]") while it
-- reads ELIXSUM or IR, and only then (another paged answer, the player's HELP, is not ours to page): the caller sends
-- MORE and the reader goes on where it was. The rows of 2026-12-16 end with the rule, then that line.
function ataxiaSupplies_reader()
  local R = { elix = {}, rift = {}, elixDone = false, riftDone = false }
  local mode, rules, section
  function R.reading() return mode ~= nil end -- inside an answer: a quiet asker (029) hides these rows
  function R.feed(line)
    line = (line or ""):gsub("\r", "")
    if line:find("^%[Type MORE") then return (mode == "elix" or mode == "rift") and "more" or nil end
    if line:find("^Elixir%s+Sips%s+Vials") then mode, rules, R.elix = "elix", 0, {}; return end -- a second answer is not added to the first
    if line:find("^Glancing into your rift, you see:") then mode, rules, section = "rift", 0, nil; return end
    if mode == "elix" then
      if line:find(RULE) then
        rules = rules + 1
        if rules >= 2 then R.elixDone, mode = true, nil end
        return
      end
      local key, sips, vials = ataxiaSupplies_parseElixRow(line)
      if key then
        local e = R.elix[key] or { sips = 0, vials = 0 }
        e.sips, e.vials = e.sips + sips, e.vials + vials
        R.elix[key] = e
      end
    elseif mode == "rift" then
      if line:find(RULE) then
        rules = rules + 1
        if rules >= 2 then R.riftDone, mode = true, nil end
        return
      end
      local cells = ataxiaSupplies_parseRiftRow(line)
      if #cells > 0 then
        for _, c in ipairs(cells) do R.rift[c[2]] = { count = c[1], section = section } end
      elseif line:find("^%a[%a ]*$") then
        section = trim(line):lower()
      end
    end
  end
  return R
end

-- One DIRECTORY row -> gp, item, shop, per (units for that price: a tun is a refill of 200 sips).
-- The game's row has the shop from column 49 with NO parentheses: the mapper's trigger 052 (`^.{47} (.+)$`) blanks
-- it and echoes "(shop)" itself, so the screen shows them and a trigger of ours may see either. The shop is the
-- text from column 49 when column 48 is a space; else the text after the last run of two or more spaces.
function ataxiaSupplies_parseDirRow(line)
  line = (line or ""):gsub("\r", ""):gsub("%s+$", "")
  local gp, rest = line:match("^(%d+)gp(%s.*)$")
  if not gp then return nil end
  rest = rest:gsub("^ ea%f[%A]", "")                -- "12gp ea": the price of one
  local item, shop
  if #line >= 49 and line:sub(48, 48) == " " and line:sub(49, 49) ~= " " then
    local head = line:sub(1, 48)
    item, shop = head:match("^%d+gp ea%s+(.-)%s*$") or head:match("^%d+gp%s+(.-)%s*$"), line:sub(49)
  else
    item, shop = rest:match("^%s+(.-)%s%s+(%S.*)$")
  end
  if not item or not shop or item == "" then return nil end
  shop = trim(shop):gsub("^%((.*)%)$", "%1")
  item = trim(item)
  return tonumber(gp), item, shop, item:find("%f[%a]tun%f[%A]") and SUP.FILL or 1
end

---------------------------------------------------------------------------
-- The maxima, from our artefacts (misc_scripts/033)
---------------------------------------------------------------------------
local function factor(power, by)
  local lvl = ataxia_artefactLevel and ataxia_artefactLevel(power) or 0
  if lvl <= 0 then return 1 end
  return by[math.min(lvl, #by)]
end
function ataxiaSupplies_riftMax(item)
  if SUP.HM[item] then return SUP.RIFT_HM * factor("fluid_expansion", SUP.FAUCET) end
  if ataxiaSupplies_isFluid(item) then return SUP.RIFT_FLUID * factor("fluid_expansion", SUP.FAUCET) end
  return SUP.RIFT_SOLID * factor("rift_expand", SUP.VAULT)
end
local FLUIDS = { health = 1, mana = 1, immunity = 1, speed = 1, frost = 1, levitation = 1, venom = 1,
  mending = 1, caloric = 1, epidermal = 1, restoration = 1, mass = 1 }
function ataxiaSupplies_isFluid(item) return FLUIDS[item] ~= nil end

---------------------------------------------------------------------------
-- The comparison (pure)
---------------------------------------------------------------------------
-- elix: { key = {sips, vials} }, rift: { name = {count} or a number }. `whole` = { elix = bool, rift = bool }
-- (default both true): an answer that the pager cut is not whole, and an item missing from a cut answer is NOT
-- READ (have = nil), never 0. An item missing from a whole answer is 0: the game lists only what we hold.
-- Returns the rows (sorted: short first), the items below one long wade, and a summary { leftOut, herbs, total,
-- priced, unpriced, notRead }.
function ataxiaSupplies_evaluate(elix, rift, need, prices, whole)
  need, prices = need or SUP.NEED, prices or {}
  whole = whole or { elix = true, rift = true }
  local function riftCount(name)
    local v = rift[name]
    if type(v) == "table" then v = v.count end
    if v == nil and not whole.rift then return nil end
    return tonumber(v) or 0
  end
  local rows, below, total, priced, unpriced, notRead = {}, {}, 0, 0, {}, {}
  for item, n in pairs(need) do
    local r = { item = item, need = n, target = 2 * n, riftMax = ataxiaSupplies_riftMax(item) }
    if ataxiaSupplies_isFluid(item) then
      -- The vials: a wade drinks from them; an empty one refills itself from the rift while the rift has that fluid.
      local e = elix[item] or (whole.elix and { sips = 0, vials = 0 }) or nil
      r.fluid, r.rift = true, riftCount(item)
      if e then r.all = e.sips + (e.vials > 0 and r.rift or 0) end -- what the wade can drink; a rift that was not read counts for nothing
      if e then r.have, r.max = e.sips, e.vials * SUP.VIAL_SIPS end
      if r.have then r.gap = math.max(0, r.max - r.have) + math.max(0, r.riftMax - (r.rift or r.riftMax)) end
    else
      r.have, r.max = riftCount(item), r.riftMax
      r.all = r.have
      r.target = math.min(r.target, r.max) -- a rift with no vault holds 2500: no buying past it
      if r.have then r.gap = math.max(0, r.max - r.have) end
    end
    if r.have == nil then
      notRead[#notRead + 1] = item
      r.below, r.short, r.gap = false, nil, 0
    else
      r.short = math.max(0, r.target - r.all)
      r.below = r.all < n
    end
    if r.below then below[#below + 1] = item end
    local p = prices[item]
    if p and r.gap > 0 then
      r.price = p
      r.cost = math.ceil(r.gap / (p.per or 1)) * p.gp
      total, priced = total + r.cost, priced + 1
    elseif r.gap > 0 then
      unpriced[#unpriced + 1] = item
    end
    rows[#rows + 1] = r
  end
  local function share(r) return r.all and r.all / math.max(1, r.need) or -1 end
  table.sort(rows, function(a, b)
    local fa, fb = share(a), share(b)
    if fa ~= fb then return fa < fb end
    return a.item < b.item
  end)
  table.sort(below)
  table.sort(unpriced)
  table.sort(notRead)
  -- The rift's other items: what no curing path of our wades used (commodities, crystals, inks, venoms ...).
  local leftOut, herbs = 0, {}
  for name in pairs(rift) do
    if ataxiaSupplies_isHerb(name) then herbs[#herbs + 1] = { name, riftCount(name) or 0 }
    elseif not need[name] then leftOut = leftOut + 1 end
  end
  table.sort(herbs, function(a, b) return a[2] < b[2] end)
  return rows, below, { leftOut = leftOut, herbs = herbs, total = total, priced = priced, unpriced = unpriced,
    notRead = notRead }
end

---------------------------------------------------------------------------
-- The table
---------------------------------------------------------------------------
local function priceText(r)
  if not r.price then return "--" end
  return r.price.gp .. (r.price.per > 1 and "/" .. r.price.per or "") .. "gp"
end
local function num(v) return v == nil and "?" or tostring(v) end

-- The fluids against the plan for 100 ripples: vials + rift / plan, three to a row, the shortest first.
function ataxiaSupplies_deepLines(rows)
  local cells, short = {}, 0
  for _, r in ipairs(rows) do
    local plan = r.fluid and SUP.DEEP[r.item]
    if plan then
      local have = r.have and r.rift and (r.have + r.rift) or nil
      local miss = have and math.max(0, plan - have)
      if miss and miss > 0 then short = short + 1 end
      cells[#cells + 1] = { share = have and have / plan or -1, item = r.item,
        text = r.item .. " " .. num(have) .. "/" .. plan .. (miss and miss > 0 and (" short " .. miss) or "") }
    end
  end
  table.sort(cells, function(a, b) if a.share ~= b.share then return a.share < b.share end return a.item < b.item end)
  local out = { "a wade of 100 ripples (an ESTIMATE), sips in the vials and the rift / the plan: " .. short .. " short" }
  for i = 1, #cells, 3 do
    local t = {}
    for k = i, math.min(i + 2, #cells) do t[#t + 1] = string.format("%-30s", cells[k].text) end
    out[#out + 1] = "  " .. trim(table.concat(t, "  "))
  end
  out[#out + 1] = "levi restock dry cures shows the shops"
  return out
end

function ataxiaSupplies_lines(rows, sum)
  local out = {}
  local fmt = "%-12s %-5s %6s %6s %7s %6s %-10s %s"
  out[#out + 1] = string.format(fmt, "item", "where", "have", "max", "1 wade", "short", "price", "state")
  for _, r in ipairs(rows) do
    local state = r.have == nil and "NOT READ" or r.below and "MISSING" or "HAVE"
    local extra = r.fluid and ("  rift " .. num(r.rift) .. "/" .. r.riftMax) or ""
    out[#out + 1] = string.format(fmt, r.item, r.fluid and "vials" or "rift", num(r.have), num(r.max), r.need,
      num(r.short), priceText(r), state) .. extra
  end
  local herbs = {}
  for i = 1, math.min(3, #sum.herbs) do herbs[#herbs + 1] = sum.herbs[i][1] .. " " .. sum.herbs[i][2] end
  out[#out + 1] = "herbs: no wade of ours used one (we cure with minerals); lowest: "
    .. (#herbs > 0 and table.concat(herbs, ", ") or "none in the rift")
  out[#out + 1] = "left out: " .. sum.leftOut .. " rift items that no curing path of our wades uses"
  out[#out + 1] = "a full refill: " .. sum.total .. " gp for " .. sum.priced .. " items"
    .. (#sum.unpriced > 0 and ("; no price yet for " .. #sum.unpriced .. " (DIRECTORY <item> in a city records one)") or "")
  if #(sum.notRead or {}) > 0 then out[#out + 1] = "not read: " .. table.concat(sum.notRead, ", ") .. " (the answer was cut)" end
  for _, l in ipairs(ataxiaSupplies_deepLines(rows)) do out[#out + 1] = l end
  return out
end

-- GMCP Char.Status.gold = the hand AND the containers (OURS 2026-12-21: 4552783 = 145560 + 4407223 of the game's own GOLD).
local function goldLine()
  local s = gmcp and gmcp.Char and gmcp.Char.Status or {}
  if not s.gold then return "gold: GMCP sent no figure yet" end
  return "gold: " .. tostring(s.gold) .. " in the hand and the containers, " .. tostring(s.bank or "?") .. " in the bank (GMCP)"
end

local function stamp(text)
  local S = ataxiagui and ataxiagui.style
  local plain = S and S.TEXT and S.TEXT.plain or "grey"
  if S and S.STATE then
    for _, w in ipairs({ "MISSING", "HAVE" }) do
      text = text:gsub("%f[%a]" .. w .. "%f[%A]", "<" .. S.STATE[w] .. ">" .. w .. "<" .. plain .. ">")
    end
    -- OPEN (style guide, section 5): a value we are not sure of.
    text = text:gsub("NOT READ", "<" .. S.TEXT.open .. ">NOT READ<" .. plain .. ">")
  end
  return "<" .. plain .. ">" .. text
end
function ataxiaSupplies_echoRow(text) row(stamp(text)) end   -- one row of a table (026 prints with it too)

function ataxiaSupplies_print(rows, below, sum, source)
  local notRead = sum.notRead or {}
  say("SUPPLIES -- one long wade = " .. SUP.LONG_HOURS .. " h of our use; " .. (#below == 0 and "every cure read lasts it"
    or (#below .. " below it: " .. table.concat(below, ", "))) .. (#notRead > 0 and ("; " .. #notRead .. " not read") or "")
    .. " (rift from " .. source .. ")")
  for _, l in ipairs(ataxiaSupplies_lines(rows, sum)) do row(stamp(l)) end
  row(stamp(goldLine()))
end

---------------------------------------------------------------------------
-- Asking the game
---------------------------------------------------------------------------
local function drop(q)
  if not q then return end
  if q.trig then killTrigger(q.trig) end
  if q.timer then killTimer(q.timer) end
end

-- Is a check asking the game now? (gowade waits for it.)
function ataxiaSupplies_busy() return ataxiaTemp.supplies ~= nil end

-- Send ELIXSUM, and IR only when ELIXSUM has ended (its second rule) or after SUP.WAIT s: one answer at a time, so a
-- MORE that we send continues the answer we are reading. Then cb(result). result.read is false when ELIXSUM gave no row that we
-- can read (result.why says why). A pager line sends MORE (at most SUP.MORE_MAX). A rift answer that stays cut takes
-- each item it lacks from GMCP's IRE.Rift list (ataxiaTemp.riftContents), asked anew first: our table did not follow the fills
-- from a tun (2026-12-21). An item in neither is not read. result.elix, .rift and .whole are the counts themselves (026 plans with them).
-- An error in cb goes to onError(err) when given, else it is echoed.
SUP.MORE_MAX = 5
function ataxiaSupplies_check(cb, onError)
  local function call(res)
    if not cb then return end
    local ok, e = pcall(cb, res)
    if not ok then
      if onError then onError(tostring(e)) else say("SUPPLIES -- an error: " .. tostring(e)) end
    end
  end
  if ataxiaTemp.supplies then
    return call({ read = false, why = "a supply check is already asking the game" })
  end
  local q = { reader = ataxiaSupplies_reader(), more = 0 }
  ataxiaTemp.supplies = q
  local finish
  finish = function()
    if ataxiaTemp.supplies ~= q then return end
    local R = q.reader
    if q.phase == "rift" and not R.riftDone and not q.gmcpAsked and sendGMCP then
      q.gmcpAsked = true
      sendGMCP("IRE.Rift.Request")
      q.timer = tempTimer(SUP.GMCP_WAIT, finish)
      return
    end
    drop(q)
    ataxiaTemp.supplies = nil
    if not R.elixDone and next(R.elix) == nil then
      return call({ read = false, why = "ELIXSUM gave no answer that we can read in " .. SUP.WAIT .. " s" })
    end
    local rift, source = R.rift, "IR"
    local gm = type(ataxiaTemp.riftContents) == "table" and next(ataxiaTemp.riftContents) ~= nil and ataxiaTemp.riftContents
    if not R.riftDone then
      if next(R.rift) == nil and not gm then
        return call({ read = false, why = "IR gave no answer that we can read, and GMCP sent no rift list" })
      end
      rift = {}
      for k, v in pairs(R.rift) do rift[k] = v end
      local filled = 0
      for item in pairs(SUP.NEED) do
        if rift[item] == nil and gm and gm[item] ~= nil then rift[item] = { count = tonumber(gm[item]) }; filled = filled + 1 end
      end
      source = next(R.rift) == nil and "GMCP (IR gave no answer)"
        or ("IR, cut; " .. filled .. " from GMCP")
    end
    local whole = { elix = R.elixDone, rift = R.riftDone }
    local rows, below, sum = ataxiaSupplies_evaluate(R.elix, rift, SUP.NEED, SUP.data.prices, whole)
    call({ read = true, rows = rows, below = below, sum = sum, source = source, notRead = sum.notRead,
      elix = R.elix, rift = rift, whole = whole })
  end
  local function askRift()
    if q.phase == "rift" or ataxiaTemp.supplies ~= q then return end
    if not q.reader.elixDone and next(q.reader.elix) == nil then return finish() end   -- no ELIXSUM: IR cannot help
    q.phase = "rift"
    if q.timer then killTimer(q.timer) end
    q.timer = tempTimer(SUP.WAIT, finish)
    send("ir", false)
  end
  q.trig = tempRegexTrigger("^(.*)$", function()
    if isPrompt and isPrompt() then return end
    if q.reader.feed(line or "") == "more" and q.more < SUP.MORE_MAX then
      q.more = q.more + 1
      send("MORE", false)
    end
    if q.phase == "elix" and q.reader.elixDone then return askRift() end
    if q.phase == "rift" and q.reader.riftDone then finish() end
  end)
  q.phase = "elix"
  q.timer = tempTimer(SUP.WAIT, askRift)
  send("elixsum", false)
end

-- `levi supplies`
function ataxiaSupplies_command()
  ataxiaSupplies_check(function(res)
    if not res.read then say("SUPPLIES -- not checked: " .. res.why .. ".")
    else ataxiaSupplies_print(res.rows, res.below, res.sum, res.source) end
    -- Then the food (defined below): GMCP's inventory and the horn.
    ataxiaSupplies_foodCheck(function(f) row(stamp(ataxiaSupplies_foodText(f))) end)
  end)
end

---------------------------------------------------------------------------
-- DIRECTORY prices: recorded from the player's own DIRECTORY <item>, and from ours (ataxiaSupplies_directory)
---------------------------------------------------------------------------
-- One window per DIRECTORY: it ends at the closing rule (the second), at the next DIRECTORY, or after 5 s. A window
-- that ends keeps its cheapest row, or says why it keeps none. A window of our own ask (d.ask) prints nothing: it hands every
-- tun row, the cheapest first, to its caller.
local function closeDir(d, why)
  if not d or ataxiaTemp.supplyDir ~= d then return end
  drop(d)
  ataxiaTemp.supplyDir = nil
  if d.ask then
    if d.best then SUP.data.prices[d.what] = d.best; save() end
    table.sort(d.tuns, function(a, b) if a.gp ~= b.gp then return a.gp < b.gp end return a.shop < b.shop end)
    local ok, e = pcall(d.ask, d.tuns, why)
    if not ok then say("PRICE -- an error: " .. tostring(e)) end
    return
  end
  if not d.best then
    return say("PRICE -- " .. d.what .. ": no shop row read (" .. why .. "), so no price recorded")
  end
  SUP.data.prices[d.what] = d.best
  local saved = save()
  say("PRICE -- " .. d.what .. ": " .. d.best.gp .. "gp" .. (d.best.per > 1 and (" per " .. d.best.per .. " sips") or "")
    .. " at " .. d.best.shop .. " (cheapest of " .. d.rows
    .. "; the stock price, before the shop's policies)" .. (saved and "" or "; this session only"))
end

local openDir
function ataxiaSupplies_onSend(_, cmd)
  local what = type(cmd) == "string" and cmd:lower():match("^%s*directory%s+(.-)%s*$")
  if not what then return end
  -- Any DIRECTORY closes the open window first: its rows came before this one's.
  closeDir(ataxiaTemp.supplyDir, "the next DIRECTORY was sent")
  if SUP.FOOD_WORDS[what] then return ataxiaSupplies_foodDirectory(what) end
  -- Only a cure that the check knows: the player's other DIRECTORY searches are not ours to record.
  if not (SUP.NEED[what] or ataxiaSupplies_isHerb(what)) then return end
  openDir(what)
end

openDir = function(what)
  local d = { what = what, best = nil, rows = 0, rules = 0, tuns = {}, more = 0 }
  ataxiaTemp.supplyDir = d
  local function wait()
    if d.timer then killTimer(d.timer) end
    d.timer = tempTimer(SUP.DIR_WAIT, function() closeDir(d, "none in " .. SUP.DIR_WAIT .. " s; DIRECTORY shows only this area's shops") end)
  end
  d.trig = tempRegexTrigger("^(.*)$", function()
    local l = line or ""
    if d.ask and l:find("^You must regain balance first") then return closeDir(d, "no balance") end
    -- "Nothing matching 'meat' was found." (OURS, 2026-12-16) names its word: that of another search is not our answer.
    local none = l:match("^Nothing matching '(.-)' was found")
    if none then
      if none:lower() == d.what then closeDir(d, "nothing found") end
      return
    end
    if d.ask and l:find("^%[Type MORE") and d.more < SUP.MORE_MAX then   -- the player pages his own
      d.more = d.more + 1
      send("MORE", false)
      return wait()
    end
    if l:find("^Price%s+Item description") then d.rules = 0; return end   -- a rule before the header is another listing's
    if l:find(RULE) then
      d.rules = d.rules + 1
      if d.rules >= 2 then closeDir(d, "the listing ended") end
      return
    end
    local gp, item, shop, per = ataxiaSupplies_parseDirRow(l)
    if not gp then return end
    -- A row of another search (two sent back to back) must not price this one: its item names the word. A tun's row
    -- names no fluid, so it is kept: DIRECTORY <fluid> lists only the tuns of that fluid (live check 217).
    if per == 1 and not item:lower():find(d.what, 1, true) then return end
    d.rows = d.rows + 1
    if per > 1 then d.tuns[#d.tuns + 1] = { gp = gp, shop = shop } end
    if not d.best or gp / per < d.best.gp / d.best.per then
      d.best = { gp = gp, item = item, shop = shop, per = per, tun = per > 1 or nil, at = os.time() }
    end
  end)
  wait()
  return d
end

-- Our own DIRECTORY <fluid> (2.9 s of balance; it buys nothing). cb(rows, why): every tun row { gp, shop }, the cheapest first.
function ataxiaSupplies_directory(what, cb)
  send("directory " .. what, false)
  local d = ataxiaTemp.supplyDir                       -- opened by the send's own event; else here
  if not d or d.what ~= what then d = openDir(what) end
  d.ask = cb
end

---------------------------------------------------------------------------
-- FOOD (the maintainer, 2026-12-16): "stock up on food til about 300 stock to ensure we are good for wading"
---------------------------------------------------------------------------
-- Food is not riftable (HELP 7.14 names herbs, minerals, inks, crystals, commodities and fluids), so it is counted where
-- it is: the inventory (GMCP Char.Items.Inv, an ask that costs nothing) and the horn of plenty (PROBE HORN, its rows
-- `"loaf545957"   a small loaf of waybread`, as misc_scripts/022 reads them). A food in a pack is not counted.
-- floor  = UNVERIFIED: 10 carried food. What one food restores is not measured (live check 238), so no number of food per
--          wade can be derived; the corpses that tools/food_use.py counts were eaten under Obligate Carnivore and say
--          nothing of bought food (review 2026-12-16). gowade's food rule rests on STAT (019 S.food) and this small floor.
-- target = about 300 (the maintainer's number); `aconfig restock food <n>` changes it. `levi restock` buys up to it.
SUP.FOOD_TARGET = 300
SUP.FOOD_FLOOR  = 10
SUP.HORN_WAIT   = 3          -- seconds for the PROBE HORN rows (misc_scripts/022 PROBE_TIMEOUT)
SUP.CAP         = 50000      -- gold for one restock run (the task of 2026-12-16); `aconfig restock cap <n>`
-- Foods we know by name, lower case. A WARES row cuts its description at 40 characters, and an inventory name starts with
-- the same text, so a name counts when it STARTS with one of these. The horn's foods (HELP 19.10.6; our horn listings) and
-- the food rows of the Taproom of the Worm and Grub, Mhaldor (WARES, 2026-12-16 13:18). DIRECTORY <food word> adds more.
SUP.FOODS = {
  "a small loaf of waybread", "a turkey potpie", "a smoked wheel of cheddar",
  "a plate of fried pork brains and blood sa", "a savoury bloodworm pastry", "hardtack biscuits", "the bertram special",
  "roasted python", "raw mhun steak", "a bowl of tender, sauteed meats of indist", "a delicious bowl consisting of mixed shee",
  "lycopod salad topped with blue-veined che", "a boiled abomination tongue drenched in g", "a small dish of blood pudding",
  "a roasted rabbit",
}
-- A DIRECTORY search for one of these words records its shops as food shops. "meat" found nothing and "meats" found the
-- bowl (2026-12-16): the word must be the shop's own.
SUP.FOOD_WORDS = {}
for _, w in ipairs({ "food", "meat", "meats", "bread", "waybread", "loaf", "pie", "potpie", "pastry", "steak", "fish", "cheese",
  "cheddar", "stew", "soup", "rabbit", "python", "biscuits", "hardtack", "salad", "pudding", "sausage", "pork", "ham", "tongue",
  "brains", "innards", "cake", "fruit", "apple", "jerky", "venison", "chicken", "mutton", "beef" }) do SUP.FOOD_WORDS[w] = true end

-- HELP 5.9, mildest first: the STAT row's words. "At least not hungry" = rank 2 or less.
SUP.HUNGER = { ["utterly satiated"] = 0, ["reasonably full"] = 1, ["not hungry"] = 2, ["feeling a bit peckish"] = 3,
  ["weak from hunger"] = 4, ["starving to death"] = 5 }
function ataxiaSupplies_hungerRank(state)
  return SUP.HUNGER[trim(tostring(state or "")):lower()]
end

-- The restock settings: cap (gold per run), food (the target), gold (the container the gold comes from and goes back to),
-- horn (count the horn). SUP.data.restock holds ONLY what the player set (`aconfig restock`); the defaults of the code fill
-- the rest here, in a copy, so a default never reaches the file and a changed default reaches every player (review 2026-12-16).
function ataxiaSupplies_restockSettings()
  SUP.data.restock = SUP.data.restock or {}
  local own = SUP.data.restock
  SUP.data.foods = SUP.data.foods or {}
  SUP.data.foodShops = SUP.data.foodShops or {}
  SUP.data.buys = SUP.data.buys or {}
  local horn = own.horn
  if horn == nil then horn = true end
  return { cap = own.cap or SUP.CAP, food = own.food or SUP.FOOD_TARGET, gold = own.gold, horn = horn }
end
function ataxiaSupplies_save() return save() end

function ataxiaSupplies_isFood(name)
  local n = trim(tostring(name or "")):lower()
  if n == "" then return false end
  for _, f in ipairs(SUP.FOODS) do if n:sub(1, #f) == f then return true end end
  for f in pairs((SUP.data and SUP.data.foods) or {}) do if n:sub(1, #f) == f then return true end end
  return false
end

-- GMCP items of one location -> the food among them ({ id, name }), and the horn's id when one is held.
function ataxiaSupplies_foodItems(items)
  local food, horn = {}, nil
  for _, it in ipairs(type(items) == "table" and items or {}) do
    local name = tostring(it.name or "")
    if name:lower() == "a horn of plenty" then horn = tostring(it.id)
    elseif ataxiaSupplies_isFood(name) then food[#food + 1] = { id = tostring(it.id), name = name } end
  end
  return food, horn
end

-- One row of PROBE HORN -> id, name.
function ataxiaSupplies_hornRow(line)
  return (line or ""):match('^"(%w+)"%s+(.-)%s*$')
end

-- Count the food: GMCP Char.Items.Inv, then PROBE HORN when a horn is held (and the setting counts it). cb(res):
-- res.read, res.why, res.inv, res.horn (nil: no horn, or not counted), res.have, res.floor, res.target, res.short,
-- res.below, res.items (the inventory's food, for an EAT).
function ataxiaSupplies_foodCheck(cb)
  local set = ataxiaSupplies_restockSettings()
  local function call(res) if cb then local ok, e = pcall(cb, res); if not ok then say("FOOD -- an error: " .. tostring(e)) end end end
  if ataxiaTemp.supplyFood then return call({ read = false, why = "a food count is already asking" }) end
  local q = {}
  ataxiaTemp.supplyFood = q
  local function done(why)
    if ataxiaTemp.supplyFood ~= q then return end
    drop(q)
    if q.handler then killAnonymousEventHandler(q.handler) end
    ataxiaTemp.supplyFood = nil
    local res = { floor = SUP.FOOD_FLOOR, target = tonumber(set.food) or SUP.FOOD_TARGET }
    if not q.inv then res.read, res.why = false, why or "GMCP sent no inventory"; return call(res) end
    res.read, res.items, res.inv = true, q.inv, #q.inv
    res.horn = q.horn and #q.horn or nil
    res.have = res.inv + (res.horn or 0)
    res.short = math.max(0, res.target - res.have)
    res.below = res.have < res.floor
    call(res)
  end
  q.handler = registerAnonymousEventHandler("gmcp.Char.Items.List", function()
    local l = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items.List
    if q.inv or type(l) ~= "table" or l.location ~= "inv" then return end
    local food, horn = ataxiaSupplies_foodItems(l.items)
    q.inv = food
    if q.handler then killAnonymousEventHandler(q.handler); q.handler = nil end
    if not (horn and set.horn ~= false) then return done() end
    q.horn = {}
    q.trig = tempRegexTrigger('^"', function()
      local id, name = ataxiaSupplies_hornRow(line)
      if id then q.horn[#q.horn + 1] = { id = id, name = name } end
    end)
    if q.timer then killTimer(q.timer) end
    q.timer = tempTimer(SUP.HORN_WAIT, function() done() end)
    send("probe horn", false)
  end)
  q.timer = tempTimer(SUP.WAIT, function() done("GMCP sent no inventory in " .. SUP.WAIT .. " s") end)
  if not sendGMCP then return done("this client has no sendGMCP") end
  sendGMCP("Char.Items.Inv")
end

function ataxiaSupplies_foodText(f)
  if not f.read then return "food: NOT READ (" .. tostring(f.why) .. ")" end
  return "food: " .. f.have .. " (" .. f.inv .. " carried" .. (f.horn and (", " .. f.horn .. " in the horn") or "") .. "); floor "
    .. f.floor .. " (UNVERIFIED: one food's worth is not measured), target " .. f.target .. ": " .. (f.short > 0 and ("short " .. f.short) or "full") .. " -- "
    .. (f.below and "MISSING" or "HAVE")
end

-- DIRECTORY <food word>: every row of the listing is kept, by shop (a food shop is walked to by `levi restock`), and
-- its item joins the known foods. Rows of another search (sent back to back) are skipped: the item must name the word,
-- unless the word is "food". The window ends as the cure's does.
local function closeFoodDir(d, why)
  if not d or ataxiaTemp.supplyDir ~= d then return end
  drop(d)
  ataxiaTemp.supplyDir = nil
  if d.rows == 0 then return say("FOOD -- " .. d.what .. ": no shop row read (" .. why .. ")") end
  local saved = save()
  say("FOOD -- " .. d.what .. ": " .. d.rows .. " row(s) in " .. d.shops .. " shop(s) recorded for levi restock"
    .. (saved and "" or "; this session only"))
end
function ataxiaSupplies_foodDirectory(what)
  ataxiaSupplies_restockSettings()
  local d = { what = what, rows = 0, rules = 0, shops = 0, food = true }
  ataxiaTemp.supplyDir = d
  d.trig = tempRegexTrigger("^(.*)$", function()
    local l = line or ""
    if l:find(RULE) then
      d.rules = d.rules + 1
      if d.rules >= 2 then closeFoodDir(d, "the listing ended") end
      return
    end
    local gp, item, shop, per = ataxiaSupplies_parseDirRow(l)
    if not gp or per ~= 1 then return end
    if what ~= "food" and not item:lower():find(what, 1, true) then return end
    local s = SUP.data.foodShops[shop]
    if not s or s.at ~= d.at then
      d.at = d.at or os.time()
      s = { rows = {}, at = d.at, word = what }
      SUP.data.foodShops[shop] = s
      d.shops = d.shops + 1
    end
    s.rows[item:lower()] = gp
    SUP.data.foods[item:lower()] = true
    d.rows = d.rows + 1
  end)
  d.timer = tempTimer(5, function() closeFoodDir(d, "none in 5 s; DIRECTORY shows only this area's shops") end)
end

if ataxiaTemp.supplySendHandler then killAnonymousEventHandler(ataxiaTemp.supplySendHandler) end
ataxiaTemp.supplySendHandler = registerAnonymousEventHandler("sysDataSendRequest", "ataxiaSupplies_onSend")
