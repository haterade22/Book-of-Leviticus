--[[mudlet
type: script
name: Cure Watch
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
    CURE WATCH (v4.7.787): how many sips of each salve and elixir are left DURING a wade, and an alarm before one is gone.

    2026-12-21, OURS: the last vial of mending ran out at 11:51:18 in ripple 52. The game said only "You have emptied a stygian vial of its
    salve.", which it says of any salve. For six minutes no broken limb was mended, and nothing told us; 30 vials of caloric were full.
    `levi supplies` (025) asks before a wade that begins with `gowade`; this asks in the tower, however the wade began.

    ELIXSUM costs no balance and no equilibrium (.claude/projects/supplies/README.md). Asked at each new ripple and when a vial runs empty, its
    rows hidden. The sips = the vials + the rift (GMCP): an empty vial refills itself from the rift while the rift has that fluid.
      LOW: under one hour of our highest measured use (SUP.NEED / SUP.LONG_HOURS). OUT: none, of a cure in VITAL or one that we had this session.
      OUT of mending also makes RESTORE go at once for broken limbs (024 "Broken limbs").
    Session state: ataxiaTemp.cureStock = { at, <fluid> = sips }, .cureAsk (the asking), .cureAskAt, .cureSaid, .cureSeen (had it this session),
    .cureRetry (the one ask that waits for its turn).
]]--

ataxiaCureWatch = ataxiaCureWatch or {}
ataxiaTemp = ataxiaTemp or {}
local W = ataxiaCureWatch

local FLUIDS = { "mending", "health", "mana", "restoration", "epidermal", "caloric", "immunity" }
local VITAL = { mending = true, health = true, mana = true, restoration = true } -- without one of these a wade ends
local RIPPLE_GAP = 60 -- s between two asks at a ripple line (WADE STATUS repeats it)
local EMPTY_GAP = 3   -- s between two asks after an empty vial
local WAIT = 6        -- s for the answer
local MORE_MAX = 5

local function now() return (getEpoch and getEpoch()) or os.time() end
local function inTower() return ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true end
local function say(text) if leviEcho then leviEcho("supply", text) elseif ataxiaEcho then ataxiaEcho(text) end end

-- Our highest use in one hour of a wade, or nil when it was never measured.
local function perHour(fluid)
  local SUP = ataxiaSupplies
  local need = SUP and SUP.NEED and tonumber(SUP.NEED[fluid])
  return need and need / (tonumber(SUP.LONG_HOURS) or 5) or nil
end

-- true: the game's last count says none is left. nil before the first count: unknown is not "out".
function W.out(fluid)
  local s = ataxiaTemp and ataxiaTemp.cureStock
  if type(s) ~= "table" or s[fluid] == nil then return nil end
  return s[fluid] <= 0
end

local WHAT_NOW = "Type <white>WADE STILL<reset> and leave: the run waits up to 48 hours. Restock (<white>levi restock dry cures<reset> shows the"
  .. " shops), then <white>WADE<reset> again."

-- The facts of the banner: "mending: none", "health: 180 sips, about 46 min".
function W.facts()
  local s, out = ataxiaTemp and ataxiaTemp.cureStock, {}
  local seen = ataxiaTemp and ataxiaTemp.cureSeen or {}
  if type(s) ~= "table" then return out end
  for _, f in ipairs(FLUIDS) do
    local n, rate = tonumber(s[f]), perHour(f)
    if n and n <= 0 and not (VITAL[f] or seen[f]) then -- never carried: no news, and no reason to stop
    elseif n and n <= 0 then out[#out + 1] = { fluid = f, n = 0, text = f .. ": <indian_red>none<reset>" }
    elseif n and rate and n < rate then
      out[#out + 1] = { fluid = f, n = n, text = string.format("%s: <white>%d<reset> sips, about %d min", f, n, math.floor(n / rate * 60)) }
    end
  end
  return out
end

-- On the boon screen, under the food banner (014 M.offerSummary): red only for a cure that is OUT.
function W.banner()
  if not inTower() then return false end
  local facts, names = W.facts(), {}
  if #facts == 0 then return false end
  local texts = {}
  for _, f in ipairs(facts) do
    texts[#texts + 1] = f.text
    if f.n == 0 then names[#names + 1] = f.fluid:upper() end
  end
  if #names > 0 and ataxia_boxEcho then ataxia_boxEcho("STILL THE WADE - NO " .. table.concat(names, ", NO "), "red") end
  say("CURES -- " .. table.concat(texts, "<grey>, <reset>") .. "." .. (#names > 0 and " " .. WHAT_NOW or ""))
  return true
end

-- After each count: a cure that is out or low, once, and again when it halved.
local function report()
  ataxiaTemp.cureSaid = ataxiaTemp.cureSaid or {}
  local said, new = ataxiaTemp.cureSaid, false
  local seen = {}
  for _, f in ipairs(W.facts()) do
    seen[f.fluid] = true
    local last = said[f.fluid]
    if not last or f.n <= last / 2 and f.n < last then said[f.fluid], new = f.n, true end
  end
  for f in pairs(said) do if not seen[f] then said[f] = nil end end -- restocked: the next shortage is news
  if new then W.banner() end
end

local function drop(q)
  if q.trig then killTrigger(q.trig) end
  if q.timer then killTimer(q.timer) end
end

local function finish(q)
  if ataxiaTemp.cureAsk ~= q then return end
  drop(q)
  ataxiaTemp.cureAsk = nil
  -- Cut or no answer: no new count. The old one stays: "mending is out" is still the last thing that the game said (review of v4.7.787).
  if not q.reader.elixDone then
    if ataxia_decision then ataxia_decision("supply", "no count", "ELIXSUM gave no whole answer in " .. WAIT .. " s") end
    return
  end
  local rift = type(ataxiaTemp.riftContents) == "table" and ataxiaTemp.riftContents or {}
  local s = { at = now() }
  ataxiaTemp.cureSeen = ataxiaTemp.cureSeen or {}
  for _, f in ipairs(FLUIDS) do
    local e = q.reader.elix[f]
    s[f] = (e and e.sips or 0) + (tonumber(rift[f]) or 0)
    if s[f] > 0 then ataxiaTemp.cureSeen[f] = true end
  end
  ataxiaTemp.cureStock = s
  if ataxia_decision then
    ataxia_decision("supply", "count", string.format("mending %d, health %d, mana %d sips (%s)", s.mending, s.health, s.mana, q.why))
  end
  report()
end

-- Ask ELIXSUM, hidden. Returns true when it went, else false and why.
function W.ask(why, gap)
  if not inTower() then return false, "not in the tower" end
  if not (ataxiaSupplies_reader and tempRegexTrigger) then return false, "the reader is not loaded" end
  if ataxiaTemp.supplies or ataxiaTemp.cureAsk then return false, "an answer is awaited" end
  -- Our hidden LDECK LIST (basher/010), or the player's: two lists with a pager each would mix. The third value tells W.onRipple.
  if ldm and (ldm.state and ldm.state.parsing or ldm.quiet and ldm.quiet()) then return false, "the legend deck's list is read", true end
  local t = now()
  if t - (tonumber(ataxiaTemp.cureAskAt) or -math.huge) < (gap or RIPPLE_GAP) then return false, "asked a moment ago" end
  local q = { reader = ataxiaSupplies_reader(), more = 0, why = tostring(why) }
  ataxiaTemp.cureAsk, ataxiaTemp.cureAskAt = q, t
  -- Only ELIXSUM's own rows are read and hidden: its header, its two rules, its rows, its pager. Every other line stays on the screen and
  -- goes to nobody's count (a fight's line, the player's own RIFT). The first prompt behind the header ends it, when no page is open.
  local open, pager = false, false
  q.trig = tempRegexTrigger("^(.*)$", function()
    if isPrompt and isPrompt() then
      if open and not pager then finish(q) end
      return
    end
    local l = line or ""
    if l:find("^Elixir%s+Sips%s+Vials") then open = true
    elseif not open then return
    elseif not (l:find("^%[Type MORE") or l:find("^%-%-%-%-%-") or ataxiaSupplies_parseElixRow(l)) then return end
    pager = q.reader.feed(l) == "more"
    deleteLine()
    if pager and q.more < MORE_MAX then
      q.more = q.more + 1
      send("MORE", false)
    end
    if q.reader.elixDone then finish(q) end
  end)
  q.timer = tempTimer(WAIT, function() finish(q) end)
  -- A fresh rift list first: our table missed the fills of mending, caloric and venom from a shop's tun (OURS, 2026-12-21: GMCP said 4000, the
  -- table none, 200 and 3800; cause unknown). The list came 0.06 s later, before the rows of an ELIXSUM sent right behind it.
  if sendGMCP then sendGMCP("IRE.Rift.Request") end
  send("elixsum", false)
  return true
end

-- Ask now, or ONCE more a few seconds later when it is refused: one timer for all.
local function askSoon(why, tries)
  local ok, no = W.ask(why, EMPTY_GAP)
  if not ok and inTower() and not ataxiaTemp.cureRetry and tries < 5 then
    ataxiaTemp.cureRetry = tempTimer(EMPTY_GAP + 0.1, function()
      ataxiaTemp.cureRetry = nil
      askSoon(why, tries + 1)
    end)
  end
  return ok, no
end

-- "You have emptied a stygian vial of its salve." (trigger mnemosyne/159): it names no salve, so we count.
-- Two vials within EMPTY_GAP s, or one while an answer is awaited: ONE later ask, or the last vial goes unseen (review of v4.7.787).
function W.onEmptied() return askSoon("a vial ran empty", 0) end

-- A new ripple (004 M.onRipple). Refused because the deck's list is read: not a ripple later, but when that list is in.
function W.onRipple()
  local ok, no, list = W.ask("a new ripple")
  if list then return askSoon("a new ripple", 0) end
  return ok, no
end
if ataxiaTemp.cureRetry then pcall(killTimer, ataxiaTemp.cureRetry); ataxiaTemp.cureRetry = nil end -- a reload

-- THE CLOCK OF A BROKEN LIMB (024 limbState) starts with the affliction, not with the next round that asks.
if registerAnonymousEventHandler then
  for _, id in ipairs(ataxiaTemp.cureWatchH or {}) do pcall(killAnonymousEventHandler, id) end
  local function start() if ataxiaBoonUse and ataxiaBoonUse.limbClock then pcall(ataxiaBoonUse.limbClock) end end
  local function look() if ataxiaBoonUse and ataxiaBoonUse.limbState then pcall(ataxiaBoonUse.limbState) end end
  ataxiaTemp.cureWatchH = { registerAnonymousEventHandler("aff gained", start), registerAnonymousEventHandler("aff cured", look) }
end
