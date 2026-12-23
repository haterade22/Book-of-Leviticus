-- test_restock.lua -- the food count (mnemosyne/025), `levi restock` (mnemosyne/026), the gold safety (trigger anti-theft
-- 001) and the hunger lines (misc_scripts/022, trigger 814).
--
-- The game's text is VERBATIM: the WARES list of the Taproom of the Worm and Grub and the DIRECTORY row of 2026-12-16
-- 13:18 (the maintainer's console, filed by the kbfood session as kb/raw/live/2026-12-16_wares-taproom-food.txt), the
-- gold lines of 13:19 ("You get 5000 gold sovereigns from a wyrmskin pack."), and the hunger lines of the wade of
-- 2026-12-16 (kb/raw/live/2026-12-16_hunger-lines.txt). Lines that were never captured (a BUY's own answer) are not
-- invented: a buy shows only in GMCP here, as the code reads it. One shared Lua state: every global is restored.

local before = {}
for k, v in pairs(_G) do before[k] = v end
local realSave, realLoad = table.save, table.load

local ok, err = pcall(function()

local SUPPLIES = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/025_Supplies.lua"
local RESTOCK  = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/026_Restock.lua"
local OWN      = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/038_Own_Items.lua"
local HORN     = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/022_Horn_Of_Plenty.lua"
local SAFETY   = "src_new/triggers/levi_ataxia/for_levi/leviticus/anti-theft_gold/001_Gold_from_pack.lua"
local CARAVAN  = "src_new/scripts/levi_ataxia/levi/ataxia/misc_scripts/051_Caravan_Pillage.lua"
local HUNGER_T = "src_new/triggers/levi_ataxia/for_levi/leviticus/814_Hunger_Lines.lua"
local ALIAS    = "src_new/aliases/levi_ataxia/for_levi/levi_062424/210_Restock.lua"

local WARES = {
  "Proprietor: Drogo, a travelling merchant.",
  "--------(Item)------(Description)------------------------------(Stock)--(Price)",
  "        flagon32771 ale (flagon)                                50      20gp",
  "        flagon38310 mead (flagon)                               50      25gp",
  "         glass46209 tequila (shot glass)                        50      20gp",
  "        brains57880 a plate of fried pork brains and blood sa    5     185gp",
  "        pastry61023 a savoury bloodworm pastry                  10     135gp",
  "      biscuits64453 hardtack biscuits                           25     115gp",
  "         stick81416 the Bertram special                         50     185gp",
  "       python162704 roasted python                              50     195gp",
  "        steak208532 raw mhun steak                               5     205gp",
  "        meats246417 a bowl of tender, sauteed meats of indist   10     225gp",
  "      innards251705 a delicious bowl consisting of mixed shee    5     145gp",
  "        salad253879 lycopod salad topped with blue-veined che   10     160gp",
  "       tongue254263 a boiled abomination tongue drenched in g    8     175gp",
  "         dish354962 a small dish of blood pudding                5     145gp",
  "       rabbit467711 a roasted rabbit                            20     100gp",
}
local TAPROOM_FOOD_GOLD = 10*225 + 5*205 + 50*195 + 5*185 + 50*185 + 8*175 + 10*160 + 5*145 + 5*145 + 10*135 + 25*115 + 20*100
local TAPROOM_FOOD_UNITS = 10 + 5 + 50 + 5 + 50 + 8 + 10 + 5 + 5 + 10 + 25 + 20
local DIRECTORY_MEATS = {
  "Price          Item description                 Shop",
  "--------------------------------------------------------------------------------",
  "225gp          a bowl of tender, sauteed meats  (Taproom of the Worm and Grub)",
  "--------------------------------------------------------------------------------",
}
local GOT_5000 = "You get 5000 gold sovereigns from a wyrmskin pack."
local HUNGER = {
  "Your stomach notifies you that it is beginning to feel hungry. Perhaps you should find yourself some food.",
  "Your need for sustenance is becoming serious. You must find food soon or you will begin to suffer harm.",
  "Your legs begin to tremble with weakness and you feel light-headed and dizzy. The thought of food looms foremost in your mind.",
  "Your mental equilibrium is disturbed by overpowering thoughts of food.",
  "You double over in pain as your stomach virtually collapses.",
}
local TAPROOM, GATES = 12497, 11400
-- Our death, as the game brings it: the body of the trigger on "You have been slain by".
local SLAIN = "src_new/triggers/levi_ataxia/for_levi/leviticus/407_Player_Slain.lua"
local function slain() ataxiaBasher_onDeath = function() end; dofile(SLAIN) end

-- `gold` is what GMCP says: the hand AND the containers (kb/raw/live/2026-12-21_tun-refills_gold_ir.txt, part 6); `hand` is in the hand.
local HELD = 4552783
local sent, echoes, timers, trigs, handlers, now, nextId, disk, maintainer, inventory, gold, hand, answer, arrive, hooks, pausedAtBuy

local function has(list, text)
  for _, s in ipairs(list) do if tostring(s):find(text, 1, true) then return true end end
  return false
end
local function count(list, prefix)
  local n = 0
  for _, s in ipairs(list) do if tostring(s):sub(1, #prefix) == prefix then n = n + 1 end end
  return n
end

getEpoch = function() return now end
getMudletHomeDir = function() return "/profile" end
ataxiaEcho = function(m) echoes[#echoes + 1] = m end
leviEcho = function(_, m) echoes[#echoes + 1] = m end
cecho = function(m) echoes[#echoes + 1] = m end
isPrompt = function() return false end
tempTimer = function(d, fn) nextId = nextId + 1; timers[nextId] = { at = now + d, fn = fn, delay = d }; return nextId end
killTimer = function(id) timers[id] = nil end
tempRegexTrigger = function(_, fn) nextId = nextId + 1; trigs[nextId] = fn; return nextId end
killTrigger = function(id) trigs[id] = nil end
registerAnonymousEventHandler = function(ev, fn) nextId = nextId + 1; handlers[nextId] = { ev = ev, fn = fn }; return nextId end
killAnonymousEventHandler = function(id) handlers[id] = nil end
table.save = function(_, t) disk = t end
table.load = function() error("no file") end
ataxia_isMaintainer = function() return maintainer end

local function advance(sec)
  local stop = now + sec
  while true do
    local id, best
    for i, t in pairs(timers) do
      if t.at <= stop and (not best or t.at < best.at or (t.at == best.at and i < id)) then id, best = i, t end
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
  -- The hard case: a trigger that is made while this line is handled sees the line too.
  local seen, again = {}, true
  while again do
    again = false
    local live = {}
    for id in pairs(trigs) do if not seen[id] then live[#live + 1] = id end end
    table.sort(live)
    for _, id in ipairs(live) do
      seen[id] = true
      if trigs[id] then trigs[id](); again = true end
    end
  end
end
local function rows(list) for _, l in ipairs(list) do row(l) end end
local function fire(ev, ...)
  local live = {}
  for id, h in pairs(handlers) do if h.ev == ev then live[#live + 1] = id end end
  table.sort(live)
  for _, id in ipairs(live) do
    local h = handlers[id]
    if h then if type(h.fn) == "function" then h.fn(ev, ...) else _G[h.fn](ev, ...) end end
  end
end
local function setGold(n)
  gold = n
  gmcp.Char.Status.gold = tostring(n)
  fire("gmcp.Char.Status")
end
local function setRoom(n)
  gmcp.Room.Info = { num = n, name = n == TAPROOM and "Taproom of the Worm and Grub" or "The gates of Mhaldor" }
  fire("gmcp.Room.Info")
end

-- The game, as far as it was seen. A WARES row's description is the start of the item's name.
local WARES_BY_ID = {}
for _, l in ipairs(WARES) do
  local id, desc, _, gp = l:match("^%s*(%a+%d+)%s+(.-)%s+(%d+)%s+(%d+)gp")
  if id then WARES_BY_ID[id] = { desc = desc, gp = tonumber(gp) } end
end
send = function(cmd)
  sent[#sent + 1] = cmd
  local a = answer[cmd]
  if a then return tempTimer(0.2, function() if type(a) == "function" then a(cmd) else rows(a) end end) end
  local n, id = cmd:match("^buy (%d+) (%S+)$")
  if n then
    pausedAtBuy[#pausedAtBuy + 1] = ataxiaRestock_goldSafetyPaused()
    -- A test's hook acts at the first BUY, in the middle of the run.
    if hooks.buy then local h = hooks.buy; hooks.buy = nil; h(cmd) end
  end
  if n and answer.buys ~= false and WARES_BY_ID[id] then
    tempTimer(0.3, function()
      local w = WARES_BY_ID[id]
      hand = hand - tonumber(n) * w.gp
      if answer.gold ~= false then setGold(gold - tonumber(n) * w.gp) end
      if answer.adds == false then return end      -- the gold moved, and no item reached GMCP
      if answer.grouped then                        -- one GMCP row for the whole BUY, as a group
        gmcp.Char.Items.Add = { location = "inv", item = { id = "700001", name = w.desc .. " (a group of " .. n .. ")" } }
        return fire("gmcp.Char.Items.Add")
      end
      for i = 1, tonumber(n) do
        gmcp.Char.Items.Add = { location = "inv", item = { id = tostring(700000 + i), name = w.desc .. " (bought)" } }
        fire("gmcp.Char.Items.Add")
      end
    end)
    return
  end
  -- PUT GOLD: the game's line of 2026-12-16 13:20 ("You put 25000 gold sovereigns in a wyrmskin pack.").
  if cmd == "put gold in pack409321" and answer.puts ~= false then
    tempTimer(0.2, function()
      if hand > 0 then
        local g = answer.putAmount or hand
        hand = hand - g; row("You put " .. g .. " gold sovereigns in a wyrmskin pack.")
      end
    end)
    return
  end
  -- EAT <id>: the game's line, or the line a test sets (a refusal).
  if cmd:match("^eat %d+$") and answer.eat ~= false then
    tempTimer(0.1, function() row(answer.eatLine or "You quickly devour a small loaf of waybread.") end)
    return
  end
  local lot = cmd:match("^get (%d+) gold from pack409321$")
  if lot and answer.gets ~= false then
    tempTimer(0.2, function() hand = hand + tonumber(lot); row("You get " .. lot .. " gold sovereigns from a wyrmskin pack.") end)
  end
end
sendGMCP = function(msg)
  sent[#sent + 1] = "GMCP " .. msg
  if msg == "Char.Items.Inv" and inventory then
    tempTimer(0.1, function()
      gmcp.Char.Items.List = { location = "inv", items = inventory }
      fire("gmcp.Char.Items.List")
    end)
  end
end

local function loaves(n, extra)
  local t = extra or {}
  for i = 1, n do t[#t + 1] = { id = tostring(483566 + i), name = "a small loaf of waybread" } end
  return t
end

local theSend = send
local function reset(opts)
  opts = opts or {}
  send, ataxiaFightState = theSend, nil                  -- a test that failed half-way leaves nothing behind
  table.save = function(_, t) disk = t end
  sent, echoes, timers, trigs, handlers, now, nextId, disk = {}, {}, {}, {}, {}, 1000000, 0, nil
  maintainer = opts.maintainer ~= false
  inventory = opts.inventory or loaves(7)
  answer = { wares = WARES, ["probe horn"] = opts.horn }
  arrive = opts.arrive ~= false
  hooks, pausedAtBuy = {}, {}
  ataxiaTemp = {}
  ataxia = { settings = { hornAuto = true }, afflictions = {} }
  ataxiaBasher = { enabled = false, inMnemosyne = false }
  gmcp = { Room = { Info = { num = GATES, name = "The gates of Mhaldor" } },
           Char = { Status = { class = "Bard", gold = tostring(HELD), name = "Leviticus" }, Items = {} } }
  gold, hand = HELD, 0
  mmp = {
    searchRoomExact = function(name) if name == "Taproom of the Worm and Grub" then return { [TAPROOM] = name } end return {} end,
    gotoRoom = function(n)
      sent[#sent + 1] = "goto " .. n
      if arrive then tempTimer(2, function() setRoom(n); fire("mmapper arrived") end) end
    end,
  }
  ataxiaSupplies, ataxiaRestock = nil, nil
  dofile(SUPPLIES)
  dofile(OWN)
  ataxia_isMaintainer = function() return maintainer end     -- 038 reads GMCP's name; the test decides
  leviEcho = function(_, m) echoes[#echoes + 1] = m end
  dofile(CARAVAN)                                            -- leviHealthBurst, the shared health backstop
  dofile(RESTOCK)
end

-- Record the Taproom as a food shop, as the maintainer's own DIRECTORY meats does.
local function recordTaproom()
  fire("sysDataSendRequest", "directory meats")
  rows(DIRECTORY_MEATS)
end

describe("food, the parsers on the game's own text", function()
  it("WARES: every row of the Taproom, the drinks known by their container", function()
    reset()
    local parsed = {}
    for _, l in ipairs(WARES) do parsed[#parsed + 1] = ataxiaRestock_parseWaresRow(l) end
    expect(#parsed).toBe(15)
    expect(parsed[1].id).toBe("flagon32771")
    expect(parsed[1].desc).toBe("ale (flagon)")
    expect(ataxiaRestock_isDrink(parsed[1].desc)).toBe(true)
    expect(ataxiaRestock_isDrink("tequila (shot glass)")).toBe(true)
    expect(parsed[10].desc).toBe("a bowl of tender, sauteed meats of indist")
    expect(parsed[10].stock).toBe(10)
    expect(parsed[10].gp).toBe(225)
    expect(ataxiaRestock_parseWaresRow("Proprietor: Drogo, a travelling merchant.")).toBeNil()
    expect(ataxiaRestock_parseWaresRow(WARES[2])).toBeNil()
    -- HELP 6.8's own example rows
    expect(ataxiaRestock_parseWaresRow("         pie13485: a lemon pie                                    2     500gp").id).toBe("pie13485")
    expect(ataxiaRestock_parseWaresRow("       myrrh85123: myrrh balls                                  270  100gp ea").gp).toBe(100)
  end)

  it("the food among them, the dearest first; no drink", function()
    reset()
    local parsed = {}
    for _, l in ipairs(WARES) do parsed[#parsed + 1] = ataxiaRestock_parseWaresRow(l) end
    local food = ataxiaRestock_foodRows(parsed)
    expect(#food).toBe(12)
    expect(food[1].id).toBe("meats246417")
    expect(food[2].id).toBe("steak208532")
    expect(food[3].id).toBe("python162704")
    expect(food[#food].id).toBe("rabbit467711")
    for _, f in ipairs(food) do expect(ataxiaRestock_isDrink(f.desc)).toBe(false) end
  end)

  it("choose: up to the want, the stock of each row, never past the cap", function()
    reset()
    local parsed = {}
    for _, l in ipairs(WARES) do parsed[#parsed + 1] = ataxiaRestock_parseWaresRow(l) end
    local food = ataxiaRestock_foodRows(parsed)
    local buys, units, gold, short = ataxiaRestock_choose(food, 293, 50000)
    expect(units).toBe(TAPROOM_FOOD_UNITS)
    expect(gold).toBe(TAPROOM_FOOD_GOLD)
    expect(short).toBe("stock")
    expect(buys[1].n).toBe(10)
    buys, units, gold, short = ataxiaRestock_choose(food, 293, 1000)
    expect(gold <= 1000).toBe(true)
    expect(units).toBe(4)               -- 4 x 225 = 900; a fifth would pass the cap
    expect(short).toBe("cap")
    buys, units = ataxiaRestock_choose(food, 12, 50000)
    expect(units).toBe(12)              -- 10 bowls, then 2 steaks
    expect(buys[2].row.id).toBe("steak208532")
  end)

  it("a food by its inventory name; the horn and a drink are not food", function()
    reset()
    expect(ataxiaSupplies_isFood("a small loaf of waybread")).toBe(true)
    expect(ataxiaSupplies_isFood("a bowl of tender, sauteed meats of indistinct origin")).toBe(true)
    expect(ataxiaSupplies_isFood("a horn of plenty")).toBe(false)
    expect(ataxiaSupplies_isFood("ale (flagon)")).toBe(false)
    expect(ataxiaSupplies_isFood("a scintillating gem of the Jungle")).toBe(false)
    local food, horn = ataxiaSupplies_foodItems({ { id = "420311", name = "a horn of plenty" },
      { id = "483566", name = "a small loaf of waybread" }, { id = "559089", name = "a scintillating gem of the Jungle" } })
    expect(#food).toBe(1)
    expect(horn).toBe("420311")
  end)

  it("DIRECTORY meats records the Taproom as a food shop, and its row as a food", function()
    reset()
    recordTaproom()
    local shop = disk.foodShops["Taproom of the Worm and Grub"]
    expect(shop.rows["a bowl of tender, sauteed meats"]).toBe(225)
    expect(disk.foods["a bowl of tender, sauteed meats"]).toBe(true)
    expect(has(echoes, "FOOD -- meats: 1 row(s) in 1 shop(s) recorded")).toBe(true)
    -- the game's raw row, before the mapper's trigger 052 echoes "(shop)": the shop from column 49
    reset()
    fire("sysDataSendRequest", "directory meats")
    rows({ DIRECTORY_MEATS[1], DIRECTORY_MEATS[2], DIRECTORY_MEATS[3]:sub(1, 48) .. DIRECTORY_MEATS[3]:sub(50, -2), DIRECTORY_MEATS[4] })
    expect(disk.foodShops["Taproom of the Worm and Grub"].rows["a bowl of tender, sauteed meats"]).toBe(225)
  end)
end)

describe("food, the count", function()
  it("GMCP's inventory and the horn: carried + horn", function()
    reset({ inventory = loaves(3, { { id = "420311", name = "a horn of plenty" } }),
      horn = { '"loaf545957"            a small loaf of waybread', '"potpie516292"          a turkey potpie' } })
    local got
    ataxiaSupplies_foodCheck(function(f) got = f end)
    advance(5)
    expect(got.read).toBe(true)
    expect(got.inv).toBe(3)
    expect(got.horn).toBe(2)
    expect(got.have).toBe(5)
    expect(got.below).toBe(true)          -- 5 < the floor (10, UNVERIFIED)
    expect(got.short).toBe(295)
    expect(has(sent, "probe horn")).toBe(true)
    expect(ataxiaTemp.supplyFood).toBeNil()
    expect(next(trigs)).toBeNil()
  end)

  it("no horn held: no probe; `aconfig restock horn off`: no probe either", function()
    reset({ inventory = loaves(60) })
    local got
    ataxiaSupplies_foodCheck(function(f) got = f end)
    advance(5)
    expect(got.have).toBe(60)
    expect(got.horn).toBeNil()
    expect(has(sent, "probe horn")).toBe(false)
    reset({ inventory = loaves(1, { { id = "420311", name = "a horn of plenty" } }) })
    ataxiaRestock_config("horn off")
    ataxiaSupplies_foodCheck(function(f) got = f end)
    advance(5)
    expect(has(sent, "probe horn")).toBe(false)
    expect(got.have).toBe(1)
  end)

  it("no GMCP answer: NOT READ with the reason, never 0", function()
    reset()
    inventory = nil
    local got
    ataxiaSupplies_foodCheck(function(f) got = f end)
    advance(8)
    expect(got.read).toBe(false)
    expect(got.why).toBe("GMCP sent no inventory in 6 s")
    expect(got.have).toBeNil()
  end)
end)

describe("levi restock dry", function()
  it("prints the shops, the walk, the gold and the rule, and sends no BUY, GET or WARES", function()
    reset()
    recordTaproom()
    ataxiaRestock_command("dry food")
    advance(5)
    expect(has(echoes, "RESTOCK (dry)")).toBe(true)
    expect(has(echoes, "food: have 7 (7 carried), target 300: buy 293.")).toBe(true)
    expect(has(echoes, "the dearest food first (HELP 5.9")).toBe(true)
    expect(has(echoes, "1. Taproom of the Worm and Grub (room 12497): dearest recorded 225gp")).toBe(true)
    expect(has(echoes, "gold: at most 50000 gp (293 x 225gp, the dearest recorded price, cut to the cap)")).toBe(true)
    expect(has(echoes, "pack409321")).toBe(true)
    expect(has(echoes, "Nothing was bought.")).toBe(true)
    expect(count(sent, "buy ")).toBe(0)
    expect(count(sent, "get ")).toBe(0)
    expect(count(sent, "wares")).toBe(0)
    expect(count(sent, "goto ")).toBe(0)
    expect(ataxiaTemp.restock).toBeNil()
  end)

  it("no food shop recorded: says how to record one", function()
    reset()
    ataxiaRestock_command("")
    advance(20)
    expect(has(echoes, "no food shop recorded: type DIRECTORY meats")).toBe(true)
  end)
end)

describe("levi restock go food, on the Taproom's own WARES", function()
  local function goFood()
    recordTaproom()
    ataxiaRestock_command("go food")
  end

  it("walks, takes the gold in lots, buys the dearest first, puts the rest back, and turns the gold safety on again", function()
    reset()
    goFood()
    advance(3)                                         -- the count, then the walk starts
    expect(has(sent, "goto 12497")).toBe(true)
    advance(3)                                         -- arrived: WARES
    expect(has(sent, "wares")).toBe(true)
    advance(120)
    expect(#pausedAtBuy).toBe(12)
    for _, paused in ipairs(pausedAtBuy) do expect(paused).toBe(true) end
    local buys = {}
    for _, c in ipairs(sent) do if c:find("^buy ") then buys[#buys + 1] = c end end
    expect(buys[1]).toBe("buy 10 meats246417")
    expect(buys[2]).toBe("buy 5 steak208532")
    expect(#buys).toBe(12)
    expect(has(sent, "buy 50 flagon32771")).toBe(false)
    expect(count(sent, "get 5000 gold from pack409321")).toBe(6)
    expect(has(sent, "get " .. (TAPROOM_FOOD_GOLD - 30000) .. " gold from pack409321")).toBe(true)
    expect(has(sent, "put gold in pack409321")).toBe(false)   -- every coin taken was spent: nothing to put back
    expect(disk.restockGold).toBeNil()                          -- and no note is left
    expect(ataxiaTemp.restock).toBeNil()
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(#disk.buys).toBe(12)
    expect(disk.buys[1].item).toBe("a bowl of tender, sauteed meats of indist")
    expect(disk.buys[1].n).toBe(10)
    expect(disk.buys[1].gp).toBe(225)
    expect(has(echoes, "ended: done. Bought " .. TAPROOM_FOOD_UNITS .. " for " .. TAPROOM_FOOD_GOLD .. " gp")).toBe(true)
  end)

  it("never more than the cap", function()
    reset()
    ataxiaRestock_config("cap 1000")
    goFood()
    advance(200)
    local spent = 0
    for _, b in ipairs(disk.buys) do spent = spent + b.n * b.gp end
    expect(spent <= 1000).toBe(true)
    expect(spent).toBe(900)
    expect(count(sent, "buy ")).toBe(1)
    expect(has(sent, "get 900 gold from pack409321")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("a refusal (the BUY bought nothing) stops the run: the gold goes back, the safety is on", function()
    reset()
    answer.buys = false
    goFood()
    advance(200)
    expect(count(sent, "buy ")).toBe(1)
    expect(has(echoes, "ended: a refusal: BUY 10 meats246417 bought nothing")).toBe(true)
    expect(has(sent, "put gold in pack409321")).toBe(true)
    expect(has(echoes, "RESTOCK -- " .. TAPROOM_FOOD_GOLD .. " gold went back (You put " .. TAPROOM_FOOD_GOLD .. " gold sovereigns in a wyrmskin pack.)")).toBe(true)
    expect(disk.restockGold).toBeNil()                          -- the put was seen
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(ataxiaTemp.restock).toBeNil()
  end)

  it("a GET of gold that the game did not confirm stops the run before any BUY", function()
    reset()
    answer.gets = false
    goFood()
    advance(200)
    expect(count(sent, "buy ")).toBe(0)
    expect(has(echoes, "ended: a refusal: GET 5000 GOLD FROM pack409321")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("a fight (the attack signal) stops it: the gold goes back, the safety is on", function()
    reset()
    hooks.buy = function() fire("attacker class detected", "Kutcher", "Depthswalker") end
    goFood()
    advance(30)
    expect(pausedAtBuy[1]).toBe(true)
    expect(has(echoes, "ended: a fight: Kutcher attacked us")).toBe(true)
    expect(has(sent, "put gold in pack409321")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    local n = count(sent, "buy ")
    advance(100)
    expect(count(sent, "buy ")).toBe(n)
  end)

  it("a room change while it buys stops it", function()
    reset()
    hooks.buy = function() setRoom(GATES) end
    goFood()
    advance(30)
    expect(has(echoes, "ended: a room change: we left 12497 for 11400")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("a walk failure stops it, by the mapper's event or by the time limit; no gold moved", function()
    reset({ arrive = false })
    goFood()
    advance(3)
    fire("mmapper failed path")
    advance(1)
    expect(has(echoes, "ended: a walk failure: Taproom of the Worm and Grub (the mapper found no path)")).toBe(true)
    reset({ arrive = false })
    goFood()
    advance(200)
    expect(has(echoes, "ended: a walk failure: Taproom of the Worm and Grub (not there after 150 s)")).toBe(true)
    expect(count(sent, "get ")).toBe(0)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("an error inside the run ends it through the same door", function()
    reset()
    hooks.buy = function() ataxiaSupplies.data.buys = nil end   -- record() now fails on this buy's confirmation
    goFood()
    advance(100)
    expect(has(echoes, "ended: an error:")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(ataxiaTemp.restock).toBeNil()
  end)

  it("levi restock stop, and a reload of the script, end it too", function()
    reset()
    hooks.buy = function() ataxiaRestock_command("stop") end
    goFood()
    advance(30)
    expect(has(echoes, "ended: you stopped it")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(count(sent, "buy ")).toBe(1)
    reset()
    hooks.buy = function() dofile(RESTOCK) end
    goFood()
    advance(30)
    expect(has(echoes, "ended: this script was reloaded")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("GO is the maintainer's: another player gets the plan and nothing is bought", function()
    reset({ maintainer = false })
    goFood()
    advance(200)
    expect(has(echoes, "go refused: GO buys for the maintainer only for now")).toBe(true)
    expect(has(echoes, "RESTOCK (dry)")).toBe(true)
    expect(count(sent, "buy ")).toBe(0)
    expect(count(sent, "goto ")).toBe(0)
  end)
end)


describe("levi restock, the review of 2026-12-16", function()
  local function goFood()
    recordTaproom()
    ataxiaRestock_command("go food")
  end

  it("stop while the plan is being made: nothing starts", function()
    reset()
    goFood()
    ataxiaRestock_command("stop")
    expect(has(echoes, "stopped before it started")).toBe(true)
    advance(200)
    expect(has(echoes, "not started: it was stopped while the plan was made")).toBe(true)
    expect(count(sent, "goto ")).toBe(0)
    expect(count(sent, "get ")).toBe(0)
    expect(ataxiaTemp.restock).toBeNil()
    expect(ataxiaTemp.restockPending).toBeNil()
  end)

  it("the go guards are asked again right before the run starts", function()
    reset()
    goFood()
    ataxiaBasher.enabled = true                       -- autobash came on while the plan was made
    advance(200)
    expect(has(echoes, "RESTOCK -- not started: autobash is on.")).toBe(true)
    expect(count(sent, "goto ")).toBe(0)
  end)

  it("a BUY counts its own number: one grouped GMCP row of 10 is 10, and the next shop is not over-bought", function()
    reset()
    answer.grouped = true
    goFood()
    advance(200)
    expect(disk.buys[1].n).toBe(10)
    expect(has(echoes, "ended: done. Bought " .. TAPROOM_FOOD_UNITS .. " for " .. TAPROOM_FOOD_GOLD .. " gp")).toBe(true)
  end)

  it("a BUY seen only by its gold, or only by a late item row, counts its own number", function()
    reset()
    answer.adds = false                               -- no item row: the gold fell after our BUY
    goFood()
    advance(200)
    expect(disk.buys[1].n).toBe(10)
    expect(#disk.buys).toBe(12)
    reset()
    answer.gold = false                               -- no gold row: the items alone
    goFood()
    advance(200)
    expect(disk.buys[1].n).toBe(10)
    expect(#disk.buys).toBe(12)
  end)

  it("neither an item nor gold: a refusal, nothing counted", function()
    reset()
    answer.adds, answer.gold = false, false
    goFood()
    advance(200)
    expect(has(echoes, "ended: a refusal: BUY 10 meats246417 bought nothing")).toBe(true)
    expect(#(disk.buys or {})).toBe(0)
  end)

  it("starvation does not stop the run: the collapse line, then Health lost (raw)", function()
    reset()
    mnemObligateCarnivore, mnemFamine = false, false
    dofile(HORN)                                      -- the hunger lines (022), as in the package
    hooks.buy = function()
      row("You double over in pain as your stomach virtually collapses.")
      gmcp.Char.Vitals = { hp = "10000", maxhp = "10000" }; fire("gmcp.Char.Vitals")
      gmcp.Char.Vitals = { hp = "5267", maxhp = "10000" }; fire("gmcp.Char.Vitals")
      row("Health lost: 4733 (raw).")
    end
    goFood()
    advance(200)
    expect(has(echoes, "ended: done.")).toBe(true)
    expect(#disk.buys).toBe(12)
  end)

  it("the burst forgives a drop that a hunger line explains, also when GMCP came first", function()
    reset()
    mnemObligateCarnivore, mnemFamine = false, false
    dofile(HORN)                                      -- the hunger lines (022), as in the package
    hooks.buy = function()
      gmcp.Char.Vitals = { hp = "10000", maxhp = "10000" }; fire("gmcp.Char.Vitals")
      gmcp.Char.Vitals = { hp = "5267", maxhp = "10000" }; fire("gmcp.Char.Vitals")
      row("You double over in pain as your stomach virtually collapses.")
    end
    goFood()
    advance(200)
    expect(has(echoes, "ended: done.")).toBe(true)
  end)

  it("the cap check of each BUY: a run whose cap falls stops before the next BUY", function()
    reset()
    hooks.buy = function() ataxiaTemp.restock.cap = 1000 end
    goFood()
    advance(200)
    expect(count(sent, "buy ")).toBe(1)
    expect(has(echoes, "ended: the cap of 1000 gp is reached")).toBe(true)
  end)

  it("a put that the game does not confirm is said, with the command; the note waits for the next login", function()
    reset()
    answer.puts = false
    answer.buys = false
    goFood()
    advance(200)
    expect(has(echoes, "the gold was NOT seen going back into pack409321")).toBe(true)
    expect(has(echoes, "GOLD shows what is in your hand. To put it back: put gold in pack409321.")).toBe(true)
    expect(has(echoes, "put gold in pack409321.")).toBe(true)
    expect(disk.restockGold.taken).toBe(TAPROOM_FOOD_GOLD)
    echoes = {}
    fire("gmcp.Char.Name")
    expect(has(echoes, "took " .. TAPROOM_FOOD_GOLD .. " gold from pack409321 and no put-back was confirmed")).toBe(true)
    ataxiaRestock_config("goldok")
    expect(disk.restockGold).toBeNil()
  end)

  it("the gold note keeps each shop's amount, and a put line takes off only what it moved", function()
    reset()
    answer.buys = false
    answer.putAmount = 1000                           -- the PUT moved only 1000 of the gold taken
    goFood()
    advance(200)
    expect(has(echoes, "RESTOCK -- 1000 gold went back")).toBe(true)
    expect(disk.restockGold.shops["Taproom of the Worm and Grub"]).toBe(TAPROOM_FOOD_GOLD - 1000)
    expect(disk.restockGold.taken).toBe(TAPROOM_FOOD_GOLD - 1000)
    ataxiaRestock_config("goldok")
    expect(disk.restockGold).toBeNil()
  end)

  it("a disconnect ends the run and leaves the note; a death ends it too", function()
    reset()
    hooks.buy = function() fire("sysDisconnectionEvent") end
    goFood()
    advance(30)
    expect(has(echoes, "ended: a disconnect")).toBe(true)
    expect(has(sent, "put gold in pack409321")).toBe(false)
    expect(has(echoes, "goes back into")).toBe(false)
    expect(has(echoes, "NOT put back (no connection)")).toBe(true)
    expect(disk.restockGold ~= nil).toBe(true)
    -- told once a login: at the login, not again at the next GMCP name, again after a disconnect
    echoes = {}
    fire("gmcp.Char.Name")
    fire("gmcp.Char.Name")
    local told = 0
    for _, e in ipairs(echoes) do if e:find("no put-back was confirmed", 1, true) then told = told + 1 end end
    expect(told).toBe(1)
    fire("sysDisconnectionEvent")
    fire("gmcp.Char.Name")
    expect(has(echoes, "no put-back was confirmed")).toBe(true)
    reset()
    hooks.buy = slain
    goFood()
    advance(30)
    expect(has(echoes, "ended: we died")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
  end)

  it("a denizen's hit ends it: the game's damage line, or 15% of health in 10 s", function()
    reset()
    hooks.buy = function() row("Health lost: 2278 (psychic).") end
    goFood()
    advance(30)
    expect(has(echoes, "ended: a hit: Health lost: 2278 (psychic).")).toBe(true)
    reset()
    hooks.buy = function()
      gmcp.Char.Vitals = { hp = "10000", maxhp = "10000" }; fire("gmcp.Char.Vitals")
      gmcp.Char.Vitals = { hp = "8400", maxhp = "10000" }; fire("gmcp.Char.Vitals")
    end
    goFood()
    advance(30)
    expect(has(echoes, "ended: health fell 1600 of 10000 within 10 s")).toBe(true)
  end)

  it("gowade does not start while a restock runs, nor a restock while gowade runs", function()
    reset()
    local GOWADE = "src_new/scripts/levi_ataxia/levi/ataxia/mnemosyne/019_Go_Wade.lua"
    ataxia.vitals, ataxia.defences = { eq = true, bal = true }, {}
    ataxia.settings.defences = { current = "" }
    ataxiaGoWade = nil
    dofile(GOWADE)
    local started
    hooks.buy = function() ataxiaGoWade_start(); started = true end
    goFood()
    advance(30)
    expect(started).toBe(true)
    expect(has(echoes, "Go wade: not started: levi restock is running")).toBe(true)
    expect(ataxiaTemp.goWade).toBeNil()
    reset()
    ataxiaTemp.goWade = { stage = "check" }
    goFood()
    advance(30)
    expect(has(echoes, "go refused: gowade is running")).toBe(true)
  end)

  it("aconfig restock stores only what is set; <key> default removes it", function()
    reset()
    ataxiaRestock_config("cap 2000")
    expect(disk.restock.cap).toBe(2000)
    expect(disk.restock.food).toBeNil()
    ataxiaRestock_config("cap default")
    expect(disk.restock.cap).toBeNil()
    expect(ataxiaSupplies_restockSettings().cap).toBe(50000)
  end)

  it("a cure row is found by whole words only", function()
    reset()
    local rows = { { id = "nut1", desc = "a cashew nut", stock = 5, gp = 3 }, { id = "ash2", desc = "a sprig of ash", stock = 5, gp = 4 },
      { id = "tun3", desc = "a tuna steak with ash", stock = 5, gp = 2 } }
    local out = ataxiaRestock_cureRows(rows, "ash")
    expect(#out).toBe(2)
    expect(out[1].id).toBe("tun3")                       -- "tuna" is no tun
    expect(out[2].id).toBe("ash2")
  end)
end)

-- FLUIDS FROM THE SHOPS' TUNS (the maintainer, 2026-12-21). The game's lines are those of his restock by hand:
-- kb/raw/live/2026-12-21_tun-refills_gold_ir.txt; ELIXSUM is his of the same day, with the mending gone and its 28 vials empty.
describe("levi restock cures: fluids from the tuns", function()
  local EVIDENCE = "kb/raw/live/2026-12-21_tun-refills_gold_ir.txt"
  local ELIX = {
    "Elixir                         Sips            Vials          ",
    "-------------------------------------------------------------------------------",
    "nothing                        0               28",
    "an elixir of frost             2511            14",
    "an elixir of venom             3305            17",
    "an elixir of health            8924            45",
    "an elixir of mana              8398            42",
    "an elixir of speed             2639            13",
    "elixir of life enhancement     5               1",
    "elixir of the hunter           15              3",
    "an epidermal salve             6078            30",
    "a salve of mass                338             2",
    "a caloric salve                5855            30",
    "a salve of restoration         4891            24",
    "blood                          50              1",
    "an elixir of levitation        2321            12",
    "an elixir of immunity          2333            13",
    "-------------------------------------------------------------------------------",
  }
  -- IR's layout (test_supplies.lua holds a whole one); the numbers are this test's: no mending, health 400 short, venom 250 short.
  local IR = {
    "Glancing into your rift, you see:",
    "------------------------------------------------------------------------------",
    "Elixirs",
    "[ 4000] frost                  [ 7600] health                 [ 4000] immunity",
    "[ 4000] levitation             [ 8000] mana                   [ 4000] speed",
    "[ 3750] venom",
    "Salves",
    "[ 4000] caloric                [ 4000] epidermal              [ 4000] mass",
    "[ 4000] restoration",
    "------------------------------------------------------------------------------",
  }
  local FLUIDS = { "mending", "caloric", "health", "mana", "epidermal", "immunity", "restoration", "speed", "frost", "venom", "levitation" }
  local NAME = { mending = "a salve of mending", health = "an elixir of health", venom = "an elixir of venom", caloric = "a caloric salve" }
  local NO_TUN = "There are no tuns matching that description stocked in this shop."
  local ROOMS = { ["The Fourth Pillar"] = 501, ["Drake Gloom"] = 502, ["Merchant Emporium Mhaldor"] = 503 }

  local shops, empties, directories, refused, fills, tooFull
  local function setBal(v) gmcp.Char.Vitals = { bal = v }; fire("gmcp.Char.Vitals") end
  -- A shop's tuns: stock[shop][fluid] = { gp, refills }.
  local function directory(fluid)
    directories = directories + 1
    if gmcp.Char.Vitals.bal ~= "1" then refused = refused + 1; return row("You must regain balance first.") end
    local list = {}
    for shop, tuns in pairs(shops) do
      if tuns[fluid] and tuns[fluid][2] > 0 then list[#list + 1] = { shop = shop, gp = tuns[fluid][1] } end
    end
    table.sort(list, function(a, b) return a.gp > b.gp end)            -- not the cheapest first: our sort must do it
    row("Price          Item description                 Shop                            ")
    row(("-"):rep(80))
    for _, t in ipairs(list) do row(string.format("%-15s%-33s(%s)", t.gp .. "gp", "a copper-banded oak tun", t.shop)) end
    row(("-"):rep(80))
    row("Balance used: 2.9s.")
    setBal("0")
    tempTimer(2.9, function() setBal("1") end)
  end
  local function fillLine(into, fluid)
    if hooks.fill then local h = hooks.fill; if h(into, fluid) then return end end
    local here
    for shop, room in pairs(ROOMS) do if room == gmcp.Room.Info.num then here = shops[shop] end end
    if not here or next(here) == nil then
      row("Syntax:"); row("   FILL <container|RIFT> WITH <tun>"); return row("   FILL <container> WITH <fluid> FROM RIFT")
    end
    local tun = here[fluid]
    if not tun or tun[2] <= 0 then return row(NO_TUN) end
    if into == "rift" and tooFull[fluid] then return row("Your rift is too full.") end
    if into == "empty" and empties <= 0 then return row("What do you wish to fill?") end
    if hand < tun[1] then return row("(the test's game: no gold in the hand)") end
    tun[2] = tun[2] - 1
    hand = hand - tun[1]
    fills[#fills + 1] = into .. " " .. fluid .. " " .. tun[1]
    setGold(gold - tun[1])
    if into == "rift" then
      return row("You pay " .. tun[1] .. " gold sovereigns and fill your rift with 200 applications of " .. NAME[fluid]
        .. " from a copper-banded oak tun, bringing the total in your rift to 200.")
    end
    empties = empties - 1
    row("You carefully turn a small spigot on a copper-banded oak tun and fill a stygian vial with " .. NAME[fluid] .. ", paying "
      .. tun[1] .. " gold sovereigns.")
  end

  local function game()
    reset()
    answer.elixsum, answer.ir = ELIX, IR
    for _, f in ipairs(FLUIDS) do answer["directory " .. f] = function() directory(f) end end
    for _, f in ipairs(FLUIDS) do
      answer["fill rift with " .. f] = function() fillLine("rift", f) end
      answer["fill empty with " .. f] = function() fillLine("empty", f) end
    end
    shops = {
      ["The Fourth Pillar"] = { mending = { 90, 45 }, health = { 90, 50 } },     -- 45: it ran out there after 20 + 25 live
      ["Drake Gloom"] = { mending = { 130, 50 }, caloric = { 140, 50 }, venom = { 110, 50 } },
      ["Merchant Emporium Mhaldor"] = { mending = { 140, 50 }, health = { 160, 50 }, caloric = { 150, 50 } },
    }
    empties, directories, refused, fills, tooFull = 28, 0, 0, {}, {}
    gmcp.Char.Vitals = { bal = "1" }
    ataxia_artefactLevel = function(power) return power == "fluid_expansion" and 3 or 2 end
    mmp.searchRoomExact = function(name) return ROOMS[name] and { [ROOMS[name]] = name } or {} end
  end
  local function byName(list) local t = {}; for _, f in ipairs(list) do t[f.fluid] = f end; return t end
  local function counts(elix, rift)
    local R = ataxiaSupplies_reader()
    for _, l in ipairs(elix) do R.feed(l) end
    for _, l in ipairs(rift) do R.feed(l) end
    return R
  end
  local function purchases() local n = 0; for _, c in ipairs(sent) do if c:find("^fill ") then n = n + 1 end end; return n end
  local function sentLike(...)
    local out = {}
    for _, c in ipairs(sent) do for _, p in ipairs({ ... }) do if c:find("^" .. p) then out[#out + 1] = c; break end end end
    return out
  end

  it("the plan on his ELIXSUM: all 28 empty vials are mending, and the rift to its maximum in whole refills", function()
    game()
    local R = counts(ELIX, IR)
    local list, empty = ataxiaRestock_fluidPlan(R.elix, R.rift)
    local by = byName(list)
    expect(#list).toBe(11)
    expect(empty).toBe(28)
    expect(list[1].fluid).toBe("mending")
    expect(by.mending.vialN).toBe(28)
    expect(by.mending.riftN).toBe(20)          -- 0 of 4000 (the Phaestean Faucet)
    expect(by.health.riftN).toBe(2)            -- 7600 of 8000
    expect(by.venom.riftN).toBe(1)             -- 3750 of 4000: one whole refill, not two
    expect(by.caloric.riftN + by.caloric.vialN).toBe(0)
    expect(by.mana.riftN).toBe(0)
  end)

  it("each empty vial goes to the least covered fluid of that moment, the ones already given counted", function()
    game()
    local more = {}
    for i, l in ipairs(ELIX) do more[i] = l end
    more[3] = "nothing                        0               45"
    local R = counts(more, IR)
    local by = byName((ataxiaRestock_fluidPlan(R.elix, R.rift)))
    -- 41 vials of mending pass caloric's 5855 / 2500; then the two take turns
    expect(by.mending.vialN).toBe(43)
    expect(by.caloric.vialN).toBe(2)
  end)

  it("a cut answer plans nothing on the count that it lacks", function()
    game()
    local R = counts(ELIX, IR)
    local list, empty, why = ataxiaRestock_fluidPlan(R.elix, {}, { elix = false, rift = false })
    expect(empty).toBe(28)
    expect(why).toContain("ELIXSUM was cut")
    for _, f in ipairs(list) do expect(f.riftN + f.vialN).toBe(0) end
  end)

  it("DRY: the table, each price from our own DIRECTORY with the balance back, no FILL, no GET, no step", function()
    game()
    ataxiaRestock_command("dry cures")
    advance(40)
    expect(directories).toBe(3)                -- mending, venom, health: only what is to buy
    expect(refused).toBe(0)
    expect(purchases()).toBe(0)
    expect(count(sent, "get ") + count(sent, "goto ") + count(sent, "wares") + count(sent, "put ")).toBe(0)
    expect(ataxiaTemp.restock).toBeNil()
    expect(ataxiaTemp.restockPending).toBeNil()
    expect(has(echoes, "mending      0 (0)       0/4000      3500    20    28   90gp   130gp   4320gp  The Fourth Pillar")).toBe(true)
    expect(has(echoes, "caloric      30 (5855)   4000/4000   2500     0     0     --      --       --  --")).toBe(true)
    expect(has(echoes, "fluids: 51 refills, 4610 gp; we hold 4552783 gp in the hand and the containers.")).toBe(true)
    expect(has(echoes, "PRICE --")).toBe(false)
    expect(echoes[#echoes]).toBe("Nothing was bought. levi restock go cures buys it (only you type it).")
    for _, e in ipairs(echoes) do if e:find("mending", 1, true) then expect(#e < 130).toBe(true) end end
    expect(disk.prices.mending.shop).toBe("The Fourth Pillar")
  end)

  it("GO: his restock by hand -- the Pillar runs out after 45 mending, the other 3 at Drake Gloom, one stop per shop", function()
    game()
    ataxiaRestock_command("go cures")
    advance(120)
    local s = sentLike("directory ", "goto ", "get ", "fill ", "put ")
    local want = { "directory mending", "directory health", "directory venom", "goto 501", "get 4500 gold from pack409321" }
    for _ = 1, 20 do want[#want + 1] = "fill rift with mending" end
    for _ = 1, 26 do want[#want + 1] = "fill empty with mending" end                       -- the 26th: no tun matches
    for _, c in ipairs({ "fill rift with health", "fill rift with health", "put gold in pack409321", "goto 502",
      "get 500 gold from pack409321", "fill rift with venom", "fill empty with mending", "fill empty with mending", "fill empty with mending" }) do
      want[#want + 1] = c
    end
    expect(table.concat(s, "\n")).toBe(table.concat(want, "\n"))
    expect(#fills).toBe(51)
    expect(gold).toBe(HELD - (47 * 90 + 3 * 130 + 110))
    expect(hand).toBe(0)
    expect(has(echoes, "The Fourth Pillar has no mending left: the rest at Drake Gloom (130gp).")).toBe(true)
    expect(has(echoes, "ended: done. Bought 51 for 4730 gp")).toBe(true)
    expect(has(echoes, "mending: 20 refills into the rift, 28 vials, 4440 gp.")).toBe(true)
    expect(has(echoes, "still short")).toBe(false)
    expect(disk.restockGold).toBeNil()
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(next(trigs)).toBeNil()
    -- `buys`: one row for each fluid, target and stop
    local rowsOut = {}
    for _, b in ipairs(disk.buys) do rowsOut[#rowsOut + 1] = b.shop .. " " .. b.item .. " " .. b.id .. " " .. b.n .. "x" .. b.gp end
    expect(table.concat(rowsOut, "; ")).toBe("The Fourth Pillar mending rift 20x90; The Fourth Pillar mending empty 25x90; "
      .. "The Fourth Pillar health rift 2x90; Drake Gloom venom rift 1x110; Drake Gloom mending empty 3x130")
  end)

  it("the answers, on the game's own lines of 2026-12-21", function()
    game()
    local seen = {}
    local f = assert(io.open(EVIDENCE, "r"))
    for l in f:lines() do
      l = l:gsub("\r", ""):gsub("%s+%[.*%]$", "")                      -- the reader's own remark in brackets
      local a = ataxiaRestock_fillAnswer(l)
      if a then
        local k = a.what .. " " .. (a.into or "-") .. (a.gp and (" " .. a.gp) or "")
        seen[k] = (seen[k] or 0) + 1
      end
    end
    f:close()
    expect(seen["filled rift 90"]).toBe(3)
    expect(seen["filled rift 110"]).toBe(1)
    expect(seen["filled empty 90"]).toBe(2)
    expect(seen["filled empty 130"]).toBe(1)
    expect(seen["full rift"]).toBe(2)
    expect(seen["noempty empty"]).toBe(1)
    expect(seen["sold -"]).toBe(2)                                       -- no tun matches; the FILL syntax
    -- a cut row is a fill, and says that the rest is to come
    local a = ataxiaRestock_fillAnswer("You carefully turn a small spigot on a copper-banded oak tun and fill a glazed runic vial with a")
    expect(a.what).toBe("filled")
    expect(a.cut).toBe(true)
    expect(a.gp).toBeNil()
    expect(ataxiaRestock_fillAnswer("Bob says, \"Your rift is too full.\"")).toBeNil()
  end)

  it("the rift is full before we thought: that part is done, no error, and the vials go on", function()
    game()
    tooFull.mending = true
    ataxiaRestock_command("go cures")
    advance(120)
    expect(count(sent, "fill rift with mending")).toBe(1)
    expect(#fills).toBe(31)
    expect(has(echoes, "ended: done.")).toBe(true)
    expect(has(echoes, "still short")).toBe(false)
    expect(hand).toBe(0)                                                  -- what the rift did not take went back
  end)

  it("no empty vial left: the vials are done, for every fluid", function()
    game()
    empties = 2
    ataxiaRestock_command("go cures")
    advance(120)
    expect(count(sent, "fill empty with mending")).toBe(3)
    expect(has(sent, "goto 502")).toBe(true)                              -- venom's rift is still bought
    expect(#fills).toBe(20 + 2 + 2 + 1)
    expect(has(echoes, "still short")).toBe(false)
  end)

  it("no empty vial left: another fluid's vials are not tried, and no walk is made for them", function()
    game()
    answer.elixsum = {}
    for i, l in ipairs(ELIX) do answer.elixsum[i] = l end
    answer.elixsum[3] = "nothing                        0               45"   -- 43 for mending, 2 for caloric
    shops["The Fourth Pillar"].mending[2], empties = 100, 42
    shops["Drake Gloom"].venom, shops["Merchant Emporium Mhaldor"] = nil, {}
    ataxiaRestock_command("go cures")
    advance(120)
    expect(count(sent, "fill empty with mending")).toBe(43)
    expect(count(sent, "fill empty with caloric")).toBe(0)
    expect(has(sent, "goto 502")).toBe(false)
    expect(has(echoes, "ended: done.")).toBe(true)
    expect(has(echoes, "still short: caloric")).toBe(false)
    -- with venom to buy there, the walk is made and the caloric vials are still not tried
    game()
    answer.elixsum = { ELIX[1], ELIX[2], "nothing                        0               45", unpack(ELIX, 4) }
    shops["The Fourth Pillar"].mending[2], empties = 100, 42
    ataxiaRestock_command("go cures")
    advance(120)
    expect(count(sent, "fill rift with venom")).toBe(1)
    expect(count(sent, "fill empty with caloric")).toBe(0)
  end)

  it("a shop with no tun at all (the FILL syntax) sends us to the next one; sold out everywhere is said", function()
    game()
    hooks.fill = function(into, fluid)
      if gmcp.Room.Info.num == 501 then shops["The Fourth Pillar"] = {} end
      if fluid == "mending" and gmcp.Room.Info.num ~= 501 then row(NO_TUN); return true end
    end
    ataxiaRestock_command("go cures")
    advance(200)
    local walks = sentLike("goto ")
    expect(table.concat(walks, " ")).toBe("goto 501 goto 502 goto 503")   -- mending: 90, 130, 140gp
    expect(has(echoes, "still short: mending, 20 refills of the rift and 28 vials (sold out in every shop here that we can walk to)")).toBe(true)
    expect(has(echoes, "ended: done. Bought 3 for 430 gp")).toBe(true)    -- venom 110, health 2 x 160
    expect(hand).toBe(0)
  end)

  it("never more than the cap; what is missing is said", function()
    game()
    ataxiaRestock_config("cap 1000")
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "4610 gp (more than the cap: the run stops at the cap)")).toBe(true)
    expect(has(sent, "get 990 gold from pack409321")).toBe(true)
    expect(#fills).toBe(11)
    expect(has(echoes, "ended: the cap of 1000 gp is reached. Bought 11 for 990 gp")).toBe(true)
    expect(has(echoes, "still short: mending, 9 refills of the rift and 28 vials (the run ended: the cap of 1000 gp is reached)")).toBe(true)
    expect(hand).toBe(0)
  end)

  it("too little gold: refused before the first step; the containers count, the bank does not", function()
    game()
    setGold(4609)
    ataxiaRestock_command("go cures")
    advance(60)
    expect(has(echoes, "not started: it costs 4610 gp and we hold 4609 gp in the hand and the containers")).toBe(true)
    expect(count(sent, "goto ") + count(sent, "get ")).toBe(0)
    expect(ataxiaTemp.restock).toBeNil()
    game()
    setGold(4610)                              -- enough for the plan
    ataxiaRestock_command("go cures")
    advance(20)
    expect(has(sent, "goto 501")).toBe(true)
  end)

  it("stop in the middle: the fills end, the gold goes back, the rest is said", function()
    game()
    local n = 0
    -- the stop is typed while the fifth fill is on its way: the game still fills, and takes its 90 gold
    hooks.fill = function() n = n + 1; if n == 5 then ataxiaRestock_command("stop") end end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(purchases()).toBe(5)
    expect(#fills).toBe(5)
    expect(has(echoes, "stopping: waiting for the game's answer to the last command")).toBe(true)
    expect(has(echoes, "ended: you stopped it. Bought 5 for 450 gp")).toBe(true)
    expect(has(echoes, "4050 gold went back")).toBe(true)
    expect(hand).toBe(0)
    expect(disk.restockGold).toBeNil()
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    expect(has(echoes, "still short: mending, 15 refills of the rift and 28 vials (the run ended: you stopped it)")).toBe(true)
    expect(next(trigs)).toBeNil()
  end)

  it("stop with no answer to the open fill: it waits 5 s, not longer; a second stop does not wait", function()
    for _, twice in ipairs({ false, true }) do
      game()
      hooks.fill = function() ataxiaRestock_command("stop"); if twice then ataxiaRestock_command("stop") end; return true end
      ataxiaRestock_command("go cures")
      while purchases() < 1 do advance(0.1) end
      advance(0.3)
      expect(has(echoes, "ended: you stopped it")).toBe(twice)
      advance(6)
      expect(has(echoes, "ended: you stopped it. Bought 0 for 0 gp")).toBe(true)
      expect(purchases()).toBe(1)
      expect(hand).toBe(0)
      expect(disk.restockGold).toBeNil()
    end
  end)

  it("stop while the GET is on its way: the gold that comes goes back", function()
    game()
    local get = send
    send = function(cmd) get(cmd); if cmd:find("^get ") then ataxiaRestock_command("stop") end end
    ataxiaRestock_command("go cures")
    advance(60)
    send = get
    expect(purchases()).toBe(0)
    expect(has(echoes, "4500 gold went back")).toBe(true)
    expect(hand).toBe(0)
    expect(disk.restockGold).toBeNil()
  end)

  it("a fight ends it at once: the fill, or the GET, that was on its way leaves no false note", function()
    game()
    local n = 0
    hooks.fill = function() n = n + 1; if n == 5 then fire("attacker class detected", "Kutcher", "Depthswalker") end end
    ataxiaRestock_command("go cures")
    advance(60)
    expect(has(echoes, "ended: a fight: Kutcher attacked us. Bought 4 for 360 gp")).toBe(true)
    expect(has(echoes, "one more refill came through for 90 gold")).toBe(true)
    expect(hand).toBe(0)
    expect(disk.restockGold).toBeNil()
    game()
    local get = send
    send = function(cmd) get(cmd); if cmd:find("^get ") then fire("attacker class detected", "Kutcher", "Depthswalker") end end
    ataxiaRestock_command("go cures")
    advance(60)
    send = get
    expect(count(sent, "put gold in pack409321")).toBe(1)
    expect(hand).toBe(0)
    expect(disk.restockGold).toBeNil()
    game()                                     -- the same, and the PUT is refused: the note holds the gold that came
    answer.puts = false
    send = function(cmd) get(cmd); if cmd:find("^get ") then fire("attacker class detected", "Kutcher", "Depthswalker") end end
    ataxiaRestock_command("go cures")
    advance(60)
    send = get
    expect(hand).toBe(4500)
    expect(disk.restockGold.taken).toBe(4500)
  end)

  -- The review of 2026-12-21.
  it("no DIRECTORY in the tower, on autobash or in gowade, neither at the start nor later", function()
    for i, on in ipairs({ function() ataxiaBasher.inMnemosyne = true end, function() ataxiaBasher.enabled = true end,
      function() ataxiaTemp.goWade = {} end }) do
      local why = ({ "you are in the Mnemosyne", "autobash is on", "gowade is running" })[i]
      for _, mode in ipairs({ "dry", "go" }) do
        game(); on()
        ataxiaRestock_command(mode .. " cures")
        advance(60)
        expect(count(sent, "directory ")).toBe(0)
        expect(has(echoes, "not bought: mending (not asked: " .. why .. ").")).toBe(true)
        expect(ataxiaTemp.restockPending).toBeNil()
      end
      game()
      ataxiaRestock_command("dry cures")
      advance(1)
      expect(count(sent, "directory ")).toBe(1)
      on()
      advance(60)
      expect(count(sent, "directory ")).toBe(1)
      expect(has(echoes, "not bought: venom (not asked: " .. why .. ").")).toBe(true)
      expect(has(echoes, "4320gp  ")).toBe(true)                         -- what was read before is shown
    end
  end)

  it("a fight that is on already: nothing is asked, and GO is refused (the class event comes only once a fight)", function()
    game()
    ataxiaFightState = { attackers = function() return { "Kutcher" } end }
    ataxiaRestock_command("go cures")
    advance(60)
    ataxiaFightState = nil
    expect(has(echoes, "go refused: Kutcher fights us")).toBe(true)
    expect(count(sent, "directory ")).toBe(0)
  end)

  it("a fight, a hit, a death or a disconnect while the plan is made ends the plan: no GO, and it is said", function()
    local cases = {
      { function() fire("attacker class detected", "Kutcher", "Depthswalker") end, "a fight: Kutcher attacked us" },
      { function() row("Health lost: 2278 (psychic).") end, "a hit: Health lost: 2278 (psychic)." },
      { slain, "we died" },
      { function() fire("sysDisconnectionEvent") end, "a disconnect" },
    }
    for _, mode in ipairs({ "go", "dry" }) do
      for _, c in ipairs(cases) do
        game()
        ataxiaRestock_command(mode .. " cures")
        advance(1)
        c[1]()
        expect(ataxiaTemp.restockPending).toBeNil()
        advance(120)
        expect(has(echoes, "RESTOCK -- the plan is given up: " .. c[2])).toBe(true)
        expect(count(sent, "directory ")).toBe(1)
        expect(count(sent, "goto ") + count(sent, "get ")).toBe(0)
        expect(has(echoes, "it was stopped while the plan was made")).toBe(false)
        expect(next(trigs)).toBeNil()
      end
    end
    -- the guards of a plan that is done are gone: a later fight says nothing
    game()
    ataxiaRestock_command("dry cures")
    advance(40)
    fire("attacker class detected", "Kutcher", "Depthswalker")
    expect(has(echoes, "the plan is given up")).toBe(false)
  end)

  it("a price above the listing by more than 25% ends the run after that one fill", function()
    game()
    hooks.fill = function(_, fluid)
      if fluid == "mending" and gmcp.Room.Info.num == 501 then shops["The Fourth Pillar"].mending[1] = 2000 end
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(#fills).toBe(1)
    expect(has(echoes, "ended: The Fourth Pillar took 2000 gp for a refill of mending, listed at 90 gp. Bought 1 for 2000 gp")).toBe(true)
    expect(hand).toBe(0)
    game()                                     -- 112 is within 25% of 90; 113 is not
    hooks.fill = function(_, fluid)
      if fluid == "mending" and gmcp.Room.Info.num == 501 then shops["The Fourth Pillar"].mending[1] = 112 end
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "ended: done.")).toBe(true)
  end)

  it("sold out, and the next shop asks more than twice the cheapest listing: not bought, said with its price", function()
    game()
    shops["Drake Gloom"].mending, shops["Merchant Emporium Mhaldor"].mending = { 181, 50 }, nil
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "20    28   90gp   181gp!  4320gp  The Fourth Pillar")).toBe(true)
    expect(has(echoes, "ended: done. Bought 48 for 4340 gp")).toBe(true)
    expect(has(echoes, "still short: mending, 0 refills of the rift and 3 vials (Drake Gloom asks 181 gp, more than twice the cheapest listing of 90 gp: 543 gp for the rest)")).toBe(true)
    game()
    shops["Drake Gloom"].mending = { 180, 50 }                             -- twice is still bought
    shops["Merchant Emporium Mhaldor"].mending = nil
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "   90gp   180gp   4320gp")).toBe(true)
    expect(has(echoes, "ended: done. Bought 51")).toBe(true)
    -- the cheapest has no walk, and the first that we can walk to is too dear
    game()
    shops["Cheap Cellar"] = { mending = { 40, 50 } }
    ataxiaRestock_command("dry cures")
    advance(40)
    expect(has(echoes, "not bought: mending (The Fourth Pillar asks 90 gp, more than twice the cheapest listing of 40 gp: 4320 gp for the rest).")).toBe(true)
  end)

  it("a walk that fails goes on with the other shops; the fluid tries its next shop", function()
    game()
    local go = mmp.gotoRoom
    mmp.gotoRoom = function(n) if n == 501 then sent[#sent + 1] = "goto 501"; fire("mmapper failed path") else go(n) end end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(table.concat(sentLike("goto "), " ")).toBe("goto 501 goto 502 goto 503")
    expect(count(sent, "fill rift with mending")).toBe(20)
    expect(count(sent, "fill rift with health")).toBe(2)
    expect(has(echoes, "The Fourth Pillar cannot be reached: the rest at Drake Gloom (130gp).")).toBe(true)
    expect(has(echoes, "ended: a walk failure: The Fourth Pillar (the mapper found no path); the rest is done. Bought 51")).toBe(true)
    expect(hand).toBe(0)
    -- the clock and the wrong room can be the player's own doing: they end the run
    game()
    go = mmp.gotoRoom
    mmp.gotoRoom = function(n) if n == 501 then sent[#sent + 1] = "goto 501" else go(n) end end
    ataxiaRestock_command("go cures")
    advance(400)
    expect(has(echoes, "ended: a walk failure: The Fourth Pillar (not there after 150 s). Bought 0")).toBe(true)
    expect(count(sent, "goto ")).toBe(1)
    game()
    go = mmp.gotoRoom
    mmp.gotoRoom = function(n)
      if n ~= 501 then return go(n) end
      sent[#sent + 1] = "goto 501"
      tempTimer(1, function() setRoom(777); fire("mmapper arrived") end)
    end
    ataxiaRestock_command("go cures")
    advance(300)
    expect(has(echoes, "ended: the walk ended in room 777, not at The Fourth Pillar (room 501). Bought 0")).toBe(true)
    expect(count(sent, "goto ")).toBe(1)
  end)

  it("DIRECTORY gives no answer in 5 s: the other fluids are not asked, so late rows price nothing", function()
    game()
    answer["directory mending"] = function() tempTimer(7, function() directory("mending") end) end
    ataxiaRestock_command("dry cures")
    advance(60)
    expect(count(sent, "directory ")).toBe(1)
    expect(has(echoes, "not bought: health (not asked: the game gave no whole answer to DIRECTORY MENDING).")).toBe(true)
    expect(disk == nil or disk.prices.health == nil).toBe(true)
    -- "Nothing matching" is an answer: the others are asked
    game()
    answer["directory mending"] = { "Syntax: DIRECTORY <search>", "Nothing matching 'mending' was found." }
    ataxiaRestock_command("dry cures")
    advance(60)
    expect(count(sent, "directory ")).toBe(3)
    expect(has(echoes, "not bought: mending (no shop here has a tun of it; DIRECTORY lists the city you stand in).")).toBe(true)
  end)

  it("a fill line that is cut into two rows: the price and the fluid are read from both", function()
    game()
    hooks.fill = function(into, fluid)
      if into == "empty" then
        empties = empties - 1; hand = hand - 90
        row("You carefully turn a small spigot on a copper-banded oak tun and fill a stygian vial with")
        row("an elixir of venom, paying 90 gold sovereigns.")
        return true
      end
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(count(sent, "fill empty with mending")).toBe(1)
    expect(has(echoes, "ended: the tun gave another fluid than mending")).toBe(true)
    game()
    hooks.fill = function(into, fluid)
      if into == "empty" and fluid == "mending" and gmcp.Room.Info.num == 501 then
        if empties == 0 then return end
        empties = empties - 1; hand = hand - 95; setGold(gold - 95)
        row("You carefully turn a small spigot on a copper-banded oak tun and fill a stygian vial with")
        row("a salve of mending, paying 95 gold sovereigns.")
        return true
      end
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "ended: done. Bought 51 for " .. (20 * 90 + 28 * 95 + 180 + 110) .. " gp")).toBe(true)
    expect(hand).toBe(0)
  end)

  it("after a fill of the rift GMCP's rift list is asked anew", function()
    game()
    ataxiaRestock_command("go cures")
    advance(120)
    expect(sent[#sent]).toBe("GMCP IRE.Rift.Request")
    game()
    ataxiaRestock_command("dry cures")
    advance(60)
    expect(has(sent, "GMCP IRE.Rift.Request")).toBe(false)
  end)

  it("an answer that we do not know, or none, ends the run after 5 s and the gold goes back", function()
    game()
    hooks.fill = function() row("You have better things to do."); return true end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(purchases()).toBe(1)
    expect(has(echoes, "ended: a refusal: FILL RIFT WITH MENDING (the game said: You have better things to do.)")).toBe(true)
    expect(has(sent, "GMCP IRE.Rift.Request")).toBe(false)                -- nothing went into the rift
    expect(hand).toBe(0)
  end)

  it("a tun that gives another fluid ends the run: the word names the tun is INFERRED", function()
    game()
    hooks.fill = function()
      row("You pay 90 gold sovereigns and fill your rift with 200 sips of an elixir of venom from a copper-banded oak tun, bringing the total in your rift to 4000.")
      return true
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(purchases()).toBe(1)
    expect(has(echoes, "ended: the tun gave another fluid than mending")).toBe(true)
  end)

  it("the shop asks another price than its listing: the line's price counts, and more gold is taken", function()
    game()
    hooks.fill = function(into, fluid)
      if fluid == "mending" and gmcp.Room.Info.num == 501 then shops["The Fourth Pillar"].mending[1] = 100 end
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "ended: done. Bought 51 for " .. (45 * 100 + 2 * 90 + 3 * 130 + 110) .. " gp")).toBe(true)
    expect(count(sent, "get ")).toBe(3)
    expect(hand).toBe(0)
  end)

  it("the gold comes in lots of at most 50000; a line for another fill than ours is not our answer", function()
    game()
    shops["The Fourth Pillar"].mending = { 1500, 100 }
    shops["Drake Gloom"].mending, shops["Merchant Emporium Mhaldor"].mending = nil, nil
    ataxiaRestock_config("cap 100000")
    local n = 0
    hooks.fill = function(into)
      if into == "empty" and n == 0 then n = 1; row("Your rift is too full.") end   -- the player's own FILL RIFT
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(sentLike("get ")[1]).toBe("get 50000 gold from pack409321")
    expect(sentLike("get ")[2]).toBe("get " .. (48 * 1500 + 180 - 50000) .. " gold from pack409321")
    expect(count(sent, "fill empty with mending")).toBe(28)
    expect(has(echoes, "ended: done. Bought 51 for " .. (48 * 1500 + 180 + 110) .. " gp")).toBe(true)
  end)

  it("GO in the shop itself: the first GET waits for the balance that the last DIRECTORY used", function()
    game()
    setRoom(501)
    ataxiaRestock_command("go cures")
    while directories < 3 do advance(0.5) end
    advance(2)
    expect(gmcp.Char.Vitals.bal).toBe("0")
    expect(count(sent, "get ")).toBe(0)
    advance(60)
    expect(has(sent, "goto 501")).toBe(false)
    expect(has(echoes, "ended: done. Bought 51")).toBe(true)
  end)

  it("DIRECTORY finds nothing here: said, nothing is bought, and the other fluids go on", function()
    game()
    for _, t in pairs(shops) do t.mending = nil end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "not bought: mending (no shop here has a tun of it; DIRECTORY lists the city you stand in).")).toBe(true)
    expect(count(sent, "fill rift with mending") + count(sent, "fill empty with mending")).toBe(0)
    expect(#fills).toBe(3)
    expect(has(echoes, "still short: mending, 20 refills of the rift and 28 vials (no shop here has a tun of it")).toBe(true)
  end)

  it("no balance: the ask waits; refused once, it is asked again; never back, the rest is not asked", function()
    game()
    setBal("0")
    tempTimer(4, function() setBal("1") end)
    ataxiaRestock_command("dry cures")
    advance(3)
    expect(directories).toBe(0)
    advance(40)
    expect(directories).toBe(3)
    expect(refused).toBe(0)
    game()
    answer["directory mending"] = function()
      answer["directory mending"] = function() directory("mending") end
      row("You must regain balance first.")
    end
    ataxiaRestock_command("dry cures")
    advance(40)
    expect(count(sent, "directory mending")).toBe(2)
    expect(has(echoes, "4320gp  The Fourth Pillar")).toBe(true)
    game()
    setBal("0")
    ataxiaRestock_command("dry cures")
    advance(40)
    expect(directories).toBe(0)
    expect(has(echoes, "not bought: mending (not asked: no balance in 10 s).")).toBe(true)
  end)

  it("stop while the shops are asked, also in DRY: no further DIRECTORY and no plan", function()
    game()
    ataxiaRestock_command("dry cures")
    advance(2)
    expect(directories).toBe(1)
    ataxiaRestock_command("dry cures")
    expect(has(echoes, "a run is going on")).toBe(true)
    ataxiaRestock_command("stop")
    advance(40)
    expect(directories).toBe(1)
    expect(has(echoes, "fluids:")).toBe(false)
  end)

  it("a long listing is paged for our own ask only", function()
    game()
    answer["directory mending"] = { "Price          Item description                 Shop", ("-"):rep(80),
      "[Type MORE if you wish to continue reading. (40% shown)]" }
    answer.MORE = { "90gp           a copper-banded oak tun          (The Fourth Pillar)", ("-"):rep(80) }
    local got
    ataxiaSupplies_directory("mending", function(t) got = t end)
    advance(2)
    expect(count(sent, "MORE")).toBe(1)
    expect(got[1].shop).toBe("The Fourth Pillar")
    fire("sysDataSendRequest", "directory mending")                        -- the player's own
    rows(answer["directory mending"])
    expect(count(sent, "MORE")).toBe(1)
    rows(answer.MORE)
    expect(has(echoes, "PRICE -- mending: 90gp per 200 sips at The Fourth Pillar")).toBe(true)
  end)

  -- The second review of 2026-12-21.
  local PUT = "put gold in pack409321"
  local function ended() local n = 0; for _, e in ipairs(echoes) do if e:find("RESTOCK -- ended:", 1, true) then n = n + 1 end end; return n end
  local function onSend(prefix, fn)          -- `fn` once, right after the first command that starts with `prefix`
    local real, done = send, false
    send = function(cmd) real(cmd); if not done and cmd:sub(1, #prefix) == prefix then done = true; fn(cmd) end end
    return function() send = real end
  end
  local function goFood() reset(); recordTaproom() end
  local function slowPut(sec)                -- the game's PUT line comes `sec` later, and moves what is in the hand then
    answer[PUT] = function() tempTimer(sec, function()
      if hand > 0 then local g = hand; hand = 0; row("You put " .. g .. " gold sovereigns in a wyrmskin pack.") end
    end) end
  end

  it("a fight with no class event, or autobash, in the middle of a run ends it before the next step", function()
    local ways = {
      { function() ataxiaFightState = { attackers = function() return { "Kutcher" } end } end, "Kutcher fights us" },
      { function() ataxiaBasher.enabled = true end, "autobash is on" },
    }
    for _, w in ipairs(ways) do
      game()                                 -- a FILL
      local n = 0
      hooks.fill = function() n = n + 1; if n == 5 then w[1]() end end
      ataxiaRestock_command("go cures")
      advance(120)
      expect(purchases()).toBe(5)
      expect(has(echoes, "ended: " .. w[2] .. ". Bought 5 for 450 gp")).toBe(true)
      expect(has(echoes, "4050 gold went back")).toBe(true)
      expect(ended()).toBe(1)
      expect(hand).toBe(0)
      expect(disk.restockGold).toBeNil()
      expect(ataxiaTemp.goldSafetyPaused).toBeNil()
      ataxiaFightState = nil
      game()                                 -- a walk: the first shop is done, its gold is on its way back
      shops["The Fourth Pillar"].mending = { 90, 45 }
      local undo = onSend(PUT, w[1])
      ataxiaRestock_command("go cures")
      advance(120)
      undo()
      expect(count(sent, "goto ")).toBe(1)
      expect(ended()).toBe(1)
      expect(hand).toBe(0)
      expect(disk.restockGold).toBeNil()
      ataxiaFightState = nil
      goFood()                               -- a GET
      undo = onSend("wares", w[1])
      ataxiaRestock_command("go food")
      advance(60)
      undo()
      expect(count(sent, "get ")).toBe(0)
      expect(has(echoes, "ended: " .. w[2])).toBe(true)
      ataxiaFightState = nil
      goFood()                               -- a BUY
      hooks.buy = w[1]
      ataxiaRestock_command("go food")
      advance(60)
      expect(count(sent, "buy ")).toBe(1)
      expect(has(echoes, "ended: " .. w[2] .. ". Bought 10 for 2250 gp")).toBe(true)
      expect(hand).toBe(0)
      expect(disk.restockGold).toBeNil()
      ataxiaFightState = nil
    end
  end)

  -- The mapper as mudlet_mapper/003 has it: STOP empties the path and raises "mmapper stopped".
  local function mapper()
    mmp.stops = 0
    mmp.stop = function() mmp.stops = mmp.stops + 1; mmp.speedWalkPath, mmp.autowalking = {}, false; fire("mmapper stopped") end
    mmp.gotoRoom = function(n)
      sent[#sent + 1] = "goto " .. n
      local path = { n }
      mmp.speedWalkPath, mmp.autowalking = path, true
      tempTimer(4, function()
        if mmp.speedWalkPath == path then setRoom(n); mmp.autowalking = false; fire("mmapper arrived") end
      end)
    end
  end
  local function untilSent(prefix) for _ = 1, 600 do if count(sent, prefix) > 0 then return end; advance(0.1) end error("never sent: " .. prefix) end
  local function walking() untilSent("goto "); advance(1) end

  it("mstop, or the player's own goto, ends the run: no walk to the next shop", function()
    game(); mapper()
    ataxiaRestock_command("go cures")
    walking()
    mmp.stop()
    advance(400)
    expect(count(sent, "goto ")).toBe(1)
    expect(count(sent, "get ")).toBe(0)
    expect(has(echoes, "ended: the walk was stopped.")).toBe(true)
    expect(ended()).toBe(1)
    expect(mmp.stops).toBe(1)
    game(); mapper()                         -- the player's own goto: it arrives, and the run stays out of it
    ataxiaRestock_command("go cures")
    walking()
    mmp.gotoRoom(777)
    advance(400)
    expect(table.concat(sentLike("goto "), " ")).toBe("goto 501 goto 777")
    expect(gmcp.Room.Info.num).toBe(777)
    expect(has(echoes, "ended: the walk ended in room 777, not at The Fourth Pillar (room 501).")).toBe(true)
    expect(mmp.stops).toBe(0)
    game(); mapper()                         -- a fight while the player's own goto goes on: that walk is not stopped
    ataxiaRestock_command("go cures")
    walking()
    mmp.gotoRoom(777)
    fire("attacker class detected", "Kutcher", "Depthswalker")
    advance(10)
    expect(mmp.stops).toBe(0)
    expect(gmcp.Room.Info.num).toBe(777)
  end)

  it("our own stop of the walk is no second ending; the mapper's stop and new path to the same shop is no stop", function()
    game(); mapper()
    ataxiaRestock_command("go cures")
    walking()
    ataxiaRestock_command("stop")
    advance(10)
    expect(mmp.stops).toBe(1)
    expect(ended()).toBe(1)
    expect(has(echoes, "ended: you stopped it")).toBe(true)
    game(); mapper()                         -- trigger 013, no wormhole
    ataxiaRestock_command("go cures")
    walking()
    mmp.stop(); mmp.gotoRoom(501)
    advance(200)
    expect(has(echoes, "ended: done. Bought 51")).toBe(true)
    game(); mapper()                         -- no path while a walk is on: we stop the mapper, and go to the next shop
    local go = mmp.gotoRoom
    mmp.gotoRoom = function(n) go(n); if n == 501 then mmp.speedWalkPath = {}; fire("mmapper failed path") end end
    ataxiaRestock_command("go cures")
    advance(200)
    expect(mmp.stops).toBe(1)
    expect(has(echoes, "(the mapper found no path); the rest is done. Bought 51")).toBe(true)
  end)

  it("a disconnect with a GET on its way: the note has the lot, and the login says it", function()
    game()
    local undo = onSend("get ", function() fire("sysDisconnectionEvent") end)
    answer.gets = false
    ataxiaRestock_command("go cures")
    advance(60)
    undo()
    expect(has(sent, PUT)).toBe(false)
    expect(has(echoes, "GET 4500 GOLD had no answer yet: 4500 gp may be in your hand.")).toBe(true)
    expect(disk.restockGold.taken).toBe(0)
    echoes = {}
    fire("gmcp.Char.Name")
    expect(has(echoes, "was cut off. GET 4500 GOLD had no answer yet: 4500 gp may be in your hand. Check your gold")).toBe(true)
    ataxiaRestock_config("goldok")
    expect(disk.restockGold).toBeNil()
    -- a fight ended the run, and the connection went before the answer to the GET
    game()
    undo = onSend("get ", function() fire("attacker class detected", "Kutcher", "Depthswalker"); fire("sysDisconnectionEvent") end)
    answer.gets = false
    ataxiaRestock_command("go cures")
    advance(60)
    undo()
    expect(disk.restockGold.also).toContain("4500 gp may be in your hand")
    expect(next(trigs)).toBeNil()
  end)

  it("a BUY on its way when a fight ends the run: the note is right, the purchase is on record, and it is said", function()
    for _, way in ipairs({ "both", "adds", "gold" }) do
      goFood(); slowPut(0.3)
      if way ~= "both" then answer[way] = false end       -- the gold alone, or the item alone, shows it
      hooks.buy = function() fire("attacker class detected", "Kutcher", "Depthswalker") end
      ataxiaRestock_command("go food")
      advance(60)
      expect(has(echoes, "ended: a fight: Kutcher attacked us")).toBe(true)
      expect(has(echoes, "BUY 10 meats246417 had no answer yet: 2250 gp may be spent.")).toBe(true)
      expect(has(echoes, "one more buy came through for 2250 gold (10 x a bowl of tender, sauteed meats of indist)")).toBe(true)
      expect(disk.restockGold).toBeNil()
      expect(#disk.buys).toBe(1)
      expect(disk.buys[1].n).toBe(10)
      expect(disk.buys[1].kind).toBe("food")
      expect(hand).toBe(0)
      expect(next(trigs)).toBeNil()
      for _, h in pairs(handlers) do expect(h.ev == "gmcp.Char.Items.Add").toBe(false) end
    end
    goFood(); slowPut(0.3)                    -- the game refused it: everything goes back, nothing is on record
    answer.buys = false
    hooks.buy = function() fire("attacker class detected", "Kutcher", "Depthswalker") end
    ataxiaRestock_command("go food")
    advance(60)
    expect(#(disk.buys or {})).toBe(0)
    expect(has(echoes, "came through")).toBe(false)
    expect(disk.restockGold).toBeNil()
  end)

  it("an answer after more than 5 s still counts: a FILL, and a GET", function()
    game(); slowPut(0.8)
    hooks.fill = function()
      hand = hand - 90; setGold(gold - 90)
      tempTimer(5.8, function()
        row("You pay 90 gold sovereigns and fill your rift with 200 applications of a salve of mending from a copper-banded oak tun, bringing the total in your rift to 200.")
      end)
      return true
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "ended: a refusal: FILL RIFT WITH MENDING (the game said nothing)")).toBe(true)
    expect(has(echoes, "one more refill came through for 90 gold (1 x mending)")).toBe(true)
    expect(has(echoes, "4410 gold went back")).toBe(true)
    expect(disk.restockGold).toBeNil()
    expect(#disk.buys).toBe(1)
    expect(disk.buys[1].id .. " " .. disk.buys[1].item .. " " .. disk.buys[1].gp).toBe("rift mending 90")
    expect(hand).toBe(0)
    expect(sent[#sent]).toBe("GMCP IRE.Rift.Request")
    expect(next(trigs)).toBeNil()
    game()
    answer["get 4500 gold from pack409321"] = function()
      tempTimer(5.8, function() hand = 4500; row("You get 4500 gold sovereigns from a wyrmskin pack.") end)
    end
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(echoes, "ended: a refusal: GET 4500 GOLD")).toBe(true)
    expect(count(sent, PUT)).toBe(1)
    expect(hand).toBe(0)
    expect(disk.restockGold).toBeNil()
    game()                                    -- it never comes: no PUT, and one line says what to look at
    answer.gets = false
    ataxiaRestock_command("go cures")
    advance(120)
    expect(has(sent, PUT)).toBe(false)
    expect(has(echoes, "GET 4500 GOLD was not answered. GOLD shows what is in your hand.")).toBe(true)
    expect(disk == nil or disk.restockGold == nil).toBe(true)
  end)

  it("a reload while the PUT is on its way: no false warning, no second PUT, and the line still clears the note", function()
    for _, answered in ipairs({ true, false }) do
      goFood()
      answer.buys = false
      if answered then slowPut(2) else answer.puts = false end
      ataxiaRestock_command("go food")
      untilSent(PUT)
      advance(1)
      dofile(RESTOCK)
      expect(has(echoes, "no put-back was confirmed")).toBe(false)
      advance(30)
      expect(count(sent, PUT)).toBe(1)
      expect(has(echoes, TAPROOM_FOOD_GOLD .. " gold went back")).toBe(answered)
      expect(has(echoes, "the gold was NOT seen going back")).toBe(not answered)
      expect(disk.restockGold == nil).toBe(answered)
      expect(next(trigs)).toBeNil()
    end
  end)

  it("our death ends the run and the plan, through the game's death trigger 407; without this script 407 still runs", function()
    goFood()
    hooks.buy = slain
    ataxiaRestock_command("go food")
    advance(30)
    expect(has(echoes, "ended: we died")).toBe(true)
    expect(ataxiaTemp.goldSafetyPaused).toBeNil()
    local died = 0
    ataxiaBasher_onDeath = function() died = died + 1 end
    ataxiaRestock_onDeath = nil
    dofile(SLAIN)
    expect(died).toBe(1)
    goFood()                                  -- nothing runs: silence
    local n = #echoes
    slain()
    expect(#echoes).toBe(n)
  end)

  it("the last save fails: the end line says that the buys are not on disk", function()
    goFood()
    hooks.buy = function() table.save = function() error("disk full") end end
    ataxiaRestock_command("go food")
    advance(120)
    table.save = function(_, t) disk = t end
    expect(has(echoes, "The buys were not saved to disk.")).toBe(true)
    goFood()
    ataxiaRestock_command("go food")
    advance(120)
    expect(has(echoes, "The buys were not saved to disk.")).toBe(false)
  end)

  it("herbs and minerals as before: at the recorded shop, a fluid is not among them", function()
    game()
    ataxiaSupplies.data.prices.aurum = { gp = 12, per = 1, shop = "Drake Gloom" }
    local buy, left = ataxiaRestock_curePlan({ { item = "aurum", have = 10, short = 5 }, { item = "potash", have = 10, short = 5 },
      { item = "mending", have = 0, short = 5, fluid = true } })
    expect(#buy).toBe(1)
    expect(buy[1].room).toBe(502)
    expect(#left).toBe(1)
    expect(left[1]).toContain("potash (no DIRECTORY row recorded")
  end)
end)

describe("the gold safety (trigger anti-theft 001)", function()
  it("puts the gold away, except while our own restock run has it paused", function()
    reset()
    dofile(SAFETY)
    expect(has(sent, "put sovereigns in tophat")).toBe(true)
    recordTaproom()
    local during
    hooks.buy = function()
      local mark = #sent
      dofile(SAFETY)                                     -- the trigger body on "You get 5000 gold sovereigns from ..."
      during = #sent > mark
      ataxiaRestock_command("stop")
    end
    ataxiaRestock_command("go food")
    advance(30)
    expect(during).toBe(false)
    sent = {}
    dofile(SAFETY)
    expect(has(sent, "put sovereigns in tophat")).toBe(true)
    -- a pause left behind with no run is no pause
    ataxiaTemp.goldSafetyPaused = "left over"
    sent = {}
    dofile(SAFETY)
    expect(has(sent, "put sovereigns in tophat")).toBe(true)
  end)
end)

describe("GO is never started by code", function()
  it("only the alias calls ataxiaRestock_command, and no code sends `levi restock go`", function()
    local h = assert(io.popen('find src_new -name "*.lua" 2>/dev/null || dir /b /s src_new\\*.lua 2>nul'))
    local callers, senders = {}, {}
    for p in h:lines() do
      p = p:gsub("\r$", ""):gsub("\\", "/")
      if not p:find("src_new/tests/", 1, true) then
        local f = io.open(p, "r")
        local text = f and f:read("*a") or ""
        if f then f:close() end
        for l in text:gmatch("[^\n]+") do
          if l:find("ataxiaRestock_command%(") and not l:find("^%s*%-%-") and not l:find("function ataxiaRestock_command") then
            callers[#callers + 1] = p
          end
          if l:lower():find("restock go") and (l:find("send") or l:find("expandAlias")) then senders[#senders + 1] = p .. ": " .. l end
        end
      end
    end
    h:close()
    expect(#callers).toBe(1)
    expect(callers[1]:find("210_Restock.lua", 1, true) ~= nil).toBe(true)
    expect(#senders).toBe(0)
  end)

  it("the alias reads both commands", function()
    local f = io.open(ALIAS, "r")
    local text = f:read("*a")
    f:close()
    expect(text:find("regex: '^(levi|aconfig) restock(?: (.*))?$'", 1, true) ~= nil).toBe(true)
  end)
end)

describe("the hunger lines (misc_scripts/022, trigger 814)", function()
  local function loadHorn()
    mnemObligateCarnivore, mnemFamine = false, false
    affed = function() return false end
    dofile(HORN)
  end
  local function inTower(denizens)
    ataxiaBasher.inMnemosyne = true
    ataxia.mnemosyne = { _denizenCount = function() return denizens end }
  end

  it("each line has its level, from its opening words", function()
    reset(); loadHorn()
    for i, l in ipairs(HUNGER) do expect(ataxia_hungerLineLevel(l)).toBe(i) end
    expect(ataxia_hungerLineLevel("You eat a small loaf of waybread with gusto.")).toBeNil()
    -- the trigger's five patterns are those opening words
    local f = io.open(HUNGER_T, "r")
    local text = f:read("*a")
    f:close()
    for _, h in ipairs(ataxia.HUNGER_LINES) do
      expect(text:find("- pattern: " .. h[1] .. "\n  type: 2\n", 1, true) ~= nil).toBe(true)   -- type 2: begin of line
    end
  end)

  it("the first line in a fight waits for the room to clear, then eats carried food by its id", function()
    reset(); loadHorn()
    local denizens = 2
    inTower(2)
    ataxia.mnemosyne._denizenCount = function() return denizens end
    line = HUNGER[1]
    dofile(HUNGER_T)
    expect(ataxiaTemp.foodTrouble.hungry).toBe(1)        -- the boon screen's food alarm counts at once
    advance(4)
    expect(count(sent, "eat ")).toBe(0)
    denizens = 0
    advance(3)
    expect(has(sent, "eat 483567")).toBe(true)
    expect(has(echoes, "Food: eating <green>a small loaf of waybread<reset> (hunger level 1; 6 more carried).")).toBe(true)
    advance(5)
    expect(has(sent, "stat")).toBe(true)                 -- then the hunger row
  end)

  it("a worse line eats at once, even in a fight; STAT below 'not hungry' eats again, 'not hungry' ends it", function()
    reset(); loadHorn()
    inTower(3)
    ataxia_hungerLine(HUNGER[2])
    advance(1)
    expect(count(sent, "eat ")).toBe(1)
    advance(4)
    expect(count(sent, "stat")).toBe(1)
    ataxia_hungerSeen("feeling a bit peckish")
    advance(1)
    expect(count(sent, "eat ")).toBe(2)
    advance(4)
    ataxia_hungerSeen("not hungry")
    expect(ataxiaTemp.hungerEp).toBeNil()
    expect(has(echoes, "Food: fed, the hunger row says not hungry (2 eaten).")).toBe(true)
    expect(ataxiaTemp.foodTrouble.hungry).toBeNil()       -- fed: the alarm drops the sign
    advance(30)
    expect(count(sent, "eat ")).toBe(2)
  end)

  it("an eat that the game refuses (anorexia) is not counted, and ends the episode with the reason", function()
    reset(); loadHorn()
    answer.eatLine = "The idea of eating or drinking is repulsive to you."
    ataxia_hungerLine(HUNGER[2])
    advance(20)
    expect(count(sent, "eat ")).toBe(1)
    expect(count(sent, "stat")).toBe(0)
    expect(ataxiaTemp.hungerEp).toBeNil()
    expect(has(echoes, "Food: not eaten: anorexia (The idea of eating or drinking is repulsive to you.) (0 eaten).")).toBe(true)
    -- a stun too
    reset(); loadHorn()
    answer.eatLine = "You are too stunned to be able to do anything."
    ataxia_hungerLine(HUNGER[2])
    advance(20)
    expect(has(echoes, "Food: not eaten: stunned")).toBe(true)
  end)

  it("a cure eaten in the window is no food: the episode waits for the food line", function()
    reset(); loadHorn()
    answer.eatLine = "You eat a calamine crystal."
    ataxia_hungerLine(HUNGER[2])
    advance(5)
    expect(count(sent, "stat")).toBe(0)
    expect(ataxia_foodEatLine("You eat a small loaf of waybread with gusto.")).toBe("eaten")
    expect(ataxia_foodEatLine("You eat an arsenic pellet.")).toBeNil()
  end)

  it("no carried food: the horn is probed instead", function()
    reset({ inventory = {} }); loadHorn()
    ataxia_hungerLine(HUNGER[3])
    advance(1)
    expect(count(sent, "eat ")).toBe(0)
    expect(has(sent, "probe horn")).toBe(true)
  end)

  -- v4.7.783, the wade of 2026-12-21 (kb/raw/live/2026-12-21_famine_python.txt).
  local PYTHON = "You expertly rip apart the rest of the roasted python and stuff the rest into your mouth, savouring the spices and devouring all that is left."
  local function pythons(n) local t = {}; for i = 1, n do t[i] = { id = tostring(344870 + i), name = "roasted python" } end; return t end

  it("Famine: the first hunger line eats at once in a fight; python's second line is the eat, then STAT", function()
    reset({ inventory = pythons(3) }); loadHorn(); inTower(3)
    mnemFamine = true
    answer.eatLine = "You take up the roasted python and place the majority of its length in your mouth, biting off the first half."
    ataxia_hungerLine(HUNGER[1])
    advance(1)
    expect(count(sent, "eat 344871")).toBe(1)
    expect(ataxiaTemp.hungerEp.eats).toBe(0)
    expect(ataxia_foodEatLine(PYTHON)).toBe("eaten")
    mnemFamine = false
  end)

  it("a food whose eat line we do not know: STAT is read, and the eats stay bounded", function()
    reset({ inventory = pythons(20) }); loadHorn()
    answer.eatLine = "You do something new with your food."
    ataxia_hungerLine(HUNGER[2])
    advance(17)
    expect(count(sent, "stat")).toBe(1)
    expect(ataxiaTemp.hungerEp.eats).toBe(1)
  end)

  it("Famine's upkeep eats carried food, not the horn; none carried: the horn; full at the last row: nothing on a kill", function()
    reset({ inventory = pythons(3) }); loadHorn(); inTower(1)
    mnemFamine = true
    expect(ataxia_famineTopUp()).toBe(true)
    advance(1)
    expect(count(sent, "eat 344871")).toBe(1)
    expect(has(sent, "probe horn")).toBe(false)
    reset({ inventory = {} }); loadHorn(); inTower(1)
    mnemFamine = true
    ataxia_famineTopUp(); advance(1)
    expect(has(sent, "probe horn")).toBe(true)
    reset({ inventory = pythons(3) }); loadHorn(); inTower(1)
    mnemFamine = true
    ataxiaTemp.hungerState = "utterly satiated"
    expect(ataxia_famineTopUp()).toBe(false)
    advance(1)
    expect(count(sent, "eat ")).toBe(0)
    mnemFamine = false
  end)

  -- Review of v4.7.783.
  it("three kills in a row are one python, not three; the next kill after 20 s eats again", function()
    reset({ inventory = pythons(5) }); loadHorn(); inTower(2)
    mnemFamine = true
    ataxia_famineTopUp(); ataxia_famineTopUp(); advance(1.5); ataxia_famineTopUp(); advance(8); ataxia_famineTopUp(); advance(1)
    expect(count(sent, "eat ")).toBe(1)
    expect(ataxiaTemp.satiateChain).toBe(1)
    advance(11); ataxia_famineTopUp(); advance(1)
    expect(count(sent, "eat ")).toBe(2)
    mnemFamine = false
  end)

  it("a stun between python's two lines does not end the episode: the second line counts, then STAT", function()
    reset({ inventory = pythons(5) }); loadHorn(); inTower(2)
    answer.eatLine = "You take up the roasted python and place the majority of its length in your mouth, biting off the first half."
    ataxia_hungerLine(HUNGER[2])
    advance(1)
    row("You are too stunned to be able to do anything.")
    expect(ataxiaTemp.hungerEp ~= nil).toBe(true)
    ataxia_hungerSeen("weak from hunger")                 -- a STAT row between the two lines (basher/018's check) eats no second one
    advance(1)
    expect(count(sent, "eat ")).toBe(1)
    row(PYTHON)
    expect(ataxiaTemp.hungerEp.eats).toBe(1)
    advance(5)
    expect(count(sent, "stat")).toBe(1)
  end)

  it("'becoming serious' does not wait for the upkeep's STAT", function()
    reset(); loadHorn(); inTower(3)
    ataxiaTemp.satiateVerifyTimer = tempTimer(6, function() end)
    ataxia_hungerLine(HUNGER[2])
    advance(1)
    expect(count(sent, "eat ")).toBe(1)
  end)

  it("the hunger lines and the gnaw line are highlighted DANGER", function()
    reset(); loadHorn()
    local savedHl, fams = leviHighlight, {}
    leviHighlight = function(f, l) fams[#fams + 1] = f .. "|" .. l end
    line = HUNGER[2]; dofile(HUNGER_T)
    line = "Hunger gnaws at your gut."
    dofile("src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/152_Famine_Gnaw.lua")
    leviHighlight = savedHl
    expect(fams[1]).toBe("danger|" .. HUNGER[2])
    expect(fams[2]).toBe("danger|Hunger gnaws at your gut.")
  end)

  it("hornAuto off: the sign is counted, nothing is eaten", function()
    reset(); loadHorn()
    ataxia.settings.hornAuto = false
    ataxia_hungerLine(HUNGER[1])
    advance(10)
    expect(ataxiaTemp.foodTrouble.hungry).toBe(1)
    expect(count(sent, "eat ")).toBe(0)
  end)

  it("the starving lines count the starving sign too", function()
    reset(); loadHorn()
    ataxia_hungerLine(HUNGER[5])
    expect(ataxiaTemp.foodTrouble.starving).toBe(1)
  end)

  -- FAMINE's proc line (trigger mnemosyne/152): kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt:41
  local GNAW = "Hunger gnaws at your gut."
  local GNAW_T = "src_new/triggers/levi_ataxia/for_levi/leviticus/mnemosyne/152_Famine_Gnaw.lua"

  it("the gnaw line: an exact whole-line trigger, tagged to Famine", function()
    local f = io.open(GNAW_T, "r")
    local text = f:read("*a")
    f:close()
    expect(text:find("- pattern: " .. GNAW .. "\n  type: 3\n", 1, true) ~= nil).toBe(true)
    expect(ataxia_hungerLineLevel(GNAW)).toBeNil()        -- no double count with the five standard lines
  end)

  it("a gnaw is a READ: STAT first, no eat while satiated; 'hungry' then eats once, in a clear room only", function()
    reset(); loadHorn()
    local denizens = 2
    inTower(2)
    ataxia.mnemosyne._denizenCount = function() return denizens end
    local counted = 0
    ataxiaWades = { onAffixLine = function(a) if a == "Famine" then counted = counted + 1 end end }
    line = GNAW
    dofile(GNAW_T); dofile(GNAW_T); dofile(GNAW_T)
    expect(counted).toBe(3)
    expect(count(sent, "stat")).toBe(1)                   -- one ask for a burst
    expect(count(sent, "eat ")).toBe(0)
    expect(ataxiaTemp.foodTrouble).toBeNil()
    ataxia_hungerSeen("not hungry")                       -- satiated: nothing eaten, no episode
    advance(5)
    expect(count(sent, "eat ")).toBe(0)
    expect(ataxiaTemp.hungerEp).toBeNil()
    advance(31)
    dofile(GNAW_T)                                        -- a later gnaw asks again
    expect(count(sent, "stat")).toBe(2)
    ataxia_hungerSeen("feeling a bit peckish")            -- hungry: an episode at level 1, but a fight waits
    advance(3)
    expect(count(sent, "eat ")).toBe(0)
    denizens = 0
    advance(3)
    expect(count(sent, "eat ")).toBe(1)
    ataxiaWades = nil
  end)

  it("a gnaw with no latch of mnemFamine still reads, starts the episode when hungry and latches nothing", function()
    reset(); loadHorn()
    expect(mnemFamine).toBe(false)
    line = GNAW
    dofile(GNAW_T)
    ataxia_hungerSeen("feeling a bit peckish")
    advance(1)
    expect(mnemFamine).toBe(false)
    expect(count(sent, "eat ")).toBe(1)
  end)

  it("with Famine latched a gnaw's answer is read too, and Famine's upkeep never overlaps the episode's eat", function()
    reset(); loadHorn()
    mnemFamine = true
    line = GNAW
    dofile(GNAW_T)
    ataxia_hungerSeen("feeling a bit peckish")
    expect(ataxiaTemp.hungerEp ~= nil).toBe(true)
    local ep = ataxiaTemp.hungerEp
    ep.busy = true                                        -- an episode eat is in flight
    local fed, why = ataxia_hornSatiate("kill")
    expect(fed).toBe(false)
    expect(why).toBe("a hunger-episode eat is in progress")
    mnemFamine = false
  end)

  it("a gnaw joins an open episode; a worse standard line still raises the level; hornAuto off asks nothing", function()
    reset(); loadHorn()
    ataxia_hungerLine(HUNGER[2])
    local ep = ataxiaTemp.hungerEp
    ataxia_hungerGnaw()
    expect(ataxiaTemp.hungerEp).toBe(ep)
    expect(ep.level).toBe(2)
    reset(); loadHorn()
    ataxia.settings.hornAuto = false
    ataxia_hungerGnaw()
    advance(10)
    expect(count(sent, "stat")).toBe(0)
    expect(count(sent, "eat ")).toBe(0)
  end)
end)

end)

for k in pairs(_G) do
  if before[k] == nil then _G[k] = nil end
end
for k, v in pairs(before) do _G[k] = v end
table.save, table.load = realSave, realLoad
if not ok then error(err) end
