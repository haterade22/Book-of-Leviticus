--[[mudlet
type: script
name: Class Detect Engine
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Class Detect
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Enemy Class Detection + Curingset Auto-Switching
-- Identifies the class of the player attacking us and switches curingset accordingly.
-- 1v1 only: if multiple attackers detected, or while in a party, stays on "normal" curingset.
-- Our target's class is used only while no one has hit us (classDetect.facingClass).

classDetect = classDetect or {}

--------------------------------------------------------------------------------
-- STATE
--------------------------------------------------------------------------------

classDetect.state = classDetect.state or {
  enabled = true,
  attackerClass = nil,
  attackerName = nil,
  attackerSpec = nil,
  attackers = {},
  currentCuringset = "normal",
  lastSwitchTime = 0,
  combatTimeout = nil,
  lastRoomNum = nil,
}
-- Assigned here too: a reload keeps the old state table, which has no such field.
classDetect.state.hits = classDetect.state.hits or {}

--------------------------------------------------------------------------------
-- CONFIG (persisted via save/load)
--------------------------------------------------------------------------------

classDetect.config = classDetect.config or {
  -- 15 -> 30 (v4.7.275). The timeout is reset ONLY by a class-signature line, never by taking
  -- damage, so a lull in identifiable attacks reads as "combat ended" and reverts the curingset
  -- -- which also fires `All your defence priorities have been reset to defaults` mid-fight.
  -- The 2026-08-19 Grulk log did that three times in 123 seconds, once while we were prone,
  -- bleeding and locked. Fixing the Sentinel patterns (022_Sentinel_Class_Grab) removes most of
  -- the cause; this is the backstop for a genuine lull -- he left and re-entered the room six
  -- times while kiting, and a reverted curingset mid-kite is worse than a stale one.
  combatTimeoutSeconds = 30,
  debounceMs = 500,
  echoSwitches = true,
  proactiveLookup = true,
  apiLookupEnabled = true,
}

--------------------------------------------------------------------------------
-- CURINGSET MAP (1:1, one curingset per class)
--------------------------------------------------------------------------------

classDetect.curingsetMap = classDetect.curingsetMap or {
  ["Serpent"]       = "serpent",
  ["Shaman"]        = "shaman",
  ["Apostate"]      = "apostate",
  ["Bard"]          = "bard",
  ["Blademaster"]   = "blademaster",
  ["Monk"]          = "monk",
  ["Shikudo"]       = "shikudo",
  ["Magi"]          = "magi",
  ["Priest"]        = "priest",
  ["Depthswalker"]  = "depthswalker",
  ["Psion"]         = "psion",
  ["Occultist"]     = "occultist",
  ["Jester"]        = "jester",
  ["Alchemist"]     = "alchemist",
  ["Pariah"]        = "pariah",
  ["Druid"]         = "druid",
  ["Sentinel"]      = "sentinel",
  ["Sylvan"]        = "sylvan",
  ["Infernal"]      = "infernal",
  ["Paladin"]       = "paladin",
  ["Runewarden"]    = "knights",
  ["Unnamable"]     = "unnamable",
  ["Airlord"]       = "airlord",
  ["Earthlord"]     = "earthlord",
  ["Firelord"]      = "firelord",
  ["Waterlord"]     = "waterlord",
  ["Dragon"]        = "dragon",
}

classDetect.validCuringsets = {
  normal = true, slowcuring = true, infernal = true, wundersys = true,
  waterlord = true, general = true, depthswalker = true, apostate = true,
  bashing = true, knights = true, paladin = true, serpent = true,
  shikudo = true, sentinel = true, occultist = true, alchemist = true,
  pariah = true, druid = true, runewarden = true, priest = true,
  unnamable = true,
}

--------------------------------------------------------------------------------
-- ECHO
--------------------------------------------------------------------------------

function classDetect.echo(text)
  cecho("\n<dark_orchid>[<light_slate_blue>ClassDetect<dark_orchid>]<lavender>: <plum>" .. text)
end

--------------------------------------------------------------------------------
-- SAVE / LOAD
--------------------------------------------------------------------------------

function classDetect.getSavePath()
  return getMudletHomeDir() .. "/classDetect_config.lua"
end

function classDetect.save()
  local path = classDetect.getSavePath()
  local data = {
    config = classDetect.config,
    curingsetMap = classDetect.curingsetMap,
  }
  table.save(path, data)

  -- Profile backup (re-read from file to avoid circular ref issues)
  _ataxia_backup = _ataxia_backup or {}
  _ataxia_backup.classDetect = {}
  table.load(path, _ataxia_backup.classDetect)
end

function classDetect.load()
  local path = classDetect.getSavePath()
  local data = nil
  if io.exists(path) then
    data = {}
    table.load(path, data)
  elseif _ataxia_backup and _ataxia_backup.classDetect then
    data = _ataxia_backup.classDetect
  end
  if data then
    if data.config then
      for k, v in pairs(data.config) do
        classDetect.config[k] = v
      end
      -- `csd off` is saved with the config; a file from before v4.7.807 does not say.
      if classDetect.config.enabled ~= nil then classDetect.state.enabled = classDetect.config.enabled end
    end
    if data.curingsetMap then
      classDetect.curingsetMap = data.curingsetMap
    end
  end
end

--------------------------------------------------------------------------------
-- ATTACKER COUNT HELPER
--------------------------------------------------------------------------------

local function countAttackers()
  local n = 0
  for _ in pairs(classDetect.state.attackers) do
    n = n + 1
  end
  return n
end

--------------------------------------------------------------------------------
-- A STORED CLASS AGES (2026-12-17, the Antoninus spar)
--
-- A player changes class: Antoninus was a Runewarden in our NDB and a Dragon that night (his HONOURS: "He is a member
-- of the Dragon class."; his keening, kb/raw/logs/ours/2026-12-17_161653_Antoninus.log). The target change read the old
-- class and switched to `knights`; the HONOURS and the API answer then wrote Dragon into the NDB, and nothing told the
-- curing set. So every class we see goes through classDetect.observeClass, which stamps WHEN (classAt, epoch seconds)
-- and HOW (classHow: "line" = a game line, "api" = the web API), and a class older than CLASS_FRESH_S is a guess.
--
-- One day: a class switch needs no long wait (he can own several classes), so a class from another day proves
-- nothing about tonight, and the check that replaces the guess (the web API) sends nothing to the game and costs no
-- balance. A record with no stamp (every record stored before this change) is a guess too.
--------------------------------------------------------------------------------

classDetect.CLASS_FRESH_S = 24 * 3600

local function clockNow() return (getEpoch and getEpoch()) or os.time() end

-- Age in seconds of the stored class of `name`, or nil when the record has no stamp.
function classDetect.classAge(name)
  local rec = type(name) == "string" and ataxiaNDB and ataxiaNDB.players and ataxiaNDB.players[name:title()]
  if type(rec) ~= "table" or type(rec.classAt) ~= "number" then return nil end
  return math.max(0, clockNow() - rec.classAt)
end

function classDetect.classIsFresh(name)
  local age = classDetect.classAge(name)
  return age ~= nil and age < classDetect.CLASS_FRESH_S
end

-- A spec and its parent class. HONOURS and the API name only the parent ("He is a member of the Monk class."); only a
-- line of the fight names the spec (determine_class/006: a staff line is a Shikudo, "never downgrade to Monk"). Nothing
-- writes "Tekura" today (ataxia/007), but a stored one is kept the same way. Review of f994aa15e, HIGH 1.
classDetect.SPEC_PARENT = { Shikudo = "Monk", Tekura = "Monk" }
-- A kept spec ages like any stored class: it is kept only while its own stamp is under SPEC_KEEP_S, and a parent class
-- answer never restamps it (N1 of the re-review: a player who moved Shikudo -> Tekura kept `shikudo` for ever). Older: the
-- parent class passes as a guess, and a spec line of the fight itself still wins.
classDetect.SPEC_KEEP_S = 7 * 24 * 3600
-- A spec the fight named counts only while that hit is this recent (N2: a stale hit record is not this fight).
classDetect.SPEC_FIGHT_S = 60

-- Why a class or a set did not move: one decision-log row (the Trap sheet: every guard return gives a reason).
local function holdWhy(why)
  if ataxia_decision then pcall(ataxia_decision, "class detect", "hold", why) end
end

-- Write a class into the NDB with its stamp. how: "line" or "api". A game line seen within the fresh window outranks an
-- API answer (the API can lag a class change); an API answer never overwrites it, and one that agrees leaves the line's
-- record as it is. keepSpec (observeClass): a parent class never replaces its spec; the spec is kept while its own stamp is under SPEC_KEEP_S.
-- Returns the class now stored, the class it replaced, and why it kept the old one ("spec", "line") or nil.
local function storeClass(name, className, how, keepSpec)
  if not (ataxiaNDB and ataxiaNDB.players) then return className, nil end
  local rec = ataxiaNDB.players[name]
  if type(rec) ~= "table" then
    rec = {}
    ataxiaNDB.players[name] = rec
  end
  local old = rec.class
  if keepSpec and old and classDetect.SPEC_PARENT[old] == className and type(rec.classAt) == "number"
      and clockNow() - rec.classAt < classDetect.SPEC_KEEP_S then
    return old, old, "spec"                       -- the spec keeps its own age: no restamp
  end
  if how == "api" and rec.classHow == "line" and old and classDetect.classIsFresh(name) then
    if old ~= className then return old, old, "line" end
    return className, old                         -- it agrees: the line's record stays as it is
  end
  rec.class, rec.classAt, rec.classHow = className, clockNow(), how
  return className, old
end
classDetect._storeClass = storeClass

-- Pushed to the curing set once the attacker's hit record exists (defined below, used by observeClass).
local applyObservedClass

-- A class seen for `name`: HONOURS ("He is a member of the Dragon class."), his own class ability (the keening of a
-- Dragonheal), or the web API. `source` names it in the echo; "api" ranks below a game line. Stores the class with its
-- stamp, tells the opponent model, and moves the curing set when he is the one we face. quiet: the caller says the change
-- itself (the HONOURS capture: "Updated class to ..." in additional_information_ndb/002).
function classDetect.observeClass(name, className, source, quiet)
  if type(name) ~= "string" or name == "" or type(className) ~= "string" or className == "" then return end
  if className == "Unknown" then return end
  name = name:title()
  local how = (source == "api") and "api" or "line"
  -- A spec the fight itself named (his hit record, stamped by a real hit line) is kept too, with no NDB record behind it.
-- Never the attacker state: a target change copies the NDB's cached class into it (review of 739, A0).
  local st, key = classDetect.state, name:lower()
  local hit = st.hits and st.hits[key]
  local fightClass = (hit and hit.class and type(hit.at) == "number" and clockNow() - hit.at < classDetect.SPEC_FIGHT_S
      and hit.class)
    or nil
  if fightClass and classDetect.SPEC_PARENT[fightClass] == className then
    storeClass(name, fightClass, "line")
    holdWhy(name .. ": " .. tostring(source) .. " says " .. className .. ", the fight named the spec " .. fightClass
      .. ": kept")
    return
  end
  local stored, old, kept = storeClass(name, className, how, true)
  if stored ~= className then
    if kept == "spec" then
      holdWhy(name .. ": " .. tostring(source) .. " says " .. className .. ", the stored spec " .. tostring(stored)
        .. " is finer: kept, its stamp unchanged")
    else
      holdWhy(name .. ": the API says " .. className .. ", a game line of today said " .. tostring(stored) .. ": kept")
    end
    return
  end
  if not quiet and old and old ~= "Unknown" and old ~= className and classDetect.config.echoSwitches then
    classDetect.echo("<yellow>" .. name .. "<plum> is a <white>" .. className .. "<plum> now (was " .. tostring(old)
      .. "; " .. tostring(source) .. ")")
  end
  if raiseEvent then raiseEvent("player class observed", name, className, how) end
  if applyObservedClass then applyObservedClass(name, className) end
end

--------------------------------------------------------------------------------
-- WHO IS HITTING US
--
-- The user, 2026-11-09, on kb/CONFLICTS.md #75: the anti-class defences follow whoever hits us, and
-- our target's class only when that is unknown. In a duel the two are the same person.
--
-- Only a line that names us counts as a hit. Some class lines name no victim ("X forms a lash of
-- fire"), and the 2026-11-03 group fight had an ally's attack on our target set "vs Magi".
-- A sequence number orders the hits: two lines of one packet can read the same getEpoch().
--------------------------------------------------------------------------------

local function namesUs()
  return type(line) ~= "string" or line:lower():find("%f[%a]you[rs]*%f[%A]") ~= nil
end

-- The row holds our own name as a whole word: "Amranu whispers something to a Vodun doll of Sprucebruce." is all that a Shaman's victim reads.
local function namesOurName()
  local me = ataxia_myName and ataxia_myName()
  return type(line) == "string" and type(me) == "string" and me ~= "" and line:lower():find("%f[%w]" .. me:lower() .. "%f[%W]") ~= nil
end

-- A name that has to do with us: the target, a listed enemy, or somebody who hit us and is still in the fight. `blows` holds those whose
-- blow proved no class (classDetect.blowOnly): the class rows of a Psion never say "you", his blows do.
local function ourFoe(name)
  local low = name:lower()
  local blow = (classDetect.state.blows or {})[low]
  if blow and getEpoch() - blow < classDetect.config.combatTimeoutSeconds then return true end
  if classDetect.state.hits[low] or (type(target) == "string" and target:lower() == low) then return true end
  for _, foe in pairs(ataxiaTemp and ataxiaTemp.enemies or {}) do if type(foe) == "string" and foe:lower() == low then return true end end
  return false
end

function classDetect.noteHit(attackerName, className)
  if not namesUs() then return end
  local st = classDetect.state
  st.hitSeq = (st.hitSeq or 0) + 1
  local key = attackerName:lower()
  local hit = st.hits[key]
  if not hit then
    hit = {}
    st.hits[key] = hit
  end
  -- The Serpent auto-evade counts the same hits (serpent/003_Auto_Evade, 2026-11-11).
  if serpent and serpent.evadeOnHit then pcall(serpent.evadeOnHit, attackerName) end
  -- A player hit us: the bash profile's clock, and the release of a bash set into his class set (deffing/008,
  -- v4.7.706). Before ataxiaDanger.hit, which calls it too but knows no class.
  if ataxia_pveAttacked then pcall(ataxia_pveAttacked, attackerName, className) end
  hit.class, hit.seq = className, st.hitSeq
  -- When (the game line's time): the Pariah defence asks for a Pariah's hit in the last seconds (Algedonic.pariahHitRecent).
  hit.at = getEpoch and getEpoch() or nil
  -- Every class: who is on us, EPITOMISE and the warning (misc_scripts/036_Group_Danger, 2026-12-02). Last: its
  -- warning asks the PvP advice (054), which reads this record through facingClass.
  if ataxiaDanger and ataxiaDanger.hit then pcall(ataxiaDanger.hit, attackerName) end
end

-- The class of whoever hit us last and is still in the fight, or nil. A hit goes when its attacker
-- leaves the room or the combat ends. With two or more attackers
-- the curing set stays on normal; the newest hit still names the class for the anti-class swaps.
function classDetect.facingClass()
  local st = classDetect.state
  if not st.enabled or not st.hits then return nil end
  local class, seq = nil, 0
  for _, hit in pairs(st.hits) do
    if hit.seq > seq then
      class, seq = hit.class, hit.seq
    end
  end
  return class
end

-- The hold after he or we left the room ("THE LEAVE HOLD" below) ends: a blow, another fight, or the end of this one.
local function endHold()
  local st = classDetect.state
  if st.leaveTimer then
    killTimer(st.leaveTimer)
    st.leaveTimer = nil
  end
end

local function clearCombat()
  local st = classDetect.state
  endHold()
  st.attackerClass, st.attackerName, st.attackerSpec = nil, nil, nil
  st.attackers, st.hits = {}, {}
  if st.combatTimeout then
    killTimer(st.combatTimeout)
    st.combatTimeout = nil
  end
end

-- Another man takes over the set while nobody hits us (a new target, an observed class): the fight with the man we tracked is
-- over, as the reset ends it, but without its switch. Else his 30 s timer resets the new man's set, and his spec stays on the
-- new man. By the name and not by the hold: to target the man who left ends the hold, and his timer still runs.
local function takeOver(name)
  local tracked = classDetect.state.attackerName
  if type(tracked) == "string" and tracked:lower() ~= name:lower() then return clearCombat() end
  endHold()
end

--------------------------------------------------------------------------------
-- DEFENCE PRIORITY RE-APPLICATION
--------------------------------------------------------------------------------

-- Reset the curingset's embedded defence list, then re-apply ours. Without the reset, SSC keeps
-- trying the curingset's own defence entries (e.g., toughness/shin/weathering from a shikudo
-- curingset on an Apostate). The list itself is built in deffing/001 (v4.7.520), which every
-- curingset switch calls; this name stays for its callers.
function classDetect.reapplyDefencePriorities()
  if ataxia_reapplyDefencePriorities then return ataxia_reapplyDefencePriorities() end
  return nil, "ataxia_reapplyDefencePriorities is not loaded"
end

--------------------------------------------------------------------------------
-- CURINGSET SWITCHING (debounced)
--------------------------------------------------------------------------------

-- The PvE bash profile (ataxia/008_Bash_Curing_Profile.lua) owns the active curingset
-- while the basher runs. classDetect must not switch out from under it: a switch here
-- would drop us back onto a PvP table mid-swarm, and worse, classDetect never switches
-- BACK to `bash` -- so the profile would stay silently disarmed for the rest of the run.
-- The bash profile restores the pre-bash set itself on "basher disabled", and reads
-- classDetect.state.currentCuringset to know where to restore TO, so leaving that state
-- untouched here is exactly right.
-- Owns = in force (deffing/008 ataxia_pveListOn: active, not away, known to exist): a profile that is `away` (the
-- server on normal after two attackers or a login) owns nothing, so classDetect can still switch for an attacker.
function classDetect.bashProfileOwnsCuringset()
  if ataxia_pveListOn then return ataxia_pveListOn() == true end
  return (ataxia_bashProfileActive and ataxia_bashProfileActive()) == true
end

-- Did a player attack us in the last `secs` s? The clock is deffing/008's (ataxia_playerHitRecent), stamped by every
-- player-hit path through ataxia_pveAttacked; it survives a clearCombat on purpose. Returns the answer and the age.
function classDetect.attackerRecent(secs)
  if ataxia_playerHitRecent then return ataxia_playerHitRecent(secs) end
  return false
end

-- The set for the attacker of this blow: normal with two or more attackers (the 1v1 guard), else his class set.
function classDetect.setForHit(className)
  if countAttackers() > 1 then return "normal" end
  return classDetect.setFor(className)
end

-- In a party the class that matters is not one person's: the target is who the leader calls, and many
-- people attack us. The 2026-11-03 group fight switched sets 77 times in 19 minutes, each with a defence
-- list reset, and an ally's attack on our target set "vs Magi". ataxia.channels is GMCP Comm.Channel.List,
-- the same reader as ataxia_mindnetTellParty. We have not seen `party` leave that list when a party ends:
-- if class sets do not come back after a party, look there first.
function classDetect.inParty()
  -- The game's refusal of a `pt` (ataxia_inParty, 016) says no party, whatever the list says. A party LINE does not
  -- prove one here: any "(Party): " row (a Psion's PSI INSERTION message, a clan named Party) would force the normal
  -- set for a whole 1v1 fight, and the guard below for the same attacker would never let it back (tier-1 review,
  -- v4.7.700). So only the channel list proves a party.
  if ataxia_inParty and ataxia_inParty() == false then return false end
  local channels = ataxia and ataxia.channels
  return type(channels) == "table" and channels.party ~= nil
end

-- The group fights on HERE: we are in a party, and somebody in the room is not attacking us. The channel list can name a party that is over
-- (above), and then a guard on inParty alone would keep us in a room with nobody but our attackers. `hits` = more attacker names
-- (lower case). With no list of the players here the party alone decides.
function classDetect.groupHere(hits)
  if not classDetect.inParty() then return false end
  local here = ataxia and ataxia.playersHere
  if type(here) ~= "table" then return true end
  local foes = {}
  for name in pairs(classDetect.state and classDetect.state.attackers or {}) do foes[name] = true end
  for _, name in ipairs(hits or {}) do foes[name:lower()] = true end
  for _, name in pairs(here) do
    if type(name) == "string" and ((ataxia_isFriend and ataxia_isFriend(name)) or not foes[name:lower()]) then return true end
  end
  return false
end

-- The one way classDetect changes set. It puts back the swaps of the set we leave and reads the
-- new one in the same send (ataxia_switchCuringsetSend), so it must read the old name first.
local function switchSend(setName)
  -- With the link down the send would be lost, so the state must keep naming the server's set.
  if ataxiaPrioSets and ataxiaPrioSets.offline then return end
  local from = classDetect.state.currentCuringset
  classDetect.state.currentCuringset = setName
  if ataxia_switchCuringsetSend then
    ataxia_switchCuringsetSend(setName, from)
  else
    if ataxia_expectSwitch then ataxia_expectSwitch(setName) end
    send("curingset switch " .. setName, false)
  end
  -- The new set brings its own defence list (v4.7.520: resetToNormal sent no re-apply before).
  classDetect.reapplyDefencePriorities()
end

-- The set for an attacker of this class: his class set, or normal (no set for him, or a party). The bash profile
-- asks it too when it lets the bash set go in a fight (ataxia/008 ataxia_bashProfileOff).
function classDetect.setFor(className)
  local setName = classDetect.curingsetMap[className] or "normal"
  if not classDetect.validCuringsets[setName] or classDetect.inParty() then setName = "normal" end
  -- The allowed sets are the maintainer's. A player who has not made this one got a refused switch ("You have no such set."), a
  -- defence list written once more and the words "Switched curingset to", in each fight (2026-12-25). nil: no list was read yet.
  if setName ~= "normal" and ataxia_curingsetHas and ataxia_curingsetHas(setName) == false then
    holdWhy("no curing set `" .. setName .. "` on the server: normal stays (`curingset new " .. setName .. "` makes one)")
    setName = "normal"
  end
  return setName
end

-- correction: an observed class (observeClass) is not flapping, so the 500 ms delay does not hold it back: the API answer to
-- a target change's guess can come inside it.
function classDetect.switchCuringset(className, note, correction)
  if not classDetect.state.enabled then return end
  classDetect.state.switchDropped = nil
  if classDetect.bashProfileOwnsCuringset() then return end

  local setName = classDetect.setFor(className)
  if setName == classDetect.state.currentCuringset then return end

  local now = getEpoch()
  if not correction and (now - classDetect.state.lastSwitchTime) < (classDetect.config.debounceMs / 1000) then
    -- The caller tracks him all the same: his next blow tries again (retryDropped). The value is the set we stay on, the one of
    -- the man before him: a hunt does not save it (ataxia/008 ataxia_bashProfileOn).
    classDetect.state.switchDropped = classDetect.state.currentCuringset
    return
  end

  classDetect.state.lastSwitchTime = now
  -- switchSend re-applies our defence priorities: curingsets carry their own SSC defence list,
  -- which may include abilities the player doesn't have.
  switchSend(setName)

  if classDetect.config.echoSwitches then
    classDetect.echo("Switched curingset to: <white>" .. setName .. "<plum> (vs <yellow>" .. className .. "<plum>"
      .. (note and (", " .. note) or "") .. ")")
  end
end

-- A blow of the man we already track asks for no switch. So a switch that the delay dropped was lost for the whole fight
-- (review of v4.7.800). Only a dropped one: a set that the player chose himself in the fight stays.
local function retryDropped()
  local st = classDetect.state
  if st.switchDropped and st.attackerClass and countAttackers() <= 1 then classDetect.switchCuringset(st.attackerClass) end
end

-- An observed class moves the set when he is the one we face: the attacker of the newest hit (one attacker), or our
-- target while nobody hits us. His hit record and the attacker state take the new class, so facingClass agrees.
applyObservedClass = function(name, className)
  local st = classDetect.state
  if not st.enabled then return end
  local key = name:lower()
  local hit = st.hits and st.hits[key]
  if hit then hit.class = className end
  if type(st.attackerName) == "string" and st.attackerName:lower() == key then
    if st.attackerClass ~= className then st.attackerSpec = nil end -- the spec of the class he had
    st.attackerClass = className
  end
  if countAttackers() > 1 then
    return holdWhy(name .. " is a " .. className .. ": " .. countAttackers() .. " attackers, the set stays normal")
  end
  if hit then
    local facing = classDetect.facingClass()
    if facing == className then return classDetect.switchCuringset(className, nil, true) end
    return holdWhy(name .. " is a " .. className .. ": a newer hit is a " .. tostring(facing) .. "'s, the set follows it")
  end
  local facing = classDetect.facingClass()
  if facing then
    return holdWhy(name .. " is a " .. className .. ": a " .. tostring(facing) .. " hits us, the set follows him")
  end
  if ataxiaTemp and ataxiaTemp.placeholderTarget == key then
    return holdWhy(name .. " is a " .. className .. ": the login's placeholder target, no fight")
  end
  if type(target) == "string" and target:lower() == key then
    takeOver(name)
    classDetect.switchCuringset(className, nil, true)
    st.attackerClass, st.attackerName = className, name
  end
end

--------------------------------------------------------------------------------
-- RESET TO NORMAL
--------------------------------------------------------------------------------

function classDetect.resetToNormal()
  -- Combat state still clears while the bash profile owns the set (so a later PvP fight
  -- starts clean) -- only the switch itself is suppressed. See bashProfileOwnsCuringset.
  if classDetect.bashProfileOwnsCuringset() then
    clearCombat()
    return
  end

  -- No bash set from here (fourth review of v4.7.706): a "fight over" is also a kiting invader's 30 s without a
  -- class line, or one flee-walk room. The bash set comes back on a wade-progress line, 60 s after his last blow
  -- (ataxia/008 ataxia_bashProfileOn).
  if classDetect.state.currentCuringset == "normal" then
    -- Still clear state even if already on normal
    clearCombat()
    return
  end

  clearCombat()

  switchSend("normal")

  if classDetect.config.echoSwitches then
    classDetect.echo("Combat ended, curingset reset to: <white>normal")
  end
end

--------------------------------------------------------------------------------
-- COMBAT TIMEOUT
--------------------------------------------------------------------------------

-- Every blow comes here (setAttackerClass, refreshKnight), so it also ends the leave hold.
function classDetect.resetCombatTimeout()
  endHold()
  if classDetect.state.combatTimeout then
    killTimer(classDetect.state.combatTimeout)
  end
  classDetect.state.combatTimeout = tempTimer(
    classDetect.config.combatTimeoutSeconds,
    function() classDetect.resetToNormal() end
  )
end

--------------------------------------------------------------------------------
-- SET ATTACKER CLASS (called by triggers)
--------------------------------------------------------------------------------

function classDetect.setAttackerClass(attackerName, className)
  if not classDetect.state.enabled then return end
  if not attackerName or attackerName == "" then return end

  attackerName = attackerName:title()

  -- An ally who attacks somebody else is not a second attacker (2026-12-02: both sides had a Magi). Their
  -- class is still worth the record. A spar with a friend is not touched: those lines say "you".
  if not namesUs() and ataxia_isFriend and ataxia_isFriend(attackerName) then
    storeClass(attackerName, className, "line")
    return
  end

  -- A stranger who hunts beside us (2026-12-24). Many class lines name no victim ("A translucent lash coalesces in Zed's hands", a bolt into
  -- their own mob), and one of them ended our hunt: "ATTACKED by Zed while bashing", the queue cleared, the walk home. While the basher
  -- is on such a line is a class to store, unless it holds our name, or the one it names is our target, a listed enemy, or has hit us in
  -- this fight (a line with "you" of his, or a blow in the last 30 s).
  if not namesUs() and not namesOurName() and ataxiaBasher and ataxiaBasher.enabled and not ourFoe(attackerName) then
    storeClass(attackerName, className, "line")
    return
  end

  -- A new attacker, or a new class for the same name, has none of the old one's spec. Cleared BEFORE noteHit: the note
  -- (ataxiaDanger.hit, then the PvP advice, 054) reads facing(), which reads the spec. A spec trigger sets the new one AFTER
  -- this call, so until then the class alone stands. The same attacker in the same class keeps his spec.
  if classDetect.state.attackerName ~= attackerName or classDetect.state.attackerClass ~= className then
    classDetect.state.attackerSpec = nil
  end

  -- Track unique attackers (1v1 guard)
  classDetect.state.attackers[attackerName:lower()] = true
  classDetect.noteHit(attackerName, className)
  -- Store in NDB for persistence, stamped (a class line is a game line: "A STORED CLASS AGES" above). Every hit
  -- stamps it again, so a class seen in this fight stays fresh.
  storeClass(attackerName, className, "line")

  -- If same attacker + same class already tracked, just refresh timeout
  if classDetect.state.attackerName == attackerName
     and classDetect.state.attackerClass == className then
    classDetect.resetCombatTimeout()
    -- A bash set in force here was armed during his fight: his blow releases it into his set (deffing/008).
    if ataxia_pveAttacked then ataxia_pveAttacked(attackerName, className) end
    retryDropped()
    return
  end

  -- Reset combat timeout on every incoming attack
  classDetect.resetCombatTimeout()

  -- 1v1 guard: if multiple attackers, reset to normal. No one class is "the attacker's" then, so it
  -- clears whatever set we are on: in a party we are already on normal (switchCuringset), and the
  -- first attacker's class must not stick for 003_Parrying's auto mode. Every class line wrote the
  -- NDB above, and the target's class reads the NDB first (ataxia_targetClass).
  if countAttackers() > 1 then
    classDetect.state.attackerClass = nil
    classDetect.state.attackerName = nil
    classDetect.state.attackerSpec = nil
    if classDetect.state.currentCuringset ~= "normal" then
      switchSend("normal")
      if classDetect.config.echoSwitches then
        classDetect.echo("<red>Multiple attackers detected -- staying on <white>normal<plum> curingset")
      end
    end
    return
  end

  -- Single attacker — update and switch
  classDetect.state.attackerName = attackerName
  classDetect.state.attackerClass = className
  classDetect.switchCuringset(className)

  raiseEvent("attacker class detected", attackerName, className)
end

--------------------------------------------------------------------------------
-- A KNIGHT'S BLOW THAT PROVES NO CLASS (2026-12-21)
--
-- Four classes swing the same blades and shields, and another class may have a like line. So the lines that joined on
-- 2026-12-21 (triggers 011 and 029: the slash, the swing, the throat, the temple and the ribs) name a class only when the
-- player database says that he is a knight; an unknown attacker is never stored as one (a class line outranks the API's
-- answer for a day). Such a blow, and a blow on no named limb (trigger 032), still says that the knight we already
-- track is on us: his timer starts again and his set stays. Before, a step of ours at 09:03:57 of 2026-12-16 put the set on
-- normal, Arcturus followed and struck on, and no line of ours read a class until 09:05:01 (OURS).
--------------------------------------------------------------------------------

classDetect.KNIGHTS = { Runewarden = true, Infernal = true, Paladin = true, Unnamable = true }

-- The tracked attacker is a knight and struck us: his hit and his timer, with the class we already have. Nothing is stored in
-- the player database. False for anybody else.
function classDetect.refreshKnight(name)
  local st = classDetect.state
  if not st.enabled or type(name) ~= "string" or type(st.attackerName) ~= "string" then return false end
  if st.attackerName:lower() ~= name:lower() or not classDetect.KNIGHTS[st.attackerClass or ""] then return false end
  st.attackers[name:lower()] = true
  classDetect.noteHit(st.attackerName, st.attackerClass)
  classDetect.resetCombatTimeout()
  retryDropped()
  return true
end

-- A line that names an attacker and proves no class: the knight we track, else "somebody is on us" (misc_scripts/036).
function classDetect.blowOnly(name)
  classDetect.state.blows = classDetect.state.blows or {}
  classDetect.state.blows[name:lower()] = getEpoch() -- ourFoe
  if classDetect.refreshKnight(name) then return end
  if ataxiaDanger and ataxiaDanger.hit then ataxiaDanger.hit(name) end
end

--------------------------------------------------------------------------------
-- PROACTIVE: ON TARGET CHANGE
--------------------------------------------------------------------------------

function classDetect.onTargetChanged()
  if not classDetect.state.enabled then return end
  if not classDetect.config.proactiveLookup then return end
  if not target or target == "" or type(target) == "number" then return end

  local cachedClass = nil
  if ataxiaNDB_getClass then
    cachedClass = ataxiaNDB_getClass(target)
  end

  local known = type(cachedClass) == "string" and cachedClass ~= "" and cachedClass ~= "Unknown"
  -- A stored class from another day is a guess ("A STORED CLASS AGES"): use it, and ask the API at once. Its answer
  -- (onApiResponse -> observeClass) moves the set and the NDB if he changed class; HONOURS or his own class line will too.
  local guess = known and not classDetect.classIsFresh(target)
  if (not known or guess) and classDetect.config.apiLookupEnabled then
    classDetect.apiLookup(target)
  end

  -- The login's placeholder target (login/001 ataxia_loginTarget) is looked up and no more: no set and no attacker state,
  -- also not from a late API answer (applyObservedClass). Any later target change ends that.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.placeholderTarget = ataxiaTemp.loginTargeting and target:lower() or nil
  if ataxiaTemp.placeholderTarget then return end

  -- Someone is hitting us, so the set follows them and this target changes nothing. A class we do
  -- not have is still looked up (above): the offence reads the target's class from the NDB.
  if classDetect.facingClass() then return end

  if known then
    local note
    if guess then
      local age = classDetect.classAge(target)
      note = "a guess: stored " .. (age and (math.floor(age / 86400) .. " day(s) ago") or "with no date")
    end
    takeOver(target)
    if classDetect.state.attackerClass ~= cachedClass then classDetect.state.attackerSpec = nil end
    classDetect.switchCuringset(cachedClass, note)
    classDetect.state.attackerClass = cachedClass
    classDetect.state.attackerName = target:title()
  end
end

--------------------------------------------------------------------------------
-- ASYNC API LOOKUP
--------------------------------------------------------------------------------

classDetect._apiPending = classDetect._apiPending or {}

-- A question is pending until its answer or its error (onApiError); a lost one (no event) is asked again after this.
-- Review of f994aa15e, LOW 4: a failed download left the name pending for the session.
classDetect.API_RETRY_S = 60

function classDetect.apiLookup(name)
  if not name or name == "" then return end
  local key = name:lower()
  local at = classDetect._apiPending[key]
  if type(at) == "number" and clockNow() - at < classDetect.API_RETRY_S then return end

  classDetect._apiPending[key] = clockNow()
  local path = getMudletHomeDir() .. "/classDetect_" .. key .. ".json"
  downloadFile(path, "http://api.achaea.com/characters/" .. key .. ".json")
end

-- sysDownloadError: free the name whose download failed. The file name is among the arguments (Mudlet passes the
-- error and the local file name); any argument that names a classDetect_ file counts.
function classDetect.onApiError(_, ...)
  for _, a in ipairs({ ... }) do
    local key = type(a) == "string" and a:match("classDetect_(%w+)%.json")
    if key then
      classDetect._apiPending[key] = nil
      return holdWhy("the API question for " .. key .. " failed (" .. tostring((...)) .. "): asked again at the next target change")
    end
  end
end

function classDetect.onApiResponse(_, path)
  if not path or not path:find("classDetect_") then return end

  local key = path:match("classDetect_(%w+)%.json")
  if not key then return end

  classDetect._apiPending[key] = nil

  local f = io.open(path, "r")
  if not f then return end
  local data = f:read("*a")
  f:close()
  os.remove(path)

  if not data or data == "" then return end

  local ok, decoded = pcall(yajl.to_value, data)
  if not ok or not decoded or not decoded.class then return end

  -- The class lists' spelling ("Dragon" for every dragon: ataxiaNDB_honoursClass, 003).
  local className = (ataxiaNDB_honoursClass and ataxiaNDB_honoursClass(decoded.class)) or decoded.class
  local titleName = key:lower():gsub("^%l", string.upper)

  -- NDB, stamp, opponent model and the set (if he is our target and no one hits us), all in observeClass. A game line
  -- of today outranks this answer.
  local before = ataxiaNDB and ataxiaNDB.players and ataxiaNDB.players[titleName]
  before = type(before) == "table" and before.class or nil
  classDetect.observeClass(titleName, className, "api")
  local after = ataxiaNDB and ataxiaNDB.players and ataxiaNDB.players[titleName]
  after = type(after) == "table" and after.class or nil
  -- A changed class says so in observeClass; a first class says so here.
  if (before == nil or before == "Unknown") and after == className and classDetect.config.echoSwitches
     and target and target:lower() == key then
    classDetect.echo("API lookup: <yellow>" .. titleName .. "<plum> is a <white>" .. className)
  end
end

--------------------------------------------------------------------------------
-- THE LEAVE HOLD (2026-12-21)
--
-- He leaves the room, or we do: until now that was "combat ended" at once. In a duel he follows: of 75 returns to normal in our
-- logs 31 went back to the same set within 15 s (OURS, UNCHECKED), each time two set switches, two list reads and the whole
-- defence list twice, and in between the wrong list. So his class set stays LEAVE_HOLD_S seconds. A blow with a class ends the
-- hold (his keeps the set, another man's takes his own), and so does a new target or an observed class that takes over the set:
-- if it is another man, the old fight ends with it, its 30 s timer and its spec too (takeOver).
-- At once, as before: who left is out of `attackers` and `hits` (else the next attacker counts as a second one and forces
-- normal), and the whole reset when nothing is worth a hold: nobody tracked, on normal already, the bash profile owns the
-- set, or no player's blow in the last 30 s (a man we only targeted: there is no fight that he could follow; a login is no
-- blow here, so it reads the stamp and not attackerRecent, which counts the login as one). Our death and the
-- 30 s with no blow stay as they were. A second room change does not start the time again: a real escape costs 12 s on his
-- set, not more.
--------------------------------------------------------------------------------

classDetect.LEAVE_HOLD_S = 12

function classDetect.holdOrReset(why)
  local st = classDetect.state
  -- The 30 s timer runs from a blow that names a class; the stamp (deffing/008 ataxia_pveAttacked) also knows the blows that
  -- name none (trigger 032).
  local hitAt = tonumber(ataxiaTemp and ataxiaTemp.playerHitAt)
  local struck = st.combatTimeout or (hitAt and getEpoch() - hitAt < classDetect.config.combatTimeoutSeconds)
  if not struck or not st.attackerName or st.currentCuringset == "normal" or classDetect.bashProfileOwnsCuringset() then
    return classDetect.resetToNormal()
  end
  if st.leaveTimer then return end
  -- The state table outlives a reload, and the timer calls the reset by its global name.
  st.leaveTimer = tempTimer(classDetect.LEAVE_HOLD_S, function() classDetect.resetToNormal() end)
  holdWhy(why .. ": the set " .. tostring(st.currentCuringset) .. " stays " .. classDetect.LEAVE_HOLD_S .. " s, he may follow")
end

--------------------------------------------------------------------------------
-- COMBAT END: PLAYER LEFT ROOM
--------------------------------------------------------------------------------

function classDetect.onPlayerLeft()
  if not classDetect.state.enabled then return end
  local person = gmcp.Room.RemovePlayer
  if not person then return end

  -- Remove from attackers set
  classDetect.state.attackers[person:lower()] = nil
  classDetect.state.hits[person:lower()] = nil

  -- If our tracked attacker left, the fight is over unless he strikes again soon
  if classDetect.state.attackerName and
     classDetect.state.attackerName:lower() == person:lower() then
    classDetect.holdOrReset(classDetect.state.attackerName .. " left the room")
  end
end

--------------------------------------------------------------------------------
-- COMBAT END: WE CHANGED ROOMS
--------------------------------------------------------------------------------

function classDetect.onRoomChanged()
  if not classDetect.state.enabled then return end
  if not gmcp or not gmcp.Room or not gmcp.Room.Info then return end

  local newRoom = gmcp.Room.Info.num
  if classDetect.state.lastRoomNum and newRoom ~= classDetect.state.lastRoomNum then
    -- We moved rooms: nobody here has hit us yet, unless we're actively engaged (chasing)
    if not engaged then
      classDetect.state.attackers, classDetect.state.hits = {}, {}
      classDetect.holdOrReset("we left the room")
    end
  end
  classDetect.state.lastRoomNum = newRoom
end

--------------------------------------------------------------------------------
-- COMBAT END: OUR DEATH
--------------------------------------------------------------------------------

function classDetect.onDeath()
  if not classDetect.state.enabled then return end
  if gmcp and gmcp.Char and gmcp.Char.Vitals and gmcp.Char.Vitals.hp == "0" then
    classDetect.resetToNormal()
  end
end

--------------------------------------------------------------------------------
-- STATUS DISPLAY
--------------------------------------------------------------------------------

function classDetect.status()
  cecho("\n<cyan>+==========================================+")
  cecho("\n<cyan>|     <white>CLASS DETECT STATUS<cyan>                  |")
  cecho("\n<cyan>+==========================================+")
  cecho("\n<cyan>| <white>Enabled:     " .. (classDetect.state.enabled and "<green>YES" or "<red>NO"))
  cecho("\n<cyan>| <white>Attacker:    <yellow>" .. (classDetect.state.attackerName or "None"))
  cecho("\n<cyan>| <white>Class:       <yellow>" .. (classDetect.state.attackerClass or "Unknown"))
  cecho("\n<cyan>| <white>Facing:      <yellow>" .. (ataxia_facingClass() or "Unknown"))
  cecho("\n<cyan>| <white>Curingset:   <green>" .. classDetect.state.currentCuringset)
  cecho("\n<cyan>| <white>Timeout:     <grey>" .. classDetect.config.combatTimeoutSeconds .. "s")
  local n = countAttackers()
  cecho("\n<cyan>| <white>Attackers:   " .. (n > 1 and "<red>" or "<green>") .. n .. (n > 1 and " (multi -- normal)" or ""))
  cecho("\n<cyan>| <white>In party:    " .. (classDetect.inParty() and "<red>YES (normal only)" or "<green>NO"))
  cecho("\n<cyan>+==========================================+\n")
end

--------------------------------------------------------------------------------
-- SETUP: BULK CREATE CURINGSETS IN-GAME
--------------------------------------------------------------------------------

-- Which sets this map wants, deduplicated and sorted. Pure, so the count is testable.
function classDetect.wantedCuringsets()
  local seen, out = {}, {}
  for _, setName in pairs(classDetect.curingsetMap or {}) do
    if not seen[setName] then seen[setName] = true; out[#out + 1] = setName end
  end
  table.sort(out)
  return out
end

-- THE MAP WANTS MORE SETS THAN THE GAME ALLOWS (v4.7.247).
--
-- curingsetMap names 27 distinct sets. A live capture puts the cap at 22 ("a total of 22 of
-- your allowed 22"), so this could never fully succeed -- and it sent every `curingset new`
-- with `send(..., false)`, i.e. silently, so the five-plus rejections were invisible and the
-- user was left with a partially-populated map and no idea which classes were missing.
--
-- It now reads CURINGSET LIST first: skip what exists (creating a duplicate wastes one of a
-- hard-capped 22 and makes `curingset switch` ambiguous), stop at the cap, and SAY what it
-- could not create so the choice of which classes matter is the user's.
function classDetect.setup()
  local wanted = classDetect.wantedCuringsets()
  if not ataxia_curingsetRefresh then
    classDetect.echo("<red>Curingset state module missing<plum> -- cannot check the cap; aborting.")
    return
  end
  classDetect.echo("Reading <white>curingset list<plum> before creating anything...")
  ataxia_curingsetRefresh(function(cs)
    if not cs then
      classDetect.echo("<red>Could not read CURINGSET LIST<plum> -- aborting rather than creating blind.")
      return
    end
    local plan = classDetect.planCuringsets(cs, wanted)
    for _, name in ipairs(plan.create) do send("curingset new " .. name, false) end
    if #plan.create > 0 then ataxia_curingsetRefresh(nil, true) end -- setFor takes a set that is not in the list for missing
    classDetect.echo("Created <white>" .. #plan.create .. "<plum>, already present <white>"
      .. #plan.present .. "<plum>, no room for <white>" .. #plan.skipped .. "<plum>.")
    if #plan.skipped > 0 then
      classDetect.echo("<red>No slots for:<plum> " .. table.concat(plan.skipped, ", "))
      classDetect.echo("Free a slot (<white>curingset delete <name><plum>) or <white>CURINGSET EXPAND<plum>, then re-run.")
    end
  end)
end

-- Pure planner: split the wanted sets into already-present / creatable-within-the-cap /
-- no-room. Sorted input in, deterministic plan out, so what gets dropped when the cap bites
-- is stable rather than dependent on pairs() ordering.
function classDetect.planCuringsets(cs, wanted)
  local plan = { create = {}, present = {}, skipped = {} }
  local free = math.max(0, (tonumber(cs.allowed) or 0) - (tonumber(cs.used) or 0))
  for _, name in ipairs(wanted or {}) do
    if (cs.set and cs.set[name] or 0) > 0 then
      plan.present[#plan.present + 1] = name
    elseif free > 0 then
      plan.create[#plan.create + 1] = name
      free = free - 1
    else
      plan.skipped[#plan.skipped + 1] = name
    end
  end
  return plan
end

--------------------------------------------------------------------------------
-- EVENT HANDLER REGISTRATION (with cleanup on reload)
--------------------------------------------------------------------------------

if classDetect._handlers then
  for _, id in pairs(classDetect._handlers) do
    if id then pcall(killAnonymousEventHandler, id) end
  end
end
classDetect._handlers = {}

classDetect._handlers.target = registerAnonymousEventHandler(
  "changed target", "classDetect.onTargetChanged"
)

classDetect._handlers.api = registerAnonymousEventHandler(
  "sysDownloadDone", "classDetect.onApiResponse"
)

classDetect._handlers.apiError = registerAnonymousEventHandler(
  "sysDownloadError", "classDetect.onApiError"
)

classDetect._handlers.playerLeft = registerAnonymousEventHandler(
  "gmcp.Room.RemovePlayer", "classDetect.onPlayerLeft"
)

classDetect._handlers.roomChange = registerAnonymousEventHandler(
  "gmcp.Room.Info", "classDetect.onRoomChanged"
)

classDetect._handlers.death = registerAnonymousEventHandler(
  "gmcp.Char.Vitals", "classDetect.onDeath"
)

--------------------------------------------------------------------------------
-- LOAD SAVED CONFIG
--------------------------------------------------------------------------------

classDetect.load()

classDetect.echo("<green>Class Detect Engine loaded<reset> (enabled: " .. tostring(classDetect.state.enabled) .. ")")
