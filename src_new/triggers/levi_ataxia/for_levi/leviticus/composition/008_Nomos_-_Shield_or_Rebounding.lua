--[[mudlet
type: trigger
name: Nomos - Shield or Rebounding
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
- Composition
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
- pattern: ^Your nomos sings out as it shatters the anti-weapon field surrounding (\w+)\.$
  type: 1
- pattern: ^The anti-weapon field surrounding (\w+) shatters under the point of your rapier\.$
  type: 1
]]--

-- The anti-weapon field is the aura of rebounding, so both lines erase rebounding. This erased the shield
-- instead whenever we believed one, and the aura stayed tracked after the game said it was gone.
-- The nomos refrain breaks a shield or prismatic first and the aura only when neither is up (ABADMIN NOMOS,
-- kb/raw/abadmin/composition_nomos_3175@2026-12-16.txt: "When refrained: breaks shield and prismatic if either is
-- present. If neither is present, breaks any aura of rebounding"), so its line also says no shield is up.
-- PUNCTUATE strips the aura first and the shield after it (kb/raw/abadmin/bladedance_punctuate_3158.txt), so the
-- rapier line says nothing about a shield.
-- Only for OUR target: in a group fight the aura we break may be someone else's (review of cab4f6d9).
local who = matches[2]
if not (type(who) == "string" and type(target) == "string" and who:lower() == target:lower()) then return end
erAff("rebounding")
if line:find("^Your nomos") and tAffs.shield then
  erAff("shield")
end