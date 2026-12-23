--[[mudlet
type: trigger
name: NO PENTAGRAM
hierarchy:
- Levi_Ataxia
- For Levi
- leviticus
- Ataxia
- Combat/Aff Tracking
- Add Afflictions
- Classes A-J
- Apostate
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
- pattern: That creature requires the presence of a pentagram to be summoned from Hell.
  type: 3
]]--

-- The game refuses our SUMMON NIGHTMARE: no pentagram in the room. Against Arcturus (2026-12-16) it came 3 of 3
-- (.claude/classes/apostate.md, "What the records and our log settle"). The opener counts it and stops after
-- apostate.OPENER_REFUSALS in one room, with one echo (apostate/015, apostate.openerRefused).
if apostate and apostate.openerRefused then apostate.openerRefused() end
