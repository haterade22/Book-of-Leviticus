--[[mudlet
type: trigger
name: Target Has Died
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
- pattern: ^You have slain (\w+).$
  type: 1
- pattern: ^(\w+) has been slain by (.+).$
  type: 1
- pattern: ^Unable to withstand the arrow piercing \w+ chest, (\w+) stumbles to the ground, collapsing in a pool of \w+
    own blood\.$
  type: 1
]]--

local name = matches[2]
-- "You have slain yourself." is OUR death (2026-12-15, triggers 407 and mnemosyne/007), not a kill: it called "Slain yourself"
-- to the party.
if name == "yourself" then return end
-- Review 735 A2: our own kill right after our BISECT is an outcome of it (class_things/008).
if ataxia_bisectSlain then
  local mine = matches[1] and matches[1]:sub(1, 15) == "You have slain " or false
  ataxia_bisectSlain(name, (not mine) and matches[3] or nil, mine)
end

-- v4.7.516: our own kill of an adventurer is called to the party, "Slain Tabethys", whether or not it
-- was our target. Only the first pattern ("You have slain <one word>."): another player's kill is not
-- ours to call, and a mob line ("You have slain a rat, retrieving the corpse.") has more words, so
-- the pattern does not match it. An adventurer kill is PvP, so there is no PvE switch.
if matches[1] and matches[1]:sub(1, 15) == "You have slain " then
	if ataxia_partyAffsForget then ataxia_partyAffsForget(name) end
	if partyrelay ~= false and (not ataxia_inParty or ataxia_inParty() ~= false) then send("pt Slain " .. name, false) end
end
-- The Apostate's per-target counters (sleep, ELIMINATE, the puncture) die with the person (apostate/015).
if apostate and apostate.forget then apostate.forget(name) end
if ataxiaOpponent and ataxiaOpponent.onDeath then ataxiaOpponent.onDeath(name) end
if tekura6 and tekura6.forget then tekura6.forget(name) end
if Algedonic and Algedonic.beheadEnd then Algedonic.beheadEnd(name) end -- a dead man's sword (algedonic_defense_1.0/003)
local space = math.floor((13-string.len(name))/2)

if type(target) == "string" then
	-- The Bard's finale gate dies with the target (bard/001).
	if isTargeted(matches[2]) and ataxia_bardFinaleClear then ataxia_bardFinaleClear("the target died") end
	if isTargeted(matches[2]) then
		cecho("\n            <DimGrey>.-'~~~~~~~`-.")
		cecho("\n          <DimGrey>.'             `.")
		cecho("\n          <DimGrey>|   <tomato>R . I . P   <DimGrey>|")
		cecho("\n          <DimGrey>|               |")
		cecho("\n          <DimGrey>| <tomato>"..string.rep(" ", space)..name..string.rep(" ",13-string.len(name)-space).." <DimGrey>|")
		cecho("\n<green>        \\\\<DimGrey>| <purple>* <violet>* <orchid>* <NavajoWhite>* <orchid>* <violet>* <purple>* <DimGrey>|<green>//")
		cecho("\n<green>        ^^^^^^^^^^^^^^^^^^^^^")
		send("cq all")
		-- The Shikudo offenses send nothing more at a corpse (006, shikudo.targetUsable; v4.7.456).
		if shikudo and shikudo.markDead then shikudo.markDead(name) end
		-- The Pariah round's ACCELERATE count dies with the target (pariah/001, 2026-12-17).
		if pariah and pariah.stampVoyriaGone then pariah.stampVoyriaGone() end
		-- The group lock engine's "said once" lines are once a fight (ataxia/012; the review's state F6).
		if ataxiaGroupLock and ataxiaGroupLock.forgetSaid then ataxiaGroupLock.forgetSaid() end
		-- An Alchemist REAVE on the dead target holds no more rounds (class_things/006; wave B3 review, M2).
		if alchemistGroup and alchemistGroup.forgetReave then alchemistGroup.forgetReave() end

		-- Deafness true, as on a new target (016 targetresetafflictionslevi): a rematch with the same name assumes he is
		-- deaf again until a strip line says otherwise (the Bard's prosodion strip reads it; tier-1 review of 3c96cba22, F2).
		tAffs = {blindness = false, deafness = true, shield = false, rebounding = false, curseward = false}
		if resetStatesV3 then resetStatesV3() end
		haveshadow = false   -- a claimed shadow does not outlive its owner (Depthswalker)
		ataxia_resetTargetBals()
    if ataxiaTemp.lastAssess then ataxiaTemp.lastAssess = 100 end
    twohanded_resetFractures()
    -- The Magi routes' per-target state (mage/004 reset: the cc lock clock, the glaciate stall, the calcifications):
    -- a rematch with the same name gets no "changed target" event (016 switchTarget returns at "Same target"), so
    -- without this it started cc on the glaciate route and vv on the fire route (the second review, item A).
    if magi and magi.offense and magi.offense.reset then magi.offense.reset() end
    -- Death ends the target's dissonance too: its counted stage goes (mage/004 forgetDissonance; reset() keeps it, a
    -- target change is no death).
    if magi and magi.offense and magi.offense.forgetDissonance then magi.offense.forgetDissonance(name) end
    -- The Blademaster finisher (005: impaled, bleeding ready, bladetwists): a rematch with the same name must not
    -- start at BROKENSTAR (deep review 2026-12-08). The target-change reset in blademaster.run never sees it.
    if blademaster and blademaster.resetBrokenstarState then blademaster.resetBrokenstarState() end
    -- The Tekura group round's kai ability waiting for its answer (tekura/002): `cq all` above emptied the queue.
    if tekura6 and tekura6.state then tekura6.state.groupKaiSent = nil end
    -- The Dragon's devour hold ends with the target (dragon/002); the paused block below turns curing back on after
    -- dragon/009 turned it off (a successful devour prints no line of dragon/010).
    if dragonOffense and dragonOffense.devourStop then dragonOffense.devourStop() end
    expandAlias("res")
	end
end

if ataxia_paused() and not ataxia.defences.deliverance then
	ataxiaToggle("on")
  tzantzacurse = false


end
-- The rest is about OUR target. It ran for every death in the room, so when an ally died our target's
-- health read 100 again and a Magi's destroy (35%) went back to waiting (2026-12-02).
if type(target) == "string" and not tonumber(target) and not isTargeted(name) then return end
mindlocked = false
wantmindlock = true
lightbind = false
-- v4.7.382: tAffs is only rebuilt above when the dead player was OUR target; guard the bare
-- field writes below so a half-loaded profile does not throw on every death line.
tAffs = tAffs or {}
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
