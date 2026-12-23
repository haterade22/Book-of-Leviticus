--[[mudlet
type: trigger
name: Crescendo Building 2 - 4
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Bard
- Bard Rework
- Blade Dance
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
- pattern: ^You sense your grand performance drawing ever closer to a conclusion about (\w+)\.$
  type: 1
]]--

-- One crescendo stack built on OUR target (the name is bound since the tier-1 review: "about \w+" counted any
-- performance's line). The flick trigger (004_Flick) counts our flick's own stack; when both fire for one hit inside
-- a quarter second, ataxia_bardCrescendoStep counts it once. No cap at five: six stacks were seen
-- (kb/raw/logs/2026-12-16_sprucebruce_apostate-vs-bard_loss_1cmdikIP.txt:823). The finale gate is the game's own line
-- (012), so this clears bladefinale only below five.
if type(target) == "string" and matches[2] and matches[2]:lower() == target:lower() then
  ataxia_bardCrescendoStep("build")
end
