--[[mudlet
type: script
name: Falcon Cooldowns
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Basher
- Bashing
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

-- Infernal Hyena Maul PVE Trigger
-- Tracks the 30-second cooldown for hyena maul attack in PVE bashing

-- Initialize the cooldown variable if not already set
if ataxiaBasher and ataxiaBasher.hyenaMaulReady == nil then
	ataxiaBasher.hyenaMaulReady = true
end

-- Function to handle hyena attack cooldown.
--
-- The reset is normally line-driven (trigger 368, "You may command your hyena to maul
-- your foes once more."), but a missed line would strand hyenaMaulReady = false FOREVER
-- and we would silently never maul again. So arm a safety timer as well, mirroring the
-- falcon.
--
-- DAEMON JAWS (Mnemosyne boon): "The cooldown for commanding your hyena to maul a denizen
-- is reduced by 66%." The game sends its own ready-line sooner, so the boon needs no help
-- in the normal path -- but the SAFETY timer must shrink to match, or it would be the
-- thing gating us at 30s while the real cooldown is ~10s.
ataxiaBasher.hyenaMaulCooldownSec = ataxiaBasher.hyenaMaulCooldownSec or 30

function ataxiaBasher_hyenaMaulCooldown()
	ataxiaBasher.hyenaMaulReady = false
	if ataxiaTemp and type(ataxiaTemp.petStray) == "table" and ataxiaTemp.petStray.pet == "hyena" then ataxiaTemp.petStray.ordered = getEpoch() end
	local secs = ataxiaBasher.hyenaMaulCooldownSec or 30
	if ataxiaBasher_towerBoon(infDaemonJaws) then secs = secs * 0.34 end -- -66%
	if ataxiaBasher_hyenaMaulTimer then killTimer(ataxiaBasher_hyenaMaulTimer) end
	ataxiaBasher_hyenaMaulTimer = tempTimer(secs, [[ataxiaBasher_hyenaMaulReady()]])
end

-- Function to handle hyena cooldown reset
function ataxiaBasher_hyenaMaulReady()
	ataxiaBasher.hyenaMaulReady = true
	if ataxiaBasher_hyenaMaulTimer then
		killTimer(ataxiaBasher_hyenaMaulTimer)
		ataxiaBasher_hyenaMaulTimer = nil
	end
end

-- Runewarden Falcon Rake PVE cooldown (mirror of the hyena maul above)
-- 'falcon rake <target>' is a free pet attack on a ~30s cooldown. Set false when it
-- fires (or is rejected as still on CD) via trigger 370, reset by the game's
-- "ready again" line via trigger 371. The falconRakeCooldownSec timer is a safety net
-- in case that line is ever missed. Adjust ataxiaBasher.falconRakeCooldownSec to tune.
if ataxiaBasher and ataxiaBasher.falconRakeReady == nil then
	ataxiaBasher.falconRakeReady = true
end
ataxiaBasher.falconRakeCooldownSec = ataxiaBasher.falconRakeCooldownSec or 30

-- FALCONER'S TACTICS (Mnemosyne boon): "The cooldown for commanding your falcon to rake a
-- denizen is reduced by 66%." The Runewarden twin of Daemon Jaws -- the game's own ready
-- line arrives sooner, so the boon needs no help there, but this safety timer must shrink
-- to match or IT becomes the thing gating us at 30s while the real cooldown is ~10s.
-- (AB Rake 3264 confirms the base: "Works on/against: Denizens", "Every 30 seconds".)
function ataxiaBasher_falconRakeCooldown()
	ataxiaBasher.falconRakeReady = false
	if ataxiaTemp then ataxiaTemp.petStray = nil end -- she answered: she is near, no recall is owed
	local secs = ataxiaBasher.falconRakeCooldownSec or 30
	if ataxiaBasher_towerBoon(mnemFalconersTactics) then secs = secs * 0.34 end -- -66%
	if ataxiaBasher_falconRakeTimer then killTimer(ataxiaBasher_falconRakeTimer) end
	ataxiaBasher_falconRakeTimer = tempTimer(secs, [[ataxiaBasher_falconRakeReady()]])
end

function ataxiaBasher_falconRakeReady()
	ataxiaBasher.falconRakeReady = true
	if ataxiaBasher_falconRakeTimer then killTimer(ataxiaBasher_falconRakeTimer); ataxiaBasher_falconRakeTimer = nil end
end

-- A STRAYED PET IS RECALLED WHEN THE FIGHT IS OVER (v4.7.830). "Your falcon is too far away for you to command like that." (trigger 022, and 373 for
-- the hyena) was answered at once, as "free". It is not: FALCON RECALL took 2.97 s of equilibrium (OURS, 2026-12-23 12:37:55.99 to 12:37:59.05),
-- in the middle of the fight that killed us 12 s later. In a hit and run she is not lost either: we stand next door, and she is near
-- again when we go back in. So while a denizen is here or a tactic runs the recall waits; an order that she obeys ends the wait.
-- IT ALSO WAITS FOR BALANCE AND EQUILIBRIUM. Sent without them the game queues it behind the step that waits for the same balance: both ran at
-- 12:37:55.98, and the 2.97 s fell on us in the NEXT room, where the bees came in 0.7 s later. Their attack round then wiped the queued DROP.
-- The whistle ends the wait (trigger 021), not our send: a recall that `queue addclearfull` wiped is sent again after PET_GAP, 3 times at the most.
-- Not in the first look at a room we just entered either (`settling`): followers come in after us. Its free moments are the waits and the boon
-- screen (about 16 s each ripple), so PET_KEEP is longer than a ripple. With the basher off: once, at once, as before.
local PET_LOOK, PET_KEEP, PET_GAP, PET_SENDS = 2, 300, 10, 3 -- s: look again, forget the wait (a refusal starts a new one), two recalls apart; sends
local function petHunting() return ataxiaBasher ~= nil and ataxiaBasher.enabled and true or false end
local function petHeld()
	local M = ataxia and ataxia.mnemosyne
	local n = M and M._denizenCount and M._denizenCount() or 0
	if n > 0 then return n .. " denizen(s) here" end
	local S = ataxiaBasher.inMnemosyne and M and M.swarm
	if S and S.state and S.state ~= "idle" then return "the swarm tactic is " .. tostring(S.state) end
	local v = ataxia and ataxia.vitals or {}
	if v.bal == false or v.eq == false then return "no balance or equilibrium" end
	if ataxiaBasher.inMnemosyne and M and M.explore and (M.explore.moving or M.explore.settling) then return "a step is on its way" end
	return nil
end
-- Returns true when the recall went out, else false and why not.
function ataxiaBasher_petRecallTry()
	ataxiaTemp = ataxiaTemp or {}
	local p, now = ataxiaTemp.petStray, getEpoch()
	if type(p) ~= "table" then return false, "no pet is owed a recall" end
	if now - p.at > PET_KEEP then ataxiaTemp.petStray = nil; return false, "the wait ran out" end
	if not petHunting() then
		ataxiaTemp.petStray = nil
		if p.hunting then return false, "the basher is off now" end
		ataxiaTemp.petFarRecallAt = now
		send(p.pet .. " recall")
		return true
	end
	if (p.sent or 0) >= PET_SENDS then ataxiaTemp.petStray = nil; return false, "no whistle after " .. PET_SENDS .. " recalls" end
	if p.ordered and now - p.ordered > 1 then ataxiaTemp.petStray = nil; return false, "she obeyed an order: she is near" end -- a refusal takes this back
	local held = petHeld()
	local rest = PET_GAP - (now - (tonumber(ataxiaTemp.petFarRecallAt) or 0))
	if not held and rest > 0 then held = "recalled a moment ago" end
	if ataxiaTemp.petStrayTimer then killTimer(ataxiaTemp.petStrayTimer) end
	ataxiaTemp.petStrayTimer = tempTimer(held and PET_LOOK or PET_GAP + 1, function() ataxiaTemp.petStrayTimer = nil; ataxiaBasher_petRecallTry() end)
	if held then return false, held end
	ataxiaTemp.petFarRecallAt, p.sent = now, (p.sent or 0) + 1
	send(p.pet .. " recall") -- trigger 021 drops it and orders it to follow
	if ataxiaEcho then ataxiaEcho("<gold>" .. p.pet .. " strayed<reset> -- recalled, now that it costs no attack.") end
	return true
end
function ataxiaBasher_petStrayed(pet)
	ataxiaTemp = ataxiaTemp or {}
	local now = getEpoch()
	local p = ataxiaTemp.petStray
	if type(p) == "table" then p.ordered = nil end -- the order before this line was refused
	if now - (tonumber(ataxiaTemp.petFarRecallAt) or 0) <= PET_GAP then return false, "recalled a moment ago" end
	if type(p) == "table" and p.pet == pet and ataxiaTemp.petStrayTimer then return false, "the recall waits already" end
	ataxiaTemp.petStray = { pet = pet, at = now, hunting = petHunting() }
	local ok, why = ataxiaBasher_petRecallTry()
	if not ok and ataxiaEcho then ataxiaEcho("<gold>" .. pet .. " strayed<reset> -- the recall costs 3 s of equilibrium, so it waits for the end of the fight (" .. tostring(why) .. ").") end
	return ok, why
end
function ataxiaBasher_petWhistled() if ataxiaTemp then ataxiaTemp.petStray = nil end end -- trigger 021: the recall ran

-- One-time cleanup: remove orphaned permRegexTrigger-created triggers
-- (now handled by permanent triggers 367-369). Can be removed after one session.
for _, name in ipairs({
	"Infernal Hyena Maul Cooldown",
	"Infernal Hyena Maul Ready",
	"Infernal Hyena Maul On Cooldown",
	"Pariah Swarm Devour Cooldown",
	"Pariah Swarm Devour Kill Reset",
	"Pariah Swarm Devour On Cooldown",
	"Pariah Swarm Devour Ready Message",
}) do
	if exists(name, "trigger") > 0 then
		killTrigger(name)
	end
end
