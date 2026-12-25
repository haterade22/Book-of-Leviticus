--[[mudlet
type: script
name: Deffing Up
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Deffing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- The game refuses a curing priority for these: "You may not set a priority for the 'avoid' defence."
-- In our logs: avoid 191, shikudoform 4, epitomise 2, compoundmask 1, starburst 1. SSC does not keep them.
-- v4.7.708: harrying 3, lifesteal 3 and hawkstep 1 in the wades of 2026-12-15/16 (the waste audit, row 16).
local NO_PRIORITY = { avoid = true, shikudoform = true, epitomise = true, compoundmask = true, starburst = true,
	harrying = true, lifesteal = true, hawkstep = true }
function ataxia_defenceTakesPriority(def)
	return not NO_PRIORITY[def]
end
-- What raises such a defence, in words for the player; the second value is true when `defup` does it (avoid below, the Alchemist's mask in
-- checkSSCErrors). For the others only a command of the player does, so a place in a list is nothing.
local RAISED_BY = { harrying = "DANCE HARRYING", hawkstep = "DANCE HAWKSTEP" }
function ataxia_defenceRaisedBy(def)
	if def == "avoid" or def == "compoundmask" and ataxia_isClass and ataxia_isClass("alchemist") then
		return "In defup it goes up when you type <green>defup<NavajoWhite>.", true
	end
	return "Nothing here raises it: you do"..(RAISED_BY[def] and ", with <green>"..RAISED_BY[def].."<NavajoWhite>." or "."), false
end

function systemDefup(profile)
	if not ataxia.settings or not ataxia.settings.defences then return end
	local cur = ataxia.settings.defences.current
	local command = ""
	if profile == "none" then
		ataxia.settings.defences.current = ""
		if cur ~= "" then
			sendAll("curing priority defence list reset",false)
		end
		-- No profile asks for a tattoo now: the thaw (deffing/007) and the end of Rimewrought (mnemosyne/004) put none back. Empty, not
		-- nil, or the tick would pause again under the same ice.
		if ataxiaTemp and ataxiaTemp.tattooKeepupPaused then ataxiaTemp.tattooKeepupPaused = {} end
		if ataxia.mnemosyne then ataxia.mnemosyne._rimeTattoosOff = nil end
		ataxiaEcho("Switching to empty defence profile.")
	else
		if ataxia.settings.defences.defup[profile] then
			ataxia.settings.defences.current = profile
			cur = ataxia.settings.defences.current
			-- The profile of each class, for the notice after a class change (ataxia_classDefupNotice, below). ataxiaTemp.defupClass: a game
			-- line named the class before GMCP did (trigger 021); GMCP's old class would keep the new class's profile (2026-12-24).
			local cls = ataxiaTemp and ataxiaTemp.defupClass or gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
			-- Whose profile it is: one save serves every character of the Mudlet profile (login/001 ataxia_loginProfile).
			ataxia.settings.defences.currentOf = ataxia_myName and ataxia_myName() or nil
			if cls then
				ataxia.settings.defences.lastByClass = ataxia.settings.defences.lastByClass or {}
				ataxia.settings.defences.lastByClass[cls] = profile
			end
			ataxiaEcho("Deffing up in the "..profile.." profile.")
      command = "curing priority defence "
			local names = {}
			for def, val in pairs(ataxia.settings.defences.defup[cur]) do
				if isDefenceForCurrentClass(def) and ataxia_defenceTakesPriority(def) then
					names[#names + 1] = def
				end
			end
			table.sort(names)
			-- The PvE keep-list (deffing/008): those defences stay down only while the bash set is in force (ataxia_pveListOn).
			if ataxia_pveFilterDefences then names = ataxia_pveFilterDefences(names) end
			if ataxia_dropTattooDefences then names = ataxia_dropTattooDefences(names) end
			for _, def in ipairs(names) do
				command = command..def.." 25 "
			end

			send(command,false)
			-- Not a defence (SSC cannot keep it), so every profile sends it directly.
			if ataxia_metabolise then ataxia_metabolise("defup") end
			-- Nor AVOID (NO_PRIORITY): a death takes it, and only the login ever raised it (v4.7.804).
			if ataxia.settings.defences.defup[cur].avoid and ataxia_raiseAvoid then ataxia_raiseAvoid() end

			if deffingFailsafe then killTimer(deffingFailsafe) end
			deffingFailsafe = tempTimer(60, function() deffingFailsafe = nil; defupFailsafe() end)
			
			checkSSCErrors()
			
		else
			ataxiaEcho("That is not a valid defup profile!")
		end
	end
end

-- A class change by hand empties the profile and nothing raises the new class's (2026-12-21: 7 of 38 switches to a
-- fighting class had no defup). Said once, 3 s after the change; nothing is sent.
local CLASS_DEFUP_AFTER = 3

-- The profile that belongs to a class, or nil: the last one raised as that class, then gowade's memory and its
-- one-profile classes (mnemosyne/019), then a profile with the class's name.
function ataxia_classProfile(cls)
	local d = ataxia.settings and ataxia.settings.defences
	if not d or not d.defup then return nil end
	local G = ataxiaGoWade or {}
	for _, p in ipairs({
		(d.lastByClass or {})[cls] or false,
		(G.data and G.data.profiles or {})[cls] or false,
		(G.PROFILE or {})[cls:lower()] or false,
		cls:lower(), cls,
		-- Every colour of Dragon uses one profile (v4.7.828): the class is "Blue Dragon", the profiles are "bdragon" or "dragon".
		cls:find("Dragon") and "bdragon" or false, cls:find("Dragon") and "dragon" or false,
	}) do
		if p and d.defup[p] then return p end
	end
end

-- Raises the profile of a class after a change of form (triggers dragon/007 and dragon/008). Until v4.7.828 they named fixed profiles
-- ("bdragon", "rdwb"): with a profile of another name Dragonform came up with no defences at all. False, and says so, when there is none.
function ataxia_raiseClassProfile(cls)
	if ataxiaTemp and ataxiaTemp.goWade then return false end -- gowade changes form for the hoard and raises the profile itself, later
	local profile = ataxia_classProfile(tostring(cls))
	if profile then systemDefup(profile) return true end
	ataxiaEcho("no defence profile for "..tostring(cls)..": raise one with defup <profile>, LEVI then remembers it.")
	return false
end

local function sayClassDefup(cls)
	ataxiaTemp.classDefupTimer = nil
	local now = gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class
	if now ~= cls then return end
	if ataxiaTemp.goWade then return end -- gowade raises it itself
	if ataxiaBasher and ataxiaBasher.inMnemosyne then return end
	local d = ataxia.settings and ataxia.settings.defences
	if not d or (d.current or "") ~= "" then return end -- something raised one already
	local profile = ataxia_classProfile(cls)
	if profile then ataxiaEcho("no defences raised for " .. cls .. ": defup " .. profile) end
end

-- update_stuff/004, at a class change.
function ataxia_classDefupNotice(cls)
	ataxiaTemp = ataxiaTemp or {}
	if ataxiaTemp.classDefupTimer then killTimer(ataxiaTemp.classDefupTimer) end
	ataxiaTemp.classDefupTimer = tempTimer(CLASS_DEFUP_AFTER, function() sayClassDefup(cls) end)
end

-- `waited`: a hunt held it back. Then the release's own list (ataxia/008) gets a whole 60 s first, to raise what the hunt cost.
function defupFailsafe(waited)
	local cur = ataxia.settings.defences.current
	local command = "curing priority defence "

	if deffingFailsafe then killTimer(deffingFailsafe) end
	deffingFailsafe = nil
	local list = ataxia.settings.defences.defup[cur]
	if not list then return false, "no profile" end -- a class change emptied it inside the 60 s
	-- WHILE THE BASHER RUNS THE LIST STAYS (v4.7.804), as in gotDef and ataxia_reapplyDefencePriorities (001): 60 s after `defup hunt` or a
	-- Righteous Fire save this took every defence that is not on keepup off the server's list, for the rest of the hunt. Look again in 60 s.
	local hunt = (ataxiaBasher and ataxiaBasher.enabled) or (ataxia_pveListOn and ataxia_pveListOn())
	if hunt or waited then
		deffingFailsafe = tempTimer(60, function() deffingFailsafe = nil; defupFailsafe(hunt and true or nil) end)
		return false, hunt and "the basher runs" or "the hunt has just ended"
	end
	local keep = (ataxia.settings.defences.keepup or {})[cur] or {}

	for def, val in pairs(list) do
		if not keep[def] and isDefenceForCurrentClass(def) and ataxia_defenceTakesPriority(def) then
			command = command..def.." reset "
		end
	end
	send(command,false)
end

function checkSSCErrors()
	local cur = ataxia.settings.defences.current
	local defl = ataxia.settings.defences.defup[cur]

	-- The PvE keep-list (deffing/008): a direct raise of a defence on it is skipped while the bash set is in force
	-- (ataxia_pveListOn), as the list write is.
	local function raise(cmds)
		local out = {}
		for _, c in ipairs(cmds) do
			if not (ataxia_pveSkipsDefence and ataxia_pveSkipsDefence(c)) then out[#out + 1] = c
			elseif ataxia_pveNote then ataxia_pveNote(c, "PvE keep-list (aconfig pvedefs): " .. select(2, ataxia_pveSkipsDefence(c))) end
		end
		return out
	end

	if defl.deathsight and not ataxia.settings.have.deathsight and not ataxia.defences.deathsight then
		if defl.lifevision and ataxia_isClass("occultist") then
			-- ASTRALVISION is the Occultist's deathsight and lifevision in one: it stays down when both are on the PvE
			-- keep-list (tier-1 review of v4.7.706).
			if #raise({ "deathsight", "lifevision" }) > 0 then send("astralvision",false) end
		else
			local cmds = raise({ "deathsight", "lifevision" })
			if #cmds > 0 then send(table.concat(cmds, ";"),false) end
		end
	end
	
	if ataxia_isClass("magi") or ataxia_isClass("sylvan") then
		send("simultaneity",false)     
	elseif ataxia_isClass("Apostate") and defl.demonarmour then
		sendAll("summon baalzadeen", "queue addclear free mask; queue add free demon syphon",false)
  elseif ataxia_isClass("Alchemist") then
    send("secure mask",false)
    -- Robes are not a DEF line either: summon once, imbue the worst four damage types (class_things/004).
    if ataxia_robesSummon then ataxia_robesSummon("defup") end
	elseif ataxia_isClass("priest") then
		sendAll("recite benediction me", "perform bliss me",false)
  elseif ataxia_isClass("pariah") then
    send("crux let me",false)
  elseif ataxia_isClass("druid") and not isMorphed("hydra") then
    send("morph hydra",false)
  elseif ataxia_isClass("sentinel") and not isMorphed("jaguar") then
    send("morph jaguar",false)
  else
  local cmds = raise({ "shroud", "lifevision" })
  for i, c in ipairs(cmds) do cmds[i] = "queue add free " .. c end
  if #cmds > 0 then send(table.concat(cmds, ";")) end
	end

	if defl.regeneration and not ataxia.defences.regeneration and defl.boostedregeneration then
		send("regeneration on",false)
	end
end

function ataxia_nextPropagation()
	if not ataxiaTemp.propagating then return end
	if not ataxia.defences.viridian then
		ataxiaEcho("Need to be in viridian to be able to propagate!")
		ataxiaTemp.propagating = false
	end
	
	local found = false
	for limb, herb in pairs(ataxia.sylvanStuff.propagateList) do
		if not ataxiaTemp.currentProps[limb] and herb ~= false then
			found = true
			send("queue addclear class propagate "..limb.." with "..herb,false)
			break
		end
	end
	if not found then
		ataxiaTemp.propagating = false
		ataxiaEcho("Propagations are now all set!")
	end
end