--[[mudlet
type: trigger
name: Starburst!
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
- pattern: ^A starburst tattoo flares and bathes (\w+) in red light.$
  type: 1
]]--

-- He lives again: the rounds that stopped at his corpse go on (shikudo/006, dwc_runie/007).
if shikudo and shikudo.markAlive then shikudo.markAlive(matches[2]) end

if target == matches[2] then
local name = matches[2]
local space = math.floor((13-string.len(name))/2)

if type(target) == "string" then
	if isTargeted(matches[2]) then
		cecho("\n            <DimGrey>.-'~~~~~~~`-.")
		cecho("\n          <DimGrey>.'             `.")
		cecho("\n          <DimGrey>|   <tomato>R . I . P   <DimGrey>|")
		cecho("\n          <DimGrey>|               |")
		cecho("\n          <DimGrey>| <tomato>"..string.rep(" ", space)..name..string.rep(" ",13-string.len(name)-space).." <DimGrey>|")
		cecho("\n<green>        \\\\<DimGrey>| <purple>* <violet>* <orchid>* <NavajoWhite>* <orchid>* <violet>* <purple>* <DimGrey>|<green>//")
		cecho("\n<green>        ^^^^^^^^^^^^^^^^^^^^^")
		send("cq all")

		-- Deafness true, as on a new target (016 targetresetafflictionslevi): a rematch with the same name assumes he is
		-- deaf again until a strip line says otherwise (the Bard's prosodion strip reads it; tier-1 review of 3c96cba22, F2).
		tAffs = {blindness = false, deafness = true, shield = false, rebounding = false, curseward = false}
		if resetStatesV3 then resetStatesV3() end
		ataxia_resetTargetBals()
    if ataxiaTemp.lastAssess then ataxiaTemp.lastAssess = 100 end
    twohanded_resetFractures()
    -- A new life: the Apostate's counts and marks of the old one go, as on his death line (401).
    if apostate and apostate.forget then apostate.forget(name) end
    expandAlias("res")
	end
end

if ataxia_paused() and not ataxia.defences.deliverance then
	ataxiaToggle("on")
  tzantzacurse = false


end
mindlocked = false
wantmindlock = true
lightbind = false
tAffs.bleed = 0
php = 100
targetHealth = 100
pm = 100
if type(ataxiaTemp) == "table" and type(ataxiaTemp.manaReading) == "table" and ataxiaTemp.manaReading.who == string.lower(name) then
  ataxiaTemp.manaReading = nil
end
tAffs.rebounding = false

if ataxia_isClass("depthswalker") then
dwaeon = true
tspeed = false
end
end
