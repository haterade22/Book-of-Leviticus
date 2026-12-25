--[[mudlet
type: trigger
name: Blade Charge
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
mFgColor: '#ff0000'
mBgColor: '#ffff00'
mSoundFile: ''
colorTriggerFgColor: '#000000'
colorTriggerBgColor: '#000000'
packageName: ''
patterns:
- pattern: You tap into your reserves of Shin, channeling it into your blade.
  type: 3
- pattern: Your blade is already empowered with that infusion.
  type: 3
- pattern: 'you draw .+ from its (?:scabbard|sheath)'
  type: 1
]]--
-- THE CHARGE OF A BLADEMASTER'S BLADE (v4.7.857, basher/002 ataxiaBasher_bmInfuseDue): it is in the blade from the first two lines, and gone with our next
-- draw. The order of the lines is the game's own, so an infusion that runs at once with its slash reads charged, then empty. Trigger 349 hides the first two.
-- "you draw your blade" is a retaliation strike: the charge stays.
if ataxiaBasher_bmCharge and not line:find("you draw your blade", 1, true) then ataxiaBasher_bmCharge(not line:find("you draw ", 1, true)) end
