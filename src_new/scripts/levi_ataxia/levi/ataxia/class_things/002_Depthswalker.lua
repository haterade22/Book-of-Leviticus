--[[mudlet
type: script
name: Depthswalker
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- System-related
- Class Things
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

ataxiaTables.depthswalker = {
		usedPreempt = false,
		canPreempt = true,
		age = 0,
		wordBal = true,
		causalityBal = true,
		-- The words that AB TERMINUS showed stay over a new import of the package: only a login or a change of class asks for them again.
		abilities = ataxiaTables.depthswalker and ataxiaTables.depthswalker.abilities or nil,
	}
	

function ataxia_depthswalkerReset()
	ataxiaTables = ataxiaTables or {}
	ataxiaTables.depthswalker = {
		usedPreempt = false,
		canPreempt = true,
		age = 0,
		wordBal = true,
		causalityBal = true,
	}
	
	updating_terminus_abilities = true
	-- CONFIG PAGELENGTH is the player's own setting (2026-12-24), so we do not change it: we answer each page (ataxia_readPages, 038).
	-- Leviticus keeps his 60. The login asks twice and the second answer has pages too, so the questions are counted: the last row of the
	-- last answer ends the reader (ataxia_terminusRead, trigger depthswalker/003), and a page of the player's own HELP is the player's.
	ataxiaTemp.terminusAsked = (tonumber(ataxiaTemp.terminusAsked) or 0) + 1
	ataxia_readPages("terminus", 10, function()
		ataxiaTemp.terminusAsked = nil
		if not updating_terminus_abilities then return end
		updating_terminus_abilities = false -- else a typed AB TERMINUS stays hidden
		ataxiaEcho("The answer to AB TERMINUS did not come to its end, so I may not know all your words. I ask again at the next login.")
	end)
	if ataxia_isMaintainer() then
		sendAll("config pagelength 200", "Ab terminus", "config pagelength 60",false)
	else
		send("ab terminus", false)
	end
end

-- The last row of one answer. True when no other answer of ours is on its way.
function ataxia_terminusRead()
	local left = (tonumber(ataxiaTemp.terminusAsked) or 0) - 1
	ataxiaTemp.terminusAsked = left > 0 and left or nil
	if left > 0 then return false end
	ataxia_pagesRead("terminus")
	return true
end

function haveWord(word)
	if ataxiaTables.depthswalker.abilities and ataxiaTables.depthswalker.abilities[word:lower()] then
		return true
	else
		return false
	end
end

function getAgeColour()
	local num = ataxiaTables.depthswalker.age
	local col = "DimGrey"
	if num <= 250 then
		col = "DimGrey"
	elseif num <= 400 then
		col = "yellow"
	elseif num <= 600 then
		col = "orange"
	else
		col = "red"
	end
	return col
end