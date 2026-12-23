--[[mudlet
type: trigger
name: Sipped Something
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Remove Afflictions
- Groups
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
- pattern: ^(\w+) takes a drink from (.+).$
  type: 1
]]--

if isTargeted(matches[2]) then
tdeliverance = false
  if passiveFailsafe then restorePassiveCure() end
	erAff("anorexia")

	-- A sip cures voyria, except while Latency holds the target: no immunity cure works then
	-- (about 13 s, kb Pestilence.wiki; misc/005_Latency keeps pariah.state.latencyTimer for 12 s).
	-- A second, unguarded erase used to follow this one, so the guard never held and the Pariah
	-- route re-sent voyria it had already given (2026-11-08 deep review, F18). Nil-safe like the
	-- passives' voyriaBlock: with no pariah table a sip still erases.
	if haveAff("voyria") and not (pariah and pariah.state and pariah.state.latencyTimer) then
		erAff("voyria")
		-- The Pariah round's ACCELERATE count starts again with the next voyria (pariah/001, 2026-12-17).
		if pariah and pariah.stampVoyriaGone then pariah.stampVoyriaGone() end
	end

	if haveAff("nospeed") then
		tempTimer(3, [[ erAff("nospeed") ]])
	end
  
  -- A sip is health, we assume (the line does not name the elixir: a mana sip counts too, runewarden.md). It raises the reading of THIS
  -- sipper by 21 and never past 100; the reading of somebody else (an old target's) stays as it was (small-bugs C, 2026-12-18).
  ataxia_targetHealthRaised(matches[2], 21)
  
	targetIshere = true
  -- 2H Runewarden: a sip means health over fracture cures -> stack with PRECISION (v4.7.465).
  if rw2h and rw2h.onTargetSipped then rw2h.onTargetSipped() end
end