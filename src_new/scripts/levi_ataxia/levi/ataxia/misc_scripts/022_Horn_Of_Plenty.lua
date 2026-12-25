--[[mudlet
type: script
name: Horn Of Plenty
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

-- The horn's GET and EAT, and the Obligate Carnivore's corpse EAT, are sent by a hunger line, not by the player: marked as an automatic sender,
-- so the nightly refresh (misc_scripts/052, N.AUTOMATIC "horn of plenty") does not read them as the player's.
function hornAutoSend(cmd)
  if ataxia_sendMarked then return ataxia_sendMarked("horn of plenty", cmd, false) end
  return send(cmd, false)
end

-- HORN OF PLENTY -- automatic feeding when starvation starts costing us fights.
--
-- Why this exists: starvation does not just tick damage, it knocks you UNCONSCIOUS.
-- A live log (2026-07-29, Mnemosyne jungle) shows the failure mode exactly -- "Your legs
-- collapse from under you and consciousness leaves you as you pass out." followed by a
-- wall of "You are unconscious and thus incapable of action." while a puma, two
-- cockatrices and our own hyena chewed through ~10k health. No cure, no flee, no attack:
-- every safety net in the system is useless while unconscious. Feeding is the fix, and it
-- has to be automatic because by the time you notice, you cannot act.
--
-- The horn holds up to 6 items and resets to us, so an unnecessary eat costs almost
-- nothing -- but a missed one can cost a run.
--
-- Flow: PROBE HORN -> capture the first item id from the listing -> GET <id> FROM HORN ->
-- the game's "You take <item> from a horn of plenty." -> EAT <id>. The id has to be read from the
-- probe because the contents are randomised ("loaf545957", "potpie268371", "pork528142" ...), and
-- they change as the horn refills.
--
-- THE EAT WAITS FOR THE TAKE LINE (v4.7.661, live scrollback 2026-12-11). Until then `get;eat` went out
-- together. On a kill we are off balance, and the GET did not happen then: no take line, the
-- potpie "potpie516292" stayed in the horn through four feeds (14:34:57, 14:36:33, 14:38:17,
-- 14:38:19), and each EAT of an item we did not hold printed "What do you want to eat?" (the game's
-- answer to EAT of something not held: `kb/raw/logs/ours/2026-12-02_104923_Harkon.log:2252-2255`).
-- When the take line came late it came right after balance returned (13:57:47, 13:59:07), with the
-- EAT already spent. The refusal itself is not seen: `006_GAG` hides "You must regain balance
-- first." So the eat is sent on the line that proves we hold the item, whenever it comes.

ataxia = ataxia or {}
ataxiaTemp = ataxiaTemp or {}

-- Seconds before another feed attempt may run. Long enough that a burst of hunger lines
-- can't queue a dozen probes, short enough to retry if the first attempt was eaten.
local FEED_COOLDOWN = 20
-- How long to wait for the probe listing before giving up on the capture.
local PROBE_TIMEOUT = 3
-- How long the take line may lag the GET. A late take was seen about 6 s after the GET
-- (13:59:01 -> 13:59:07, 2026-12-11), when balance came back. OUR choice, above that.
local TAKE_TIMEOUT = 10

-- Tear down a capture in flight (idempotent -- safe to call twice).
local function hornCleanup()
  if ataxiaTemp.hornTrigger then pcall(killTrigger, ataxiaTemp.hornTrigger) end
  if ataxiaTemp.hornTimer then pcall(killTimer, ataxiaTemp.hornTimer) end
  ataxiaTemp.hornTrigger, ataxiaTemp.hornTimer = nil, nil
end

local function hornTakeCleanup()
  if ataxiaTemp.hornTakeTrigger then pcall(killTrigger, ataxiaTemp.hornTakeTrigger) end
  if ataxiaTemp.hornTakeTimer then pcall(killTimer, ataxiaTemp.hornTakeTimer) end
  ataxiaTemp.hornTakeTrigger, ataxiaTemp.hornTakeTimer = nil, nil
end

-- GET the item, then EAT it on the take line. `what` is the listing's text ("a turkey potpie"),
-- which is also what the take line names; another take (a different item) leaves it armed. The take
-- line carries no id, so a GET of the same food by hand in the window also sends our EAT: if it took
-- our id, the EAT eats it; if it took another item of the same name, the EAT prints "What do you want
-- to eat?" once. Both need the player to take horn food by hand inside 10 s of an automatic feed.
--
-- A new feed does not end a take in flight (ataxia_hornFeed calls only hornCleanup): the game may
-- still run the earlier GET from its queue, and its take line should still be eaten. A new LISTING
-- replaces it (the cleanup above), and the 10 s timer always ends it. A reload leaves it armed for
-- the same reason; its id is on ataxiaTemp, so the next arm still kills it first.
local function hornTakeThenEat(id, what)
  hornTakeCleanup()
  ataxiaTemp.hornTakeTrigger = tempRegexTrigger([[^You take (.+) from a horn of plenty\.$]], function()
    if string.trim(tostring(matches[2])) ~= string.trim(tostring(what)) then return end
    hornTakeCleanup()
    hornAutoSend("eat " .. id)
  end)
  ataxiaTemp.hornTakeTimer = tempTimer(TAKE_TIMEOUT, function()
    if ataxiaTemp.hornTakeTrigger then
      -- Nothing was eaten, so it is no feed: the next hunger line may feed at once (review of 8e04bb8b).
      ataxiaTemp.hornFedAt = nil
      if ataxiaEcho then
        ataxiaEcho("Horn of plenty: <red>" .. tostring(what) .. " was not taken<reset> within "
          .. TAKE_TIMEOUT .. " s -- not eating it (GET needs balance).")
      end
    end
    hornTakeCleanup()
  end)
  hornAutoSend("get " .. id .. " from horn")
end

-- Probe the horn, take the first item it lists, and eat it.
--   reason  -- shown in the echo so the log says WHY we fed (starving / manual / ...)
--   force   -- skip the cooldown (the `horn` alias passes this)
function ataxia_hornFeed(reason, force)
  if not force then
    local ago = getEpoch() - (tonumber(ataxiaTemp.hornFedAt) or 0)
    if ago < FEED_COOLDOWN then
      return false, string.format("the horn fed %d s ago (cooldown %d s)", math.floor(ago), FEED_COOLDOWN)
    end
  end
  ataxiaTemp.hornFedAt = getEpoch()
  hornCleanup()

  -- The listing rows look like:  "loaf545957"            a small loaf of waybread
  -- Take the FIRST row only, then disarm -- we want one item, not six.
  ataxiaTemp.hornTrigger = tempRegexTrigger([[^"(\w+)"\s+(.+)$]], function()
    local id, what = matches[2], matches[3]
    hornCleanup()
    hornTakeThenEat(id, what)
    if ataxiaEcho then
      ataxiaEcho("Horn of plenty: eating <green>" .. tostring(what) .. "<reset>"
        .. (reason and (" (" .. reason .. ")") or "") .. ".")
    end
  end)

  -- Backstop: no listing (horn missing, empty, or the probe was eaten) -> stop listening
  -- rather than leaving a catch-all regex armed over ordinary combat text.
  ataxiaTemp.hornTimer = tempTimer(PROBE_TIMEOUT, function()
    if ataxiaTemp.hornTrigger then
      if ataxiaEcho then
        ataxiaEcho("<red>Horn of plenty: no items listed<reset> -- is the horn carried and stocked?")
      end
      -- The boon screen says: still the wade and restock (below). Not while we cannot act: the game
      -- refuses the probe then, and its silence says nothing about the horn (review 2026-12-07).
      local a = ataxia.afflictions or {}
      if not (a.unconsciousness or a.asleep or a.sleeping) then ataxia_foodTrouble("hornEmpty") end
    end
    hornCleanup()
  end)

  send("probe horn", false)
  return true
end

-- ---------------------------------------------------------------------------
-- OBLIGATE CARNIVORE + HEALING METABOLISM (Mnemosyne boons, v4.7.294)
-- ---------------------------------------------------------------------------
--
--   Obligate Carnivore: "You can EAT corpses, restoring hunger and small amounts of endurance
--                        and willpower."
--   Healing Metabolism: "Your health elixirs are 50% more effective while you possess the
--                        satiation defence."
--
-- Held together these change food from an EMERGENCY into an UPKEEP. The horn exists because
-- starvation knocks you unconscious; satiation is the opposite end of the same axis -- a defence
-- worth holding for the elixir bonus, which in the tower is a real fraction of our survivability.
--
-- WHY CORPSES OUTRANK THE HORN, always, whenever the boon is held: a corpse is free and arrives
-- by itself (`340_Slain`: "...retrieving the corpse"), while the horn holds SIX charges and
-- refills on its own clock. Spending a horn charge on hunger we could have eaten off the floor is
-- the one avoidable cost here. So with the boon the Famine upkeep (`ataxia_hornSatiate`) eats corpses
-- only (the maintainer, 2026-12-11), and `ataxia_hornOnHungry` tries a corpse first and uses the horn
-- only when the probe finds no corpse to eat.
--
-- NO COMMAND IS GUESSED. Every piece is proven in this tree:
--   * `ii corpse`                    -- `aliases/.../176_Butchering.lua`
--   * that listing's rows -> an id   -- `triggers/733_Corpse_Found.lua` parses exactly this shape
--   * that id used as an item ref    -- `misc_scripts/001_Queue_Scanning`: `butcher <id> for reagent`
--   * `eat <id>`                     -- `ataxia_hornFeed` above, on horn item ids
-- The boon supplies the verb ("You can EAT corpses") and the rest is assembly. A bare `eat corpse`
-- would have been shorter and would have assumed how the game disambiguates a noun we hold several
-- of; the id form assumes nothing.
--
-- SENT DIRECTLY, NOT QUEUED (v4.7.304, from a live log). v4.7.294 put the eat on the FREE queue
-- to survive the basher's `queue addclearfull`. It never ate. The kill top-up fires at the exact
-- moment a room clears, and the explorer's own move for that moment is `queue addclear free
-- stand;<dir>` (008_Explorer) -- which CLEARS the free queue before adding the step. The log
-- shows it verbatim: our "eating the corpse of Giacinto" echo, then "room clear -> moving ne",
-- and no eat. EAT needs no balance ("It is balance less" -- user), so there was never anything
-- to queue for: `send("eat <id>")` executes at once, the way the horn's `get;eat` always has.
-- **A queue is a place a command can be deleted from; a balanceless command has no reason to be
-- in one.** The CALLERS still decide WHEN: the hunger path is an emergency and fires immediately,
-- the satiation top-up waits for a kill -- the moment a fight is ending rather than peaking --
-- which is what keeps the eat off the eating balance a cure-herb might need.

local CORPSE_PROBE_TIMEOUT = 3
-- Long enough that a burst of kills cannot queue a probe each, short enough to hold satiation
-- across a normal clearing pace. Corpses are free, so the cost of erring long is only the buff.
local CORPSE_EAT_COOLDOWN = 45

local function corpseCleanup()
  if ataxiaTemp.corpseTrigger then pcall(killTrigger, ataxiaTemp.corpseTrigger) end
  if ataxiaTemp.corpseTimer then pcall(killTimer, ataxiaTemp.corpseTimer) end
  ataxiaTemp.corpseTrigger, ataxiaTemp.corpseTimer = nil, nil
end

-- BOSSES CANNOT BE EATEN (user, 2026-09-15: "Cant eat bosses I think"), and the boss's corpse was
-- the FIRST row of the listing that never ate. Two guards, because neither is complete alone:
--
--   * NAME: skip a corpse that carries the first word of any boss named THIS RUN. Not just
--     `M.run.boss` -- that is cleared on every ripple change, while the corpse stays in the pack
--     for the whole dive (Giacinto's did). `M.onObjective` records every boss into
--     `ataxiaTemp.mnemBossNames`, reset with the run. The first word of 4 letters or more, plain
--     find -- the rule of `ataxiaBasher_targetIsBoss` (basher/001), because the Objective line
--     carries a comma-title ("Giacinto, the Golden") the corpse row may not. Until 2026-12-15 it took
--     the FIRST word and gave up when that was short: "the Imp Lord", "Dr. Kortoxian" were never matched.
--   * LEARNED: an `eat <id>` that the confirm line (`highlighting/061`) does not follow within
--     CORPSE_CONFIRM_WAIT marks that id inedible for the session and it is never tried again.
--     Covers whatever the name rule cannot know -- a boss we never saw the Objective for, or a
--     corpse the game refuses for a reason it has not told us yet. A wrong mark costs one corpse.
--
-- The listing capture therefore stays ARMED past a skipped row and disarms on the first row it
-- will eat; the PROBE timeout still ends it if every row is skipped.
local CORPSE_CONFIRM_WAIT = 3

-- The emergency probe's horn fallback, until we know whether a corpse went down (review of 8e04bb8b).
-- While it is pending, a call without a fallback (the upkeep) does not start a probe: its cleanup would
-- kill the emergency's backstop and drop the fallback. Cleared by the backstop, the learn timer and the
-- confirm line; stale after the longest of those, so a lost timer cannot hold the upkeep shut.
-- Session state on ataxiaTemp (never saved): ataxiaTemp.corpseEmergencyNone / corpseEmergencyAt.
local function setEmergency(fn)
  ataxiaTemp.corpseEmergencyNone, ataxiaTemp.corpseEmergencyAt = fn, fn and getEpoch() or nil
end
local function emergencyPending()
  if not ataxiaTemp.corpseEmergencyNone then return false end
  local at = tonumber(ataxiaTemp.corpseEmergencyAt) or 0
  if (getEpoch() - at) > CORPSE_PROBE_TIMEOUT + CORPSE_CONFIRM_WAIT + 1 then
    setEmergency(nil)
    return false
  end
  return true
end

local function bossFirstWord(name)
  if type(name) ~= "string" then return nil end
  for w in name:lower():gmatch("%a+") do
    if #w >= 4 then return w end
  end
  return nil
end

function ataxia_corpseInedible(id, what)
  ataxiaTemp = ataxiaTemp or {}
  if id and ataxiaTemp.corpseInedible and ataxiaTemp.corpseInedible[id] then return true end
  local hay = type(what) == "string" and what:lower() or ""
  if hay == "" then return false end
  local names = {}
  for n in pairs(ataxiaTemp.mnemBossNames or {}) do names[#names + 1] = n end
  local M = ataxia and ataxia.mnemosyne
  if M and M.run and type(M.run.boss) == "string" then names[#names + 1] = M.run.boss end
  for _, n in ipairs(names) do
    local w = bossFirstWord(n)
    if w and hay:find(w, 1, true) then return true end
  end
  return false
end

local function corpseLearnCleanup()
  if ataxiaTemp.corpseLearnTimer then pcall(killTimer, ataxiaTemp.corpseLearnTimer) end
  ataxiaTemp.corpseLearnTimer = nil
end

-- The confirm line did not follow the eat: remember the id, say so once per corpse.
function ataxia_corpseUnconfirmed(id, what, attemptAt)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.corpseLearnTimer = nil
  local confirmed = tonumber(ataxiaTemp.corpseConfirmedAt) or 0
  if confirmed >= (tonumber(attemptAt) or 0) then return false end
  ataxiaTemp.corpseInedible = ataxiaTemp.corpseInedible or {}
  if ataxiaTemp.corpseInedible[id] then return true end
  ataxiaTemp.corpseInedible[id] = true
  if ataxiaEcho then
    ataxiaEcho("Obligate Carnivore: <red>the corpse of " .. tostring(what) .. " was not eaten<reset>"
      .. " -- skipping it from now on.")
  end
  return true
end

-- Probe our corpses, take the first, eat it. Returns true when the probe went out, else false and
-- the reason (the boon is absent, or the cooldown is closed). `onNone`, if given, runs when the
-- probe's backstop fires with no row eaten: no edible corpse is held (the emergency path's horn).
function ataxia_carnivoreEat(reason, force, onNone)
  if not ataxiaBasher_towerBoon(mnemObligateCarnivore) then return false, ataxiaBasher_boonWhy(mnemObligateCarnivore, "no Obligate Carnivore") end
  if not onNone and emergencyPending() then return false, "a starving corpse probe is in flight" end
  if not force then
    local last = tonumber(ataxiaTemp.corpseAteAt) or 0
    local ago = getEpoch() - last
    if ago < CORPSE_EAT_COOLDOWN then
      return false, string.format("a corpse was eaten %d s ago (cooldown %d s)", math.floor(ago), CORPSE_EAT_COOLDOWN)
    end
  end
  -- Stamped on the ATTEMPT as well as on the confirmed line, because the probe may find nothing
  -- at all -- and without this an empty inventory would re-probe on every single kill.
  ataxiaTemp.corpseAteAt = getEpoch()
  corpseCleanup()
  setEmergency(onNone)

  -- The same row shape `733_Corpse_Found` already parses off `ii corpse`. First EDIBLE row only,
  -- then disarm: we want one corpse, not the whole inventory -- and never a boss (see above).
  ataxiaTemp.corpseTrigger = tempRegexTrigger([[^\s+(.+)the corpse of (.+)$]], function()
    local id, what = string.trim(matches[2]), matches[3]
    if ataxia_corpseInedible(id, what) then return end -- stay armed for the next row
    corpseCleanup()
    local attemptAt = getEpoch()
    hornAutoSend("eat " .. id)
    if ataxiaEcho then
      ataxiaEcho("Obligate Carnivore: eating <green>the corpse of " .. tostring(what) .. "<reset>"
        .. (reason and (" (" .. reason .. ")") or "") .. ".")
    end
    corpseLearnCleanup()
    ataxiaTemp.corpseLearnTimer = tempTimer(CORPSE_CONFIRM_WAIT, function()
      local notEaten = ataxia_corpseUnconfirmed(id, what, attemptAt)
      -- The row looked edible and was not: the emergency still has no food (review of 8e04bb8b).
      if onNone and ataxiaTemp.corpseEmergencyNone == onNone then
        setEmergency(nil)
        if notEaten then onNone() end
      end
    end)
  end)

  -- Backstop: no edible corpse listed (the trigger is still armed). Silent for the upkeep -- an empty
  -- pack is the normal state between kills, and a warning here would fire constantly and teach the
  -- user to ignore the channel. The emergency path passes `onNone` and is told.
  ataxiaTemp.corpseTimer = tempTimer(CORPSE_PROBE_TIMEOUT, function()
    local noneEaten = ataxiaTemp.corpseTrigger ~= nil
    corpseCleanup()
    if noneEaten and onNone then
      if ataxiaTemp.corpseEmergencyNone == onNone then setEmergency(nil) end
      onNone()
    end
  end)

  send("ii corpse", false)
  return true
end

-- Confirmed by the game (trigger `highlighting/061`), so the throttle is re-stamped from the line
-- that proves we ate rather than only from the attempt. Same reasoning as every cooldown here: an
-- eaten command has not spent anything.
function ataxia_carnivoreAte()
  mnemObligateCarnivore = true   -- self-proving: this line only prints with the boon up
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.corpseAteAt = getEpoch()
  ataxiaTemp.corpseConfirmedAt = getEpoch() -- distinct from the ATTEMPT stamp above: the learn
  corpseLearnCleanup()                       -- timer compares against this one
  setEmergency(nil)                          -- food went down: no fallback is owed
end

-- FAMINE's top-up (v4.7.333, user: "we need to eat to full every room"). Called from the kill
-- trigger (340) on EVERY kill: a corpse exists then and the fight is ending. Does nothing unless the
-- affix is up; the throttles inside the feed (the corpse's 45 s and the horn's 20 s cooldown, the
-- verify chain) keep a five-kill room from feeding five times, but a feed can go out on any kill.
--
-- The feed is `ataxia_hornSatiate`: corpses only while Obligate Carnivore is held, else carried food, else the horn.
-- `ataxia_carnivoreTopUp` (v4.7.333 to v4.7.661) ate a corpse on the same kill just before this; the
-- corpse cooldown it stamped then made this call fall through to the horn (the live scrollback of
-- 2026-12-11: a corpse and a turkey potpie on one kill). This one call now does both jobs.
function ataxia_famineTopUp()
  if not mnemFamine then return false, "no Famine" end
  -- An affix flag outlives the way out (basher/001 affixInTower): a kill in a town after WADE STILL is no Famine kill.
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return false, "not in the tower" end
  return ataxia_hornSatiate("famine -- kill", true)
end

-- Called by the hunger triggers. Kept separate from the feed itself so the "are we
-- actually in trouble" decision lives in one place.
--
-- CORPSE FIRST while Obligate Carnivore is held (v4.7.294): it is free where a horn charge is one
-- of six. `ataxia_carnivoreEat` is FORCED here -- this path only runs when the game has told us we
-- are starving, and starvation ends in unconsciousness, so a throttle meant for upkeep must not
-- stand in front of an emergency. The horn feeds only when the `ii corpse` probe ends with no
-- corpse eaten (none held, or every one inedible): the one case where the boon cannot feed us.
--
-- THE 5s RE-FIRE THROTTLE LIVES HERE (moved from trigger 374 in v4.7.303, so the observation
-- path above it can stay unthrottled): the standing hunger lines can repeat, the corpse path is
-- FORCED past its own cooldown, and the horn's 20s cooldown covers only its own branch.
local STARVING_RETRY = 5
function ataxia_hornOnHungry(state)
  ataxiaTemp = ataxiaTemp or {}
  local nowT = getEpoch()
  local ago = nowT - (tonumber(ataxiaTemp.starvingRespondAt) or 0)
  if ago < STARVING_RETRY then
    return false, string.format("answered %d s ago (retry %d s)", math.floor(ago), STARVING_RETRY)
  end
  ataxiaTemp.starvingRespondAt = nowT
  local why = state or "hungry"
  -- An emergency FORCES past the horn's 20 s cooldown (review of 8e04bb8b): an earlier GET that never
  -- took its item must not hold the next one back while we starve. STARVING_RETRY bounds it.
  -- CARRIED FOOD BEFORE THE HORN (2026-12-16): EAT needs no balance, the horn's GET does, and the horn was
  -- empty on the wade that ended in six pass-outs (kb/raw/live/2026-12-16_hunger-lines.txt).
  if ataxiaBasher_towerBoon(mnemObligateCarnivore) then
    return ataxia_carnivoreEat(why, true, function()
      ataxia_carriedEat(why .. " -- no edible corpse held", function()
        ataxia_hornFeed(why .. " -- no edible corpse or carried food", true)
      end)
    end)
  end
  return ataxia_carriedEat(why, function() return ataxia_hornFeed(why .. " -- no carried food", true) end)
end

-- ---------------------------------------------------------------------------
-- CARRIED FOOD (2026-12-16): the food `levi restock` buys
-- ---------------------------------------------------------------------------
-- Ask GMCP for the inventory (Char.Items.Inv costs nothing), and EAT the first food in it by id
-- (mnemosyne/025 ataxiaSupplies_isFood names a food). `onNone()` runs when there is none, or no answer in
-- CARRIED_WAIT s, or no GMCP to ask; its result is returned when it runs at once. EAT needs no balance
-- ("It is balance less" -- user), so the eat is sent, not queued (the corpse's lesson above).
local CARRIED_WAIT = 3
local function carriedCleanup()
  if ataxiaTemp.carriedHandler then pcall(killAnonymousEventHandler, ataxiaTemp.carriedHandler) end
  if ataxiaTemp.carriedTimer then pcall(killTimer, ataxiaTemp.carriedTimer) end
  ataxiaTemp.carriedHandler, ataxiaTemp.carriedTimer = nil, nil
end
function ataxia_carriedEat(reason, onNone)
  ataxiaTemp = ataxiaTemp or {}
  local function none(why)
    carriedCleanup()
    if onNone then return onNone(why) end
    return false, why
  end
  if not (sendGMCP and ataxiaSupplies_foodItems) then return none("no GMCP inventory to read") end
  carriedCleanup()
  ataxiaTemp.carriedHandler = registerAnonymousEventHandler("gmcp.Char.Items.List", function()
    local l = gmcp and gmcp.Char and gmcp.Char.Items and gmcp.Char.Items.List
    if type(l) ~= "table" or l.location ~= "inv" then return end
    local food = ataxiaSupplies_foodItems(l.items)
    if #food == 0 then return none("no food carried") end
    carriedCleanup()
    hornAutoSend("eat " .. food[1].id)
    ataxiaTemp.carriedAteAt = getEpoch()
    if ataxiaEcho then
      ataxiaEcho("Food: eating <green>" .. tostring(food[1].name) .. "<reset> (" .. tostring(reason or "hungry")
        .. "; " .. (#food - 1) .. " more carried).")
    end
  end)
  ataxiaTemp.carriedTimer = tempTimer(CARRIED_WAIT, function() none("GMCP sent no inventory") end)
  sendGMCP("Char.Items.Inv")
  return true
end

-- ---------------------------------------------------------------------------
-- THE HUNGER LINES: EAT AT THE FIRST ONE (2026-12-16)
-- ---------------------------------------------------------------------------
-- The wade of 2026-12-16 (Bard) ended on hunger, not on a denizen: STAT read "weak from hunger" at its start, the
-- first hunger line came at 12:49:58, "starving to death" at 13:14, six pass-outs, three inside the ripple-36 fight.
-- None of those lines had a trigger (374 knows only the STAT row and "You are starving to death."), the horn was
-- empty, and the boon screen's food banner counted only after the pass-outs. The lines, mildest first, are the
-- game's own (kb/raw/live/2026-12-16_hunger-lines.txt); trigger 814 matches their opening words.
-- Level 1 eats at the next SAFE moment (no denizen in the tower room, or outside the tower), at most HUNGER_SAFE_WAIT s
-- later. Level 2 and up ("You must find food soon or you will begin to suffer harm") eats at once. After each eat a
-- STAT reads the hunger row (trigger 374 -> ataxia_hungerSeen); below "not hungry" it eats again, at most HUNGER_MAX_EATS
-- times in one episode. Four small loaves took the maintainer from "starving to death" to eating "with gusto".
-- A local, shown as ataxia.HUNGER_LINES: `ataxia` is the saved table, and a load of the settings can replace it.
local HUNGER_LINES = {
  { "Your stomach notifies you that it is beginning to feel hungry.", 1 },
  { "Your need for sustenance is becoming serious.", 2 },
  { "Your legs begin to tremble with weakness and you feel light-headed and dizzy.", 3 },
  { "Your mental equilibrium is disturbed by overpowering thoughts of food.", 4 },
  { "You double over in pain as your stomach virtually collapses.", 5 },
}
ataxia.HUNGER_LINES = HUNGER_LINES
local HUNGER_SAFE_POLL, HUNGER_SAFE_WAIT = 2, 60
local HUNGER_VERIFY, HUNGER_STAT_WAIT, HUNGER_MAX_EATS = 4, 8, 8
-- UNDER FAMINE NO WAIT FOR A CLEAR ROOM (v4.7.783, OURS, the wade of 2026-12-21): each hit makes us hungrier, so the first line
-- (10:50:45) was "becoming serious" 15 s later (10:51:00), and the first eat came at 10:51:19. EAT needs no balance.
local HUNGRY_COUNT_GAP = 5       -- one count of the sign "hungry" per 5 s, as the starving sign

function ataxia_hungerLineLevel(text)
  text = tostring(text or "")
  for _, h in ipairs(HUNGER_LINES) do
    if text:sub(1, #h[1]) == h[1] then return h[2] end
  end
  return nil
end

local function hungerSafe()
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne) then return true end
  local M = ataxia and ataxia.mnemosyne
  local n = M and M._denizenCount and M._denizenCount() or 0
  return n == 0
end

-- AN EAT COUNTS ON THE GAME'S LINE (review 2026-12-16). A refused eat is no eat: it ends the episode with the reason.
-- The four food lines and the corpse line are the game's own (kb/raw/live/2026-12-16_hunger-lines.txt, the raw wade records);
-- roasted python has two lines, 4 s apart: the second one is the eat (kb/raw/live/2026-12-21_famine_python.txt). A plain "You eat X." counts only when X names no curing herb or mineral (a whole word). The refusals: anorexia's line
-- (kb/afflictions/database.md, "anorexia"), the stun and unconscious lines of our logs, and the two answers to an EAT of
-- the hunger file. HUNGER_EAT_WAIT covers the horn's late take line (TAKE_TIMEOUT, above).
local HUNGER_EAT_WAIT = 12
local EAT_REFUSED = {
  ["The idea of eating or drinking is repulsive to you."] = "anorexia",
  ["You are too stunned to be able to do anything."] = "stunned",
  ["You are unconscious and thus incapable of action."] = "unconscious",
  ["What do you want to eat?"] = "no such food held",
  ["Try as you might, you cannot eat that."] = "that cannot be eaten",
}
local CURE_WORDS = { "antimony", "argentum", "arsenic", "aurum", "calamine", "cuprum", "ferrum", "magnesium", "malachite",
  "plumbum", "potash", "quartz", "quicksilver", "realgar", "stannum", "bisemutum", "gypsum", "ash", "bayberry", "bellwort",
  "bloodroot", "cohosh", "elm", "ginger", "ginseng", "goldenseal", "hawthorn", "kelp", "kola", "lobelia", "skullcap",
  "valerian", "sileris", "irid", "pear", "moss" }
-- One game line -> "eaten", a refusal's reason, or nil.
function ataxia_foodEatLine(text)
  text = tostring(text or "")
  if EAT_REFUSED[text] then return EAT_REFUSED[text] end
  if text:find("^You quickly devour .+%.$") or text:find("^You consume .+ leisurely, enjoying every bite%.$")
     or text:find("^You eat .+ with gusto%.$") or text:find("^You expertly rip apart the rest of the ") or text:find("^With primal ferocity, you dig into the corpse of ") then
    return "eaten"
  end
  local item = text:match("^You eat (.+)%.$")
  if not item then return nil end
  item = item:lower()
  for _, w in ipairs(CURE_WORDS) do
    if item:find("%f[%a]" .. w .. "%f[%A]") then return nil end
  end
  return "eaten"
end

local function episodeTimers(ep)
  for _, k in ipairs({ "pollTimer", "statTimer", "verifyTimer", "eatTimer" }) do
    if ep[k] then pcall(killTimer, ep[k]); ep[k] = nil end
  end
  if ep.eatTrig then pcall(killTrigger, ep.eatTrig); ep.eatTrig = nil end
end
function ataxia_hungerEpisodeEnd(why)
  local ep = ataxiaTemp and ataxiaTemp.hungerEp
  if not ep then return end
  episodeTimers(ep)
  ataxiaTemp.hungerEp = nil
  if ataxiaEcho and why then ataxiaEcho("Food: " .. why .. " (" .. ep.eats .. " eaten).") end
end

local hungerStep
local function afterEat(ep)
  ep.eats = ep.eats + 1
  ep.busy = true
  ep.verifyTimer = tempTimer(HUNGER_VERIFY, function()
    ep.verifyTimer = nil
    if ataxiaTemp.hungerEp ~= ep then return end
    ep.statAskedAt = getEpoch()
    send("stat", false)
    ep.statTimer = tempTimer(HUNGER_STAT_WAIT, function()
      ep.statTimer = nil
      if ataxiaTemp.hungerEp ~= ep then return end
      -- No hunger row came back: the next hunger line (or reading) goes on from here.
      ep.busy, ep.statAskedAt = false, nil
    end)
  end)
end

hungerStep = function(ep)
  if ataxiaTemp.hungerEp ~= ep or ep.busy then return end
  if ep.eats >= HUNGER_MAX_EATS then
    return ataxia_hungerEpisodeEnd("still hungry after " .. HUNGER_MAX_EATS .. " eats; no more this episode")
  end
  -- ONE EAT IN PROGRESS: Famine's upkeep chain (ataxia_hornSatiate, its verify STAT still to come) and an episode eat never overlap.
  -- A level of 2 or more does not wait for it (2026-12-21: the upkeep probed an empty horn again and again, 19 s without an eat).
  if ep.level >= 2 and ataxiaTemp.satiateVerifyTimer then
    pcall(killTimer, ataxiaTemp.satiateVerifyTimer)
    ataxiaTemp.satiateVerifyTimer = nil
  end
  if ataxiaTemp.satiateVerifyTimer then
    if not ep.pollTimer then
      ep.pollTimer = tempTimer(HUNGER_SAFE_POLL, function() ep.pollTimer = nil; hungerStep(ep) end)
    end
    return
  end
  if ep.level <= 1 and not mnemFamine and not hungerSafe() and getEpoch() - ep.since < HUNGER_SAFE_WAIT then
    if not ep.pollTimer then
      ep.pollTimer = tempTimer(HUNGER_SAFE_POLL, function() ep.pollTimer = nil; hungerStep(ep) end)
    end
    return
  end
  ep.busy, ep.eatStarted = true, nil
  local why = "hunger level " .. ep.level
  local function disarm()
    if ep.eatTrig then pcall(killTrigger, ep.eatTrig); ep.eatTrig = nil end
    if ep.eatTimer then pcall(killTimer, ep.eatTimer); ep.eatTimer = nil end
  end
  -- The game's line decides: eaten -> count it and read STAT; refused -> end the episode with the reason.
  ep.eatTrig = tempRegexTrigger("^(.*)$", function()
    if ataxiaTemp.hungerEp ~= ep then return disarm() end
    local l = line or ""
    -- Python's first line: the food is in our mouth, and the second line comes 4 s later. A stun line between them refuses nothing.
    if l:find("^You take up the .+ biting off the first half%.$") then ep.eatStarted = true end
    local k = ataxia_foodEatLine(l)
    if not k or (k ~= "eaten" and ep.eatStarted) then return end
    disarm()
    if k == "eaten" then return afterEat(ep) end
    ataxia_hungerEpisodeEnd("not eaten: " .. k .. " (" .. l .. ")")
  end)
  local askedAt = getEpoch()
  ep.eatTimer = tempTimer(HUNGER_EAT_WAIT, function()
    ep.eatTimer = nil
    disarm()
    if ataxiaTemp.hungerEp ~= ep then return end
    -- An EAT went out and no line that we know came back: a food whose line we do not have. STAT tells (counted, so it is bounded).
    if (tonumber(ataxiaTemp.carriedAteAt) or -1) >= askedAt then return afterEat(ep) end
    -- Nothing was eaten. The next hunger line or reading tries again.
    ep.busy = false
  end)
  local function viaHorn() return ataxia_hornFeed(why .. " -- no carried food", true) end
  local fed
  if ataxiaBasher_towerBoon(mnemObligateCarnivore) then
    fed = ataxia_carnivoreEat(why, true, function() ataxia_carriedEat(why, viaHorn) end)
  else
    fed = ataxia_carriedEat(why, viaHorn)
  end
  if fed == false then
    disarm()
    ep.busy = false
  end
end

-- Start an episode (or join the open one) at `level`: an explicit caller (gowade, 019) eats whatever hornAuto says.
function ataxia_hungerStart(level, reason)
  ataxiaTemp = ataxiaTemp or {}
  local ep = ataxiaTemp.hungerEp
  if not ep then
    ep = { level = tonumber(level) or 1, since = getEpoch(), eats = 0, reason = reason }
    ataxiaTemp.hungerEp = ep
  else
    ep.level = math.max(ep.level, tonumber(level) or 1)
  end
  hungerStep(ep)
  return ep
end

-- Trigger 814: one of the five hunger lines. Returns the level, or nil for another line.
function ataxia_hungerLine(text)
  local level = ataxia_hungerLineLevel(text)
  if not level then return nil end
  ataxiaTemp = ataxiaTemp or {}
  -- The boon screen's food alarm counts from the FIRST hunger line, not from a pass-out (2026-12-16).
  local nowT = getEpoch()
  if (nowT - (tonumber(ataxiaTemp.hungryCountAt) or 0)) >= HUNGRY_COUNT_GAP then
    ataxiaTemp.hungryCountAt = nowT
    ataxia_foodTrouble("hungry")
  end
  if level >= 4 then ataxia_foodStarvingSeen(nil) end
  if ataxia.settings and ataxia.settings.hornAuto == false then return level end
  local ep = ataxiaTemp.hungerEp
  if not ep then
    ep = { level = level, since = nowT, eats = 0 }
    ataxiaTemp.hungerEp = ep
  else
    ep.level = math.max(ep.level, level)
    -- A worse line while we wait for a safe moment: eat now.
    if ep.pollTimer and level >= 2 then pcall(killTimer, ep.pollTimer); ep.pollTimer = nil end
  end
  hungerStep(ep)
  return level
end

-- Trigger 815: "Hunger gnaws at your gut." is the proc line of FAMINE (taking damage makes us more hungry), seen with the
-- affix in ripples (kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt:41, kb/raw/logs/2026-12-07_soldier-osterrych-death.txt:22;
-- CORROBORATED). Hunger rose, so it is a level-1 sign: it starts or joins the episode, which under Famine eats at
-- once (v4.7.783). It is no sign of "hungry" for the boon screen (one gnaw is a step, not a
-- state), and it is counted per ripple (ataxiaWades.onAffixLine). The line comes in bursts (6 in 15 s): it starts at most one
-- episode per HUNGER_GNAW_GAP s, and an open episode is only joined, so a burst never stacks eats. mnemFamine is NOT latched here
-- (the gate is `ataxiaBasher_towerBoon`/trigger 097); Famine's own upkeep (`ataxia_hornSatiate`, on a kill) keeps its own throttle.
local HUNGER_GNAW_GAP, GNAW_ASK_WINDOW = 30, 10
function ataxia_hungerGnaw()
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaWades and ataxiaWades.onAffixLine then pcall(ataxiaWades.onAffixLine, "Famine") end
  if ataxia.settings and ataxia.settings.hornAuto == false then return nil, "hornAuto off" end
  local ep = ataxiaTemp.hungerEp
  if ep then hungerStep(ep); return 1 end       -- an open episode is only joined
  local nowT = getEpoch()
  if (nowT - (tonumber(ataxiaTemp.hungerGnawAt) or -1e9)) < HUNGER_GNAW_GAP then return nil, "gnaw burst: just asked" end
  -- A gnaw is a READ, not an eat: STAT, and hungerEpisodeRead eats only when the row says hungry or worse.
  ataxiaTemp.hungerGnawAt, ataxiaTemp.gnawAskAt = nowT, nowT
  send("stat", false)
  return 1
end

-- From ataxia_hungerSeen: a STAT row read while an episode is open (or one that says we are hungry).
local function hungerEpisodeRead(state)
  local rank = ataxiaSupplies_hungerRank and ataxiaSupplies_hungerRank(state)
  if not rank then return end
  local ep = ataxiaTemp.hungerEp
  if rank <= 2 then
    if ep then
      ataxia_hungerEpisodeEnd("fed, the hunger row says " .. state)
      -- Fed: the hunger lines are answered, so the boon screen's alarm drops that sign (a pass-out or starving stays).
      local t = ataxiaTemp.foodTrouble
      if type(t) == "table" then t.hungry = nil end
    end
    return
  end
  if rank >= 5 then return end      -- starving: the emergency path of ataxia_hungerSeen feeds
  if ataxia.settings and ataxia.settings.hornAuto == false then return end
  local gnawAsk = ataxiaTemp.gnawAskAt and (getEpoch() - ataxiaTemp.gnawAskAt) <= GNAW_ASK_WINDOW
  ataxiaTemp.gnawAskAt = nil
  if not ep and mnemFamine and not gnawAsk then return end   -- Famine's upkeep (ataxia_hornSatiate) owns a reading of its own
  if not ep then
    ep = { level = rank - 2, since = getEpoch(), eats = 0 }
    ataxiaTemp.hungerEp = ep
  end
  -- An eat is on its way (python takes 4 s): this row is older than it. No second eat, its trigger and timer go on.
  if ep.eatTrig then return true end
  if ep.statTimer then pcall(killTimer, ep.statTimer); ep.statTimer = nil end
  ep.busy, ep.statAskedAt = false, nil
  hungerStep(ep)
  return true
end
ataxia_hungerEpisodeRead = hungerEpisodeRead

-- ---------------------------------------------------------------------------
-- FAMINE: HOLD "UTTERLY SATIATED" OFF THE HORN (v4.7.303 for Healing Metabolism; FAMINE only
-- since v4.7.452)
-- ---------------------------------------------------------------------------
--
-- The row `| Hunger : <state>` (trigger 374) is the only place the game prints the hunger WORD. SCORE
-- and STAT both show it; we ask with STAT, because the maintainer's rule is that the package may send
-- STAT itself but the STAT box is not gagged (kb/raw/players/mnemosyne-scaling-boons-2026-10-16.txt),
-- and a SCORE is about 45 rows. Below "utterly satiated" under Famine, we feed (corpses only with Obligate Carnivore, else the horn), then STAT
-- again (STAT, see below) `SATIATE_VERIFY` seconds later; a row still short feeds again, FORCED past the feed's
-- cooldown -- bounded at `SATIATE_MAX_CHAIN` per episode, so an empty horn, a refused eat or an
-- unparseable row can never spend charges forever. The episode ends when the row reads "utterly
-- satiated", or falls silent for `SATIATE_EPISODE_GAP`.
--
-- v4.7.303 ran this for HEALING METABOLISM too, from a wrong reading of "the satiation defence"
-- as a full stomach. That defence is the Survival skill SATIATION plus food (see below).

local SATIATED = "utterly satiated"
local EMERGENCY_HUNGER = { ["starving to death"] = true, famished = true, ravenous = true }
local SATIATE_VERIFY = 6        -- seconds after an upkeep feed before the confirming STAT
-- A hunger row that arrives this soon after OUR mid-fight ask (ataxiaTemp.famineCheckAt) answers it.
local FAMINE_ASK_WINDOW = 10
local SATIATE_MAX_CHAIN = 3     -- feeds per episode before we stop and wait for a fresh reading
local SATIATE_EPISODE_GAP = 300 -- a chain older than this is a stale episode; start a new one

local function satiateVerifyCleanup()
  if ataxiaTemp.satiateVerifyTimer then pcall(killTimer, ataxiaTemp.satiateVerifyTimer) end
  ataxiaTemp.satiateVerifyTimer = nil
end

-- Upkeep feed under Famine. Returns true when something was sent, else false and the reason.
--
-- OBLIGATE CARNIVORE: CORPSES ONLY (the maintainer, 2026-12-11: "When we have the boon obligate
-- carnivore we should just eat corpse to replenish."). While the boon is held the upkeep never
-- probes the horn: a corpse the cooldown refuses is no feed now, and the next kill or verify tries
-- again. Only the emergency path (ataxia_hornOnHungry) may still reach the horn, when no corpse is held.
-- `fromKill` (ataxia_famineTopUp): a kill is no hunger reading, so it never forces past the corpse
-- cooldown; only a reading that is still short (the verify STAT, ataxia_hungerSeen) does.
function ataxia_hornSatiate(state, fromKill)
  if not mnemFamine then return false, "no Famine" end
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.hungerEp and ataxiaTemp.hungerEp.busy then return false, "a hunger-episode eat is in progress" end
  local nowT = getEpoch()
  if (nowT - (tonumber(ataxiaTemp.satiateChainAt) or 0)) > SATIATE_EPISODE_GAP then
    ataxiaTemp.satiateChain = 0
  end
  local chain = tonumber(ataxiaTemp.satiateChain) or 0
  if chain >= SATIATE_MAX_CHAIN then
    return false, "feed chain spent (" .. SATIATE_MAX_CHAIN .. " feeds this episode)"
  end

  local reason = "satiation upkeep" .. (state and (" -- " .. tostring(state)) or "")
  -- CARRIED FOOD BEFORE THE HORN here too (v4.7.783). The maintainer, 2026-12-21: "Here we need to eat what we have, python, meats,
  -- sticks, horn of plenty, etc." The upkeep asked only the horn, empty five times, with 28 pythons in the inventory.
  -- A chained feed forces past the cooldown (the horn's 20 s; the corpse's 45 s, but not on a kill):
  -- the verify comes back in SATIATE_VERIFY seconds, and the chain bound is what keeps that safe.
  local fed, why
  if ataxiaBasher_towerBoon(mnemObligateCarnivore) then
    fed, why = ataxia_carnivoreEat(reason, chain > 0 and not fromKill)
    if not fed then return false, "Obligate Carnivore: " .. tostring(why) .. "; no horn while the boon is held" end
  else
    -- Food we paid for is not eaten while the last row says that we are full; the next gnaw line reads STAT again.
    if ataxiaTemp.hungerState == SATIATED then return false, "utterly satiated at the last reading" end
    local ago = nowT - (tonumber(ataxiaTemp.carriedAteAt) or -math.huge)
    -- A kill is no hunger reading: three kills in 3 s ate three pythons (review of v4.7.783).
    if fromKill and (ataxiaTemp.carriedHandler or ataxiaTemp.satiateVerifyTimer) then return false, "a feed is in progress" end
    if (chain == 0 or fromKill) and ago < FEED_COOLDOWN then return false, string.format("food eaten %d s ago (cooldown %d s)", math.floor(ago), FEED_COOLDOWN) end
    local hornWhy
    fed = ataxia_carriedEat(reason, function()
      local ok, w = ataxia_hornFeed(reason, chain > 0)
      hornWhy = w
      return ok
    end)
    if not fed then return false, hornWhy end
  end

  ataxiaTemp.satiateChain, ataxiaTemp.satiateChainAt = chain + 1, nowT
  satiateVerifyCleanup()
  ataxiaTemp.satiateVerifyTimer = tempTimer(SATIATE_VERIFY, function()
    ataxiaTemp.satiateVerifyTimer = nil
    if mnemFamine then send("stat", false) end
  end)
  return true
end

-- The SCORE row, from trigger 374. Records the reading, then routes: emergency states take the
-- starvation path whether or not any boon is held; anything else below "utterly satiated" is
-- Famine upkeep, and "utterly satiated" closes the episode. Returns what it did, for the echo.
function ataxia_hungerSeen(state)
  state = tostring(state or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.hungerState, ataxiaTemp.hungerSeenAt = state, getEpoch()
  -- The first reading after our mid-fight ask answers it, whatever it says; a later reading (the
  -- post-feed verify STAT, review of 8036a6cd) is never taken for that answer.
  local askOpen = ataxiaTemp.famineAskOpen
  ataxiaTemp.famineAskOpen = nil
  -- A hunger episode (the hunger lines, 2026-12-16) reads the row first: below "not hungry" it eats again.
  if hungerEpisodeRead(state) then return "hunger" end
  if state == SATIATED then
    ataxiaTemp.satiateChain, ataxiaTemp.satiateChainAt = nil, nil
    satiateVerifyCleanup()
    return "satiated"
  end
  if EMERGENCY_HUNGER[state] then
    return ataxia_hornOnHungry(state) and "emergency" or false
  end
  -- The answer to our own mid-fight ask (ataxia_famineHungerCheck) does not start a feed of its own:
  -- the next kill (ataxia_famineTopUp, trigger 340) feeds. A kill feeds mid-fight too when the room
  -- holds more denizens; that is the v4.7.333 behaviour, and this only adds no feed of its own.
  local askAt = tonumber(ataxiaTemp.famineCheckAt)
  if askOpen and askAt and (ataxiaTemp.hungerSeenAt - askAt) >= 0 and (ataxiaTemp.hungerSeenAt - askAt) <= FAMINE_ASK_WINDOW
     and mnemFamine and ataxiaBasher and ataxiaBasher.inMnemosyne == true then
    return "deferred", "mid-fight reading: the feed waits for the next kill"
  end
  local fed, why = ataxia_hornSatiate(state)
  if fed then return "upkeep" end
  return false, why
end

-- ---------------------------------------------------------------------------
-- FOOD TROUBLE: THE BOON SCREEN SAYS "STILL THE WADE AND RESTOCK" (the maintainer, 2026-12-07)
-- ---------------------------------------------------------------------------
--
-- "If we are falling unconscious in a wade, it means we need food and on the BOON options pause we
-- need to recommend wade stilling, wade leaving to stock up on food. Make it big so I can see it while
-- multitasking." The feeding above is automatic, but a horn has six charges and a wade can outlast them.
-- Three signs are counted on `ataxiaTemp.foodTrouble`:
--   passedOut  GMCP Char.Afflictions.Add "unconsciousness" while a climb is active (handler at the end)
--   starving   a starvation state: SCORE's emergency hunger words or the standing hunger lines
--              (trigger 374 calls ataxia_foodStarvingSeen first, also with the horn switched off;
--              one count per 5 s, so a burst of rows counts once)
--   hornEmpty  PROBE HORN listed no item (ataxia_hornFeed's backstop), not while we cannot act
-- The boon screen (mnemosyne/014 M.offerSummary) prints a DANGER banner while any is counted. WADE STILL,
-- the run's end and the next run's start clear it (mnemosyne/004): the player went out for food.
-- Session state on ataxiaTemp: it is never saved.
function ataxia_foodTrouble(kind)
  ataxiaTemp = ataxiaTemp or {}
  local t = ataxiaTemp.foodTrouble or {}
  t[kind] = (tonumber(t[kind]) or 0) + 1
  t.at = getEpoch()
  ataxiaTemp.foodTrouble = t
  return t[kind]
end

-- From trigger 374, before its hornAuto gate: `state` is the SCORE word, or nil for a standing hunger line.
local STARVING_COUNT_GAP = 5
function ataxia_foodStarvingSeen(state)
  if state ~= nil then
    state = tostring(state):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if not EMERGENCY_HUNGER[state] then return false end
  end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = getEpoch()
  if (nowT - (tonumber(ataxiaTemp.starvingCountAt) or 0)) < STARVING_COUNT_GAP then return false end
  ataxiaTemp.starvingCountAt = nowT
  ataxia_foodTrouble("starving")
  return true
end

function ataxia_foodTroubleClear()
  if ataxiaTemp then ataxiaTemp.foodTrouble = nil end
end

-- The GMCP affliction, in the tower only: a pass-out outside of a climb has no boon screen to warn. The run
-- record can be off for a while inside (a reload mid-ripple, a failed /run_start), so the basher's own place
-- flag also counts, as onBoonsOffered (mnemosyne/004) uses it (review 2026-12-07).
function ataxia_foodTroubleOnAff()
  local add = gmcp and gmcp.Char and gmcp.Char.Afflictions and gmcp.Char.Afflictions.Add
  local name = type(add) == "table" and tostring(add.name or ""):lower() or ""
  if name ~= "unconsciousness" then return false end
  local M = ataxia and ataxia.mnemosyne
  local inClimb = (M and M.run and M.run.active) or (ataxiaBasher and ataxiaBasher.inMnemosyne)
  if not inClimb then return false end
  ataxia_foodTrouble("passedOut")
  return true
end

-- ---------------------------------------------------------------------------
-- FAMINE IN THE FIGHT: READ HUNGER DURING IT, NOT ONLY AFTER THE LAST KILL (2026-12-07)
-- ---------------------------------------------------------------------------
--
-- Famine: "Taking damage has a chance to make you more hungry, and your healing received from
-- elixirs, moss, and potash is reduced by 20%." The top-up above runs on a room's LAST kill, so a
-- long fight or a boss never read hunger before the room was clear, and the hunger drains off the
-- DAMAGE WE TAKE. `ataxia_famineHungerCheck` is called from the one handler that runs on each
-- "Health lost" line in the tower (basher/018 ataxia_hiddenHpTyped) and asks with STAT (SCORE shows the
-- same row; see the section above). The answer goes through ataxia_hungerSeen above: an emergency
-- state feeds at once; any other state below "utterly satiated" feeds at the next kill
-- (ataxia_famineTopUp). ataxiaTemp.famineAskOpen marks the ask as not yet answered.
--
-- FAMINE_CHECK_EVERY is OUR choice (a fight's worth of damage, not a game fact): no hunger reading
-- is on record for how fast damage drains it. Both stamps must be older: the last reading
-- (ataxiaTemp.hungerSeenAt, any STAT or SCORE) and the last check we sent (ataxiaTemp.famineCheckAt).
local FAMINE_CHECK_EVERY = 40

function ataxia_famineHungerCheck(why)
  if not mnemFamine then return false, "no Famine" end
  if not (ataxiaBasher and ataxiaBasher.inMnemosyne == true) then return false, "not in the tower" end
  if ataxia and ataxia.settings and ataxia.settings.hornAuto == false then return false, "hornAuto is off" end
  ataxiaTemp = ataxiaTemp or {}
  local nowT = getEpoch()
  if (nowT - (tonumber(ataxiaTemp.hungerSeenAt) or -math.huge)) < FAMINE_CHECK_EVERY then
    return false, "hunger read less than " .. FAMINE_CHECK_EVERY .. " s ago"
  end
  if (nowT - (tonumber(ataxiaTemp.famineCheckAt) or -math.huge)) < FAMINE_CHECK_EVERY then
    return false, "STAT asked less than " .. FAMINE_CHECK_EVERY .. " s ago"
  end
  ataxiaTemp.famineCheckAt, ataxiaTemp.famineAskOpen = nowT, true
  send("stat", false)
  return true, tostring(why or "damage taken")
end

-- Under Famine in the tower our elixir, moss and potash heal 20% less (basher/018 FAMINE_HEAL 0.8),
-- so the sip clock that stands in when NO sip was seen (mnemosyne/009 S._hitRunReady, 018 K.landReady)
-- is 1.25 times as long. A sip that WAS seen still counts as one heal. Waits that
-- compare REAL health (returnAt, recoverAt, escapeAt, K.healedUp's HEAL_BLOWS) are not stretched:
-- they read the health we have, which already shows the cut.
function ataxia_famineHealStretch()
  if mnemFamine == true and ataxiaBasher ~= nil and ataxiaBasher.inMnemosyne == true then return 1.25 end
  return 1
end

-- ---------------------------------------------------------------------------
-- HEALING METABOLISM: THE SATIATION SKILL, BELOW AN HP THRESHOLD (v4.7.452; no food since v4.7.454)
-- ---------------------------------------------------------------------------
--
--   Healing Metabolism: "Your health elixirs are 50% more effective while you possess the
--                        satiation defence."
--   Satiation (Survival, AB 1390): SATIATION. 4.00 seconds of equilibrium, 100 mana. "you will
--     begin to concentrate on processing your food more efficiently. After activating it, you'll
--     have a short period during which to eat some food."
--
-- THE SKILL ALONE GIVES THE DEFENCE (user's screen, 2026-10-26): GMCP `+ ( def satiation ) +` came
-- BEFORE "You begin concentrating on efficient digestion.", with no food eaten, and it ended about
-- 11.3 s later ("Your digestive efficiency returns to normal.", 12:22:21.449 -> 12:22:32.744).
-- v4.7.452 ate a corpse or a horn item with every cast; at one cast per ~11 s that empties the
-- six-item horn in about a minute, so the meal is gone. Whether food lengthens the defence is NOT
-- tested.
--
-- WHEN (user's choice, v4.7.454): only while health is below `ataxia.settings.satiationHpAt` %
-- (default 75, `horn hp <n>`), so the 50% elixir bonus covers the sips that matter and no
-- equilibrium or mana is spent at full health. Kept up at ~9 mana/s and a third of equilibrium,
-- it would compete with every equilibrium rider (belch, deepfreeze, quash) for nothing.
--
-- `satiation` is SENT DIRECTLY (a queued command can be deleted by `queue addclear`, the v4.7.304
-- rule above). Gates: the boon, the defence absent, balance and equilibrium rested, mana >= 100 +
-- `satiationManaFloor` % of max (default 30), no paralysis/stun/unconsciousness/asleep, no escape.
--
-- NOT OFF BALANCE AND NOT DURING AN ESCAPE (v4.7.858). Off balance the game refuses it and keeps it ("satiation was added to your
-- balance queue", OURS, 2026-12-22 10:01:31.175). 29 of 49 ran from there, later than we wanted, and in 6 cases a step or a tumble
-- that was ordered already then waited 2.2 to 3.6 s for the equilibrium (raw records of 2026-12-21 to 24). The first reading with our balance up is the
-- moment in which the game runs the queued round, so it asks ataxiaBasher_queueRested (basher/024), whose timer calls it again: replayed on two records, 33 casts, against 36 and 40
-- refused ones when it goes at that first reading (one reader, UNCHECKED). A rescue goes first.
--
-- GMCP IS THE PROOF. A Defences.Add of `satiation` confirms; no Add within SATIATION_CONFIRM
-- seconds counts a failure, and SATIATION_MAX_FAILS failures in a row stop the attempts for
-- SATIATION_BACKOFF seconds. The activation line (trigger 791) tells the back-off echo whether the
-- skill fired at all.

local SATIATION_CMD = "satiation"
local SATIATION_MANA = 100
local SATIATION_CONFIRM = 5      -- seconds for the Defences.Add (it arrives with the activation)
local SATIATION_MAX_FAILS = 3
local SATIATION_BACKOFF = 300
local SATIATION_MANA_FLOOR_DEFAULT = 30 -- % of max mana that must remain after the 100 is paid
local SATIATION_HP_DEFAULT = 75         -- cast only below this % of max health
-- Afflictions that stop the skill.
local SATIATION_BLOCKERS = { "paralysis", "stun", "unconsciousness", "asleep" }

local function isSatiationDef(name)
  return type(name) == "string" and name:lower() == "satiation"
end

local function satiationConfirmCleanup()
  if ataxiaTemp.satiationConfirmTimer then pcall(killTimer, ataxiaTemp.satiationConfirmTimer) end
  ataxiaTemp.satiationConfirmTimer = nil
end

local function satiationBlocked()
  if not affed then return false end
  for _, a in ipairs(SATIATION_BLOCKERS) do
    if affed(a) then return true end
  end
  return false
end

local function satiationManaOk(v)
  local mp, maxmp = tonumber(v.mp), tonumber(v.maxmp)
  if not mp or not maxmp or maxmp <= 0 then return false end
  local floor = tonumber(ataxia.settings and ataxia.settings.satiationManaFloor)
  if floor == nil then floor = SATIATION_MANA_FLOOR_DEFAULT end
  return (mp - SATIATION_MANA) >= maxmp * floor / 100
end

local function satiationHpLow(v)
  local hp, maxhp = tonumber(v.hp), tonumber(v.maxhp)
  if not hp or not maxhp or maxhp <= 0 then return false end
  local at = tonumber(ataxia.settings and ataxia.settings.satiationHpAt)
  if at == nil then at = SATIATION_HP_DEFAULT end
  return hp < maxhp * at / 100
end

-- Trigger 791: "You begin concentrating on efficient digestion." The skill fired.
function ataxia_satiationActivated()
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.satiationActivatedAt = getEpoch()
  if ataxiaBasher_eqTaken then ataxiaBasher_eqTaken() end -- no piece of the class's round took it (basher/002 pieceDue)
end

-- No Defences.Add arrived for the attempt stamped at `attemptAt`.
function ataxia_satiationUnconfirmed(attemptAt)
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.satiationConfirmTimer = nil
  if ataxiaTemp.satiationPendingAt ~= attemptAt then return false end
  ataxiaTemp.satiationPendingAt = nil
  ataxiaTemp.satiationFails = (tonumber(ataxiaTemp.satiationFails) or 0) + 1
  if ataxiaTemp.satiationFails >= SATIATION_MAX_FAILS then
    ataxiaTemp.satiationFails = 0
    ataxiaTemp.satiationBackoffUntil = getEpoch() + SATIATION_BACKOFF
    if ataxiaEcho then
      local activated = (tonumber(ataxiaTemp.satiationActivatedAt) or 0) >= attemptAt
      ataxiaEcho("<red>Healing Metabolism: SATIATION did not raise the defence "
        .. SATIATION_MAX_FAILS .. " times<reset> -- stopping for " .. SATIATION_BACKOFF .. "s. "
        .. (activated and "The skill activated, but GMCP did not report the defence."
          or "The skill never activated: check mana, balance and equilibrium."))
    end
  end
  return true
end

-- Send `satiation` if every gate passes. Returns true when an attempt started.
function ataxia_satiationTick()
  if not ataxiaBasher_towerBoon(mnemHealingMetabolism) then return false end
  ataxiaTemp = ataxiaTemp or {}
  local rested = ataxiaBasher_queueRested() -- before every other gate: its clock needs each reading
  if ataxia.defences and ataxia.defences.satiation then return false end
  local v = gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(v) ~= "table" or not rested then return false end
  local nowT = getEpoch()
  if nowT < (tonumber(ataxiaTemp.satiationBackoffUntil) or 0) then return false end
  -- One attempt at a time: the confirm timer releases it. The +2 is a backstop for a timer a
  -- reload killed, so a lost timer cannot hold the upkeep shut.
  if ataxiaTemp.satiationPendingAt
    and (nowT - ataxiaTemp.satiationPendingAt) < SATIATION_CONFIRM + 2 then return false end
  if not satiationHpLow(v) then return false end
  if not satiationManaOk(v) then return false end
  if satiationBlocked() then return false end
  if ataxia_escapeOwnsEq then -- mnemosyne/009: the way out needs the equilibrium first
    local ok, owns = pcall(ataxia_escapeOwnsEq)
    if ok and owns then return false end
  end
  if ataxiaBasher.enabled and ataxiaBasher_rescuesNow() then return false end -- it needs the balances too: the next reading is ours

  send(SATIATION_CMD, false)
  ataxiaTemp.satiationPendingAt = nowT
  satiationConfirmCleanup()
  ataxiaTemp.satiationConfirmTimer = tempTimer(SATIATION_CONFIRM, function()
    ataxia_satiationUnconfirmed(nowT)
  end)
  return true
end

-- GMCP Char.Defences.Add: the defence is up.
function ataxia_satiationGained()
  local add = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Add
  local name = type(add) == "table" and (add.name or add[1]) or add
  if not isSatiationDef(name) then return false end
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.satiationPendingAt, ataxiaTemp.satiationFails = nil, 0
  ataxiaTemp.satiationBackoffUntil = nil
  satiationConfirmCleanup()
  return true
end

-- GMCP Char.Defences.Remove: the defence lapsed. Try again at once (the tick re-checks every gate).
function ataxia_satiationLost()
  local rem = gmcp and gmcp.Char and gmcp.Char.Defences and gmcp.Char.Defences.Remove
  local name = type(rem) == "table" and rem[1] or rem
  if not isSatiationDef(name) then return false end
  if ataxia.defences then ataxia.defences.satiation = nil end
  return ataxia_satiationTick()
end

-- Re-registered on every load; the previous registrations (a SYSUPDATE reload) are killed first
-- so the handlers cannot stack. The ids live on ataxiaTemp, which survives a reload and is never
-- serialized (a timer or handler id on the saved namespace names a stranger after a restart).
ataxiaTemp = ataxiaTemp or {}
for _, key in ipairs({ "satiateDefHandler", "satiationAddHandler", "satiationVitalsHandler", "foodTroubleAffHandler" }) do
  if ataxiaTemp[key] and killAnonymousEventHandler then
    pcall(killAnonymousEventHandler, ataxiaTemp[key])
  end
  ataxiaTemp[key] = nil
end
ataxiaTemp.satiateDefHandler = registerAnonymousEventHandler("gmcp.Char.Defences.Remove", function()
  if ataxia_satiationLost then ataxia_satiationLost() end
end)
ataxiaTemp.satiationAddHandler = registerAnonymousEventHandler("gmcp.Char.Defences.Add", function()
  if ataxia_satiationGained then ataxia_satiationGained() end
end)
ataxiaTemp.satiationVitalsHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
  if ataxia_satiationTick then ataxia_satiationTick() end
end)
ataxiaTemp.foodTroubleAffHandler = registerAnonymousEventHandler("gmcp.Char.Afflictions.Add", function()
  if ataxia_foodTroubleOnAff then ataxia_foodTroubleOnAff() end
end)
