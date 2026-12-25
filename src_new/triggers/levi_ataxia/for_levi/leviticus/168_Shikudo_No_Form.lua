--[[mudlet
type: trigger
name: Shikudo No Form
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- MONK 1
- Monk
- Shikudo Triggers
- Shikudo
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
- pattern: ^You are not in a Shikudo form - you cannot perform a combination\.$
  type: 1
]]--

-- The game says that we have no form (seen in our own fights of 2026-11-03 and 11-09). When GMCP has no Form row then, ataxia.vitals.form keeps the last
-- one and each combo is refused. The game's line wins; the next Form row of GMCP writes the true one again. Only for the basher, whose round then adopts
-- Rain (basher/002 shikudoBashCombo): the PvP files have their own rule for a missing form.
if ataxiaBasher and ataxiaBasher.enabled and ataxia.vitals then ataxia.vitals.form = "None" end
