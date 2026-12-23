--[[mudlet
type: trigger
name: Famine Gnaw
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
- pattern: Hunger gnaws at your gut.
  type: 3
]]--

-- FAMINE's proc line (taking damage makes us more hungry). Captured in kb/raw/live/2026-12-15_tenderised_flesh_salve_death.txt
-- and kb/raw/logs/2026-12-07_soldier-osterrych-death.txt; kb/mechanics/mnemosyne-affixes.md, "Famine". It starts or joins a
-- level-1 hunger episode (misc_scripts/022 ataxia_hungerGnaw): STAT reads the hunger, and at "peckish" or worse we eat at once.
-- DANGER family (the maintainer, 2026-12-21: "This needs to be highlighted as it is draining our hunger and we should check it").
if leviHighlight then leviHighlight("danger", line) end
if ataxia_hungerGnaw then ataxia_hungerGnaw() end
