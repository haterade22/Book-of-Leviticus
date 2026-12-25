--[[mudlet
type: script
name: Restock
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
    RESTOCK: buy the food and the cures that a wade needs (`levi restock [dry|go] [food|cures|all]`)
    ============================================================================
    The maintainer, 2026-12-16: "we should also stock up on food til about 300 stock to ensure we are good for wading
    with gowade. I use directory in a city for meat or bread, or others, then click on the room name and go there,
    pause my automatic safety on gold, take out gold, go WARES and buy the higher priced food because I believe it
    restores more." Food first. Doc: .claude/projects/supplies/README.md, "Stage B".

    DRY (the default) asks only (GMCP inventory, PROBE HORN, ELIXSUM, IR, and DIRECTORY <fluid> for each fluid to buy) and prints
    the plan: the shops (food, herbs, minerals: from the player's recorded DIRECTORY rows, mnemosyne/025), the walk, the gold and
    where it comes from, what it would buy and by which rule. It sends no BUY, no FILL and moves no gold.

    GO is typed by the maintainer, and by nobody and nothing else: no script calls it (a test reads src_new for that),
    and for any other player it prints the plan and stops. For each shop: walk there (mmp.gotoRoom), WARES, choose the
    buys (food: the dearest first, HELP 5.9 "the more expensive the food, the more sustenance value it has, though there
    is not an exact one-to-one correspondence"; a cure: the cheapest row that names it), take exactly that gold in lots of
    RS.GOLD_LOT from the gold container, BUY each, put the gold that is left back. The gold safety (trigger anti-theft
    001) is paused for the run and is on again in EVERY ending: done, stop, error, a refusal, a room change, a fight, a
    reload of this script. Never more than the cap (`aconfig restock cap <n>`, default 50,000 gp) in one run.

    A buy counts on what the game did, not on our BUY: an item of its name in GMCP, or the gold falling (the GMCP order is
    UNVERIFIED, live check 242). Neither in RS.BUY_WAIT s = a refusal: the run stops and prints the lines the game sent.
    Every buy is a row of <profile>/levi_supplies.lua (`buys`).

    FLUIDS (elixirs and salves; the maintainer, 2026-12-21) come from the shops' tuns, 200 sips a refill (HELP 6.8.5): `fill rift with
    <fluid>` up to the rift's maximum, then `fill empty with <fluid>` for each empty vial. One stop per shop with all its fluids; each fill
    counts on its own line, at the price that the line says. A tun that runs out: the rest at the next cheapest shop. The lines:
    kb/raw/live/2026-12-21_tun-refills_gold_ir.txt.

    GMCP's Char.Status.gold is the hand AND the containers (OURS 2026-12-21: 4552783 = 145560 + 4407223 of the game's GOLD): a GET or a
    PUT does not change it, a purchase does.

    THE GOLD THAT GOES BACK is confirmed by its own line ("You put 25000 gold sovereigns in a wyrmskin pack.", 2026-12-16
    13:20). Until it is, <profile>/levi_supplies.lua holds `restockGold` (when, how much, from where): a disconnect, a
    death, a crash or a refused PUT is told at the next load, login or `levi restock`. A command that had no answer when the run ended
    is still watched for RS.PUT_WAIT s (armPut): its gold and its purchase count.

    The run also ends on a hit: the game's "Health lost: <n>" line, or 15% of max health lost in 10 s (the caravan's
    backstop, misc_scripts/051 leviHealthBurst), besides a player's attack.

    Session state: ataxiaTemp.restock (the run), ataxiaTemp.restockPending (a plan that is being made: `levi restock
    stop` clears it), ataxiaTemp.restockPut (the put-back's watch), ataxiaTemp.goldSafetyPaused.
]]--

ataxiaRestock = ataxiaRestock or {}
ataxiaTemp = ataxiaTemp or {}
local RS = ataxiaRestock

RS.WALK_LIMIT = 150      -- s to reach a shop (gowade's G.WALK_LIMIT)
RS.WARES_WAIT = 5        -- s for the WARES rows
RS.BUY_WAIT   = 5        -- s for a BUY to show in GMCP
RS.GOLD_WAIT  = 5        -- s for each "You get <n> gold sovereigns from <container>."
RS.GOLD_LOT   = 5000     -- the lot that worked live: "You get 5000 gold sovereigns from a wyrmskin pack." (2026-12-16 13:19)
RS.FLUID_LOT  = 50000    -- "You get 50000 gold sovereigns from a wyrmskin pack." (2026-12-21)
RS.FILL_WAIT  = 5        -- s for the answer to one FILL
RS.DEARER     = 1.25     -- a shop that takes more than this times its listing ends the run
RS.NEXT_MAX   = 2        -- a fluid is bought at most at this times its cheapest listing
RS.BAL_WAIT   = 10       -- s for the balance before each DIRECTORY (it uses 2.9 s)
RS.MORE_MAX   = 3
RS.PUT_WAIT   = 6        -- s for "You put <n> gold sovereigns in <container>."

local function say(text)
  if leviEcho then leviEcho("supply", text) elseif ataxiaEcho then ataxiaEcho(text) end
end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function SUP() return ataxiaSupplies end
local function settings() return ataxiaSupplies_restockSettings() end
local function roomNum()
  local i = gmcp and gmcp.Room and gmcp.Room.Info
  return i and tonumber(i.num)
end
-- The gold in the hand AND in the containers (head comment); nil: GMCP sent none.
local function heldGold()
  local s = gmcp and gmcp.Char and gmcp.Char.Status
  return s and tonumber(s.gold)
end

-- What we are doing that forbids a DIRECTORY (it uses 2.9 s of balance) and a GO, or nil. "attacker class detected" comes once a fight, so a
-- fight that is on already is read from the fight state (misc_scripts/054: a player's hit in the last 10 s, in this room).
local function busyWith()
  local who = ataxiaFightState and ataxiaFightState.attackers and (ataxiaFightState.attackers() or {})[1]
  return (ataxiaBasher and ataxiaBasher.inMnemosyne) and "you are in the Mnemosyne"
    or (ataxiaBasher and ataxiaBasher.enabled) and "autobash is on"
    or ataxiaTemp.goWade and "gowade is running"
    or who and (who .. " fights us")
    or nil
end

---------------------------------------------------------------------------
-- What ends a plan or a run: a fight, a hit, the health backstop, a death, a disconnect
---------------------------------------------------------------------------
local GUARDS = { "fightHandler", "vitalsHandler", "disconnectHandler" }
local function unguard(g)
  for _, k in ipairs(GUARDS) do if g[k] then killAnonymousEventHandler(g[k]); g[k] = nil end end
  if g.hitTrig then killTrigger(g.hitTrig); g.hitTrig = nil end
  if g.burstTimer then killTimer(g.burstTimer); g.burstTimer = nil end
end
-- `g` holds the ids; `alive()`: does the plan or the run still go; `stop(reason, offline)` ends it.
local function guard(g, alive, stop)
  g.died = function() if alive() then stop("we died") end end      -- ataxiaRestock_onDeath
  -- A fight ends it: the fight log's attack signal (the class detector's event, misc_scripts/026).
  g.fightHandler = registerAnonymousEventHandler("attacker class detected", function(_, who)
    if alive() then stop("a fight: " .. tostring(who or "a player") .. " attacked us") end
  end)
  -- A HIT ENDS IT, BUT NOT OUR OWN HUNGER (review 2026-12-16): starvation prints "You double over in pain as your stomach
  -- virtually collapses." and then "Health lost: 4733 (raw)." (kb/raw/logs/2026-12-07_soldier-osterrych-death.txt:1210-1211),
  -- and a starving player is the one a run is for. So a single "Health lost: <n> (<cause>)" ends it only for a cause
  -- that is not raw and not right after a hunger line; the burst backstop below forgives a drop that a hunger line explains.
  g.hitTrig = tempRegexTrigger("^(.*)$", function()
    if not alive() then return end
    local l = line or ""
    if ataxia_hungerLineLevel and ataxia_hungerLineLevel(l) then g.hungerAt = getEpoch(); return end
    local cause = l:match("^Health lost: %d+ %((.-)%)")
    if not cause or cause == "raw" then return end
    if g.hungerAt and getEpoch() - g.hungerAt <= 1 then return end
    stop("a hit: " .. trim(l))
  end)
  local v0 = gmcp and gmcp.Char and gmcp.Char.Vitals
  g.hpWindow = {}
  if tonumber(v0 and v0.hp) then g.hpWindow[1] = { t = getEpoch(), hp = tonumber(v0.hp) } end
  g.vitalsHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
    if not alive() or not leviHealthBurst then return end
    local v = gmcp and gmcp.Char and gmcp.Char.Vitals
    local hp, max = tonumber(v and v.hp), tonumber(v and v.maxhp)
    if not (hp and max and max > 0) then return end
    local lost
    local now = getEpoch()
    g.hpWindow, lost = leviHealthBurst(g.hpWindow, hp, max, now)
    if not lost or g.burstTimer then return end
    -- GMCP comes before the text: wait a moment for a hunger line that explains the drop; then start the window again.
    g.burstTimer = tempTimer(0.5, function()
      g.burstTimer = nil
      if not alive() then return end
      if g.hungerAt and g.hungerAt >= now - 1 then g.hpWindow = { { t = getEpoch(), hp = hp } }; return end
      stop("health fell " .. lost .. " of " .. max .. " within 10 s (the health backstop)")
    end)
  end)
  g.disconnectHandler = registerAnonymousEventHandler("sysDisconnectionEvent", function()
    if alive() then stop("a disconnect", true) end
  end)
end

-- Our death (trigger leviticus/407_Player_Slain; no event is raised for it).
function ataxiaRestock_onDeath()
  local r, p = ataxiaTemp.restock, ataxiaTemp.restockPending
  if type(r) == "table" and r.died then r.died() end
  if type(p) == "table" and p.died then p.died() end
end

-- The plan that is being made is given up or done: its guards go with it.
local function dropPending()
  if type(ataxiaTemp.restockPending) == "table" then unguard(ataxiaTemp.restockPending) end
  ataxiaTemp.restockPending = nil
end

---------------------------------------------------------------------------
-- The gold safety
---------------------------------------------------------------------------
-- Paused only while a run exists: a pause that outlives its run (an error we did not catch) is no pause.
function ataxiaRestock_goldSafetyPaused() return ataxiaTemp.goldSafetyPaused ~= nil and ataxiaTemp.restock ~= nil end
local function pauseSafety() ataxiaTemp.goldSafetyPaused = "levi restock go" end
local function resumeSafety() ataxiaTemp.goldSafetyPaused = nil end

---------------------------------------------------------------------------
-- Parsers (pure)
---------------------------------------------------------------------------
-- One WARES row -> { id, desc, stock, gp, ea }. "        brains57880 a plate of fried pork brains and blood sa    5     185gp"
-- (2026-12-16); HELP 6.8 also shows "pie13485: a lemon pie" and "100gp ea".
function ataxiaRestock_parseWaresRow(line)
  local id, desc, stock, gp, ea = tostring(line or ""):gsub("\r", ""):match("^%s*(%a+%d+):?%s+(.-)%s+(%d+)%s+(%d+)gp( ?e?a?)%s*$")
  if not id or desc == "" then return nil end
  return { id = id, desc = desc, stock = tonumber(stock), gp = tonumber(gp), ea = ea ~= "" or nil }
end

-- A drink names its container at the end: "ale (flagon)", "tequila (shot glass)".
function ataxiaRestock_isDrink(desc) return trim(desc):find("%([^%)]*%)$") ~= nil end

-- The food among WARES rows, the dearest first. A row is food when it is no drink and its description is a known food
-- (025 SUP.FOODS, or an item of a recorded DIRECTORY <food word>).
function ataxiaRestock_foodRows(rows)
  local out = {}
  for _, r in ipairs(rows or {}) do
    if not ataxiaRestock_isDrink(r.desc) and ataxiaSupplies_isFood(r.desc) and (r.stock or 0) > 0 then out[#out + 1] = r end
  end
  table.sort(out, function(a, b) if a.gp ~= b.gp then return a.gp > b.gp end return a.id < b.id end)
  return out
end

-- The rows that name a cure (its word in the description), the cheapest first.
function ataxiaRestock_cureRows(rows, word)
  local out = {}
  for _, r in ipairs(rows or {}) do
    local d = r.desc:lower()
    -- Whole words (review 2026-12-16): "ash" is no match for "a cashew", "tun" none for "tuna".
    if d:find("%f[%a]" .. word .. "%f[%A]") and not d:find("%f[%a]tun%f[%A]") and (r.stock or 0) > 0 then out[#out + 1] = r end
  end
  table.sort(out, function(a, b) if a.gp ~= b.gp then return a.gp < b.gp end return a.id < b.id end)
  return out
end

-- The buys from ordered rows: up to `want` units, the stock of each row, and `capLeft` gold. Returns { {row, n} },
-- units, gold, and why it stopped short ("cap", "stock" or nil).
function ataxiaRestock_choose(rows, want, capLeft)
  local buys, units, gold, short = {}, 0, 0, nil
  for _, r in ipairs(rows) do
    if units >= want then break end
    local n = math.min(r.stock or 0, want - units)
    local afford = math.floor((capLeft - gold) / r.gp)
    if afford < n then n, short = math.max(0, afford), "cap" end
    if n > 0 then
      buys[#buys + 1] = { row = r, n = n }
      units, gold = units + n, gold + n * r.gp
    end
    if short == "cap" then break end
  end
  if units < want and not short then short = "stock" end
  return buys, units, gold, short
end

-- Is a GMCP item one of `desc`? A WARES row's description is the start of the item's name.
function ataxiaRestock_isItem(item, desc)
  return type(item) == "table" and trim(item.name):lower():sub(1, #desc) == desc:lower()
end

-- A shop's room, from the mapper (as its trigger 052 makes the DIRECTORY row clickable): one room of that exact name.
function ataxiaRestock_shopRoom(shop)
  if not (mmp and mmp.searchRoomExact) then return nil, "the mapper is not loaded" end
  local ok, rooms = pcall(mmp.searchRoomExact, shop)
  if not ok or type(rooms) ~= "table" then return nil, "the mapper cannot search" end
  local first = next(rooms)
  if first == nil then return nil, "no room of that name in the map" end
  if next(rooms, first) ~= nil then return nil, "more than one room of that name" end
  return tonumber(first)
end

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------
-- Food shops from the recorded DIRECTORY rows, the one with the dearest row first (the rule of HELP 5.9).
function ataxiaRestock_foodShops()
  local out = {}
  for shop, rec in pairs(SUP().data.foodShops or {}) do
    local dear, item = 0, nil
    for it, gp in pairs(rec.rows or {}) do if gp > dear then dear, item = gp, it end end
    local room, why = ataxiaRestock_shopRoom(shop)
    out[#out + 1] = { shop = shop, dear = dear, item = item, room = room, why = why }
  end
  table.sort(out, function(a, b) if a.dear ~= b.dear then return a.dear > b.dear end return a.shop < b.shop end)
  return out
end

-- The cures to buy: the solids (herb or mineral) short of the target, each at its recorded cheapest shop. The fluids have
-- their own plan (ataxiaRestock_fluidPlan).
function ataxiaRestock_curePlan(rows)
  local buy, left = {}, {}
  for _, r in ipairs(rows or {}) do
    if r.have and (r.short or 0) > 0 and not r.fluid then
      local p = SUP().data.prices[r.item]
      if not p or p.tun then left[#left + 1] = r.item .. " (no DIRECTORY row recorded: DIRECTORY " .. r.item .. " in a city)"
      else
        local room, why = ataxiaRestock_shopRoom(p.shop)
        buy[#buy + 1] = { item = r.item, n = r.short, gp = p.gp, shop = p.shop, room = room, why = why }
      end
    end
  end
  table.sort(buy, function(a, b) return a.item < b.item end)
  return buy, left
end

local function goldText(n) return tostring(n) .. " gp" end

---------------------------------------------------------------------------
-- The fluids: the plan
---------------------------------------------------------------------------
-- What to buy (pure): the rift of each fluid of SUP.DEEP to its maximum, in whole refills, and each EMPTY vial (ELIXSUM's row
-- "nothing") to the fluid whose vials cover the least of the plan at that moment. `elix`, `rift`, `whole`: 025's counts. A count
-- that a cut answer lacks is nil, and nothing is bought on it. Returns the rows (the least covered first), the number of empty vials, and
-- why no vial is planned.
function ataxiaRestock_fluidPlan(elix, rift, whole)
  whole = whole or { elix = true, rift = true }
  local fill, rows = SUP().FILL, {}
  for fluid, deep in pairs(SUP().DEEP) do
    local e, have = elix[fluid], rift[fluid]
    if type(have) == "table" then have = have.count end
    if not e and whole.elix then e = { sips = 0, vials = 0 } end
    if have == nil and whole.rift then have = 0 end
    local f = { fluid = fluid, deep = deep, sips = e and e.sips, vials = e and e.vials, rift = tonumber(have),
      riftMax = ataxiaSupplies_riftMax(fluid), riftN = 0, vialN = 0, shops = {} }
    if f.rift then f.riftN = math.max(0, math.floor((f.riftMax - f.rift) / fill)) end
    rows[#rows + 1] = f
  end
  local function share(f) return ((f.sips or 0) + f.vialN * fill) / f.deep end
  local function less(a, b)
    local sa, sb = share(a), share(b)
    if sa ~= sb then return sa < sb end
    return a.fluid < b.fluid
  end
  table.sort(rows, less)
  local empty = elix._empty and elix._empty.vials or 0
  if empty > 0 and not whole.elix then return rows, empty, "ELIXSUM was cut, so the emptiest fluid is not known" end
  for _ = 1, empty do
    local low = rows[1]
    for _, f in ipairs(rows) do if less(f, low) then low = f end end
    low.vialN = low.vialN + 1
  end
  return rows, empty
end

-- The next shop of a fluid that we can walk to and have not tried, or nil and the shop that is too dear (over RS.NEXT_MAX times the
-- cheapest listing: a sold-out tun must not send us to a shop at any price).
local function nextFluidShop(f)
  for _, s in ipairs(f.shops) do
    if s.room and not (f.tried and f.tried[s.shop]) then
      if s.gp <= RS.NEXT_MAX * f.shops[1].gp then return s end
      return nil, s
    end
  end
end
local function tooDear(f, s, n)
  return s.shop .. " asks " .. s.gp .. " gp, more than twice the cheapest listing of " .. f.shops[1].gp .. " gp: " .. n * s.gp .. " gp for the rest"
end
local function fluidN(f) return f.riftN + f.vialN end

-- DIRECTORY's tun rows of a fluid -> its shops, the cheapest first, each shop once; `f.shop` is the cheapest that we can walk to.
function ataxiaRestock_fluidShops(f, tuns)
  local seen = {}
  f.shops = {}
  for _, t in ipairs(tuns or {}) do
    if not seen[t.shop] then
      seen[t.shop] = true
      local room, noWalk = ataxiaRestock_shopRoom(t.shop)
      f.shops[#f.shops + 1] = { shop = t.shop, gp = t.gp, room = room, why = noWalk }
    end
  end
  local dear
  f.shop, dear = nextFluidShop(f)
  if f.shop then                                         -- where the rest goes when this one is sold out: shown in the plan
    local after, dearAfter = nextFluidShop({ shops = f.shops, tried = { [f.shop.shop] = true } })
    f.after, f.afterDear = after or dearAfter, dearAfter ~= nil
  end
  if #f.shops == 0 then f.why = "no shop here has a tun of it; DIRECTORY lists the city you stand in"
  elseif dear then f.why = tooDear(f, dear, fluidN(f))
  elseif not f.shop then f.why = "no walk to " .. f.shops[1].shop .. ": " .. tostring(f.shops[1].why) end
end

local function fluidCost(f) return f.shop and fluidN(f) * f.shop.gp or 0 end

-- Ask DIRECTORY for each fluid to buy, one at a time: each uses balance, so the next goes when GMCP says that it is back.
-- `alive()` false (levi restock stop, a fight, a reload) ends the asking, and so does the tower, autobash or gowade. A GO also waits for the
-- balance of the last one. A listing that did not come whole ends it too: its late rows would price the next fluid.
local function askShops(rows, go, alive, cb)
  local list = {}
  for _, f in ipairs(rows) do if fluidN(f) > 0 then list[#list + 1] = f end end
  if #list > 0 and not busyWith() then say("RESTOCK -- asking DIRECTORY for " .. #list .. " fluid(s), about 3 s each.") end
  local i, tries = 1, 0
  local ask
  local function giveUp(why)
    for k = i, #list do list[k].why = "not asked: " .. why end
    return cb()
  end
  local function wait(deadline)
    if not alive() then return cb() end
    if busyWith() then return giveUp(busyWith()) end
    local v = gmcp and gmcp.Char and gmcp.Char.Vitals
    if v and tostring(v.bal) == "1" then
      if i > #list then return cb() end
      return ask()
    end
    if getEpoch() >= deadline then return giveUp("no balance in " .. RS.BAL_WAIT .. " s") end
    tempTimer(0.5, function() wait(deadline) end)
  end
  ask = function()
    local f = list[i]
    ataxiaSupplies_directory(f.fluid, function(tuns, why)
      tries = tries + 1
      if why == "the listing ended" or why == "nothing found" then
        ataxiaRestock_fluidShops(f, tuns)
        i, tries = i + 1, 0
      elseif why ~= "no balance" or tries >= 3 then
        f.why = "no whole answer to DIRECTORY " .. f.fluid:upper() .. ": " .. tostring(why)
        i = i + 1
        return giveUp("the game gave no whole answer to DIRECTORY " .. f.fluid:upper())
      end
      if i > #list and not go then return cb() end
      -- GMCP's row of the balance comes behind the listing: look half a second later.
      tempTimer(0.5, function() wait(getEpoch() + RS.BAL_WAIT) end)
    end)
  end
  if #list == 0 then return cb() end
  wait(getEpoch() + RS.BAL_WAIT)
end

local FLUID_ROW = "%-12s %-11s %-10s %5s %5s %5s %6s %8s %7s  %s"
local function printFluids(fl, cap)
  local row = ataxiaSupplies_echoRow
  local function n(v) return v == nil and "?" or tostring(v) end
  row(string.format(FLUID_ROW, "fluid", "vials", "rift", "plan", "+rift", "+vial", "price", "next", "cost", "shop"))
  local gold, fills = 0, 0
  for _, f in ipairs(fl.rows) do
    gold, fills = gold + fluidCost(f), fills + fluidN(f)
    row(string.format(FLUID_ROW, f.fluid, n(f.vials) .. " (" .. n(f.sips) .. ")", n(f.rift) .. "/" .. f.riftMax, f.deep, f.riftN,
      f.vialN, f.shop and (f.shop.gp .. "gp") or "--",
      f.after and (f.after.gp .. "gp" .. (f.afterDear and "!" or " ")) or "-- ", f.shop and (fluidCost(f) .. "gp") or "--", f.shop and f.shop.shop or "--"))
  end
  row("vials: number (sips). plan: sips for 100 ripples, an ESTIMATE. +rift, +vial: refills of " .. SUP().FILL .. " sips to buy.")
  row("next: the price of the next shop when the first is sold out; ! = more than twice the cheapest listing, so not bought there.")
  say("fluids: " .. fills .. " refills, " .. goldText(gold) .. (gold > cap and " (more than the cap: the run stops at the cap)" or "")
    .. "; we hold " .. (heldGold() and goldText(heldGold()) or "an unknown sum (GMCP sent none)") .. " in the hand and the containers.")
  if fl.whyNoVials then say("not planned: " .. fl.empty .. " empty vials (" .. fl.whyNoVials .. ").") end
  for _, f in ipairs(fl.rows) do
    if f.rift == nil then say("not planned: the rift's " .. f.fluid .. " (IR was cut).") end
    if fluidN(f) > 0 and not f.shop then say("not bought: " .. f.fluid .. " (" .. tostring(f.why) .. ").") end
  end
end

function ataxiaRestock_printPlan(p)
  local set = settings()
  local from = ataxia_restockGoldFrom and ataxia_restockGoldFrom() or "?"
  say("RESTOCK (" .. (p.go and "go" or "dry") .. ") -- the cap is " .. goldText(set.cap) .. " a run; the gold comes from "
    .. from .. " (aconfig restock gold <container>) and the rest goes back there; the gold safety is paused for the run and is on again at its end.")
  if p.food then
    local f = p.food
    if not f.read then say("food: NOT READ (" .. tostring(f.why) .. "): no food plan.")
    else
      say("food: have " .. f.have .. " (" .. f.inv .. " carried" .. (f.horn and (", " .. f.horn .. " in the horn") or "")
        .. "), target " .. f.target .. ": " .. (f.short > 0 and ("buy " .. f.short) or "nothing to buy") .. ".")
      if f.short > 0 then
        say("rule: the dearest food first (HELP 5.9: the dearer, generally the more sustenance, not one-to-one). "
          .. "Sustenance per gold is not measured yet, so it is not the rule.")
        local shops = p.foodShops or {}
        if #shops == 0 then say("no food shop recorded: type DIRECTORY meats (or bread, food ...) in a city first.") end
        local est = 0
        for i, s in ipairs(shops) do
          say(i .. ". " .. s.shop .. (s.room and (" (room " .. s.room .. ")") or (" -- no walk: " .. tostring(s.why)))
            .. ": dearest recorded " .. s.dear .. "gp" .. (s.item and (" (" .. s.item .. ")") or "")
            .. ". WARES in the shop decides what is bought and how many (its stock).")
          if i == 1 then est = f.short * s.dear end
        end
        if #shops > 0 then
          say("gold: at most " .. goldText(math.min(est, set.cap)) .. " (" .. f.short .. " x " .. shops[1].dear
            .. "gp, the dearest recorded price" .. (est > set.cap and ", cut to the cap" or "") .. "); the exact sum comes from WARES.")
        end
      end
    end
  end
  if p.cures then
    local c = p.cures
    if not c.read then say("cures: NOT READ (" .. tostring(c.why) .. ").")
    else
      if #c.buy == 0 then say("cures: no herb or mineral to buy.") end
      local gold = 0
      for _, b in ipairs(c.buy) do
        gold = gold + b.n * b.gp
        say("cure: " .. b.n .. " " .. b.item .. " at " .. b.shop .. " (" .. b.gp .. "gp, the cheapest recorded row)"
          .. (b.room and (", room " .. b.room) or (" -- no walk: " .. tostring(b.why))))
      end
      if gold > 0 then say("cures gold: " .. goldText(gold) .. (gold > set.cap and " (more than the cap: the run stops at the cap)" or "") .. ".") end
      for _, l in ipairs(c.left) do say("not bought: " .. l) end
    end
  end
  if p.fluids then printFluids(p.fluids, set.cap) end
  if not p.go then say("Nothing was bought. levi restock go " .. (p.what or "food") .. " buys it (only you type it).") end
end

-- Count what we have, then cb(plan). Asks only. `alive()`: is the plan still wanted?
local function makePlan(what, go, alive, cb)
  local p = { what = what, go = go }
  local function cures()
    if what == "food" then return cb(p) end
    ataxiaSupplies_check(function(res)
      if not res.read then p.cures = { read = false, why = res.why }
      else
        local buy, left = ataxiaRestock_curePlan(res.rows)
        p.cures = { read = true, buy = buy, left = left }
        local fl = {}
        fl.rows, fl.empty, fl.whyNoVials = ataxiaRestock_fluidPlan(res.elix, res.rift, res.whole)
        p.fluids = fl
        return askShops(fl.rows, go, alive, function() cb(p) end)
      end
      cb(p)
    end)
  end
  if what == "cures" then return cures() end
  ataxiaSupplies_foodCheck(function(f)
    p.food = f
    p.foodShops = ataxiaRestock_foodShops()
    cures()
  end)
end

---------------------------------------------------------------------------
-- GO: the run
---------------------------------------------------------------------------
local function run() return ataxiaTemp.restock end

local function dropWatch(r)
  if r.trig then killTrigger(r.trig); r.trig = nil end
  if r.timer then killTimer(r.timer); r.timer = nil end
  if r.addHandler then killAnonymousEventHandler(r.addHandler); r.addHandler = nil end
  r.open = nil
end

-- r.open: the command whose answer is awaited. { what = "get", cmd, lot } or { what = "fill"|"buy", cmd, row = its row of `buys` }; a BUY
-- has `held` (our gold before it) and `seen` (its item reached us) too.
local function openText(o)
  return o.cmd .. " had no answer yet: " .. (o.what == "get" and goldText(o.lot) .. " may be in your hand"
    or goldText(o.row.n * o.row.gp) .. " may be spent")
end

---------------------------------------------------------------------------
-- The gold that goes back
---------------------------------------------------------------------------
local settleGold
local function goldRecord() return SUP() and SUP().data and SUP().data.restockGold end

-- Gold taken and not yet seen going back: on disk at once, so a crash or a disconnect leaves the note.
-- The note keeps an amount for each shop (review 2026-12-16): + what a GET took, - what a buy there spent, - what a PUT line
-- moved; `taken` is their sum. Only what a line proves is taken off.
local function noteAdd(shop, from, n)
  local g = goldRecord() or { shops = {}, taken = 0 }
  g.shops = g.shops or {}
  g.at, g.from = os.time(), from or g.from
  g.shops[shop] = math.max(0, (g.shops[shop] or 0) + n)
  if g.shops[shop] == 0 then g.shops[shop] = nil end
  local sum = 0
  for _, v in pairs(g.shops) do sum = sum + v end
  g.taken = sum
  SUP().data.restockGold = (sum > 0 or g.also) and g or nil
  ataxiaSupplies_save()
end
-- A disconnect with a command on its way: nobody will see its answer, so the note says what it can have done (`also`).
local function noteOpen(shop, from, o)
  SUP().data.restockGold = goldRecord() or { shops = {}, taken = 0 }
  SUP().data.restockGold.also = openText(o)
  noteAdd(shop, from, 0)
end
local function noteTaken(r, n) noteAdd(r.shopName or "?", r.from, n) end

-- A note left by a run that did not see its gold go back: say so once a login (at load or at login), and at `levi restock`
-- (`always`).
function ataxiaRestock_warnUnconfirmed(always)
  local g = goldRecord()
  if not g or run() or ataxiaTemp.restockPut then return false end   -- a put in flight may still be seen
  if not always and ataxiaTemp.restockWarned then return false end
  ataxiaTemp.restockWarned = true
  say("RESTOCK -- a run of " .. os.date("%Y-%m-%d %H:%M", g.at or 0) .. ((g.taken or 0) > 0 and (" took " .. g.taken .. " gold from "
    .. tostring(g.from) .. " and no put-back was confirmed (a disconnect, a death or a refused PUT).") or " was cut off.")
    .. (g.also and " " .. g.also .. "." or "") .. " Check your gold; to put it back: put gold in "
    .. tostring(g.from) .. ". `aconfig restock goldok` clears this note.")
  return true
end

local function putDrop()
  local w = ataxiaTemp.restockPut
  if not w then return end
  if w.trig then killTrigger(w.trig) end
  if w.timer then killTimer(w.timer) end
  for _, k in ipairs({ "goldHandler", "addHandler" }) do if w[k] then killAnonymousEventHandler(w[k]); w[k] = nil end end
  ataxiaTemp.restockPut = nil
end

-- THE WATCH AFTER A RUN: { from, shop, left = the gold in our hand, put = our PUT has no answer yet, open = the run's last command that had
-- no answer when it ended }. It is not the run's: it outlives a run that ends, and a reload.
local function putDone(w)
  if not w.put and not w.open and ataxiaTemp.restockPut == w then putDrop() end
end

-- The open FILL or BUY came through after the run ended: a purchase as any other.
local function lateSpent(w, gp)
  local b = w.open.row
  w.open = nil
  b.at, b.gp = os.time(), gp or b.gp
  local cost = b.n * b.gp
  table.insert(SUP().data.buys, b)
  w.left = w.left - cost
  if goldRecord() then noteAdd(w.shop, w.from, -cost) else ataxiaSupplies_save() end
  say("RESTOCK -- one more " .. (b.kind == "fluid" and "refill" or "buy") .. " came through for " .. cost .. " gold (" .. b.n .. " x " .. b.item
    .. "): it was on its way when the run ended.")
  if b.id == "rift" and sendGMCP then sendGMCP("IRE.Rift.Request") end
  if w.left <= 0 then w.put = false end                  -- all of it is spent: nothing goes back
  putDone(w)
end

-- A BUY has no line that we know: its item, or our gold falling by exactly its price.
local function buyShows(w)
  local o, g = w.open, heldGold()
  if not o or o.what ~= "buy" then return end
  if o.seen or (o.held and g and o.held - g == o.row.n * o.row.gp) then lateSpent(w) end
end

local function armTimer(w)
  if w.timer then killTimer(w.timer) end
  w.timer = tempTimer(RS.PUT_WAIT, function()
    local out = {}
    for _, l in ipairs(w.lines) do if trim(l) ~= "" then out[#out + 1] = trim(l) end; if #out >= 3 then break end end
    putDrop()
    if w.put then
      say("RESTOCK -- the gold was NOT seen going back into " .. w.from .. " in " .. RS.PUT_WAIT .. " s ("
        .. (#out > 0 and ("the game said: " .. table.concat(out, " / ")) or "the game said nothing")
        .. "). GOLD shows what is in your hand. To put it back: put gold in " .. w.from .. ".")
    elseif w.open and w.open.what == "get" then
      say("RESTOCK -- " .. w.open.cmd .. " was not answered. GOLD shows what is in your hand.")
    end
  end)
end

local function armPut(w)
  ataxiaTemp.restockPut, w.lines = w, {}
  w.trig = tempRegexTrigger("^(.*)$", function()
    if isPrompt and isPrompt() then return end
    local l, o = line or "", w.open
    w.lines[#w.lines + 1] = l
    local got = o and o.what == "get" and tonumber(l:match("^You get (%d+) gold sovereigns? from "))
    if got then
      w.open, w.left = nil, w.left + got
      noteAdd(w.shop, w.from, got)
      if w.put then return end                           -- our PUT comes behind this GET and takes it too
      w.put = true
      armTimer(w)
      return send("put gold in " .. w.from, false)
    end
    local a = o and o.what == "fill" and ataxiaRestock_fillAnswer(l)
    if a and (not a.into or a.into == o.row.id) then
      if a.what == "filled" then return lateSpent(w, a.gp) end
      w.open = nil
      return putDone(w)
    end
    local n = tonumber(l:match("^You put (%d+) gold sovereigns? in "))
    if n then
      w.put, w.left = false, w.left - n
      if goldRecord() then noteAdd(w.shop, w.from, -n) end         -- only what the line moved
      say("RESTOCK -- " .. n .. " gold went back (" .. trim(l) .. ")")
      putDone(w)
    end
  end)
  if w.open and w.open.what == "buy" then
    w.goldHandler = registerAnonymousEventHandler("gmcp.Char.Status", function() buyShows(w) end)
    w.addHandler = registerAnonymousEventHandler("gmcp.Char.Items.Add", function()
      local i = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items.Add
      if type(i) ~= "table" or i.location ~= "inv" or not w.open then return end
      if ataxiaRestock_isItem(i.item, w.open.row.item) then w.open.seen = true; buyShows(w) end
    end)
  end
  armTimer(w)
end

-- Put `left` back and wait for the answer to `open`. A GET that is open with nothing in the hand: the PUT goes when its line comes.
-- Returns the gold that goes back.
local function putBack(from, shop, left, open)
  putDrop()
  local w = { from = from, shop = shop, left = left, put = left > 0, open = open }
  armPut(w)
  buyShows(w)
  if w.put then send("put gold in " .. from, false) end
  return w.left
end

-- The gold of this shop that was not spent goes back; all of it spent, nothing to put, and the note goes.
settleGold = function(r, open)
  local left, shop = (r.taken or 0) - (r.shopSpent or 0), r.shopName or "?"
  if r.offline then
    if open then noteOpen(shop, r.from, open) end
  elseif left > 0 or open then left = putBack(r.from, shop, left, open) end
  r.taken, r.shopSpent = 0, 0
  return left
end

-- What the run filled, and what of the plan is still missing (every ending of a run with fluids).
local function fluidReport(r, reason)
  for _, f in ipairs(r.fluids or {}) do
    if f.gotRift + f.gotVials > 0 then
      say("RESTOCK -- " .. f.fluid .. ": " .. f.gotRift .. " refills into the rift, " .. f.gotVials .. " vials, " .. goldText(f.gold) .. ".")
    end
  end
  for _, f in ipairs(r.fluids or {}) do
    local vials = r.noEmpty and 0 or f.wantVials
    if f.wantRift + vials > 0 then
      say("RESTOCK -- still short: " .. f.fluid .. ", " .. f.wantRift .. " refills of the rift and " .. vials .. " vials ("
        .. (f.why or ("the run ended: " .. reason)) .. ").")
    end
  end
end

-- Is the mapper on our own walk (and not on one that the player typed)?
local function ourWalk(r)
  if not (r.walkJob and mmp and mmp.autowalking) then return false end
  local path = mmp.speedWalkPath
  return type(path) ~= "table" or tonumber(path[#path]) == r.walkJob.room
end

-- Every ending comes here: the gold that is in our hand goes back, and the gold safety is on again. `late`: the command that got no
-- answer in its time; the answer can still come.
function ataxiaRestock_finish(reason, late)
  dropPending()
  local r = run()
  if not r then
    if ataxiaTemp.goldSafetyPaused then resumeSafety(); say("RESTOCK -- the gold safety is on again.") end
    return
  end
  local open = r.open or late
  if type(open) ~= "table" then open = nil end
  dropWatch(r)
  unguard(r)
  for _, k in ipairs({ "roomHandler", "arrivedHandler", "failedHandler", "stoppedHandler" }) do
    if r[k] then killAnonymousEventHandler(r[k]); r[k] = nil end
  end
  if r.walkTimer then killTimer(r.walkTimer); r.walkTimer = nil end
  ataxiaTemp.restock = nil
  if r.walking and ourWalk(r) and mmp.stop then pcall(mmp.stop) end
  r.leftAtEnd = settleGold(r, open)
  resumeSafety()
  local saved = r.bought == 0 or ataxiaSupplies_save()
  local left = r.leftAtEnd or 0
  say("RESTOCK -- ended: " .. tostring(reason or "done") .. ". Bought " .. r.bought .. " for " .. goldText(r.spent)
    .. " (cap " .. goldText(r.cap) .. ")"
    .. (left > 0 and (r.offline and ("; " .. left .. " gold was left in hand and NOT put back (no connection): put gold in " .. r.from .. " after the login")
      or ("; " .. left .. " gold left in hand goes back into " .. r.from)) or "")
    .. "; the gold safety is on again." .. (open and not late and (" " .. openText(open) .. ".") or "")
    .. (saved and "" or " The buys were not saved to disk."))
  fluidReport(r, tostring(reason or "done"))
  -- Our own rift table did not follow the fills from a tun (2026-12-21): the whole list anew.
  for _, f in ipairs(r.fluids or {}) do
    if f.gotRift > 0 and sendGMCP and not r.offline then sendGMCP("IRE.Rift.Request"); break end
  end
end

-- `levi restock stop` waits for the answer to an open command: its gold is counted before the rest goes back. True: the run ended here.
local function stopNow(r, open)
  if r.stopping then ataxiaRestock_finish(r.stopping, open); return true end
end

-- Asked before each step: a fight whose class event never comes (class_detect/001: it comes once for an attacker and their class, and not
-- at all with two attackers), or autobash switched on since. True: the run ended here.
local function busyEnds()
  local why = busyWith()
  if why then ataxiaRestock_finish(why); return true end
end

local nextShop

-- Each callback of a run runs under pcall: an error ends the run through ataxiaRestock_finish, so the gold goes back
-- and the gold safety is on again.
local function safe(r, fn)
  return function(...)
    local ok, e = pcall(fn, ...)
    if not ok and run() == r then ataxiaRestock_finish("an error: " .. tostring(e)) end
  end
end

-- The next step of a chain that a line started, after that line. A trigger that is made while a line is handled sees the same
-- line too (seen in Mudlet, 2026-12-24), and one "You pay ..." must never count twice.
local function later(r, fn) tempTimer(0, safe(r, function() if run() == r then return fn() end end)) end

local function record(r, job, row, n, gp)
  local buys = SUP().data.buys
  buys[#buys + 1] = { at = os.time(), kind = job.kind, shop = job.shop, room = job.room, item = row.desc, id = row.id, n = n, gp = gp }
  r.bought, r.spent = r.bought + n, r.spent + n * gp
  r.shopSpent = (r.shopSpent or 0) + n * gp
  if goldRecord() then noteAdd(r.shopName or "?", r.from, -(n * gp)) end   -- spent: no longer gold to put back
  if job.kind == "food" then r.foodBought = (r.foodBought or 0) + n end
  ataxiaSupplies_save()                          -- each buy is on disk at once: a crash mid-run keeps the record
  say("RESTOCK -- bought " .. n .. " x " .. row.desc .. " at " .. gp .. "gp = " .. goldText(n * gp) .. " (" .. job.shop .. ").")
end

-- Watch the game for `seconds`: `onLine(line)` for each row, `onAdd(item)` for each GMCP item that reaches the
-- inventory; `done()` ends early when it returns true; `finish(lines, open)` at the end, `open`: the command that got no answer in time.
local function watch(r, seconds, onLine, onAdd, finish)
  dropWatch(r)
  local lines = {}
  local function close(timedOut)
    if run() ~= r then return end
    local open = timedOut and r.open or nil
    dropWatch(r)
    finish(lines, open)
  end
  r.trig = tempRegexTrigger("^(.*)$", safe(r, function()
    if isPrompt and isPrompt() then return end
    local l = line or ""
    lines[#lines + 1] = l
    if onLine and onLine(l) then close() end
  end))
  if onAdd then
    r.addHandler = registerAnonymousEventHandler("gmcp.Char.Items.Add", safe(r, function()
      local a = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items.Add
      if type(a) == "table" and a.location == "inv" and onAdd(a.item or {}) then close() end
    end))
  end
  r.timer = tempTimer(seconds, safe(r, function() close(true) end))
end

local function heard(lines)
  local out = {}
  for _, l in ipairs(lines) do if trim(l) ~= "" then out[#out + 1] = trim(l) end; if #out >= 3 then break end end
  return #out > 0 and ("the game said: " .. table.concat(out, " / ")) or "the game said nothing"
end

-- Put back what this shop did not spend, then the next shop.
local function shopDone(r, job, why)
  settleGold(r)
  if why then say("RESTOCK -- " .. job.shop .. ": " .. why .. ".") end
  return nextShop(r)
end

local function buyNext(r, job)
  if run() ~= r or busyEnds() then return end
  local b = table.remove(job.buys, 1)
  if not b then
    if job.kind == "cure" and job.inr then send("inr all " .. job.inr, false) end
    return shopDone(r, job, nil)
  end
  if r.spent + b.n * b.row.gp > r.cap then return ataxiaRestock_finish("the cap of " .. goldText(r.cap) .. " is reached") end
  -- THE UNITS ARE THE BUY'S OWN NUMBER (review 2026-12-16), once the game shows the buy happened: an item of this name
  -- reaching the inventory (GMCP may group the units into one row, or send them late) or the gold we hold falling after
  -- our BUY. The game's own answer line to a BUY is not captured (live check 234); a refusal shows as neither. The gold
  -- spent is the cross-check: a sum unlike n x price is said.
  local adds, goldBefore, fell = 0, heldGold(), nil
  local function spentGold()
    local g = heldGold()
    if goldBefore and g and g < goldBefore then return goldBefore - g end
  end
  watch(r, RS.BUY_WAIT, function() fell = spentGold(); return fell ~= nil and adds > 0 end, function(item)
    if ataxiaRestock_isItem(item, b.row.desc) then adds, r.open.seen = adds + 1, true end
    fell = spentGold()
    return adds > 0 and fell ~= nil
  end, function(lines, open)
    fell = fell or spentGold()
    if adds == 0 and not fell then
      if stopNow(r, open) then return end
      return ataxiaRestock_finish("a refusal: BUY " .. b.n .. " " .. b.row.id .. " bought nothing (" .. heard(lines) .. ")", open)
    end
    if fell and fell ~= b.n * b.row.gp then
      say("RESTOCK -- " .. b.row.id .. ": the gold fell by " .. fell .. ", not " .. (b.n * b.row.gp) .. " (" .. b.n .. " x "
        .. b.row.gp .. "gp): counted as " .. b.n .. ".")
    end
    record(r, job, b.row, b.n, b.row.gp)
    if stopNow(r) then return end
    return buyNext(r, job)
  end)
  r.open = { what = "buy", cmd = "BUY " .. b.n .. " " .. b.row.id, held = goldBefore,
    row = { kind = job.kind, shop = job.shop, room = job.room, item = b.row.desc, id = b.row.id, n = b.n, gp = b.row.gp } }
  send("buy " .. b.n .. " " .. b.row.id, false)
end

-- Take `sum` gold in lots, each confirmed by its line; then `after(r, job)`.
local function takeGold(r, job, sum, after)
  if busyEnds() then return end
  if sum <= 0 then return after(r, job) end
  local lot = math.min(job.kind == "fluid" and RS.FLUID_LOT or RS.GOLD_LOT, sum)
  watch(r, RS.GOLD_WAIT, function(l)
    local n = tonumber(l:match("^You get (%d+) gold sovereigns? from "))
    if n then r.got = n; return true end
  end, nil, function(lines, open)
    local n = r.got
    r.got = nil
    if not n and stopNow(r, open) then return end
    if not n then return ataxiaRestock_finish("a refusal: GET " .. lot .. " GOLD FROM " .. r.from .. " (" .. heard(lines) .. ")", open) end
    r.taken = (r.taken or 0) + n
    noteTaken(r, n)
    if stopNow(r) then return end
    return later(r, function() return takeGold(r, job, sum - n, after) end)
  end)
  r.open = { what = "get", cmd = "GET " .. lot .. " GOLD", lot = lot }
  send("get " .. lot .. " gold from " .. r.from, false)
end

---------------------------------------------------------------------------
-- The fluids: the fills
---------------------------------------------------------------------------
-- The game's answer to a FILL, by its opening words -> { what, into, gp } or nil. The lines: kb/raw/live/2026-12-21_tun-refills_gold_ir.txt.
-- A fill's `text` names the fluid; `cut`: the line has no full stop, so the rest is in the next row.
function ataxiaRestock_fillAnswer(l)
  l = tostring(l or "")
  local text, cut = l:lower(), not l:find("%.%s*$") or nil
  local gp = l:match("^You pay (%d+) gold sovereigns? and fill your rift with ")
  if gp then return { what = "filled", into = "rift", gp = tonumber(gp), text = text, cut = cut } end
  if l:find("^You carefully turn a small spigot on ") then
    return { what = "filled", into = "empty", gp = tonumber(l:match(" paying (%d+) gold ")), text = text, cut = cut }
  end
  if l:find("^Your rift is too full") then return { what = "full", into = "rift" } end
  if l:find("^What do you wish to fill%?") then return { what = "noempty", into = "empty" } end
  if l:find("^There are no tuns matching that description") or l:find("^%s*FILL <container|RIFT> WITH <tun>") then return { what = "sold" } end
end

-- Put a fluid's open fills on the job of a shop: the job that waits for that shop, else a new one.
local function addFluidJob(r, f, s)
  f.tried[s.shop] = true
  local part = { f = f, fluid = f.fluid, gp = s.gp, listed = s.gp }
  for _, j in ipairs(r.jobs) do
    if j.kind == "fluid" and j.shop == s.shop then j.parts[#j.parts + 1] = part; return end
  end
  r.jobs[#r.jobs + 1] = { kind = "fluid", shop = s.shop, room = s.room, parts = { part } }
end

-- The gold for this job's fills, in whole fills, under what is left of the cap.
local function jobGold(r, job)
  local left, sum, fills, names = r.cap - r.spent, 0, 0, {}
  for _, p in ipairs(job.parts) do
    local want = p.f.wantRift + (r.noEmpty and 0 or p.f.wantVials)
    local n = math.min(want, math.floor((left - sum) / p.gp))
    sum, fills = sum + n * p.gp, fills + n
    names[#names + 1] = p.fluid .. " " .. n .. " x " .. p.gp .. "gp"
    if n < want then break end
  end
  return sum, fills, names
end

-- Is there still something to fill in this job? (The empty vials may be gone since the plan.)
local function jobWanted(r, job)
  for _, p in ipairs(job.parts) do
    if p.f.wantRift + (r.noEmpty and 0 or p.f.wantVials) > 0 then return true end
  end
  return false
end

-- This shop does not give us the fluid (`why`: "has no mending left", "cannot be reached"): the rest goes to its next shop, or is short.
local function moveOn(r, job, f, why, last)
  local n = f.wantRift + (r.noEmpty and 0 or f.wantVials)
  if n == 0 then return end
  local s, dear = nextFluidShop(f)
  if s then
    say("RESTOCK -- " .. job.shop .. " " .. why .. ": the rest at " .. s.shop .. " (" .. s.gp .. "gp).")
    return addFluidJob(r, f, s)
  end
  f.why = dear and tooDear(f, dear, n) or last
  say("RESTOCK -- " .. job.shop .. " " .. why .. ", and " .. (dear and f.why or "no other shop here has " .. f.fluid) .. ".")
end

-- One fill at a time, each on its own line. "The fluid's word names the tun" is INFERRED from the line of 2026-12-21 "There are no tuns
-- matching that description stocked in this shop.", which came when only the mending of that shop had run out (live check 782).
local function fillNext(r, job)
  if run() ~= r or busyEnds() then return end
  local part = job.parts[1]
  if not part then return shopDone(r, job) end
  local f = part.f
  if r.noEmpty then f.wantVials = 0 end                -- no empty vial is left: the vials are done
  if f.wantRift + f.wantVials == 0 then table.remove(job.parts, 1); return fillNext(r, job) end
  if r.spent + part.gp > r.cap then return ataxiaRestock_finish("the cap of " .. goldText(r.cap) .. " is reached") end
  local taken = (r.taken or 0) - (r.shopSpent or 0)
  if taken < part.gp then return takeGold(r, job, (jobGold(r, job)) - taken, fillNext) end
  local into = f.wantRift > 0 and "rift" or "empty"
  local cmd = "fill " .. into .. " with " .. part.fluid
  local a, text, cutRows
  watch(r, RS.FILL_WAIT, function(l)
    if text then text, cutRows = text .. " " .. l, cutRows + 1 end
    a = ataxiaRestock_fillAnswer(text or l)
    if a and a.into and a.into ~= into then a = nil end  -- an answer to another fill (the player's own)
    if a and a.cut and (cutRows or 0) < 2 then           -- a cut row: the fluid and the price can be in the next one
      text, cutRows = text or l, cutRows or 0
      return false
    end
    return a ~= nil
  end, nil, function(lines, open)
    if not a and stopNow(r, open) then return end
    if not a then return ataxiaRestock_finish("a refusal: " .. cmd:upper() .. " (" .. heard(lines) .. ")", open) end
    if a.what == "filled" then
      local gp = a.gp or part.gp
      part.gp = gp                                       -- the shop's own price for us (HELP 6.8.5: its policies)
      if into == "rift" then f.wantRift, f.gotRift = f.wantRift - 1, f.gotRift + 1
      else f.wantVials, f.gotVials = f.wantVials - 1, f.gotVials + 1 end
      f.gold = f.gold + gp
      r.bought, r.spent, r.shopSpent = r.bought + 1, r.spent + gp, (r.shopSpent or 0) + gp
      -- One row of `buys` for each fluid, target and price of a stop; on disk at once.
      local b = part.row
      if not b or b.id ~= into or b.gp ~= gp then
        b = { at = os.time(), kind = "fluid", shop = job.shop, room = job.room, item = part.fluid, id = into, n = 0, gp = gp }
        part.row = b
        table.insert(SUP().data.buys, b)
      end
      b.n = b.n + 1
      if goldRecord() then noteAdd(r.shopName or "?", r.from, -gp) else ataxiaSupplies_save() end
      if not a.text:find(part.fluid, 1, true) then
        return ataxiaRestock_finish("the tun gave another fluid than " .. part.fluid .. " (" .. heard(lines) .. ")")
      end
      if gp > RS.DEARER * part.listed then
        return ataxiaRestock_finish(job.shop .. " took " .. gp .. " gp for a refill of " .. part.fluid .. ", listed at " .. part.listed .. " gp")
      end
    elseif a.what == "full" then f.wantRift = 0
    elseif a.what == "noempty" then r.noEmpty = true
    else                                                 -- sold out here
      table.remove(job.parts, 1)
      moveOn(r, job, f, "has no " .. f.fluid .. " left", "sold out in every shop here that we can walk to")
    end
    if stopNow(r) then return end
    return later(r, function() return fillNext(r, job) end)
  end)
  r.open = { what = "fill", cmd = cmd:upper(),
    row = { kind = "fluid", shop = job.shop, room = job.room, item = part.fluid, id = into, n = 1, gp = part.gp } }
  send(cmd, false)
end

-- At a shop with tuns: say what is bought, pause the gold safety, then the fills take the gold and go.
local function atTun(r, job)
  local sum, fills, names = jobGold(r, job)
  say("RESTOCK -- " .. job.shop .. ": " .. fills .. " refills for " .. goldText(sum) .. ": " .. table.concat(names, ", ") .. ".")
  pauseSafety()
  r.shopSpent = 0
  return fillNext(r, job)
end

-- In the shop: WARES, choose, take the gold, buy.
local function atShop(r, job)
  if run() ~= r then return end
  r.walking = nil
  r.stops = (r.stops or 0) + 1
  r.shopRoom, r.shopName = job.room, job.shop
  if job.kind == "fluid" then return atTun(r, job) end
  local rows, more = {}, 0
  watch(r, RS.WARES_WAIT, function(l)
    if l:find("^%[Type MORE") and more < RS.MORE_MAX then more = more + 1; send("MORE", false); return false end
    local w = ataxiaRestock_parseWaresRow(l)
    if w then rows[#rows + 1] = w; return false end
    -- The first line after the rows ends the listing.
    return #rows > 0 and not l:find("^%-%-") and not l:find("^Proprietor:")
  end, nil, function(lines)
    if #rows == 0 then return shopDone(r, job, "WARES listed nothing that we can read (" .. heard(lines) .. ")") end
    local ordered
    if job.kind == "food" then ordered = ataxiaRestock_foodRows(rows)
    else ordered = ataxiaRestock_cureRows(rows, job.item) end
    local want = job.kind == "food" and (r.foodWant - (r.foodBought or 0)) or job.n
    local buys, units, gold, short = ataxiaRestock_choose(ordered, want, r.cap - r.spent)
    if #buys == 0 then
      if short == "cap" then return ataxiaRestock_finish("the cap of " .. goldText(r.cap) .. " is reached") end
      return shopDone(r, job, "no " .. (job.kind == "food" and "food" or job.item) .. " for sale here that we know")
    end
    job.buys, job.inr = buys, job.kind == "cure" and job.item or nil
    say("RESTOCK -- " .. job.shop .. ": buying " .. units .. " for " .. goldText(gold)
      .. (job.kind == "food" and " (the dearest food first)" or " (the cheapest row first)")
      .. (short == "cap" and "; the cap stops it there" or short == "stock" and "; the shop has no more" or "") .. ".")
    pauseSafety()
    r.shopSpent = 0
    takeGold(r, job, gold, buyNext)
  end)
  send("wares", false)
end

-- The mapper has no path: this shop is left out, the others are still visited. A fluid tries its next shop. Every other end of a walk can
-- be the player's own (mstop, another goto, a step by hand), and ends the run.
local function walkFailed(r, job, why)
  if run() ~= r or not r.walking or r.walkJob ~= job then return end
  r.walking, r.walkJob = nil, nil
  if r.walkTimer then killTimer(r.walkTimer); r.walkTimer = nil end
  if r.arrivedHandler then killAnonymousEventHandler(r.arrivedHandler); r.arrivedHandler = nil end
  if mmp and mmp.stop and mmp.autowalking then pcall(mmp.stop) end
  r.walkFails = r.walkFails or {}
  r.walkFails[#r.walkFails + 1] = job.shop .. " (" .. why .. ")"
  say("RESTOCK -- no walk to " .. job.shop .. ": " .. why .. ".")
  for _, p in ipairs(job.parts or {}) do moveOn(r, job, p.f, "cannot be reached", "no walk to " .. job.shop .. ": " .. why) end
  return later(r, function() return nextShop(r) end)
end

local function walkTo(r, job)
  if busyEnds() then return end
  if roomNum() == job.room then return atShop(r, job) end
  if not (mmp and mmp.gotoRoom) then return ataxiaRestock_finish("a walk failure: the mapper is not loaded") end
  r.walking, r.walkJob = true, job
  local function arrived()
    if run() ~= r or not r.walking or r.walkJob ~= job then return end
    if roomNum() == job.room then
      if r.arrivedHandler then killAnonymousEventHandler(r.arrivedHandler); r.arrivedHandler = nil end
      if r.walkTimer then killTimer(r.walkTimer); r.walkTimer = nil end
      return atShop(r, job)
    end
  end
  if r.arrivedHandler then killAnonymousEventHandler(r.arrivedHandler) end
  r.arrivedHandler = registerAnonymousEventHandler("mmapper arrived", safe(r, function()
    arrived()
    -- GMCP can trail the mapper's event: look once more.
    if run() == r and r.walking then tempTimer(1, safe(r, function()
      if roomNum() == job.room then return arrived() end
      if run() ~= r or not r.walking or r.walkJob ~= job then return end
      return ataxiaRestock_finish("the walk ended in room " .. tostring(roomNum()) .. ", not at " .. job.shop .. " (room " .. job.room .. ")")
    end)) end
  end))
  if r.walkTimer then killTimer(r.walkTimer) end
  r.walkTimer = tempTimer(RS.WALK_LIMIT, safe(r, function()
    r.walkTimer = nil
    return ataxiaRestock_finish("a walk failure: " .. job.shop .. " (not there after " .. RS.WALK_LIMIT .. " s)")
  end))
  say("RESTOCK -- walking to " .. job.shop .. " (room " .. job.room .. ").")
  mmp.gotoRoom(job.room)
end

nextShop = function(r)
  if run() ~= r then return end
  r.shopRoom = nil
  while true do
    local job = table.remove(r.jobs, 1)
    if not job then
      return ataxiaRestock_finish(r.walkFails and ("a walk failure: " .. table.concat(r.walkFails, ", ")
        .. (r.stops and "; the rest is done" or "")) or "done")
    end
    if job.kind == "food" and (r.foodBought or 0) >= r.foodWant then
      -- the target is met: the other food shops are not needed
    elseif job.kind == "fluid" and not jobWanted(r, job) then
      -- only vials were left for this shop, and none is empty any more
    elseif not job.room then
      say("RESTOCK -- " .. job.shop .. ": skipped, no walk (" .. tostring(job.why) .. ").")
    else
      return walkTo(r, job)
    end
  end
end

local function startRun(p)
  local set = settings()
  local r = { jobs = {}, bought = 0, spent = 0, cap = tonumber(set.cap) or ataxiaSupplies.CAP, from = ataxia_restockGoldFrom(),
    foodWant = 0, taken = 0 }
  if p.food and p.food.read and p.food.short > 0 then
    r.foodWant = p.food.short
    for _, s in ipairs(p.foodShops or {}) do r.jobs[#r.jobs + 1] = { kind = "food", shop = s.shop, room = s.room, why = s.why } end
  end
  if p.cures and p.cures.read then
    for _, b in ipairs(p.cures.buy) do
      r.jobs[#r.jobs + 1] = { kind = "cure", item = b.item, n = b.n, shop = b.shop, room = b.room, why = b.why }
    end
  end
  if p.fluids then
    r.fluids = {}
    for _, f in ipairs(p.fluids.rows) do
      if fluidN(f) > 0 then
        local w = { fluid = f.fluid, shops = f.shops, why = f.why, tried = {}, wantRift = f.riftN, wantVials = f.vialN,
          gotRift = 0, gotVials = 0, gold = 0 }
        r.fluids[#r.fluids + 1] = w
        if f.shop then addFluidJob(r, w, f.shop) end
      end
    end
  end
  if #r.jobs == 0 then return say("RESTOCK -- nothing to buy, or no shop recorded. Nothing was sent.") end
  local w = ataxiaTemp.restockPut                         -- the last run's: a GET line from now on is ours
  if w then w.open = nil; putDone(w) end
  ataxiaTemp.restock = r
  guard(r, function() return run() == r end, function(why, offline)
    r.offline = offline
    ataxiaRestock_finish(why .. (offline and " (the gold note stays for the next login)" or ""))
  end)
  -- Leaving the shop's room while we buy ends it (we did not walk: something moved us).
  r.roomHandler = registerAnonymousEventHandler("gmcp.Room.Info", function()
    if run() == r and r.shopRoom and not r.walking and roomNum() ~= r.shopRoom then
      ataxiaRestock_finish("a room change: we left " .. tostring(r.shopRoom) .. " for " .. tostring(roomNum()))
    end
  end)
  r.failedHandler = registerAnonymousEventHandler("mmapper failed path", safe(r, function()
    if run() == r and r.walking then walkFailed(r, r.walkJob, "the mapper found no path") end
  end))
  -- `mstop`. The mapper's own trigger 013 (no wormhole) stops and walks on to the same room at once: that is no stop.
  r.stoppedHandler = registerAnonymousEventHandler("mmapper stopped", safe(r, function()
    if run() ~= r or not r.walking then return end
    return later(r, function() if r.walking and not ourWalk(r) then ataxiaRestock_finish("the walk was stopped") end end)
  end))
  nextShop(r)
end

---------------------------------------------------------------------------
-- The commands
---------------------------------------------------------------------------
function ataxiaRestock_stop()
  if not run() then
    if ataxiaTemp.restockPending then
      dropPending()
      return say("RESTOCK -- stopped before it started: the plan is still being made, and nothing will be bought.")
    end
    return say("RESTOCK -- nothing is running.")
  end
  local r = run()
  if r.open and not r.stopping then                      -- a second stop does not wait
    r.stopping = "you stopped it"
    return say("RESTOCK -- stopping: waiting for the game's answer to the last command (at most 5 s).")
  end
  ataxiaRestock_finish("you stopped it")
end

-- Why GO may not run now, or nil. Asked when it is typed and again right before the run starts.
local function goBlocked()
  return not (ataxia_isMaintainer and ataxia_isMaintainer()) and "GO buys for the maintainer only for now; here is the plan"
    or busyWith()
end

-- The plan costs more than we hold, or nil. Food is not in it: its exact sum comes from WARES. A run never spends more than the cap.
local function tooLittleGold(p)
  local cost, held = 0, heldGold()
  for _, b in ipairs(p.cures and p.cures.buy or {}) do if b.room then cost = cost + b.n * b.gp end end
  for _, f in ipairs(p.fluids and p.fluids.rows or {}) do cost = cost + fluidCost(f) end
  cost = math.min(cost, tonumber(settings().cap) or cost)
  if held and cost > held then
    return "it costs " .. goldText(cost) .. " and we hold " .. goldText(held) .. " in the hand and the containers (the bank does not count)"
  end
end

-- `levi restock [dry|go|stop] [food|cures|all]`. The alias (aliases/.../210_Restock) is its only caller.
function ataxiaRestock_command(args)
  local words = {}
  for w in tostring(args or ""):lower():gmatch("%S+") do words[#words + 1] = w end
  local mode, what = "dry", "all"
  for _, w in ipairs(words) do
    if w == "dry" or w == "go" or w == "stop" then mode = w
    elseif w == "food" or w == "cures" or w == "all" then what = w
    else return say("RESTOCK -- levi restock [dry|go|stop] [food|cures|all]; '" .. w .. "' is neither.") end
  end
  if mode == "stop" then return ataxiaRestock_stop() end
  ataxiaRestock_warnUnconfirmed(true)
  if run() or ataxiaTemp.restockPending then return say("RESTOCK -- a run is going on: levi restock stop ends it.") end
  if ataxiaTemp.supplyFood or (ataxiaSupplies_busy and ataxiaSupplies_busy()) then
    return say("RESTOCK -- a supply check is asking the game; try again in a few seconds.")
  end
  local go = mode == "go"
  if go then
    local why = goBlocked()
    if why then say("RESTOCK -- go refused: " .. why .. "."); go = false end
  end
  local token = {}
  ataxiaTemp.restockPending = token
  local function alive() return ataxiaTemp.restockPending == token end
  guard(token, alive, function(why)
    dropPending()
    token.ended = true
    say("RESTOCK -- the plan is given up: " .. why .. ". Nothing was bought.")
  end)
  makePlan(what, go, alive, function(p)
    -- `levi restock stop` while the plan was being made clears the token: then nothing starts.
    if token.ended then return end
    if not alive() then return say("RESTOCK -- not started: it was stopped while the plan was made.") end
    dropPending()
    ataxiaRestock_printPlan(p)
    if not go then return end
    local why = goBlocked() or tooLittleGold(p)
    if why then return say("RESTOCK -- not started: " .. why .. ".") end
    startRun(p)
  end)
end

-- `aconfig restock [cap <n>|food <n>|gold <container>|horn on|off|<key> default|goldok]`. Only what the player sets is
-- saved; `<key> default` removes it, so the default of the code applies again (review 2026-12-16).
function ataxiaRestock_config(args)
  settings()
  local own = SUP().data.restock
  local text = trim(args):lower()
  local key, val = text:match("^(%a+)%s+(%S+)$")
  if text == "goldok" then SUP().data.restockGold = nil
  elseif val == "default" and (key == "cap" or key == "food" or key == "gold" or key == "horn") then own[key] = nil
  elseif key == "cap" and tonumber(val) and tonumber(val) >= 0 then own.cap = math.floor(tonumber(val))
  elseif key == "food" and tonumber(val) and tonumber(val) >= 0 then own.food = math.floor(tonumber(val))
  elseif key == "gold" then own.gold = val
  elseif key == "horn" and (val == "on" or val == "off") then own.horn = val == "on"
  elseif text ~= "" then
    return say("RESTOCK -- aconfig restock cap <gold> | food <target> | gold <container> | horn on|off | <key> default | goldok")
  end
  local set = settings()
  local saved = text == "" or ataxiaSupplies_save()
  say("RESTOCK -- cap " .. goldText(set.cap) .. " a run, food target " .. set.food .. ", gold from "
    .. (ataxia_restockGoldFrom and ataxia_restockGoldFrom() or "?") .. ", the horn " .. (set.horn and "counted" or "not counted")
    .. "." .. (saved and "" or " Not saved to disk."))
end

-- A reload while a run was going on (or a paused safety with no run): end it, so the gold safety is on again. A put-back
-- watch of the old load is made anew without a second PUT, unless the run's own put takes its place.
local inFlight = ataxiaTemp.restockPut
putDrop()
if ataxiaTemp.restock or ataxiaTemp.goldSafetyPaused or ataxiaTemp.restockPending then ataxiaRestock_finish("this script was reloaded") end
if inFlight and inFlight.from and not ataxiaTemp.restockPut then armPut(inFlight) end
-- A gold note from a run that did not see its gold go back: at load and at each login.
if ataxiaSupplies and ataxiaSupplies.data then ataxiaRestock_warnUnconfirmed() end
if ataxiaTemp.restockLoginHandler then killAnonymousEventHandler(ataxiaTemp.restockLoginHandler) end
ataxiaTemp.restockLoginHandler = registerAnonymousEventHandler("gmcp.Char.Name", function() ataxiaRestock_warnUnconfirmed() end)
-- Once a login: a disconnect opens the next one.
if ataxiaTemp.restockLogoutHandler then killAnonymousEventHandler(ataxiaTemp.restockLogoutHandler) end
ataxiaTemp.restockLogoutHandler = registerAnonymousEventHandler("sysDisconnectionEvent", function()
  local w = ataxiaTemp.restockPut
  if w and w.open then noteOpen(w.shop, w.from, w.open) end
  putDrop()                                              -- no answer comes any more; the note is told at the login
  ataxiaTemp.restockWarned = nil
end)
