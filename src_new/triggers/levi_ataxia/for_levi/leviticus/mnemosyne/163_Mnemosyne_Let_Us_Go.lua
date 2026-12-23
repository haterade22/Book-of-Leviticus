--[[mudlet
type: trigger
name: Mnemosyne Let Us Go
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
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
- pattern: The Mnemosyne relinquishes memory's grip upon you.
  type: 3
]]--

-- WADE LEAVE (also after WADE STILL): we are out. Before the first prompt outside, so the basher is off before it can answer that
-- prompt (basher/001 ataxiaBasher_mnemLeftStop; the maintainer, 2026-12-22: "so we dont kill pets, etc outside of wades").
if ataxiaBasher_mnemReleased then ataxiaBasher_mnemReleased() end
