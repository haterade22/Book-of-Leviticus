--[[mudlet
type: trigger
name: Shield Illusion
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Illusions
attributes:
  isActive: 'yes'
  isFolder: 'no'
  isTempTrigger: 'no'
  isMultiline: 'yes'
  isPerlSlashGOption: 'no'
  isColorizerTrigger: 'no'
  isFilterTrigger: 'no'
  isSoundTrigger: 'no'
  isColorTrigger: 'no'
  isColorTriggerFg: 'no'
  isColorTriggerBg: 'no'
triggerType: 0
conditonLineDelta: 1
mStayOpen: 0
mCommand: ''
packageName: ''
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
patterns:
- pattern: '** Illusion **'
  type: 3
- pattern: ^A nearly invisible magical shield forms around (\w+).$
  type: 1
]]--

-- Only OUR target's shield (2026-12-18): two lines after the check erased it for any name, so an illusion of a shield on
-- somebody else took our target's real one out of the tracker. A multiline trigger has its captures in `multimatches`
-- (Mudlet leaves `matches` as an earlier trigger set it), so the check read a wrong name too.
local who = multimatches and multimatches[2] and multimatches[2][2]
if who and isTargeted(who) then
	erAff("shield")
	if tAffsV2 then tAffsV2.shield = 0 end
end
