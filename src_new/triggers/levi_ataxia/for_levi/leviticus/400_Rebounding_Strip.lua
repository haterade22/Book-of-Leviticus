--[[mudlet
type: trigger
name: Rebounding Strip
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Remove Afflictions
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
- pattern: ^You call upon Whiirh to empower your staff and strike (\w+), the power of air dispersing \w+ aura of rebounding.$
  type: 1
- pattern: ^(\w+)'s aura of weapons rebounding disappears.$
  type: 1
- pattern: ^A gust of wind strikes (\w+), throwing (\w+) to the ground.$
  type: 1
- pattern: ^You raze (\w+)'s aura of rebounding with .+\.$
  type: 1
- pattern: ^You whip .+ through the air in front of (\w+), to no effect.$
  type: 1
- pattern: ^You try to flay a non-existent aura of rebounding from (\w+).$
  type: 1
- pattern: ^You flay away (\w+)'s aura of rebounding defence\.$
  type: 1
- pattern: ^Your mace ignites in holy flame, burning away (\w+)'s protective aura.$
  type: 1
- pattern: ^You deliver a single, powerful blow against the aura of rebounding surrounding (\w+), fracturing it.$
  type: 1
- pattern: ^You lurch forward at (\w+), swinging .+ in a wildly innacurate blow.$
  type: 1
- pattern: ^\w+ swings .+ in a single, powerful blow at (\w+), shattering \w+ aura of rebounding
  type: 1
- pattern: ^\w+ razes (\w+)'s aura of rebounding with a .+.$
  type: 1
- pattern: ^\w+ razes (\w+)'s aura of rebounding with an .+.$
  type: 1
- pattern: ^\w+ razes (\w+)'s aura of rebounding with .+.$
  type: 1
- pattern: ^Planting your feet, you whirl a .+ over your head before bringing it down with terrible force upon (\w+), shattering
    (\w+) aura of rebounding\.$
  type: 1
- pattern: ^You lunge toward (\w+) with (.+), but finding no resistance, you stumble hopelessly off balance\.$
  type: 1
- pattern: ^You lunge toward (\w+) with a (.+), but finding no resistance, you stumble hopelessly off balance\.$
  type: 1
- pattern: ^Lunging forward, you bring .+ down in a savage diagonal blow, carving through (\w+)'s aura of rebounding\.$
  type: 1
- pattern: ^Lunging forward, you bring a .+ down in a savage diagonal blow, carving through (\w+)'s aura of rebounding\.$
  type: 1
- pattern: ^With a wooping cackle the hyena lunges at (\w+), ripping apart \w+ aura of rebounding with \w+ mighty jaws\.$
  type: 1
]]--

-- A line that names ONE broken aura says nothing about a shield, so it takes the rebounding only. Our next hit met the shield
-- that this trigger had cleared, after a raze (kb/raw/logs/ours/2026-10-27_135412_Tabethys.log:8535-8544), and a flay cleared a
-- shield that had just thrown our attack back (2026-12-18_135613_Armali.log:1702, 1765). RAZE, FLAY and FRACTURE take one
-- defence (kb/raw/abadmin); serpent/010's second-assault line is the proof that both are down after a flay.
-- The other lines clear both: CARVE and SPLINTER strip both; "to no effect", "wildly innacurate" and "finding no resistance"
-- found neither; "disappears" is the holder's own attack, which ends the shield too (kb/defences/magical-shield.md).
local onlyRebounding = line:find("^You raze ") or line:find("^%w+ razes ")
	or line:find("^You flay away ") or line:find("^You try to flay ")
	or line:find(" single, powerful blow a") or line:find("^With a wooping cackle the hyena ")
	or line:find("^You call upon Whiirh ")
if type(target) == "string" and isTargeted(matches[2]) then
	erAff("rebounding")
	if not onlyRebounding then erAff("shield") end
	-- Our flay stripped it: call it here, on the game's own line. Not on the "non-existent" line, and not on the
	-- second-assault line (serpent/010), which does not always follow (2026-12-18_135613_Armali.log:1765).
	if line:find("^You flay away ") and ataxia_partyCallAllowed(target) then
		send("pt " .. target .. ": Rebounding Down")
	end
	selectString(line,1)
	setBold(true)
	fg("NavajoWhite")
	resetFormat()
end
