--[[mudlet
type: trigger
name: Physical Stimulant Cure
hierarchy:
- Levi_Ataxia
- Ataxia
- Mnemosyne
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
- pattern: The health elixir drives afflictions from your body.
  type: 3
]]--

-- The boon Physical Stimulant cured an affliction with a health sip (OURS, 2026-12-22 15:52 and later): its 10 s start here (mnemosyne/030).
if ataxia.mnemosyne and ataxia.mnemosyne.onStimCure then ataxia.mnemosyne.onStimCure() end
