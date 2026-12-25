--[[mudlet
type: script
name: Defence API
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

-- unnamed > For Levi > Levi_062424 > leviticus > LeviAtaxia > Ataxia-DownloadThis > Ataxia > System-related > Deffing > Defence API

function haveDef(def)
	if ataxia.defences[def] then
		return true
	else
		return false
	end
end

function supportedDefence(def)
	buildDefsTable()
	local support = false
	for csd, ssd in pairs(ataxiaTables.defences, def) do
		if (csd == def) or (ssd == def) then
			support = true
			break
		end
	end
	return support
end

-- THE DEFENCE LIST AFTER A CURINGSET SWITCH (v4.7.520). SSC keeps a defence list in each curingset,
-- so a switch brings back whatever that set was last told. On 2026-11-24 a Blademaster stopped the
-- basher after a wade: the bash profile switched to `normal`, which still held a Serpent list, and
-- SSC sent lipread, weaving and scales on every prompt ("I'm sorry, I don't know what ..."). Only
-- classDetect.switchCuringset re-applied our list; the bash profile, classDetect's reset and the
-- login switch did not. Every switch now ends here.
--
-- The list written is the steady state that gotDef leaves: a keepup defence at 25; a defup defence
-- at 25 while the basher runs (gotDef resets none then) or while it is not up yet (gotDef resets it
-- when it comes up). The old re-apply put the whole defup list at 25, so SSC kept every defup
-- defence after a switch. With no profile it sends nothing, as before: `defup none` sent its own
-- reset, and a reset at each switch would take the throttle slot of the switch's priority read.
-- `bashing` overrides ataxiaBasher.enabled: the bash profile's release passes false, because the
-- PvP set it returns to must not keep the whole defup list when no basher stop follows.
-- Returns the number of defences written, or nil and a reason.
function ataxia_reapplyDefencePriorities(bashing)
	local d = ataxia and ataxia.settings and ataxia.settings.defences
	if not d then return nil, "no defence settings" end
	local cur = d.current
	local defup = d.defup and cur and cur ~= "" and d.defup[cur]
	if not defup then return nil, "no defup profile" end
	ataxia_sendCuringPriority("curing priority defence list reset", false)
	local keep = (d.keepup and d.keepup[cur]) or {}
	-- Only a caller that says `true` (the bash profile) writes the PvE list, and only while the bash set is in force
	-- (deffing/008 ataxia_pveListOn: active, not away, known to exist). A class-set switch (classDetect, nil) and every
	-- `false` are PvP writes: they never filter (reviews of v4.7.706).
	local pveWrite = (bashing == true) and ataxia_pveListOn ~= nil and ataxia_pveListOn()
	if bashing == nil then bashing = (ataxiaBasher and ataxiaBasher.enabled) == true end
	local up = ataxia.defences or {}
	local forClass = isDefenceForCurrentClass or function() return true end
	local takes = ataxia_defenceTakesPriority or function() return true end
	local names = {}
	local function consider(def)
		if names[def] then return end
		if (keep[def] or bashing or not up[def]) and forClass(def) and takes(def) then
			names[def] = true
			names[#names + 1] = def
		end
	end
	for def in pairs(defup) do consider(def) end
	-- toggleKeepup can add a keepup defence that is not in defup.
	for def in pairs(keep) do consider(def) end
	if #names == 0 then return 0 end
	table.sort(names)
	-- The PvE keep-list (deffing/008, v4.7.708): only the bash profile's write (into the bash set) leaves those out.
	if ataxia_pveFilterDefences then names = ataxia_pveFilterDefences(names, pveWrite) end
	if ataxia_dropTattooDefences then names = ataxia_dropTattooDefences(names) end
	if #names == 0 then return 0 end
	local command = "curing priority defence"
	for _, def in ipairs(names) do command = command .. " " .. def .. " 25" end
	ataxia_sendCuringPriority(command, false)
	return #names
end

-- A CURING SET CARRIES ITS OWN DEFENCE LIST (v4.7.709). On 2026-12-16 17:21 Central the PM typed
-- `curingset switch infernal` as a Bard: the infernal set still held an Infernal list, and SSC sent
-- groundwatch, selfishness, conjure, lipread, weaving and scales at every prompt ("I cannot fathom the meaning of
-- ..."). Only OUR switchers re-applied our list. Two controls now sit behind every path:
--   1. Trigger 815 ("You will now cure using the <set> set.") calls ataxia_switchLineSeen. Our own switchers call
--      ataxia_expectSwitch(name) when they send; a line that matches a fresh mark is theirs (they re-apply or have a
--      reason not to) and writes nothing. Any other line is a hand-typed or foreign switch: re-apply once.
--   2. Trigger 816 feeds ataxia_defenceSpamLine: 3+ unknown-command lines naming a defence within 2 s reset the
--      set's defence list once and re-apply ours, whatever put the stale list there.
-- The mark only means "do not write twice"; it is never a permission. The switch sites are listed in the defense README.
ataxia_SWITCH_MARK_SECS = 10
ataxia_SPAM_LINES, ataxia_SPAM_WINDOW, ataxia_SPAM_COOLDOWN = 3, 2, 10
ataxia_SPAM_CAP, ataxia_SPAM_CAP_SECS = 2, 60

local function epoch() return getEpoch and getEpoch() or os.time() end

-- WHICH DEFENCES THE ACTIVE SET HOLDS AT 0 (2026-12-18). gotDef sent `curing priority defence <def> reset` at every gain of
-- a defence we do not keep: ENDURE comes up at each paralysis, so it went 116 times in three fights (OURS). The game answers
-- each write (trigger 820: "You have set the 'endure' defence to the 0 priority."), so we remember its answer and send the
-- reset only when the last answer was not 0. The belief ends, and the next gain asks once again, at a set switch, a list reset,
-- a load of this script, a login (login/001), a clone of ours and a write of ours that raises the defence (ataxia_defenceSent).
function ataxia_defencePrioLine(def, prio)
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.defenceZero = ataxiaTemp.defenceZero or {}
	ataxiaTemp.defenceZero[tostring(def or ""):lower()] = tonumber(prio) == 0 or nil
end

function ataxia_defencePrioForget()
	ataxiaTemp = ataxiaTemp or {}
	ataxiaTemp.defenceZero = {}
end
ataxia_defencePrioForget() -- at load: what the server did while we did not listen is not known

-- A defence with two names (`caloric` is `insulation` in GMCP and in some writes of ours): a write under the one name can raise
-- what the answer under the other put to 0, so it is never believed to be 0.
local function hasTwoNames(def)
	for name, actual in pairs(ataxiaTables and ataxiaTables.defences or {}) do
		if name ~= actual and (name == def or actual == def) then return true end
	end
	return false
end

function ataxia_defenceIsZero(def)
	def = tostring(def or ""):lower()
	return ataxiaTemp ~= nil and ataxiaTemp.defenceZero ~= nil and ataxiaTemp.defenceZero[def] == true and not hasTwoNames(def)
end

local function zeroEndsBy(cmd)
	if cmd:find("curingset clone", 1, true) then ataxia_defencePrioForget() end -- the clone brings another list, and no line of it
	for part in cmd:gmatch("curing priority defence ([%w ]+)") do
		for def, prio in part:gmatch("(%a+) (%d+)") do
			if tonumber(prio) ~= 0 and ataxiaTemp.defenceZero then ataxiaTemp.defenceZero[def] = nil end
		end
	end
end

-- EVERY switch of ours that the game has not answered yet, oldest first (2026-12-25). It was ONE mark, and the first 815 line
-- took it. classDetect sends two switches inside one round trip (ours/2026-12-17_194826_Arcturus.log: `normal` at 19:50:18.255,
-- `alchemist` at .309, the line for `normal` at .351), so our own first line counted as a stranger's: the defence list went out
-- once more, and the priorities (ataxia/002 ataxia_prioSwitchSeen) followed a set that we had left. The game answers in the order
-- of the commands: a line takes the oldest mark of its name, and the marks before that one got no answer and go too.
local SWITCH_ROUND_TRIP = 3 -- s: an older mark without an answer is a switch that the game refused, not one on its way

local function switchMarks()
	ataxiaTemp = ataxiaTemp or {}
	local marks = ataxiaTemp.switchExpect
	if type(marks) ~= "table" or marks.to then marks = {} end -- the one mark of an older package
	while marks[1] and epoch() - marks[1].at >= ataxia_SWITCH_MARK_SECS do table.remove(marks, 1) end
	ataxiaTemp.switchExpect = marks
	return marks
end

function ataxia_expectSwitch(name)
	local marks = switchMarks()
	ataxiaTemp.switchCount = (ataxiaTemp.switchCount or 0) + 1
	-- `batch`: the last restores that left before this switch (002). Their answers come before its line.
	marks[#marks + 1] = { to = tostring(name or ""):lower(), at = epoch(), n = ataxiaTemp.switchCount,
		batch = ataxiaPrioSets and ataxiaPrioSets.batchSeq or 0 }
end

-- Is a switch of ours on its way? `after`, `upTo`: only those with a number (ataxiaTemp.switchCount) in that range.
function ataxia_switchesDue(after, upTo)
	for _, mark in ipairs(switchMarks()) do
		if mark.n > (after or 0) and mark.n <= (upTo or math.huge) and epoch() - mark.at < SWITCH_ROUND_TRIP then return true end
	end
	return false
end

-- Trigger 844, "You have no such set.": the game's other answer. It names no set, so it belongs to the oldest switch.
function ataxia_switchRefused()
	local mark = table.remove(switchMarks(), 1)
	if mark and ataxia_decision then
		ataxia_decision("curing", "refused " .. mark.to, "the game has no curing set of that name: the set before it stays")
	end
	return mark and mark.to or nil
end

-- The answer to a later command of ours is here, so our switches up to number `n` are over: answered, or refused.
function ataxia_switchesOver(n)
	local marks = switchMarks()
	while marks[1] and marks[1].n <= (n or 0) do table.remove(marks, 1) end
end

-- The profile is `away` (the server was on another set), and now the game names the bash set: the server is on it.
local function bashSettled(name)
	local s = ataxia and ataxia.settings and ataxia.settings.bashcuring
	if not (s and s.active and s.away) then return end
	if name ~= tostring(s.setname or "bash"):lower() then return end
	s.away = nil
	if ataxia_decision then ataxia_decision("curing", "settle " .. name, "the game names the bash set: the profile is not away") end
end

-- Returns "ours" (a mark took the line), "debounced", "reapplied" or "no list".
function ataxia_switchLineSeen(name)
	ataxiaTemp = ataxiaTemp or {}
	name = tostring(name or ""):lower()
	local now = epoch()
	ataxia_defencePrioForget() -- another set, another list
	bashSettled(name)
	for _, mark in ipairs(switchMarks()) do
		if mark.to == name then
			-- The player typed a switch to the same set just before ours: this is that one's line, because the restores that left
			-- with ours have no answer yet. They are carried out in the new set (002 landedIn), and our line is still to come.
			if ataxia_prioBatchDue and ataxia_prioBatchDue(mark.batch) then break end
			ataxia_switchesOver(mark.n)
			return "ours"
		end
	end
	local last = ataxiaTemp.switchReapplied
	if last and last.to == name and now - last.at < 1 then return "debounced" end
	ataxiaTemp.switchReapplied = { to = name, at = now }
	-- The PvE list belongs to the bash set alone, and only while the profile holds it (deffing/008 ataxia_pveListOn).
	-- Otherwise nil: the re-apply's own basher rule decides, as classDetect's does.
	local s = ataxia and ataxia.settings and ataxia.settings.bashcuring
	local onBash = s and name == tostring(s.setname or "bash"):lower()
	local pve = (onBash and ataxia_pveListOn and ataxia_pveListOn() == true) and true or nil
	local n, why = nil, "ataxia_reapplyDefencePriorities is not loaded"
	if ataxia_reapplyDefencePriorities then n, why = ataxia_reapplyDefencePriorities(pve) end
	if ataxia_decision then
		ataxia_decision("curing", n and ("reapply " .. name) or nil,
			n and "a curing set switch we did not send: the set brings its own defence list"
			or ("a switch we did not send, no list written: " .. tostring(why)))
	end
	return n and "reapplied" or "no list"
end

-- Every command we send, as words with a time: a defence name we typed ourselves is not a stale list's.
function ataxia_defenceSent(cmd)
	if type(cmd) ~= "string" then return end
	ataxiaTemp = ataxiaTemp or {}
	local r, now = ataxiaTemp.recentSent or {}, epoch()
	ataxiaTemp.recentSent = r
	for w in cmd:lower():gmatch("%a+") do r[w] = now end
	zeroEndsBy(cmd:lower())
	if cmd:lower():find("curingset new ", 1, true) and ataxia_curingsetMade then ataxia_curingsetMade() end
end
ataxiaTemp = ataxiaTemp or {}
if ataxiaTemp.defenceSentHandler and killAnonymousEventHandler then pcall(killAnonymousEventHandler, ataxiaTemp.defenceSentHandler) end
ataxiaTemp.defenceSentHandler = nil
if registerAnonymousEventHandler then
	ataxiaTemp.defenceSentHandler = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) ataxia_defenceSent(cmd) end)
end

-- Is `name` a defence that our CURRENT class does not have (a stale list of another class)? A plain word that is also
-- ours (shield, speed, rebounding) or in no class table never counts.
local function isForeignDefence(name)
	if buildDefsTable then pcall(buildDefsTable) end
	if sortedDefenceShow and not (ataxiaTables and ataxiaTables.classDefences) then pcall(sortedDefenceShow) end
	local mine = ((gmcp and gmcp.Char and gmcp.Char.Status and gmcp.Char.Status.class) or ""):lower()
	local universal = { curatives = true, shared = true, tattoos = true, endgame = true }
	local other = false
	for className, tbl in pairs((ataxiaTables and ataxiaTables.classDefences) or {}) do
		local has = tbl[name] ~= nil
		if not has then
			for _, v in pairs(tbl) do if v == name then has = true break end end
		end
		if has then
			if universal[className] or className == mine then return false end
			other = true
		end
	end
	return other
end

-- Trigger 816: `I cannot fathom the meaning of "x".` and `I'm sorry, I don't know what "x" does.` Returns true when
-- this line completed a burst and the list was reset.
function ataxia_defenceSpamLine(name)
	ataxiaTemp = ataxiaTemp or {}
	name = tostring(name or ""):lower()
	if name == "" then return false end
	local now = epoch()
	local sentAt = (ataxiaTemp.recentSent or {})[name]
	if sentAt and now - sentAt <= ataxia_SPAM_WINDOW then return false end -- we typed it ourselves
	if not isForeignDefence(name) then return false end
	local t = ataxiaTemp.defenceSpam or { hits = {}, resets = {} }
	ataxiaTemp.defenceSpam = t
	if t.cooldownUntil and now < t.cooldownUntil then return false end
	local kept = {}
	for _, at in ipairs(t.hits) do
		if now - at <= ataxia_SPAM_WINDOW then kept[#kept + 1] = at end
	end
	kept[#kept + 1] = now
	t.hits = kept
	if #kept < ataxia_SPAM_LINES then return false end
	t.hits, t.cooldownUntil = {}, now + ataxia_SPAM_COOLDOWN
	local resets = {}
	for _, at in ipairs(t.resets) do
		if now - at < ataxia_SPAM_CAP_SECS then resets[#resets + 1] = at end
	end
	t.resets = resets
	if #resets >= ataxia_SPAM_CAP then
		-- Two resets did not stop it: the list is not the cause, or the game refuses the reset. Say so once.
		if not t.capNoted then
			t.capNoted = true
			if ataxiaEcho then ataxiaEcho("Defence list reset twice in " .. ataxia_SPAM_CAP_SECS .. " s and the game still says it does not know \""
				.. name .. "\": no more resets; check the curing set by hand.") end
			if ataxia_decision then ataxia_decision("curing", nil, "defence list reset cap reached, last name " .. name) end
		end
		return false
	end
	t.capNoted = nil
	resets[#resets + 1] = now
	local pve = (ataxia_pveListOn and ataxia_pveListOn() == true) and true or nil
	local n
	if ataxia_reapplyDefencePriorities then n = ataxia_reapplyDefencePriorities(pve) end
	-- The re-apply sends the reset itself; with no defup profile it writes nothing, so reset here.
	if not n then ataxia_sendCuringPriority("curing priority defence list reset", false) end
	local why = #kept .. " unknown-defence lines in " .. ataxia_SPAM_WINDOW .. " s (last: " .. name
		.. "): the set held another class's list. Reset, then ours"
	if ataxiaEcho then ataxiaEcho("Defence list of the curing set was stale: reset" .. (n and " and re-applied." or ".")) end
	if ataxia_decision then ataxia_decision("curing", "defence list reset", why) end
	return true
end

function addToDefup(defence)
	if not ataxia.settings or not ataxia.settings.defences then return end
	local cur = ataxia.settings.defences.current
	if cur == "" then
		ataxiaEcho("Not currently in a defup profile. Please fix it.")
		return
	end

	if ataxia_defenceTakesPriority and not ataxia_defenceTakesPriority(defence) and not select(2, ataxia_defenceRaisedBy(defence)) then
		ataxiaEcho("Not added: the game takes no curing priority for "..defence..". "..(ataxia_defenceRaisedBy(defence)))
	elseif not ataxia.settings.defences.defup[cur][defence] then
		ataxia.settings.defences.defup[cur][defence] = true
		ataxiaEcho(defence.." has been added to the "..cur.." defup profile.")
	else
		ataxiaEcho(defence.." is already in the "..cur.." defup profile.")
	end
end

-- The game refuses a curing priority for some defences (deffing/002), so it cannot keep them up. Until v4.7.806 [K] and `keepadd` said
-- "added to keepup" for them, and nobody raised them again. Says so and returns true; a [K] that is set already can be taken off.
local function cannotKeep(defence)
	if not ataxia_defenceTakesPriority or ataxia_defenceTakesPriority(defence) then return false end
	local text, defup = ataxia_defenceRaisedBy(defence)
	ataxiaEcho("The game cannot keep "..defence.." up for us: it takes no curing priority for it. "..text)
	return true, defup
end

function addToKeepup(defence)
	if not ataxia.settings or not ataxia.settings.defences then return end
	local cur = ataxia.settings.defences.current
	if cur == "" then
		ataxiaEcho("Not currently in a defup profile. Please fix it.")
		return
	end

	local cannot, defup
	if not ataxia.settings.defences.keepup[cur][defence] then cannot, defup = cannotKeep(defence) end
	if cannot then
		if defup then ataxia.settings.defences.defup[cur][defence] = true end
	elseif not ataxia.settings.defences.keepup[cur][defence] then
		ataxia.settings.defences.defup[cur][defence] = true
		ataxia.settings.defences.keepup[cur][defence] = true
		ataxiaEcho(defence.." has been added to the "..cur.." keepup profile.")
		ataxia_sendCuringPriority("curing priority defence "..defence.." 25")
	else
		ataxiaEcho(defence.." is already in the "..cur.." keepup profile.")
	end
end

function toggleKeepup(defence, option)
	if not ataxia.settings or not ataxia.settings.defences then return end
	local cur = ataxia.settings.defences.current
	if cur == "" then
		ataxiaEcho("Not currently in a defup profile. Please fix it.")
		return
	end

	if (option == true or option == nil and not ataxia.settings.defences.keepup[cur][defence]) and cannotKeep(defence) then
		return
	elseif option == nil then
		if not ataxia.settings.defences.keepup[cur][defence] then
			ataxia.settings.defences.keepup[cur][defence] = true
			ataxiaEcho(defence.." has been added to the "..cur.." keepup profile.")
		else
			ataxia.settings.defences.keepup[cur][defence] = nil
			ataxiaEcho(defence.." has been removed to the "..cur.." keepup profile.")
		end
	elseif type(option) == "boolean" then
		ataxia.settings.defences.keepup[cur][defence] = (option == true and true or nil)
		ataxiaEcho((option == true and "Added" or "Removed").." "..defence.." "..(option == true and "to" or "from").." the "..cur.." keepup profile.")
	else
		ataxiaEcho("Toggling must be either true, or false, for defences.")
	end
end

function gotDef()
	if not ataxia.settings or not ataxia.settings.defences then return end
	local def = trueDef(gmcp.Char.Defences.Add.name)
	local cur = ataxia.settings.defences.current

	if not def:find("parrying") and not ataxiaBasher.enabled then
		cecho("\n<green>+ ( def <NavajoWhite>"..def:lower().."<green> ) +")
	end
	ataxia.defences[def:lower()] = true
	-- The Magi reflection stand (basher/017) believes a reflection stands on this, never on its cast.
	if def:lower() == "reflections" and ataxiaBasher_magiReflectionUp then pcall(ataxiaBasher_magiReflectionUp) end
	if gmcp.Char.Defences.Add.desc then
		ataxia.defenceDescs = ataxia.defenceDescs or {}
		ataxia.defenceDescs[gmcp.Char.Defences.Add.name:lower()] = gmcp.Char.Defences.Add.desc
	end

	if cur ~= "" and not def:find("parrying") and not def:find("blocking") then
		if not ataxia.settings.defences.keepup[cur][def] and not ataxiaBasher.enabled
		   and (not ataxia_defenceTakesPriority or ataxia_defenceTakesPriority(def:lower()))
		   and not ataxia_defenceIsZero(def:lower()) then
			ataxia_sendCuringPriority("curing priority defence "..def:lower().." reset", false)
		end
    
    -- A shield of ours does NOT put paralysis and slickness at 25 for 1.4 s any more (the `parshield` swap, gone here in
    -- 2026-12-18; a tumble still does it, misc_alerts/004). It counted on a shield that holds. OURS, 41 shields in our fight logs:
    -- it stood 1.67 s at the median and 18 of them broke inside 1.5 s, and 13 herbs went to another affliction while we were
    -- paralysed. Paralysis shuts the tree, the class cure and the way out, so it stays first.
    if def == "alertness" then
      enableTrigger("Alertness Tracking")
    end
	end
end

function lostDef()
	local def = gmcp.Char.Defences.Remove
	if def[1] == "hyperfocus" then
		ataxiaEcho("No longer hyperfocusing a limb.")
  elseif def[1] == "alertness" then
    disableTrigger("Alertness Tracking")
  elseif def[1] == "prismatic" and ataxiaTemp.lyreMode then
    send("curing on",false)
    local sp = ataxia.settings.separator 
    send("queue addclear free stand"..sp.."curing off"..sp.."strum lyre",false)
	elseif not ataxiaBasher.enabled then
		cecho("\n<red>- ( def <NavajoWhite>"..def[1]:lower().."<red> ) -")
		if def[1]:lower() == "speed" then
			ataxia_boxEcho("BEWARE OF AEON - SPEED HAS BEEN STRIPPED", "NavajoWhite:a_darkmagenta")
		end
	end
	ataxia.defences[def[1]:lower()] = nil
	if def[1]:lower() == "reflections" and ataxiaBasher_magiReflectionDown then pcall(ataxiaBasher_magiReflectionDown) end
	ataxiaTemp.lokiCheck = true
	-- Revealed: Darkwalker's concealment stamp no longer stands (basher/002, v4.7.408).
	if def[1]:lower() == "hiding" then ataxiaTemp.serpentConcealAt = nil end
	-- FURY ran out ("You suddenly lose the fury in your eyes.", 45 min 15 s after each raise, OURS, 2026-12-21, twice): the keeper of
	-- Fury of Ages (basher/002 ataxiaBasher_infFury) believed its own flag and raised it no more (13 min 47 s without it). infFuryAt stays: its
	-- 30 s hold also stands after our own `fury off`.
	if def[1]:lower() == "fury" then ataxiaTemp.infFuryOn, ataxiaTemp.infFuryOurs = nil, nil end

end

function defenceList()
	local defs = gmcp.Char.Defences.List
	ataxia.defences = {}
	ataxia.defenceDescs = ataxia.defenceDescs or {} -- reference: server's description per defence (Char.Defences.desc)

	for _, def in pairs(defs) do
		ataxia.defences[def.name:lower()] = true
		if def.desc then ataxia.defenceDescs[def.name:lower()] = def.desc end
	end
end

registerAnonymousEventHandler("gmcp.Char.Defences.List", "defenceList")
registerAnonymousEventHandler("gmcp.Char.Defences.Add", "gotDef")
registerAnonymousEventHandler("gmcp.Char.Defences.Remove", "lostDef")

-- Avoid defence type management
-- Valid types: physical, mental, arcane, aoe
function setAvoidType(avoidType)
  local validTypes = {physical = true, mental = true, arcane = true, aoe = true}
  avoidType = avoidType and avoidType:lower() or "physical"

  if not validTypes[avoidType] then
    ataxiaEcho("Invalid avoid type. Valid options: physical, mental, arcane, aoe")
    return false
  end

  ataxia.settings.avoidType = avoidType
  ataxiaTemp = ataxiaTemp or {}
  ataxiaTemp.avoidChange = true -- the next defup sends it although AVOID is up
  buildDefsTable()  -- Rebuild tables with new avoid type
  ataxiaEcho("Avoid type set to: " .. avoidType:upper())
  ataxiaEcho("Use 'defup' to apply the new setting.")
  return true
end

function getAvoidType()
  return ataxia.settings.avoidType or "physical"
end

-- AVOID <type> (ABADMIN 3260: balance and equilibrium, a change once every 30 s). SSC takes no priority for it, so we raise it: 15 s after a
-- login, and on every defup whose profile has it. A death takes it (four of our fight logs, `-def avoid`), and until v4.7.804 it stayed
-- down until the next login. Returns true when it was sent, else false and why.
-- A bashing round (`queue addclearfull`) wipes a waiting AVOID, so with denizens here the basher goes first and we look again in 31 s. A
-- send that did not bring it up is tried three times in all.
function ataxia_raiseAvoid(try)
  ataxiaTemp = ataxiaTemp or {}
  try = try or 1
  if ataxiaTemp.avoidTimer then killTimer(ataxiaTemp.avoidTimer); ataxiaTemp.avoidTimer = nil end
  if ataxia.defences and ataxia.defences.avoid and not ataxiaTemp.avoidChange then return false, "it is up" end
  if ataxia_pveSkipsDefence and ataxia_pveSkipsDefence("avoid") then return false, "PvE keep-list" end
  local function later(n)
    ataxiaTemp.avoidTimer = tempTimer(31, function() ataxiaTemp.avoidTimer = nil; ataxia_raiseAvoid(n) end)
  end
  if ataxiaBasher and ataxiaBasher.enabled and ataxiaBasher_validTargets and (tonumber(ataxiaBasher_validTargets()) or 0) > 0 then
    later(try)
    return false, "the basher fights: looked at again in 31 s"
  end
  local t = (getEpoch and getEpoch()) or os.time()
  local at = tonumber(ataxiaTemp.avoidSentAt)
  if at and t - at >= 0 and t - at < 30 then later(try); return false, "sent less than 30 s ago" end
  ataxiaTemp.avoidSentAt, ataxiaTemp.avoidChange = t, nil
  if try < 3 then later(try + 1) end
  send("queue add freestand avoid " .. getAvoidType(), false)
  return true
end

-- METABOLISE <affliction> (Avoidance, ABADMIN 3275, 3.00s of equilibrium): a second delivery of
-- that affliction from a DIFFERENT player within ~2s is resisted. Players only.
-- It is NOT a defence -- DEF does not list it, so SSC cannot keep it and GMCP never reports it.
-- We send it ourselves: on every defup (all profiles, all classes) and at login, in PvP only
-- (ataxia_metaboliseSkip below, v4.7.708).
-- Confirmed by "You begin to focus upon advanced metabolisation of the <aff> affliction."
-- (trigger 786). Whether death clears it is unknown, so it is re-asserted, never trusted.
ataxiaTemp = ataxiaTemp or {}
ataxia_METABOLISE_THROTTLE = 10

function ataxia_metaboliseAff()
  local aff = ataxia.settings and ataxia.settings.metaboliseAff
  if aff == false then return nil end
  if type(aff) ~= "string" or aff == "" then return "paralysis" end
  return aff
end

-- PvP only (v4.7.708): ABADMIN 3275 "This ability only works against players as of this time". No send while
-- the basher runs, in the tower or during gowade (ataxiaTemp.goWade); `metabolise <aff>` typed by hand still sends.
function ataxia_metaboliseSkip(why)
  if why == "set" or why == "attacked" then return nil end -- typed by hand, or a player attacks us (deffing/008)
  local pve, reason = false, nil
  if ataxia_pveMode then pve, reason = ataxia_pveMode() end
  if not pve and ataxiaTemp and ataxiaTemp.goWade then pve, reason = true, "gowade prepares a wade" end
  if pve then return "PvE (" .. tostring(reason) .. "): METABOLISE works only against players (ABADMIN 3275)" end
  return nil
end

function ataxia_metabolise(why)
  local aff = ataxia_metaboliseAff()
  if not aff then return false end
  local skip = ataxia_metaboliseSkip(why)
  if skip then
    if ataxia_pveNote then ataxia_pveNote("metabolise", skip) end
    ataxiaTemp.metaboliseOwed = true -- sent once when PvE ends (deffing/008 ataxia_pveEnded)
    return false
  end
  ataxiaTemp.metaboliseOwed = nil
  local now = getEpoch()
  local last = ataxiaTemp.metaboliseSentAt
  if last and now - last >= 0 and now - last < ataxia_METABOLISE_THROTTLE then return false end
  ataxiaTemp.metaboliseSentAt = now
  send("queue add eq metabolise " .. aff, false)
  return true
end

function ataxia_metaboliseConfirmed(aff)
  aff = (aff or ""):lower()
  ataxiaTemp.metabolised = aff
  ataxiaTemp.metabolisedAt = getEpoch()
  ataxiaEcho("Metabolising " .. aff .. ".")
end

function ataxia_setMetabolise(arg)
  arg = arg and arg:lower() or nil
  if arg == nil or arg == "" then
    local aff = ataxia_metaboliseAff()
    local got = ataxiaTemp.metabolised
    ataxiaEcho("Metabolise: " .. (aff or "OFF")
      .. (aff and (got == aff and " (confirmed)" or " (not confirmed this session)") or ""))
    return
  end
  if arg == "off" then
    ataxia.settings.metaboliseAff = false
    ataxiaEcho("Metabolise OFF -- defup will no longer send it.")
    return
  end
  ataxia.settings.metaboliseAff = arg
  ataxiaTemp.metaboliseSentAt = nil
  ataxiaEcho("Metabolise set to: " .. arg:upper())
  ataxia_metabolise("set")
end