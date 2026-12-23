--[[mudlet
type: trigger
name: Crits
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
- pattern: ^You have scored (a|an) (.*(?:CRITICAL|RENDING).*)!$
  type: 1
]]--

-- Every crit line that we hold has the word CRITICAL (the wade log's first line of each tier, 2026-12-08 to 12-14, and kb/raw). Our
-- 128x line is not captured, so its own word (HELP 13.8) counts too. Another "You have scored ...!" is no crit.
-- The wade log (mnemosyne/020): the tier of this attack, and the line as the game wrote it. Before the deleteFull below.
if ataxiaWades and ataxiaWades.onCrit then ataxiaWades.onCrit(matches[1]) end

if type(target) == "number" and ataxiaBasher.enabled then
	bashConsoleEcho("attack", "Scored a " ..matches[3].." critical!")
	if not ataxiaBasher.manual then
		deleteFull()
	end
end

bashStats.lastHitWasCrit = true
bashStats.lastCritMult = ataxiaWades and ataxiaWades.critTier and ataxiaWades.critTier(matches[1]) or nil -- its damage row follows (350)

if not ataxiaTemp.ignoreCrits then
	-- One reader of the tier words (020 R.critTier). A word that it does not know counts as "?", never as 2x.
	local mult = ataxiaWades and ataxiaWades.critTier and ataxiaWades.critTier(matches[1])
	local key = mult and (mult .. "x") or "?"
	bashStats.criticals[key] = (bashStats.criticals[key] or 0) + 1
	bashStats.crits = bashStats.crits + 1
end