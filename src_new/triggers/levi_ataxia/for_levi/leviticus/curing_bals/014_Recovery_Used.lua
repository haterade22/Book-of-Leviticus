--[[mudlet
type: trigger
name: Recovery Used
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Curing Stuff
- Curing Bals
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
- pattern: '^(Equilibrium|Balance) used: ([\d.]+)s\.$'
  type: 1
]]--

if ataxia_noteRecovery then ataxia_noteRecovery(matches[2], matches[3]) end
-- The cost line ends one attack for its DPS (basher/022). The game prints it after the attack's damage lines (the wade
-- record of 2026-12-19, OURS).
if ataxiaAttackDps and ataxiaAttackDps.onUsed then ataxiaAttackDps.onUsed(matches[2], matches[3]) end
-- The Apostate's SHRIVEL (apostate/015): this cost line right after its run line says that it took the limb.
if type(apostate) == "table" and apostate.costLine then apostate.costLine(matches[2], matches[3]) end
-- The wade log (mnemosyne/020): this cost line ends one of our attacks. Its entries run in pcall.
if ataxiaWades and ataxiaWades.onUsed then ataxiaWades.onUsed(matches[2]) end
-- The registry of the boons' own commands (mnemosyne/024): the cost line says that the command landed.
if ataxiaBoonUse then ataxiaBoonUse.onUsed(matches[2], matches[3]) end
