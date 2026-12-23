--[[mudlet
type: trigger
name: Summoned Back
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
- pattern: ^You've been summoned by the power of (.+)\.$
  type: 1
]]--

-- A denizen pulled us back into its room. Verbatim from <profile>/wades/deaths/2026-12-10_133835.txt, 13:38:22.104:
--   "You've been summoned by the power of a manifested nightmare."
-- The swarm stops leaving that kind this ripple (mnemosyne/009 S.onSummoned).
local SW = ataxia and ataxia.mnemosyne and ataxia.mnemosyne.swarm
if SW and SW.onSummoned then pcall(SW.onSummoned, matches[2]) end
