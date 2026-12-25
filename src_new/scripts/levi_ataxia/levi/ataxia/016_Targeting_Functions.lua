--[[mudlet
type: script
name: Targeting Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Targeting Functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Puts the target's cure balances back to "all up". Five sites replaced tBals by hand. The old
-- timers kept running, and their code writes to the global tBals, so the old target's 13 s tree
-- timer (trigger 389) marked the NEW target's tree up early and cleared its timer id. Two sites
-- also dropped salve and passive, so "not tBals.salve" read true. One helper, one shape.
-- PARTY CALLS IN PVE (2026-11-24, v4.7.516). Our automatic party calls (target, battlerage, block, affliction, parry and the rest; v4.7.517) are for
-- PvP. In PvE they only spam the channel ("Target: 78823"), so they are off unless the player
-- switched them on (`pvecalls`, saved as ataxia.settings.pvePartyCalls; nil = off, so no migration).
-- PvE = the target is a denizen (a numeric id) or the basher is running. Returns allowed, reason.
-- ataxia_partyCallAllowed(nil) tests the basher alone (a call that names no target).
-- NO PARTY, NO CALL (v4.7.700). The Apostate fight <profile>/fightlogs/2026-12-16_085948_Arcturus.log sent 192 `pt <target>: <curses>` with
-- no party, and the game answered each "You are not the member of any party.". Every caller of this gate (337 sites in
-- 228 files) now asks ataxia_inParty too:
--   true   a party line ("(Party): X says", "You have joined X's party.", trigger 007_Party_Friends) came after the last
--          refusal: Comm.Channel.List may not be sent again when we join (kb/mechanics/mindnet.md, INFERRED);
--   false  the game refused a `pt` (clean-up/002 calls ataxia_partyRefused) and no channel list or party line came after
--          it, or Comm.Channel.List is read and has no `party` channel (ataxia.channels, misc_scripts/030);
--   true   the list has `party`;
--   nil    nothing read yet: the call goes, as before (the cost is one refused line, and silence is the old fault).
-- After we leave a party the first refused `pt` turns the calls off again.
function ataxia_inParty()
	local seen = ataxiaTemp and ataxiaTemp.partySeenAt
	local refused = ataxiaTemp and ataxiaTemp.partyRefusedAt
	if seen and (not refused or seen >= refused) then return true, "a party line came" end
	if refused then return false, "the game said we are in no party (no channel list since)" end
	local ch = ataxia and ataxia.channels
	if type(ch) ~= "table" or next(ch) == nil then return nil, "the channel list is not read yet" end
	if ch.party ~= nil then return true, "in a party" end
	return false, "no party channel in GMCP Comm.Channel.List"
end

-- clean-up/002, on "You are not the member of any party.". A new channel list ends it (misc_scripts/030).
function ataxia_partyRefused()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.partyRefusedAt = getEpoch()
	ataxiaTemp.partySeenAt = nil
end

-- 007_Party_Friends, on a party line.
function ataxia_partySeen()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.partySeenAt = getEpoch()
	ataxiaTemp.partyRefusedAt = nil
end

-- `relay` off stops every call of ours: about 60 triggers ask only this function (v4.7.806). nil is on.
function ataxia_partyCallAllowed(tgt)
	if partyrelay == false then return false, "the party relay is off (relay)" end
	local pve = tonumber(tgt) ~= nil or (ataxiaBasher ~= nil and ataxiaBasher.enabled == true)
	if pve and not (ataxia and ataxia.settings and ataxia.settings.pvePartyCalls == true) then
		return false, "pve party calls are off (pvecalls)"
	end
	local inParty, why = ataxia_inParty()
	if inParty == false then return false, why end
	return true, pve and "pve calls switched on" or "pvp"
end

function ataxia_resetTargetBals()
	if tBals and tBals.timers then
		for _, id in pairs(tBals.timers) do killTimer(id) end
	end
	tBals = {tree = true, focus = true, plant = true, salve = true, timers = {}, passive = true}
end

-- A TYPED `t NAME` (2026-12-02). Two group fights: we typed the name that the leader had just called five
-- times, 1 to 5 s later, to pass it to the party, and each time the switch wiped what the tracker held on that
-- living target. And `t harkon`, for `t haeron`, sent a staffcast at the person who fought beside us.
--   "same"    the target we hold, and it is here: the name goes out again, the tracker stays.
--   "friend"  an ally, or somebody who spoke in our party or was in our group in the last 30 min: no switch.
--   "switch"  anything else, a leader's call, a denizen, the basher, or the same name again within 3 s.
-- So a typed reset on the same target, and an attack on an ally, are the name typed twice.
local TYPED_AGAIN, FRIEND_FOR = 3, 1800

function ataxia_noteFriend(name)
	if type(name) ~= "string" or name == "" or name:lower() == "you" then return end
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.friends = ataxiaTemp.friends or {}
	ataxiaTemp.friends[name:lower()] = getEpoch()
end

-- SPARRING WITH OUR OWN (v4.7.686; the maintainer, 2026-12-15: "I need to be able to target Mhaldorians please"). `sparmates on`: nobody
-- counts as a friend, so one `t NAME` takes a city or party mate, and every other reader of ataxia_isFriend treats them as an opponent.
-- ataxiaTemp, so it ends with the session.
function ataxia_isFriend(name)
	if type(name) ~= "string" or not ataxiaTemp then return false end
	if ataxiaTemp.sparMates == true then return false end
	local low = name:lower()
	local at = ataxiaTemp.friends and ataxiaTemp.friends[low]
	if at and getEpoch() - at <= FRIEND_FOR then return true end
	for _, ally in pairs(ataxiaTemp.allies or {}) do
		if type(ally) == "string" and ally:lower() == low then return true end
	end
	return false
end

function ataxia_typedTarget(name)
	if type(name) ~= "string" or tonumber(name) or ataxiaTemp.leaderCall then return "switch" end
	if ataxiaBasher and ataxiaBasher.enabled then return "switch" end
	local low, last = name:lower(), ataxiaTemp.typedTarget
	ataxiaTemp.typedTarget = nil
	if last and last.name == low and getEpoch() - last.at <= TYPED_AGAIN then return "switch" end
	local answer = "switch"
	if type(target) == "string" and target:lower() == low then
		if targetIshere then answer = "same" end
	elseif ataxia_isFriend(name) then
		answer = "friend"
	end
	if answer ~= "switch" then ataxiaTemp.typedTarget = { name = low, at = getEpoch() } end
	return answer
end

-- The target's health from a party member's call (trigger Party Health Call). It writes what our own
-- ASSESS writes (698_Assess, general/001_Assess), and only for the target we hold.
function ataxia_targetHealthCalled(who, hp, max)
	hp, max = tonumber(hp), tonumber(max)
	if type(target) ~= "string" or not isTargeted(who) or not hp or not max or max <= 0 then return false end
	php = math.floor(hp / max * 100)
	targetHealth = php
	ataxiaTemp.lastAssess = php
	ataxiaTemp.lastAssessHp, ataxiaTemp.lastAssessMax = hp, max
	ataxiaTemp.lastAssessAt, ataxiaTemp.lastAssessWho = getEpoch(), who
	return true
end

-- Our target healed himself by about `pct` percent (his potash, VIGOUR, vitality or sip line): the health reading of HIM
-- goes up, never over 100, and its time stays, because it is still the old reading. Nobody else's reading moves. The
-- figures are old model values (UNCHECKED: no source in the repository); the next ASSESS replaces them. Until 2026-12-18
-- only the sip raised the reading the finishers trust; the others raised the bare `php`, so a finisher fired on a target
-- that had just healed.
function ataxia_targetHealthRaised(who, pct)
	if type(target) ~= "string" or not isTargeted(who) then return false end
	if type(php) == "number" then php = math.min(100, php + pct) end
	local x = ataxiaTemp
	if type(x) ~= "table" or type(x.lastAssess) ~= "number" then return false end
	if type(x.lastAssessWho) == "string" and x.lastAssessWho:lower() ~= who:lower() then return false end
	x.lastAssess = math.min(100, x.lastAssess + pct)
	local hp, max = tonumber(x.lastAssessHp), tonumber(x.lastAssessMax)
	if hp and max then x.lastAssessHp = math.min(max, hp + math.floor(max * pct / 100)) end
	return true
end

-- WHAT WE BELIEVED OF THE OLD TARGET, and of our own round at him (v4.7.804). Both doors to a new target call it: switchTarget (below) and the
-- target list (mage/006 tprio.switchTo), which had said "same as switchTarget does" and left out the parried limb, the fractures and the
-- class states: a group's Dual Blunt went for PULP with the last target's fractures. The caller raises "changed target".
function ataxia_resetForNewTarget()
  ataxiaTemp = ataxiaTemp or {}
  local slaying = falconattack
  falconattack, preventriftlock, tdeliverance, lightbind = false, false, false, false
  taccelerates = 0
  if pariah and pariah.state then pariah.state.burrow = false end
  tAffs = tAffs or {}
  tAffs.criticalspirit, tAffs.criticalmind, tAffs.criticalbody = false, false, false
  pdeconstruct, mindinvert, bodyinvert, spiritinvert, inverted = false, false, false, false, false
  readAuraAffs = { count = 0, list = {} }
  if ataxia_isClass("sentinel") then sAnimals = sAnimals or {} end
  if ataxia_isClass("serpent") then
    ataxiaTemp.suggestions = nil
    if serpent and serpent.state then
      serpent.state.dispelSent = false
      serpent.state.attackInFlight = false
      serpent.state.impatienceDelivered = false
      serpent.state.stupidityImpulseSent = false
      serpent.state.relapsePhase = false
      serpent.state.voyriaSent = false
      serpent.state.geckoStripAttempted = false
    end
    if serpent then
      serpent.impulseSuccess = false
      serpent.impulseRelapsing = false
    end
    if serpent and serpent.hypnosis and serpent.hypnosis.reset then
      serpent.hypnosis.reset()
    end
    if serpent and serpent.resetCureTracking then
      serpent.resetCureTracking()
    end
    hSuggActive = ""
  end
  if ataxia_isClass("priest") then ataxiaTemp.prayerList = nil end
  if ataxia_isClass("pariah") then
    ataxia_resetPariah()
  end
  if string.find(tostring(ataxiaTemp.class), "fire") then ataxiaTemp.firelord = {} end
  if twohanded_resetFractures then twohanded_resetFractures() end

  local class = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
  if class == "Infernal" then send("order hyena passive") end
  -- Only a falcon that we set on the old target. In the fight of 2026-12-22 the order went out at each of 14 switches: it was
  -- refused 10 times, each time by another player's falcon ("An impassive black falcon will not follow your orders."), and the
  -- next FALCON SLAY moved ours without it (17:56:16.389, 24.674, 31.426).
  if class == "Runewarden" and slaying then send("order falcon passive") end
  ataxiaTemp.lastLimbHit = "none"
  ataxiaTemp.parriedLimb = "none"
  affTimers = {}
  disableTimer("Battlefury Perceive")
end

-- `keep`: the target is the one we hold (ataxia_typedTarget said "same"). The name goes out to the game
-- again and nothing is reset.
function switchTarget(who, keep)
	local tName = who
	local oldTarget = target
	possible_targets = ataxiaTemp.enemies or {}

	local found_target = false
  if who ~= target and not keep and lb and lb.resetAll then lb.resetAll(target) end
	if ataxia.playersHere and type(ataxia.playersHere) == "table" then
		for i,v in pairs(ataxia.playersHere) do
			if string.find(v, tName) then
				target = v
				found_target = true
				break
			end
		end				
	end

	for i,v in pairs(possible_targets) do
		if v == tName and not found_target then
			target = v
			found_target = true				
			break									
		end
	end

	if not found_target then						
		for i,v in pairs(possible_targets) do 	
			if string.find(v, tName) and not found_target then
				target = v
				found_target = true					
				break									
			end
		end
	end

	if not found_target then							
		target = tName
	end
	target = matches[2]
  if type(target) ~= "number" then
  target = matches[2]:lower():title()
  --target = matches[2]
  end
  -- Compare the final target, not the typed spelling, and pass both names to the queue guard.
  if ataxia_roundTargetChanged then ataxia_roundTargetChanged(oldTarget, target) end
	ataxiaEcho("Target acquired. Focusing fire on <white>"..target.."!")
	if ownAttack and ownAttack.switched then ownAttack.switched(target) end   -- misc_scripts/059: its answers are chatter
	send("unally "..target..ataxia.settings.separator.."enemy "..target..ataxia.settings.separator.."st "..target)
  send("settarget " ..target)
  if keep then
    if shikudo and shikudo.markAlive then shikudo.markAlive(target) end   -- no "changed target" here: the dead mark ends too
    -- And the login's placeholder: the player means him now, so class detect takes his class (it asks loginTargeting itself).
    if ataxiaTemp.placeholderTarget and classDetect and classDetect.onTargetChanged then classDetect.onTargetChanged() end
    cecho("\n<DimGrey>Same target: the tracker keeps what it has. Type it again to reset.")
    return
  end

  -- Skip PvP combat state resets when bashing
  if not (ataxiaBasher and ataxiaBasher.enabled) then
    -- The new target's presence. The old target's chase stops here: while it ran, its 1.4 s
    -- TargetOutOfRoom ticks erased what we landed on the new target (paralysis first), then reset
    -- the tracker, the assumed rebounding with it. Nothing else sets targetIshere for a new target
    -- until one of its cure lines. Here if GMCP lists the name, case ignored, or a name it starts
    -- (`t sai` with Saibel listed). An absent target is re-armed by the next RemovePlayer,
    -- Room.Players or leave line.
    disableTimer("TargetOutOfRoom")
    targetIshere = false
    if type(target) == "string" and target ~= "" and type(ataxia.playersHere) == "table" then
      local want = target:lower()
      for _, v in pairs(ataxia.playersHere) do
        if type(v) == "string" and v:lower():sub(1, #want) == want then
          targetIshere = true
          break
        end
      end
    end
    resetStatesV3()
    setafflictionstackslevi()
    php = 100
    targetHealth = 100
    pm = 100
    tburns = 0
    tAffs.burns = 0
    if magi and magi.offense and magi.offense.state then magi.offense.state.burns = 0 end
    tAffs.rebounding = false
    tAffs.shield = false
    tAffs.curseward = false
    tBals.passive = true

    -- Not for serpent.groupRetarget's own switch (ataxiaTemp.autoRetarget).
    if target_calling and partyrelay ~= false and not (ataxiaTemp and ataxiaTemp.autoRetarget) and ataxia_partyCallAllowed(target) then send("pt Target: "..target) end

    targetresetafflictionslevi()
    ataxia_resetTargetBals()
    ataxiaTemp.bleeding = 0
    if lb and lb.resetAll then lb.resetAll(target) end
    ataxia_resetForNewTarget()
    raiseEvent("changed target")


    if zgui and zgui.showTarAffs then
      zgui.showTarAffs()
    end
  end
end

-- Saved switch, like relaylimbs (misc_scripts/031): nil means on, without a migration.
-- The alias lives here so reloading scripts installs it before any attack line arrives.
function levi_attackMarkCommand(arg)
  if arg ~= "on" and arg ~= "off" then
    ataxiaEcho("Use levi attackmark on|off.")
    return false, "expected on or off"
  end
  ataxia = ataxia or {}
  ataxia.settings = ataxia.settings or {}
  ataxia.settings.attackmark = arg == "on"
  if ataxia_saveSettings then ataxia_saveSettings(false) end
  ataxiaEcho("Our attack marker: " .. (arg == "on" and "<green>ON" or "<grey>OFF") .. "<reset>.")
  return true, "attack marker setting saved"
end
ataxiaTemp = ataxiaTemp or {}
-- Until the first ENEMIES and ALLIES of a session both lists were nil: `nt` and the stormhammer pick stopped
-- with an error. The same for the venom lists, which only an offense made: a dstab typed by hand came before it.
ataxiaTemp.enemies = ataxiaTemp.enemies or {}
ataxiaTemp.allies = ataxiaTemp.allies or {}
envenomList, envenomListTwo = envenomList or {}, envenomListTwo or {}
if ataxiaTemp.attackmarkAlias and killAlias then killAlias(ataxiaTemp.attackmarkAlias) end
if tempAlias then
  ataxiaTemp.attackmarkAlias = tempAlias("^levi attackmark(?: (on|off))?$", function()
    levi_attackMarkCommand(matches[2])
  end)
end

-- With `person` the question is about that one only: the lust triggers send their order at the one who lusts us now, and another name that
-- still waited for its answer made it yes for an ally (2026-12-24). Without: is there anybody to reject.
function ataxia_needReject(person)
	if not ataxia.settings.lustlist then return false end
	if not ataxia.lustedto then return false end
	
	local need = false
	ataxia.reject = nil
	for i=1, #ataxia.lustedto do
		-- An ally's Lust lets them summon us: no REJECT and no ENEMY at them, except for Leviticus, who keeps his list (2026-12-24).
		if (person == nil or ataxia.lustedto[i] == person)
			and not table.contains(ataxia.settings.lustlist, ataxia.lustedto[i])
			and (ataxia_isMaintainer() or not ataxia_isFriend(ataxia.lustedto[i])) then
			ataxiaTemp.reject = ataxia.lustedto[i]
			need = true
			break
		end
	end
	return need
end


-- True when GMCP lists exactly this name, case ignored: in ataxia.playersHere (update_stuff/001)
-- or in gmcp.Room.Players. 001 rebuilds the first from the second one name at a time and calls
-- isTargeted as it goes, so with Kaiden listed before Kai, Kai was not in the first yet and the
-- target Kai was renamed Kaiden. gmcp.Room.Players is not updated when someone enters or leaves,
-- so it can name a player who has gone. That name is still a full name, and this only stops a
-- completion.
local function listedHere(name)
  local want = name:lower()
  local list = ataxia and ataxia.playersHere
  if type(list) == "table" then
    for _, v in pairs(list) do
      if type(v) == "string" and v:lower() == want then return true end
    end
  end
  local room = type(gmcp) == "table" and gmcp.Room
  local players = type(room) == "table" and room.Players
  if type(players) == "table" then
    for _, p in pairs(players) do
      if type(p) == "table" and type(p.name) == "string" and p.name:lower() == want then return true end
    end
  end
  return false
end

-- The target name (lower case) a line has already named in full: an exact match, or a part name
-- completed. A full name is never completed again (see isTargeted).
local fullTargetName = nil

--type(target) == "number"
-- A line's name is our target when it is the target's name, case ignored. It is also our target
-- when the target is still a PART of a name (`t sai`) and the line's name starts with it: then
-- the name is completed (updateTarget). It was "either name starts the other", which renamed a
-- full-name target to a bystander: target Kaiden, and "Kai eats a magnesium chip." charged Kai's
-- eat to Kaiden and made Kai the target; target Kai, and Kaiden's lines did the same the other
-- way. So no completion once the target is a full name: one GMCP lists in the room, or one a line
-- has named or completed. A shorter name on a line is someone else (lines arrive whole since
-- v4.7.441, and their captures are whole names), so it never matches.
function isTargeted(who)
if not target then return false end
if type(target) ~= "number" then
  if type(who) ~= "string" then return false end
  local x,y = who:lower(), target:lower()
  if x == y then
    fullTargetName = y
    return true
  end
  if string.starts(x,y) and fullTargetName ~= y and not listedHere(target) then
    updateTarget(x)
    fullTargetName = x
    return true
  end
  return false
end

end

function updateTarget(name)
if type(target) ~= "number" then
  -- Trigger 265 records whose mount the flag is as `target` when its line printed
  -- (ataxiaTemp.mountedWho, v4.7.420), so after `t aga` it can hold part of a name. This is the
  -- same person's name, completed, so the owner is completed with it. TK6 matches the owner with
  -- either name starting the other (ownsMount, tekura6.isMounted), so a part left behind would
  -- also match the next target whose name starts the same way (Agatha after Agathon).
  local who = ataxiaTemp and ataxiaTemp.mountedWho
  if type(who) == "string" and type(target) == "string" and who:lower() == target:lower() then
    ataxiaTemp.mountedWho = name:title()
  end
  target = name:title()
  if shikudo and shikudo.markAlive then shikudo.markAlive(target) end -- `t gro` after a death line compared only "Gro" with the mark
  ataxiaEcho("Updated target full name to: "..target..".")
  if tar_upper then killTrigger(tar_upper) end
  tar_upper = tempTrigger(target, [[ local c = 1
      while selectString("]] .. target .. [[",c) > -1 do
      fg("DarkOrchid")
      c = c + 1
    end
    resetFormat()
  ]])

  if tar_lower then killTrigger(tar_lower) end
  tar_lower = tempTrigger(target:lower(), [[ local c = 1
      while selectString("]] .. target:lower() .. [[",c) > -1 do
      fg("DarkOrchid")
      c = c + 1
    end
    resetFormat()
  ]])
end
end


function switchtarget()

	possible_targets = table.n_intersection(ataxiaTemp.enemies or {}, ataxia.playersHere or {})
  --possible_targets[1] = possible_targets[1] or target
	

	local found_target = false
	if ataxia.playersHere then
  send("ql")
  if table.contains(ataxia.playersHere, possible_targets[1]) then
  found_target = true

  end
  end

  if found_target then
	
  expandAlias("t "..possible_targets[1])
  found_target = true
      if partyrelay ~= false and ataxia_partyCallAllowed(target) then send("pt SWITCHING TARGET to "..target) end
  end
  
  
	if not found_target then							
		target = target
	end
end

function targetresetafflictionslevi()
-- A new target: the Bard's finale gate belonged to the old one (bard/001, the second review of the Bard phase 2).
if ataxia_bardFinaleClear then ataxia_bardFinaleClear("target reset") end
tAffs = {
blindness = true,
deafness = true,
shield = false,
rebounding = true,  -- Assume rebounding up, raze first to be safe
curseward = false,
addiction = false,
aeon = false,
agoraphobia = false,
airfisted = false,
amnesia = false,
anorexia = false,
asphyxiating = false,
asthma = false,
blackout = false,
blistered = false,
bloodfire = false,
bound = false,
brokenleftarm = false,
brokenleftleg = false,
brokenrightarm = false,
brokenrightleg = false,
bruisedribs = false,
burning = false,
cadmuscurse = false,
calcifiedskull = false,
calcifiedtorso = false,
claustrophobia = false,
clumsiness = false,
coldfate = false,
concussion = false,
condemned = false,
conflagration = false,
confusion = false,
constricted = false,
convergence = false,
corruption = false,
crackedribs = false,
cremated = false,
crescendo = false,
crushedthroat = false,
daeggerimpale = false,
damagedhead = false,
damagedleftarm = false,
damagedleftleg = false,
damagedrightarm = false,
damagedrightleg = false,
darkshade = false,
dazed = false,
dazzled = false,
deadening = false,
deathsickness = false,
deepsleep = false,
degenerate = false,
dehydrated = false,
dementia = false,
demonstain = false,
depression = false,
deteriorate = false,
diminished = false,
disloyalty = false,
disrupted = false,
dissonance = false,
dizziness = false,
earworm = false,
empoweredloshre = false,
empoweredmannaz = false,
enlightenment = false,
enmesh = false,
ensorcelled = false,
entangled = false,
epilepsy = false,
fear = false,
flamefisted = false,
flushings = false,
frostbite = false,
frozen = false,
fulminated = false,
generosity = false,
grievouswounds = false,
guilt = false,
haemophilia = false,
hallucinations = false,
hamstrung = false,
hatred = false,
healthleech = false,
heartseed = false,
hecatecurse = false,
hellsight = false,
hindered = false,
homunculusmercury = false,
horror = false,
hypersomnia = false,
hypochondria = false,
hypothermia = false,
icefisted = false,
impaled = false,
impatience = false,
indifference = false,
inquisition = false,
insomnia = false,
internalbleeding = false,
isolation = false,
itching = false,
justice = false,
kaisurge = false,
kkractlebrand = false,
laceratedthroat = false,
lapsingconsciousness = false,
latched = false,
lethargy = false,
lightbind = false,
loneliness = false,
lovers = false,
manaleech = false,
mangledhead = false,
mangledleftarm = false,
mangledleftleg = false,
mangledrightarm = false,
mangledrightleg = false,
masochism = false,
mildtrauma = false,
mindclamp = false,
mindravaged = false,
muddled = false, 
mycalium = false, 
nausea = false, 
numbedleftarm = false, 
numbedrightarm = false, 
pacified = false,
palpatarfeed = false, 
paralysis = false, 
paranoia = false,
parasite = false,
peace = false,
penitence = false,
petrified = false,
phlogisticated = false,
pinshot = false,
pressure = false,
prone = false,
pyramides = false,
pyre = false,
rebbies = false,
recklessness = false,
retribution = false,
revealed = false,
sandfever = false,
scalded = false,
scrambledbrains = false,
scytherus = false,
selarnia = false,
sensitivity = false,
serioustrauma = false,
shadowmadness = false,
shivering = false,
shyness = false,
silenced = false,
silver = false,
skullfractures = false,
slashedthroat = false,
sleeping = false,
slickness = false,
-- Not assumed up (they were true). Only a coating line ever cleared the belief, and a target with
-- no coating prints none, so the Serpent believed a fangbarrier all fight and never impulsed. The
-- opening FLAY of the assumed rebounding strips a coating either way, and that strip prints a
-- line when there was one (kb/sim/rules.md attack.flay.coating 23 of 23, attack.flay.missing).
-- A coating we have not stripped is learned from its lines: the shell forming (442) or a bite it
-- stops (707).
sileris = false,
fangbarrier = false,
slimeobscure = false,
snared = false,
solarburn = false,
spiritburn = false,
stridulating = false,
stupidity = false,
stuttering = false,
temperedcholeric = false, 
temperedmelancholic = false, 
temperedphlegmatic = false, 
temperedsanguine = false, 
tenderskin = false, 
tension = false, 
timeflux = false, 
timeloop = false, 
tonguetied = false, 
torntendons = false, 
transfixation = false, 
trueblind = false, 
unconsciousness = false, 
unweavingbody = false, 
unweavingmind = false, 
unweavingspirit = false, 
vertigo = false, 
vinewreathed = false,
vitiated = false, 
vitrified = false, 
voidfisted = false, 
voyria = false, 
waterbonds = false, 
weakenedmind = false, 
weariness = false, 
webbed = false,
whisperingmadness = false, 
wristfractures = false,
}
  if resetStatesV3 then resetStatesV3() end
  -- Reset kelp disambiguation on target change
  lastKelpAffs = nil
  lastKelp = nil
  if kelpDisambiguateTimer then killTimer(kelpDisambiguateTimer); kelpDisambiguateTimer = nil end

end

-- ONE PARTY LINE FOR ONE HIT (v4.7.797; the maintainer, 2026-12-21: "For everything we should try and send to party once. So we hit
-- with Asthma/Paralysis so it should be Titonus: paralysis and asthma"). A slice and its shield smash printed in the same millisecond and
-- each trigger sent its own `pt` line. Every trigger that calls an affliction now hands it over here:
--   ataxia_partyAffs(who, "asthma")  ataxia_partyAffs(who, "weariness lethargy")  ataxia_partyAffs(who, "paralysis 3 wristfractures")
-- and all that comes for one person within PARTY_GATHER seconds of the first goes out as one line. Venom names become their affliction,
-- a word that two triggers give is said once, paralysis is said first and the rest keeps the order of the hit.
-- The words are joined with spaces and one "and" before the last: trigger 426 of an older LEVI reads that shape up to four words
-- (it leaves the "and" out), and a comma would stop it. The caller asks ataxia_partyCallAllowed first, as for every `pt`.
local PARTY_GATHER = 0.1
local PARTY_SKIP = { ["unknown"] = true, ["none"] = true, ["nil"] = true, ["and"] = true }

local function partyItems(words)
	local items, held = {}, nil
	for word in tostring(words):lower():gmatch("%S+") do
		if word:match("^%d+$") then
			held = word -- "3 wristfractures" is one item
		elseif word == "stripped" and #items > 0 then
			items[#items] = items[#items] .. " stripped" -- "deafness stripped" is one item
			held = nil
		elseif not PARTY_SKIP[word] then
			-- One way (ataxia/001): venom_to_aff also turns an affliction back into its venom, "asthma" -> "kalmia".
			local aff = ataxia_venomToAff and ataxia_venomToAff(word) or word
			-- Only to a name the readers know (426: ataxia_isCalledAff): "delphinium" is read, "sleep" is not.
			if aff ~= word and ataxia_isCalledAff and not ataxia_isCalledAff(aff) then aff = word end
			items[#items + 1] = (held and held .. " " or "") .. aff
			held = nil
		end
	end
	return items
end

function ataxia_partyAffsText(items)
	local list = {}
	for _, a in ipairs(items) do
		if a:match("^paralysis") then table.insert(list, 1, a) else list[#list + 1] = a end
	end
	if #list < 2 then return list[1] or "" end
	return table.concat(list, " ", 1, #list - 1) .. " and " .. list[#list]
end

function ataxia_partyAffs(who, words)
	if type(who) ~= "string" and type(who) ~= "number" then return false end
	if words == nil or who == "" then return false end
	local items = partyItems(words)
	if #items == 0 then return false end
	ataxiaTemp = ataxiaTemp or {}
	local calls = ataxiaTemp.partyCalls or {}
	ataxiaTemp.partyCalls = calls
	local key, now = tostring(who):lower(), (getEpoch and getEpoch()) or 0
	local c = calls[key]
	if c and now - c.at > 2 then c = nil end -- its timer was lost (a reload)
	local fresh = c == nil
	if fresh then
		c = { who = tostring(who), at = now, items = {}, said = {} }
		calls[key] = c
	end
	for _, a in ipairs(items) do
		if not c.said[a] then c.said[a] = true; c.items[#c.items + 1] = a end
	end
	if not fresh then return true end
	local function out()
		if ataxiaTemp.partyCalls and ataxiaTemp.partyCalls[key] == c then ataxiaTemp.partyCalls[key] = nil else return end
		-- In aeon every command takes the place of the one before it: no call then.
		if ataxia and ataxia.afflictions and ataxia.afflictions.aeon then return end
		if #c.items == 0 then return end -- the game took them all back (ataxia_partyAffsDrop)
		send("pt " .. c.who .. ": " .. ataxia_partyAffsText(c.items))
	end
	if tempTimer then tempTimer(PARTY_GATHER, out) else out() end
	return true
end

-- The game took one word back while the call waits: he drove it off (ataxia_drivenOff, ataxia/017).
function ataxia_partyAffsDrop(who, word)
	local c = ataxiaTemp and ataxiaTemp.partyCalls and ataxiaTemp.partyCalls[tostring(who):lower()]
	if not c or not c.said[word] then return false end
	c.said[word] = nil
	for i = #c.items, 1, -1 do if c.items[i] == word then table.remove(c.items, i) end end
	return true
end

-- SLEIZAK hit our target: "delivers nausea. If they are already afflicted with nausea, delivers voyria instead" (AB RUNELORE SLEIZAK,
-- 2026-12-21). Two lines can say it, triggers 194 and double_slash/012: within SLEIZAK_ONE_HIT s they are one hit, or the nausea of the
-- first would make the second a voyria that nobody gave.
local SLEIZAK_ONE_HIT = 0.5
function ataxia_sleizakHit()
	ataxiaTemp = ataxiaTemp or {}
	local now, at = getEpoch(), tonumber(ataxiaTemp.sleizakHitAt)
	if at and now - at >= 0 and now - at < SLEIZAK_ONE_HIT then return false end
	ataxiaTemp.sleizakHitAt = now
	local gave = tAffs.nausea and "voyria" or "nausea"
	tarAffed(gave)
	if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, gave) end
	return true
end

-- We killed them (trigger 401): what the last hit gave is no news.
function ataxia_partyAffsForget(who)
	if ataxiaTemp and ataxiaTemp.partyCalls then ataxiaTemp.partyCalls[tostring(who):lower()] = nil end
end
