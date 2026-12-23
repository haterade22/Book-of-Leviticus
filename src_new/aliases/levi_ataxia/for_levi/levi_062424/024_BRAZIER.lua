--[[mudlet
type: alias
name: BRAZIER
hierarchy:
- Levi_Ataxia
- General
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^tb$
command: ''
packageName: ''
]]--

-- Not at someone who stands here: "That person is already here." cost 0.85 s of equilibrium and the CLEARQUEUE our round
-- (OURS, 2026-12-22_175548_Minkai.log 17:56:35.901; he was tumbling and still in the room). The room list can be old, so a
-- second `tb` within 3 s goes out.
ataxiaTemp = ataxiaTemp or {}
local asked = ataxiaTemp.brazierAsked
if ataxia and type(ataxia.playersHere) == "table" and table.contains(ataxia.playersHere, target)
  and not (asked and asked.who == target and getEpoch() - asked.at < 3) then
  ataxiaTemp.brazierAsked = { who = target, at = getEpoch() }
  leviEcho("fight", "<white>" .. target .. "<grey>: <goldenrod>STILL HERE<grey> -- no brazier (it costs equilibrium and clears our queue). Type <cyan>tb<grey> again to send it.")
  return
end
ataxiaTemp.brazierAsked = nil
send("clearqueue all;touch brazier "..target)
