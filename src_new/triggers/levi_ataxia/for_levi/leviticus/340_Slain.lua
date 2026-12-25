--[[mudlet
type: trigger
name: Slain
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Basher
- Bashing
- Basher Lines
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'no'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 0
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: ^You have slain (.+), retrieving the corpse.$
  type: 1
- pattern: ^The acid has burned through \w+ skull and into \w+ brain, and \w+ dies screaming \w+ pain\.$
  type: 1
]]--

if ataxiaBasher_bloodshieldKill then pcall(ataxiaBasher_bloodshieldKill) end -- a kill keeps the Blood Maiden's cloak full (basher/001)
if ataxiaWades then ataxiaWades.onKill(matches[2]) end  -- the wade log (mnemosyne/020)
local dead = ataxia_corpseId and ataxia_corpseId(matches[2]) or nil -- the dead one's own id (update_stuff/003); nil = our target stands in for it
if ataxiaTargetPrio and matches[2] then pcall(ataxiaTargetPrio.onSlain, matches[2], dead) end  -- its kill damage (basher/023)

-- 2026-12-14: a room an escape left this denizen in ranks as cleared again (mnemosyne/009 S.onSlain).
do
	local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
	if SW and SW.onSlain and (dead or target) ~= nil then pcall(SW.onSlain, dead or target, matches[2], nil, dead ~= nil) end
end

if type(target) == "number" and ataxiaBasher.enabled then
	local ours = dead == nil or dead == target -- another one died: our target's shield and health stay as they are
	bashConsoleEcho("target", (dead or target).." slain!")
	if not ataxiaBasher.manual then
		deleteFull()
	end
	bashStats.slain = bashStats.slain + 1
	if ours then ataxiaBasher.shielded = false end
	if ataxiaTemp.canJinx then
		ataxiaTemp.canJinx = false
	end
	
	if ours then ataxiaTemp.mobhealth = 0 end

	-- Rage-Fuelled is armed by its own captured line (mnemosyne/137), not inferred from a kill.

	-- FAMINE (v4.7.333): the affix feeds hunger off damage taken, so the upkeep runs on the room's
	-- own clock rather than on a boon being held. No-op unless the affix is up. A kill is the right
	-- moment twice over -- a corpse exists, and the fight is ending rather than peaking. With
	-- Obligate Carnivore it eats the corpse we have just been handed, never the horn (v4.7.661; the
	-- separate corpse top-up that ran before it is gone, misc_scripts/022). Healing Metabolism does
	-- not use the kill since v4.7.452: its SATIATION skill runs off gmcp.Char.Vitals (022).
	if ataxia_famineTopUp then ataxia_famineTopUp() end
	-- ALCHEMIST EXTISPICY: dissect the rat corpse we were just handed (class_things/005).
	if ataxia_extispicyOnKill then ataxia_extispicyOnKill(matches[2]) end
end

if ataxiaBasher.enabled and matches[2] then
	-- ataxiaBasher_areaKey(), never gmcp's area: this is the highest-traffic targetList writer
	-- (every kill), and the Mnemosyne boon "Creville's Legacy" (incurable dementia) makes gmcp
	-- name a hallucinated REAL area for the whole climb. Keying here on that would create a bogus
	-- targetList["the Northern Ithmia"], file tower denizens into a genuine hunting list, and
	-- disagree with search_targets (which reads the "" key) -- so nothing would ever be targeted.
	local area = ataxiaBasher_areaKey()
	ataxiaBasher.targetList = ataxiaBasher.targetList or {}
	if not ataxiaBasher.targetList[area] then
		ataxiaBasher.targetList[area] = {}
	end
	if not table.contains(ataxiaBasher.targetList[area], matches[2])
	   and not ataxiaBasher_isOwnDenizen(matches[2])
	   and not (ataxiaBasher_keptOff and ataxiaBasher_keptOff(matches[2])) then -- [R] in `bash room` (basher/001)
		ataxiaBasher_addmob(matches[2])
	end
end
