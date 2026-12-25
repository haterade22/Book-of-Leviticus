--[[mudlet
type: script
name: Miscellaneous Aff Tracking Methods
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--[[mudlet
type: script
name: Miscellaneous Aff Tracking Methods
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Combat
- Offensive Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

--In-testing function for Psion bleed tracking. May or may not work.
function psion_bleedAdd(num)
	local tobleed = tonumber(num)
	tAffs.bleed = tAffs.bleed or 0
	tAffs.bleed = tAffs.bleed + tobleed
	
	if not haveAff("haemophilia") and tAffs.bleed >= 100 then
		tAffs.bleed = tAffs.bleed - 50
    if tAffs.bleed < 0 then
      tAffs.bleed = 0
    end
	end
  tAffs.bleedAt = getEpoch and getEpoch() or nil
end

-- THE ONE RULE for "the target bleeds enough" (wave B3 review, F1 and F3): EXSANGUINATE gives anorexia "If they're already
-- bleeding significantly" (kb/raw/abadmin/weaving_exsanguinate_2703.txt) and COMBUSTION needs a target "bleeding
-- sufficiently" (psionics_combustion_2724). No record names the amount (live check 405). Trigger 524 (our exsanguinate
-- line: does the anorexia land?) and psionGroupLock.bleeds (psion/003: may the round pick EXSANGUINATE or COMBUSTION?)
-- both call this, so the round and the tracker cannot disagree. Held bloodfire proves the bleeding (it lasts until the
-- bleeding is clotted, 2724). Our own estimate (tAffs.bleed, psion_bleedAdd) counts only while it is FRESH: within
-- PSION_BLEED_FRESH seconds of its last hit, or at any age while haemophilia stops the clot; without that one prone
-- DEATHBLOW left the estimate high for a whole fight.
PSION_BLEED_ENOUGH = 100   -- MODEL: our estimate's units (psion_bleedAdd); live check 405
PSION_BLEED_FRESH = 10     -- MODEL: seconds an estimate stands without haemophilia; live check 405
function psion_bleedsEnough()
  if haveAff and haveAff("bloodfire") then return true, "bloodfire is held" end
  local b = tAffs and tonumber(tAffs.bleed) or 0
  if b < PSION_BLEED_ENOUGH then return false, string.format("our bleeding estimate %d is under %d", b, PSION_BLEED_ENOUGH) end
  if haveAff and haveAff("haemophilia") then return true, "haemophilia holds the bleeding" end
  local at = tAffs and tonumber(tAffs.bleedAt)
  local t = getEpoch and getEpoch() or 0
  if at and t - at <= PSION_BLEED_FRESH then return true, "a fresh estimate" end
  return false, string.format("our bleeding estimate %d is %s old and he can clot", b, at and string.format("%.0f s", t - at) or "of unknown age")
end

--For the purpose of enlighten tracking.
function checkInstills()
  local x = 0
  for _, aff in pairs({"asthma", "clumsiness", "slickness", "darkshade", "healthleech", "paralysis", "sensitivity"}) do
    if haveAff(aff) then
      x = x + 1
    end
  end
  return x
end

function checkEnlighten()
	local enlightenAffs = {
    "claustrophobia", "agoraphobia", "lovers", "dementia", "epilepsy", "hallucinations", "confusion", "stupidity",
    "paranoia", "vertigo", "shyness", "addiction", "recklessness", "masochism"  
  }

	local c = 0
	local need = (haveAff("whisperingmadness") and 5 or 6) -- ABADMIN 980; it was 4 and 5 until v4.7.560
  
	for _, aff in pairs(enlightenAffs) do
		if haveAff(aff) then
			c = c + 1
		end
	end
	
	if c >= need then 
    return true 
	else 
		return false 
	end
	
end

function getTzantzaAffs()
	local c = 0
	local tzantza = {"agoraphobia", "amnesia", "claustrophobia", "confusion", "dementia", "dizziness", "epilepsy", "impatience",
		"masochism", "paranoia", "recklessness", "stupidity", "vertigo", "addiction"}

	for i,v in pairs(tzantza) do
		if haveAff(v) then
			c = c + 1
		end
	end
	return c
end

function getLatchAffs()
	local c = 0
	local latch = {"addiction", "haemophilia", "nausea", "lethargy"}
	
	for _, aff in pairs(latch) do
		if haveAff(aff) then
			c = c + 1
		end
	end
	return c
end

function getMentalAffCount()
	local c = 0
	local mentals = {"agoraphobia", "anorexia", "claustrophobia", "confusion", "dementia", "dizziness", "epilepsy", "hallucinations", 
		"impatience", "loneliness", "masochism", "paranoia", "recklessness", "shyness", "stupidity", "vertigo"}

	for _, aff in pairs(mentals) do
		if haveAff(aff) then
			c = c + 1
		end
	end
	return c
end

function getAffsFromTree(tree)
  if not curingTable[tree] then return 0 end
  local c = 0
  for _, aff in pairs(curingTable[tree]) do
    if haveAff(aff) then
      c = c + 1
    end
  end
  return c  
end

function checkAffList(afflictions, number)
  if number == 0 then return true end
  if type(afflictions) ~= "table" then return false end
  if not number then number = 1 end
  
  local count = 0
  for _, aff in pairs(afflictions) do
    if haveAff(aff) then
      count = count + 1
    end
  end
  if count >= number then
    return true
  else
    return false
  end
end

function tarNeedsWeariness()
	local wc = {"Monk", "Runewarden", "Infernal", "Paladin", "Blademaster", "Serpent"}
	if ataxiaNDB and ataxiaNDB_Exists(target) then
		local gClass = ataxiaNDB_getClass(target)
		if table.contains(wc, gClass) then
			return true
		else
			return false
		end
	else
		return false
	end
end

--Works both ways. curseConvert("clumsy") will return clumsiness.
-- curseConvert("clumsiness") will return clumsy.
function toCurse(curse)
	local curses = {
		paralyse = "paralysis",
		vomiting = "nausea",
		stupid = "stupidity",
		clumsy = "clumsiness",
		dizzy = "dizziness",
		plague = "voyria",
    reckless = "recklessness",
	}
  for a, c in pairs(curses) do
    if a == curse then
      return c
    elseif c == curse then
      return a
    end
  end
  return curse
end
--Merely for the triggers. The above is for aliases.
function curseConvert(curse)
	local curses = {
		paralyse = "paralysis",
		vomiting = "nausea",
		stupid = "stupidity",
		clumsy = "clumsiness",
		dizzy = "dizziness",
		plague = "voyria",
    reckless = "recklessness",
	}
  for a, c in pairs(curses) do
    if a == curse then
      return c
    end
  end
  return curse
end

function venom_to_aff(venom)
	local affC
	local venom_to_affliction = {
		xentio = "clumsiness",			eurypteria = "recklessness",
		kalmia = "asthma",					digitalis = "shyness",
		darkshade = "darkshade",			curare = "paralysis",
		prefarar = "sensitivity",		monkshood = "disloyalty",
		euphorbia = "nausea",				vernalius = "weariness",
		larkspur = "dizziness",			slike = "anorexia",
		notechis = "haemophilia",		vardrax = "addiction",
		aconite = "stupidity",			gecko = "slickness",
		voyria = "voyria",					delphinium = "sleep",
		nechamandra = "shivering",	scytherus = "scytherus",
		epseth = "legbreak",				epteth = "armbreak",
    selarnia = "selarnia",
    -- Hellforge abilities
    torment = "healthleech",
    torture = "haemophilia",
    exploit = "weariness",
    punishment = "punishment",
	}
	for i,v in pairs(venom_to_affliction) do
		if i == venom then
			affC = v
			break
		elseif v == venom then
			affC = i
			break
		end
	end
	
	if affC == "epseth" or affC == "legbreak" then
		if haveAff("brokenleftleg") or tAffs.damagedleftleg then
			affC = "brokenrightleg"
		else
			affC = "brokenleftleg"
		end
	
  elseif affC == "epteth" or affC == "armbreak" then
		if haveAff("brokenleftarm") or tAffs.damagedleftarm then
			affC = "brokenrightarm"
		else
			affC = "brokenleftarm"
		end
	end
	
	return affC
end

function psionBlastCount()
	local cnt = 0
	local dis = {"impatience", "stupidity", "blackout", "dizziness", "epilepsy", "unweavingmind"}
	for i,v in pairs(dis) do
		if tAffs[v] then
			cnt = cnt + 1
		end
	end
	return cnt
end

function petrifyCount()
	local cnt = 0
	local dis = {"dizziness", "recklessness", "confusion", "epilepsy", "impatience", "hallucinations", "paranoia"}
	for i,v in pairs(dis) do
		if tAffs[v] then
			cnt = cnt + 1
		end
	end
	return cnt
end

-- A party member called an affliction on the target (triggers 426, 428, 436). The called word can
-- be a venom ("curare"), so it is turned into its affliction first. It goes in through tarAffed,
-- which gives it to V3 as well as tAffs. Until the 2026-11-08 deep review (H2) this wrote tAffs
-- alone: V3 never held the affliction, so no herb, tree or focus cure could take it off again, and
-- haveAff (which reads V3) said the target did not have what tAffs said it had. The callers also
-- passed the raw word to tarAffed / confirmAffV2, which put "curare" into V3 as an affliction of
-- its own; they now pass every word through here instead. A call is a confirmation, so it is
-- applied even when the affliction is already believed (it raises a branch-split one to certain);
-- the " +aff+" echo still shows only a new one.
local venom_to_affliction = {
	xentio = "clumsiness",			eurypteria = "recklessness",
	kalmia = "asthma",					digitalis = "shyness",
	darkshade = "darkshade",			curare = "paralysis",
	prefarar = "sensitivity",		monkshood = "disloyalty",
	euphorbia = "nausea",				vernalius = "weariness",
	larkspur = "dizziness",			slike = "anorexia",
	notechis = "haemophilia",		vardrax = "addiction",
	aconite = "stupidity",			gecko = "slickness",
	voyria = "voyria",					delphinium = "sleep",
	selarnia = "selarnia",
}

-- A called word as its affliction (curare -> paralysis), for a reader outside this file: the group lock engine's
-- party-call observation (ataxia/012, ataxiaGroupLock.observe). The table above stays local.
function ataxia_venomToAff(word)
	if type(word) ~= "string" then return nil end
	local w = word:lower()
	return venom_to_affliction[w] or w
end

function paAff(affGave)
	if type(affGave) ~= "string" then return end
	local word = affGave:lower()
	local aff = venom_to_affliction[word] or word
	-- One that only time cures needs its clock (017): no cure line will take it off.
	-- A call is no hit line of ours: no block line after it takes it back (017, "the next-line link").
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.giveNoLink = true
	local ok, err = pcall(function()
		local timed = ataxia_TARGET_AFF_SECONDS and ataxia_TARGET_AFF_SECONDS[aff] and ataxia_tarAffTimed
		local had = haveAff(aff)
		local late = not timed and ataxia_lateCallV3(aff)
		if not had and (not late or haveAff(aff)) then cecho(" <green>+"..aff.."+") end   -- not for one that his cure took already
		if timed then
			ataxia_tarAffTimed(aff)
		elseif not late then
			tarAffed(aff)
		end
	end)
	ataxiaTemp.giveNoLink = nil
	if not ok then error(err, 0) end
end

-- Is this called word an affliction (or a venom) we know? paAff adds ANY word it gets, so a loose
-- call format ("Mizik: Stupidity." / "Mizik: stupidity fulminated healthleech.", trigger 426) checks
-- each word here first: party chat in that shape ("Mizik: run away") must add nothing. Known =
-- a venom above, a key of the default SSC priority table (ataxia/001_Default_Curing_Prios), or an
-- entry of a herb, smoke or salve cure table (curing/002 curingTable, affliction_tracking_core/007), or an
-- affliction with a clock (ataxia_TARGET_AFF_SECONDS, 017): "Ada: ensorcelled." and "blistered" were refused
-- six times in the fights of 2026-12-02.
-- The lists are read on each call, so a later reload of any of them is seen.
function ataxia_isCalledAff(affGave)
	if type(affGave) ~= "string" then return false end
	local word = affGave:lower()
	if venom_to_affliction[word] then return true end
	if ataxia_TARGET_AFF_SECONDS and ataxia_TARGET_AFF_SECONDS[word] then return true end
	if ataxia_defaultCuringPrios then
		local ok, prios = pcall(ataxia_defaultCuringPrios)
		if ok and type(prios) == "table" and prios[word] then return true end
	end
	for _, tbl in ipairs({ curingTable, curingTableV3, salveCureTableV3 }) do
		if type(tbl) == "table" then
			for _, list in pairs(tbl) do
				for _, a in ipairs(list) do
					if a == word then return true end
				end
			end
		end
	end
	for _, a in ipairs(smokeCureTableV3 or {}) do
		if a == word then return true end
	end
	return false
end

-- A KNOWN CURE LINE RIGHT AFTER A RANDOM ONE (2026-11-08 deep review, F14 and F43).
--
-- Some cures print a second line that names what they took:
--   Archaeon eats a plumbum flake.
--   Lucidity returns to the eyes of Archaeon.
-- (kb/raw/logs/2026-11-01_nikita_depthswalker-vs-serpent_win_X8pRorzR.txt:536-537, 1643-1644 and
-- 5877-5878, always on the very next line). The eat trigger charges V3's random cure on its own
-- line, branching over every affliction the herb cures; the known-cure trigger then erased the
-- named one from every branch as well. One eat took two afflictions: a target with stupidity and
-- shadowmadness was left at stupidity 0.33 and shadowmadness 0, where the truth is 1 and 0.
--
-- The random cure still runs on its own line, so a reader between the two lines sees the eat
-- (deferring the whole eat to the next line, as herbs/009 and 010 do, would make the prompt
-- trigger read the target from before the eat). The known line now REPLACES that random cure:
--
--   ataxia_randomCureV3(kind, who, cure)  runs cure() (the V3 random cure) and keeps a copy of the
--                                         branches from before it and after it. kind is the herb
--                                         ("goldenseal"), "smoke" or "focus".
--   ataxia_knownCureV3(kind, who, aff)    a line named the cure: put the "before" branches back,
--                                         apply what the action itself proved (anorexia for an
--                                         eat, asthma for a smoke, impatience for a focus) as the
--                                         random cure did, take out aff, and drop the action's
--                                         pending negative confirmation. Returns true when it did.
--
-- It does nothing (and returns false) unless the random cure was `who`'s, of this kind, under
-- KNOWN_CURE_WINDOW seconds ago, and nothing has changed the branches since, leaving aff aside: a
-- hit that landed between the two lines must not be undone. The caller still erases aff with
-- erAff (tAffs, the "target cured aff" event, the display), or leaves that to a trigger that
-- already does it on the same line (other_things_fading/002 for lovers). Either order works,
-- because aff is left out of the comparison.
--
-- Two notes for the late party call (below): the record of that eat, smoke or focus is narrowed to aff also when something
-- else changed the branches in between, and a tree, a class cure or a reset in between ends the link (lastRandomCure = nil),
-- because the line can then name their work.
ataxia_KNOWN_CURE_WINDOW = 0.5

local function knownCureCopy(states)
	local out = {}
	for i, s in ipairs(states) do
		local affs = {}
		for k, v in pairs(s.affs) do affs[k] = v end
		out[i] = { affs = affs, prob = s.prob }
	end
	return out
end

-- The branches as a set: each distinct affliction set with its summed weight, `skip` left out. So
-- two branches that differ only in `skip` and were merged after it was erased still compare equal.
local function knownCureKey(states, skip)
	local sums, keys = {}, {}
	for _, s in ipairs(states) do
		local list = {}
		for aff in pairs(s.affs) do
			if aff ~= skip then list[#list + 1] = aff end
		end
		table.sort(list)
		local h = table.concat(list, "|")
		if not sums[h] then
			sums[h] = 0
			keys[#keys + 1] = h
		end
		sums[h] = sums[h] + s.prob
	end
	table.sort(keys)
	for i, h in ipairs(keys) do keys[i] = h .. "=" .. string.format("%.4f", sums[h]) end
	return table.concat(keys, ";")
end

-- What the action proves absent whatever it cured, and the negative confirmation it starts.
local function knownCureKind(kind)
	if kind == "focus" then return "impatience", nil end
	if kind == "smoke" then return "asthma", "smoke_negconf" end
	return "anorexia", "herb_negconf"
end

function ataxia_randomCureV3(kind, who, cure)
	ataxiaTemp = ataxiaTemp or {}
	if type(afflictionStatesV3) ~= "table" then
		ataxiaTemp.lastRandomCure = nil
		return cure()
	end
	local before = knownCureCopy(afflictionStatesV3)
	local was = ataxiaTemp.tarCuresV3
	cure()
	local cures = ataxiaTemp.tarCuresV3
	ataxiaTemp.lastRandomCure = {
		noted = cures ~= was and cures and cures[#cures] or nil,   -- what this cure noted for a late party call (below)
		kind = kind,
		who = type(who) == "string" and who:lower() or nil,
		at = getEpoch(),
		before = before,
		after = knownCureCopy(afflictionStatesV3),
	}
end

function ataxia_knownCureV3(kind, who, aff)
	local r = ataxiaTemp and ataxiaTemp.lastRandomCure
	if not r then return false end
	ataxiaTemp.lastRandomCure = nil
	if r.kind ~= kind or type(who) ~= "string" or r.who ~= who:lower() then return false end
	if getEpoch() - r.at > ataxia_KNOWN_CURE_WINDOW then return false end
	if type(afflictionStatesV3) ~= "table" then return false end
	-- It took aff and nothing else: a call just after it is weighed with that.
	if r.noted then r.noted.list, r.noted.weigh = { aff }, nil end
	if knownCureKey(afflictionStatesV3, aff) ~= knownCureKey(r.after, aff) then return false end

	local proved, negconf = knownCureKind(kind)
	afflictionStatesV3 = r.before
	-- A smoke, a focus or an eat DROPS the branches that hold what it proved (onSmokeCureV3,
	-- onTargetFocusV3, targetAteWrapper), and "before" was copied ahead of that, so this drops them
	-- again. Only stripping asthma brought back a branch the smoke had ruled out: asthma, clumsiness and
	-- unweavingspirit, then kelp, a smoke and the naming line, took clumsiness from 1 to 0.67.
	proveAffAbsentV3(proved)
	for _, s in ipairs(afflictionStatesV3) do
		s.affs[proved] = nil
		s.affs[aff] = nil
	end
	if negconf and negativeConfirmTimersV3 and negativeConfirmTimersV3[negconf] then
		killTimer(negativeConfirmTimersV3[negconf])
		negativeConfirmTimersV3[negconf] = nil
		if lastGuessV3 and lastGuessV3.cureType and lastGuessV3.cureType .. "_negconf" == negconf then
			lastGuessV3 = nil
		end
	end
	deduplicateStatesV3()
	pruneStatesV3()
	rebuildCacheV3()
	syncToOldSystemV3()
	updateAffDisplayV3()
	return true
end

-- A PARTY CALL COMES AFTER THE HIT IT NAMES (2026-12-24). OURS, 2026-12-02_104923_Harkon.log:4085-4099: an ally's paralysis lands
-- on Haeron at .025, Haeron eats bloodroot at .111, the call comes at .207, and Haeron touches the tree at .300, which paralysis
-- forbids. The call gave the paralysis again, for certain, though the eat had taken it.
-- Was the hit in front of the cure or behind it? OURS, 158 calls in 25 fights whose hit line a trigger read too: with the cure
-- under 0.05 s before the call in front 17 of 17, 0.05-0.10 s 19 of 22, 0.10-0.20 s 7 of 11, 0.20-0.25 s 5 of 11, 0.25-0.40 s
-- 6 of 20, 0.40-1.20 s 3 of 77 (tools/tracker_truth.py --calls). So its share falls in a straight line to 0 at ataxia_CALL_LATE.
-- The branches after a late call are both pictures, each with its share: the hit in front of the cure, which then takes its one
-- affliction again, and the hit behind it. With several cures in that time the hit can stand in front of each of them.
ataxia_CALL_LATE = 0.48
local CALL_ONE_HIT = 0.03   -- calls this close together name one hit (two venoms on one prompt): they stand at one place
-- Branches x 2 for each called hit: over this the call is given as before. OURS, 249 late calls in 71 fights: never over 40, never
-- over 1 ms. With 12 afflictions on him, three trees and three hits one call took 0.6 s.
local CALL_WORK = 64
-- tarAffed or applyAffV3 does more for these than add them to each branch.
local CALL_OWN_WAY = { burning = true, frozen = true, transfixation = true, sleep = true }

-- The cure functions of V3 (007, 008) call this right before they branch: what the cure can take (`weigh`: with which weights,
-- nil = evenly), and `proved`, the affliction that the action itself showed absent. applyAffV3 (007) adds to `since` what landed after it.
function ataxia_noteCureV3(list, proved, weigh)
	ataxiaTemp = ataxiaTemp or {}
	local old, now, cures = ataxiaTemp.tarCuresV3, getEpoch(), { who = target, calls = {} }
	if old and old.who == target and #old.calls == 0 then
		for _, r in ipairs(old) do
			if now - r.at < ataxia_CALL_LATE then cures[#cures + 1] = r end
		end
	end
	cures[#cures + 1] = { at = now, list = list, proved = proved, weigh = weigh, before = knownCureCopy(afflictionStatesV3), since = {} }
	ataxiaTemp.tarCuresV3 = cures
end

-- The cure takes one of what each branch holds, and then what landed since it is there.
local function cureOnce(states, r)
	local out = {}
	for _, s in ipairs(states) do
		local held = {}
		for _, aff in ipairs(r.list) do
			if s.affs[aff] then held[#held + 1] = aff end
		end
		if #held == 0 then out[#out + 1] = s end
		local weights = r.weigh and #held > 1 and r.weigh(held)
		for i, aff in ipairs(held) do
			local b = knownCureCopy({ s })[1]
			b.affs[aff] = nil
			b.prob = s.prob * (weights and weights[i] or 1 / #held)
			out[#out + 1] = b
		end
	end
	for _, s in ipairs(out) do
		for aff in pairs(r.since) do s.affs[aff] = true end
	end
	return out
end

-- The action rules out the branches that hold what it proved absent. All of them hold it: he had it off in a way that we did not
-- see. Only a branch in which a called hit brought it ("\1k" = hit k has landed) goes all the same: that hit cannot have stood there.
local function ruledOut(states, proved, calls)
	local out = {}
	for _, s in ipairs(states) do
		if not (proved and s.affs[proved]) then out[#out + 1] = s end
	end
	if #out > 0 then return out end
	for _, s in ipairs(states) do
		local brought = false
		for k, hit in ipairs(calls) do brought = brought or (s.affs["\1" .. k] and table.contains(hit.affs, proved)) end
		if not brought then s.affs[proved], out[#out + 1] = nil, s end
	end
	return out
end

-- These branches as V3's own, their sum 1 again. False = nothing is left of them.
local function settle(states)
	local sum = 0
	for _, s in ipairs(states) do sum = sum + s.prob end
	if sum <= 0 then return false end
	for _, s in ipairs(states) do s.prob = s.prob / sum end
	afflictionStatesV3 = states
	deduplicateStatesV3()
	pruneStatesV3()
	return true
end

-- How likely did the called hit stand in front of this cure? (no cure = behind them all)
local function shareBefore(hit, cure)
	return cure and math.max(0, 1 - (hit.at - cure.at) / ataxia_CALL_LATE) or 1
end

-- The branches now, with each called hit at every place where it can have landed. A branch in which hit k has landed carries a
-- mark, so all places are gone through once, and equal branches are one (every combination of places on its own: 1.4 s for one call).
local function withCalls(cures)
	local states = knownCureCopy(cures[cures.first].before)
	for i = cures.first, #cures + 1 do
		for k, hit in ipairs(cures.calls) do
			local was = i > cures.first and shareBefore(hit, cures[i - 1]) or 0
			local chance = was < 1 and (shareBefore(hit, cures[i]) - was) / (1 - was) or 0
			if chance > 0 then
				for n = 1, #states do
					local s = states[n]
					if not s.affs["\1" .. k] then
						local b = chance < 1 and knownCureCopy({ s })[1] or s
						b.affs["\1" .. k] = true
						for _, aff in ipairs(hit.affs) do b.affs[aff] = true end
						if b ~= s then
							b.prob, s.prob = s.prob * chance, s.prob * (1 - chance)
							states[#states + 1] = b
						end
					end
				end
			end
		end
		if cures[i] then
			afflictionStatesV3 = cureOnce(ruledOut(states, cures[i].proved, cures.calls), cures[i])
			deduplicateStatesV3()
			states = afflictionStatesV3
		end
	end
	for _, s in ipairs(states) do
		for k = 1, #cures.calls do s.affs["\1" .. k] = nil end
	end
	return states
end

-- The same branches with the same chances? (By number and not as text: a chance on the edge of a rounding is no change.)
local function sameBranches(a, b)
	local sums = {}
	for _, s in ipairs(a) do local h = hashAffsV3(s.affs); sums[h] = (sums[h] or 0) + s.prob end
	for _, s in ipairs(b) do local h = hashAffsV3(s.affs); sums[h] = (sums[h] or 0) - s.prob end
	for _, rest in pairs(sums) do
		if math.abs(rest) > 1e-6 then return false end
	end
	return true
end

-- How far back do the records explain the branches that V3 has now? Something else changed them after a cure: only what is newer counts.
local function firstCure(cures, real)
	local first = #cures + 1
	for i = #cures, 1, -1 do
		local states, after = cureOnce(knownCureCopy(cures[i].before), cures[i]), cures[i + 1]
		if after then states = ruledOut(states, after.proved, {}) end
		if not settle(states) or not sameBranches(afflictionStatesV3, after and after.before or real) then break end
		first = i
	end
	return first
end

--- True = the called affliction is in the branches, weighed with his last cures. False = no such cure, or something else changed
--- the branches since it: the caller gives it as before.
function ataxia_lateCallV3(aff)
	local cures = ataxiaTemp and ataxiaTemp.tarCuresV3
	if not cures or cures.who ~= target or CALL_OWN_WAY[aff] or table.contains(simpleTrackAffsV3, aff) then return false end
	-- A counted horror keeps its number, and sensitivity takes a deafness off first (tarAffed, 017).
	if (aff == "horror" and tonumber(tAffs.horror)) or (aff == "sensitivity" and tAffs.deafness) then return false end
	local now, real, calls = getEpoch(), afflictionStatesV3, cures.calls
	local hit, new = calls[#calls], false
	if not (hit and now - hit.at < CALL_ONE_HIT) then hit, new = { at = now, affs = {} }, true end
	if #cures[#cures].before * 2 ^ (#calls + (new and 1 or 0)) > CALL_WORK then return false end
	if #calls == 0 then
		cures.first = firstCure(cures, real)
	elseif cures.first <= #cures and not (settle(withCalls(cures)) and sameBranches(afflictionStatesV3, real)) then
		cures.first = #cures + 1   -- for good: until his next cure each call is given as before
	end
	afflictionStatesV3 = real
	local can = false
	for i = cures.first, #cures do
		can = can or (now - cures[i].at < ataxia_CALL_LATE and table.contains(cures[i].list, aff))
	end
	if not can then return false end
	if new then calls[#calls + 1] = hit end
	hit.affs[#hit.affs + 1] = aff
	if not settle(withCalls(cures)) then
		afflictionStatesV3 = real   -- his action speaks against every place in front of it, and none is left behind it
		hit.affs[#hit.affs] = nil
		if new then calls[#calls] = nil end
		return false
	end
	rebuildCacheV3()
	syncToOldSystemV3()
	updateAffDisplayV3()
	affLastConfirmedV3[aff] = getEpoch()   -- its clock (pruneStaleAffsV3), also when the chance is small
	if getAffProbabilityV3(aff) >= 0.3 then
		affTimers[aff] = getEpoch()
		raiseEvent("tar afflicted", { aff })
		checkTargetLocks()
	end
	return true
end
