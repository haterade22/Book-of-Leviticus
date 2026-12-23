--[[mudlet
type: trigger
name: Add Health to Not Bisect - Potash
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- Target Health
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
- pattern: ^(\w+) eats a potash crystal\.$
  type: 1
]]--

-- Potash is eaten, so it proves no anorexia too, but it does NOT call targetAteProofV3 (008): its clock is the
-- moss/potash balance, which V3 does not keep (cureBalancesV3 has herb, pipe, salve, focus, tree, restoration,
-- writhe), so a fake potash line could not be told from a real one, and gating it by the herb clock would be wrong.
ataxia_targetHealthRaised(matches[2], 8)
