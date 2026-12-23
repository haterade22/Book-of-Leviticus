--[[mudlet
type: trigger
name: Curing Vault Id
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Misc Triggers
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
- pattern: ^\[Curing\]: VAULT (\d+)$
  type: 1
]]--

-- The id of the mount the curing system vaults onto (OURS, 2026-12-21: "[Curing]: VAULT 370833" stood in front of each line
-- "You easily vault onto the back of a giant spectral owl."). The vault line (trigger 025) learns it: basher/013
-- ataxiaBasher_vaultIdSeen, ataxiaBasher_vaultedOnto.
if ataxiaBasher_vaultIdSeen then ataxiaBasher_vaultIdSeen(matches[2]) end
