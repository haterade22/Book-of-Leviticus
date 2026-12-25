--[[mudlet
type: script
name: Queue Scanning
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- OUR WINDOW. The run line opens "Affs Post Queue - Gated" (the recorders of our strikes) and a prompt shuts it (318). Mudlet
-- splits a `;` chain, so only its first command is queued: the strikes behind it land after that prompt, and until 2026-12-24
-- no recorder saw them. OURS, 25 Monk, knight and Alchemist fights: 371 afflictions recorded before the prompt, 66 of our own
-- lost after it, 63 of them within 0.11 s of the run line and the last 1.03 s after it. So a prompt shuts only a window this old.
ataxia_WINDOW_HOLD = 1.2
function ataxia_ourWindow()
	local at = ataxiaTemp and ataxiaTemp.windowOpenedAt
	return at ~= nil and getEpoch() - at < ataxia_WINDOW_HOLD
end

function queue_Scan(stuff)
	instillAff = instillAff or "none"
  ataxiaTemp.hitCount = 0
	moonAff = false
  lastLimbAttack = nil
	-- We expect a round sent by alias to show the alias name here; the checks below read the chain (ataxia/003).
	if ataxia_roundRan then stuff = ataxia_roundRan(stuff) end
	local queueStuff = stuff
	local smallStuff = stuff:lower()
	deleteFull()
  enableTrigger("Affs Post Queue - Gated")
	ataxiaTemp.windowOpenedAt = getEpoch()
	
	-- No Monk hook here: strike tracking lives in triggers 563-587 and the shikudo/010 strike ledger, and the effect lines
	-- ("3rd Person Shikudo") are read at all times, for each class: an ally's staff hits our target too.
	
	-- The queued Extispicy dissect ran: release the basher (class_things/005).
	if ataxiaTemp.dissectHold and smallStuff:find("^dissect ") and ataxia_extispicyRan then
		ataxia_extispicyRan()
	end

	if ataxiaTemp.butchering and ataxiaTemp.toButcher then
		table.remove(ataxiaTemp.toButcher, 1)
		if ataxiaTemp.toButcher[1] then
			send("queue addclear free butcher "..ataxiaTemp.toButcher[1].." for reagent",false)
			ataxiaEcho(#ataxiaTemp.toButcher.." corpses left to butcher.")
		else
			ataxiaEcho("Butchering is complete!")
			ataxiaTemp.butchering = nil
		end
	end
  
  if smallStuff:find("trace") and ataxia_isClass("Pariah") then
    tempLastLogograph = smallStuff:match("trace (%w+)")
    tempTimer(0.3, [[ tempLastLogograph = nil ]] )
    if not smallStuff:find("swarm") then
      noSwarm = true
    else
      noSwarm = false
    end
  end
  
  if smallStuff:find("overcharge") then
    sylvan_overcharge = true
  end
  
	if smallStuff:find("moon") then
		local moons = {"stupidity", "masochism", "hallucinations", "hypersomnia", "confusion", "epilepsy","claustrophobia", "agoraphobia"}
		for _, aff in pairs(moons) do
			if smallStuff:find(aff) then
				moonAff = aff
				break
			end
		end
	end
	
	if ataxia_isClass("bard") then
    if smallStuff:find(ataxia.bardStuff.instrument) then
		  bardNeedRapierWield = true
    end
    if smallStuff:find("percussia") then
      ataxiaTemp.percussiaTiming = smallStuff:match("play percussia (%d+)")
    end
	end
	
	if smallStuff:find("curse") and not ataxiaBasher.enabled then
		local tar, curseAff = smallStuff:match("curse (%w+) (%w+)")
		ataxiaTemp.curse = curseConvert(curseAff)
	elseif smallStuff:find("curse") and ataxiaBasher.enabled then
		ataxiaTemp.canJinx = true
	elseif smallStuff:find("jinx") and ataxiaBasher.enabled then
		ataxiaTemp.canJinx = false
	end
	if smallStuff:find("blight") then
		local tar, curseAff = smallStuff:match("curse (%w+) (%w+)")
		ataxiaTemp.curse = curseConvert(curseAff)
	end
	if smallStuff:find("coagulation") then
		ataxiaTemp.coagulateAff = smallStuff:match("coagulation (%w+)")
	end
	if smallStuff:find("swiftcurse") then
		ataxiaTemp.swiftcurse = true
	else
		ataxiaTemp.swiftcurse = false
	end
	
	if smallStuff:find("deadeyes") and not ataxiaBasher.enabled then
		local tar, done, dtwo = smallStuff:match("deadeyes (%w+) (%w+) (%w+)")
		ataxiaTemp.deadeyesOne = curseConvert(done)
		ataxiaTemp.deadeyesTwo = curseConvert(dtwo)
	end
  
  if smallStuff:find("imbibe") then
    local imb = smallStuff:match("imbibe (%w+)")
    ataxiaTemp.imbibeAff = venom_to_aff(imb)
  end
	
	-- Our queued INUNDATE ran: the humour is drained (class_things/006; the game's own line is not captured yet). Since
	-- wave B3 the Alchemist round runs as one alias, so the INUNDATE can be any command of the chain.
	if smallStuff:find("inundate ", 1, true) and alchemistGroup and alchemistGroup.onInundateRan then
		alchemistGroup.onInundateRan(smallStuff)
	end

	if smallStuff:find("truewrack") then
		local tar, t1, t2 = smallStuff:match("truewrack (%w+) (%w+) (%w+)")
		ataxiaTemp.truewrackOne = t1
		ataxiaTemp.truewrackTwo = t2
	elseif smallStuff:find("wrack") then
		local tar, aff = smallStuff:match("wrack (%w+) (%w+)")
		ataxiaTemp.wrackAff = aff
	end
	
	if smallStuff:find("suggest") then
		local tar, suggest = smallStuff:match("suggest (%w+) (%w+)")
		ataxiaTemp.suggestAff = suggest
	end
	
	if smallStuff:find("sketch") and runeTarget then
		if smallStuff:find("jera") then
			send("queue addclear free sketch berkana on "..runeTarget,false)
		elseif smallStuff:find("berkana") then
			send("queue addclear free sketch algiz on "..runeTarget,false)
		else
			runeTarget = nil
			ataxia_Echo("Rune sketching complete.")
		end
	end
	
	if ataxiaTemp.propagating then
		local part, prop = smallStuff:match("propagate (%w+) with (%w+)")
		ataxiaTemp.currentProps[part] = prop
		ataxia_nextPropagation()
	end
	
	if ataxiaTemp.doRepeat then
		send("queue addclear free "..ataxiaTemp.doRepeat)
	end
	
	if ataxiaTemp.repeatOffence and not ataxiaTemp.doRepeat then
		enableTrigger("Repeat Offence")
	end
end

function rTabSize(tab)
	local size = 0
	for i,v in pairs(tab) do
		size = size + 1
	end
	return size
end