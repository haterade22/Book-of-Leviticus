--[[mudlet
type: script
name: Sceptre Gems
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- SCEPTRE OF ENVIRONMENTS (v4.7.593): put the gems in with one command. `levi sceptre`.
--
-- User (2026-12-03), with 249 gems in the inventory: "That is a lot of gems to put in one by one, I would
-- like to automate this".
--
-- The game's rules (kb/items/environment-sceptre.md). An environment has three powers, at 1, 3 and 6 gems, and
-- none after that. So a seventh gem gives nothing, and a gem is worth 2 bound credits. An insert cannot be
-- undone, and it costs 2.0 s of balance (OURS, one reading). Thus:
--   * The plan is made from two fresh answers of the game, never from our memory: SCEPTRE INFO (how many each
--     environment has) and GMCP Char.Items.Inv (the gems we hold, with ids).
--   * Each environment gets at most what it needs for six. The rest stays in the inventory.
--   * One gem at a time, by its id. The game's insert line starts the next one.
--   * `levi sceptre` only shows. `insert` uses each gem for its own environment. `fill` does that too, and
--     then uses spare gems of other environments for what is still missing: it takes their attunement away
--     first (SCEPTRE UNATTUNE). No capture shows that answer, so the inventory must show an unattuned gem
--     before it goes in: an attuned one could go into its own, full environment.

ataxiaTemp = ataxiaTemp or {}
ataxiaSceptre = ataxiaSceptre or {}
local P = ataxiaSceptre

P.FULL = 6                                      -- gems for the third power
local AT = { [0] = 0, [1] = 1, [2] = 3, [3] = 6 } -- gems that a level stands for
local READ_FOR = 8        -- seconds to wait for both answers
local STEP_FOR = 6        -- seconds to wait for an insert line (the gem waits 2.0 s for balance)
local UNATTUNE_LOOK = 2   -- seconds after an UNATTUNE until we look at the inventory
local BALANCE = 2         -- seconds for one gem, for the estimate
local SAFE_HP = 90        -- below this percentage something hurts us
local HIT_QUIET = 60      -- seconds since a player's blow

local function say(s) ataxiaEcho(s) end
local function link(text, code, tip) cechoLink("<cyan>[" .. text .. "]", code, tip, true) end
local function key(env) return (tostring(env):lower():gsub("^%s+", ""):gsub("%s+$", "")) end

-- The environment of a gem, "" for a gem with no attunement, nil for another item.
function ataxiaSceptre_env(name)
  if type(name) ~= "string" or not name:find("scintillating gem", 1, true) then return nil end
  return name:match("scintillating gem of the (.+)$") or ""
end

-- How many gems are in: level 2 with "2/3" is 3 + 2.
function ataxiaSceptre_count(level, progress)
  return math.min(P.FULL, (AT[tonumber(level)] or 0) + (tonumber(tostring(progress):match("^(%d+)/%d+$")) or 0))
end

-- info: { [env key] = { name =, level =, count = } } from a whole SCEPTRE INFO list.
-- items: the inventory, { id =, name = }.
-- An environment with gems in our hands and no row in the list has no gem in the sceptre.
function ataxiaSceptre_plan(info, items)
  local env, free = {}, {}
  local function at(name)
    local k = key(name)
    if not env[k] then env[k] = { name = name, count = 0, gems = {} } end
    return env[k]
  end
  for _, r in pairs(info) do at(r.name).count = r.count end
  for _, it in ipairs(items) do
    local e = ataxiaSceptre_env(it.name)
    if e == "" then free[#free + 1] = { id = tostring(it.id) }
    elseif e then table.insert(at(e).gems, tostring(it.id)) end
  end

  local plan = { rows = {}, insert = {}, fill = {}, held = #free, full = 0, missing = 0 }
  for _, r in pairs(env) do plan.rows[#plan.rows + 1] = r end
  table.sort(plan.rows, function(a, b) return key(a.name) < key(b.name) end)

  local spare, short = {}, {}
  for _, r in ipairs(plan.rows) do
    table.sort(r.gems, function(a, b) return tonumber(a) < tonumber(b) end)
    r.held = #r.gems
    r.take = math.min(r.held, P.FULL - r.count)
    r.spare = r.held - r.take
    r.to = r.count + r.take
    r.fill = 0
    plan.held = plan.held + r.held
    if r.count >= P.FULL then plan.full = plan.full + 1 end
    for i = 1, r.take do plan.insert[#plan.insert + 1] = { id = r.gems[i], env = r.name } end
    for i = r.take + 1, r.held do spare[#spare + 1] = { id = r.gems[i], from = r.name, many = r.spare } end
    -- The first gem of an environment must be attuned (HELP), so an empty one cannot be filled.
    if r.to >= 1 and r.to < P.FULL then short[#short + 1] = r end
    plan.missing = plan.missing + P.FULL - r.to
  end
  -- The environments that have the most spare gems give first.
  table.sort(spare, function(a, b)
    if a.many ~= b.many then return a.many > b.many end
    if a.from ~= b.from then return a.from < b.from end
    return tonumber(a.id) < tonumber(b.id)
  end)
  local pool = {}
  for _, g in ipairs(free) do pool[#pool + 1] = { id = g.id, free = true } end
  for _, g in ipairs(spare) do pool[#pool + 1] = { id = g.id, from = g.from } end
  -- The smallest gap first. Only as many as reach the next power: a gem that reaches none is worth its credits.
  table.sort(short, function(a, b)
    if a.to ~= b.to then return a.to > b.to end
    return key(a.name) < key(b.name)
  end)
  for _, r in ipairs(short) do
    for _, goal in ipairs({ P.FULL, 3 }) do
      local n = goal - r.to
      if n > 0 and n <= #pool then
        for _ = 1, n do
          local g = table.remove(pool, 1)
          g.env = r.name
          plan.fill[#plan.fill + 1] = g
        end
        r.fill = n
        break
      end
    end
  end
  plan.spare = #pool + #plan.fill
  plan.left = #pool
  plan.pool = pool -- gems the sceptre has no use for: { id, from = env or nil, free = true or nil }
  return plan
end

-- ---------------------------------------------------------------------------------------------
-- Read: both answers of the game
-- ---------------------------------------------------------------------------------------------

local function job() return ataxiaTemp.sceptreJob end

local function drop(j)
  if j.timer then pcall(killTimer, j.timer); j.timer = nil end
  if j.more then pcall(killTrigger, j.more); j.more = nil end
  if j.tap then pcall(killTrigger, j.tap); j.tap = nil end
  if ataxiaTemp.sceptreJob == j then ataxiaTemp.sceptreJob = nil end
end

local function askInventory()
  sendGMCP("Char.Items.Inv")
  send("\n", false) -- the game answers a GMCP request at the next input
end

-- done(plan). One job at a time.
local function read(done)
  local j = { phase = "read", info = {}, n = 0 }
  ataxiaTemp.sceptreJob = j
  j.done = done
  j.more = tempRegexTrigger([[^\[Type MORE if you wish]], function() send("MORE", false) end)
  j.timer = tempTimer(READ_FOR, function()
    j.timer = nil
    if job() ~= j then return end
    drop(j)
    if j.n == 0 then
      say("Sceptre: SCEPTRE INFO gave no list. Without a sceptre, make it first: SCEPTRE FORM <gem>, with the number of an attuned gem.")
    elseif not j.whole then
      say("Sceptre: the list of SCEPTRE INFO did not end, so nothing is planned. Try again.")
    else
      say("Sceptre: the game did not send the inventory, so nothing is planned. Try again.")
    end
  end)
  send("sceptre info", false)
  askInventory()
end

local function readDone(j)
  if not (j.whole and j.items) then return end
  drop(j)
  j.done(ataxiaSceptre_plan(j.info, j.items))
end

-- A row of SCEPTRE INFO (trigger 808, as the next one): "River   1   1/2", "Forest   3   n/a".
function ataxiaSceptre_row(name, level, progress)
  local j = job()
  if not j or j.phase ~= "read" or j.whole then return end
  if not j.info[key(name)] then j.n = j.n + 1 end
  j.info[key(name)] = { name = name, level = tonumber(level), count = ataxiaSceptre_count(level, progress) }
end

-- A row of dashes. The one after the rows ends the list.
function ataxiaSceptre_rule()
  local j = job()
  if not j or j.phase ~= "read" or j.whole or j.n == 0 then return end
  j.whole = true
  readDone(j)
end

-- ---------------------------------------------------------------------------------------------
-- Insert
-- ---------------------------------------------------------------------------------------------

-- Why we must not spend balance now, or nil.
local function danger()
  local ex = ataxia.mnemosyne and ataxia.mnemosyne.explore
  if ex and ex.on and not ex.pausedAtBoon then return "the explorer is on" end
  if ataxiaBasher and ataxiaBasher.enabled and ataxia.denizensHere and next(ataxia.denizensHere) then
    return "the basher is on and a denizen is here"
  end
  local hp = tonumber(ataxia.vitals and ataxia.vitals.hpp)
  if hp and hp < SAFE_HP then return "your health is below " .. SAFE_HP .. "%" end
  -- A player hit us lately (v4.7.708's clock: classDetect.attackerRecent, ataxia_playerHitRecent of deffing/008).
  local recent, age
  if classDetect and classDetect.attackerRecent then recent, age = classDetect.attackerRecent(HIT_QUIET)
  elseif ataxia_playerHitRecent then recent, age = ataxia_playerHitRecent(HIT_QUIET) end
  if recent then return "a player hit you " .. math.floor(tonumber(age) or 0) .. " seconds ago (under " .. HIT_QUIET .. ")" end
end

local function stopped(j, why)
  drop(j)
  if j.waiting then send("clearqueue free", false) end
  say("Sceptre: stopped after " .. j.ok .. " of " .. #j.queue .. " gems: " .. why
    .. ". `levi sceptre` shows what is left; the same command goes on.")
end

local step

local function arm(j, seconds, fn)
  if j.timer then pcall(killTimer, j.timer) end
  j.timer = tempTimer(seconds, function()
    j.timer = nil
    if job() == j then fn() end
  end)
end

local function sendInsert(j, g)
  j.waiting = g
  -- The free queue waits for the balance that the last gem took.
  send("queue add free sceptre insert " .. g.id .. (g.free and (" " .. g.env:lower()) or ""), false)
  arm(j, STEP_FOR, function()
    if g.again then return stopped(j, "the game did not confirm gem" .. g.id .. " (" .. g.env .. ")") end
    g.again = true
    step()
  end)
end

local function sendUnattune(j, g)
  j.waiting = g
  g.asked = (g.asked or 0) + 1
  send("queue add free sceptre unattune " .. g.id, false)
  arm(j, UNATTUNE_LOOK, function()
    j.looking = true
    askInventory()
    arm(j, STEP_FOR, function() stopped(j, "the game did not send the inventory") end)
  end)
end

step = function()
  local j = job()
  if not j or j.phase ~= "run" then return end
  local g = j.queue[j.at]
  if not g then
    drop(j)
    say("Sceptre: " .. j.ok .. " gems are in. I ask the game for the new list.")
    return read(P.show)
  end
  local why = danger()
  if why then return stopped(j, why) end
  if g.from and not g.free then return sendUnattune(j, g) end
  return sendInsert(j, g)
end

-- "You insert a scintillating gem of the River into the sceptre, it snapping into place ..." (trigger 809).
function ataxiaSceptre_inserted(name)
  local j = job()
  local g = j and j.phase == "run" and j.waiting
  if not g then return end
  -- Another environment: a gem that you put in by hand. The name of an unattuned gem in this line is not known.
  if not g.free and key(ataxiaSceptre_env(name) or "") ~= key(g.env) then return end
  j.waiting = nil
  j.ok, j.at = j.ok + 1, j.at + 1
  local after = j.queue[j.at]
  if after and key(after.env) ~= key(g.env) or j.ok % 25 == 0 then
    say(string.format("Sceptre: %s done, %d of %d gems are in.", g.env, j.ok, #j.queue))
  end
  step()
end

-- After an UNATTUNE: the gem in our hands must show it. A gem with a new number counts too.
local function look(j, items)
  j.looking = nil
  local g = j.queue[j.at]
  local new
  for _, it in ipairs(items) do
    local id, env = tostring(it.id), ataxiaSceptre_env(it.name)
    if id == g.id then
      if not env or env == "" then g.free = true return step() end -- it has lost "of the <environment>"
      if g.asked < 2 then return step() end
      return stopped(j, "gem" .. id .. " is still attuned to " .. env)
    elseif env == "" and not j.known[id] then
      new = new or id
    end
  end
  if not new then return stopped(j, "gem" .. g.id .. " is gone and no unattuned gem came") end
  j.known[new] = true
  g.id, g.free = new, true
  step()
end

-- gmcp.Char.Items.List, while a job runs.
function ataxiaSceptre_onList()
  local j = job()
  local l = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items.List
  if not j or type(l) ~= "table" or l.location ~= "inv" or type(l.items) ~= "table" then return end
  if j.phase == "read" and not j.items then
    j.items = l.items
    readDone(j)
  elseif j.phase == "run" and j.looking then
    look(j, l.items)
  elseif j.phase == "trade" and j.state == "count" then
    P.tradeCounted(j, l.items)
  end
end

-- ---------------------------------------------------------------------------------------------
-- Trade in: the spare gems for bound credits (`levi sceptre tradein [dry|go|stop]`)
-- ---------------------------------------------------------------------------------------------
-- The maintainer (2026-12-16), all 37 environments full and 186 surplus gems: "lets then automatically trade in
-- anything that we have for gems and offer that option to the player, so our inventory is nice and clean." Then:
-- keep a reserve of 12 gems, and one confirmation for the whole batch (typing `go` is that confirmation).
--
-- What is known. HELP 19.25.6: the sceptre itself cannot be traded in; each gem trades in for 2 bound credits.
-- HELP 19.10.13: ARTEFACT <id> TRADEIN [CONFIRM] (the game answers "To complete this trade in, enter: ARTEFACT <id>
-- TRADEIN CONFIRM", then "You take and tradein <item>, receiving N Bound Credits ...": kb/raw/live/
-- artefact_tradein_2026-12-03.txt), and PROMO TRADEIN for a promotional item that does not trade that way.
-- CAPTURED 2026-12-16 (kb/raw/live/2026-12-16_sceptre-gem-tradein-offer.txt): `artefact <gem> tradein` answers "You
-- may trade in a scintillating gem of the Ocean and receive 2 Bound Credits for the trade." and "To complete this
-- trade in, enter: ARTEFACT <id> TRADEIN CONFIRM". So ARTEFACT goes first; PROMO only once if the game refuses. The
-- credit line after CONFIRM is still UNVERIFIED (live check 254), and the confirm line is the game's own words, checked, never one we make up. Every gem
-- starts with the ask form (no CONFIRM); the game's prompt names the price before we confirm. A credit line that is
-- not 2, or that names an item that is not a gem, stops the run. Silence or a line we do not know stops it too,
-- and the stop prints what the game said. The sceptre is never sent: only ids from the gem list of the plan.
P.RESERVE = 12            -- gems that stay, with a spread of types
local PACE = 2            -- seconds between two gems
local ASK_FOR = 6         -- seconds to wait for an answer
local CREDITS = 2         -- bound credits for one gem (HELP 19.25.6)
local CMDS = {
  { name = "ARTEFACT", ask = "artefact %s tradein", confirm = "ARTEFACT %s TRADEIN CONFIRM" },
  { name = "PROMO",    ask = "promo tradein %s",    confirm = "PROMO TRADEIN %s CONFIRM" },
}
local REFUSE = {
  "cannot be traded", "can't be traded", "cannot trade", "can't trade", "unable to trade", "not be traded in",
  "not an artefact", "not a promotional", "not eligible", "not tradeable", "not tradable", "does not qualify",
  "no such", "you have no", "you do not have", "huh?", "i don't understand", "unknown command",
}

local function byNumber(a, b) return tonumber(a) < tonumber(b) end

-- plan: the result of ataxiaSceptre_plan. The gems that the sceptre has no use for (plan.pool) are the ones to
-- trade in, less a reserve that keeps one gem of each type in turn (the type is its attunement).
-- Returns { trade = { {id, env} ... }, keep = { {id, env} ... }, credits = n, types = n }.
function ataxiaSceptre_tradePlan(plan, reserve)
  reserve = reserve or P.RESERVE
  local groups, keys = {}, {}
  for _, g in ipairs(plan.pool or {}) do
    local env = g.from or ""
    local k = key(env)
    if not groups[k] then groups[k] = { name = env, ids = {} }; keys[#keys + 1] = k end
    table.insert(groups[k].ids, tostring(g.id))
  end
  table.sort(keys)
  for _, k in ipairs(keys) do table.sort(groups[k].ids, byNumber) end
  local want = math.min(reserve, #(plan.pool or {}))
  local keep, kept = {}, {}
  local round = 1
  while #keep < want do
    for _, k in ipairs(keys) do
      local id = groups[k].ids[round]
      if id and #keep < want then keep[#keep + 1] = { id = id, env = groups[k].name }; kept[id] = true end
    end
    round = round + 1
  end
  local trade = {}
  for _, k in ipairs(keys) do
    for _, id in ipairs(groups[k].ids) do
      if not kept[id] then trade[#trade + 1] = { id = id, env = groups[k].name } end
    end
  end
  table.sort(trade, function(a, b) return byNumber(a.id, b.id) end)
  return { trade = trade, keep = keep, credits = #trade * CREDITS, types = #keys }
end

local function tradeWhy(action, text)
  if ataxia_decision then pcall(ataxia_decision, "sceptre", action, text) end
end

-- A line of chat, a say or a tell is never a refusal (the other three lines are anchored at both ends).
local function chatty(text)
  if text:find("^%(") or text:find('"', 1, true) then return true end
  local low = text:lower()
  return low:find(" says,", 1, true) or low:find(" tells you", 1, true) or low:find("^you say,") or low:find("^you tell ")
    or low:find(" whispers", 1, true) or low:find(" shouts", 1, true) or low:find(" yells", 1, true)
end

-- The three lines of kb/raw/live/artefact_tradein_2026-12-03.txt, each anchored at both ends:
--   "You may trade in Anake's Hood and receive 266 Bound Credits for the trade."  -> "offer", the item, the credits
--   "To complete this trade in, enter: ARTEFACT 578658 TRADEIN CONFIRM"          -> "prompt", the command
--   "You take and tradein Anake's Hood, receiving 266 Bound Credits in preparation for a later purchase." -> "ok"
local function classify(text)
  local item, n = text:match("^You may trade in (.-) and receive (%d+) Bound Credits? for the trade%.?$")
  if item then return "offer", item, tonumber(n) end
  local c = text:match("^To complete this trade in, enter: (.+)$")
  if c then return "prompt", c end
  item, n = text:match("^You take and tradein (.-), receiving (%d+) Bound Credits?")
  if item then return "ok", item, tonumber(n) end
  if chatty(text) then return nil end -- a refusal is a loose phrase: never from chat
  local low = text:lower()
  for _, s in ipairs(REFUSE) do
    if low:find(s, 1, true) then return "refuse" end
  end
end

local function left(j) return (j.held or 0) - j.ok end

local function tradeSummary(j)
  return string.format("%d gems traded, %d bound credits seen, %d gems left", j.ok, j.credits, left(j))
end

function P.tradeStop(j, why)
  drop(j)
  local lines = #j.heard > 0 and table.concat(j.heard, " | ") or "(nothing)"
  say("Sceptre: trade-in stopped: " .. why .. ". " .. tradeSummary(j) .. ". The game said: " .. lines
    .. ". The same command goes on with what is left; please file these lines (docs/live-checks.md).")
  tradeWhy("hold", "tradein stopped: " .. why .. "; " .. tradeSummary(j))
end

local tradeNext

local function tradeAsk(j)
  local g = j.queue[j.at]
  if not tostring(g.id):match("^%d+$") then return P.tradeStop(j, "a gem id is not a number") end
  j.state, j.offer = "ask", nil
  local cmd = CMDS[j.ci].ask:format(g.id)
  tradeWhy("tradein-ask", cmd .. " (" .. (g.env ~= "" and g.env or "unattuned") .. ")")
  send(cmd, false)
  arm(j, ASK_FOR, function() P.tradeStop(j, "no answer that I know within " .. ASK_FOR .. " seconds") end)
end

tradeNext = function(j)
  if job() ~= j then return end
  local g = j.queue[j.at]
  if not g then
    drop(j)
    say("Sceptre: trade-in done. " .. tradeSummary(j) .. ".")
    tradeWhy("tradein-done", tradeSummary(j))
    return
  end
  local why = danger()
  if why then return P.tradeStop(j, why) end
  j.heard = {}
  -- The reserve is counted in the live inventory before each gem, not from the plan of the start.
  j.state = "count"
  askInventory()
  arm(j, ASK_FOR, function() P.tradeStop(j, "the game did not send the inventory") end)
end

-- gmcp.Char.Items.List while a trade counts: the gem must be in it, and what stays must not fall below the floor.
function P.tradeCounted(j, items)
  local g = j.queue[j.at]
  local total, found = 0, false
  for _, it in ipairs(items) do
    if ataxiaSceptre_env(it.name) then
      total = total + 1
      if tostring(it.id) == tostring(g.id) then found = true end
    end
  end
  if not found then return P.tradeStop(j, "gem " .. g.id .. " is not a scintillating gem in your inventory") end
  if total - 1 < j.floor then
    return P.tradeStop(j, "the reserve: " .. total .. " gems in the inventory, " .. j.floor .. " must stay")
  end
  tradeAsk(j)
end

-- Every line of the game while a trade waits for an answer (a temp trigger on every line).
function ataxiaSceptre_tradeLine(text)
  local j = job()
  if not j or j.phase ~= "trade" or (j.state ~= "ask" and j.state ~= "confirm") then return end
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then return end
  if #j.heard < 8 then j.heard[#j.heard + 1] = text end
  local g = j.queue[j.at]
  local kind, a, b = classify(text)
  if kind == "offer" then
    if not a:find("scintillating gem", 1, true) then return P.tradeStop(j, "the game offers to trade in '" .. a .. "', not a gem") end
    if b ~= CREDITS then return P.tradeStop(j, "the game offers " .. tostring(b) .. " credits, a gem is " .. CREDITS) end
    j.offer = true
  elseif kind == "prompt" then
    if j.state == "confirm" then return P.tradeStop(j, "the game asked for a confirmation twice") end
    -- Only the exact commands of the capture, for THIS gem, after a price line that named a gem for 2 credits.
    local cmd
    for _, c in ipairs(CMDS) do if a == c.confirm:format(g.id) then cmd = a end end
    if not cmd then return P.tradeStop(j, "the confirm line of the game is not one I trust (" .. a .. ")") end
    if not j.offer then return P.tradeStop(j, "no price line came before the confirm line") end
    j.state = "confirm"
    tradeWhy("tradein-confirm", cmd)
    send(cmd, false)
    arm(j, ASK_FOR, function()
      P.tradeStop(j, "no answer after the confirm for gem " .. g.id .. "; its result is not known, look at the inventory")
    end)
  elseif kind == "ok" then
    j.ok, j.credits, j.learned = j.ok + 1, j.credits + (b or 0), true
    tradeWhy("tradein-ok", "gem " .. g.id .. ": " .. text)
    if b ~= CREDITS then return P.tradeStop(j, "the game paid " .. tostring(b) .. " credits, a gem is " .. CREDITS) end
    if not a:find("scintillating gem", 1, true) then return P.tradeStop(j, "the item that went was '" .. a .. "', not a gem") end
    j.at, j.state = j.at + 1, "pace"
    arm(j, PACE, function() tradeNext(j) end)
  elseif kind == "refuse" then
    if j.state == "ask" and not j.learned and not j.other then
      j.other, j.ci = true, 2
      tradeWhy("tradein-refused", CMDS[1].name .. " refused: " .. text .. "; trying " .. CMDS[2].name)
      return tradeAsk(j)
    end
    P.tradeStop(j, "the game refused (" .. CMDS[j.ci].name .. ")")
  end
end

local function tradeStart(plan)
  local tp = ataxiaSceptre_tradePlan(plan)
  if #tp.trade == 0 then
    return say("Sceptre: nothing to trade in: " .. #(plan.pool or {}) .. " spare gems, and the reserve is " .. P.RESERVE .. ".")
  end
  local why = danger()
  if why then return say("Sceptre: not now, because " .. why .. ".") end
  local j = { phase = "trade", queue = tp.trade, at = 1, ok = 0, credits = 0, ci = 1, held = plan.held, heard = {},
    floor = plan.held - #(plan.pool or {}) + #tp.keep } -- the gems the sceptre can use, and the reserve
  ataxiaTemp.sceptreJob = j
  j.tap = tempRegexTrigger([[^(.+)$]], function() ataxiaSceptre_tradeLine(line) end)
  say(string.format("Sceptre: trading in %d gems (%d bound credits), one every %d seconds, the first one as a probe. "
    .. "`levi sceptre tradein stop` stops it.", #tp.trade, tp.credits, PACE))
  tradeWhy("tradein-start", #tp.trade .. " gems, keep " .. #tp.keep)
  tradeNext(j)
end

function P.tradeShow(plan)
  local tp = ataxiaSceptre_tradePlan(plan)
  local pool = #(plan.pool or {})
  cecho(string.format("\n<gold>Sceptre trade-in: you hold %d gems. The sceptre has a use for %d, %d are spare.\n",
    plan.held, plan.held - pool, pool))
  if #tp.keep > 0 then
    local seen, names = {}, {}
    for _, g in ipairs(tp.keep) do
      local n = g.env ~= "" and g.env or "unattuned"
      if not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    cecho(string.format("<grey>  Kept as a reserve: %d gems of %d types (%s).\n", #tp.keep, #names,
      table.concat(names, ", ", 1, math.min(#names, 6)) .. (#names > 6 and ", ..." or "")))
  end
  if #tp.trade == 0 then return cecho("<green>  Nothing to trade in.\n") end
  cecho(string.format("<yellow>  %d gems would go, %d bound credits (2 each). Nothing is sent.\n", #tp.trade, tp.credits))
  cecho("<orange>  LEVI SCEPTRE TRADEIN GO sends it: that is your one confirmation for the whole batch. A trade-in cannot be undone.\n")
  cecho("<grey>  The game's answer to a gem is not captured yet: the first gem is a probe (ARTEFACT TRADEIN, which asks first; PROMO TRADEIN only if refused).\n")
end

function P.tradeCommand(arg)
  if arg == "" or arg == "dry" then return read(P.tradeShow) end
  if arg ~= "go" then return say("LEVI SCEPTRE TRADEIN shows the list. LEVI SCEPTRE TRADEIN GO trades the spare gems in; LEVI SCEPTRE TRADEIN STOP stops it.") end
  local why = danger()
  if why then return say("Sceptre: not now, because " .. why .. ".") end
  read(tradeStart)
end

-- ---------------------------------------------------------------------------------------------
-- The command
-- ---------------------------------------------------------------------------------------------

local function minutes(n)
  local s = n * BALANCE
  return s < 90 and (s .. " seconds") or ("about " .. math.ceil(s / 60) .. " minutes")
end

local function run(queue, known)
  if #queue == 0 then return say("Sceptre: no gem to insert.") end
  ataxiaTemp.sceptreJob = { phase = "run", queue = queue, at = 1, ok = 0, known = known }
  say("Sceptre: " .. #queue .. " gems, " .. minutes(#queue) .. ". `levi sceptre stop` stops it.")
  step()
end

local function start(fill)
  read(function(plan)
    local queue, known = {}, {}
    for _, g in ipairs(plan.insert) do queue[#queue + 1] = g end
    if fill then for _, g in ipairs(plan.fill) do queue[#queue + 1] = g end end
    for _, g in ipairs(plan.fill) do if g.free then known[g.id] = true end end
    run(queue, known)
  end)
end

function P.show(plan)
  cecho(string.format("\n<gold>Sceptre: %d of %d environments have all three powers (6 gems). You hold %d gems.\n",
    plan.full, #plan.rows, plan.held))
  local head
  for _, r in ipairs(plan.rows) do
    if r.take > 0 or r.to < P.FULL or r.fill > 0 then
      if not head then
        head = true
        cecho("<grey>  Environment              In it  You hold  Insert  Then  Spare\n")
      end
      cecho(string.format("<%s>  %-24s %5d %9d %7d %5d %6d%s\n", r.to + r.fill >= P.FULL and "green" or "yellow",
        r.name, r.count, r.held, r.take, r.to, r.spare,
        r.fill > 0 and ("  <cyan>+" .. r.fill .. " spare gems of others = " .. (r.to + r.fill)) or ""))
    end
  end
  if #plan.insert > 0 then
    cecho("  ")
    link("insert " .. #plan.insert .. " gems", "ataxiaSceptre_command('insert')", "LEVI SCEPTRE INSERT")
    cecho("<grey> each into its own environment, " .. minutes(#plan.insert) .. "\n")
  end
  if #plan.fill > 0 then
    cecho("  ")
    link((#plan.insert > 0 and "insert them and " or "insert ") .. #plan.fill .. " spare gems",
      "ataxiaSceptre_command('fill')", "LEVI SCEPTRE FILL")
    cecho("<grey> the spare ones lose their attunement and fill what is short\n")
  end
  if #plan.insert + #plan.fill > 0 then
    cecho("<orange>  An insert cannot be undone. No environment gets more than six.\n")
  else
    cecho("<green>  Nothing to insert.\n")
  end
  if plan.left > 0 then
    cecho(string.format("<grey>  %d gems stay over. The sceptre has no use for them; HELP ENVIRONMENT SCEPTRE: 2 bound credits each (%d).\n",
      plan.left, plan.left * 2))
    cecho("  ")
    link("trade in the spare gems", "ataxiaSceptre_command('tradein')", "LEVI SCEPTRE TRADEIN")
    cecho("<grey> shows the list first; nothing is sent until you type LEVI SCEPTRE TRADEIN GO\n")
  end
end

-- `levi sceptre`, `levi sceptre insert`, `levi sceptre fill`, `levi sceptre stop`, `levi sceptre tradein [dry|go|stop]`
function ataxiaSceptre_command(verb, arg)
  verb, arg = key(verb or ""), key(arg or "")
  local j = job()
  if verb == "stop" or (verb == "tradein" and arg == "stop") then
    if not j then return say("Sceptre: nothing runs.") end
    if j.phase == "trade" then return P.tradeStop(j, "you stopped it") end
    if j.phase == "run" then return stopped(j, "you stopped it") end
    drop(j)
    return say("Sceptre: stopped.")
  end
  if j then
    if j.phase == "trade" then
      return say("Sceptre: " .. j.ok .. " of " .. #j.queue .. " gems are traded in. `levi sceptre tradein stop` stops it.")
    end
    return say(j.phase == "run" and ("Sceptre: " .. j.ok .. " of " .. #j.queue .. " gems are in. `levi sceptre stop` stops it.")
      or "Sceptre: I wait for the game's lists.")
  end
  if verb == "" then return read(P.show) end
  if verb == "tradein" then return P.tradeCommand(arg) end
  if verb ~= "insert" and verb ~= "fill" then
    return say("LEVI SCEPTRE shows the plan. LEVI SCEPTRE INSERT, LEVI SCEPTRE FILL and LEVI SCEPTRE STOP do the work. LEVI SCEPTRE TRADEIN [DRY|GO|STOP] trades the spare gems in.")
  end
  local why = danger()
  if why then return say("Sceptre: not now, because " .. why .. ". Each gem takes your balance for 2 seconds.") end
  start(verb == "fill")
end

-- Reload-safe: one handler, and no job of the old code goes on.
if ataxiaTemp.sceptreJob then
  local was = ataxiaTemp.sceptreJob
  drop(was)
  if was.phase == "trade" and ataxiaEcho then
    ataxiaEcho("Sceptre: a gem trade-in was running: the last gem's result is unknown; check your credits.")
  end
end
if ataxiaTemp.sceptreHandler and killAnonymousEventHandler then
  pcall(killAnonymousEventHandler, ataxiaTemp.sceptreHandler)
end
ataxiaTemp.sceptreHandler = registerAnonymousEventHandler("gmcp.Char.Items.List",
  function() if ataxiaSceptre_onList then ataxiaSceptre_onList() end end)
