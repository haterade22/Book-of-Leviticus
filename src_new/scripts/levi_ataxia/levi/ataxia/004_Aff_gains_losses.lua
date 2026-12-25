--[[mudlet
type: script
name: Aff gains/losses
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Curing Stuff
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- unnamed > For Levi > Levi_062424 > leviticus > LeviAtaxia > Ataxia-DownloadThis > Ataxia > System-related > Curing Stuff > Aff gains/losses

-- Darkshade Duration Tracker
-- Auto-prioritizes darkshade cure after threshold seconds to prevent prolonged sunlight damage.
-- `threshold` is a user override only (unset: ataxia_darkshadeThreshold, the darkshade clock). Until 2026-12-17 this
-- line wrote threshold = 17 into every profile, and the save kept it, so the computed threshold never ran (gotAff
-- clears that 17 once). The sunlight tick count (ataxia_darkshadeTick) is at the end of this file; its state, the
-- timer and the latch are on ataxiaTemp.
ataxia.darkshadeTracker = ataxia.darkshadeTracker or {}

function confirmedUnknownAff()
	if line:match("You feel your allergy to the sun going into temporary remission.")
		or line:match("Your insomnia has cleared up.")
		or line:match("Your insulating unguent dissolves as it ameliorates the extreme cold.")
		or line:match("You gasp as your fine-tuned reflexes disappear into a haze of confusion.") 
		or line:match("Your hearing is suddenly restored.") then
	else
		if ataxia.afflictions.unknown == nil then ataxia.afflictions.unknown = 0 end
		ataxia.afflictions.unknown = ataxia.afflictions.unknown + 1
		if ataxiaBasher and ataxiaBasher.enabled and ataxia.afflictions.unknown >= 2 then
			-- `add`, never `addclear` (v4.7.448, from a death): addclear EMPTIES the free queue,
			-- and the swarm's escape waits there (`queue addclear free lvmove`, v4.7.515). A second
			-- hidden affliction 0.4s after a low-HP escape deleted the leap, and the next web held us.
			-- NOTHING SPENDS THE EQUILIBRIUM WHILE AN ESCAPE WAITS (mnemosyne/009 ataxia_escapeOwnsEq): the
			-- rule of 2026-11-30 missed this sender. The vampire death (kb/raw/live/vampire_death_2026-12-03.txt, 10:21:14): DYING FAST,
			-- this DIAGNOSE landed at .098 (0.52 s OURS), and the game refused the escape at .214 ("must regain
			-- equilibrium"). The count stays, so the round's own DIAGNOSE (basher/001) asks when we are out.
			-- The basher's one rule (ataxiaBasher_diagnoseAsk, basher/001, 2026-12-04): the queue rule
			-- (ataxiaBasher_queueOwnedWhy: the escape check first, then the prone-shield hold, a live stand and the
			-- queue holds), one DIAGNOSE per ataxiaBasher_DIAG_GAP s, and only when the answer can change a decision.
			-- The round shares the gap, and holds for this DIAGNOSE's answer too. Without basher/001, the escape
			-- check alone.
			local why, held
			if ataxiaBasher_diagnoseAsk then
				why, held = ataxiaBasher_diagnoseAsk("free")
			else
				local ok, owns, ownWhy
				if ataxia_escapeOwnsEq then ok, owns, ownWhy = pcall(ataxia_escapeOwnsEq) end
				if ok and owns then held = "the escape owns the equilibrium: " .. tostring(ownWhy) else why = "no basher rule loaded" end
			end
			if not why then
				if ataxia_decision then ataxia_decision("diagnose", "hold", tostring(held)) end
				return
			end
			send("queue add free diagnose", false)
			if ataxiaBasher_diagnoseSent then ataxiaBasher_diagnoseSent() end
			-- Recorded (2026-12-04): until now only its holds were, so its sends could not be counted.
			if ataxia_decision then
				ataxia_decision("diagnose", "sent queue add free diagnose", ataxia.afflictions.unknown .. " hidden afflictions: " .. tostring(why))
			end
		end
	end
end

-- RECKLESSNESS FIRST WHILE BASHING (2026-11-20, manifested nightmare death). Reckless, the game shows
-- full health and mana in the prompt AND in GMCP Char.Vitals, and prints no `Health lost:` lines, so
-- the basher and the swarm decide on numbers that are not real (15696/100% read while ~2743/17% was
-- true). The bash set cured pacifism (prio 3) before recklessness (prio 6), and the truth came out
-- only when FITNESS cured it -- at 17%, too late to leave. `curing prioaff` is a one-shot server
-- reordering that writes no stored priority, so the bash set itself is unchanged. Throttled: the
-- predict branch runs on every unknown affliction while the vitals read full.
RECKLESS_PRIO_GAP = RECKLESS_PRIO_GAP or 4
function ataxia_prioRecklessness(why)
	if not (ataxiaBasher and ataxiaBasher.enabled) then return false, "the basher is off" end
	-- A PERMANENT recklessness (2026-12-04: the Bravado affix, "You are perpetually reckless ...") cannot
	-- be cured, so putting it first only delays the cures that can land. Our health is then read from the
	-- estimate (basher/018) instead.
	local perm = ataxia_permanentAff and ataxia_permanentAff("recklessness")
	if perm then return false, "recklessness is permanent this ripple (" .. tostring(perm) .. ")" end
	ataxiaTemp = ataxiaTemp or {}
	local nowT = getEpoch()
	local last = tonumber(ataxiaTemp.recklessPrioAt)
	if last and (nowT - last) >= 0 and (nowT - last) < RECKLESS_PRIO_GAP then
		return false, "sent " .. string.format("%.1f", nowT - last) .. "s ago"
	end
	-- Through the one door, yielding to paralysis (audit 2026-12-16, finding 6: the bare send held the slot in the
	-- 2026-12-11 09:51 death, and before the Bravado line in 5 of 5 Bravado ripples). Eaten cures yield; a permanent
	-- recklessness is refused above.
	-- A yield is deferred (sent when paralysis is cured), so the throttle is stamped only when something went out.
	local sent, how = true, nil
	if ataxia_prioAff then sent, how = ataxia_prioAff("recklessness", true, nil, { defer = true }) else send("curing prioaff recklessness") end
	if how == "deferred" then return false, "paralysis first: the order waits for the cure" end
	ataxiaTemp.recklessPrioAt = nowT
	return true, why
end

-- TRUTHSEEKER (Mnemosyne boon, uncommon, v4.7.257): "The God of Darkness allows your eyes to
-- perceive the truth of all hidden afflictions that may befall you."
--
-- User: "When we have this boon, the ? in our prompt isnt true." Exactly right -- there are no
-- hidden afflictions to count while it is held, so every `?` is a phantom.
--
-- The cosmetic half is the least of it. `ataxia.afflictions.unknown` is a COUNTER that only
-- ever goes up here, and it is read as a real affliction by `S._afflicted()` (mnemosyne/009):
--
--     if k == "unknown" then if type(v) == "number" and v > 0 then return true end
--
-- So a phantom count makes us permanently "afflicted" -- `S._reenterReady()` can never pass and
-- every recovery hover burns its full 60s cap. The screenshot shows roughly twenty of them
-- accumulated, which is that gate wedged shut for the rest of the run. Same shape as the
-- manaleech bug (v4.7.252), and worse, because nothing ever decrements this. (Since 2026-12-16 a cure's gmcp
-- Remove and the DIAGNOSE answer lower it: 022_Hidden_Afflictions.)
--
-- It also spams `diagnose` -- the `>= 2` branch below fires a queued diagnose to resolve
-- afflictions that were never hidden in the first place.
--
-- Refused at the SOURCE rather than filtered at each reader: the boon means the input is
-- wrong, so nothing downstream should have to know about it.
local RECKLESS_PREDICT_GAP = 3 -- seconds between two sends of the predict (v4.7.766)
-- We are reckless and the game did not say so: tell the server's curing, and stamp it (basher/018 reads the stamp as hidden health).
-- AT MOST ONE PREDICT IN RECKLESS_PREDICT_GAP s (v4.7.766). The wade record of 2026-12-19 (OURS, part 3): 64 sends,
-- up to 8 in one second in the round we died, and 18 times the game's "There is no need to predict that affliction
-- - you know you have it already." Each hidden-affliction line called this; one send covers the burst. The stamp
-- and the priority still run on every line.
function ataxia_predictReckless(why)
	ataxiaTemp = ataxiaTemp or {}
	local now = getEpoch()
	local last = tonumber(ataxiaTemp.recklessPredictSentAt)
	if not last or now - last >= RECKLESS_PREDICT_GAP or now < last then
		send("curing predict recklessness")
		ataxiaTemp.recklessPredictSentAt = now
	end
	ataxiaTemp.recklessPredictedAt = now
	ataxia_prioRecklessness(why)
	if ataxia.mnemosyne and ataxia.mnemosyne._waitSipSoon then ataxia.mnemosyne._waitSipSoon() end -- the server sips nothing at a full reading (030)
end
function gotUnknownAff()
	if ataxiaBasher_towerBoon(mnemTruthseeker) then
		-- Also drop anything banked before the boon was latched (claimed mid-run, or re-latched
		-- from the BOONS list after a reload), so the prompt clears rather than keeping its
		-- phantoms until the next full cure.
		ataxia.afflictions.unknown = nil
		return
	end
	-- UNDER BRAVADO THE VITALS ALWAYS READ FULL (2026-12-04 review): the affix keeps us reckless for the
	-- whole ripple, so full vitals say nothing about this affliction, and reading each one as recklessness
	-- left every hidden affliction uncounted. Count it as the branch below does.
	local bravado = ataxiaBasher_bravado and ataxiaBasher_bravado()
	if not bravado and ataxia.vitals.hp == ataxia.vitals.maxhp and ataxia.vitals.mp == ataxia.vitals.maxmp then
		-- No flag comes for a predicted one, so it is stamped here, on the game's hidden-affliction line (trigger 715) that called us.
		ataxia_predictReckless("predicted from full vitals")
	elseif not ataxiaTemp.lokiCheck then
		tempLineTrigger(1, 1, [[confirmedUnknownAff()]])
	end
end

function affed(what)
	local v = ataxia.afflictions[what:lower()]
	-- 0 IS TRUTHY IN LUA. Every stacking affliction sits at 0 once cured (lostAff zeroes
	-- rather than nils, so the prompt's numeric renderer and checkDamnationThreat's
	-- `or 0` both keep working), and setafflictionstackslevi plants sixteen zeroes on
	-- reset -- so a bare truthiness test reported a burn we had just put out.
	if v == nil or v == false then return false end
	if type(v) == "number" then return v > 0 end
	return true
end

-- Stacking afflictions arrive from GMCP as "<base> (<count>)": `burning (1)`, `burning (2)`, `crackedribs (1)`,
-- `unweavingmind (1)`, also at one stack (our fight logs record the raw name: 21 gains and 21 losses in kb/raw/logs/ours/;
-- a change is Remove "burning (1)" and then Add "burning (2)", 2026-12-02_105932_Aegoth.log, rows 3568 and 3806).
-- CURING PRIORITY and our own tables write the other form, `burning5`.
-- ONE owner for the list -- 015_Set_Affliction_Stacks_to_Zero.lua resets the same names
-- and test_combat_tables.lua pins them, so a third copy is a drift waiting to happen.
-- Deliberately a file-local behind an accessor rather than a field on ataxiaTables: that
-- namespace is assigned wholesale in places, and a list that can be silently emptied by an
-- unrelated `ataxiaTables = {...}` would turn the reset below into a quiet no-op.
local STACK_AFFS = {
  "horror", "pyre", "unweavingspirit", "unweavingmind", "unweavingbody",
  "temperedsanguine", "temperedcholeric", "temperedmelancholic", "temperedphlegmatic",
  "pressure", "crackedribs", "torntendons", "skullfractures", "wristfractures",
  "burning", "crescendo",
  "kkractlebrand", -- the Fire Lord's brand: its level comes "through gmcp like other stackable afflictions" (classlead #183, live)
}

-- Returns a COPY. The point of a single owner is that nobody else can change it, and
-- handing out the live table would let any caller empty the list that drives
-- setafflictionstackslevi.
function ataxia_stackAffs()
	local out = {}
	for i, v in ipairs(STACK_AFFS) do out[i] = v end
	return out
end

-- The afflictions that can change a Damnation verdict: both kill routes plus the broken
-- head they share. Kept beside the stack list because the burn route IS a stack level.
DAMNATION_AFFS = {
  pyre = true, burning = true, guilt = true, spiritburn = true,
  damagedhead = true, brokenhead = true, mangledhead = true,
}

-- Returns base, count -- or nil when the name is not a stacking affliction.
-- A bare name decodes to count 1.
--
-- The first test was the SECOND-TO-LAST character: right for `burning (3)`. v4.7.276 replaced it with a pattern for
-- `burning3`, a form that only our own tests ever sent, so from then until v4.7.562 gotAff stored a BOOLEAN under the key
-- "burning (3)". What was dead all that time:
--   * the prompt burn counter -- numericAffDisplay (005) keys on the BARE name;
--   * checkDamnationThreat read `ataxia.afflictions.burning or 0` as permanently 0, i.e.
--     the Paladin kill-condition alarm was blind at the source;
--   * every class rule on a count: crescendo, pressure, the humours, the unweavings, horror, INCINERATE;
--   * S._afflicted (mnemosyne/009) counts `v == true` and parkedAff cannot excuse a
--     suffixed key, so one such key held the recovery hover to its full 60s cap
--     for the rest of a fire ripple -- the manaleech bug a third time.
--
-- Matching the base by EQUALITY rather than the old `aff:find(x)` substring scan also
-- removes an ordering hazard: that loop kept the LAST match, so any future affliction
-- whose name merely CONTAINED a stack name would have been decoded as one.
function ataxia_stackAff(aff)
	if type(aff) ~= "string" then return nil end
	local base, digits = aff:lower():match("^(%a+)%s*%(?(%d*)%)?$")
	if not base then return nil end
	for _, x in ipairs(STACK_AFFS) do
		if base == x then return base, tonumber(digits) or 1 end
	end
	return nil
end

-- `zero` is retained for the tests and for any caller that wants the reset shape, but
-- lostAff deliberately does NOT use it: the removal rule there is conditional (zero only
-- when the removed count is the one still held), which a boolean flag cannot express.
function setStackAff(aff, zero)
	local base, count = ataxia_stackAff(aff)
	-- An unrecognised name used to fall through with tow = "" and write
	-- ataxia.afflictions[""] -- a key rTabSize counts, so the prompt's affliction bracket
	-- printed forever off a name we did not even model.
	if not base then return end
	ataxia.afflictions[base] = zero and 0 or count
end

function afflictionList()
	local affs = gmcp.Char.Afflictions.List
  local ignore = {"blindness", "deafness", "insomnia","deathsickness",}
 
	
 
	ataxia.afflictions = {}
	-- The answer to a DIAGNOSE is this full list: it ends the round's wait for it (basher/001).
	if ataxiaBasher_diagnoseAnswered then ataxiaBasher_diagnoseAnswered() end
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.aeonGiven = nil

	-- The herb-stack counters are DERIVED from ataxia.afflictions, and Stack_My_Affs only
	-- ever steps them by one. This handler is the single place the affliction table is
	-- rebuilt from scratch, so without a matching reset every cure that follows decrements a
	-- count whose gain was never recorded and the numbers walk away from reality. Latent
	-- until v4.7.274 -- lostAff used to hand Stack_My_Affs the gmcp TABLE, which matched
	-- nothing, so the decrement path had never run.
	if Algedonic and Algedonic.mystack then
		for herb in pairs(Algedonic.mystack) do Algedonic.mystack[herb] = 0 end
	end

	ataxia.affCures = ataxia.affCures or {} -- reference: server's cure command per affliction (Char.Afflictions.cure)
	for _, affl in pairs(affs) do
		local aff = affl.name
		if affl.cure then ataxia.affCures[aff:lower()] = affl.cure end
		if not table.contains(ignore, aff:lower()) then
			local base = ataxia_stackAff(aff)
			if base then
				setStackAff(aff)
			else
				base = aff:lower()
				ataxia.afflictions[base] = true
				if base == "aeon" then ataxiaTemp.aeonGiven = true end
				raiseEvent("aff gained", base)
			end
			-- Counted ONCE per affliction, not once per stack: the herb counters measure how
			-- many afflictions contend for a cure balance, and a five-stack burn is still one.
			if Algedonic and Algedonic.Stack_My_Affs then Algedonic.Stack_My_Affs(true, base) end
		end
  Algedonic.AffCount = Algedonic.Count_My_Affs() 
	end
	-- A lost link with guilt on us: it ended with no Remove, and FOCUS stayed off, with no word, until the next guilt was cured.
	if ataxia.settings and ataxia.settings.focusOffForGuilt and not ataxia.afflictions.guilt then
		ataxia.settings.focusOffForGuilt = nil
		send("curing focus on")
	end
	-- The whole list without corruption (a lost link, a DIAGNOSE): no Remove came for it, and our clotat 9999 still stands.
	-- Also the first list after a restart (basher/018 has the number in a file).
	if ataxia_clotListed then pcall(ataxia_clotListed, ataxia.afflictions.corruption) end
  
  -- Attack dispatch now handled by unified tryAttack() gate in prompt handler
  if zgui then zgui.showAffs() end
end

-- Lua's `x == ("A" or "B")` compares x with "A" only, so a blackout from the other two never armed
-- the prediction.
local IMPALE_CLASSES = { Runewarden = true, Infernal = true, Paladin = true }

-- Through the one door when it is loaded (algedonic_defense_1.0/001). With a plain send the record of the slot named the old
-- affliction until the game answered, and a release of that one (`curing prioaff none`) could take away the order for aeon.
-- The seconds of darkshade after which we prioritise its cure, when the user set none: DARKSHADE_MARGIN s before the
-- kill or DARKSHADE_PARA_MARGIN s before the paralysing 7th tick, whichever is sooner, of the darkshade clock (ataxia/023:
-- 11 s with a lightwall, 39 s by day; indoors with no wall the daylight value, since we can walk out). `srroutes darkshade
-- <s>` (serpent.config.darkshadeKill) moves the kill. cond: the room (nil: now). Not below 5 s. The ticks: end of file.
local DARKSHADE_MARGIN, DARKSHADE_PARA_MARGIN = 9, 3
function ataxia_darkshadeThreshold(cond)
  local kill, para
  if ataxia_darkshadeClock then kill, para = ataxia_darkshadeClock(cond) end
  -- Indoors with no wall the clock gives no kill: the daylight clock, since we can walk out.
  if ataxia_darkshadeClock and not kill then kill, para = ataxia_darkshadeClock({ outdoors = true }) end
  local cfg = serpent and serpent.config and tonumber(serpent.config.darkshadeKill)
  if cfg and cfg > 0 then kill = cfg end
  if not kill then return 17 end -- no clock loaded (a broken install): the threshold of every release before it
  local t = kill - DARKSHADE_MARGIN
  if para and para - DARKSHADE_PARA_MARGIN < t then t = para - DARKSHADE_PARA_MARGIN end
  return math.max(5, t)
end

local function prioNow(aff)
	if ataxia_prioAff then ataxia_prioAff(aff) else send("curing prioaff " .. aff) end
end

-- A SIT OF OUR OWN (issue #182). To sit is "prone" in GMCP as a knockdown is, and the smoke for rebounding then broke off a
-- Shaman's communion (shaman.commune: `sit`, then `commune`). So a SIT that we sent, typed or from a script, marks the next
-- prone as ours. One prone takes the mark, and it dies after SIT_MARK_SECS: a knockdown in a fight smokes as before. No mark
-- from a queued SIT (the game runs it at an unknown time), nor while we are prone (it brings no new prone).
-- A KNEEL of ours asks for a stand in the next round (ataxiaTemp.mustStand, ataxia/003). We do not know if GMCP says prone then
-- (live check 812). A wrong guess costs one refused `stand`, whose line ends the mark; the other way a round waits for ever.
local SIT_MARK_SECS = 1 -- ASSUMED: the game answers a SIT in well under a second
function ataxia_sitSent(cmd)
	if type(cmd) ~= "string" then return end
	ataxiaTemp = ataxiaTemp or {}
	local down = ataxia.afflictions and ataxia.afflictions.prone
	local low, sep = cmd:lower(), ataxia.settings and ataxia.settings.separator
	if type(sep) == "string" and sep ~= "" and sep ~= ";" then low = low:gsub((sep:lower():gsub("%p", "%%%0")), ";") end
	for piece in low:gmatch("[^;]+") do
		local word = piece:match("^%s*(%a+)")
		if word == "queue" then return end -- the rest of the line goes into the queue with it
		if word == "sit" then if not down then ataxiaTemp.satAt = getEpoch() end elseif word == "stand" then ataxiaTemp.satAt = nil end
		if word == "kneel" then ataxiaTemp.mustStand = true end
	end
end

local function satDownOurselves()
	local at = ataxiaTemp.satAt
	ataxiaTemp.satAt = nil
	return type(at) == "number" and getEpoch() - at <= SIT_MARK_SECS
end

function gotAff()
	local ignore = {"blindness", "deafness", "insomnia"}
	local aff = gmcp.Char.Afflictions.Add.name
	if gmcp.Char.Afflictions.Add.cure then
		ataxia.affCures = ataxia.affCures or {}
		ataxia.affCures[aff:lower()] = gmcp.Char.Afflictions.Add.cure
	end
	if not table.contains(ignore, aff) then
  	if ataxia_stackAff(aff) then
			setStackAff(aff)
		else
			ataxia.afflictions[aff:lower()] = true
      local parAff = "incoming_"..aff
      ataxia.afflictions[parAff] = nil
		end
	end
	-- The affliction itself, not the room that slows us: both put `ataxia.afflictions.aeon` up (Algedonic.aeonUp).
	ataxiaTemp = ataxiaTemp or {}
	if aff:lower() == "aeon" then ataxiaTemp.aeonGiven = true end
	ataxiaTemp.gainedAt = ataxiaTemp.gainedAt or {}
	ataxiaTemp.gainedAt[ataxia_stackAff(aff) or aff:lower()] = getEpoch() -- ataxia_onPrioSlot asks this

	if aff == "guilt" then
		send("curing focus off")
		ataxia.settings.focusOffForGuilt = true -- saved: the server keeps the setting over a restart of ours (afflictionList)
	elseif aff == "amnesia" then
		send("touch friends")
  elseif aff == "paralysis" then
    -- ENDURE only orders bloodroot to cure paralysis first (ABADMIN 3111); the bash set already has paralysis at 2
    -- (ataxia/008), and the game queues ENDURE on balance (178 sends in four wades, v4.7.708).
    if ataxia_endureSkip and ataxia_endureSkip() then
      if ataxia_pveNote then ataxia_pveNote("endure", ataxia_endureSkip(), "curing") end
    else
      send("endure")
    end
  elseif aff == "prone" then
    -- The basher's stand. Until v4.7.708 this sat in a second `prone` branch below, which ran only under aeon:
    -- this branch caught every other prone first. Not while paralysed or on a bad leg (tier-1 review of v4.7.706):
    -- the game refuses it ("Both of your legs must be free and unhindered to do that."), and the escape's leg watcher
    -- (trigger 345 -> mnemosyne/009 onEscapeLegRefusal) would read that refusal as a refused leap.
    -- The leg test is the shield's own (basher/001 ataxiaBasher_proneNoShield; one function, one script).
    local par = ataxia.afflictions.paralysis
    local paralysed = par ~= nil and par ~= false and par ~= 0
    local legOut = ataxiaBasher_proneNoShield and ataxiaBasher_proneNoShield() ~= nil
    if ataxiaBasher.enabled and not paralysed and not legOut then
      send("queue prepend eqbal stand")
    end
    -- Smoke for rebounding (SSC does not raise it), in PvP only (v4.7.708). Rebounding lasts "until ... you act
    -- aggressively" (HELP 13.7.1): in four wades it lived a median 3.1 s, no denizen's blow rebounded, and 263
    -- drags spent 33 pipe refills (the waste audit of 2026-12-16, row 1).
    local satDown = satDownOurselves() -- first: each prone uses the mark up, under aeon too
    if ataxia.afflictions.aeon then
      -- no smoke under aeon, as before
    elseif satDown then
      -- we sat down (a Shaman's communion, a typed SIT): no smoke (issue #182)
    elseif ataxia_pveMode and ataxia_pveMode() then
      if ataxia_pveNote then
        ataxia_pveNote("malachite", "PvE (" .. select(2, ataxia_pveMode()) .. "): rebounding falls at our next swing (HELP 13.7.1)")
      end
    else
      send("smoke malachite")
    end
    if not ataxia.afflictions.aeon then
  ---AUTO TUMBLER
  --If we have the below afflictions then tumble
  -- random_direction is nil in a room that shows no exits (getdirectionn, defence/001): then no tumble at the three sites. Until
  -- 2026-12-18 the nil was an error that stopped the rest of this function.
    if ataxia.afflictions.damagedrightleg and ataxia.afflictions.damagedleftleg and ataxia_facingClass() ~= "Blademaster" then
    getdirectionn()
    if random_direction and not (ataxia_leaving and ataxia_leaving()) then send("tumble " ..random_direction) end
    -- No tumble against a Blademaster. Until v4.7.562 this ran `hh` here, which flips the SAVED sip order: each
    -- second knockdown on two damaged legs left us sipping mana first.
    elseif ataxia.afflictions.brokenrightarm and ataxia.afflictions.brokenleftarm then
    local cls = ataxia_facingClass()
    if cls == "Infernal" or cls == "Apostate" then
      send("restore")
    end
    end
    end
  --Sentinel Restore to Prevent Rift Lock
  --elseif aff == "brokenrightarm" or aff == "brokenleftarm" and ataxia.afflictions.prone and ataxiaNDB_getClass(target) == "Sentinel" then
    --send("restore")
  -- Sentinel Touch Shield to Prevent Rift Lock
  
  
  --Druid Nonsense
  -- The two arm (and, below, leg) tests are bracketed: unbracketed, `and` bound tighter than
  -- `or`, so ANY damaged right arm or leg, against any class or denizen, ran these branches
  -- (v4.7.451). The arm branch is gone (v4.7.560): it sent `cq all;goto 11090` to leave the vines, and since
  -- 2026-10-23 EMBRACE needs no vines (classlead #324). It also never ran: `goto` is an alias of the mapper and
  -- send() does not run aliases, so all that it did was clear our queue. The limb count is in Algedonic.AntiDruid.
  elseif aff == "entangled" and ataxia_facingClass() == "Druid" then
    getdirectionn()
    send("apply mass to arms")
    send("curing queue insert 1 restoration to legs")
    ataxia_boxEcho("WE ARE PREAPPLYING", "yellow")
    if random_direction and not (ataxia_leaving and ataxia_leaving()) then send("tumble " ..random_direction) end
   elseif (aff == "damagedrightleg" or aff == "damagedleftleg") and ataxia.afflictions.prone and ataxia_facingClass() == "Druid" then
    getdirectionn()
    if random_direction and not (ataxia_leaving and ataxia_leaving()) then send("tumble " ..random_direction) end
    
  -- This is to prepare for DISEMBOWEL from /BM
  -- (A timer here once inserted "restoration to legs" 2 s later. Its text never compiled, so it never ran, and the
  -- pre-restore of levi_scripts/defence/001_Pre_Apply.lua holds on internalbleeding on purpose. Deleted 2026-12-03.)
	elseif aff == "internalbleeding" then
    ataxia_boxEcho("PREPARE THINE ANUS FOR ENTRY", "a_darkred")
  -- Handle Blackout
	elseif aff == "blackout" then
  
		-- v4.7.333: under Rimewrought the tree tattoo is inert, so a blackout touch is a wasted
		-- command; fall through to whatever else the chain offers.
		-- v4.7.495: so is a touch when the only other afflictions are a boon's permanent ones
		-- (Sprightly's clumsiness: "...leaving you unchanged." three times, 2026-11-13).
		if ataxiaBasher.enabled and ataxiaBasher.treeblackout and not (ataxiaBasher_tattoosDead and ataxiaBasher_tattoosDead())
			and not (ataxia_treeOnlyPermanent and ataxia_treeOnlyPermanent()) then
			local _ = (ataxia_sendTattoo or send)("touch tree")
		elseif IMPALE_CLASSES[ataxia_facingClass() or ""] then
			tempTimer(2.5, [[send("curing predict impaled",false)]])
		end
	elseif aff == "corruption" then
		if ataxia_clotHold then pcall(ataxia_clotHold) end -- basher/018: keeps the player's own number for the end of it
		ataxia_boxEcho("CORRUPTION ON US - MANUAL CLOT", "a_darkred")
	elseif (aff == "entangled" or aff == "webbed") then
    if (gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class or ""):find("Dragon") then
      -- DRAGONFLEX (AB 1534: self, 2.00s balance) snaps through bindings -- one
      -- action instead of repeated writhes. Prepend so it fires the instant balance
      -- allows (the prone -> stand idiom); SSC writhing still backstops it.
      send("queue prepend eqbal dragonflex", false)
    elseif ataxia_isClass("bard") then
		  send("queue addclear class recite haidar",false)
    elseif ataxia_isClass("pariah") then
      send("accursed reconstitute", false)
    end
  -- Handle Retardation or Aeon
  elseif aff == "aeon" and ataxia.afflictions.asthma then
    prioNow("asthma")
    retardationOn()
  elseif aff == "aeon" then -- also in a room that slows us already: no order went out there until v4.7.562
    prioNow("aeon")
    retardationOn()
  -- Asthma gained while aeon active - prioritize asthma so we can smoke elm
  elseif aff == "asthma" and ataxia.afflictions.aeon then
    prioNow("asthma")
  elseif aff == "impatience" and ataxia_facingClass() == "Serpent" then
    myaeon = true
  -- Darkshade duration tracking - auto-prioritize after threshold
  elseif aff == "darkshade" then
    -- `ataxia.darkshadeTracker` was NEVER created anywhere in the package (v4.7.194) -- the
    -- only definitions were the two unit-test fixtures, which hand-build it. So on a real
    -- profile this indexed a nil field and THREW, and because an error aborts the handler,
    -- `ataxia_lockBreak()` and `raiseEvent("aff gained", aff)` at the bottom of affsAdd
    -- never ran for darkshade either. Against a Serpent that is the affliction whose held time
    -- IS the kill route.
    ataxia.darkshadeTracker = ataxia.darkshadeTracker or {}
    -- ONE-SHOT MIGRATION (2026-12-17; .claude/AGENTS.md, "Changing a config DEFAULT needs a one-shot migration"): the
    -- tracker's init wrote threshold = 17 into every profile and the save brought it back, so this branch always waited
    -- 17 s. A stored 17 is that old default: cleared once, behind a saved marker, here where it is read (never at load).
    local tr = ataxia.darkshadeTracker
    if not tr.clockMigrated then tr.clockMigrated = true; if tonumber(tr.threshold) == 17 then tr.threshold = nil end end
    local threshold = tonumber(tr.threshold) or ataxia_darkshadeThreshold()   -- unset: the darkshade clock of this room

    -- The timer id, the tick count and the one-shot latch are TRANSIENT and must not live under `ataxia`,
    -- which is serialized wholesale and deepMerged back with `dst[k] = v` -- a saved
    -- `prioritized = true` would come back true with no timer alive to ever reset it, and
    -- a saved `timerId` would be a stale integer that `killTimer` might aim at somebody
    -- else's timer. Only `threshold` (user config) and the marker belong on the saved namespace.
    ataxiaTemp = ataxiaTemp or {}
    if ataxiaTemp.darkshadeTimer then killTimer(ataxiaTemp.darkshadeTimer) end
    ataxiaTemp.darkshadePrioritized, ataxiaTemp.darkshadeTicks = nil, 0

    -- Start timer to auto-prioritize after threshold: the backstop of the sunlight ticks (ataxia_darkshadeTick, the
    -- end of this file). While bashing the order yields to paralysis and waits for its cure (ataxia_prioAffChosen); the
    -- latch is set only when it went out, so a deferred one is still ours to send. In PvP the old bare send (deliberate).
    --
    --
    --
    --
    --
    ataxiaTemp.darkshadeTimer = tempTimer(threshold, function()
        ataxiaTemp.darkshadeTimer = nil
        if ataxia.afflictions.darkshade then ataxia_darkshadePrioritise(threshold .. " s held") end
    end)
  elseif aff == "shivering" or aff == "frozen" then
    ataxia_tryVultureTalon()
  elseif aff == "recklessness" then
    ataxia_prioRecklessness("gained") -- 2026-11-20: it hides our health; cure it first (see above)
	end
  --Are we close to being locked where we need to hit our active ability?
	ataxia_lockBreak()

-- Downstream consumers key on the BARE name. ApplySwaps tests `aff == "burning"` and
-- Stack_My_Affs looks the name up in the herb tables (002_Wide_Groups lists bare names
-- only), so every one of them was dead for stacking affs while we passed the raw name.
local base = ataxia_stackAff(aff) or aff:lower()

-- DAMNATION lives on the SELF path, and until v4.7.276 nothing put it there. Both the alarm
-- (checkDamnationThreat) and the Paladin auto-detect hung off pali_addPyre/pali_addBurns,
-- whose only reachable caller was tarAffed -- the TARGET path, driven by our own attack
-- lines. So taking a burn or a pyre OURSELVES armed neither, and the "SHIELD NOW OR DIE"
-- box could not fire however correct the burn level was.
if base == "pyre" then
  -- Only a Paladin can apply pyre (PERFORM PYRE), so this is a reliable class tell -- and
  -- the one that still works when the target is not in NDB.
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.fightingPaladinAt = getEpoch() -- a time, not a switch: nothing ever turned the switch off (v4.7.562)
end
if DAMNATION_AFFS[base] and checkDamnationThreat then checkDamnationThreat() end

-- The herb stacks (kelp, goldenseal, ...) first: every handler below reads them. They were counted last until v4.7.560,
-- so on the event that made a stack of two, the handler still read one.
Algedonic.Stack_My_Affs(true, base)
	raiseEvent("aff gained", base)
  if zgui then zgui.showAffs() end

-- Generic swaps first (persistent prio changes), then class-specific (one-shot prioaff)
Algedonic.ApplySwaps(base)
Algedonic.Prioritize()
-- One hit can give asthma and then paralysis, one event each: the handler answered the asthma before
-- it could see the paralysis. Paralysis takes the prioaff back here (v4.7.559, 001_Anti_Priorities).
if ataxia_paralysisFirst then ataxia_paralysisFirst() end
end

function lostAff()
	local ignore = {"blindness", "deafness", "insomnia"}
	local aff = gmcp.Char.Afflictions.Remove
	-- Held BEFORE this Remove changes the table: a Remove of a name we did not hold is a hidden one cured (022).
	local wasHeld = ataxia.afflictions[tostring(aff[1]):lower()]
	wasHeld = wasHeld ~= nil and wasHeld ~= false

	local base, count = ataxia_stackAff(aff[1])
	-- `table.contains(ignore, aff)` tested the gmcp TABLE against strings, so the ignore
	-- list has never matched anything here. Inert either way (the same three are ignored on
	-- the ADD side, so they are never in the table to remove) -- corrected rather than left
	-- knowingly wrong.
	if not table.contains(ignore, aff[1]) then
		if base and aff[1]:lower() ~= base then
			-- A SUFFIXED remove ends the stack only if it names the level we still hold.
			-- Achaea sends Remove(old) + Add(new) when a stack CHANGES and the order is not
			-- guaranteed, so zeroing unconditionally kills a live stack whenever the Add lands
			-- first. `== count` is correct under both orderings; `<= count` is not -- it would
			-- zero a real 3-stack on a 5 -> 3 drop. A missed Add leaves a stale value until the
			-- next full Char.Afflictions.List push, which rebuilds the table from scratch.
			if ataxia.afflictions[base] == count then ataxia.afflictions[base] = 0 end
		elseif base then
			ataxia.afflictions[base] = 0  -- a BARE remove is the full-cure signal
		else
			ataxia.afflictions[aff[1]:lower()] = nil
		end
	end
	if ataxia_hiddenRemoved then ataxia_hiddenRemoved(aff[1], wasHeld) end -- 022: lowers the hidden count

	if aff[1] == "aeon" and ataxiaTemp then ataxiaTemp.aeonGiven = nil end
	ataxiaTemp = ataxiaTemp or {}
	if aff[1]:lower() == "indifference" then ataxiaTemp.brIndiffAt = nil end -- a hidden one cured: battlerage works again (basher/001)
	ataxiaTemp.lostAt = ataxiaTemp.lostAt or {}
	ataxiaTemp.lostAt[base or aff[1]:lower()] = getEpoch() -- a mangled leg that heals to damaged (003_Kill_Alarms, legBrokeAt)
	if aff[1] == "guilt" then
		send("curing focus on")
		ataxia.settings.focusOffForGuilt = nil
  elseif aff[1] == "voyria" or aff[1] == "latency" then
    stoplatency = false
	elseif aff[1] == "blackout" then
		if not ataxia.vitals.eq then
			send("curing predict disrupted",false)
		end
		send("allies",false)
	elseif aff[1] == "corruption" then
		-- Back to the number that stood before it (basher/018). This wrote 180 until v4.7.451 and then 30, what install
		-- sends: one corruption changed the maintainer's 100 for good (kb/CONFLICTS.md, row 101).
		if ataxia_clotRestore then pcall(ataxia_clotRestore) end
		ataxia_boxEcho("CORRUPTION IS GONE - SAFE", "white")
  elseif aff[1] == "brokenrightarm" or aff[1] == "brokenleftarm" then
    preventriftlock = false
  elseif aff[1] == "paralysis" then
    if not (ataxia_endureSkip and ataxia_endureSkip()) then send("endure stop") end
  elseif aff[1] == "haemophilia" or aff[1] == "flushings" then
    stopscourge = false
  elseif aff[1] == "aeon" and ataxia.retardation then
    retardationOff()
    myaeon = false
  elseif aff[1] == "asthma" and Algedonic and Algedonic.aeonUp and Algedonic.aeonUp() and ataxia_prioSlot() ~= "aeon" then
    prioNow("aeon") -- the lungs are free again: the elm can go
  elseif aff[1] == "impatience" then
     myaeon = false
  -- impSnap removed: Serpents no longer deliver impatience via SNAP, they use Impulse instead
  -- unweavingmind/body/spirit and crescendo used to be zeroed here by name. The generic
  -- stack branch above does exactly that for all sixteen stacking affs, and a second owner
  -- of the same state is what drifts.
  -- Darkshade cleanup - stop timer when cured. Same nil-index crash as the gain path
  -- (`ataxia.darkshadeTracker` was never created outside the two test fixtures), and here
  -- it aborted `raiseEvent("aff cured", ...)` and `Algedonic.RestoreSwaps` below -- so the
  -- anti-Serpent priority swaps darkshade had applied were never restored either.
  elseif aff[1] == "darkshade" then
    ataxiaTemp = ataxiaTemp or {}
    if ataxiaTemp.darkshadeTimer then
        killTimer(ataxiaTemp.darkshadeTimer)
        ataxiaTemp.darkshadeTimer = nil
    end
    ataxiaTemp.darkshadePrioritized, ataxiaTemp.darkshadeTicks = nil, nil
  end

-- Same base-name rule as gotAff. Stack_My_Affs was also handed the gmcp TABLE rather than
-- aff[1] -- a pre-existing bug that made the cure-stack count wrong for EVERY affliction.
local cured = base or aff[1]:lower()
Algedonic.Stack_My_Affs(false, cured) -- before the handlers, as in gotAff
	raiseEvent("aff cured", cured)
  if zgui then zgui.showAffs() end
Algedonic.RestoreSwaps(cured)
Algedonic.Prioritize()
-- After the class rules: a waiting order goes out only if they left the slot free (review 2026-12-16).
if ataxia_prioDeferredCured then ataxia_prioDeferredCured(cured) end
end

registerAnonymousEventHandler("gmcp.Char.Afflictions.List", "afflictionList")
registerAnonymousEventHandler("gmcp.Char.Afflictions.Add", "gotAff")
registerAnonymousEventHandler("gmcp.Char.Afflictions.Remove", "lostAff")
-- Every command sent (send, an alias, the player's own typing), each piece of a `;` line on its own.
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.sitSendHandler and killAnonymousEventHandler then pcall(killAnonymousEventHandler, ataxiaTemp.sitSendHandler) end
ataxiaTemp.sitSendHandler = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) ataxia_sitSent(cmd) end)

-- THE DARKSHADE PRIORITY (2026-12-17). One prioritisation per darkshade. While bashing the order yields to paralysis and
-- waits for its cure (ataxia_prioAffChosen); the latch is set only when it went out, so a deferred one is still ours to
-- send. In PvP the old bare send (the choice is deliberate).
function ataxia_darkshadePrioritise(why)
  ataxiaTemp = ataxiaTemp or {}
  if ataxiaTemp.darkshadePrioritized then return false end
  local _, how
  if ataxia_prioAffChosen then _, how = ataxia_prioAffChosen("darkshade", false) else send("curing prioaff darkshade") end
  if how == "deferred" then return false end
  ataxiaTemp.darkshadePrioritized = true
  ataxia_boxEcho("Darkshade persisting - prioritizing cure (" .. tostring(why) .. ")", "yellow")
  return true
end

-- THE GAME LINE LEADS (trigger 818, Darkshade Sunlight Tick). Each "Sunlight shines down upon you mercilessly" is one
-- tick; the DARKSHADE_PRIO_TICK-th prioritises the cure whatever the room (a wall we did not see, night, a room not read):
-- two ticks before the 7th, which paralyses (ataxia/023). "The sun has rendered you too weak to move a muscle." is the
-- 7th: past due, so now. The timer of the gain stays as the backstop. what: "tick" or "paralysis".
local DARKSHADE_PRIO_TICK = 5
function ataxia_darkshadeTick(what)
  ataxiaTemp = ataxiaTemp or {}
  local n = (tonumber(ataxiaTemp.darkshadeTicks) or 0) + 1
  if what == "paralysis" then n = math.max(n, 7) end
  ataxiaTemp.darkshadeTicks = n
  if n >= DARKSHADE_PRIO_TICK then
    return ataxia_darkshadePrioritise(what == "paralysis" and "the sun paralysed us" or ("sunlight tick " .. n))
  end
  return false
end
