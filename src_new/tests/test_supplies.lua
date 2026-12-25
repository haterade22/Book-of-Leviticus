-- test_supplies.lua -- the supply check (mnemosyne/025_Supplies.lua) and its step in `gowade` (019).
--
-- The game's text is VERBATIM from the maintainer's console, 2026-12-16 09:40-09:43 (read with getLines through the
-- Mudlet MCP; the rows of ELIXSUM, IR and DIRECTORY, no other line; filed as kb/raw/live/2026-12-16_elixsum-ir-directory.txt).
-- The real parsers read it. One shared Lua state:
-- every global is restored at the end.

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realSave, realLoad = table.save, table.load

local ok, err = pcall(function()

local SUPPLIES = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/025_Supplies.lua"
local GOWADE = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/019_Go_Wade.lua"

local ELIXSUM = {
  "Elixir                         Sips            Vials          ",
  "-------------------------------------------------------------------------------",
  "nothing                        0               17",
  "an elixir of frost             2572            14",
  "an elixir of venom             3329            17",
  "an elixir of health            8905            45",
  "an elixir of mana              8480            42",
  "an elixir of speed             2639            13",
  "elixir of life enhancement     5               1",
  "elixir of the lucky            5               1",
  "elixir of the ogre             5               1",
  "elixir of the hunter           15              3",
  "elixir of Epicurus             5               1",
  "elixir of the pixie            5               1",
  "an epidermal salve             6080            30",
  "a salve of mending             2047            11",
  "a salve of mass                339             2",
  "a caloric salve                5771            30",
  "a salve of restoration         4886            24",
  "blood                          50              1",
  "an elixir of levitation        2320            12",
  "an elixir of immunity          2294            13",
  "-------------------------------------------------------------------------------",
}
local RIFT = {
  "Glancing into your rift, you see:",
  "------------------------------------------------------------------------------",
  "Herbs",
  "[ 1347] ash                    [  145] bayberry               [  891] bellwort",
  "[ 1489] bloodroot              [  211] burdock                [  817] cohosh",
  "[ 1094] echinacea              [ 1077] elm                    [  118] ginger",
  "[ 1168] ginseng                [ 3470] goldenseal             [ 4752] lobelia",
  "[  775] myrrh gum              [  201] pear                   [ 2459] sileris",
  "[    4] skullcap               [   90] slipper                [  930] valerian",
  "Minerals",
  "[ 6556] antimony               [ 7520] argentum               [ 4649] arsenic",
  "[ 6520] aurum                  [ 9404] azurite                [10000] bisemutum",
  "[ 6964] calamine               [ 9547] calcite                [ 9908] cinnabar",
  "[ 6142] cuprum                 [ 9855] dolomite               [ 5753] ferrum",
  "[ 9443] gypsum                 [ 7701] magnesium              [ 9383] malachite",
  "[ 5567] plumbum                [ 6110] potash                 [ 9151] quartz",
  "[ 9112] quicksilver            [ 8067] realgar                [ 8799] stannum",
  "Elixirs",
  "[ 4000] frost                  [ 3200] health                 [ 3200] immunity",
  "[ 4000] levitation             [ 8000] mana                   [ 4000] speed",
  "[ 3800] venom",
  "Salves",
  "[ 1400] caloric                [ 4000] epidermal              [ 4000] mass",
  "[ 4000] restoration",
  "Venoms",
  "[ 3996] aconite                [ 4000] colocasia              [ 3038] curare",
  "[ 4000] darkshade              [ 3974] delphinium             [ 4000] digitalis",
  "[ 3600] epseth                 [ 3928] epteth                 [ 3601] euphorbia",
  "[ 3998] eurypteria             [ 3652] gecko                  [ 3800] kalmia",
  "[ 4000] larkspur               [ 4000] monkshood              [ 4000] oculus",
  "[ 4000] oleander               [ 4000] prefarar               [ 4000] selarnia",
  "[ 3800] slike                  [ 3993] vardrax                [ 3800] vernalius",
  "[ 2400] voyria                 [ 3400] xentio",
  "Alchemicals",
  "[    4] alchemical gold        [ 4986] alchemical mercury     [ 4988] alchemical salt",
  "[ 2238] alchemical sulphur",
  "Artistry",
  "[    9] charcoal",
  "Inks",
  "[ 1970] blue ink               [ 3000] gold ink               [ 2790] green ink",
  "[ 2986] purple ink             [ 2719] red ink                [ 2307] yellow ink",
  "Reagents",
  "[  250] buffalo horn           [  513] lumic moss             [    1] red clay",
  "[   45] wyrm tongue",
  "Crystals",
  "[   81] crystal cube           [   78] crystal cylinder       [   98] crystal diamond",
  "[  182] crystal disc           [  128] crystal egg            [  144] crystal pentagon",
  "[   82] crystal polyhedron     [   79] crystal pyramid        [   73] crystal sphere",
  "[  111] crystal spiral         [   79] crystal torus",
  "Ingredients",
  "[   45] fat                    [  295] fruit                  [    1] nuts",
  "Commodities",
  "[ 5476] carbon                 [  802] cloth                  [ 8913] coal",
  "[    5] dust                   [    1] gems                   [ 2802] goldore",
  "[    2] ice                    [ 7535] iron                   [ 7499] ironore",
  "[ 1899] leather                [ 5012] rawbone                [ 5000] rawgems",
  "[ 4130] rawobsidian            [ 1114] rope                   [   70] silver bar",
  "[   74] silverore              [  757] steel                  [  237] stone",
  "[ 3114] wood",
  "------------------------------------------------------------------------------",
  "[Type MORE if you wish to continue reading. (99% shown)]",
}
local DIRECTORY = {
  "Price          Item description                 Shop                            ",
  "--------------------------------------------------------------------------------",
  "90gp           a copper-banded oak tun          (Course of Hardship)",
  "160gp          a copper-banded oak tun          (Merchant Emporium Mhaldor)",
  "160gp          a copper-banded oak tun          (Truth's Serum)",
  "280gp          a copper-banded oak tun          (Redwater Armoury)",
  "--------------------------------------------------------------------------------",
}

local sent, echoes, timers, trigs, handlers, now, nextId, disk, levels, maintainer, saveFails

local function has(list, text)
  for _, s in ipairs(list) do if s:find(text, 1, true) then return true end end
  return false
end

getEpoch = function() return now end
getMudletHomeDir = function() return "/profile" end
ataxiaEcho = function(m) echoes[#echoes + 1] = m end
leviEcho = function(_, m) echoes[#echoes + 1] = m end
cecho = function(m) echoes[#echoes + 1] = m end
isPrompt = function() return false end
tempTimer = function(d, fn) nextId = nextId + 1; timers[nextId] = { at = now + d, fn = fn }; return nextId end
killTimer = function(id) timers[id] = nil end
tempRegexTrigger = function(_, fn) nextId = nextId + 1; trigs[nextId] = fn; return nextId end
killTrigger = function(id) trigs[id] = nil end
registerAnonymousEventHandler = function(ev, fn) nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId end
killAnonymousEventHandler = function(id) handlers[id] = nil end
table.save = function(_, t) if saveFails then error("disk full") end disk = t end
ataxia_isMaintainer = function() return maintainer end
table.load = function() error("no file") end
ataxia_artefactLevel = function(power) return levels[power] or 0 end

local function advance(sec)
  local stop = now + sec
  while true do
    local id, best
    for i, t in pairs(timers) do
      if t.at <= stop and (not best or t.at < best.at) then id, best = i, t end
    end
    if not id then break end
    timers[id] = nil
    if best.at > now then now = best.at end
    best.fn()
  end
  now = stop
end

local function row(text)
  line = text
  local live = {}
  for id, fn in pairs(trigs) do live[#live + 1] = { id, fn } end
  for _, t in ipairs(live) do if trigs[t[1]] then t[2]() end end
end
local function rows(list) for _, l in ipairs(list) do row(l) end end

local answer   -- what the game says to ELIXSUM and IR (a function answers by itself)
send = function(cmd)
  sent[#sent + 1] = cmd
  if answer and answer[cmd] then
    local list = answer[cmd]
    tempTimer(0.2, function() if type(list) == "function" then list() else rows(list) end end)
  end
end
-- GMCP: Char.Items.Inv answers with `inventory` (nil: no answer) through the registered List handlers.
local inventory
local function fire(ev)
  for _, h in pairs(handlers) do
    if h.ev == ev then if type(h.fn) == "function" then h.fn(ev) else _G[h.fn](ev) end end
  end
end
sendGMCP = function(msg)
  sent[#sent + 1] = "GMCP " .. msg
  if msg == "Char.Items.Inv" and inventory then
    tempTimer(0.1, function()
      gmcp.Char.Items = { List = { location = "inv", items = inventory } }
      fire("gmcp.Char.Items.List")
    end)
  end
end
-- n loaves of waybread, as the inventory listed them on 2026-12-16 ("loaf483566 a small loaf of waybread").
local function loaves(n)
  local t = {}
  for i = 1, n do t[#t + 1] = { id = tostring(483566 + i), name = "a small loaf of waybread" } end
  return t
end
-- STAT's hunger row, as trigger 374 hands it to misc_scripts/022 (not loaded here): the state and its time.
local function hunger(state)
  return function() ataxiaTemp.hungerState, ataxiaTemp.hungerSeenAt = state, now end
end

local function reset()
  sent, echoes, timers, trigs, handlers, now, nextId, disk = {}, {}, {}, {}, {}, 1000000, 0, nil
  levels = { rift_expand = 2, fluid_expansion = 3 }   -- ours: Prospero's Greater Vault, the Phaestean Faucet
  maintainer, saveFails = true, false
  answer = { elixsum = ELIXSUM, ir = RIFT, stat = hunger("not hungry") }
  inventory = loaves(60)
  ataxiaTemp = {}
  gmcp = { Room = { Info = { num = 11400, name = "The gates of Mhaldor" } },
           Char = { Status = { class = "Bard", gold = "4150184", bank = "36950072" } } }
  ataxiaSupplies = nil
  dofile(SUPPLIES)
end

-- A copy of a listing with the row that names `name` replaced (nil drops it).
local function withRow(list, name, new)
  local out = {}
  for _, l in ipairs(list) do
    if l:find(name, 1, true) then
      if new then out[#out + 1] = new end
    else out[#out + 1] = l end
  end
  return out
end
-- The rows up to and including the first that holds `last`, then the game's pager line.
local MORE = "[Type MORE if you wish to continue reading. (40% shown)]"
local function cutAfter(list, last)
  local head, tail, cut = {}, {}, false
  for _, l in ipairs(list) do
    if cut then tail[#tail + 1] = l else head[#head + 1] = l end
    if not cut and l:find(last, 1, true) then cut = true; head[#head + 1] = MORE end
  end
  return head, tail
end
-- The row as the game sends it: trigger 052 of the mapper blanks the shop from column 49 and echoes "(shop)".
local function rawDir(l) return l:sub(1, 48) .. l:sub(50, -2) end

local function parsed()
  local R = ataxiaSupplies_reader()
  for _, l in ipairs(ELIXSUM) do R.feed(l) end
  for _, l in ipairs(RIFT) do R.feed(l) end
  return R
end

describe("supplies, the parsers on the game's own text", function()
  it("ELIXSUM: sips and vials of each fluid, under our keys", function()
    reset()
    local R = parsed()
    expect(R.elixDone).toBe(true)
    expect(R.elix.health.sips).toBe(8905)
    expect(R.elix.health.vials).toBe(45)
    expect(R.elix.mending.sips).toBe(2047)
    expect(R.elix.epidermal.sips).toBe(6080)
    expect(R.elix.caloric.vials).toBe(30)
    expect(R.elix._empty.vials).toBe(17)
    expect(R.elix["elixir of the lucky"].sips).toBe(5)   -- not a cure: keeps its whole name
    expect(R.elix.lucky).toBeNil()
  end)

  it("IR: three cells a row, each with its section, to the rule", function()
    reset()
    local R = parsed()
    expect(R.riftDone).toBe(true)
    expect(R.rift.ash.count).toBe(1347)
    expect(R.rift.skullcap.count).toBe(4)
    expect(R.rift.slipper.count).toBe(90)
    expect(R.rift.ginger.count).toBe(118)
    expect(R.rift.bisemutum.count).toBe(10000)
    expect(R.rift.aurum.count).toBe(6520)
    expect(R.rift.aurum.section).toBe("minerals")
    expect(R.rift.health.count).toBe(3200)
    expect(R.rift.health.section).toBe("elixirs")
    expect(R.rift.mana.count).toBe(8000)
    expect(R.rift.caloric.count).toBe(1400)
    expect(R.rift.epidermal.count).toBe(4000)
    expect(R.rift["myrrh gum"].count).toBe(775)
    expect(R.rift["silver bar"].count).toBe(70)
  end)

  it("DIRECTORY: the price, the item, the shop; a tun is per 200 sips", function()
    reset()
    local gp, item, shop, per = ataxiaSupplies_parseDirRow(DIRECTORY[3])
    expect(gp).toBe(90)
    expect(item).toBe("a copper-banded oak tun")
    expect(shop).toBe("Course of Hardship")
    expect(per).toBe(200)
    expect(ataxiaSupplies_parseDirRow(DIRECTORY[1])).toBeNil()
    expect(ataxiaSupplies_parseDirRow(DIRECTORY[2])).toBeNil()
    local g2, i2, _, p2 = ataxiaSupplies_parseDirRow("12gp ea        aurum flakes                     (Some Shop)")
    expect(g2).toBe(12)
    expect(i2).toBe("aurum flakes")
    expect(p2).toBe(1)
  end)
end)

describe("supplies, the comparison", function()
  it("the maxima come from HELP 7.14 x our artefacts, and agree with the live rift", function()
    reset()
    expect(ataxiaSupplies_riftMax("bisemutum")).toBe(10000)    -- 2500 x 4: live 10000
    expect(ataxiaSupplies_riftMax("mana")).toBe(8000)          -- 2000 x 4: live 8000
    expect(ataxiaSupplies_riftMax("epidermal")).toBe(4000)     -- 1000 x 4: live 4000
    levels = {}
    expect(ataxiaSupplies_riftMax("bisemutum")).toBe(2500)
    expect(ataxiaSupplies_riftMax("health")).toBe(2000)
  end)

  it("a target never passes the rift: a full rift with no vault is not short", function()
    reset(); levels = {}
    local by, have = {}, { potash = 2500, ferrum = 100 }
    for _, r in ipairs((ataxiaSupplies_evaluate({}, have, { potash = 1750, ferrum = 903 }))) do by[r.item] = r end
    expect(by.potash.target).toBe(2500); expect(by.potash.short).toBe(0)
    expect(by.ferrum.target).toBe(1806); expect(by.ferrum.short).toBe(1706)
  end)

  it("today's stock lasts one long wade; vials count for fluids, the rift for minerals", function()
    reset()
    local R = parsed()
    local list, below, sum = ataxiaSupplies_evaluate(R.elix, R.rift)
    expect(#below).toBe(0)
    local by = {}
    for _, r in ipairs(list) do by[r.item] = r end
    expect(by.health.have).toBe(8905)
    expect(by.health.max).toBe(45 * 200)
    expect(by.health.rift).toBe(3200)
    expect(by.mending.have).toBe(2047)
    expect(by.mending.rift).toBe(0)                -- no mending in the rift
    expect(by.mending.short).toBe(2 * ataxiaSupplies.NEED.mending - 2047)
    expect(by.aurum.have).toBe(6520)
    expect(by.aurum.max).toBe(10000)
    expect(list[1].item).toBe("mending")            -- the tightest first
    expect(sum.leftOut > 50).toBe(true)              -- venoms, inks, crystals, commodities ...
    expect(sum.herbs[1][1]).toBe("skullcap")
    local text = table.concat(ataxiaSupplies_lines(list, sum), "\n")
    expect(text).toContain("herbs: no wade of ours used one")
    expect(text).toContain("skullcap 4")
    for _, l in ipairs(ataxiaSupplies_lines(list, sum)) do expect(#l < 110).toBe(true) end
  end)

  it("a fluid below one long wade is named; a price prices its refill", function()
    reset()
    local R = parsed()
    R.elix.mending = { sips = 1000, vials = 11 }
    local list, below, sum = ataxiaSupplies_evaluate(R.elix, R.rift, nil,
      { mending = { gp = 90, per = 200, shop = "Course of Hardship" } })
    expect(#below).toBe(1)
    expect(below[1]).toBe("mending")
    local m
    for _, r in ipairs(list) do if r.item == "mending" then m = r end end
    -- vials 2200 - 1000 = 1200, rift 4000 - 0 = 4000: 5200 sips = 26 refills
    expect(m.cost).toBe(26 * 90)
    expect(sum.total).toBe(26 * 90)
    expect(has(ataxiaSupplies_lines(list, sum), "MISSING")).toBe(true)
  end)
end)

describe("supplies, asking the game", function()
  it("levi supplies sends only ELIXSUM and IR (then GMCP's inventory, for the food) and prints the table", function()
    reset()
    ataxiaSupplies_command()
    advance(1)
    expect(#sent).toBe(3)
    expect(sent[1]).toBe("elixsum")
    expect(sent[2]).toBe("ir")
    expect(sent[3]).toBe("GMCP Char.Items.Inv")
    expect(has(echoes, "food: 60 (60 carried); floor 10 (UNVERIFIED: one food's worth is not measured), target 300: short 240")).toBe(true)
    expect(has(echoes, "SUPPLIES -- one long wade")).toBe(true)
    expect(has(echoes, "every cure read lasts it")).toBe(true)
    expect(has(echoes, "gold: 4150184 in the hand and the containers, 36950072 in the bank (GMCP)")).toBe(true)
    expect(ataxiaTemp.supplies).toBeNil()
    expect(next(trigs)).toBeNil()
  end)

  it("no ELIXSUM answer says so; no IR answer falls back to GMCP's rift", function()
    reset()
    answer = {}
    ataxiaSupplies_command()
    advance(7)
    expect(has(echoes, "not checked: ELIXSUM gave no answer")).toBe(true)
    reset()
    answer = { elixsum = ELIXSUM }
    ataxiaTemp.riftContents = { aurum = 6520, ferrum = 5753 }
    ataxiaSupplies_command()
    advance(7)
    expect(has(echoes, "rift from GMCP")).toBe(true)
  end)

  it("records the cheapest row of the player's own DIRECTORY of a cure, and nothing else", function()
    reset()
    for _, h in pairs(handlers) do if h.ev == "sysDataSendRequest" then _G[h.fn]("sysDataSendRequest", "directory mending") end end
    rows(DIRECTORY)
    advance(6)
    expect(disk.prices.mending.gp).toBe(90)
    expect(disk.prices.mending.per).toBe(200)
    expect(disk.prices.mending.shop).toBe("Course of Hardship")
    disk = nil
    for _, h in pairs(handlers) do if h.ev == "sysDataSendRequest" then _G[h.fn]("sysDataSendRequest", "directory tunic") end end
    rows(DIRECTORY)
    advance(6)
    expect(disk).toBeNil()
  end)
end)

describe("supplies, the first step of gowade", function()
  local function goWade(arg)
    ataxia = { vitals = { eq = true, bal = true }, defences = {}, settings = { paused = false, defences = { current = "" } } }
    ataxiaBasher = { enabled = false, inMnemosyne = false }
    ataxiaGoWade = nil
    dofile(GOWADE)
    ataxiaGoWade_command(arg)
  end
  local function cleanupRun() if ataxiaTemp.goWade then ataxiaGoWade_stop("test end") end end

  it("enough: says so in one line and goes on to LOOK ME", function()
    reset()
    goWade(nil)
    advance(2)
    expect(has(echoes, "supplies last one long wade")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("short: prints the table and stops before it leaves; gowade force goes on", function()
    reset()
    answer.elixsum = withRow(ELIXSUM, "a salve of mending", "a salve of mending             1000            11")
    goWade(nil)
    advance(2)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "below one long wade of mending")).toBe(true)
    expect(has(echoes, "gowade force")).toBe(true)
    expect(has(sent, "look me")).toBe(false)
    goWade("force")
    advance(2)
    expect(has(echoes, "gowade force: going on")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("an answer that we cannot read stops it too, and says why", function()
    reset()
    answer = {}
    goWade(nil)
    advance(8)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "supplies not checked: ELIXSUM gave no answer")).toBe(true)
    expect(has(sent, "look me")).toBe(false)
  end)
end)


-- The food step of gowade (019 S.food, 2026-12-16): the food count, then STAT.
describe("supplies, the food step of gowade", function()
  local function goWade(arg, foodOff)
    ataxia = { vitals = { eq = true, bal = true }, defences = {}, settings = { paused = false, defences = { current = "" } } }
    ataxiaBasher = { enabled = false, inMnemosyne = false }
    ataxiaGoWade = nil
    dofile(GOWADE)
    -- The food step is OFF in the package (the maintainer, 2026-12-17); these cases test the step itself.
    if not foodOff then ataxiaGoWade.FOOD_ON = true end
    ataxiaGoWade_command(arg)
  end
  local function cleanupRun() if ataxiaTemp.goWade then ataxiaGoWade_stop("test end") end end
  local started
  local function eats(after)
    started = nil
    ataxia_hungerStart = function(level, why)
      started = { level = level, why = why }
      tempTimer(5, hunger(after))
    end
  end

  -- Break-back: S.food without the FOOD_ON switch stops this run at 'food' (5 loaves, below the floor of 10).
  it("food off (the default since 2026-12-17): no food count, one line, and the run goes on", function()
    reset()
    inventory = loaves(5)
    goWade(nil, true)
    advance(10)
    expect(has(echoes, "food not checked (off for now).")).toBe(true)
    expect(has(echoes, "levi restock buys food")).toBe(false)
    expect(has(echoes, "stopped at 'food'")).toBe(false)
    cleanupRun()
  end)

  it("the maintainer with less food than the floor stops, and is told what buys it", function()
    reset()
    inventory = loaves(5)
    goWade(nil)
    advance(10)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "food: 5 (5 carried); floor 10 (UNVERIFIED: one food's worth is not measured), target 300: short 295")).toBe(true)
    expect(has(echoes, "levi restock buys food. Type gowade force to wade anyway")).toBe(true)
    expect(has(sent, "look me")).toBe(false)
  end)

  it("another player is advised and goes on; gowade force goes on too", function()
    reset()
    maintainer = false
    inventory = loaves(5)
    goWade(nil)
    advance(10)
    expect(has(echoes, "The need is the maintainer's; going on.")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
    reset()
    inventory = loaves(5)
    goWade("force")
    advance(10)
    expect(has(echoes, "gowade force: going on.")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("peckish: eats first, and goes on when the row says not hungry", function()
    reset()
    answer.stat = hunger("feeling a bit peckish")
    eats("not hungry")
    goWade(nil)
    advance(20)
    expect(started.level).toBe(1)
    expect(has(echoes, "hungry (feeling a bit peckish): eating first.")).toBe(true)
    expect(has(echoes, "hunger: not hungry after eating.")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("still hungry after eating: the maintainer's run stops", function()
    reset()
    answer.stat = hunger("weak from hunger")
    eats("weak from hunger")
    goWade(nil)
    advance(40)
    expect(started.level).toBe(2)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "still weak from hunger after eating")).toBe(true)
    expect(has(sent, "look me")).toBe(false)
  end)

  it("hungry with no food at all: another player is told so and goes on", function()
    reset()
    maintainer = false
    inventory = {}
    answer.stat = hunger("weak from hunger")
    eats("weak from hunger")
    goWade(nil)
    advance(20)
    expect(started).toBeNil()
    expect(has(echoes, "hungry (weak from hunger) and no food carried or in the horn")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("no hunger row: the maintainer's run stops with the reason", function()
    reset()
    answer.stat = nil
    goWade(nil)
    advance(30)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "hunger not read: STAT gave no hunger row in 8 s")).toBe(true)
  end)
end)

-- The review of 2026-12-16 (tier 1): each test below failed before its fix.
describe("supplies, review fixes", function()
  local function goWade(arg)
    ataxia = { vitals = { eq = true, bal = true }, defences = {}, settings = { paused = false, defences = { current = "" } } }
    ataxiaBasher = { enabled = false, inMnemosyne = false }
    ataxiaGoWade = nil
    dofile(GOWADE)
    ataxiaGoWade_command(arg)
  end
  local function cleanupRun() if ataxiaTemp.goWade then ataxiaGoWade_stop("test end") end end
  local function sendDir(what)
    for _, h in pairs(handlers) do if h.ev == "sysDataSendRequest" then _G[h.fn]("sysDataSendRequest", what) end end
  end
  local function byName(list, item) for _, r in ipairs(list) do if r.item == item then return r end end end

  it("HIGH 1: the raw DIRECTORY row has no parentheses; the screen row has them; both read", function()
    reset()
    local raw = rawDir(DIRECTORY[3])
    expect(raw:find("(", 1, true)).toBeNil()
    local gp, item, shop, per = ataxiaSupplies_parseDirRow(raw)
    expect(gp).toBe(90)
    expect(item).toBe("a copper-banded oak tun")
    expect(shop).toBe("Course of Hardship")
    expect(per).toBe(200)
    local g2, i2, s2 = ataxiaSupplies_parseDirRow(DIRECTORY[3])
    expect(g2).toBe(90)
    expect(i2).toBe("a copper-banded oak tun")
    expect(s2).toBe("Course of Hardship")
    local g3, _, s3 = ataxiaSupplies_parseDirRow(rawDir(DIRECTORY[4]))
    expect(g3).toBe(160)
    expect(s3).toBe("Merchant Emporium Mhaldor")
  end)

  it("HIGH 2: another player is advised, not stopped: minerals at 0 still reach LOOK ME", function()
    reset()
    maintainer = false
    local ir = {}
    for _, l in ipairs(RIFT) do ir[#ir + 1] = l end
    local i = 1
    while not ir[i]:find("^Minerals") do i = i + 1 end
    for k = i + 1, i + 7 do ir[k] = ir[k]:gsub("%[%s*%d+%]", "[    0]") end
    answer.ir = ir
    goWade(nil)
    advance(2)
    expect(has(echoes, "SUPPLIES --")).toBe(true)
    expect(has(echoes, "advice")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("MEDIUM 3: IR cut by the pager sends MORE and reads the rest", function()
    reset()
    local head, tail = cutAfter(RIFT, "valerian")
    answer.ir, answer.MORE = head, tail
    ataxiaSupplies_check(function(res) _G.__res = res end)
    advance(1)
    local res = _G.__res
    _G.__res = nil
    expect(has(sent, "MORE")).toBe(true)
    expect(res.read).toBe(true)
    expect(byName(res.rows, "aurum").have).toBe(6520)
    expect(#res.notRead).toBe(0)
  end)

  it("MEDIUM 3: IR still cut: GMCP fills an item; one in neither is not read, never 0", function()
    reset()
    answer.ir = (cutAfter(RIFT, "valerian"))
    ataxiaTemp.riftContents = { aurum = 6520 }
    ataxiaSupplies_check(function(res) _G.__res = res end)
    advance(8)
    local res = _G.__res
    _G.__res = nil
    expect(res.read).toBe(true)
    expect(byName(res.rows, "aurum").have).toBe(6520)
    expect(byName(res.rows, "ferrum").have).toBeNil()
    expect(byName(res.rows, "ferrum").below).toBe(false)
    expect(res.notRead).toContain("ferrum")
    local text = table.concat(ataxiaSupplies_lines(res.rows, res.sum), "\n")
    expect(text).toContain("NOT READ")
  end)

  it("MEDIUM 3: ELIXSUM cut by the pager: MORE is sent; fluids after the cut are not read", function()
    reset()
    answer.elixsum = (cutAfter(ELIXSUM, "an elixir of health"))
    ataxiaSupplies_check(function(res) _G.__res = res end)
    advance(8)
    local res = _G.__res
    _G.__res = nil
    expect(has(sent, "MORE")).toBe(true)
    expect(res.read).toBe(true)
    expect(byName(res.rows, "health").have).toBe(8905)
    expect(byName(res.rows, "mending").have).toBeNil()
    expect(res.notRead).toContain("mending")
  end)

  it("MEDIUM 3: the maintainer's gowade stops on an item not read", function()
    reset()
    answer.elixsum = (cutAfter(ELIXSUM, "an elixir of health"))
    goWade(nil)
    advance(8)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "not read: ")).toBe(true)
  end)

  it("MEDIUM 4: the closing rule ends the window; a later DIRECTORY does not change the price", function()
    reset()
    sendDir("directory mending")
    rows(DIRECTORY)
    expect(ataxiaTemp.supplyDir).toBeNil()            -- the rule closed it, no timer needed
    expect(disk.prices.mending.gp).toBe(90)
    sendDir("directory tunic")
    rows({ DIRECTORY[1], DIRECTORY[2], "10gp           a tunic                          (Cheap Shop)", DIRECTORY[7] })
    advance(6)
    expect(disk.prices.mending.gp).toBe(90)
    expect(disk.prices.mending.shop).toBe("Course of Hardship")
  end)

  it("MEDIUM 4: a new DIRECTORY saves the open window first", function()
    reset()
    sendDir("directory mending")
    rows({ DIRECTORY[1], DIRECTORY[2], rawDir(DIRECTORY[3]) })
    sendDir("directory tunic")
    rows({ "10gp           a tunic                          (Cheap Shop)" })
    advance(6)
    expect(disk.prices.mending.gp).toBe(90)
    expect(disk.prices.tunic).toBeNil()
  end)

  it("a tun's price counts: DIRECTORY <fluid> lists the tuns of that fluid only (live check 217)", function()
    reset()
    local R = parsed()
    R.elix.mending = { sips = 1000, vials = 11 }
    local list, _, sum = ataxiaSupplies_evaluate(R.elix, R.rift, nil,
      { mending = { gp = 90, per = 200, shop = "Course of Hardship", tun = true } })
    expect(sum.total).toBe(26 * 90)
    local text = table.concat(ataxiaSupplies_lines(list, sum), "\n")
    expect(text).toContain("90/200gp")
    expect(text:find("90/200gp?", 1, true)).toBeNil()
  end)

  it("LOW 5: a check in flight is waited for, not a stop", function()
    reset()
    ataxiaTemp.supplies = { reader = ataxiaSupplies_reader() }
    goWade(nil)
    advance(1)
    expect(ataxiaTemp.goWade.stage).toBe("supplies")
    ataxiaTemp.supplies = nil
    advance(2)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("LOW 5: the stop after a shortfall names only gowade force", function()
    reset()
    answer.elixsum = withRow(ELIXSUM, "a salve of mending", "a salve of mending             1000            11")
    goWade(nil)
    advance(2)
    expect(has(echoes, "type gowade force to wade anyway.")).toBe(true)
    expect(has(echoes, "Type gowade to go on from here")).toBe(false)
  end)

  it("LOW 5: an error in the callback stops the run with it; a hung check meets the deadline", function()
    reset()
    answer.elixsum = withRow(ELIXSUM, "a salve of mending", "a salve of mending             1000            11")
    goWade(nil)
    ataxiaSupplies_print = function() error("boom") end
    advance(2)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "boom")).toBe(true)
    reset()
    ataxiaSupplies_check = function() end            -- never calls back
    goWade(nil)
    advance(2 * ataxiaSupplies.WAIT + 3)
    expect(ataxiaTemp.goWade).toBeNil()
    expect(has(echoes, "no answer")).toBe(true)
  end)

  it("LOW 5: a price that cannot be saved says so", function()
    reset()
    saveFails = true
    sendDir("directory mending")
    rows(DIRECTORY)
    expect(has(echoes, "not saved")).toBe(true)
  end)

  -- Until 2026-12-24 the rift did not count for a fluid. 16 empty vials refilled themselves from it in our wade records (025, the header).
  it("a fluid is the vials and the rift, and the rift alone is nothing without a vial for it", function()
    reset()
    local R, need = parsed(), ataxiaSupplies.NEED.mending
    local function mending(sips, vials, rift, whole)
      R.elix.mending = vials and { sips = sips, vials = vials } or nil
      R.rift.mending = rift and { count = rift } or nil
      return byName((ataxiaSupplies_evaluate(R.elix, R.rift, nil, nil, whole)), "mending")
    end
    expect(mending(100, 11, need).below).toBe(false)
    expect(mending(100, 11, need - 100).below).toBe(false)               -- have == need lasts
    expect(mending(100, 11, need - 101).below).toBe(true)
    expect(mending(100, 11, need).short).toBe(need - 100)                -- to two long wades
    expect(mending(nil, nil, 4000).below).toBe(true)                     -- no vial of it: the wade cannot drink the rift
    expect(mending(100, 11, nil, { elix = true, rift = false }).below).toBe(true)   -- a rift that was not read counts for nothing
    -- The tightest first (gowade names it): by the vials and the rift, not by the vials alone.
    R.elix = { mending = { sips = 1, vials = 11 }, health = { sips = 5000, vials = 45 } }
    R.rift = { mending = { count = 9000 } }
    local at = {}
    for i, r in ipairs((ataxiaSupplies_evaluate(R.elix, R.rift))) do at[r.item] = i end
    expect(at.health < at.mending).toBe(true)
  end)

  it("minerals below, absent and at the line", function()
    reset()
    local R = parsed()
    R.rift.aurum = { count = 10 }
    R.rift.ferrum = nil
    R.rift.potash = { count = ataxiaSupplies.NEED.potash }
    local list, below = ataxiaSupplies_evaluate(R.elix, R.rift)
    expect(byName(list, "aurum").below).toBe(true)
    expect(below).toContain("aurum")
    expect(byName(list, "ferrum").have).toBe(0)       -- a whole IR without it: we have none
    expect(byName(list, "ferrum").below).toBe(true)
    expect(byName(list, "potash").below).toBe(false)  -- have == need lasts
  end)

  -- OURS: the most that a raw record of 2026-12-21 to 24 sent an hour (tools/supply_use.py). The table is the highest of any record, and stood below it.
  it("the need of a long wade covers the hungriest hour that we recorded", function()
    reset()
    for cure, anHour in pairs({ mana = 146, caloric = 151, epidermal = 88, argentum = 52, plumbum = 161, antimony = 59, potash = 291, restoration = 15 }) do
      expect(ataxiaSupplies.NEED[cure] / ataxiaSupplies.LONG_HOURS >= anHour).toBe(true)
    end
  end)
end)


-- The re-review of 906c33bf (2026-12-16): each test below failed before its fix.
describe("supplies, re-review fixes", function()
  local function goWade(arg)
    ataxia = { vitals = { eq = true, bal = true }, defences = {}, settings = { paused = false, defences = { current = "" } } }
    ataxiaBasher = { enabled = false, inMnemosyne = false }
    ataxiaGoWade = nil
    dofile(GOWADE)
    ataxiaGoWade_command(arg)
  end
  local function cleanupRun() if ataxiaTemp.goWade then ataxiaGoWade_stop("test end") end end
  local function sendDir(what)
    for _, h in pairs(handlers) do if h.ev == "sysDataSendRequest" then _G[h.fn]("sysDataSendRequest", what) end end
  end
  local function count(list, text)
    local n = 0
    for _, s in ipairs(list) do if s == text then n = n + 1 end end
    return n
  end

  it("F1: the deadline runs from our send; a force run that waited 5 s for another check goes on", function()
    reset()
    ataxiaTemp.supplies = { reader = ataxiaSupplies_reader() }   -- `levi supplies` is asking
    goWade("force")
    advance(5)
    ataxiaTemp.supplies = nil
    ataxiaSupplies_check = function() end                        -- our check never answers
    advance(4)                                                     -- 9 s after the start, 4 s after our send
    expect(ataxiaTemp.goWade ~= nil).toBe(true)
    advance(2 * ataxiaSupplies.WAIT + 3)
    expect(ataxiaTemp.goWade ~= nil).toBe(true)                   -- force: not stopped at the deadline
    expect(has(echoes, "no answer from the check")).toBe(true)
    expect(has(sent, "look me")).toBe(true)
    cleanupRun()
  end)

  it("F2: a pager line outside ELIXSUM and IR sends no MORE", function()
    reset()
    answer.elixsum = { "Some help text of the player's own.", "[Type MORE if you wish to continue reading. (50% shown)]" }
    answer.ir = {}
    ataxiaSupplies_check(function() end)
    advance(2 * ataxiaSupplies.WAIT + 1)
    expect(has(sent, "MORE")).toBe(false)
    local R = ataxiaSupplies_reader()
    expect(R.feed("[Type MORE if you wish to continue reading. (50% shown)]")).toBeNil()
    R.feed(ELIXSUM[1])
    expect(R.feed("[Type MORE if you wish to continue reading. (50% shown)]")).toBe("more")
  end)

  it("a second ELIXSUM header starts the count again (v4.7.787)", function()
    local R = ataxiaSupplies_reader()
    for i = 1, 6 do R.feed(ELIXSUM[i]) end
    for _, l in ipairs(ELIXSUM) do R.feed(l) end
    expect(R.elixDone).toBe(true)
    expect(R.elix.mending.sips).toBe(2047)
    local once = ataxiaSupplies_reader()
    for _, l in ipairs(ELIXSUM) do once.feed(l) end
    for k, e in pairs(once.elix) do expect(R.elix[k].sips).toBe(e.sips) end
  end)

  it("F3: IR goes only after ELIXSUM ended: a cut ELIXSUM, MORE, the rest, then IR", function()
    reset()
    local head, tail = cutAfter(ELIXSUM, "an elixir of health")
    answer.elixsum, answer.MORE = head, tail
    local res
    ataxiaSupplies_check(function(r) res = r end)
    expect(count(sent, "elixsum")).toBe(1)
    expect(has(sent, "ir")).toBe(false)                           -- not with ELIXSUM
    advance(0.3)                                                   -- the cut answer and its MORE
    expect(sent[2]).toBe("MORE")
    expect(has(sent, "ir")).toBe(false)
    advance(0.3)                                                   -- the rest of ELIXSUM
    expect(sent[3]).toBe("ir")
    advance(1)
    expect(res.read).toBe(true)
    expect(#res.notRead).toBe(0)
  end)

  it("F5: a row must name the searched word, unless it is a tun (unverified)", function()
    reset()
    sendDir("directory aurum")
    sendDir("directory mending")                                   -- back to back: aurum's rows reach mending's window
    rows({ DIRECTORY[1], DIRECTORY[2], "12gp ea        aurum flakes                     (Some Shop)",
      rawDir(DIRECTORY[3]), DIRECTORY[7] })
    advance(6)
    expect(disk.prices.mending.gp).toBe(90)
    expect(disk.prices.mending.tun).toBe(true)
    expect(disk.prices.aurum).toBeNil()
    reset()
    sendDir("directory aurum")
    rows({ DIRECTORY[1], DIRECTORY[2], "8gp ea         a pinch of salt                  (Some Shop)",
      "12gp ea        aurum flakes                     (Some Shop)", DIRECTORY[7] })
    expect(disk.prices.aurum.gp).toBe(12)
  end)
end)

-- One wade of 100 ripples (SUP.DEEP) and the fresh rift (2026-12-21).
describe("supplies, the plan for 100 ripples", function()
  it("levi supplies: the vials and the rift against the plan, the shortest first, and where to see the shops", function()
    reset()
    ataxiaSupplies_command()
    advance(1)
    expect(has(echoes, "a wade of 100 ripples (an ESTIMATE), sips in the vials and the rift / the plan: 1 short")).toBe(true)
    expect(has(echoes, "  mending 2047/3500 short 1453    caloric 7171/2500 ")).toBe(true)   -- 5771 + 1400; two cells, apart
    for _, e in ipairs(echoes) do if e:find("/3500", 1, true) or e:find("/100 ", 1, true) then expect(#e < 110).toBe(true) end end
    expect(has(echoes, "levi restock dry cures shows the shops")).toBe(true)
    local n = 0
    for _ in pairs(ataxiaSupplies.DEEP) do n = n + 1 end
    expect(n).toBe(11)
    for item, plan in pairs(ataxiaSupplies.DEEP) do
      expect(ataxiaSupplies_isFluid(item)).toBe(true)
      expect(plan >= ataxiaSupplies.NEED[item]).toBe(true)                -- 100 ripples never ask less than one long wade
      expect(ataxiaSupplies.NEED[item] ~= nil).toBe(true)                 -- else DIRECTORY <item> opens no window
    end
  end)

  it("DIRECTORY that finds nothing ends the window at once; the line of another search does not", function()
    reset()
    local got
    ataxiaSupplies_directory("mending", function(t, why) got = why end)
    row("Syntax: DIRECTORY <search>")
    row("Nothing matching 'meat' was found.")
    expect(got).toBeNil()
    row("Nothing matching 'mending' was found.")                          -- the game's line of 2026-12-16, with our word
    expect(got).toBe("nothing found")
  end)

  it("IR gave no whole answer: GMCP's rift is asked anew before it is read", function()
    reset()
    answer = { elixsum = ELIXSUM }
    ataxiaTemp.riftContents = { mending = 0 }                             -- stale: the tun fills did not reach it
    local ask = sendGMCP
    sendGMCP = function(msg)
      ask(msg)
      if msg == "IRE.Rift.Request" then tempTimer(0.06, function() ataxiaTemp.riftContents = { mending = 4000 } end) end
    end
    local res
    ataxiaSupplies_check(function(r) res = r end)
    advance(8)
    sendGMCP = ask
    expect(has(sent, "GMCP IRE.Rift.Request")).toBe(true)
    expect(res.rift.mending.count).toBe(4000)
    expect(res.whole.rift).toBe(false)
    -- a whole IR is fresh: nothing else is asked
    reset()
    ataxiaSupplies_check(function(r) res = r end)
    advance(8)
    expect(has(sent, "GMCP IRE.Rift.Request")).toBe(false)
  end)
end)

-- THE CURE WATCH (mnemosyne/029, v4.7.787): the last mending ran out in ripple 52 and nothing said so.
describe("the cure watch in the tower", function()
  local WATCH = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/029_Cure_Watch.lua"
  local EMPTIED = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/159_Vial_Emptied.lua"
  local gags, boxes, limbLooks
  local function tower(list, rift)
    reset()
    answer = { elixsum = list }
    gags, boxes, limbLooks = {}, {}, 0
    deleteLine = function() gags[#gags + 1] = line end
    ataxia_boxEcho = function(t) boxes[#boxes + 1] = t end
    ataxia_decision = function() end
    ataxiaBasher = { inMnemosyne = true }
    ataxiaBoonUse = { limbState = function() limbLooks = limbLooks + 1 end, limbClock = function() limbLooks = limbLooks + 10 end }
    ataxiaTemp.riftContents = rift or {}
    ataxiaCureWatch = nil
    dofile(WATCH)
  end
  local NO_MENDING = withRow(ELIXSUM, "a salve of mending")

  it("ELIXSUM is asked and its rows are hidden; a line of the fight between them is not", function()
    tower(ELIXSUM)
    row("An ink-stained witch burns you.")
    expect(ataxiaCureWatch.out("mending")).toBeNil()
    expect(ataxiaCureWatch.ask("a new ripple")).toBe(true)
    expect(sent[1]).toBe("GMCP IRE.Rift.Request") -- our rift table can be stale: a fresh list first
    expect(sent[2]).toBe("elixsum")
    row("A witch hits you.")
    advance(1)
    expect(#gags).toBe(#ELIXSUM)
    expect(ataxiaTemp.cureStock.mending).toBe(2047)
    expect(ataxiaCureWatch.out("mending")).toBe(false)
    expect(#boxes + #echoes).toBe(0) -- enough of all: no word
    expect(next(trigs)).toBeNil()
    expect(next(timers)).toBeNil()
  end)

  it("no row of mending: out, said once, with what to do; the rift's sips count", function()
    tower(NO_MENDING)
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(ataxiaCureWatch.out("mending")).toBe(true)
    expect(boxes[1]).toBe("STILL THE WADE - NO MENDING")
    expect(has(echoes, "WADE STILL")).toBe(true)
    advance(100)
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(#boxes).toBe(1)
    tower(NO_MENDING, { mending = 400 })
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(ataxiaCureWatch.out("mending")).toBe(false)
    expect(#boxes).toBe(0)
  end)

  it("under one hour of our highest use: said with the minutes, no red box, and again at the half", function()
    tower(withRow(ELIXSUM, "a salve of mending", "a salve of mending             300             2"))
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(#boxes).toBe(0)
    expect(has(echoes, "about 55 min")).toBe(true) -- 1862 sips in 5.74 h: 324 an hour
    local n = #echoes
    advance(100)
    answer.elixsum = withRow(ELIXSUM, "a salve of mending", "a salve of mending             200             1")
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(#echoes).toBe(n)
    advance(100)
    answer.elixsum = withRow(ELIXSUM, "a salve of mending", "a salve of mending             150             1")
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(#echoes).toBe(n + 1)
  end)

  it("a cut answer or none is no count: unknown is not out", function()
    local cut = {}
    for i = 1, 8 do cut[i] = ELIXSUM[i] end
    tower(cut)
    ataxiaCureWatch.ask("a new ripple"); advance(10)
    expect(ataxiaCureWatch.out("mending")).toBeNil()
    expect(#boxes).toBe(0)
    expect(next(trigs)).toBeNil()
    tower(NO_MENDING)
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    answer.elixsum = cut; advance(100)
    ataxiaCureWatch.ask("a new ripple"); advance(10)
    expect(ataxiaCureWatch.out("mending")).toBe(true) -- the last whole answer stands
  end)

  it("only ELIXSUM's own rows are hidden: a fight's line inside the answer and the player's own RIFT stay", function()
    tower({}) -- the rows come by hand
    ataxiaCureWatch.ask("a new ripple"); advance(0.5)
    row("Glancing into your rift, you see:")
    row(ELIXSUM[2]); row("[ 1347] ash"); row(ELIXSUM[2])
    expect(#gags).toBe(0)
    row(ELIXSUM[1]); row(ELIXSUM[2])
    row("A witch hits you.")
    expect(#gags).toBe(2)
    local keep = isPrompt
    isPrompt = function() return true end
    row("5000h") -- the prompt: the answer is over, whole or not
    isPrompt = keep
    row(ELIXSUM[3])
    expect(#gags).toBe(2)
    expect(next(trigs)).toBeNil()
  end)

  it("a prompt between the pager and the next page does not end the answer", function()
    tower({})
    ataxiaCureWatch.ask("a new ripple"); advance(0.5)
    local half = math.floor(#ELIXSUM / 2)
    for i = 1, half do row(ELIXSUM[i]) end
    row("[Type MORE if you wish to continue reading. (50% shown)]")
    expect(sent[#sent]).toBe("MORE")
    local keep = isPrompt
    isPrompt = function() return true end; row("5000h"); row("5000h"); isPrompt = keep
    for i = half + 1, #ELIXSUM do row(ELIXSUM[i]) end
    expect(ataxiaTemp.cureStock.mending).toBe(2047)
  end)

  it("a cure that we never carried is no reason to stop; one that ran out this session is; low alone does not say STILL", function()
    tower(ELIXSUM)
    ataxiaTemp.cureStock = { mending = 9000, health = 9000, mana = 9000, restoration = 900, epidermal = 0, caloric = 9000, immunity = 900 }
    expect(#ataxiaCureWatch.facts()).toBe(0)
    ataxiaTemp.cureSeen = { epidermal = true }
    expect(ataxiaCureWatch.banner()).toBe(true)
    expect(boxes[1]).toBe("STILL THE WADE - NO EPIDERMAL")
    expect(has(echoes, "WADE STILL")).toBe(true)
    echoes = {}
    ataxiaTemp.cureStock.epidermal, ataxiaTemp.cureStock.mending = 9000, 100
    expect(ataxiaCureWatch.banner()).toBe(true)
    expect(has(echoes, "WADE STILL")).toBe(false)
  end)

  it("the game's line about an empty vial asks again, at most each 3 s; a ripple line at most each 60 s", function()
    tower(ELIXSUM)
    local fh = assert(io.open(EMPTIED, "r")); local src = fh:read("*a"); fh:close()
    local TL = dofile("src_new/tests/trigger_lib.lua")
    expect(TL.anyMatches(TL.patterns(EMPTIED), "You have emptied a stygian vial of its salve.")).toBe(true)
    expect(TL.anyMatches(TL.patterns(EMPTIED), "Bob says, \"You have emptied a stygian vial of its salve.\"")).toBe(false)
    local fire = assert((loadstring or load)(src:match("%]%]%-%-\r?\n(.*)$")))
    local function asks() local n = 0 for _, c in ipairs(sent) do if c == "elixsum" then n = n + 1 end end return n end
    fire(); advance(1); fire(); fire(); advance(1)
    expect(asks()).toBe(1)
    advance(3) -- the second vial (it may be the last one) is asked for when the gap is over, once
    expect(asks()).toBe(2)
    advance(30)
    expect(asks()).toBe(2)
    ataxiaTemp.cureAsk = {}; fire(); advance(4); ataxiaTemp.cureAsk = nil; advance(4) -- an answer was awaited
    expect(asks()).toBe(3)
    expect((ataxiaCureWatch.ask("a new ripple"))).toBe(false)
    advance(60)
    expect((ataxiaCureWatch.ask("a new ripple"))).toBe(true)
  end)

  it("while the legend deck's list is read no ELIXSUM goes; a ripple's ask goes a few seconds later, not a ripple later", function()
    local keepLdm = ldm
    local function asks() local n = 0 for _, c in ipairs(sent) do if c == "elixsum" then n = n + 1 end end return n end
    for _, how in ipairs({ "parsing", "quiet" }) do
      tower(ELIXSUM)
      local busy = true
      ldm = { state = { parsing = how == "parsing" }, quiet = function() return how == "quiet" and busy end }
      expect((ataxiaCureWatch.onRipple())).toBe(false)
      ataxiaCureWatch.onRipple()
      expect(asks()).toBe(0)
      busy, ldm.state.parsing = false, false
      advance(3.2)
      expect(asks()).toBe(1)
      advance(30)
      expect(asks()).toBe(1)
    end
    ldm = keepLdm
    tower(ELIXSUM)
    expect(ataxiaCureWatch.onRipple()).toBe(true)
    advance(1); ataxiaCureWatch.onRipple(); advance(10) -- WADE STATUS repeats the line: no second question
    expect(asks()).toBe(1)
  end)

  it("outside the tower: no question and no banner; an affliction event starts the limb clock", function()
    tower(NO_MENDING)
    ataxiaCureWatch.ask("a new ripple"); advance(1)
    expect(ataxiaCureWatch.banner()).toBe(true)
    ataxiaBasher.inMnemosyne = false
    advance(100) -- past the gap: only the tower rule refuses
    expect(ataxiaCureWatch.banner()).toBe(false)
    expect((ataxiaCureWatch.ask("x"))).toBe(false)
    fire("aff gained"); fire("aff cured")
    expect(limbLooks).toBe(11) -- gained starts a clock, cured looks at all
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load = realSave, realLoad
if not ok then error(err) end
