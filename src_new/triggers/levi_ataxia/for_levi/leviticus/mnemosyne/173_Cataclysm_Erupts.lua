--[[mudlet
type: trigger
name: Cataclysm Erupts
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
- pattern: Cataclysmic fire erupts around you with the force of a volcano waxed wroth.
  type: 3
]]--

-- Cataclysm, the boon of a shrine to Artemis (mnemosyne/004 M.onCataclysm). The maintainer, 2026-12-23: "Highlight pink like the divine ... and echo".
if leviHighlight then leviHighlight("divine") end
local M = ataxia and ataxia.mnemosyne
if M and M.onCataclysm then leviEcho("mnem", M.onCataclysm()) end
