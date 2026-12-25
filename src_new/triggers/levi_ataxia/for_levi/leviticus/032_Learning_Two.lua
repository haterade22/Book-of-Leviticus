--[[mudlet
type: trigger
name: Learning Two
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- LeviAtax
- Leviticus
- MINE ALL MINE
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
- pattern: Drasmer, the Truculent bows to you, ending the lesson in Vodun.
  type: 3
]]--

--tempTimer(4,[[send("learn 55 pestilence from drasmer")]])
-- 70 lessons at the tutor of the Dread Legates: the lessons of another player are his own (2026-12-24).
if ataxia_ownOnly() then send("queue add eq learn 70 vodun from drasmer") end