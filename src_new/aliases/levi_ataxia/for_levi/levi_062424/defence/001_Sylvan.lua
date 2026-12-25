--[[mudlet
type: alias
name: Sylvan
hierarchy:
- Levi_Ataxia
- Combat
- Defence
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^sy(l|ll)$
command: ''
packageName: ''
]]--

-- `syl`: both damaged legs are not cured (a swap, 26); `syll`: they go back to the set's own value (2026-12-24: a raw
-- send, and the 26 then counted as the player's own).
if matches[2] == "l" then
	local sent, why = ataxia_sendPrioSwap("curing priority damagedrightleg 26;curing priority damagedleftleg 26", false, true)
	if why == "held" then
		ataxiaEcho("The curing priorities of this set are not read yet: both legs are parked as soon as they are.")
	elseif not sent then
		ataxiaEcho("Not now: the bash curing set is on, or the active set is not known yet.")
	end
else
	ataxia_restorePrio("damagedrightleg")
	ataxia_restorePrio("damagedleftleg")
end
