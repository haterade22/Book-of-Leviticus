--[[mudlet
type: script
name: Serpent Auto Evade
hierarchy:
- Levi_Ataxia
- LEVI
- Levi  Scripts
- Leviticus
- Serpent
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[
    SERPENT AUTO-EVADE (2026-11-11, the user's rules)

    "We should also auto evade in a direction when being targeted by 2 or more people and in
    serpent." The user set the rules:
      - Targeted: 2 different players hit us within 3 s ("2 attackers within 3 seconds should be
        reasonable").
      - Direction: "One that we came in through or random, point is to get out."
      - "it needs balance and not to be paralyzed or web/entangled".

    WHAT COUNTS AS A HIT. classDetect.noteHit (class_detect/001), which the class-grab triggers call
    for an attack line that names us ("you"/"your"). It is the same record the anti-class defences
    read. So an attack that no class-grab trigger knows does not count here. noteHit calls
    serpent.evadeOnHit(name). A FRIEND's blow is no hit (2026-12-18): an ally's area attack that
    lands on us too, a party mate, and our own name are dropped, as the defence advisor drops them
    (misc_scripts/036 D.hit, ataxia_isFriend).

    NOT IN A PARTY (2026-12-18). In a party the group fights on and an evade pulls us out of its
    room; classDetect.groupHere() says so: a party, and somebody here who does not attack us. When that is the ONLY
    thing that stops an evade that would have gone out, ONE line says so for the room (the next
    room says it again). Silence would look like a dead script.

    ONLY THIS ROOM. The window is cleared when the room changes, so hits from the room we left do
    not start a second evade on arrival.

    DIRECTION. The exit of this room that leads to the room we came from (gmcp.Room.Info exits).
    That exit is not used when we got here by an auto-evade, because it leads back into the fight;
    then, or when no exit leads back, a random exit. No exit: no evade.

    GATES. Serpent, `serpent.config.autoEvade` not false (`srevade on|off`), the basher off, not in a
    party, balance up (EVADE costs 2.00 s of balance, kb/classes/serpent.md), and none of paralysis,
    webbed, entangled. Prone: a stand goes first (EVADE refuses while prone). One evade per EVADE_GAP; a
    room change clears that early.
]]--

serpent = serpent or {}
serpent.config = serpent.config or {}
if serpent.config.autoEvade == nil then serpent.config.autoEvade = true end

serpent.evade = serpent.evade or {}
local E = serpent.evade
E.hits = E.hits or {}        -- lower-case name -> getEpoch() of the newest hit in this room
E.WINDOW = 3                 -- seconds: the user's "within 3 seconds"
E.NEEDED = 2                 -- different attackers: the user's "2 attackers"
E.GAP = 3                    -- seconds between two evades from one room
E.BLOCKERS = { "paralysis", "webbed", "entangled" }
E.PARTY = "in a party"

local function now() return getEpoch() end

local function has(aff)
  return ataxia and ataxia.afflictions and ataxia.afflictions[aff] and true or false
end

local function roomInfo()
  return gmcp and gmcp.Room and gmcp.Room.Info
end

-- The exit to take, and why ("the way we came" or "random"), or nil.
function E.pickExit()
  local info = roomInfo()
  if not info or type(info.exits) ~= "table" then return nil end
  local dirs, back = {}, nil
  for dir, num in pairs(info.exits) do
    if E.cameFrom and tostring(num) == tostring(E.cameFrom) then
      if not E.arrivedByEvade then return dir, "the way we came" end
      back = dir   -- leads back into the fight: kept out of the random pick
    else
      dirs[#dirs + 1] = dir
    end
  end
  -- The way back only when it is the only exit: getting out of this room comes first.
  if #dirs == 0 and back then return back, "the only exit" end
  if #dirs == 0 then return nil end
  table.sort(dirs)   -- pairs() has no order; sorted first, so only math.random picks
  return dirs[math.random(#dirs)], "random"
end

-- Different attackers whose newest hit is inside the window, in name order.
function E.recentAttackers()
  local t, list = now(), {}
  for name, at in pairs(E.hits) do
    if t - at <= E.WINDOW then list[#list + 1] = name end
  end
  table.sort(list)
  return list
end

-- Nil when we may evade now, else the reason we may not.
function E.blocked()
  if not (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class == "Serpent") then
    return "not a Serpent"
  end
  if serpent.config.autoEvade == false then return "off" end
  if ataxiaBasher and ataxiaBasher.enabled then return "basher on" end
  if ataxia_leaving and ataxia_leaving() then return "pvpleave waits to leave" end
  local v = gmcp.Char.Vitals
  if not v or v.bal ~= "1" then return "no balance" end
  for _, aff in ipairs(E.BLOCKERS) do
    if has(aff) then return aff end
  end
  if E.sentAt and now() - E.sentAt < E.GAP then return "just evaded" end
  -- Last, so that the line below is said only when this alone stopped an evade.
  if classDetect and classDetect.groupHere and classDetect.groupHere(E.recentAttackers()) then return E.PARTY end
  return nil
end

-- One line for the room, when a party kept us from an evade that would have gone out (silence is a fault).
function E.sayParty(who)
  if E.partyNoted ~= nil then return end
  E.partyNoted = E.roomNum or true
  local text = "AUTO-EVADE HOLD -- in a party: " .. table.concat(who, ", ") .. " hit us, no evade (the group fights on)."
  if leviEcho then leviEcho("serpent", text)
  elseif cecho then cecho("\n(LEVI): [serpent] " .. text) end
end

function E.check()
  local who = E.recentAttackers()
  if #who < E.NEEDED then return false end
  local stop = E.blocked()
  if stop then
    if stop == E.PARTY and E.pickExit() then E.sayParty(who) end
    return false
  end
  local dir, why = E.pickExit()
  if not dir then return false end
  E.sentAt = now()
  -- Survival before the kill: the evade ends our own EXECUTE channel (serpent.executeHold), so the hold goes with it.
  local given = serpent.executing and serpent.executing()
  if given then serpent.state.executing = nil end
  if has("prone") then send("stand", false) end
  -- The PURGE that waited for the EXECUTE (serpent.purgeNow) needs no balance. In front of the evade: slowed, the last command is the one that happens.
  if given and given.purge then send("purge", false) end
  send("evade " .. dir, false)
  cecho("\n<red>AUTO-EVADE: <white>" .. table.concat(who, ", ") .. " hit us within "
    .. E.WINDOW .. " s -- evade " .. dir .. " <dim_grey>(" .. why .. ")"
    .. (given and " <yellow>The EXECUTE of " .. given.who .. " is given up." or ""))
  return true
end

-- From classDetect.noteHit, for each attack line that names us.
function serpent.evadeOnHit(name)
  if type(name) ~= "string" or name == "" then return end
  -- Not ourselves, and not a friend: the defence advisor's filter (misc_scripts/036 D.hit).
  local me = gmcp and gmcp.Char and gmcp.Char.Name and gmcp.Char.Name.name
  if type(me) == "string" and me:lower() == name:lower() then return end
  if ataxia_isFriend and ataxia_isFriend(name) then return end
  E.hits[name:lower()] = now()
  E.check()
end

-- Balance back: two hits that came while we were off balance start the evade now.
function E.onVitals()
  if next(E.hits) then E.check() end
end

function E.onRoom()
  local info = roomInfo()
  if not info or info.num == nil then return end
  if tostring(info.num) ~= tostring(E.roomNum) then -- also the first room after a load
    -- The first Room.Info after a load (roomNum nil) is no move: the engagement stays (2a).
    if E.roomNum ~= nil then E.engaged, E.hits = {}, {} end   -- engagement and hits hold in one room only
    E.cameFrom = E.roomNum
    -- An evade sent in the last 3 s moved us. An older one failed, and this is a walk.
    E.arrivedByEvade = (E.sentAt ~= nil and now() - E.sentAt < 3)
    E.sentAt = nil
    E.partyNoted = nil
  end
  E.roomNum = info.num
end

--[[
    EVADE WHEN ENGAGED (2026-12-18, the maintainer's decision)

    A walk out of a room while someone has us engaged gives him a free blow ("<Name> lashes out at
    you as you turn to flee."). EVADE (Subterfuge, AB record 1211: 2.00 s of balance BASE, not
    while entangled or paralysed) leaves without it: in our 13:37 Proficy log EVADE got out 3 of 3
    (UNVERIFIED here: that log is not in the repository). So the movement aliases (n, s, ... out,
    aliases/.../movement/001-012) send EVADE <dir> in place of the walk ONLY when we are Serpent,
    in a PvP fight, and engaged by someone in this room. Otherwise the plain walk, as before.

    THE ENGAGED SIGNAL (MODEL). Nothing tracked it before (our triggers 136/137 track only OUR own
    engage). The game lines, from kb/raw/logs:
      "<Name> moves in to engage you."            -> he has us engaged
      "<Name> moves in to engage <Other>."        -> he engages another; his hold on us is gone
      "<Name> backs away and eases off."          -> gone
      "<Name> lashes out at you as you turn to flee." / "As you turn away from <Name>, ..."
                                                  -> the blow used the engagement (he re-engages
                                                     with a new "moves in" line in our logs)
    A room change clears all, and an engager no longer in ataxia.playersHere does not count. ENGAGE
    is an Adventurers-only ability (kb/classes/infernal.md), so a mob never sets this: being engaged
    is the PvP signal. Hunting (the basher or Mnemosyne) keeps the plain walk all the same.

    Switch: serpent.config.engagedEvade (`srevade engaged on|off`), default on.
]]--
if serpent.config.engagedEvade == nil then serpent.config.engagedEvade = true end
E.engaged = E.engaged or {}   -- lower-case name -> getEpoch() of his "moves in to engage you"

function E.onEngage(name, whom)
  if type(name) ~= "string" then return end
  if type(whom) == "string" and whom:lower() == "you" then
    E.engaged[name:lower()] = now()
  else
    E.engaged[name:lower()] = nil
  end
end

function E.onDisengage(name)
  if type(name) == "string" then E.engaged[name:lower()] = nil end
end

-- The engagers that still count, in name order: each one in ataxia.playersHere, when that list is known.
function E.engagers()
  local here
  if ataxia and type(ataxia.playersHere) == "table" then
    here = {}
    for _, n in ipairs(ataxia.playersHere) do here[tostring(n):lower()] = true end
  end
  local list = {}
  for name in pairs(E.engaged) do
    if here and not here[name] then
      E.engaged[name] = nil
    else
      list[#list + 1] = name
    end
  end
  table.sort(list)
  return list
end

local function sayEvade(text)
  if leviEcho then leviEcho("serpent", text)
  elseif cecho then cecho("\n(LEVI): [serpent] " .. text) end
end

-- For the movement aliases: "evade <dir>" when that replaces the walk, else nil (the plain walk).
-- The second value is the reason, also for nil.
function E.moveWord(dir)
  if not (gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class == "Serpent") then
    return nil, "not a Serpent"
  end
  if ataxiaBasher and (ataxiaBasher.enabled or ataxiaBasher.inMnemosyne) then return nil, "hunting" end
  local who = E.engagers()
  if #who == 0 then return nil, "nobody here has us engaged" end
  local names = table.concat(who, ", ")
  if serpent.config.engagedEvade == false then
    sayEvade("ENGAGED by " .. names .. " -- plain walk " .. tostring(dir) .. " (srevade engaged is off).")
    return nil, "off"
  end
  sayEvade("ENGAGED by " .. names .. " -- evade " .. tostring(dir) .. " in place of the walk (no free blow).")
  -- EVADE refuses while prone, and a player knocked prone after the press must not get it refused: the chain is
  -- ALWAYS `stand/evade <dir>` in the alias lvmove (ataxia_setChainAlias), and the alias NAME is queued. Mudlet splits
  -- `;` before it sends, so a `stand;evade n` would queue only `stand` and send the evade raw.
  local word, why
  if ataxia_setChainAlias then word, why = ataxia_setChainAlias("lvmove", { "stand", "evade " .. tostring(dir) }) end
  if word then return "lvmove", "engaged by " .. names end
  sayEvade("ENGAGED: the chain alias is not set (" .. tostring(why or "ataxia_setChainAlias is not loaded")
    .. ") -- evade " .. tostring(dir) .. " goes without a stand.")
  return "evade " .. tostring(dir), "engaged by " .. names
end

if E.engageTriggers then
  for _, id in pairs(E.engageTriggers) do pcall(killTrigger, id) end
end
E.engageTriggers = {}
if tempRegexTrigger then
  E.engageTriggers.engage = tempRegexTrigger("^(\\w+) moves in to engage (\\w+)\\.$",
    function() serpent.evade.onEngage(matches[2], matches[3]) end)
  E.engageTriggers.easeOff = tempRegexTrigger("^(\\w+) backs away and eases off\\.",
    function() serpent.evade.onDisengage(matches[2]) end)
  E.engageTriggers.lash = tempRegexTrigger("^(\\w+) lashes out at you as you turn to flee\\.",
    function() serpent.evade.onDisengage(matches[2]) end)
  E.engageTriggers.blow = tempRegexTrigger("^As you turn away from (\\w+), \\w+ delivers a vicious blow to your back",
    function() serpent.evade.onDisengage(matches[2]) end)
end

if E.roomHandler then pcall(killAnonymousEventHandler, E.roomHandler) end
E.roomHandler = registerAnonymousEventHandler("gmcp.Room.Info", function() E.onRoom() end)
-- Someone leaves the room: his engagement is gone (gmcp.Room.RemovePlayer is a name string).
function E.onRemovePlayer()
  local who = gmcp and gmcp.Room and gmcp.Room.RemovePlayer
  if type(who) == "table" then who = who.name end
  if type(who) == "string" then E.engaged[who:lower()] = nil end
end
if E.removeHandler then pcall(killAnonymousEventHandler, E.removeHandler) end
E.removeHandler = registerAnonymousEventHandler("gmcp.Room.RemovePlayer", function() E.onRemovePlayer() end)
if E.vitalsHandler then pcall(killAnonymousEventHandler, E.vitalsHandler) end
E.vitalsHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function() E.onVitals() end)
