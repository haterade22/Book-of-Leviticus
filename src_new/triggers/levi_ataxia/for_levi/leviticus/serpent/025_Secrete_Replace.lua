--[[mudlet
type: trigger
name: Secrete Replace
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Highlighting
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
- pattern: ^You secrete (\w+) and deftly bring
  type: 1
]]--

-- Replaces each of our secrete lines (any venom, any weapon) with the one-line echo
-- "(LEVI): [serpent] Secreting Paralysis + Clumsiness"; two secretes of one DSTAB give one line.
-- 633_Weapon_Envenomed reads the same line and keeps working (the line text it matches is the original).
-- This replaced the old 005_Envenom_Line_Replace and 006_Envenomed_Whip (switched off, dead variables).
if not serpent_secreteLine then return false, "serpent_secreteLine is not loaded" end
return serpent_secreteLine(matches[2])
