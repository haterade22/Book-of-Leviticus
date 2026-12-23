--[[mudlet
type: trigger
name: Cracked Ribs
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Runie
- RuneWarden
- SNB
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
- pattern: ^Bones are broken by the might of inguz as .+ cleaves the flesh of (\w+)\.$
  type: 1
]]--

-- INGUZ fired: "gives one stack of the cracked ribs affliction" (AB RUNELORE INGUZ, 2026-12-21). Until v4.7.797 this gave
-- paralysis and sensitivity, for one sword only, and double_slash/011 did it again for another sword. The paralysis is what
-- ATTUNED the rune (trigger 194), and the sensitivity comes when the fracture relapses, which has its own line.
if isTargeted(matches[2]) then
  tarAffed("crackedribs")
  if partyrelay and ataxia_partyCallAllowed(target) then ataxia_partyAffs(target, "crackedribs") end
end
