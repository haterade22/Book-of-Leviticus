--[[mudlet
type: trigger
name: Outrift
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
- Clean-up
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
- pattern: ^You remove (\d+) (.+), bringing the total in the rift to (\d+).$
  type: 1
]]--

-- The same OUTR also comes as gmcp.Char.Items.Add, before or after this line: outrifted (rift/003) counts it once.
outrifted(matches[3], matches[2])

if not riftMsgList then riftMsgList = {} end
if type(target) == "number" and ataxiaBasher.enabled and not ataxiaBasher.manual then
	deleteFull()
else
	deleteLine()
	cecho("\n<NavajoWhite>[RIFT]: <red>-<white>"..matches[2].." <grey>"..matches[3]:title()..". Remaining: <white>"..matches[4]..".")
end

if tonumber(matches[4]) <= 1 and not riftMsgList[matches[3]] then
	-- Leviticus reads it as a MSG; a new player's small rift made one for each herb, in a fight too (2026-12-24).
	if ataxia_isMaintainer() then
		send("msg "..gmcp.Char.Name.name.." We likely ran out of "..matches[3]..". Should probably buy some more.")
	else
		ataxiaEcho("Your rift holds " .. matches[4] .. " " .. matches[3] .. " now: buy or harvest more.")
	end
	riftMsgList[matches[3]] = true
end