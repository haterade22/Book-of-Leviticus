--[[mudlet
type: trigger
name: Balance Used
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
- pattern: ^Balance used: ([\d.]+)s\.$
  type: 1
]]--

-- "Balance used: 1.8s." ends one attack for its DPS (basher/022 ataxiaAttackDps). The game prints it after the attack's
-- damage lines (the wade record of 2026-12-19, OURS).
if ataxiaAttackDps then ataxiaAttackDps.onBalance(matches[2]) end
-- Blackout hides our swing's own line (serpent/026), not this one: about 30 bites of 2026-12-23 had only "Balance used" (OURS).
if ataxia.afflictions and ataxia.afflictions.blackout and ataxiaBasher_serpentSwung then ataxiaBasher_serpentSwung() end
-- The price of a tumble (mnemosyne/009 S.tumbleBalance).
local sw = ataxia.mnemosyne and ataxia.mnemosyne.swarm
if sw and sw.onBalanceUsed then sw.onBalanceUsed(matches[2]) end
