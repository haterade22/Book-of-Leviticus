--[[mudlet
type: trigger
name: Mnemosyne Mantle Flares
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
- pattern: Your mantle of power flares about you, annihilating the impurities of form.
  type: 3
]]--

-- The Hunter's Avatar's passive cure (mnemosyne/004 M.onMantle): one affliction, on a beat of 16 s (kb/mechanics/mnemosyne-boons.md).
if leviHighlight then leviHighlight("good") end
local M = ataxia and ataxia.mnemosyne
if M and M.onMantle then
  local n, beat = M.onMantle()
  cecho(" <medium_sea_green>[cure " .. n .. ", next beat in " .. beat .. " s]<reset>")
end
