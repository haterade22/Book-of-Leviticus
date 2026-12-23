--[[mudlet
type: trigger
name: DWB Arms - Affliction - Flails
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Runie
- DWB
- Dual Blunt
- Expend Afflictions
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
- pattern: ^Your flail rips at the \w+ \w+ of (\w+), leaving it a raw and bloody mess\.$
  type: 1
]]--

-- Our own hit can be on somebody who is not our target.
if not isTargeted(matches[2]) then return end

if tAffs.paralysis then
  if ataxiaTemp.fractures.wristfractures == 0 or ataxiaTemp.fractures.wristfractures == nil then
    ataxiaTemp.fractures.wristfractures = 1
    twohanded_armsHit()
  else
    ataxiaTemp.fractures.wristfractures =  ataxiaTemp.fractures.wristfractures + 1
    twohanded_armsHit()
  end
   if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "paralysis " ..ataxiaTemp.fractures.wristfractures.. " wristfractures") end
   
else
  tarAffed("paralysis")
   if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "paralysis") end

end

-- No relapse is recorded. All of a flail's expended afflictions "relapse a short while after they are first
-- given" (ABADMIN 2101), and since 2026-10-23 the attacker gets one uniform line for it (classleads 178, #93),
-- but no log holds that line. A blind 2.5 s timer stood here: it also gave the affliction to the next
-- target. One trigger on the line replaces it (docs/live-checks.md, 150).
